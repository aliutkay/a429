"""RX hat yakalama: program, kayıt biçimi, kayıp tespiti, TIMER birleştirme ve ARINC çözümü."""
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

from a429 import linecap as LC  # noqa: E402
from a429 import pcs_test as P  # noqa: E402
from a429.linecap_sim import ArincTraffic, RingWriter, SimPcs  # noqa: E402

BASE = 0x41000000
CLK = 50e6


class FakeClient:
    """AxilClient yerine: SimPcs'e (elle ilerleyen saat) erişir. Her D-mem kelimesi okuması
    UART süresi kadar, her istek gidiş-dönüş süresi kadar FPGA zamanını ilerletir."""

    def __init__(self, pcs: SimPcs, word_ticks: int = 0, rtt_ticks: int = 0):
        self.pcs, self.word_ticks, self.rtt_ticks = pcs, word_ticks, rtt_ticks

    def _rd(self, a):
        if a - self.pcs.base >= P.REG_DMEM_BASE:
            self.pcs.advance(self.word_ticks)
        return self.pcs.read(a)

    def batch(self, steps, quiet=False):
        self.pcs.advance(self.rtt_ticks)
        out = []
        for st in steps:
            if st["op"] == "read":
                out.append(self._rd(st["addr"]))
            else:
                self.pcs.write(st["addr"], st["value"])
                out.append(None)
        return out

    def read_burst(self, addr, count, inc=True, quiet=True):
        self.pcs.advance(self.rtt_ticks)
        return [self._rd(addr + 4 * i) for i in range(count)]


def _setup(k=1, timer0=0, word_ticks=0, rtt_ticks=0, traffic=None):
    pcs = SimPcs(BASE, clk_hz=CLK, clock="manual", timer0=timer0, traffic_kw=traffic or {})
    cl = FakeClient(pcs, word_ticks, rtt_ticks)
    prog = LC.build_program([0x40004004 + 0x100 * i for i in range(k)])
    t0 = LC.load_and_run(cl, BASE, prog)
    cap = LC.Capture(k=k, channels=[f"RX{i}" for i in range(k)], clk_hz=CLK)
    rd = LC.CaptureReader(cl, BASE, prog, cap, use_periodic=False,
                          host_clock=lambda: pcs.tick / CLK, start_timer=t0)
    return pcs, cl, prog, cap, rd


@pytest.fixture(autouse=True)
def _record_truth(monkeypatch):
    """RingWriter.edge çağrılarını kaydet (gerçek olay listesi)."""
    orig = RingWriter.edge

    def edge(self, timer_raw, lines):
        if lines != self.prev_lines:
            self.truth.append((timer_raw, lines))
        orig(self, timer_raw, lines)
    monkeypatch.setattr(RingWriter, "truth", [], raising=False)
    monkeypatch.setattr(RingWriter, "edge", edge)

    def init(self, *a, __orig=RingWriter.__init__, **kw):
        __orig(self, *a, **kw)
        self.truth = []
    monkeypatch.setattr(RingWriter, "__init__", init)


def _expected(writer, timer0, shift):
    """Gerçek olayları decoder'ın verdiği zaman çözünürlüğüne indir (genişletilmiş tick)."""
    return list(writer.truth)          # SimPcs genişletilmiş TIMER verir (timer0 + tick)


def _decoded(cap):
    return list(zip(cap.t, cap.lines))


def test_program_fits_and_assembles():
    for k in range(1, 5):
        prog = LC.build_program([0x40004004 + 0x100 * i for i in range(k)])
        assert prog.insn_count <= 96
        assert prog.capacity == 512 and prog.k == k
        s, db = LC.layout(k)
        assert s == 2 * (k - 1) and db + 2 * k == 15
    with pytest.raises(ValueError):
        LC.layout(5)


def test_ring_writer_layout_rules():
    w = RingWriter(1, 256)
    t = 1000
    for i in range(500):
        t += 250 + (i % 7) * 3
        w.edge(t, (i % 3))
    # her 32'lik sınırda bir zaman işareti başlar, hiçbir işaret sınırı aşmaz
    for h in range(0, len(w.halves) - 2, LC.SYNC):
        assert w.halves[h] & 0xC000 == 0x8000
    for h, v in enumerate(w.halves):
        if v != LC.PAD and v & 0xC000 == 0x8000:
            assert h % LC.SYNC <= LC.SYNC - 3


def test_no_loss_matches_truth_exactly():
    pcs, cl, prog, cap, rd = _setup(k=1)
    for _ in range(400):
        pcs.advance(int(CLK * 0.0005))
        rd.step()
    w = pcs.writer
    assert len(w.truth) > 1000 and cap.lost == 0 and not cap.gaps
    exp = _expected(w, 0, 0)
    got = _decoded(cap)
    # zaman işaretleri ve deltalar birlikte her olayı tam tick'iyle verir
    assert got[:len(exp)] == exp[:len(got)] and len(got) >= len(exp) - 64


@pytest.mark.parametrize("k", [2, 3, 4])
def test_multi_channel_quantised(k):
    pcs, cl, prog, cap, rd = _setup(k=k, traffic={"bit_rate": [100_000, 12_500, 100_000, 12_500][:k]})
    for _ in range(300):
        pcs.advance(int(CLK * 0.0005))
        rd.step()
    s = prog.shift
    exp = [((t >> s) << s, L) for t, L in _expected(pcs.writer, 0, s)]
    got = _decoded(cap)
    # zaman işareti kayıtları tam TIMER'i taşır: çözünürlüğe indirerek karşılaştır
    got_q = [((t >> s) << s, L) for t, L in got]
    n = min(len(exp), len(got_q))
    assert n > 300 and got_q[:n] == exp[:n]
    assert {LC.chan_state(L, c) for _, L in got for c in range(k)} >= {LC.ST_NULL, LC.ST_HIGH, LC.ST_LOW}


