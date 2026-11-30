"""A429 test platformu teknik raporunun şekillerini ve sayısal verisini üretir.

Tüm sayılar uygulamanın kendi hesap motorundan (a429.model.compute, a429.txcfg.compute_tx)
alınır; böylece rapor ile uygulama arasında fark oluşamaz.

Kullanım (repo kökünden):
    py tools/elec_doc/gen_figures.py
Çıktı:
    docs/teknik_rapor/fig/*.svg   (rapordaki şekiller, vektör)
    docs/teknik_rapor/data/sonuclar.json   (rapor tablolarının verisi)
PDF'i de üretmek için: py tools/elec_doc/build_doc.py
"""
from __future__ import annotations

import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, ROOT)

import matplotlib  # noqa: E402
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import FancyBboxPatch, Polygon, Rectangle  # noqa: E402

from a429.model import ROW_PULSE, ConfigInputs, compute, _edge  # noqa: E402
from a429.txcfg import compute_tx  # noqa: E402

OUT = os.path.join(ROOT, "docs", "teknik_rapor")
FIG = os.path.join(OUT, "fig")
DATA = os.path.join(OUT, "data")
HS, LS, LSW = "High Speed (100k)", "Low Speed (12.5k)", "Low Speed (12-14.5k)"

# Okabe–Ito renk paleti (renk körlüğüne dayanıklı, gri tonda da ayırt edilir)
INK = "#1A1A1A"
GREY = "#7F7F7F"
LIGHT = "#BFBFBF"
BLUE = "#0072B2"
VERM = "#D55E00"
GREEN = "#009E73"
ORANGE = "#E69F00"
PURPLE = "#CC79A7"
CASE = {"MIN": VERM, "NOM": BLUE, "MAX": GREEN}
CASE_TXT = {"MIN": r"$P_{\min}$", "NOM": "NOM", "MAX": r"$P_{\max}$"}
FULL_W = 6.3          # inç, rapor metin genişliği (~16 cm)

plt.rcParams.update({
    "font.family": "STIXGeneral",
    "mathtext.fontset": "stix",
    "font.size": 9,
    "axes.labelsize": 9,
    "axes.titlesize": 9,
    "legend.fontsize": 7.5,
    "xtick.labelsize": 8,
    "ytick.labelsize": 8,
    "axes.linewidth": 0.6,
    "xtick.major.width": 0.6,
    "ytick.major.width": 0.6,
    "xtick.direction": "in",
    "ytick.direction": "in",
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": False,
    "lines.linewidth": 1.2,
    "legend.frameon": False,
    "svg.fonttype": "path",
    "figure.dpi": 150,
})


def save(fig, name):
    fig.savefig(os.path.join(FIG, name), bbox_inches="tight", pad_inches=0.02)
    plt.close(fig)


def dim(ax, x0, x1, y, text, color=INK, dy=0.0, va="bottom", fs=8, lw=0.7, side=None):
    """Ölçü oku: x0 ile x1 arasında çift yönlü ok ve etiketi (kısa oklarda etiket yana alınır)."""
    ax.annotate("", (x0, y), (x1, y), arrowprops=dict(arrowstyle="<|-|>", color=color, lw=lw,
                                                      shrinkA=0, shrinkB=0, mutation_scale=6))
    span = abs(ax.get_xlim()[1] - ax.get_xlim()[0])
    if side == "right" or (side is None and abs(x1 - x0) < 0.07 * span):
        ax.text(max(x0, x1) + 0.008 * span, y, text, ha="left", va="center", fontsize=fs, color=color)
    else:
        ax.text((x0 + x1) / 2, y + dy, text, ha="center", va=va, fontsize=fs, color=color)


def panel(ax, label):
    ax.text(0.0, 1.02, label, transform=ax.transAxes, ha="left", va="bottom", fontsize=9)


