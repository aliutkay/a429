"""ARINC 429 elektriksel hesap dokümanının şekillerini ve sayısal tablolarını üretir.

Tüm sayılar uygulamanın kendi hesap motorundan (a429.model.compute, a429.txcfg.compute_tx)
alınır; böylece doküman ile uygulama arasında fark oluşamaz.

Kullanım (repo kökünden):
    py tools/elec_doc/gen_figures.py
Çıktı: docs/elektriksel_hesaplar/fig/*.png ve docs/elektriksel_hesaplar/sayilar.md
"""
from __future__ import annotations

import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, ROOT)

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

from a429.model import ROW_PULSE as ROW_P, ConfigInputs, compute, _edge  # noqa: E402
from a429.txcfg import compute_tx  # noqa: E402

OUT = os.path.join(ROOT, "docs", "elektriksel_hesaplar")
FIG = os.path.join(OUT, "fig")
HS, LS = "High Speed (100k)", "Low Speed (12.5k)"
COL = {"MIN": "#C0392B", "NOM": "#1F6FB2", "MAX": "#1E8449"}
plt.rcParams.update({"font.size": 9, "axes.grid": True, "grid.alpha": 0.3, "figure.dpi": 130})


def save(fig, name):
    fig.tight_layout()
    fig.savefig(os.path.join(FIG, name), bbox_inches="tight")
    plt.close(fig)


# ------------------------------------------------------------------ 1. ARINC 429 ölçüm tanımları
def fig_definitions():
    """[R6] s. 12 şeklinin ölçekli karşılığı (HS nominal): tr/tf %10–%90, X ve Y geçiş başlarından."""
    tr, tf, X, Y, A = 1.5, 1.5, 5.0, 10.0, 10.0
    Tr, Tf = tr / 0.8, tf / 0.8
    fig, ax = plt.subplots(figsize=(9, 4.2))
    ax.plot([-1.5, 0, Tr, X, X + Tf, Y, Y + 0.6], [0, 0, A, A, 0, 0, -0.6 / Tr * A], color="#1F3864", lw=1.8)
    for lv, lab in ((0.1, "%10"), (0.9, "%90")):
        ax.axhline(lv * A, color="grey", lw=0.7, ls=":")
        ax.text(-1.6, lv * A, lab, ha="right", va="center", fontsize=8)
    ax.text(-1.6, 0, "%0", ha="right", va="center", fontsize=8); ax.text(-1.6, A, "%100", ha="right", va="center", fontsize=8)
    for x in (0, X, Y):
        ax.axvline(x, color="#C0392B", lw=0.8, ls="--")
    for x in (0.1 * Tr, 0.9 * Tr, X + 0.1 * Tf, X + 0.9 * Tf):
        ax.axvline(x, color="grey", lw=0.6)
    ax.plot([0.1 * Tr, 0.9 * Tr, X + 0.1 * Tf, X + 0.9 * Tf], [0.1 * A, 0.9 * A, 0.9 * A, 0.1 * A], "o", color="grey", ms=4)
    ax.plot([0, X, Y], [0, A, 0], "s", color="#C0392B", ms=5)
    arr = lambda x0, x1, y, t, c, dy=0.45: (ax.annotate("", (x0, y), (x1, y), arrowprops=dict(arrowstyle="<->", color=c)),
                                            ax.text((x0 + x1) / 2, y + dy, t, ha="center", fontsize=8, color=c))
    arr(0, Y, A + 2.6, "1 bit time Y: yükselen rampanın başı → sonraki bitin rampa başı", "#C0392B")
    arr(0, X, A + 1.2, "½ bit time X: yükselen rampanın başı (%0) → düşen rampanın başı (%100)", "#C0392B")
    arr(0.1 * Tr, 0.9 * Tr, -1.4, "tr (%10→%90)", "#555555", dy=-1.0)
    arr(X + 0.1 * Tf, X + 0.9 * Tf, -1.4, "tf (%90→%10)", "#555555", dy=-1.0)
    arr(0, Tr, -3.6, "Tr = tr / 0.8", "#1F6FB2", dy=-1.0)
    arr(X, X + Tf, -3.6, "Tf = tf / 0.8", "#1F6FB2", dy=-1.0)
    ax.set_xlim(-3.2, Y + 1.0); ax.set_ylim(-5.6, A + 4.0)
    ax.set_xlabel("Zaman (µs) – HS nominal: Y = 10 µs, X = 5 µs, tr = tf = 1.5 µs"); ax.set_ylabel("VDIFF (V)")
    ax.set_title("Şekil 1 – ARINC 429 Standart ölçüm tanımları ([R6] s. 12): kare = X/Y referansı, daire = tr/tf noktaları")
    save(fig, "f1_olcum_tanimlari.png")


