"""Teknik rapor için uygulama ekran görüntülerini üretir.

Uygulama, dahili IP simülatörüyle (SimClient) ekransız (offscreen) olarak açılır, RX/TX
yapılandırması gönderilir, veriler okunur ve her sekme / diyalog PNG olarak kaydedilir.
Böylece rapordaki ekran görüntüleri her zaman uygulamanın güncel hâlini yansıtır.

Kullanım (repo kökünden):
    py tools/elec_doc/screenshots.py
Çıktı: docs/teknik_rapor/shots/*.png
"""
from __future__ import annotations

import os
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, ROOT)
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
_WINFONTS = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")
if os.path.isdir(_WINFONTS):                       # ekransız Qt'nin sistem yazı tiplerini bulabilmesi için
    os.environ.setdefault("QT_QPA_FONTDIR", _WINFONTS)

from PySide6.QtCore import QSize  # noqa: E402
from PySide6.QtGui import QFont  # noqa: E402
from PySide6.QtWidgets import QApplication  # noqa: E402

from a429.qt import look  # noqa: E402
from a429.qt.main_window import MainWindow  # noqa: E402
from a429.sim import SimClient  # noqa: E402

OUT = os.path.join(ROOT, "docs", "teknik_rapor", "shots")
WIN = QSize(1500, 940)


def pump(app, win=None, t=0.4):
    end = time.monotonic() + t
    while time.monotonic() < end:
        app.processEvents()
        if win is not None and not win.busy and win.bus.pending == 0 and time.monotonic() > end - t + 0.15:
            break
        time.sleep(0.005)
    app.processEvents()


def wait_job(app, win, timeout=10.0):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        app.processEvents()
        if not win.busy and win.bus.pending == 0:
            break
        time.sleep(0.005)
    pump(app, None, 0.3)


