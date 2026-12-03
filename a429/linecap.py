"""RX hat yakalama: ARINC 429 alıcı HIGH / LOW hatlarının cmd_seq (PCS) ile zaman damgalı kaydı.

cmd_seq donanımı değişmez; ona yalnızca bu modülün ürettiği program yüklenir.

FPGA tarafı (cmd_seq programı)
------------------------------
Program seçili RX kanallarının ``<RXn>_STATUS`` register'ını sürekli okur (bit 12 LINE_HIGH,
bit 13 LINE_LOW). Hat durumu değişince bir **kayıt** üretip D-mem halka tamponuna yazar ve
``R4`` toplam kayıt sayacını bir artırır. Kayıt önce D-mem'e, sonra sayaç güncellendiği için
PC yarım yazılmış veri görmez. R4 ve ``TIMER`` PC tarafından cmd_seq'in kendi penceresinden
(0x0110 ve 0x003C) okunur; D-mem penceresi (0x0400-) SNAP_EN = 0 iken canlı bankadır.

Kayıt biçimi (16 bit, bir D-mem kelimesinde iki kayıt: çift sıra [15:0], tek sıra [31:16])::

    kenar        0 | L (2K bit) | delta (15 - 2K bit)          delta = (TIMER >> S) farkı
    zaman işareti 1 | 0 | ... | L (8 bit)  +  TIMER[15:0]  +  TIMER[31:16]   (3 kayıt)
    dolgu        0xFFFF

``K`` kanal sayısı (1-4), ``S = 2 (K - 1)``: delta her zaman yaklaşık 8191 saat çevrimini
kapsar. ``L`` içinde kanal k'nin HIGH biti 2k, LOW biti 2k + 1'dir.

Zaman işareti mutlak 32 bit TIMER değerini taşır. Kayıt numarası 32'nin katı olan her konumda
(``h % 32 == 0``) mutlaka bir zaman işareti başlar; bir işaret bu sınırı aşacaksa önce dolgu
yazılır. Ayrıca delta sığmadığında (uzun boşluk, TIMER'in başa sarması) da yazılır.

PC tarafı: kayıp tespiti
------------------------
* R4 hiç sıfırlanmaz. PC en son okuduğu kayıt numarasını tutar. Halka ``2N`` kayıt alır
  (N = D-mem kelime sayısı); sayaç farkı bundan büyükse aradaki kayıtların üzerine yazılmıştır.
  Kaybolan kayıt sayısı kesin olarak bellidir.
* Burst okumadan sonra R4 tekrar okunur; okuma sırasında üzerine yazılan kayıtlar da kayıp sayılır.
* Kayıptan sonra okuma, sağlam kalan ilk 32'lik sınırdaki zaman işaretinden sürer. Kayıp aralığı
  kesin olarak bilinir: son sağlam kenarın zamanı -> ilk sağlam zaman işaretinin zamanı.
* TIMER 32 bit sarar (100 MHz'de ~43 s); PC periyodik okunan TIMER ile mutlak zamanı sınırsız
  (genişletilmiş) olarak birleştirir. Kayıtlardaki TIMER değeri ham 32 bit olarak da saklanır.
"""
from __future__ import annotations

import bisect
import math
import threading
import time
from array import array
from dataclasses import dataclass, field

from . import pcs_test as P

# ---------------------------------------------------------------------------- sabitler
STATUS_OFF = 0x04            # <RXn>_STATUS: kanal tabanından offset
LINE_HIGH_BIT = 12
LINE_LOW_BIT = 13
REG_R4 = 0x0110              # cmd_seq R4 (toplam kayıt sayacı), RO
SYNC = 32                    # zaman işareti periyodu (kayıt)
PAD = 0xFFFF
ANCHOR = 0x8000
MAX_CHANNELS = 4
SIGNATURE_COMMENT = "; a429 RX hat yakalama v1"
M32 = 0xFFFFFFFF

# Kenar ile kaydın zamanı arasındaki en kötü gecikme (saat çevrimi), cmd_seq RTL'inde ölçüldü
# (tests/test_linecap_rtl.py, alt bus gecikmesi 3 çevrim). Tek kanalda gecikme döngü süresidir;
# çok kanalda aynı anda gelen kenarlar sırayla işlendiğinden büyür. Alt bus daha yavaşsa artar.
WORST_DELAY_CYCLES = {1: 26, 2: 145, 3: 161, 4: 183}