# ------------------------------------------------------------------ 2. ARINC 429 dalga formu
def fig_waveform():
    ci = ConfigInputs(profile=HS, tx_profile=HS)
    d = compute_tx(ci)["single"]["NOM"]
    Tr, Tf, X, B, A = d["Tr"], d["Tf"], d["line_x"], d["line_b"], d["vdiff"]
    bits = [1, 0, 1, 1, 0]
    # t0 = her bitin yükselen rampasının başı; X ve Y bu noktadan ölçülür ([R6] s. 12, ARINC 429 Standart)
    xs, ys = [-3.0], [0.0]
    for k, b in enumerate(bits):
        t0 = k * B
        lv = A if b else -A
        xs += [t0, t0 + Tr, t0 + X, t0 + X + Tf]
        ys += [0, lv, lv, 0]
    xs.append(len(bits) * B + 4 * B); ys.append(0)
    fig, ax = plt.subplots(figsize=(9, 3.4))
    ax.plot(xs, ys, color="#1F3864", lw=1.6)
    for y, lab in ((A, "HI  +10 V"), (0, "NULL 0 V"), (-A, "LO  −10 V")):
        ax.axhline(y, color="grey", lw=0.6, ls=":")
        ax.text(-1.2, y, lab, ha="right", va="center", fontsize=8)
    for k in range(len(bits)):
        ax.text(k * B + B / 2, A + 2.2, str(bits[k]), ha="center", fontsize=10, fontweight="bold")
    ax.annotate("", (0, -A - 2), (B, -A - 2), arrowprops=dict(arrowstyle="<->"))
    ax.text(B / 2, -A - 3.6, "Y = 1 bit (10 µs)", ha="center", fontsize=8)
    ax.annotate("", (0, A + 0.8), (X, A + 0.8), arrowprops=dict(arrowstyle="<->", color="#C0392B"))
    ax.text(X + 0.6, A + 0.8, "X = ½ bit (rampa başı → rampa başı)", ha="left", va="center", color="#C0392B", fontsize=8)
    ax.annotate("", (5 * B, 1.5), (9 * B, 1.5), arrowprops=dict(arrowstyle="<->", color="#1E8449"))
    ax.text(7 * B, 2.6, "Word Gap ≥ 4 bit NULL", ha="center", color="#1E8449", fontsize=8)
    ax.set_xlim(-14, 9 * B + 2); ax.set_ylim(-A - 5, A + 4.5)
    ax.set_xlabel("Zaman (µs)"); ax.set_ylabel("VDIFF = A − B (V)")
    ax.set_title("Şekil 2 – ARINC 429 bipolar RZ dalga formu (HS, nominal, HI-8597 eğimi 1.5 µs)")
    save(fig, "f2_dalga_formu.png")


