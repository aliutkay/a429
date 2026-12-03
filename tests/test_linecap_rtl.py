"""RX hat yakalama programının gerçek cmd_seq RTL'inde doğrulanması (Icarus Verilog).

Testbench: cmd_seq (axil-studio/hdl/cmd_seq/rtl) + alt bus'ta gecikmeli bir STATUS slave'i (bit 12
HIGH, bit 13 LOW) + ARINC 429 uyarımı. TIMER, sarmayı da sınamak için 0xFFFF0000'den başlatılır.
cmd_seq her kaydı D-mem'e yazıp R4'ü artırdıkça testbench o kaydı yazdırır; test:
  * kayıtları `CaptureDecoder` ile çözüp uyarımla durum durum karşılaştırır,
  * kenar ile kayıt zamanı arasındaki gecikmeyi (zaman çözünürlüğü) ölçer,
  * aynı olayları Python kopyası `RingWriter`'a verip kayıt dizisinin birebir aynı olduğunu sınar.

cmd_seq RTL'i: AXIL_STUDIO_DIR ortam değişkeni ya da yan klasördeki axil-studio deposu.
"""
import bisect
import os
import shutil
import subprocess
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

from a429 import linecap as LC  # noqa: E402
from a429.linecap_sim import ArincTraffic, RingWriter  # noqa: E402


def _studio_rtl():
    for root in (os.environ.get("AXIL_STUDIO_DIR"), os.path.join(os.path.dirname(os.path.dirname(HERE)), "axil-studio")):
        if root:
            d = os.path.join(root, "hdl", "cmd_seq", "rtl")
            if os.path.isfile(os.path.join(d, "cmd_seq.v")):
                return [os.path.join(d, "cmd_seq.v"), os.path.join(d, "cmd_seq_core.v")]
    return None


RTL = _studio_rtl()
pytestmark = pytest.mark.skipif(not (RTL and shutil.which("iverilog") and shutil.which("vvp")),
                                reason="cmd_seq RTL (axil-studio) ya da Icarus Verilog yok")

TIMER0 = 0xFFFF0000
# kenar yolunun ve kanal okumalarının en uzun süresi için üst sınır (çevrim, alt bus gecikmesi 3)
MERGE_K = {1: 60, 2: 200, 3: 280, 4: 360}
CLK = 50e6

