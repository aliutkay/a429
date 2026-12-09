"""RX Hat Yakalama sekmesi: cmd_seq (PCS) ile alıcı HIGH / LOW hatlarının zaman damgalı canlı kaydı."""
from __future__ import annotations

import os
import threading
import time

from PySide6.QtCore import Qt, QTimer, Signal
from PySide6.QtWidgets import (
    QAbstractItemView, QCheckBox, QComboBox, QDialog, QDoubleSpinBox, QFileDialog, QGridLayout,
    QHBoxLayout, QHeaderView, QLabel, QMessageBox, QPlainTextEdit, QTableWidget, QTableWidgetItem, QVBoxLayout,
    QWidget,
)

from .. import linecap as LC
from .. import locks as LK
from .. import pcs_test as P
from ..regs import channel_label, channel_prefix
from . import look
from .waveform import WaveformWindow, fmt_dur

NOTE = (
    "cmd_seq (PCS) donanımı değişmez; bu sekme PCS'ye bir yakalama programı yükler. Program seçili kanalların "
    "STATUS register'ını sürekli okur ve hat durumu (LINE_HIGH / LINE_LOW) her değiştiğinde TIMER zaman damgalı "
    "bir kaydı D-mem halka tamponuna yazar. Kenarlar ARINC kelimesi gelirken PCS'de birikir; hat boşken UART "
    "tamponu boşaltır. Yetişilemeyen kısım waveform'da 'okunamadı' olarak taralı gösterilir; kaybolan kayıt sayısı "
    "ve aralığın başı / sonu kesin olarak bilinir. Yakalama PCS'de koşan programı (ör. PCS testi) durdurur."
)
STATE = {LC.ST_NULL: "NULL", LC.ST_HIGH: "HIGH", LC.ST_LOW: "LOW", LC.ST_BOTH: "HIGH+LOW"}
TABLE_ROWS = 300