# ------------------------------------------------------------------ 2. RX eşik geçişleri
def fig_rx_threshold(prof, name, title):
    r = compute(ConfigInputs(profile=prof))
    fig, axs = plt.subplots(3, 1, figsize=(9, 7.2), sharex=True)
    tmax = max(r.single[c]["tend"] for c in r.single)
    for ax, c in zip(axs, ("MIN", "NOM", "MAX")):
        d = r.single[c]
        A, Tr, Tf, th = d["A"], d["Tr"], d["Tf"], d["th"]
        fs = d["fs"]
        xa = [0, Tr, fs, fs + Tf, d["tend"]]
        ya = [0, A, A, 0, 0]
        ax.plot(xa, ya, color=COL[c], lw=1.6, label=f"Giriş VDIFF (A = {A:g} V)")
        ax.axhline(d["V1"], color="#8E44AD", ls="--", lw=0.8)
        ax.axhline(d["VN"], color="#D68910", ls="--", lw=0.8)
        ax.text(0.60 * tmax, d["V1"] + 0.25, f"V1 = {d['V1']:g} V", va="bottom", fontsize=7, color="#8E44AD")
        ax.text(0.60 * tmax, d["VN"] + 0.25, f"VN = {d['VN']:g} V", va="bottom", fontsize=7, color="#D68910")
        ax.plot([d["ton"], d["toff"]], [d["V1"], d["VN"]], "o", color="black", ms=4)
        # X (ARINC 429 Standart): yükselen rampanın başından (hs = 0) düşen rampanın başına (fs)
        hs = d["hs"]
        ax.plot([hs, hs + th], [0.0, A], "s", color=COL[c], ms=4)
        ax.annotate("", (hs, 0.75 * A), (hs + th, 0.75 * A), arrowprops=dict(arrowstyle="<->", color=COL[c]))
        ax.text(hs + th / 2, 0.75 * A + 0.3, f"X = {th:g} µs", ha="center", fontsize=7, color=COL[c])
        lo = -3.0
        ax.plot([0, d["oon"], d["oon"], d["ooff"], d["ooff"], d["tend"]], [lo, lo, lo + 2.2, lo + 2.2, lo, lo],
                color="black", lw=1.3, label="FPGA'da görülen RX çıkışı")
        ax.annotate("", (d["oon"], lo + 2.9), (d["ooff"], lo + 2.9), arrowprops=dict(arrowstyle="<->"))
        ax.text((d["oon"] + d["ooff"]) / 2, lo + 3.4, f"P = {d['ow']:.3f} µs", ha="center", fontsize=8)
        ax.set_ylim(-4, A + 2)
        ax.set_ylabel("V")
        ax.set_title(f"{c}: X = {th:g} µs, tr = {d['tr']:g} µs, tf = {d['tf']:g} µs, "
                     f"Dr = {d['don']:.3f} µs, Df = {d['doff']:.3f} µs", fontsize=8.5)
        ax.legend(loc="center right", fontsize=7)
    axs[-1].set_xlabel("Zaman (µs) – 0 = giriş yükselen rampasının başlangıcı · kare: X'in ölçüm noktaları (rampa başları)")
    fig.suptitle(title, fontsize=10)
    save(fig, name)


# ------------------------------------------------------------------ 3. Alıcı çıkış gecikme fonksiyonu
def fig_edge_delay():
    fig, ax = plt.subplots(figsize=(8, 3.6))
    ts = [i * 0.5 for i in range(0, 161)]           # 0 … 80 ns çıkış geçiş süresi (10–90 %)
    for tp, v, col, lab in ((1000, 0.6734, "#C0392B", "tP = 1000 ns, v = 0.673 (yükselen)"),
                            (600, 0.4242, "#1F6FB2", "tP = 600 ns, v = 0.424 (yükselen)"),
                            (0, 0.2204, "#1E8449", "tP = 0 ns, v = 0.220 (yükselen)"),
                            (0, 0.6734, "#8E44AD", "tP = 0 ns, v = 0.673 (düşen)")):
        rising = "yükselen" in lab
        ax.plot(ts, [_edge(tp, t, v, rising) for t in ts], color=col, lw=1.5, label=lab)
    ax.axvspan(0, 50, color="grey", alpha=0.08)
    ax.text(25, 940, "HI-8591 trr / tfr aralığı 0…50 ns", ha="center", fontsize=8)
    ax.set_xlabel("Alıcı çıkış geçiş süresi t (10–90 %, ns)")
    ax.set_ylabel("G (ns)")
    ax.set_title("Şekil 5 – Eşik anından FPGA algılamasına gecikme G(tP, t, v)")
    ax.legend(fontsize=7, loc="center right")
    save(fig, "f5_kenar_gecikmesi.png")