# ------------------------------------------------------------------ Şekil 1: ölçüm tanımları
def fig_definitions():
    """[R6] s. 12 şeklinin ölçekli karşılığı (HS nominal)."""
    tr = tf = 1.5
    X, Y, A = 5.0, 10.0, 10.0
    Tr, Tf = tr / 0.8, tf / 0.8
    fig, ax = plt.subplots(figsize=(FULL_W, 2.9))
    ax.plot([-1.2, 0, Tr, X, X + Tf, Y, Y + 0.7], [0, 0, A, A, 0, 0, -0.7 / Tr * A], color=INK, lw=1.4)
    for lv in (0.1, 0.9):
        ax.axhline(lv * A, color=LIGHT, lw=0.6, ls=(0, (3, 3)), zorder=0)
    ax.set_yticks([0, 0.1 * A, 0.9 * A, A], ["0", r"$0.1A$", r"$0.9A$", r"$A$"])
    for x in (0, X, Y):
        ax.axvline(x, color=VERM, lw=0.6, ls=(0, (4, 2)), zorder=0)
    pts = [(0.1 * Tr, 0.1 * A), (0.9 * Tr, 0.9 * A), (X + 0.1 * Tf, 0.9 * A), (X + 0.9 * Tf, 0.1 * A)]
    for x, y in pts:
        ax.plot([x, x], [y, -1.3], color=GREY, lw=0.5)
    ax.plot(*zip(*pts), "o", ms=3.2, color=GREY, zorder=3)
    ax.plot([0, X, Y], [0, A, 0], "s", ms=4, color=VERM, zorder=3)
    ax.set_xlim(-1.4, Y + 0.9)
    dim(ax, 0, Y, A + 2.9, r"$Y$ : bit süresi", VERM, dy=0.25)
    dim(ax, 0, X, A + 1.3, r"$X$ : ½ bit süresi", VERM, dy=0.25)
    dim(ax, 0.1 * Tr, 0.9 * Tr, -1.3, r"$t_r$", GREY, dy=-0.35, va="top")
    dim(ax, X + 0.1 * Tf, X + 0.9 * Tf, -1.3, r"$t_f$", GREY, dy=-0.35, va="top")
    dim(ax, 0, Tr, -3.6, r"$T_r = t_r/k$", BLUE, dy=-0.35, va="top")
    dim(ax, X, X + Tf, -3.6, r"$T_f = t_f/k$", BLUE, dy=-0.35, va="top")
    for x, t in ((0, r"$t_{R0}$"), (X, r"$t_{F0}$"), (Y, r"$t_{R0}'$")):
        ax.text(x + 0.08, A + 4.6, t, ha="left", va="center", color=VERM)
    ax.set_ylim(-5.6, A + 5.3)
    ax.set_xlabel(r"$t$ (µs)")
    ax.set_ylabel(r"$V_{\mathrm{DIFF}}$")
    ax.spines["left"].set_bounds(0, A)
    save(fig, "f01_olcum_tanimlari.svg")


# ------------------------------------------------------------------ Şekil 2: bipolar RZ
def fig_bipolar():
    ci = ConfigInputs(profile=HS, tx_profile=HS)
    d = compute_tx(ci)["single"]["NOM"]
    Tr, Tf, X, B, A = d["Tr"], d["Tf"], d["line_x"], d["line_b"], d["vdiff"]
    bits = [1, 0, 1, 1, 0]
    xs, ys = [-3.0], [0.0]
    for k, b in enumerate(bits):
        t0, lv = k * B, (A if b else -A)
        xs += [t0, t0 + Tr, t0 + X, t0 + X + Tf]
        ys += [0, lv, lv, 0]
    xs.append(len(bits) * B + 4 * B)
    ys.append(0)
    fig, ax = plt.subplots(figsize=(FULL_W, 2.3))
    ax.plot(xs, ys, color=INK, lw=1.2)
    for k, b in enumerate(bits):
        ax.text(k * B + B / 2, A + 3.0, str(b), ha="center", fontsize=9)
        if k:
            ax.axvline(k * B, color=LIGHT, lw=0.5, ls=(0, (2, 2)), zorder=0)
    ax.set_xlim(-3, 9 * B + 1)
    dim(ax, 0, X, A + 1.0, r"$X$", VERM, dy=0.3, side="right")
    dim(ax, 0, B, -A - 2.3, r"$Y$", INK, dy=-0.4, va="top")
    dim(ax, 5 * B, 9 * B, 2.0, r"paketler arası boşluk $\geq 4\,Y$ (NULL)", GREEN, dy=0.4)
    ax.set_yticks([-A, 0, A], ["LO  −10 V", "NULL  0 V", "HI  +10 V"])
    ax.set_xlim(-3, 9 * B + 1)
    ax.set_ylim(-A - 6, A + 5)
    ax.set_xlabel(r"$t$ (µs)")
    save(fig, "f02_bipolar_rz.svg")