TB = r"""
`timescale 1ns/1ps
module tb;
    parameter LAT = 3;
    reg clk = 0, rst_n = 0;
    always #10 clk = !clk;

    reg  [31:0] s_awaddr = 0, s_wdata = 0, s_araddr = 0;
    reg         s_awvalid = 0, s_wvalid = 0, s_arvalid = 0;
    wire        s_awready, s_wready, s_bvalid, s_arready, s_rvalid;
    wire [1:0]  s_bresp, s_rresp;
    wire [31:0] s_rdata;

    wire        m_awvalid, m_wvalid, m_bready, m_arvalid, m_rready;
    wire [31:0] m_awaddr, m_wdata, m_araddr;
    wire [2:0]  m_awprot, m_arprot;
    wire [3:0]  m_wstrb;
    reg         m_bvalid = 0, m_arready = 0, m_rvalid = 0;
    reg  [31:0] m_rdata = 0;
    wire [7:0]  ev_out;
    wire        irq;

    cmd_seq #(.IMEM_AW(9), .DMEM_AW(8)) dut (
        .S_AXI_ACLK(clk), .S_AXI_ARESETN(rst_n),
        .S_AXI_AWVALID(s_awvalid), .S_AXI_AWREADY(s_awready), .S_AXI_AWADDR(s_awaddr), .S_AXI_AWPROT(3'd0),
        .S_AXI_WVALID(s_wvalid), .S_AXI_WREADY(s_wready), .S_AXI_WDATA(s_wdata), .S_AXI_WSTRB(4'hF),
        .S_AXI_BVALID(s_bvalid), .S_AXI_BREADY(1'b1), .S_AXI_BRESP(s_bresp),
        .S_AXI_ARVALID(s_arvalid), .S_AXI_ARREADY(s_arready), .S_AXI_ARADDR(s_araddr), .S_AXI_ARPROT(3'd0),
        .S_AXI_RVALID(s_rvalid), .S_AXI_RREADY(1'b1), .S_AXI_RDATA(s_rdata), .S_AXI_RRESP(s_rresp),
        .M_AXI_AWVALID(m_awvalid), .M_AXI_AWREADY(1'b1), .M_AXI_AWADDR(m_awaddr), .M_AXI_AWPROT(m_awprot),
        .M_AXI_WVALID(m_wvalid), .M_AXI_WREADY(1'b1), .M_AXI_WDATA(m_wdata), .M_AXI_WSTRB(m_wstrb),
        .M_AXI_BVALID(m_bvalid), .M_AXI_BREADY(m_bready), .M_AXI_BRESP(2'b00),
        .M_AXI_ARVALID(m_arvalid), .M_AXI_ARREADY(m_arready), .M_AXI_ARADDR(m_araddr), .M_AXI_ARPROT(m_arprot),
        .M_AXI_RVALID(m_rvalid), .M_AXI_RREADY(m_rready), .M_AXI_RDATA(m_rdata), .M_AXI_RRESP(2'b00),
        .i_sys_halt(1'b0), .i_sys_run(1'b0), .i_ev(8'd0), .o_ev(ev_out), .o_irq(irq)
    );

    // ---- alt bus: STATUS slave'i (LAT çevrim gecikme), yazmalara OKAY
    reg [7:0] lines = 0;
    reg [31:0] st_addr [0:3];
    reg [31:0] ra; reg [7:0] rcnt = 0; reg rbusy = 0;
    integer c;
    function [31:0] status_of(input [31:0] a);
        begin
            status_of = 32'h0000_0001;
            for (c = 0; c < 4; c = c + 1)
                if (a == st_addr[c]) status_of = 32'h0000_0001 | ({30'd0, lines[2*c+1], lines[2*c]} << 12);
        end
    endfunction
    always @(posedge clk) begin
        m_arready <= 0;
        if (m_rvalid && m_rready) m_rvalid <= 0;
        if (!rbusy && !m_rvalid && m_arvalid && !m_arready) begin
            m_arready <= 1; ra <= m_araddr; rbusy <= 1; rcnt <= LAT;
        end else if (rbusy) begin
            if (rcnt == 0) begin m_rdata <= status_of(ra); m_rvalid <= 1; rbusy <= 0; end
            else rcnt <= rcnt - 1;
        end
        if (m_awvalid && m_wvalid && !m_bvalid) m_bvalid <= 1;
        else if (m_bvalid && m_bready) m_bvalid <= 0;
    end

    // ---- üst port yazma
    task wr(input [31:0] a, input [31:0] d);
        begin
            @(negedge clk); s_awaddr = a; s_wdata = d; s_awvalid = 1; s_wvalid = 1;
            @(posedge clk); while (!(s_awready && s_wready)) @(posedge clk);
            @(negedge clk); s_awvalid = 0; s_wvalid = 0;
            repeat (4) @(posedge clk);
        end
    endtask

    // ---- uyarım ve izleme
    reg [63:0] pm [0:511];
    reg [31:0] st_cyc [0:65535];
    reg [7:0]  st_l   [0:65535];
    integer n_prog, n_stim, i, si = 0;
    reg [31:0] cyc = 0; reg running = 0;
    reg [31:0] r4_prev = 0;
    wire [31:0] r4 = dut.core_regs[32*4 +: 32];
    reg [31:0] w;

    always @(posedge clk) begin
        if (running) begin
            cyc <= cyc + 1;
            if (si < n_stim && cyc == st_cyc[si]) begin
                lines <= st_l[si];
                $display("E %08h %02h", dut.timer, st_l[si]);
                si <= si + 1;
            end
        end
        if (r4 != r4_prev) begin
            w = dut.dmem[(r4_prev >> 1) & 255];
            $display("H %0d %04h", r4_prev, r4_prev[0] ? w[31:16] : w[15:0]);
            r4_prev <= r4_prev + 1;
        end
    end

    initial begin
        if (!$value$plusargs("NPROG=%d", n_prog)) n_prog = 0;
        if (!$value$plusargs("NSTIM=%d", n_stim)) n_stim = 0;
        $readmemh("prog.hex", pm);
        $readmemh("stim_c.hex", st_cyc);
        $readmemh("stim_l.hex", st_l);
        $readmemh("st.hex", st_addr);
        repeat (3) @(posedge clk); rst_n = 1; repeat (3) @(posedge clk);
        wr(32'h20, 0);
        for (i = 0; i < n_prog; i = i + 1) begin wr(32'h24, pm[i][31:0]); wr(32'h24, pm[i][63:32]); end
        wr(32'h10, `ENTRY);
        @(negedge clk); dut.timer = 32'hFFFF0000;
        wr(32'h08, 32'h41);
        running = 1;
        wait (si == n_stim);
        repeat (3000) @(posedge clk);
        $display("T %08h", dut.timer);
        $finish;
    end
endmodule
"""