# Kanal durumu L'nin her kanal için 2 biti: bit0 HIGH, bit1 LOW
ST_NULL, ST_HIGH, ST_LOW, ST_BOTH = 0, 1, 2, 3


def layout(k: int) -> tuple[int, int]:
    """Kanal sayısı -> (S kaydırma, delta bit sayısı)."""
    if not 1 <= k <= MAX_CHANNELS:
        raise ValueError(f"1..{MAX_CHANNELS} kanal seçilebilir")
    return 2 * (k - 1), 15 - 2 * k


def chan_state(lines: int, idx: int) -> int:
    return (lines >> (2 * idx)) & 3


# ---------------------------------------------------------------------------- program
@dataclass
class CaptureProgram:
    asm: str
    prog: list
    entry: int
    k: int
    shift: int
    delta_bits: int
    dmem_words: int
    status_addrs: list[int]

    @property
    def insn_count(self) -> int:
        return len(self.prog)

    @property
    def imem_sum(self) -> int:
        return P.imem_sum(self.prog)

    @property
    def capacity(self) -> int:
        """Halkadaki kayıt sayısı (iki kayıt / kelime)."""
        return 2 * self.dmem_words


def build_program(status_addrs: list[int], dmem_aw: int = 8, imem_aw: int = 9) -> CaptureProgram:
    """Seçili kanalların STATUS adresleri için yakalama programını üretip derler."""
    k = len(status_addrs)
    s, db = layout(k)
    nw = 1 << dmem_aw
    L = [
        SIGNATURE_COMMENT,
        f"; kanallar: {k}, S = {s}, delta {db} bit, halka {nw} kelime / {2 * nw} kayıt",
        "; R1 hat durumu  R2 önceki  R3 TIMER  R4 kayıt sayacı (PC okur)  R5 önceki q",
        "; R6 delta  R7 geçici  R8 kelime  R9 kelime indeksi  R11 q  R12 kayıt  R13 geçici",
        "; hat değişimi -> TMR ilk komut: zaman damgası döngü süresi kadar doğru",
        f".equ NW_MASK, {nw - 1}",
        f".equ DLIM, {1 << db}",
        ".entry start",
        "start:  LDI R4, 0",
        "        LDI R2, 0xFFFFFFFF      ; ilk turda mutlaka bir kayıt (başlangıç durumu)",
        "        LDI R5, 0",
        "        LDI R8, 0",
        "        LDI R9, 0",
        "loop:",
    ]
    for i, a in enumerate(status_addrs):
        if i == 0:
            L += [f"        RD  R1, [0x{a & M32:08X}]", "        AND R1, 0x3000"]
        else:
            L += [f"        RD  R13, [0x{a & M32:08X}]", "        AND R13, 0x3000",
                  f"        SHL R13, {2 * i}", "        OR  R1, R13"]
    L += [
        "        CMP R1, R2",
        "        BR  Z, loop",
        "edge:   TMR R3",
        "        MOV R2, R1",
        "        SHR R1, 12              ; L",
        "        MOV R11, R3",
    ]
    if s:
        L.append(f"        SHR R11, {s}")
    L += [
        "        MOV R6, R11",
        "        SUB R6, R5              ; delta (q birimi)",
        "        MOV R5, R11",
        "        MOV R7, R4",
        f"        AND R7, {SYNC - 1}",
        "        BR  Z, anchor           ; 32'lik sınır: zaman işareti",
        "        CMP R6, DLIM",
        "        BR  HS, anchor          ; delta sığmıyor",
        f"        SHL R1, {db}",
        "        OR  R1, R6              ; kenar kaydı (R1 sonraki turda yeniden okunur)",
        "        MOV R7, R4              ; satır içi yazma: çift sıra -> [15:0], tek -> [31:16]",
        "        AND R7, 1",
        "        BR  NZ, e_hi",
        "        MOV R8, R1",
        "        STD D[R9], R8",
        "        ADD R4, 1               ; önce veri, sonra sayaç",
        "        JMP loop",
        "e_hi:   SHL R1, 16",
        "        OR  R8, R1",
        "        STD D[R9], R8",
        "        ADD R4, 1",
        "        ADD R9, 1               ; R9 = (R4 >> 1) & NW_MASK",
        "        AND R9, NW_MASK",
        "        JMP loop",
        "anchor: MOV R7, R4              ; işaret 32'lik sınırı aşmasın: önce dolgu",
        f"        AND R7, {SYNC - 1}",
        f"        CMP R7, {SYNC - 2}",
        "        BR  LO, anc",
        f"        LDI R12, 0x{PAD:04X}",
        "        CALL put",
        "        JMP anchor",
        "anc:    MOV R12, R1",
        f"        OR  R12, 0x{ANCHOR:04X}",
        "        CALL put",
        "        MOV R12, R3",
        "        AND R12, 0xFFFF",
        "        CALL put",
        "        MOV R12, R3",
        "        SHR R12, 16",
        "        CALL put",
        "        JMP loop",
        "put:    MOV R7, R4              ; kayıt R12 -> D[R9]",
        "        AND R7, 1",
        "        BR  NZ, put_hi",
        "        MOV R8, R12",
        "        STD D[R9], R8",
        "        ADD R4, 1",
        "        RET",
        "put_hi: MOV R7, R12",
        "        SHL R7, 16",
        "        OR  R8, R7",
        "        STD D[R9], R8",
        "        ADD R4, 1",
        "        ADD R9, 1",
        "        AND R9, NW_MASK",
        "        RET",
    ]
    asm = "\n".join(L) + "\n"
    prog, entry = P.assemble(asm, imem_aw=imem_aw, dmem_aw=dmem_aw)
    return CaptureProgram(asm=asm, prog=prog, entry=entry, k=k, shift=s, delta_bits=db,
                          dmem_words=nw, status_addrs=[a & M32 for a in status_addrs])