# ------------------------------------------------------------------ Şekil 3: sinyal zinciri
def fig_chain():
    fig, ax = plt.subplots(figsize=(FULL_W, 1.45))
    ax.set_axis_off()
    blocks = [
        ("ARINC-429\nhattı", r"$V_{\mathrm{DIFF}}(t)$"),
        ("Hat alıcı\n(HI-8591)", r"$V_1$, $V_N$ eşikleri"),
        ("Yayılım\ngecikmesi", r"$t_{\mathrm{PLH}}$, $t_{\mathrm{PHL}}$"),
        ("Çıkış\nrampası", r"$t_{\mathrm{rr}}$, $t_{\mathrm{fr}}$"),
        ("FPGA giriş\ntamponu", r"$v = V_t / V_{\mathrm{CC}}$"),
        ("Örnekleme\nve sayaç", r"$f \pm \mathrm{ppm}$"),
        ("RX çözücü", "bit süresi\nsınırları"),
    ]
    n, w, gap, h = len(blocks), 0.118, 0.026, 0.42
    x0 = (1 - (n * w + (n - 1) * gap)) / 2
    centers = []
    for i, (title, sub) in enumerate(blocks):
        x = x0 + i * (w + gap)
        ax.add_patch(FancyBboxPatch((x, 0.42), w, h, boxstyle="round,pad=0.004,rounding_size=0.012",
                                    fc="#F4F4F4", ec=INK, lw=0.6, transform=ax.transAxes))
        ax.text(x + w / 2, 0.42 + h * 0.66, title, ha="center", va="center", fontsize=7.6, transform=ax.transAxes)
        ax.text(x + w / 2, 0.42 + h * 0.22, sub, ha="center", va="center", fontsize=7, color=GREY,
                transform=ax.transAxes)
        centers.append(x + w / 2)
        if i:
            ax.annotate("", (x, 0.63), (x - gap, 0.63), xycoords="axes fraction",
                        arrowprops=dict(arrowstyle="-|>", color=INK, lw=0.6, mutation_scale=6))

    def brace(i0, i1, text, color):
        xa, xb = centers[i0] - w / 2, centers[i1] + w / 2
        ax.plot([xa, xa, xb, xb], [0.34, 0.29, 0.29, 0.34], color=color, lw=0.7, transform=ax.transAxes)
        ax.text((xa + xb) / 2, 0.24, text, ha="center", va="top", fontsize=7.5, color=color, transform=ax.transAxes)

    brace(0, 1, r"eşik etkisi $E_r$, $E_f$", VERM)
    brace(2, 4, r"kenar gecikmesi $D_r$, $D_f$", BLUE)
    brace(5, 6, r"kuantalama $\lfloor\cdot\rfloor$, $\lceil\cdot\rceil$", GREEN)
    ax.set_ylim(0.1, 0.9)
    save(fig, "f03_sinyal_zinciri.svg")


# ------------------------------------------------------------------ Şekil 4–5: RX eşik modeli
def fig_rx_threshold(prof, name):
    r = compute(ConfigInputs(profile=prof))
    fig, axs = plt.subplots(3, 1, figsize=(FULL_W, 5.6), sharex=True)
    tmax = max(r.single[c]["tend"] for c in r.single)
    for ax, (lab, c) in zip(axs, (("(a)", "MIN"), ("(b)", "NOM"), ("(c)", "MAX"))):
        d = r.single[c]
        A, Tr, Tf, th, fs = d["A"], d["Tr"], d["Tf"], d["th"], d["fs"]
        col = CASE[c]
        ax.set_xlim(-0.01 * tmax, tmax)
        ax.plot([0, Tr, fs, fs + Tf, d["tend"]], [0, A, A, 0, 0], color=col, lw=1.3)
        for v, s in ((d["V1"], r"$V_1$"), (d["VN"], r"$V_N$")):
            ax.axhline(v, color=GREY, lw=0.6, ls=(0, (4, 2)), zorder=0)
            ax.text(tmax * 1.005, v, f"{s} = {v:g} V", va="center", ha="left", fontsize=7.5, color=GREY)
        ax.plot([0, th], [0, A], "s", ms=3.5, color=col, zorder=3)
        ax.plot([d["ton"], d["toff"]], [d["V1"], d["VN"]], "o", ms=3.2, color=INK, zorder=3)
        dim(ax, 0, th, 1.30 * A, rf"$X = {th:g}$ µs", col, dy=0.03 * A, fs=7.5)
        dim(ax, 0, d["ton"], d["V1"] + 0.09 * A, r"$|E_r|$", VERM, dy=0.02 * A, fs=7.5)
        dim(ax, fs, d["toff"], d["VN"] + 0.09 * A, r"$E_f$", VERM, dy=0.02 * A, fs=7.5)
        lo, hi = -0.42 * A, -0.12 * A
        ax.plot([0, d["oon"], d["oon"], d["ooff"], d["ooff"], d["tend"]], [lo, lo, hi, hi, lo, lo], color=INK, lw=1.0)
        dim(ax, d["oon"], d["ooff"], hi + 0.035 * A, rf"$P = {d['ow']:.3f}$ µs", INK, dy=0.0, fs=7.5)
        if d["don"] > 0:
            dim(ax, d["ton"], d["oon"], lo - 0.09 * A, r"$D_r$", BLUE, dy=-0.04 * A, va="top", fs=7)
        if d["doff"] > 0:
            dim(ax, d["toff"], d["ooff"], lo - 0.09 * A, r"$D_f$", BLUE, dy=-0.04 * A, va="top", fs=7)
        ax.set_ylim(-0.75 * A, 1.5 * A)
        ax.set_ylabel(r"$V_{\mathrm{DIFF}}$ (V)")
        ax.spines["left"].set_bounds(0, A)
        ax.set_yticks([0, A], ["0", f"{A:g}"])
        panel(ax, f"{lab} {CASE_TXT[c]}:  $A = {A:g}$ V,  $t_r = {d['tr']:g}$ µs,  $t_f = {d['tf']:g}$ µs,  "
                  f"$D_r = {d['don']:.3f}$ µs,  $D_f = {d['doff']:.3f}$ µs")
    axs[-1].set_xlabel(r"$t$ (µs) — başlangıç: giriş yükselen rampasının başı ($t_{R0} = 0$)")
    fig.subplots_adjust(hspace=0.42)
    save(fig, name)