def _run_rtl(tmp_path, k, lat=3, traffic=None):
    st = [0x40014004 + 0x100 * i for i in range(k)]
    prog = LC.build_program(st)
    tr = ArincTraffic(k, CLK, seed=7, start_tick=2000, **(traffic or {"burst": (1, 3), "idle_us": (60, 300)}))
    ev = tr.events_until(int(CLK * 0.004))
    (tmp_path / "prog.hex").write_text("\n".join(f"{w:016x}" for _, w, _ in prog.prog) + "\n")
    (tmp_path / "stim_c.hex").write_text("\n".join(f"{t:08x}" for t, _ in ev) + "\n")
    (tmp_path / "stim_l.hex").write_text("\n".join(f"{L:02x}" for _, L in ev) + "\n")
    (tmp_path / "st.hex").write_text("\n".join(f"{a:08x}" for a in st + [0] * (4 - k)) + "\n")
    (tmp_path / "tb.v").write_text(TB)
    exe = tmp_path / "tb.vvp"
    subprocess.run(["iverilog", "-g2012", f"-DENTRY={prog.entry}", f"-Ptb.LAT={lat}", "-o", str(exe),
                    str(tmp_path / "tb.v")] + RTL, check=True, cwd=tmp_path)
    r = subprocess.run(["vvp", "-n", str(exe), f"+NPROG={len(prog.prog)}", f"+NSTIM={len(ev)}"],
                       capture_output=True, text=True, cwd=tmp_path, timeout=600)
    halves, stim, t_end = [], [], None
    for ln in r.stdout.splitlines():
        p = ln.split()
        if not p:
            continue
        if p[0] == "H":
            assert int(p[1]) == len(halves)
            halves.append(int(p[2], 16))
        elif p[0] == "E":
            stim.append((int(p[1], 16), int(p[2], 16)))
        elif p[0] == "T":
            t_end = int(p[1], 16)
    assert t_end is not None, r.stdout[-2000:] + r.stderr[-2000:]
    return prog, halves, stim, t_end