# ---------------------------------------------------------------------------- zaman
class TimerUnwrap:
    """32 bit TIMER okumalarını sınırsız (genişletilmiş) saat çevrimine çevirir.

    Ardışık iki okuma arasında TIMER'in kaç kez sardığı, PC'nin geçen süresinden kestirilir;
    okumalar sık olduğundan (ms) bu yalnızca uzun duraklamalarda gerekir."""

    def __init__(self, clk_hz: float):
        self.clk_hz = float(clk_hz)
        self.ext: int | None = None
        self.raw = 0
        self.host_t = 0.0

    def feed(self, raw: int, host_t: float | None = None) -> int:
        raw &= M32
        host_t = time.monotonic() if host_t is None else host_t
        if self.ext is None:
            self.ext = raw
        else:
            d = (raw - self.raw) & M32
            el = (host_t - self.host_t) * self.clk_hz
            wraps = 0
            if el > 2 ** 31:
                wraps = max(0, round((el - d) / 2 ** 32))
            self.ext += d + wraps * 2 ** 32
        self.raw, self.host_t = raw, host_t
        return self.ext

    @staticmethod
    def place(raw: int, not_after: int) -> int:
        """`raw` (32 bit) ile uyumlu, `not_after`'dan büyük olmayan en büyük genişletilmiş değer."""
        base = not_after - ((not_after - raw) & M32)
        return base


# ---------------------------------------------------------------------------- veri modeli
@dataclass
class Gap:
    t0: int              # son sağlam kenar (genişletilmiş tick)
    t1: int              # ilk sağlam zaman işareti
    lost: int            # kaybolan kayıt sayısı


@dataclass
class Capture:
    """Yakalanan geçişler: t[i] anında hat durumu L[i] oldu. Zaman: genişletilmiş TIMER tick'i."""
    k: int = 1
    channels: list[str] = field(default_factory=list)
    clk_hz: float = 50e6
    t: array = field(default_factory=lambda: array("q"))
    lines: array = field(default_factory=lambda: array("B"))
    gaps: list[Gap] = field(default_factory=list)
    t_start: int | None = None
    now: int | None = None          # FPGA'nın son okunan zamanı (dalga bu ana kadar uzar)
    records: int = 0                # çözülen kayıt
    lost: int = 0                   # kaybolan kayıt
    lock: threading.Lock = field(default_factory=threading.Lock, repr=False)
    version: int = 0                # her değişiklikte artar (GUI yenileme)

    def add(self, t_ext: int, lines: int, force: bool = False):
        if self.t_start is None:
            self.t_start = t_ext
        if not force and self.lines and self.lines[-1] == lines and self.t[-1] <= t_ext:
            return                  # zaman işareti aynı durumu tekrarlayabilir
        self.t.append(t_ext)
        self.lines.append(lines & 0xFF)

    def state_at(self, t_ext: int) -> int | None:
        i = bisect.bisect_right(self.t, t_ext) - 1
        return None if i < 0 else self.lines[i]

    def in_gap(self, t_ext: int) -> Gap | None:
        for g in self.gaps:
            if g.t0 <= t_ext < g.t1:
                return g
        return None

    def end_time(self) -> int:
        cands = [x for x in (self.now, self.t[-1] if self.t else None) if x is not None]
        return max(cands) if cands else 0

    def to_us(self, t_ext: int) -> float:
        base = self.t_start or 0
        return (t_ext - base) * 1e6 / self.clk_hz