# ------------------------------------------------------------------ Şekil 6: kenar gecikmesi
def fig_edge_delay():
    fig, ax = plt.subplots(figsize=(FULL_W * 0.72, 2.6))
    ts = [i * 0.5 for i in range(0, 161)]
    curves = ((1000, 0.6734, True, VERM, r"$G_r$: $t_P = 1000$ ns, $v = 0.673$"),
              (600, 0.4242, True, BLUE, r"$G_r$: $t_P = 600$ ns, $v = 0.424$"),
              (0, 0.2204, True, GREEN, r"$G_r$: $t_P = 0$, $v = 0.220$"),
              (0, 0.6734, False, PURPLE, r"$G_f$: $t_P = 0$, $v = 0.673$"))
    for tp, v, rising, col, lab in curves:
        ax.plot(ts, [_edge(tp, t, v, rising) for t in ts], color=col, lw=1.2, label=lab)
    ax.axvspan(0, 50, color="#000000", alpha=0.05, lw=0)
    ax.text(25, 1080, r"HI-8591: $t_{\mathrm{rr}}, t_{\mathrm{fr}} \in [0, 50]$ ns", ha="center", fontsize=7.5, color=GREY)
    ax.set_xlabel(r"alıcı çıkış geçiş süresi $t$ (ns, %10–%90)")
    ax.set_ylabel(r"$G$ (ns)")
    ax.set_xlim(0, 80)
    ax.set_ylim(-20, 1150)
    ax.legend(loc="center right", handlelength=1.6)
    save(fig, "f06_kenar_gecikmesi.svg")


