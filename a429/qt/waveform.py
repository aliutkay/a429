"""RX hat yakalama için simülatör tarzı waveform paneli.

Her kanal üç biçimde gösterilebilir: birleşik (HIGH yukarı, NULL orta, LOW aşağı; HIGH ve LOW
birlikte kırmızı), ayrı (HIGH ve LOW iki dijital satır) ya da ikisi. Üstte zaman cetveli (göreli
zaman ya da ham 32 bit TIMER), iki imleç (A: sol tık, B: sağ tık / Shift+tık) ve aralarındaki
süre, okunamayan (kayıp) aralıklar taralı ve ayrı renkte, çözülen ARINC kelimeleri ayrı satırda.

Çizim piksel sütunlarıyla yapılır: her sütunun başındaki durum ve sütun içindeki geçişler ikili
aramayla bulunur; milyonlarca geçişte de çizim süresi pencere genişliğiyle orantılıdır.
"""
from __future__ import annotations

import bisect
import math

import numpy as np

from PySide6.QtCore import QLineF, QPointF, QRectF, Qt, QTimer, Signal
from PySide6.QtGui import QBrush, QColor, QFont, QPainter, QPainterPath, QPen
from PySide6.QtWidgets import (
    QCheckBox, QComboBox, QFileDialog, QGridLayout, QHBoxLayout, QLabel, QPushButton, QScrollBar,
    QVBoxLayout, QWidget,
)

from .. import linecap as LC
from . import look

NAME_W = 150
RULER_H = 34
COMBINED_H = 46
DIGITAL_H = 24
WORDS_H = 22
ROW_GAP = 6

BG = QColor("#0E1217")
BG_ROW = QColor("#141A21")
GRID = QColor("#232C36")
TEXT = QColor("#C9D4DF")
MUTED = QColor("#7A8794")
C_HIGH = QColor("#3DDC84")
C_LOW = QColor("#4FC3F7")
C_NULL = QColor("#8A97A4")
C_BOTH = QColor("#FF5252")
C_GAP = QColor(255, 152, 0, 70)
C_GAP_EDGE = QColor("#FF9800")
C_NODATA = QColor(255, 255, 255, 14)
C_CUR_A = QColor("#FFD54F")
C_CUR_B = QColor("#CE93D8")
C_WORD = QColor("#2B3A4A")
C_WORD_BAD = QColor("#5A2A2A")

MODES = ("Birleşik", "Ayrı", "İkisi")


def fmt_dur(us: float) -> str:
    a = abs(us)
    if a >= 1e6:
        return f"{us / 1e6:.6g} s"
    if a >= 1e3:
        return f"{us / 1e3:.6g} ms"
    if a >= 1:
        return f"{us:.4g} µs"
    return f"{us * 1e3:.4g} ns"


def nice_step(raw: float) -> float:
    if raw <= 0:
        return 1.0
    e = 10 ** math.floor(math.log10(raw))
    for m in (1, 2, 5, 10):
        if raw <= m * e:
            return m * e
    return 10 * e


class _Row:
    __slots__ = ("ch", "kind", "y", "h")

    def __init__(self, ch: int, kind: str, y: int, h: int):
        self.ch, self.kind, self.y, self.h = ch, kind, y, h