class CaptureDecoder:
    """Halka tamponundan okunan kayıtları geçişlere çevirir (kayıp ve zaman birleştirme dahil)."""

    def __init__(self, k: int, cap: Capture):
        self.k = k
        self.shift, self.db = layout(k)
        self.cap = cap
        self.next_h = 0            # ilk çözülmemiş kayıt numarası
        self.synced = False        # mutlak zaman biliniyor mu
        self.q = 0                 # son kaydın genişletilmiş q (= t >> S)
        self.last_t: int | None = None
        self.origin: int | None = None   # yakalamanın başladığı an (ilk TIMER okuması)
        self.pending_gap: tuple[int | None, int] | None = None   # (başlangıç, kayıp sayısı)

    def mark_loss(self, resume_h: int):
        """`next_h`..`resume_h` arası kayıtlar okunamadı. `resume_h` 32'nin katıdır."""
        lost = resume_h - self.next_h
        if lost <= 0:
            return
        start = self.last_t if self.last_t is not None else self.origin
        if self.pending_gap is not None:
            start, prev = self.pending_gap
            lost += prev
        self.pending_gap = (start, lost)
        self.cap.lost += resume_h - self.next_h
        self.next_h = resume_h
        self.synced = False

    def feed(self, start_h: int, halves: list[int], now_ext: int) -> int:
        """`start_h`'dan başlayan kayıtları çözer; tam çözülen kayıt sayısını döner. Yarım kalan
        zaman işareti bir sonraki okumaya bırakılır (`next_h` onu gösterir)."""
        if start_h != self.next_h:
            raise ValueError(f"beklenen kayıt {self.next_h}, gelen {start_h}")
        i, n = 0, len(halves)
        cap = self.cap
        with cap.lock:
            while i < n:
                h = start_h + i
                v = halves[i] & 0xFFFF
                if not self.synced and (h % SYNC):
                    # yalnızca sınırdan sonra senkron olunur (mark_loss sınırda bırakır)
                    i += 1
                    continue
                if v == PAD:
                    i += 1
                    continue
                if v & 0x8000:
                    if v & 0x4000:          # tanımsız: dolgu gibi atla
                        i += 1
                        continue
                    if i + 2 >= n:
                        break               # işaretin devamı henüz yok
                    raw = (halves[i + 1] & 0xFFFF) | ((halves[i + 2] & 0xFFFF) << 16)
                    ref = now_ext if self.last_t is None else max(now_ext, self.last_t)
                    t = TimerUnwrap.place(raw, ref)
                    if self.last_t is not None and t < self.last_t:
                        t += 2 ** 32 * math.ceil((self.last_t - t) / 2 ** 32)
                    after_gap = self.pending_gap is not None
                    if after_gap:
                        g0, lost = self.pending_gap
                        cap.gaps.append(Gap(g0 if g0 is not None else t, t, lost))
                        self.pending_gap = None
                    self.synced = True
                    self.q = t >> self.shift
                    self.last_t = t
                    cap.add(t, v & 0xFF, force=after_gap)
                    cap.records += 3
                    i += 3
                    continue
                if not self.synced:
                    i += 1
                    continue
                lines = (v >> self.db) & ((1 << (2 * self.k)) - 1)
                self.q += v & ((1 << self.db) - 1)
                t = self.q << self.shift
                self.last_t = t
                cap.add(t, lines)
                cap.records += 1
                i += 1
            self.next_h = start_h + i
            cap.version += 1
        return i


# ---------------------------------------------------------------------------- okuyucu
@dataclass
class ReaderStats:
    polls: int = 0
    bursts: int = 0
    words: int = 0
    periodic_wakes: int = 0
    started: float = field(default_factory=time.monotonic)
    last_error: str = ""