# ------------------------------------------------------------------ Şekil 7: pulse bütçesi
def fig_budget():
    fig, axs = plt.subplots(2, 3, figsize=(FULL_W, 4.3), sharey="row")
    for row, (prof, ptxt) in enumerate(((HS, "HS"), (LS, "LS 12.5 kbps"))):
        r = compute(ConfigInputs(profile=prof)).rows
        th, er, ef = r["½ Bit Time (µs)"], r["Rising Edge eşik etkisi (µs)"], r["Falling Edge eşik etkisi (µs)"]
        dr = r["Rising Edge gecikmesi: Receiver giriş eşiği → FPGA (µs)"]
        df = r["Falling Edge gecikmesi: Receiver giriş eşiği → FPGA (µs)"]
        for i, c in enumerate(("MIN", "NOM", "MAX")):
            ax = axs[row][i]
            steps = [(r"$T_{1/2}$", th[i]), (r"$E_r$", er[i]), (r"$E_f$", ef[i]), (r"$D_f$", df[i]), (r"$-D_r$", -dr[i])]
            acc = 0.0
            for k, (lab, v) in enumerate(steps):
                base = acc if k else 0.0
                ax.bar(k, v, bottom=base, width=0.62, color=(GREY if k == 0 else (BLUE if v >= 0 else VERM)),
                       edgecolor=INK, lw=0.4)
                if k and abs(v) > 1e-9:
                    ax.text(k, max(base, base + v) + 0.02 * th[2], f"{v:+.3f}", ha="center", va="bottom", fontsize=6.5,
                            rotation=90)
                acc += v
                if k < len(steps) - 1:
                    ax.plot([k + 0.31, k + 0.69], [acc, acc], color=GREY, lw=0.4)
            ax.bar(len(steps), acc, width=0.62, color=CASE[c], edgecolor=INK, lw=0.4)
            ax.text(len(steps), acc + 0.02 * th[2], f"{acc:.3f}", ha="center", va="bottom", fontsize=7)
            ax.set_xticks(range(len(steps) + 1), [s[0] for s in steps] + [r"$P$"])
            ax.tick_params(axis="x", length=0)
            ax.set_ylim(0, max(th[2], r[ROW_PULSE][2]) * 1.32)
            panel(ax, f"({'abcdef'[row * 3 + i]}) {ptxt}, {CASE_TXT[c]}")
        axs[row][0].set_ylabel("süre (µs)")
    fig.subplots_adjust(hspace=0.45, wspace=0.12)
    save(fig, "f07_pulse_butcesi.svg")


# ------------------------------------------------------------------ Şekil 8: pulse–null kabul bölgesi
def fig_null_region():
    fig, axs = plt.subplots(1, 2, figsize=(FULL_W, 2.9))
    for ax, (prof, lab) in zip(axs, ((HS, "(a) HS"), (LS, "(b) LS 12.5 kbps"))):
        r = compute(ConfigInputs(profile=prof))
        tx = compute_tx(ConfigInputs(profile=prof, tx_profile=prof))
        f = r.vars["clk_mhz"]
        v = {k: r.vars[k] / f for k in ("min_pulse", "max_pulse", "min_bit", "max_bit", "min_null", "max_null")}
        p0, p1, b0, b1 = v["min_pulse"], v["max_pulse"], v["min_bit"], v["max_bit"]
        # Donanımın kabul bölgesi: min_pulse ≤ P ≤ max_pulse ve min_bit ≤ P + N < max_bit
        ax.add_patch(Polygon([(p0, b0 - p0), (p1, b0 - p1), (p1, b1 - p1), (p0, b1 - p0)], closed=True,
                             fc=BLUE, alpha=0.16, ec=BLUE, lw=0.9, label="çözücünün kabul bölgesi"))
        # Fiziksel zarf (ε ve ppm eklenmeden): P ∈ [Pmin, Pmax], B ∈ [Bmin, Bmax]
        P = r.rows[ROW_PULSE]
        B = r.rows["Receiver çıkışı Bit Time (µs)"]
        ax.add_patch(Polygon([(P[0], B[0] - P[0]), (P[2], B[0] - P[2]), (P[2], B[2] - P[2]), (P[0], B[2] - P[0])],
                             closed=True, fc=INK, alpha=0.22, ec=INK, lw=0.6, label="fiziksel zarf (ε, ppm hariç)"))
        # Varsayımsal sabit Null penceresi
        ax.add_patch(Rectangle((p0, v["min_null"]), p1 - p0, v["max_null"] - v["min_null"], fill=False, ec=VERM,
                               lw=0.9, ls=(0, (4, 2)), label="varsayımsal sabit NULL sınırı"))
        tp, tb, tn = (x / f for x in tx["nom_clk"])
        ax.plot(tp, tn, "v", color=INK, ms=5, label="verici nominal değeri")
        ax.set_xlabel(r"ölçülen HIGH/LOW süresi $P$ (µs)")
        ax.set_ylabel(r"ölçülen NULL süresi $N$ (µs)")
        ax.set_xlim(p0 - 0.08 * (p1 - p0), p1 + 0.08 * (p1 - p0))
        ax.set_ylim(0, v["max_null"] * 1.12)
        panel(ax, lab)
    h, l = axs[0].get_legend_handles_labels()
    fig.legend(h, l, loc="lower center", ncol=2, fontsize=7.5, handlelength=1.6, bbox_to_anchor=(0.5, -0.16))
    fig.subplots_adjust(wspace=0.32)
    save(fig, "f08_pulse_null_bolgesi.svg")