# ------------------------------------------------------------------ 4. Pulse bütçesi (şelale)
def fig_budget(prof, name, title):
    r = compute(ConfigInputs(profile=prof)).rows
    th, er, ef = r["½ Bit Time (µs)"], r["Rising Edge eşik etkisi (µs)"], r["Falling Edge eşik etkisi (µs)"]
    dr = r["Rising Edge gecikmesi: Receiver giriş eşiği → FPGA (µs)"]
    df = r["Falling Edge gecikmesi: Receiver giriş eşiği → FPGA (µs)"]
    fig, axs = plt.subplots(1, 3, figsize=(10, 3.4), sharey=True)
    for i, (ax, c) in enumerate(zip(axs, ("MIN", "NOM", "MAX"))):
        steps = [("X", th[i]), ("Er", er[i]), ("Ef", ef[i]), ("Df", df[i]), ("−Dr", -dr[i])]
        acc = 0.0
        for k, (lab, v) in enumerate(steps):
            ax.bar(k, v, bottom=acc if k else 0, color="#1F6FB2" if v >= 0 else "#C0392B", width=0.6)
            ax.text(k + 0.33, acc + v / 2, f"{v:+.3f}", ha="left", va="center", fontsize=7)
            acc += v
        ax.bar(len(steps), acc, color=COL[c], width=0.6)
        ax.text(len(steps), acc, f"P = {acc:.3f}", ha="center", va="bottom", fontsize=8, fontweight="bold")
        ax.set_xticks(range(len(steps) + 1), [s[0] for s in steps] + ["P"])
        ax.set_xlim(-0.5, len(steps) + 0.9)
        ax.set_title(c, pad=14)
    axs[0].set_ylabel("µs")
    axs[0].set_ylim(0, max(th[2], r[ROW_P][2]) * 1.15)
    fig.suptitle(title, fontsize=10)
    save(fig, name)


# ------------------------------------------------------------------ 5. Clock pencereleri
def fig_windows(prof, name, title):
    r = compute(ConfigInputs(profile=prof))
    tx = compute_tx(ConfigInputs(profile=prof, tx_profile=prof))
    mhz = 50.0
    rows = [("Pulse", "min_pulse", "max_pulse", tx["nom_clk"][0]),
            ("Bit", "min_bit", "max_bit", tx["nom_clk"][1]),
            ("Null", "min_null", "max_null", tx["nom_clk"][2])]
    fig, ax = plt.subplots(figsize=(9, 2.6))
    for i, (lab, lo, hi, txv) in enumerate(rows):
        a, b = r.vars[lo] / mhz, r.vars[hi] / mhz
        ax.barh(i, b - a, left=a, height=0.45, color="#AED6F1", edgecolor="#1F6FB2")
        ax.text(a, i + 0.33, f"{r.vars[lo]} clk", ha="center", fontsize=7)
        ax.text(b, i + 0.33, f"{r.vars[hi]} clk", ha="center", fontsize=7)
        ax.plot(txv / mhz, i, "v", color="#C0392B", ms=8)
    ax.plot([], [], "v", color="#C0392B", label="TX'in ürettiği nominal değer")
    ax.set_yticks(range(len(rows)), [r_[0] for r_ in rows])
    ax.set_xlim(0, r.vars["max_bit"] / mhz * 1.06)
    ax.set_ylim(-0.6, len(rows) - 0.2)
    ax.set_xlabel("µs (50 MHz)")
    ax.legend(fontsize=7, loc="lower right")
    ax.set_title(title, fontsize=10)
    save(fig, name)


# ------------------------------------------------------------------ 6. TX zinciri
def fig_tx(prof, name, title):
    tx = compute_tx(ConfigInputs(profile=prof, tx_profile=prof))
    fig, axs = plt.subplots(2, 1, figsize=(9, 4.8), sharex=True, gridspec_kw={"height_ratios": [1, 2]})
    d0 = tx["single"]["NOM"]
    fp, fb = d0["fpga_p"], d0["fpga_b"]
    axs[0].plot([0, 0, fp, fp, fb], [0, 1, 1, 0, 0], color="#1F6FB2", lw=1.5)
    axs[0].set_yticks([0, 1]); axs[0].set_ylabel("TX1IN")
    axs[0].set_title("FPGA çıkışı (nominal)", fontsize=8.5)
    for c in ("MIN", "NOM", "MAX"):
        d = tx["single"][c]
        A, Tr, Tf = d["vdiff"], d["Tr"], d["Tf"]
        r0, f0 = d["x_start"], d["x_end"]
        axs[1].plot([0, r0, r0 + Tr, f0, f0 + Tf, fb], [0, 0, A, A, 0, 0], color=COL[c], lw=1.4,
                    label=f"{c}: tPLH→%10 = {d['ton_10']:.3f} µs, P_line(%10→%10) = {d['line_p']:.3f} µs, "
                          f"X = {d['line_x']:.3f} µs, Vdiff = {A:g} V")
        axs[1].plot([d["ton_10"], d["toff_10"]], [0.1 * A, 0.9 * A], "o", color=COL[c], ms=4)
    axs[1].set_ylabel("VDIFF (V)")
    axs[1].set_xlabel("Zaman (µs) – 0 = FPGA TX1IN yükselen kenarı")
    axs[1].legend(fontsize=7, loc="lower center")
    fig.suptitle(title, fontsize=10)
    save(fig, name)


