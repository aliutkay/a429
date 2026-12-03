"""RX hat yakalama için simülasyon: ARINC 429 trafik üreticisi, yakalama programının kayıt yazma
davranışının birebir Python kopyası (`RingWriter`) ve cmd_seq penceresini taklit eden `SimPcs`.

`RingWriter`, `linecap.build_program` çıktısının D-mem'e yazdığı kayıtları aynı sırayla üretir
(zaman işareti, dolgu, delta, iki kayıt / kelime). RTL testi bunu gerçek cmd_seq çıktısıyla
kayıt kayıt karşılaştırır.
"""
from __future__ import annotations

import heapq
import random
import threading
import time

from . import linecap as LC
from . import pcs_test as P

M32 = 0xFFFFFFFF


# ---------------------------------------------------------------------------- trafik
class ArincTraffic:
    """Kanal başına ARINC 429 kelime grupları: `burst` kelime arka arkaya (4 bit boşluk), sonra
    `idle_us` bekleme. Bit 1 HIGH, bit 0 LOW darbesi; darbe yarım bit, kalanı NULL."""

    def __init__(self, k: int, clk_hz: float, bit_rate=100_000, burst=(1, 4), idle_us=(2_000, 20_000),
                 seed: int = 1, start_tick: int = 1000):
        self.k = k
        self.clk = float(clk_hz)
        rates = bit_rate if isinstance(bit_rate, (list, tuple)) else [bit_rate] * k
        self.bit_t = [self.clk / r for r in rates]
        self.burst = burst
        self.idle_us = idle_us
        self.rng = random.Random(seed)
        self.state = [LC.ST_NULL] * k
        self.heap: list[tuple[int, int, int]] = []      # (tick, kanal, durum)
        self.words: list[tuple[int, int, int]] = []     # (kanal, başlangıç tick'i, kelime)
        for c in range(k):
            self._schedule_burst(c, start_tick + self.rng.randint(0, int(self.clk * 1e-3)))

    def _schedule_burst(self, c: int, t0: float):
        bt = self.bit_t[c]
        t = t0
        for _ in range(self.rng.randint(*self.burst)):
            w = self.rng.getrandbits(31)
            w |= (int(bin(w).count("1") % 2 == 0)) << 31            # tek parite
            self.words.append((c, int(t), w))
            bits = [(w >> (7 - i)) & 1 for i in range(8)] + [(w >> n) & 1 for n in range(8, 32)]
            for b in bits:
                heapq.heappush(self.heap, (int(t), c, LC.ST_HIGH if b else LC.ST_LOW))
                heapq.heappush(self.heap, (int(t + bt / 2), c, LC.ST_NULL))
                t += bt
            t += 4 * bt
        idle = self.rng.uniform(*self.idle_us) * 1e-6 * self.clk
        heapq.heappush(self.heap, (int(t + idle), c, -1))               # sonraki grubu planla

    def events_until(self, t_end: int):
        """t_end'e kadar (dahil) değişen hat durumları: (tick, L)."""
        out = []
        while self.heap and self.heap[0][0] <= t_end:
            t, c, s = heapq.heappop(self.heap)
            if s < 0:
                self._schedule_burst(c, t)
                continue
            if self.state[c] == s:
                continue
            self.state[c] = s
            L = 0
            for i, st in enumerate(self.state):
                L |= st << (2 * i)
            if out and out[-1][0] == t:
                out[-1] = (t, L)
            else:
                out.append((t, L))
        return out


# ---------------------------------------------------------------------------- program kopyası
class RingWriter:
    """Yakalama programının kayıt yazma davranışı (R4, D-mem halka tamponu)."""

    def __init__(self, k: int, dmem_words: int = 256):
        self.k = k
        self.shift, self.db = LC.layout(k)
        self.nw = dmem_words
        self.dmem = [0] * dmem_words
        self.r4 = 0
        self.q_prev = 0          # R5
        self.word = 0            # R8
        self.prev_lines = None   # R2
        self.halves: list[int] = []   # test için: yazılan tüm kayıtlar sırayla

    def _put(self, v: int):
        v &= 0xFFFF
        idx = (self.r4 >> 1) & (self.nw - 1)
        if self.r4 & 1:
            self.word = (self.word | (v << 16)) & M32
        else:
            self.word = v
        self.dmem[idx] = self.word
        self.halves.append(v)
        self.r4 = (self.r4 + 1) & M32

    def edge(self, timer_raw: int, lines: int):
        """TIMER = `timer_raw` anında hat durumu `lines` (L) oldu."""
        if lines == self.prev_lines:
            return
        self.prev_lines = lines
        t = timer_raw & M32
        q = t >> self.shift
        delta = (q - self.q_prev) & M32
        self.q_prev = q
        if (self.r4 & (LC.SYNC - 1)) == 0 or delta >= (1 << self.db):
            while (self.r4 & (LC.SYNC - 1)) >= LC.SYNC - 2:
                self._put(LC.PAD)
            self._put(LC.ANCHOR | lines)
            self._put(t & 0xFFFF)
            self._put(t >> 16)
        else:
            self._put((lines << self.db) | delta)