class WaveformView(QWidget):
    """Capture'ı çizen alan. `changed` imleç ya da görünüm değişince yayılır."""

    changed = Signal()

    def __init__(self, cap: LC.Capture | None = None, parent=None):
        super().__init__(parent)
        self.cap = cap or LC.Capture()
        self.modes: dict[int, str] = {}
        self.visible: dict[int, bool] = {}
        self.show_words = True
        self.raw_axis = False          # cetvel: göreli zaman / ham TIMER
        self.follow = True
        self.t_left = 0.0              # genişletilmiş tick
        self.tpp = 1000.0              # tick / piksel
        self.cur_a: float | None = None
        self.cur_b: float | None = None
        self._drag: tuple[float, float] | None = None
        self._rows: list[_Row] = []
        self._words_cache: tuple | None = None
        self.setMinimumSize(600, 200)
        self.setMouseTracking(True)
        self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
        self._hover_x: float | None = None

    # ---- model
    def set_capture(self, cap: LC.Capture):
        self.cap = cap
        self._words_cache = None
        self.follow = True
        self.update()

    def mode(self, ch: int) -> str:
        return self.modes.get(ch, "İkisi")

    def layout_rows(self) -> list[_Row]:
        rows, y = [], RULER_H + 4
        for ch in range(self.cap.k):
            if not self.visible.get(ch, True):
                continue
            m = self.mode(ch)
            if m in ("Birleşik", "İkisi"):
                rows.append(_Row(ch, "comb", y, COMBINED_H))
                y += COMBINED_H + ROW_GAP
            if m in ("Ayrı", "İkisi"):
                rows.append(_Row(ch, "high", y, DIGITAL_H))
                y += DIGITAL_H + ROW_GAP
                rows.append(_Row(ch, "low", y, DIGITAL_H))
                y += DIGITAL_H + ROW_GAP
            if self.show_words:
                rows.append(_Row(ch, "words", y, WORDS_H))
                y += WORDS_H + ROW_GAP
            y += 6
        self._rows = rows
        self.setMinimumHeight(max(200, y + 10))
        return rows

    # ---- dönüşümler
    @property
    def plot_w(self) -> int:
        return max(10, self.width() - NAME_W)

    def x_of(self, t: float) -> float:
        return NAME_W + (t - self.t_left) / self.tpp

    def t_of(self, x: float) -> float:
        return self.t_left + (x - NAME_W) * self.tpp

    def data_span(self) -> tuple[int, int]:
        cap = self.cap
        if not cap.t:
            return 0, 1
        t0 = cap.t[0]
        return t0, max(cap.end_time(), t0 + 1)

    def fit(self):
        t0, t1 = self.data_span()
        span = max(1, t1 - t0)
        self.tpp = span * 1.02 / self.plot_w
        self.t_left = t0 - span * 0.01
        self.follow = False
        self.update()
        self.changed.emit()

    def zoom(self, factor: float, at_x: float | None = None):
        at_x = NAME_W + self.plot_w / 2 if at_x is None else at_x
        t = self.t_of(at_x)
        self.tpp = min(1e12, max(0.02, self.tpp * factor))
        self.t_left = t - (at_x - NAME_W) * self.tpp
        self.update()
        self.changed.emit()

    def set_window_us(self, us: float):
        self.tpp = max(0.02, us * self.cap.clk_hz / 1e6 / self.plot_w)
        self.update()

    def tick_follow(self):
        if self.follow and self.cap.t:
            end = self.cap.end_time()
            self.t_left = end - self.plot_w * self.tpp * 0.95
        self.update()

    def to_us(self, t: float) -> float:
        base = self.cap.t_start or 0
        return (t - base) * 1e6 / self.cap.clk_hz

    # ---- olaylar
    def wheelEvent(self, ev):
        d = ev.angleDelta().y()
        if ev.modifiers() & Qt.KeyboardModifier.ShiftModifier:
            self.t_left -= d / 120 * self.plot_w * self.tpp * 0.15
            self.follow = False
            self.update()
            self.changed.emit()
            return
        self.zoom(0.8 if d > 0 else 1.25, ev.position().x())

    def mousePressEvent(self, ev):
        x = ev.position().x()
        if x < NAME_W:
            return
        if ev.button() == Qt.MouseButton.RightButton or ev.modifiers() & Qt.KeyboardModifier.ShiftModifier:
            self.cur_b = self.t_of(x)
        elif ev.button() == Qt.MouseButton.LeftButton:
            self._drag = (x, self.t_left, self.cur_a)
            self.cur_a = self.t_of(x)
        elif ev.button() == Qt.MouseButton.MiddleButton:
            self._drag = (x, self.t_left, self.cur_a)
        self.update()
        self.changed.emit()

    def mouseMoveEvent(self, ev):
        x = ev.position().x()
        self._hover_x = x
        if self._drag is not None and ev.buttons():
            dx = x - self._drag[0]
            if abs(dx) > 3:                       # sürükleme: kaydır, imleç A yerinde kalsın
                self.t_left = self._drag[1] - dx * self.tpp
                self.cur_a = self._drag[2]
                self.follow = False
                self.changed.emit()
        self.update()

    def mouseReleaseEvent(self, _ev):
        self._drag = None

    def leaveEvent(self, _ev):
        self._hover_x = None
        self.update()

    def keyPressEvent(self, ev):
        k = ev.key()
        if k == Qt.Key.Key_F:
            self.fit()
        elif k == Qt.Key.Key_L:
            self.follow = True
            self.tick_follow()
            self.changed.emit()
        elif k in (Qt.Key.Key_Plus, Qt.Key.Key_Equal):
            self.zoom(0.5)
        elif k == Qt.Key.Key_Minus:
            self.zoom(2.0)
        else:
            super().keyPressEvent(ev)

    # ---- çizim
    def _columns(self, t_arr, ln_arr, gaps, t_first, t_end):
        """Piksel sütunları (numpy): her sütun başındaki durum indeksi `i0`, sonundaki `i1`, sütun
        veri içinde mi (`valid`) ve kayıp aralığına değiyor mu (`gap`)."""
        w = self.plot_w
        t = np.frombuffer(t_arr, dtype=np.int64, count=len(t_arr))
        edges = self.t_left + np.arange(w + 1, dtype=np.float64) * self.tpp
        idx = np.searchsorted(t, edges, side="right") - 1
        i0, i1 = idx[:-1], idx[1:]
        valid = (edges[1:] >= t_first) & (edges[:-1] <= t_end)
        gap = np.zeros(w, dtype=bool)
        if gaps:
            g0 = np.array([g.t0 for g in gaps], dtype=np.float64)
            g1 = np.array([g.t1 for g in gaps], dtype=np.float64)
            k = np.searchsorted(g0, edges[1:], side="right") - 1
            ok = k >= 0
            gap[ok] = g1[k[ok]] > edges[:-1][ok]
        lines = np.frombuffer(ln_arr, dtype=np.uint8, count=len(ln_arr))
        lo = int(max(0, i0.min())) if len(i0) else 0
        hi = int(max(lo, i1.max())) + 1 if len(i1) else lo
        seg = lines[lo:hi].copy()             # görünen geçişler (kilit bırakılınca da güvenli)
        return {"i0": np.maximum(i0, 0) - lo, "i1": np.maximum(i1, 0) - lo, "valid": valid & (idx[1:] >= 0),
                "gap": gap, "lines": seg, "x0": NAME_W}

    def paintEvent(self, _ev):
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, False)
        p.fillRect(self.rect(), BG)
        cap = self.cap
        rows = self.layout_rows()
        with cap.lock:
            t_arr = cap.t
            ln_arr = cap.lines
            n = len(t_arr)
            gaps = list(cap.gaps)
            t_end = cap.end_time()
            t_first = t_arr[0] if n else 0
            if self.follow and n:
                self.t_left = t_end - self.plot_w * self.tpp * 0.95
            cols = self._columns(t_arr, ln_arr, gaps, t_first, t_end) if n else []
        self._paint_ruler(p)
        font = QFont(self.font())
        font.setPointSizeF(max(7.5, font.pointSizeF() - 0.5))
        p.setFont(font)
        for r in rows:
            p.fillRect(QRectF(NAME_W, r.y, self.plot_w, r.h), BG_ROW)
            name = cap.channels[r.ch] if r.ch < len(cap.channels) else f"K{r.ch}"
            label = {"comb": f"{name}", "high": f"{name}.HIGH", "low": f"{name}.LOW", "words": f"{name} kelime"}[r.kind]
            p.setPen(TEXT if r.kind == "comb" else MUTED)
            p.drawText(QRectF(8, r.y, NAME_W - 14, r.h), Qt.AlignmentFlag.AlignVCenter | Qt.AlignmentFlag.AlignLeft, label)
            if not n:
                continue
            if r.kind == "words":
                self._paint_words(p, r)
            else:
                self._paint_trace(p, r, cols)
        if n:
            self._paint_gaps(p, gaps, rows)
        self._paint_cursors(p, rows)
        if not n:
            p.setPen(MUTED)
            p.drawText(QRectF(NAME_W, RULER_H, self.plot_w, 80), Qt.AlignmentFlag.AlignCenter,
                       "Henüz veri yok: RX Hat Yakalama sekmesinden yakalamayı başlatın.")
        p.end()

    def _paint_ruler(self, p: QPainter):
        p.fillRect(QRectF(0, 0, self.width(), RULER_H), QColor("#0A0D11"))
        p.setPen(GRID)
        p.drawLine(0, RULER_H, self.width(), RULER_H)
        cap = self.cap
        clk = cap.clk_hz
        span_t = self.plot_w * self.tpp
        f = QFont(self.font())
        f.setPointSizeF(max(7.0, f.pointSizeF() - 1))
        p.setFont(f)
        if self.raw_axis:
            step = nice_step(span_t / 8)
            first = math.ceil(self.t_left / step) * step
            t = first
            while t < self.t_left + span_t:
                x = self.x_of(t)
                p.setPen(GRID)
                p.drawLine(QPointF(x, RULER_H - 8), QPointF(x, self.height()))
                p.setPen(MUTED)
                raw = int(t) & 0xFFFFFFFF
                wraps = int(t) >> 32
                txt = f"{raw:08X}" + (f" (+{wraps}×2³²)" if wraps else "")
                p.drawText(QPointF(x + 3, RULER_H - 12), txt)
                t += step
            return
        base = cap.t_start or 0
        span_us = span_t * 1e6 / clk
        step_us = nice_step(span_us / 8)
        u0 = (self.t_left - base) * 1e6 / clk
        u = math.ceil(u0 / step_us) * step_us
        while u < u0 + span_us:
            t = base + u * clk / 1e6
            x = self.x_of(t)
            p.setPen(GRID)
            p.drawLine(QPointF(x, RULER_H - 8), QPointF(x, self.height()))
            p.setPen(MUTED)
            p.drawText(QPointF(x + 3, RULER_H - 12), fmt_dur(u))
            u += step_us
        # ham TIMER değeri cetvelin sağında
        p.setPen(QColor("#5F6D7A"))
        tr = int(self.t_of(NAME_W + self.plot_w)) & 0xFFFFFFFF
        p.drawText(QRectF(NAME_W, 2, self.plot_w - 6, 12), Qt.AlignmentFlag.AlignRight, f"TIMER {tr:08X}")

    @staticmethod
    def _level_table(kind: str) -> tuple[np.ndarray, list[QColor]]:
        """Kanal durumu (0-3) -> (y oranı, renk indeksi)."""
        if kind == "comb":
            return np.array([0.5, 0.12, 0.88, 0.5]), [C_NULL, C_HIGH, C_LOW, C_BOTH]
        if kind == "high":
            return np.array([0.85, 0.15, 0.85, 0.15]), [C_NULL, C_HIGH, C_NULL, C_HIGH]
        return np.array([0.85, 0.85, 0.15, 0.15]), [C_NULL, C_NULL, C_LOW, C_LOW]

    def _paint_trace(self, p: QPainter, r: _Row, cols):
        y0, h, x0 = r.y, r.h, cols["x0"]
        ys_tab, colors = self._level_table(r.kind)
        st_all = (cols["lines"] >> (2 * r.ch)) & 3              # görünen her geçişte kanal durumu
        i0, i1 = cols["i0"], cols["i1"]
        draw = cols["valid"] & ~cols["gap"]
        nod = ~cols["valid"]
        w = len(i0)
        if not len(st_all):
            return
        s0 = st_all[i0]
        s1 = st_all[i1]
        ch_any = i1 > i0
        # sütun içinde bu kanalın durumu değişti mi: [i0, i1] aralığında farklı durum
        if ch_any.any():
            yl = ys_tab[st_all]
            starts = i0[ch_any]
            ends = i1[ch_any] + 1
            # reduceat: her değişen sütun için [i0, i1] aralığının min / max y'si
            order = np.empty(2 * len(starts), dtype=np.int64)
            order[0::2], order[1::2] = starts, ends
            ext = np.append(yl, yl[-1])
            ymin = np.minimum.reduceat(ext, order)[0::2]
            ymax = np.maximum.reduceat(ext, order)[0::2]
            vmin = np.full(w, np.nan)
            vmax = np.full(w, np.nan)
            vmin[ch_any], vmax[ch_any] = ymin, ymax
        else:
            vmin = vmax = np.full(w, np.nan)
        changed = ch_any & (vmax > vmin)
        # yatay parçalar: aynı (durum) süren ardışık çizilebilir sütunlar
        state = np.where(changed, s1, s0).astype(np.int16)
        state[~draw] = -1
        brk = np.flatnonzero(np.diff(state) != 0) + 1
        run_s = np.concatenate(([0], brk))
        run_e = np.concatenate((brk, [w]))
        by_color: dict[int, list] = {}
        fills = []
        for a, b in zip(run_s.tolist(), run_e.tolist()):
            st = int(state[a])
            if st < 0:
                continue
            y = y0 + ys_tab[st] * h
            by_color.setdefault(st, []).append(QLineF(x0 + a, y, x0 + b, y))
            if r.kind == "comb" and st in (LC.ST_HIGH, LC.ST_LOW):
                fills.append((a, b, st))
            if r.kind == "comb" and st == LC.ST_BOTH:
                fills.append((a, b, st))
        for a, b, st in fills:
            c = QColor(colors[st])
            c.setAlpha(40 if st != LC.ST_BOTH else 90)
            if st == LC.ST_HIGH:
                p.fillRect(QRectF(x0 + a, y0 + 0.12 * h, b - a, 0.38 * h), c)
            elif st == LC.ST_LOW:
                p.fillRect(QRectF(x0 + a, y0 + 0.5 * h, b - a, 0.38 * h), c)
            else:
                p.fillRect(QRectF(x0 + a, y0 + 2, b - a, h - 4), c)
        for st, lines in by_color.items():
            p.setPen(QPen(colors[st], 1.4))
            p.drawLines(lines)
        # dikey geçişler
        xs = np.flatnonzero(changed & draw)
        if len(xs):
            p.setPen(QPen(TEXT, 1.0))
            p.drawLines([QLineF(x0 + x + 0.5, y0 + vmin[x] * h, x0 + x + 0.5, y0 + vmax[x] * h) for x in xs.tolist()])
        # veri olmayan bölge
        if nod.any():
            xs = np.flatnonzero(nod)
            brk = np.flatnonzero(np.diff(xs) != 1) + 1
            for seg in np.split(xs, brk):
                p.fillRect(QRectF(x0 + seg[0], y0, len(seg), h), C_NODATA)

    def _visible_words(self, ch: int):
        cap = self.cap
        with cap.lock:
            n = len(cap.t)
            if not n:
                return []
            margin = self.plot_w * self.tpp * 0.5
            i0 = max(0, bisect.bisect_left(cap.t, self.t_left - margin) - 1)
            i1 = min(n, bisect.bisect_right(cap.t, self.t_left + self.plot_w * self.tpp + margin) + 1)
            if i1 - i0 > 40000:
                return None
            key = (ch, i0, i1, n, len(cap.gaps))
            if self._words_cache and self._words_cache[0] == key:
                return self._words_cache[1]
            ps = LC.pulses(cap, ch, i0, i1)
            gaps = list(cap.gaps)
        words = LC.words_from_pulses(ps, gaps)
        self._words_cache = (key, words)
        return words

    def _paint_words(self, p: QPainter, r: _Row):
        words = self._visible_words(r.ch)
        if words is None:
            p.setPen(MUTED)
            p.drawText(QRectF(NAME_W + 6, r.y, self.plot_w, r.h), Qt.AlignmentFlag.AlignVCenter,
                       "kelimeler için yakınlaştırın")
            return
        fm = p.fontMetrics()
        for w in words:
            xa, xb = self.x_of(w.t0), self.x_of(w.t1)
            if xb < NAME_W or xa > NAME_W + self.plot_w:
                continue
            xa = max(xa, NAME_W)
            rect = QRectF(xa, r.y + 2, max(2.0, xb - xa), r.h - 4)
            p.fillRect(rect, C_WORD if w.value is not None else C_WORD_BAD)
            p.setPen(QColor("#4A6178"))
            p.drawRect(rect)
            if w.value is not None:
                txt = f"L{w.label}  {w.value:08X}" + ("" if w.parity_ok else "  P!")
            else:
                txt = f"{len(w.bits)} bit"
            if fm.horizontalAdvance(txt) + 6 < rect.width():
                p.setPen(TEXT)
                p.drawText(rect.adjusted(4, 0, -2, 0), Qt.AlignmentFlag.AlignVCenter, txt)

    def _paint_gaps(self, p: QPainter, gaps, rows):
        if not rows:
            return
        top, bot = RULER_H + 1, rows[-1].y + rows[-1].h
        hatch = QBrush(C_GAP_EDGE, Qt.BrushStyle.BDiagPattern)
        for g in gaps:
            xa, xb = self.x_of(g.t0), self.x_of(g.t1)
            if xb < NAME_W or xa > NAME_W + self.plot_w:
                continue
            xa, xb = max(xa, NAME_W), min(xb, NAME_W + self.plot_w)
            rect = QRectF(xa, top, max(1.5, xb - xa), bot - top)
            p.fillRect(rect, C_GAP)
            p.fillRect(rect, hatch)
            p.setPen(QPen(C_GAP_EDGE, 1))
            p.drawLine(QPointF(xa, top), QPointF(xa, bot))
            p.drawLine(QPointF(xb, top), QPointF(xb, bot))
            txt = f"okunamadı · {g.lost} kayıt · {fmt_dur((g.t1 - g.t0) * 1e6 / self.cap.clk_hz)}"
            if p.fontMetrics().horizontalAdvance(txt) + 8 < rect.width():
                p.setPen(QColor("#FFCC80"))
                p.drawText(rect.adjusted(4, 2, -2, 0), Qt.AlignmentFlag.AlignTop | Qt.AlignmentFlag.AlignLeft, txt)

    def _paint_cursors(self, p: QPainter, rows):
        bot = (rows[-1].y + rows[-1].h) if rows else self.height()
        for t, c, tag in ((self.cur_a, C_CUR_A, "A"), (self.cur_b, C_CUR_B, "B")):
            if t is None:
                continue
            x = self.x_of(t)
            if NAME_W <= x <= NAME_W + self.plot_w:
                p.setPen(QPen(c, 1, Qt.PenStyle.DashLine))
                p.drawLine(QPointF(x, RULER_H - 14), QPointF(x, bot))
                p.setPen(c)
                p.drawText(QPointF(x + 3, RULER_H - 1), tag)
        if self._hover_x is not None and self._hover_x > NAME_W:
            p.setPen(QPen(QColor(255, 255, 255, 50), 1))
            p.drawLine(QPointF(self._hover_x, RULER_H), QPointF(self._hover_x, bot))

    # ---- imleç bilgisi
    def describe(self, t: float | None) -> str:
        if t is None:
            return "—"
        cap = self.cap
        with cap.lock:
            g = cap.in_gap(int(t))
            s = cap.state_at(int(t))
        raw = int(t) & 0xFFFFFFFF
        head = f"{fmt_dur(self.to_us(t))}  ·  TIMER {raw:08X}" + (f" (+{int(t) >> 32}×2³²)" if int(t) >> 32 else "")
        if g is not None:
            return head + f"  ·  OKUNAMADI ({g.lost} kayıt)"
        if s is None:
            return head + "  ·  veri yok"
        names = {LC.ST_NULL: "NULL", LC.ST_HIGH: "HIGH", LC.ST_LOW: "LOW", LC.ST_BOTH: "HIGH+LOW"}
        parts = [f"{(cap.channels[c] if c < len(cap.channels) else c)}={names[LC.chan_state(s, c)]}"
                 for c in range(cap.k)]
        return head + "  ·  " + "  ".join(parts)