# ------------------------------------------------------------------ sayısal tablolar
def tables():
    lines = ["# Otomatik üretilen sayısal değerler", "",
             "Bu dosya `tools/elec_doc/gen_figures.py` tarafından uygulamanın hesap motorundan üretilir; elle düzenlemeyin.", ""]
    for prof in (HS, LS, "Low Speed (12-14.5k)"):
        ci = ConfigInputs(profile=prof, tx_profile=prof)
        r = compute(ci)
        tx = compute_tx(ci)
        lines += [f"## {prof} – 50 MHz, ±50 ppm, ε = %5, HI-8591 + LVCMOS33", "",
                  "| RX ara değer | MIN (Pmin) | NOM | MAX (Pmax) |", "|---|---:|---:|---:|"]
        for k, v in r.rows.items():
            lines.append("| " + k + " | " + " | ".join("—" if x is None else f"{x:.5g}" for x in v) + " |")
        lines += ["", "| RX süre (ε ve ppm dahil) | µs | clk |", "|---|---:|---:|"]
        for k, (us, clk) in r.dur.items():
            lines.append(f"| {k} | {us:.5g} | {clk} |")
        lines += ["", "| TX değer | MIN | NOM | MAX |", "|---|---:|---:|---:|"]
        for k, v in tx["rows"].items():
            lines.append("| " + k + " | " + " | ".join(f"{x:.6g}" for x in v) + " |")
        p, b, n = tx["nom_clk"]
        lines += ["", f"TX clock: Pulse = {p}, Null = {n}, Bit = {b}, Gap = {tx['gap_clk']} clk", ""]
    with open(os.path.join(OUT, "sayilar.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def main():
    os.makedirs(FIG, exist_ok=True)
    for f in os.listdir(FIG):                       # eski numaralandırmadan kalan şekilleri temizle
        if f.endswith(".png"):
            os.remove(os.path.join(FIG, f))
    fig_definitions()
    fig_waveform()
    fig_rx_threshold(HS, "f3_rx_esik_hs.png", "Şekil 3 – HS: giriş rampası, alıcı eşikleri ve FPGA'da görülen Pulse (MIN / NOM / MAX)")
    fig_rx_threshold(LS, "f4_rx_esik_ls.png", "Şekil 4 – LS 12.5 kbps: giriş rampası, alıcı eşikleri ve FPGA'da görülen Pulse")
    fig_edge_delay()
    fig_budget(HS, "f6_pulse_butcesi_hs.png", "Şekil 6 – HS Pulse bütçesi: P = X + Er + Ef + Df − Dr (µs)")
    fig_budget(LS, "f7_pulse_butcesi_ls.png", "Şekil 7 – LS 12.5 kbps Pulse bütçesi (µs)")
    fig_windows(HS, "f8_pencereler_hs.png", "Şekil 8 – HS RX kabul pencereleri (50 MHz) ve TX nominal değerleri")
    fig_windows(LS, "f9_pencereler_ls.png", "Şekil 9 – LS 12.5 kbps RX kabul pencereleri (50 MHz) ve TX nominal değerleri")
    fig_tx(HS, "f10_tx_hs.png", "Şekil 10 – HS TX zinciri: FPGA → HI-8597 → hat (MIN / NOM / MAX)")
    fig_tx(LS, "f11_tx_ls.png", "Şekil 11 – LS TX zinciri: FPGA → HI-8597 → hat (MIN / NOM / MAX)")
    tables()
    print("Şekiller:", FIG)


if __name__ == "__main__":
    main()