# ------------------------------------------------------------------ Şekil 9: TX hattı
def fig_tx():
    fig, axs = plt.subplots(2, 2, figsize=(FULL_W, 3.9), sharex="col", gridspec_kw={"height_ratios": [1, 2.6]})
    for col_i, (prof, ptxt) in enumerate(((HS, "HS"), (LS, "LS 12.5 kbps"))):
        tx = compute_tx(ConfigInputs(profile=prof, tx_profile=prof))
        d0 = tx["single"]["NOM"]
        fp = d0["fpga_p"]
        tend = max(tx["single"][c]["x_end"] + tx["single"][c]["Tf"] for c in tx["single"]) * 1.08
        top, ax = axs[0][col_i], axs[1][col_i]
        top.plot([0, 0, fp, fp, tend], [0, 1, 1, 0, 0], color=INK, lw=1.1)
        top.set_yticks([0, 1])
        top.set_ylabel("TX1IN")
        panel(top, f"({'ab'[col_i]}) {ptxt}: FPGA çıkışı ve hat")
        for c in ("MIN", "NOM", "MAX"):
            d = tx["single"][c]
            A, Tr, Tf, r0, f0 = d["vdiff"], d["Tr"], d["Tf"], d["x_start"], d["x_end"]
            ax.plot([0, r0, r0 + Tr, f0, f0 + Tf, tend], [0, 0, A, A, 0, 0], color=CASE[c], lw=1.1,
                    label=rf"{c}: $X_{{\mathrm{{line}}}} = {d['line_x']:.3f}$ µs")
            ax.plot([d["ton_10"], d["toff_10"]], [0.1 * A, 0.9 * A], "o", ms=2.8, color=CASE[c])
        ax.set_xlim(-0.02 * tend, tend)
        d = tx["single"]["NOM"]
        dim(ax, d["x_start"], d["x_end"], 11.8, r"$X_{\mathrm{line}}$", BLUE, dy=0.2, fs=7.5)
        ax.set_ylim(-0.5, 14.5)
        ax.set_ylabel(r"$V_{\mathrm{DIFF}}$ (V)")
        ax.set_xlabel(r"$t$ (µs) — başlangıç: TX1IN yükselen kenarı")
        ax.legend(loc="lower center", fontsize=6.8, handlelength=1.4)
        ax.set_xlim(-0.02 * tend, tend)
    fig.subplots_adjust(hspace=0.12, wspace=0.26)
    save(fig, "f09_tx_hat.svg")


# ------------------------------------------------------------------ blok diyagram yardımcıları
def box(ax, x, y, w, h, title, sub=None, fc="#F4F4F4", ec=INK, fs=7.6, lw=0.6, bold=False):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.0,rounding_size=0.8",
                                fc=fc, ec=ec, lw=lw))
    if sub:
        two = "\n" in sub
        ax.text(x + w / 2, y + h * (0.74 if two else 0.64), title, ha="center", va="center", fontsize=fs,
                fontweight="bold" if bold else "normal")
        ax.text(x + w / 2, y + h * (0.33 if two else 0.28), sub, ha="center", va="center", fontsize=fs - 0.8,
                color=GREY, linespacing=1.25)
    else:
        ax.text(x + w / 2, y + h / 2, title, ha="center", va="center", fontsize=fs,
                fontweight="bold" if bold else "normal")


def arrow(ax, p0, p1, color=INK, lw=0.7, style="-|>", text=None, tdx=0.0, tdy=0.0, fs=6.8, conn=None):
    ax.annotate("", p1, p0, arrowprops=dict(arrowstyle=style, color=color, lw=lw, mutation_scale=7,
                                            shrinkA=0, shrinkB=0, connectionstyle=conn or "arc3"))
    if text:
        ax.text((p0[0] + p1[0]) / 2 + tdx, (p0[1] + p1[1]) / 2 + tdy, text, ha="center", va="center",
                fontsize=fs, color=GREY)