class LineCapTab(QWidget):
    _done_sig = Signal(str)
    _pcs_sig = Signal(object)

    def __init__(self, mw):
        super().__init__()
        self.mw = mw
        self.cap = LC.Capture()
        self.reader: LC.CaptureReader | None = None
        self.prog: LC.CaptureProgram | None = None
        self.thread: threading.Thread | None = None
        self.wave: WaveformWindow | None = None
        self._pcs_list: list[P.PcsInfo] = []
        self._t_started = 0.0
        self._last_table_n = -1
        self._done_sig.connect(self._on_done)
        self._pcs_sig.connect(self._fill_pcs)
        self._build()
        self._timer = QTimer(self)
        self._timer.setInterval(250)
        self._timer.timeout.connect(self._refresh)
        self._timer.start()

    # ================================================================ UI
    def _build(self):
        lay = QVBoxLayout(self)
        lay.setContentsMargins(10, 10, 10, 10)
        lay.setSpacing(8)

        src = look.Card(margins=10, spacing=6)
        g = QGridLayout()
        g.setHorizontalSpacing(10)
        g.addWidget(look.label("PCS (cmd_seq):", "muted"), 0, 0)
        self.cb_pcs = QComboBox()
        self.cb_pcs.setMinimumWidth(380)
        g.addWidget(self.cb_pcs, 0, 1, 1, 3)
        g.addWidget(look.button("Bul", None, self.refresh_pcs, "Adres haritasındaki cmd_seq bloklarını bul"), 0, 4)
        g.addWidget(look.label("Kanallar (en fazla 4):", "muted"), 1, 0)
        self.chan_box = QHBoxLayout()
        self.chan_box.setSpacing(18)
        self.chan_checks: dict[str, QCheckBox] = {}
        g.addLayout(self.chan_box, 1, 1, 1, 4)
        g.addWidget(look.label("PCS saati (MHz):", "muted"), 2, 0)
        self.sp_clk = QDoubleSpinBox()
        self.sp_clk.setRange(1, 1000)
        self.sp_clk.setDecimals(3)
        self.sp_clk.setValue(float(getattr(self.mw.ci, "clk_mhz", 50.0) or 50.0))
        self.sp_clk.setToolTip("TIMER'in saydığı saat (cmd_seq saati). IP'de CLK_HZ varsa başlatırken oradan okunur.")
        g.addWidget(self.sp_clk, 2, 1)
        g.addWidget(look.label("Hat boşken izleme periyodu (ms):", "muted"), 2, 2)
        self.sp_watch = QDoubleSpinBox()
        self.sp_watch.setRange(0.5, 1000)
        self.sp_watch.setValue(5.0)
        self.sp_watch.setToolTip("Yeni kayıt yokken R4 ve TIMER ne sıklıkla okunur (FPGA periyodik tarama "
                                 "ya da PC yoklaması)")
        g.addWidget(self.sp_watch, 2, 3)
        self.chk_periodic = QCheckBox("FPGA periyodik izleme (hbauto)")
        self.chk_periodic.setChecked(True)
        self.chk_periodic.setToolTip("Hat boşken R4 ve TIMER'i FPGA kendisi akıtır (PC komut göndermez). "
                                     "Desteklenmiyorsa PC yoklamasına geçilir.")
        g.addWidget(self.chk_periodic, 2, 4)
        src.lay.addLayout(g)

        row = QHBoxLayout()
        self.btn_start = look.button("Yakalamayı başlat", "primary", self.start)
        self.btn_stop = look.button("Durdur", None, self.stop)
        self.btn_clear = look.button("Temizle", None, self.clear)
        self.btn_wave = look.button("Waveform panelini aç", None, self.open_wave)
        self.btn_csv = look.button("CSV dışa aktar…", None, self.export_csv)
        self.btn_asm = look.button("Programı göster", None, self.show_asm)
        for b in (self.btn_start, self.btn_stop, self.btn_clear, self.btn_wave, self.btn_csv, self.btn_asm):
            row.addWidget(b)
        row.addStretch(1)
        self.pill = look.Pill("Durdu")
        row.addWidget(self.pill)
        src.lay.addLayout(row)
        note = look.label(NOTE, "muted", wrap=True)
        src.lay.addWidget(note)
        lay.addWidget(src)

        stats = look.Card(margins=10, spacing=6)
        sg = QGridLayout()
        sg.setHorizontalSpacing(18)
        self.st: dict[str, QLabel] = {}
        items = [
            ("time", "Süre"), ("edges", "Geçiş"), ("records", "Okunan kayıt"), ("lost", "Kaybolan kayıt"),
            ("gaps", "Okunamayan aralık"), ("lost_t", "Okunamayan süre"), ("wrate", "Yazma hızı"),
            ("rrate", "Okuma hızı"), ("res", "Zaman çözünürlüğü"), ("timer", "TIMER (ham)"),
            ("mode", "İzleme"), ("err", "Son hata"),
        ]
        for i, (k, t) in enumerate(items):
            r, c = divmod(i, 4)
            sg.addWidget(look.label(t + ":", "muted"), r, 2 * c)
            lb = QLabel("—")
            lb.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
            self.st[k] = lb
            sg.addWidget(lb, r, 2 * c + 1)
        stats.lay.addLayout(sg)
        lay.addWidget(stats)

        tbl_card = look.Card(margins=10, spacing=6)
        tbl_card.lay.addWidget(look.label(f"Son {TABLE_ROWS} geçiş", "muted"))
        self.table = QTableWidget(0, 3)
        self.table.setEditTriggers(QAbstractItemView.EditTrigger.NoEditTriggers)
        self.table.verticalHeader().setVisible(False)
        self.table.setFont(look.mono_font())
        tbl_card.lay.addWidget(self.table, 1)
        lay.addWidget(tbl_card, 1)
        self.populate_channels()
        self._update_controls()

    def populate_channels(self):
        while self.chan_box.count():
            it = self.chan_box.takeAt(0)
            if it.widget():
                it.widget().deleteLater()
        self.chan_checks.clear()
        rm = self.mw.rm
        for ch in rm.channels():
            if not rm.has(channel_prefix(ch) + "STATUS"):
                continue
            chk = QCheckBox(channel_label(ch))
            chk.setChecked(ch == self.mw.current_channel())
            chk.toggled.connect(self._limit_channels)
            self.chan_checks[ch] = chk
            self.chan_box.addWidget(chk)
        self.chan_box.addStretch(1)

    def _limit_channels(self):
        sel = [c for c, w in self.chan_checks.items() if w.isChecked()]
        for c, w in self.chan_checks.items():
            w.setEnabled(w.isChecked() or len(sel) < LC.MAX_CHANNELS)
        self._update_controls()

    def selected_channels(self) -> list[str]:
        return [c for c, w in self.chan_checks.items() if w.isChecked()]

    @property
    def running(self) -> bool:
        return self.thread is not None and self.thread.is_alive()

    def _update_controls(self):
        run = self.running
        con = self.mw.connected
        self.btn_start.setEnabled(con and not run and not self.mw.busy and bool(self.selected_channels()) and self.cb_pcs.count() > 0)
        self.btn_stop.setEnabled(run)
        self.btn_clear.setEnabled(not run)
        self.btn_asm.setEnabled(self.prog is not None)
        for w in self.chan_checks.values():
            w.setEnabled(not run and (w.isChecked() or len(self.selected_channels()) < LC.MAX_CHANNELS))
        for w in (self.cb_pcs, self.sp_clk, self.chk_periodic):
            w.setEnabled(not run)
        self.pill.setText("Yakalıyor" if run else "Durdu")

    # ================================================================ PCS
    def refresh_pcs(self):
        if not self.mw.connected:
            return
        client = self.mw.client
        base = int(client.ip.get("base", 0)) if client else None

        def job():
            return P.discover_pcs(client, base)
        self.mw.bus.run(job, ok=self._pcs_sig.emit, err=lambda e: self.mw._log_sig.emit(f"[Hat yakalama] PCS bulunamadı: {e}"))

    def _fill_pcs(self, lst):
        self._pcs_list = list(lst or [])
        self.cb_pcs.clear()
        for p in self._pcs_list:
            self.cb_pcs.addItem(p.display_label(), p.base)
        if not self._pcs_list:
            self.cb_pcs.addItem("Adres haritasında cmd_seq yok", None)
            self.cb_pcs.setEnabled(False)
        self._update_controls()

    # ================================================================ yakalama
    def start(self):
        if self.running or self.mw.busy:
            return          # başka bir iş karta erişirken yakalama başlamaz (periyodik taramayı keser)
        chans = self.selected_channels()
        pcs_base = self.cb_pcs.currentData()
        if not chans or pcs_base is None:
            return
        info = next((p for p in self._pcs_list if p.base == pcs_base), None)
        if info and info.running_a429 and not look.confirm(
                self, "RX Hat Yakalama", "Bu PCS'de ARINC 429 PCS testi koşuyor. Yakalama programı onu durdurur. Devam?"):
            return
        client = self.mw.client
        rm = self.mw.rm
        ip_base = int(client.ip["base"])
        st_addrs = [(ip_base + rm.offset(channel_prefix(c) + "STATUS")) & 0xFFFFFFFF for c in chans]
        dmem_aw = info.dmem_aw if info else 8
        imem_aw = info.imem_aw if info else 9
        try:
            self.prog = LC.build_program(st_addrs, dmem_aw=dmem_aw, imem_aw=imem_aw)
        except Exception as exc:  # noqa: BLE001
            QMessageBox.warning(self, "RX Hat Yakalama", f"Program üretilemedi:\n{exc}")
            return
        clk_hz = self.sp_clk.value() * 1e6
        if rm.has("CLK_HZ"):
            try:
                v = client.read(rm.offset("CLK_HZ"), quiet=True)
                if 1_000_000 <= v <= 1_000_000_000:
                    clk_hz = float(v)
                    self.sp_clk.setValue(v / 1e6)
            except Exception:  # noqa: BLE001
                pass
        self.cap = LC.Capture(k=len(chans), channels=[channel_label(c) for c in chans], clk_hz=clk_hz)
        if self.wave is not None:
            self.wave.set_capture(self.cap)
        self._last_table_n = -1
        self._setup_table()
        log = self.mw._log_sig.emit
        prog = self.prog
        use_periodic = self.chk_periodic.isChecked()
        watch_ms = self.sp_watch.value()

        def worker():
            msg = ""
            lock = None
            try:
                # Hat yakalama tüm hattı alır (link kilidi): yakalama boyunca başka hiçbir blok karta
                # erişemez, UART'ın bütün bant genişliği halka okumaya kalır. Başkalarının istekleri
                # Studio'da sırada bekler; Debug Bridge'in canlı izlemesi duraklar ve sonra sürer.
                lock = LK.acquire(client, None, label="Hat yakalama")
                t0 = LC.load_and_run(client, pcs_base, prog)
                log(f"[Hat yakalama] PCS 0x{pcs_base:08X}: {prog.insn_count} komutluk program yüklendi; "
                    f"{', '.join(chans)} kaydediliyor (halka {prog.capacity} kayıt).")
                self._sync_studio(client, info, prog)
                self.reader = LC.CaptureReader(client, pcs_base, prog, self.cap, watch_ms=watch_ms,
                                               use_periodic=use_periodic, log=log, start_timer=t0)
                self.reader.run()
            except Exception as exc:  # noqa: BLE001
                msg = str(exc)
            finally:
                try:
                    LC.stop(client, pcs_base)
                except Exception:  # noqa: BLE001
                    pass
                if lock is not None:
                    lock.release()
                self._done_sig.emit(msg)

        self._t_started = time.monotonic()
        self.thread = threading.Thread(target=worker, name="a429-linecap", daemon=True)
        self.thread.start()
        self.mw._update_controls()          # pencerenin kartla ilgili düğmeleri yakalama boyunca kapalı
        if self.wave is None or not self.wave.isVisible():
            self.open_wave()

    def _sync_studio(self, client, info, prog):
        """Studio'daki cmd_seq arayüzü aktif programı göstersin (isteğe bağlı)."""
        try:
            out = getattr(self.mw.rs, "out_dir", "") or os.getcwd()
            path = os.path.join(out, "a429_hat_yakalama.s")
            os.makedirs(out, exist_ok=True)
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(prog.asm)
            if info is not None:
                P.sync_pcs_program_to_studio(client, info.name, path)
        except Exception:  # noqa: BLE001
            pass

    def stop(self):
        if self.reader is not None:
            self.reader.stop_ev.set()
            self.reader._wake.set()
        self.btn_stop.setEnabled(False)

    def _on_done(self, msg: str):
        self.thread = None
        if msg:
            self.mw._log_sig.emit(f"[Hat yakalama] Durdu: {msg}")
            self.st["err"].setText(msg)
        else:
            self.mw._log_sig.emit(f"[Hat yakalama] Durduruldu: {len(self.cap.t)} geçiş, {self.cap.lost} kayıp kayıt.")
        self.mw._update_controls()
        self._refresh(force=True)

    def shutdown(self, wait_s: float = 2.0):
        self.stop()
        th = self.thread
        if th is not None:
            th.join(wait_s)

    def clear(self):
        if self.running:
            return
        self.cap = LC.Capture(k=self.cap.k, channels=list(self.cap.channels), clk_hz=self.cap.clk_hz)
        if self.wave is not None:
            self.wave.set_capture(self.cap)
        self.table.setRowCount(0)
        self._refresh(force=True)

    # ================================================================ görünüm
    def open_wave(self):
        if self.wave is None:
            self.wave = WaveformWindow(self.cap, None,
                                       f"RX Hat Yakalama — Waveform ({self.mw.client.ip.get('name', 'A429')})"
                                       if self.mw.client else "RX Hat Yakalama — Waveform")
        self.wave.show()
        self.wave.raise_()
        self.wave.activateWindow()

    def export_csv(self):
        if not self.cap.t:
            return
        path, _ = QFileDialog.getSaveFileName(self, "Geçişleri CSV olarak kaydet", "rx_hat_yakalama.csv", "CSV (*.csv)")
        if path:
            LC.export_csv(self.cap, path)
            self.mw._log_sig.emit(f"[Hat yakalama] {len(self.cap.t)} geçiş kaydedildi: {path}")

    def show_asm(self):
        if self.prog is None:
            return
        dlg = QDialog(self)
        dlg.setWindowTitle("RX hat yakalama — cmd_seq programı")
        dlg.resize(760, 640)
        lay = QVBoxLayout(dlg)
        ed = QPlainTextEdit(self.prog.asm)
        ed.setReadOnly(True)
        ed.setFont(look.mono_font())
        lay.addWidget(ed)
        dlg.exec()

    def _setup_table(self):
        cap = self.cap
        heads = ["Zaman", "TIMER (ham)"] + list(cap.channels)
        self.table.setColumnCount(len(heads))
        self.table.setHorizontalHeaderLabels(heads)
        hh = self.table.horizontalHeader()
        # ResizeToContents her setText'te tüm sütunu yeniden ölçer (yenileme başına O(n²)).
        hh.setSectionResizeMode(QHeaderView.ResizeMode.Interactive)
        hh.setStretchLastSection(True)
        fm = self.table.fontMetrics()
        widths = [fm.horizontalAdvance("999.999999 s") + 24, fm.horizontalAdvance("FFFFFFFF +99") + 24]
        widths += [fm.horizontalAdvance("OKUNAMADI: 99999 kayıt, 999.999 ms") + 24] + \
                  [fm.horizontalAdvance("HIGH+LOW") + 40] * (cap.k - 1)
        for c, w in enumerate(widths[:len(heads)]):
            self.table.setColumnWidth(c, w)

    def _fill_table(self):
        cap = self.cap
        with cap.lock:
            n = len(cap.t)
            if n == self._last_table_n:
                return
            i0 = max(0, n - TABLE_ROWS)
            rows = [(cap.t[i], cap.lines[i]) for i in range(i0, n)]
            gaps = list(cap.gaps[-50:])
        self._last_table_n = n
        out = []
        gi = 0
        for t, L in rows:
            while gi < len(gaps) and gaps[gi].t1 <= t:
                if rows and gaps[gi].t1 > rows[0][0]:
                    out.append(("gap", gaps[gi]))
                gi += 1
            out.append(("e", (t, L)))
        out = out[-TABLE_ROWS:]
        self.table.setUpdatesEnabled(False)
        self.table.setRowCount(len(out))
        for r, (kind, v) in enumerate(reversed(out)):
            if kind == "gap":
                txt = [fmt_dur(cap.to_us(v.t0)), "", f"OKUNAMADI: {v.lost} kayıt, "
                       f"{fmt_dur((v.t1 - v.t0) * 1e6 / cap.clk_hz)}"]
                txt += [""] * (cap.k - 1)
            else:
                t, L = v
                txt = [fmt_dur(cap.to_us(t)), f"{t & 0xFFFFFFFF:08X}" + (f" +{t >> 32}" if t >> 32 else "")]
                txt += [STATE[LC.chan_state(L, c)] for c in range(cap.k)]
            for c, s in enumerate(txt):
                it = self.table.item(r, c)
                if it is None:
                    it = QTableWidgetItem()
                    self.table.setItem(r, c, it)
                it.setText(s)
                it.setForeground(look.color("warning") if kind == "gap" else look.color("text"))
        self.table.setUpdatesEnabled(True)

    def _refresh(self, force: bool = False):
        if not force and not self.isVisible() and not self.running:
            return
        cap = self.cap
        rd = self.reader
        el = time.monotonic() - self._t_started if self._t_started else 0
        with cap.lock:
            n = len(cap.t)
            lost_t = sum(g.t1 - g.t0 for g in cap.gaps)
            span = (cap.end_time() - (cap.t[0] if n else 0)) if n else 0
            now = cap.now
        self.st["time"].setText(fmt_dur(span * 1e6 / cap.clk_hz) if n else "—")
        self.st["edges"].setText(f"{n}")
        self.st["records"].setText(f"{cap.records}")
        tot = cap.records + cap.lost
        self.st["lost"].setText(f"{cap.lost}" + (f"  (%{100 * cap.lost / tot:.2f})" if tot else ""))
        self.st["gaps"].setText(f"{len(cap.gaps)}")
        self.st["lost_t"].setText(fmt_dur(lost_t * 1e6 / cap.clk_hz) if lost_t else "0")
        if rd is not None:
            self.st["wrate"].setText(f"{rd._rate * cap.clk_hz:,.0f} kayıt/s".replace(",", "."))
            words_s = rd.stats.words / el if el > 0 else 0
            self.st["rrate"].setText(f"{words_s:,.0f} kelime/s · {rd.stats.bursts} burst".replace(",", "."))
            mode = "FPGA periyodik (hbauto)" if rd.use_periodic else "PC yoklaması"
            self.st["mode"].setText(f"{mode} · {rd.stats.periodic_wakes} uyanma · {rd.stats.polls} okuma")
            if rd.stats.last_error:
                self.st["err"].setText(rd.stats.last_error)
        if self.prog is not None:
            k = self.prog.k
            q = (1 << self.prog.shift) / cap.clk_hz * 1e9
            wd = LC.WORST_DELAY_CYCLES.get(k, 0) / cap.clk_hz * 1e9
            self.st["res"].setText(f"nicem {q:.0f} ns · en kötü gecikme ≈ {fmt_dur(wd / 1e3)} ({k} kanal)")
        self.st["timer"].setText(f"{now & 0xFFFFFFFF:08X}" + (f"  (+{now >> 32}×2³²)" if now and now >> 32 else "")
                                 if now is not None else "—")
        self._fill_table()
        self._update_controls()