def shot(widget, name, app):
    pump(app, None, 0.25)
    widget.grab().save(os.path.join(OUT, name + ".png"))
    print("  ", name)


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.endswith(".png"):
            os.remove(os.path.join(OUT, f))
    app = QApplication.instance() or QApplication([])
    app.setFont(QFont("Segoe UI", 9))
    look.apply(app)
    sim = SimClient(num_rx=2, has_tx=True, has_txbit=True)
    win = MainWindow(client=sim)
    win.resize(WIN)
    win.show()
    pump(app, win, 1.0)

    # ---- Config sekmesi: RX
    win.tabs.setCurrentWidget(win.config_tab)
    ct = win.config_tab
    ct.side_tabs.setCurrentIndex(0)
    shot(win, "s01_config_rx_kontroller", app)
    det = ct.tv_mid.parentWidget()
    while det is not None and det.metaObject().className() != "QTabWidget":
        det = det.parentWidget()
    if det is not None:
        det.setCurrentIndex(2)
        shot(win, "s02_config_rx_ara_hesaplar", app)
        det.setCurrentIndex(1)
        shot(win, "s03_config_rx_sureler", app)
        det.setCurrentIndex(0)
    # Formül penceresi (Pulse satırı)
    for r in range(ct.tv_mid.rowCount()):
        it = ct.tv_mid.item(r, 0)
        if it and it.text().startswith("FPGA'da görülen Pulse"):
            ct._open_formula(ct.tv_mid, r, ("MIN", "NOM", "MAX"))
            dlg = ct._formula_dlg
            dlg.resize(980, 560)
            shot(dlg, "s04_formul_pulse", app)
            dlg.close()
            break
    for r in range(ct.tv_mid.rowCount()):
        it = ct.tv_mid.item(r, 0)
        if it and it.text().startswith("Rising Edge eşik"):
            ct._open_formula(ct.tv_mid, r, ("MIN", "NOM", "MAX"))
            dlg = ct._formula_dlg
            dlg.resize(980, 600)
            shot(dlg, "s05_formul_esik", app)
            dlg.close()
            break

    # ---- Config sekmesi: TX
    ct.side_tabs.setCurrentIndex(1)
    shot(win, "s06_config_tx", app)
    ct.side_tabs.setCurrentIndex(0)

    # ---- Profil ve bileşen diyalogları
    for key, opener, name, size in (
        ("arinc", win.open_arinc_dialog, "s07_dlg_arinc_profilleri", (1100, 520)),
        ("ic", win.open_ic_dialog, "s08_dlg_alici_entegre", (1000, 640)),
        ("fpga", win.open_fpga_dialog, "s09_dlg_fpga_standartlari", (760, 360)),
        ("glitch", win.open_glitch_dialog, "s10_dlg_glitch", (820, 520)),
        ("tx_driver", win.open_tx_driver_dialog, "s11_dlg_line_driver", (1000, 640)),
    ):
        opener()
        dlg = win._dialogs[key]
        dlg.resize(*size)
        shot(dlg, name, app)
        dlg.close()

    # ---- Grafik pencereleri
    for kind, case, name in (("single", "MIN", "s12_grafik_rx_tek_bit_min"),
                             ("single", "NOM", "s13_grafik_rx_tek_bit_nom"),
                             ("example", "NOM", "s14_grafik_rx_ornek"),
                             ("tx_single", "NOM", "s15_grafik_tx_tek_bit"),
                             ("tx_example", "NOM", "s16_grafik_tx_ornek")):
        win.open_chart(kind, case)
        cw = win._charts[(kind, case)]
        cw.resize(1300, 820)
        pump(app, None, 0.6)
        shot(cw, name, app)
        cw.close()

    # ---- IP Durumu: reset sonrası varsayılan hâlin teşhisi, ardından tek tıkla düzeltme
    win.tabs.setCurrentWidget(win.control_tab)
    win._last_health = None
    win.do_check_ip(show_dialog=True)
    for _ in range(300):
        app.processEvents()
        if "ip_health" in win._dialogs:
            break
        time.sleep(0.01)
    d = win._dialogs.get("ip_health")
    if d is not None:
        d.resize(980, 600)
        shot(d, "s19_ip_durumu", app)
        d.close()
    fixes = [f["fix"] for f in (win._last_health or {}).get("findings", [])
             if f.get("fix") and f["level"] in ("error", "warn")]
    if fixes:
        win.do_ip_fix(fixes)
        wait_job(app, win)
    win._dialogs.pop("ip_health", None)

    # ---- Kontrol sekmesi: RX config gönder + oku
    win.log_txt.clear()
    win.do_all()
    wait_job(app, win)
    win.do_check_ip(show_dialog=False)
    wait_job(app, win)
    home = os.path.expanduser("~")
    win.log_txt.setPlainText(win.log_txt.toPlainText().replace(home, "~"))
    win.tabs.setCurrentWidget(win.control_tab)
    shot(win, "s17_kontrol", app)

    # Aktif config karşılaştırma penceresi
    win.do_check_rx_config(show_dialog=True)
    for _ in range(200):
        app.processEvents()
        if "rx_act_cfg" in win._dialogs:
            break
        time.sleep(0.01)
    if "rx_act_cfg" in win._dialogs:
        d = win._dialogs["rx_act_cfg"]
        d.resize(1000, 560)
        shot(d, "s18_aktif_rx_config", app)
        d.close()

    # ---- RX Okunan Veriler
    win.tabs.setCurrentWidget(win.read_tab)
    rt = win.read_tab
    for i, name in enumerate(("s20_rx_word_listesi", "s21_rx_word_dalga", "s22_rx_bit_diagnostic",
                              "s23_rx_error_listesi", "s24_rx_istatistik")):
        rt.sub.setCurrentIndex(i)
        if i == 1:
            rt.refresh_wave_list()
            if rt.cb_wword.count():
                rt.cb_wword.setCurrentIndex(0)
            rt.draw_wave()
            pump(app, None, 0.8)
        shot(win, name, app)
    rt.sub.setCurrentIndex(0)

    # ---- TX Canlı Kontrol ve TX Gönderilen Veriler
    tp = win.control_tab.tx_panel
    tp.write_word()
    wait_job(app, win)
    tp.manual_send()
    wait_job(app, win)
    tp.toggle_scheduler()
    wait_job(app, win)
    tp.toggle_scheduler()
    wait_job(app, win)
    win.do_read_tx_bit()
    wait_job(app, win)
    win.tabs.setCurrentWidget(win.control_tab)
    win.open_tx_live()
    pump(app, None, 0.5)
    txw = win.control_tab._tx_win
    txw.resize(1250, 380)
    shot(txw, "s25_tx_canli_kontrol", app)
    txw.close()
    win.tabs.setCurrentWidget(win.tx_sent_tab)
    shot(win, "s26_tx_gonderilen", app)

    # ---- Test sekmesi (üç mod)
    win.tabs.setCurrentWidget(win.test_tab)
    tt = win.test_tab
    shot(win, "s27_test_loopback", app)
    modes = getattr(tt, "cb_mode", None)
    if modes is not None:
        for i, name in ((1, "s28_test_ballard"), (2, "s29_test_pcs")):
            if i < modes.count():
                modes.setCurrentIndex(i)
                pump(app, None, 0.4)
                shot(win, name, app)
        modes.setCurrentIndex(0)

    win._closing = True
    win.close()
    win.bus.shutdown()
    app.processEvents()
    print("Ekran görüntüleri:", OUT)


if __name__ == "__main__":
    main()