# ------------------------------------------------------------------ Şekil: IP mimarisi
def fig_ip_arch():
    fig, ax = plt.subplots(figsize=(FULL_W, 4.5))
    ax.set_xlim(0, 100)
    ax.set_ylim(0, 74)
    ax.set_axis_off()
    kw = dict(fs=7.0)
    box(ax, 2, 64, 96, 8.5, "AXI4-Lite arayüzü (AXIL Studio ile üretilir)",
        "94 yazmaç · 64 KB adres alanı · HS / LS / kullanıcı tanımlı yapılandırma · otomatik artan bellek okuma işaretçileri",
        fc="#E8F1F8", ec=BLUE, bold=True, fs=7.4)
    ax.add_patch(FancyBboxPatch((2, 1.5), 96, 59, boxstyle="round,pad=0,rounding_size=1.2", fc="none", ec=GREY,
                                lw=0.6, ls=(0, (4, 2))))
    ax.text(3.5, 58.3, "arinc429_core", fontsize=6.8, color=GREY, va="center")
    arrow(ax, (50, 64), (50, 60.5), color=BLUE)
    # ortak bloklar
    box(ax, 3.5, 42, 18.5, 10, "Reset senkronizörü", "asenkron etkinleşme\nsenkron bırakma", fs=6.8)
    box(ax, 3.5, 24, 18.5, 10, "Zaman damgası", "64 bit, tüm kayıtlarda\nortak zaman tabanı", fs=6.8)
    # TX kanalı
    y = 42
    ax.text(25, y + 12.3, "TX kanalı", fontsize=7.2, fontweight="bold", ha="left")
    tx = [(25, 16, "Paket oluşturucu", "Label · SDI · Data\nSSM · Parity"),
          (44, 15, "Zamanlayıcı", "gecikme · periyot\npaket sayısı"),
          (62, 16, "Gönderici", "HIGH/LOW · NULL\nboşluk süreleri"),
          (81, 15, "Hat zorlama", "HIGH · LOW\nNULL · yüksek emp.")]
    for x, w, t, sub in tx:
        box(ax, x, y, w, 10, t, sub, **kw)
    for (x0, w0, *_), (x1, *_) in zip(tx, tx[1:]):
        arrow(ax, (x0 + w0, y + 5), (x1, y + 5))
    arrow(ax, (96, y + 5), (99.8, y + 5))
    ax.text(99.6, y + 12.3, "tx_high / tx_low / slp →", fontsize=6.2, ha="right", color=GREY)
    # TX BIT kanalı
    y = 24
    ax.text(25, y + 12.3, "TX BIT kanalı (verici geri okuma)", fontsize=7.2, fontweight="bold", ha="left")
    box(ax, 25, y, 34, 10, "TX BIT alıcısı", "RX kanalıyla aynı çözücü zinciri", **kw)
    box(ax, 62, y, 34, 10, "Paket karşılaştırıcı", "WORD_MISMATCH · NO_ECHO\nUNEXPECTED_WORD", **kw)
    arrow(ax, (59, y + 5), (62, y + 5))
    arrow(ax, (70, 42), (70, 34), color=GREY)
    ax.text(71.2, 38.4, "gönderilen paket", fontsize=6.2, color=GREY, ha="left", va="center")
    # RX kanalları
    y = 5
    ax.text(11, y + 12.3, r"RX kanalları RX0 … RX$n$ (en çok 16)", fontsize=7.2, fontweight="bold", ha="left")
    rx = [("Senkronizör", "çok kademeli\nCDC"), ("Bozulma filtresi", "anlık bozulma\nGLITCH_SIZE"),
          ("RX çözücü", "bit süresi\nsınırları"), ("Kayıt birimi", "FREEZE\nDROP_CNT"),
          ("Kayıt bellekleri", "paket · hata\nbit diyagnostik")]
    xs = [11 + i * 17.5 for i in range(5)]
    for (t, sub), x in zip(rx, xs):
        box(ax, x, y, 15, 10, t, sub, **kw)
    for x0, x1 in zip(xs, xs[1:]):
        arrow(ax, (x0 + 15, y + 5), (x1, y + 5))
    ax.text(6.0, y + 5, "rx_high\nrx_low", fontsize=5.8, color=GREY, ha="center", va="center")
    arrow(ax, (8.9, y + 5), (11, y + 5))
    save(fig, "f10_ip_mimari.svg")