@pytest.mark.parametrize("k", [1, 2, 3, 4])
def test_program_on_cmd_seq_rtl(tmp_path, k):
    prog, halves, stim, t_end = _run_rtl(tmp_path, k)
    assert len(stim) > 200 and len(halves) > 200
    # genişletilmiş zaman: TIMER 0xFFFF0000'den başladı, bir kez sardı
    ext = lambda raw: raw + (2 ** 32 if raw < TIMER0 else 0)      # noqa: E731
    now = ext(t_end)
    cap = LC.Capture(k=k, clk_hz=CLK)
    dec = LC.CaptureDecoder(k, cap)
    assert dec.feed(0, halves, now) == len(halves)
    got = list(zip(cap.t, cap.lines))
    assert got[0][1] == 0                                         # başlangıç durumu: NULL
    got = got[1:]
    exp = [(ext(t), L) for t, L in stim]
    s = prog.shift
    MERGE = MERGE_K[k]
    if k == 1:
        # 1) tek kanal: durum dizisi aynı, hiç kenar kaçmadı (ARINC kenarları >= ~2,5 µs arayla)
        assert [L for _, L in got] == [L for _, L in exp]
        delays = [tg - te for (tg, _), (te, _) in zip(got, exp)]
    else:
        # 1) çok kanal: kanallar sırayla okunur ve kenar yolu sürerken gelen yakın kenarlar tek kayıtta
        #    birleşebilir. Kanal başına: kayıttaki durum, o kanalın kayıttan en fazla MERGE çevrim
        #    önceki bir anındaki gerçek durumudur; MERGE'den uzun süren her kanal durumu kaydedilir.
        delays = []
        for c in range(k):
            ce = []                                   # kanalın gerçek geçişleri
            for te, L in exp:
                st = LC.chan_state(L, c)
                if not ce or ce[-1][1] != st:
                    ce.append((te, st))
            cg = []
            for tg, L in got:
                st = LC.chan_state(L, c)
                if not cg or cg[-1][1] != st:
                    cg.append((tg, st))
            ts = [t for t, _ in ce]
            for tg, st in cg:
                i = bisect.bisect_right(ts, tg + (1 << s)) - 1
                ok = [te for te, se in ce[max(0, i - 6):i + 1] if se == st and te >= tg - MERGE]
                ok += [te for te, se in ce[max(0, i - 6):i + 1] if se == st and te <= tg and
                       (ce.index((te, se)) + 1 >= len(ce) or ce[ce.index((te, se)) + 1][0] > tg - MERGE)]
                assert ok, f"kanal {c} t={tg}: durum {st} o sırada yok"
                delays.append(tg - max(t for t in ok if t <= tg + (1 << s)))
            gt = {}
            for tg, st in cg:
                gt.setdefault(st, []).append(tg)
            for j, (te, st) in enumerate(ce):
                dur = (ce[j + 1][0] if j + 1 < len(ce) else now) - te
                hit = any(te - (1 << s) <= tg <= te + MERGE for tg in gt.get(st, []))
                if dur >= MERGE:
                    assert hit, f"kanal {c} t={te}: {dur} çevrim süren durum {st} kaydedilmedi"
    # 2) gecikme: kayıt zamanı - kenar zamanı (S kaydırmasıyla bir q birimi aşağı yuvarlanabilir)
    assert min(delays) > -(1 << s)
    print(f"\nK={k}: {len(exp)} kenar, gecikme {min(delays)}..{max(delays)} çevrim "
          f"(50 MHz: {max(delays) * 20} ns), {len(halves)} kayıt")
    # 3) Python kopyası aynı kayıt dizisini üretir
    w = RingWriter(k)
    for t, L in [(cap.t[0], cap.lines[0])] + got:
        w.edge(t, L)
    assert w.halves == halves
    # 4) TIMER sarması geçildi
    assert cap.t[0] < 2 ** 32 < cap.t[-1]


def test_slow_status_bus(tmp_path):
    """Yavaş alt bus (10 çevrim gecikme) gecikmeyi büyütür ama kenar kaybettirmez."""
    prog, halves, stim, t_end = _run_rtl(tmp_path, 1, lat=10)
    cap = LC.Capture(k=1, clk_hz=CLK)
    dec = LC.CaptureDecoder(1, cap)
    dec.feed(0, halves, t_end + 2 ** 32)
    assert [L for L in cap.lines[1:]] == [L for _, L in stim]