# ---------------------------------------------------------------------------- cmd_seq penceresi
class SimPcs:
    """Simülatör için cmd_seq: CSR'ler, I-mem yükleme, TIMER, R4 ve D-mem penceresi.

    Yüklenen programdaki RD komutlarından kanal sayısını bulur; çalışırken `ArincTraffic`
    olaylarını `RingWriter` ile D-mem'e yazar. `clock="host"` gerçek zamanlı, `"manual"` ise
    `advance()` ile ilerler (testler). `uart_baud` > 0 ise D-mem okumaları UART süresi kadar bekler
    (kaybın simülatörde de görülebilmesi için)."""

    def __init__(self, base: int, clk_hz: float = 50e6, dmem_aw: int = 8, imem_aw: int = 9,
                 clock: str = "host", timer0: int = 0, uart_baud: int = 0, rtt_s: float = 0.0,
                 traffic_kw: dict | None = None):
        self.base = base & M32
        self.clk = float(clk_hz)
        self.dmem_aw, self.imem_aw = dmem_aw, imem_aw
        self.clock = clock
        self.timer0 = timer0 & M32
        self.uart_baud = uart_baud
        self.rtt_s = rtt_s
        self.traffic_kw = dict(traffic_kw or {})
        self.lock = threading.RLock()
        self.imem: list[int] = []
        self.imem_ptr = 0
        self._half = None
        self.imem_sum = 0
        self.entry = 0
        self.running = False
        self.writer: RingWriter | None = None
        self.traffic: ArincTraffic | None = None
        self.tick = 0                      # genişletilmiş zaman (TIMER = timer0 + tick)
        self._host0 = time.monotonic()
        self.status_addrs: list[int] = []

    # ---- zaman
    def _now_tick(self) -> int:
        if self.clock == "host":
            return int((time.monotonic() - self._host0) * self.clk)
        return self.tick

    def advance(self, ticks: int):
        with self.lock:
            self.tick += int(ticks)
            self._run_until(self.tick)

    def _sync(self):
        if self.clock == "host":
            with self.lock:
                self.tick = self._now_tick()
                self._run_until(self.tick)

    def _run_until(self, t: int):
        if not self.running or self.traffic is None:
            return
        for tk, L in self.traffic.events_until(t):
            self.writer.edge(self.timer0 + tk, L)

    def timer(self) -> int:
        return (self.timer0 + self.tick) & M32

    # ---- program
    def _start(self):
        addrs = []
        for w in self.imem:
            f = P.decode_fields(w)
            if f["op"] == P.OPS["RD"] and f["imm"] not in addrs:
                addrs.append(f["imm"])
        self.status_addrs = addrs or [0]
        k = max(1, min(LC.MAX_CHANNELS, len(self.status_addrs)))
        self.writer = RingWriter(k, 1 << self.dmem_aw)
        self.traffic = ArincTraffic(k, self.clk, start_tick=self.tick + 100, **self.traffic_kw)
        self.running = True

    # ---- erişim
    def owns(self, addr: int) -> bool:
        return 0 <= ((addr & M32) - self.base) < 0x10000

    def read(self, addr: int) -> int:
        self._sync()
        off = (addr & M32) - self.base
        with self.lock:
            if off >= P.REG_DMEM_BASE:
                if self.uart_baud:
                    time.sleep(90.0 / self.uart_baud)
                i = (off - P.REG_DMEM_BASE) >> 2
                if self.writer is None or i >= len(self.writer.dmem):
                    return 0
                return self.writer.dmem[i]
            if self.uart_baud and self.rtt_s:
                time.sleep(self.rtt_s)
            if off == P.REG_ID:
                return 0x5EC00200
            if off == P.REG_CAPS:
                return self.imem_aw | (self.dmem_aw << 8) | (16 << 16)
            if off == P.REG_STATUS:
                return 1 if self.running else 2
            if off == P.REG_IMEM_CNT:
                return len(self.imem)
            if off == P.REG_IMEM_SUM:
                return self.imem_sum & M32
            if off == P.REG_TIMER:
                return self.timer()
            if off == P.REG_ENTRY:
                return self.entry
            if off == LC.REG_R4:
                return self.writer.r4 if self.writer else 0
            return 0

    def write(self, addr: int, value: int):
        self._sync()
        off = (addr & M32) - self.base
        value &= M32
        with self.lock:
            if off == P.REG_CTRL:
                if value & P.CTRL_STOP:
                    self.running = False
                if value & P.CTRL_RESET:
                    self.running = False
                if value & P.CTRL_RUN:
                    self._start()
            elif off == P.REG_IMEM_PTR:
                self.imem, self.imem_ptr, self._half, self.imem_sum = [], value, None, 0
            elif off == P.REG_IMEM_DATA:
                self.imem_sum = (self.imem_sum + value) & M32
                if self._half is None:
                    self._half = value
                else:
                    self.imem.append(self._half | (value << 32))
                    self._half = None
            elif off == P.REG_ENTRY:
                self.entry = value
            elif off >= P.REG_DMEM_BASE and self.writer is not None:
                i = (off - P.REG_DMEM_BASE) >> 2
                if i < len(self.writer.dmem):
                    self.writer.dmem[i] = value

    def map_entry(self, name: str = "PCS") -> dict:
        return {"name": name, "kind": "cmd_seq", "base": self.base, "window": 0x10000, "parent": ""}