# ------------------------------------------------------------------ Şekil: senaryo akışı
def fig_flow():
    fig, ax = plt.subplots(figsize=(FULL_W, 2.55))
    ax.set_xlim(0, 100)
    ax.set_ylim(-11, 33)
    ax.set_axis_off()
    steps = [
        ("Profiller", "ARINC hız profili\nalıcı entegre\nFPGA · line driver\nsaat · tolerans"),
        ("Analiz", "bit süresi\nsınırları\nbozulma sınırları\ntutarlılık denetimi"),
        ("Yazmaçlar", "CUST_PULSE\nCUST_BIT\nCUST_NOISE\nCUST_FILTER"),
        ("Yükleme", "Debug Bridge\nAXI4-Lite\nCFG_APPLY\ngeri okuma kontrolü"),
        ("Yürütme", "geri döngü\nreferans cihaz\notonom periyodik\ntest"),
        ("Sonuç", "paket · hata · bit\nkayıtları\ngeçti / kaldı\nve gerekçesi"),
    ]
    w, gap = 14.0, 2.9
    for i, (t, sub) in enumerate(steps):
        x = 0.5 + i * (w + gap)
        ax.add_patch(FancyBboxPatch((x, 3), w, 26, boxstyle="round,pad=0,rounding_size=0.9",
                                    fc="#E8F1F8" if i in (1, 2) else "#F4F4F4", ec=INK, lw=0.6))
        ax.text(x + w / 2, 25.3, f"{i + 1}. {t}", ha="center", va="center", fontsize=7.0, fontweight="bold")
        ax.text(x + w / 2, 13.0, sub, ha="center", va="center", fontsize=6.0, color="#404040", linespacing=1.35)
        if i:
            arrow(ax, (x - gap, 16), (x, 16))
    x0 = 0.5 + w / 2
    x5 = 0.5 + 5 * (w + gap) + w / 2
    ax.annotate("", (x0, 3), (x5, 3), arrowprops=dict(arrowstyle="-|>", color=VERM, lw=0.8, mutation_scale=7,
                connectionstyle="arc3,rad=-0.10", shrinkA=0, shrinkB=0))
    ax.text(50, -9.5, "senaryo iyileştirme: bileşen, sınır veya test amacı değişikliği", ha="center", fontsize=6.8,
            color=VERM)
    save(fig, "f11_senaryo_akisi.svg")


# ------------------------------------------------------------------ sayısal veri
def scenario_variants():
    """Senaryo parametresi değişiminin RX register değerlerine etkisi (Bölüm 7 tablosu)."""
    base = dict(profile=HS, tx_profile=HS)
    variants = [
        ("Referans: HS, 50 MHz, ε = %5", {}),
        ("Sistem saati 100 MHz", {"clk_mhz": 100.0}),
        ("Test toleransı ε = 0", {"err": 0.0}),
        ("Test toleransı ε = %10", {"err": 0.10}),
        ("½ bit referansı %50 – %50", {"half_ref": "%50 – %50"}),
        ("Hız profili LS 12–14.5 kbps", {"profile": LSW}),
    ]
    rows = []
    for name, kw in variants:
        r = compute(ConfigInputs(**{**base, **kw}))
        v = r.vars
        rows.append({"name": name, "clk": v["clk_mhz"], "min_pulse": v["min_pulse"], "max_pulse": v["max_pulse"],
                     "min_bit": v["min_bit"], "max_bit": v["max_bit"], "gf": v["glitch_filter_size"],
                     "ok": all(ok for _, ok in r.checks)})
    return rows


def dump_data():
    out = {}
    for key, prof in (("HS", HS), ("LS", LS), ("LSW", LSW)):
        ci = ConfigInputs(profile=prof, tx_profile=prof)
        r = compute(ci)
        tx = compute_tx(ci)
        out[key] = {
            "profile": prof,
            "rx_rows": [[k, [None if x is None else round(x, 6) for x in v]] for k, v in r.rows.items()],
            "rx_dur": [[k, round(us, 6), clk] for k, (us, clk) in r.dur.items()],
            "rx_vars": r.vars,
            "rx_checks": [[n, bool(ok)] for n, ok in r.checks],
            "tx_rows": [[k, [round(x, 6) for x in v]] for k, v in tx["rows"].items()],
            "tx_clk": {"pulse": tx["nom_clk"][0], "bit": tx["nom_clk"][1], "null": tx["nom_clk"][2], "gap": tx["gap_clk"]},
        }
    out["scenarios"] = scenario_variants()
    with open(os.path.join(DATA, "sonuclar.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


def main():
    os.makedirs(FIG, exist_ok=True)
    os.makedirs(DATA, exist_ok=True)
    for f in os.listdir(FIG):                       # eski şekilleri temizle
        if f.endswith((".png", ".svg")):
            os.remove(os.path.join(FIG, f))
    fig_definitions()
    fig_bipolar()
    fig_chain()
    fig_rx_threshold(HS, "f04_rx_esik_hs.svg")
    fig_rx_threshold(LS, "f05_rx_esik_ls.svg")
    fig_edge_delay()
    fig_budget()
    fig_null_region()
    fig_tx()
    fig_ip_arch()
    fig_flow()
    dump_data()
    print("Şekiller:", FIG)


if __name__ == "__main__":
    main()