def ceil_sync(h: int) -> int:
    return -(-h // SYNC) * SYNC


class CaptureReader:
    """PC tarafı: R4 / TIMER'i izler, yeni kayıtları burst ile okur, kaybı tespit eder.

    `client`: AxilClient benzeri (read / batch, varsa read_burst, periodic_start). Bu sınıf
    çağıran thread'i bloklar: `run()` ayrı bir thread'de çalıştırılır."""

    SAFE = 8                 # halka sonuna bu kadar kayıt kala okumayı bırak (yazma yarışı payı)
    TIMER_EVERY_S = 0.1      # veri akarken TIMER en az bu sıklıkla okunur

    def __init__(self, client, pcs_base: int, prog: CaptureProgram, cap: Capture,
                 poll_s: float = 0.004, watch_ms: float = 5.0, use_periodic: bool = True, log=None,
                 host_clock=time.monotonic, start_timer: int | None = None):
        self.client = client
        self.base = pcs_base & M32
        self.prog = prog
        self.cap = cap
        self.dec = CaptureDecoder(prog.k, cap)
        self.timer = TimerUnwrap(cap.clk_hz)
        self.poll_s = poll_s
        self.watch_ms = watch_ms
        self.use_periodic = use_periodic and hasattr(client, "periodic_start")
        self.stop_ev = threading.Event()
        self.stats = ReaderStats()
        self.log = log or (lambda _m: None)
        self._burst_ok = hasattr(client, "read_burst")
        self._wake = threading.Event()
        self._last_sample = None
        self.host_clock = host_clock
        self._rate = 0.0             # kayıt / tick
        self._word_s = 0.0           # D-mem kelimesi başına okuma süresi (s)
        self._rtt_s = 0.0            # tek bus işleminin gidiş-dönüş süresi (s)
        self._last_hn = None
        self._h_next: int | None = None
        self._h_next_at = 0.0
        self._timer_at = 0.0
        if start_timer is not None:
            self.dec.origin = self.timer.feed(start_timer, host_clock())

    # ---- erişim yardımcıları
    def _read2(self, a: int, b: int) -> tuple[int, int]:
        v = P._abs_batch(self.client, [("read", a), ("read", b)])
        return v[0] & M32, v[1] & M32

    def _read_words(self, addr: int, n: int, tail: list[int] = ()) -> tuple[list[int], list[int]]:
        """`addr`'dan `n` ardışık kelime ve ardından `tail` adresleri. Studio'da batch ardışık
        okumaları tek hexbus burst'üne çevirir; tek istek, tek gidiş-dönüş."""
        if n <= 0 and not tail:
            return [], []
        self.stats.bursts += 1
        self.stats.words += n
        if hasattr(self.client, "batch"):
            v = P._abs_batch(self.client, [("read", addr + 4 * i) for i in range(n)] + [("read", a) for a in tail])
            v = [x & M32 for x in v]
            return v[:n], v[n:]
        words = []
        if n and self._burst_ok:
            try:
                words = [x & M32 for x in self.client.read_burst(addr=addr, count=n, quiet=True)]
            except Exception as exc:  # noqa: BLE001  eski Studio: unknown_op
                if getattr(exc, "code", "") != "unknown_op":
                    raise
                self._burst_ok = False
        if n and not words:
            words = [self.client.read(addr=addr + 4 * i, quiet=True) & M32 for i in range(n)]
        return words, [self.client.read(addr=a, quiet=True) & M32 for a in tail]

    def _read_halves(self, h0: int, h1: int) -> tuple[list[int], int]:
        """h0..h1 (h1 hariç) kayıtlarını halka tamponundan okur; sonunda R4'ü de okur."""
        nw = self.prog.dmem_words
        w0, w1 = h0 >> 1, (h1 - 1) >> 1
        cnt = w1 - w0 + 1
        p0 = w0 % nw
        first = min(cnt, nw - p0)
        r4 = self.base + REG_R4
        dm = self.base + P.REG_DMEM_BASE
        if cnt > first:
            words, _ = self._read_words(dm + 4 * p0, first)
            more, tail = self._read_words(dm, cnt - first, [r4])
            words += more
        else:
            words, tail = self._read_words(dm + 4 * p0, first, [r4])
        out = []
        for h in range(h0, h1):
            w = words[(h >> 1) - w0]
            out.append((w >> 16) & 0xFFFF if h & 1 else w & 0xFFFF)
        return out, tail[0]

    def _now_est(self) -> int:
        """FPGA'nın şimdiki zamanı (son TIMER okuması + PC'de geçen süre)."""
        t = self.timer
        if t.ext is None:
            return 0
        return t.ext + int(max(0.0, self.host_clock() - t.host_t) * t.clk_hz)

    def _sample(self) -> tuple[int, int]:
        t0 = self.host_clock()
        h, tmr = self._read2(self.base + REG_R4, self.base + P.REG_TIMER)
        self._ema("_rtt_s", (self.host_clock() - t0) / 2)      # iki ayrı bus işlemi
        self.stats.polls += 1
        self._timer_at = self.host_clock()
        return h, self.timer.feed(tmr, self.host_clock())

    def _ema(self, name: str, v: float, a: float = 0.3):
        cur = getattr(self, name)
        setattr(self, name, v if not cur else (1 - a) * cur + a * v)

    def _safe_window(self) -> int:
        """Okuma bitmeden üzerine yazılmayacak en büyük kayıt penceresi.

        Okuma süresince (2 gidiş-dönüş + kelime başına süre) yazılan kayıt + pencere <= halka
        olmalı. Yazma hızı FPGA zamanıyla (R4 / TIMER), süreler PC saatiyle ölçülür."""
        cap_n = self.prog.capacity - self.SAFE
        rate_s = self._rate * self.cap.clk_hz          # kayıt / s
        m = (cap_n - rate_s * 2 * self._rtt_s) / (1.0 + rate_s * self._word_s / 2.0)
        return int(max(SYNC, min(cap_n, m)))

    def _note_rate(self, h: int, now: int):
        if self._last_hn is not None:
            dh, dt = h - self._last_hn[0], now - self._last_hn[1]
            if dt > self.cap.clk_hz * 0.002:
                r = dh / dt
                self._rate = r if r > self._rate else 0.7 * self._rate + 0.3 * r
                self._last_hn = (h, now)
        else:
            self._last_hn = (h, now)

    def step(self, h_raw: int | None = None, now: int | None = None) -> int:
        """Bir okuma turu: çözülen kayıt sayısını döner. R4 bir önceki turun sonunda okunduysa
        onu kullanır; TIMER en fazla `TIMER_EVERY_S` saniyede bir okunur."""
        dec = self.dec
        if h_raw is None:
            fresh = self._h_next is not None and self.host_clock() - self._h_next_at <= max(2e-4, self._rtt_s)
            if fresh and self.host_clock() - self._timer_at < self.TIMER_EVERY_S:
                h_raw, now = self._h_next, self._now_est()
            else:
                h_raw, now = self._sample()
        self._h_next = None
        h = self._unwrap_h(h_raw)
        if dec.origin is None:
            dec.origin = now
        self._note_rate(h, now)
        with self.cap.lock:
            self.cap.now = max(now, self.cap.now or 0)
        if h <= dec.next_h:
            return 0
        m = self._safe_window()
        if dec.next_h < h - m:
            # geride kalındı: aradakiler okunamaz, güvenle okunabilecek en yeni pencereye atla
            dec.mark_loss(ceil_sync(h - m))
            if dec.next_h >= h:
                return 0
        start = dec.next_h
        t0 = self.host_clock()
        halves, h2_raw = self._read_halves(start, h)
        dur = self.host_clock() - t0
        nwords = ((h - 1) >> 1) - (start >> 1) + 1
        if nwords >= 8:
            nreq = 2 + (((start >> 1) % self.prog.dmem_words) + nwords > self.prog.dmem_words)
            self._ema("_word_s", max(0.0, dur - nreq * self._rtt_s) / nwords)
        h2 = self._unwrap_h(h2_raw)
        self._h_next, self._h_next_at = h2_raw, self.host_clock()
        # okuma sırasında üzerine yazılanlar: kelimesi (i & ~1) < h2 - 2N olan kayıtlar
        valid_from = h2 - self.prog.capacity
        cut = start
        while cut < h and (cut & ~1) < valid_from:
            cut += 1
        if cut > start:
            resume = ceil_sync(cut)
            dec.mark_loss(resume)
            if resume >= h:
                return 0
            halves = halves[resume - start:]
            start = resume
        return dec.feed(start, halves, self._now_est() + int(self.cap.clk_hz * 0.5))

    def _unwrap_h(self, h_raw: int) -> int:
        """R4 32 bit; dec.next_h'ye göre genişlet."""
        base = self.dec.next_h
        return base + ((h_raw - base) & M32) if ((h_raw - base) & M32) < 2 ** 31 else base

    # ---- döngü
    def _on_sample(self, addr: int, value: int):
        if addr == self.base + REG_R4:
            self._last_sample = [value & M32, None]
        elif addr == self.base + P.REG_TIMER and self._last_sample is not None:
            self._last_sample[1] = value & M32
            self._wake.set()

    def run(self):
        idle = 0
        periodic_on = False
        while not self.stop_ev.is_set():
            try:
                if periodic_on:
                    self._wake.wait(0.25)
                    self._wake.clear()
                    if self.stop_ev.is_set():
                        break
                    smp = self._last_sample
                    if smp is None or smp[1] is None:
                        if not getattr(self.client, "periodic_active", True):
                            periodic_on = False
                        continue
                    self.stats.periodic_wakes += 1
                    now = self.timer.feed(smp[1], self.host_clock())
                    h = self._unwrap_h(smp[0])
                    if h == self.dec.next_h:
                        with self.cap.lock:
                            self.cap.now = now
                            self.cap.version += 1
                        continue
                    periodic_on = False       # sıradaki erişim taramayı zaten durdurur
                    idle = 0
                    self.step()
                    continue
                n = self.step()
                if n:
                    idle = 0
                    continue
                idle += 1
                with self.cap.lock:
                    self.cap.version += 1
                if self.use_periodic and idle >= 3:
                    try:
                        self._last_sample = None
                        self._wake.clear()
                        period = max(2, int(self.cap.clk_hz * self.watch_ms / 1000.0))
                        self.client.periodic_start([self.base + REG_R4, self.base + P.REG_TIMER],
                                                   period, on_sample=self._on_sample)
                        periodic_on = True
                        continue
                    except Exception as exc:  # noqa: BLE001
                        self.use_periodic = False
                        self.log(f"[Hat yakalama] Periyodik tarama kullanılamadı, yoklamaya geçildi: {exc}")
                self.stop_ev.wait(self.poll_s)
            except Exception as exc:  # noqa: BLE001
                self.stats.last_error = str(exc)
                self.log(f"[Hat yakalama] Okuma hatası: {exc}")
                periodic_on = False
                self.stop_ev.wait(0.2)
        if periodic_on:
            try:
                self.client.periodic_stop()
            except Exception:  # noqa: BLE001
                pass


# ---------------------------------------------------------------------------- yükleme
def status_addr(ip_base: int, ch_base_off: int) -> int:
    return (ip_base + ch_base_off + STATUS_OFF) & M32


def load_and_run(client, pcs_base: int, prog: CaptureProgram, progress=None) -> int:
    """PCS'yi durdurur, programı yükleyip doğrular ve SNAP_EN = 0 ile başlatır. Başlatmadan hemen
    önce okunan TIMER değerini (yakalamanın başlangıcı) döner."""
    base = pcs_base & M32
    info = P.probe_pcs_at(client, base)
    if prog.insn_count > info.imem_size:
        raise P.PcsError(f"Program {prog.insn_count} komut; PCS en fazla {info.imem_size} alır.")
    if prog.dmem_words != info.dmem_size:
        raise P.PcsError(f"Program {prog.dmem_words} kelimelik D-mem için üretildi; PCS'de {info.dmem_size} var.")
    P._abs_batch(client, [
        ("write", base + P.REG_CTRL, P.CTRL_ERR_HALT | P.CTRL_STOP),
        ("write", base + P.REG_CTRL, P.CTRL_ERR_HALT | P.CTRL_RESET),
        ("write", base + P.REG_IMEM_PTR, 0),
    ])
    w32 = P.words32(prog.prog)
    for i in range(0, len(w32), 2 * P.LOAD_CHUNK):
        P._abs_batch(client, [("write", base + P.REG_IMEM_DATA, w) for w in w32[i:i + 2 * P.LOAD_CHUNK]])
        if progress:
            progress(min(len(w32), i + 2 * P.LOAD_CHUNK) // 2, len(w32) // 2)
    cnt, total, st_v = P._abs_batch(client, [
        ("read", base + P.REG_IMEM_CNT), ("read", base + P.REG_IMEM_SUM), ("read", base + P.REG_STATUS)])
    if cnt != prog.insn_count or total != prog.imem_sum or P.PcsStatus(st_v).imem_phase:
        raise P.PcsError(f"I-mem doğrulama hatası: CNT={cnt}/{prog.insn_count}, "
                         f"SUM=0x{total:08X}/0x{prog.imem_sum:08X}")
    P._abs_batch(client, [("write", base + P.REG_ENTRY, prog.entry)])
    t0 = P._abs_batch(client, [("read", base + P.REG_TIMER)])[0]
    P._abs_batch(client, [("write", base + P.REG_CTRL, P.CTRL_ERR_HALT | P.CTRL_RUN)])  # SNAP_EN = 0
    return t0 & M32


def stop(client, pcs_base: int):
    P._abs_batch(client, [("write", (pcs_base & M32) + P.REG_CTRL, P.CTRL_ERR_HALT | P.CTRL_STOP)])


# ---------------------------------------------------------------------------- ARINC çözümü
@dataclass
class Pulse:
    t0: int
    t1: int
    bit: int             # 1: HIGH, 0: LOW, -1: HIGH ve LOW birlikte (hata)


@dataclass
class Word:
    t0: int
    t1: int
    bits: list[int]
    value: int | None    # 32 bit tamamsa kelime

    @property
    def label(self) -> str:
        return f"{self.value & 0xFF:03o}" if self.value is not None else "?"

    @property
    def parity_ok(self) -> bool:
        return self.value is not None and bin(self.value).count("1") % 2 == 1


def pulses(cap: Capture, ch: int, i0: int = 0, i1: int | None = None) -> list[Pulse]:
    """Kanalın NULL dışı darbeleri (geçiş indeksleri i0..i1)."""
    out: list[Pulse] = []
    t, ln = cap.t, cap.lines
    i1 = len(t) if i1 is None else i1
    cur, t_on = ST_NULL, None
    for i in range(i0, i1):
        s = (ln[i] >> (2 * ch)) & 3
        if s == cur:
            continue
        if cur != ST_NULL and t_on is not None:
            out.append(Pulse(t_on, t[i], 1 if cur == ST_HIGH else 0 if cur == ST_LOW else -1))
        cur, t_on = s, (t[i] if s != ST_NULL else None)
    return out


def words_from_pulses(ps: list[Pulse], gaps: list[Gap] | None = None) -> list[Word]:
    """Darbe başlangıçları arası > 2,5 bit süresi olunca yeni kelime. Bit süresi = 2 x medyan
    darbe genişliği. Bir kayıp aralığına düşen kelime tamamlanmış sayılmaz."""
    if not ps:
        return []
    widths = sorted(p.t1 - p.t0 for p in ps)
    bit_t = max(1, 2 * widths[len(widths) // 2])
    words: list[Word] = []
    cur: list[Pulse] = []

    def flush():
        if not cur:
            return
        bits = [p.bit for p in cur]
        val = None
        broken = gaps and any(g.t0 <= cur[-1].t1 and g.t1 >= cur[0].t0 for g in gaps)
        if len(bits) == 32 and -1 not in bits and not broken:
            val = 0
            for i, b in enumerate(bits):
                val |= b << ((7 - i) if i < 8 else i)
        words.append(Word(cur[0].t0, cur[-1].t1, bits, val))

    for p in ps:
        if cur and (p.t0 - cur[-1].t0 > 2.5 * bit_t or len(cur) >= 32):
            flush()
            cur = []
        cur.append(p)
    flush()
    return words


def export_csv(cap: Capture, path: str):
    """Geçiş tablosu: göreli µs, ham 32 bit TIMER, genişletilmiş tick, her kanal durumu."""
    names = {ST_NULL: "NULL", ST_HIGH: "HIGH", ST_LOW: "LOW", ST_BOTH: "HIGH+LOW"}
    with cap.lock:
        t = list(cap.t)
        ln = list(cap.lines)
        gaps = list(cap.gaps)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("t_us;timer_hex;tick;" + ";".join(cap.channels) + "\n")
        gi = 0
        for ti, li in zip(t, ln):
            while gi < len(gaps) and gaps[gi].t1 <= ti:
                g = gaps[gi]
                f.write(f"{cap.to_us(g.t0):.3f};;;OKUNAMADI {g.lost} kayıt -> {cap.to_us(g.t1):.3f} us\n")
                gi += 1
            f.write(f"{cap.to_us(ti):.3f};{ti & M32:08X};{ti};"
                    + ";".join(names[chan_state(li, c)] for c in range(cap.k)) + "\n")