class WaveformWindow(QWidget):
    """Ayrı panel: waveform + kanal satır ayarları + imleç bilgisi."""

    def __init__(self, cap: LC.Capture, parent=None, title: str = "RX Hat Yakalama — Waveform"):
        super().__init__(parent, Qt.WindowType.Window)
        self.setWindowTitle(title)
        self.resize(1400, 640)
        self.view = WaveformView(cap)
        lay = QVBoxLayout(self)
        lay.setContentsMargins(8, 8, 8, 8)
        lay.setSpacing(6)

        bar = QHBoxLayout()
        self.btn_live = QPushButton("Canlı takip")
        self.btn_live.setCheckable(True)
        self.btn_live.setChecked(True)
        self.btn_live.toggled.connect(self._set_follow)
        bar.addWidget(self.btn_live)
        bar.addWidget(look.button("Tümünü göster (F)", None, self.view.fit))
        bar.addWidget(look.button("Yakınlaştır +", None, lambda: self.view.zoom(0.5)))
        bar.addWidget(look.button("Uzaklaştır −", None, lambda: self.view.zoom(2.0)))
        bar.addSpacing(8)
        bar.addWidget(QLabel("Pencere:"))
        self.cb_win = QComboBox()
        for txt, us in (("100 µs", 100), ("500 µs", 500), ("1 ms", 1e3), ("5 ms", 5e3), ("20 ms", 2e4),
                        ("100 ms", 1e5), ("1 s", 1e6)):
            self.cb_win.addItem(txt, us)
        self.cb_win.setCurrentIndex(3)
        self.cb_win.activated.connect(lambda _i: self.view.set_window_us(self.cb_win.currentData()))
        bar.addWidget(self.cb_win)
        bar.addSpacing(8)
        bar.addWidget(QLabel("Zaman ekseni:"))
        self.cb_axis = QComboBox()
        self.cb_axis.addItems(["Göreli zaman", "TIMER (ham 32 bit)"])
        self.cb_axis.currentIndexChanged.connect(self._set_axis)
        bar.addWidget(self.cb_axis)
        self.chk_words = QCheckBox("ARINC kelimeleri")
        self.chk_words.setChecked(True)
        self.chk_words.toggled.connect(self._set_words)
        bar.addWidget(self.chk_words)
        bar.addStretch(1)
        bar.addWidget(look.button("CSV…", None, self._export))
        lay.addLayout(bar)

        self.chan_bar = QGridLayout()
        self.chan_bar.setHorizontalSpacing(10)
        lay.addLayout(self.chan_bar)

        body = QVBoxLayout()
        body.setSpacing(0)
        body.addWidget(self.view, 1)
        self.hbar = QScrollBar(Qt.Orientation.Horizontal)
        self.hbar.setRange(0, 1000)
        self.hbar.sliderMoved.connect(self._scrolled)
        body.addWidget(self.hbar)
        lay.addLayout(body, 1)

        self.lbl_a = QLabel()
        self.lbl_b = QLabel()
        self.lbl_d = QLabel()
        self.lbl_hint = look.label("Sol tık: imleç A · sağ tık / Shift+tık: imleç B · tekerlek: yakınlaştır · "
                                   "Shift+tekerlek ya da sürükle: kaydır · F: tümü · L: canlı", "muted")
        for w in (self.lbl_a, self.lbl_b, self.lbl_d):
            w.setFont(look.mono_font())
            w.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        info = QVBoxLayout()
        info.setSpacing(2)
        info.addWidget(self.lbl_a)
        info.addWidget(self.lbl_b)
        info.addWidget(self.lbl_d)
        info.addWidget(self.lbl_hint)
        lay.addLayout(info)

        self.view.changed.connect(self._update_info)
        self._timer = QTimer(self)
        self._timer.setInterval(60)
        self._timer.timeout.connect(self._refresh)
        self._timer.start()
        self._last_version = -1
        self._build_chan_bar()
        self._update_info()

    def set_capture(self, cap: LC.Capture):
        self.view.set_capture(cap)
        self.btn_live.setChecked(True)
        self._build_chan_bar()

    def _build_chan_bar(self):
        while self.chan_bar.count():
            it = self.chan_bar.takeAt(0)
            if it.widget():
                it.widget().deleteLater()
        cap = self.view.cap
        for c in range(cap.k):
            name = cap.channels[c] if c < len(cap.channels) else f"K{c}"
            chk = QCheckBox(name)
            chk.setChecked(self.view.visible.get(c, True))
            chk.toggled.connect(lambda on, c=c: self._set_visible(c, on))
            cb = QComboBox()
            cb.addItems(MODES)
            cb.setCurrentText(self.view.mode(c))
            cb.currentTextChanged.connect(lambda m, c=c: self._set_mode(c, m))
            self.chan_bar.addWidget(chk, 0, 2 * c)
            self.chan_bar.addWidget(cb, 0, 2 * c + 1)
        self.chan_bar.setColumnStretch(2 * cap.k + 1, 1)

    def _set_visible(self, c, on):
        self.view.visible[c] = on
        self.view.update()

    def _set_mode(self, c, m):
        self.view.modes[c] = m
        self.view.update()

    def _set_follow(self, on):
        self.view.follow = on
        self.view.tick_follow()

    def _set_axis(self, i):
        self.view.raw_axis = i == 1
        self.view.update()

    def _set_words(self, on):
        self.view.show_words = on
        self.view.update()

    def _scrolled(self, v):
        t0, t1 = self.view.data_span()
        span = self.view.plot_w * self.view.tpp
        self.view.t_left = t0 + (max(0, (t1 - t0) - span)) * v / 1000
        self.view.follow = False
        self.btn_live.setChecked(False)
        self.view.update()
        self._update_info()

    def _refresh(self):
        cap = self.view.cap
        if self.btn_live.isChecked() != self.view.follow:
            self.btn_live.blockSignals(True)
            self.btn_live.setChecked(self.view.follow)
            self.btn_live.blockSignals(False)
        if cap.version != self._last_version or self.view.follow:
            self._last_version = cap.version
            self.view.update()
            t0, t1 = self.view.data_span()
            span = self.view.plot_w * self.view.tpp
            rng = max(1, (t1 - t0) - span)
            self.hbar.blockSignals(True)
            self.hbar.setValue(int(max(0, min(1000, (self.view.t_left - t0) * 1000 / rng))))
            self.hbar.blockSignals(False)
            self._update_info()

    def _update_info(self):
        v = self.view
        self.lbl_a.setText("A: " + v.describe(v.cur_a))
        self.lbl_b.setText("B: " + v.describe(v.cur_b))
        if v.cur_a is not None and v.cur_b is not None:
            d = (v.cur_b - v.cur_a) * 1e6 / v.cap.clk_hz
            self.lbl_d.setText(f"Δ (B − A): {fmt_dur(d)}  ·  {abs(d) and 1e6 / abs(d):.6g} Hz"
                               f"  ·  {int(v.cur_b - v.cur_a)} tick")
        else:
            self.lbl_d.setText("Δ: iki imleci yerleştirin")

    def _export(self):
        path, _ = QFileDialog.getSaveFileName(self, "Geçişleri CSV olarak kaydet", "rx_hat_yakalama.csv",
                                              "CSV (*.csv)")
        if path:
            LC.export_csv(self.view.cap, path)

    def closeEvent(self, ev):
        self._timer.stop()
        super().closeEvent(ev)

    def showEvent(self, ev):
        self._timer.start()
        super().showEvent(ev)