@pytest.mark.parametrize("tr", [
    {"burst": (8, 12), "idle_us": (15_000, 40_000)},     # gruplar halkadan büyük, aralarda boşluk
    {"burst": (8, 12), "idle_us": (100, 400)},           # hat neredeyse %100 dolu
], ids=["bursts", "saturated"])
def test_loss_is_detected_and_bounded(tr):
    # yoğun trafik + yavaş UART: halka taşar
    word_ticks = int(CLK * 90 / 921600)
    pcs, cl, prog, cap, rd = _setup(k=1, word_ticks=word_ticks, rtt_ticks=int(CLK * 0.001), traffic=tr)
    for _ in range(200):
        pcs.advance(int(CLK * 0.002))
        rd.step()
    w = pcs.writer
    assert cap.gaps and cap.lost > 0
    exp = _expected(w, 0, 0)
    got = _decoded(cap)
    got_d = dict(got)
    # 1) kayıp aralığı dışındaki her gerçek olay aynen çözülmüş
    last = got[-1][0]
    checked = 0
    for t, L in exp:
        if t > last:
            break
        g = next((g for g in cap.gaps if g.t0 < t < g.t1), None)
        if g is None:
            assert got_d.get(t) == L, f"t={t}"
            checked += 1
    assert checked > 500
    # 2) her aralık gerçekten okunamayan olaylar içerir ve uçları sağlam olaylardır
    for g in cap.gaps:
        assert g.lost > 0 and g.t1 > g.t0
        assert g.t1 in got_d and (g.t0 in got_d or g.t0 == rd.dec.origin)   # ilk aralık: başlangıç
        inside = [t for t, _ in exp if g.t0 < t < g.t1]
        assert inside and not any(t in got_d for t in inside)
    # 3) aralıklar dışında uydurma olay yok
    exp_d = dict(exp)
    for t, L in got:
        assert exp_d.get(t) == L


def test_timer_wrap_is_stitched():
    timer0 = 0xFFFFFFFF - int(CLK * 0.05)        # 50 ms sonra TIMER sarar
    pcs, cl, prog, cap, rd = _setup(k=1, timer0=timer0)
    for _ in range(300):
        pcs.advance(int(CLK * 0.0005))
        rd.step()
    got = _decoded(cap)
    ts = [t for t, _ in got]
    assert ts == sorted(ts) and ts[0] < 2 ** 32 < ts[-1]
    # ham değerler ve sıra gerçekle aynı
    w = pcs.writer
    assert got == w.truth[:len(got)]


def test_long_idle_over_wrap():
    """Hiç kenar olmadan TIMER birkaç kez sarar; sonraki kenarlar doğru yere konur."""
    tr = {"burst": (1, 1), "idle_us": (100_000_000, 100_000_000)}   # 100 s boşluk
    pcs, cl, prog, cap, rd = _setup(k=1, traffic=tr)
    for _ in range(10):
        pcs.advance(int(CLK * 0.001))
        rd.step()
    first = len(cap.t)
    step = int(CLK * 0.5)
    for _ in range(int(101 / 0.5)):              # PC her 0,5 s'de bir R4 / TIMER okur
        pcs.advance(step)
        rd.step()
    for _ in range(20):
        pcs.advance(int(CLK * 0.001))
        rd.step()
    assert len(cap.t) > first
    w = pcs.writer
    exp = _expected(w, 0, 0)
    assert _decoded(cap)[:len(exp)] == exp[:len(cap.t)]
    assert cap.t[-1] > 2 ** 32                  # 50 MHz'de TIMER ~86 s'de sarar


def test_arinc_words_are_decoded():
    pcs, cl, prog, cap, rd = _setup(k=1)
    for _ in range(200):
        pcs.advance(int(CLK * 0.0005))
        rd.step()
    words = LC.words_from_pulses(LC.pulses(cap, 0), cap.gaps)
    sent = [w for c, t, w in pcs.traffic.words if c == 0 and t < cap.t[-1] - CLK * 0.001]
    got = [w.value for w in words if w.value is not None]
    assert len(sent) > 5 and got[:len(sent)] == sent
    assert all(w.parity_ok for w in words if w.value is not None)


def test_csv_export(tmp_path):
    pcs, cl, prog, cap, rd = _setup(k=2)
    for _ in range(40):
        pcs.advance(int(CLK * 0.0005))
        rd.step()
    p = tmp_path / "cap.csv"
    LC.export_csv(cap, str(p))
    lines = p.read_text(encoding="utf-8").splitlines()
    assert lines[0] == "t_us;timer_hex;tick;RX0;RX1" and len(lines) == len(cap.t) + 1


def test_sim_client_end_to_end():
    """--sim: SimClient'in PCS'si gerçek zamanlı; okuyucu thread'i veri toplar."""
    import threading
    import time
    from a429.sim import SimClient
    sc = SimClient(num_rx=2)
    sc.pcs.uart_baud = 0
    amap = sc.address_map()
    pcs_e = next(e for e in amap if e["kind"] == "cmd_seq")
    prog = LC.build_program([sc.ip["base"] + 0x4004])
    LC.load_and_run(sc, pcs_e["base"], prog)
    cap = LC.Capture(k=1, channels=["RX0"], clk_hz=50e6)
    rd = LC.CaptureReader(sc, pcs_e["base"], prog, cap)
    th = threading.Thread(target=rd.run, daemon=True)
    th.start()
    time.sleep(0.6)
    rd.stop_ev.set()
    th.join(2)
    assert len(cap.t) > 50 and cap.now and cap.now >= cap.t[-1]
