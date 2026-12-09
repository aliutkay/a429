"""Qt arayüz duman testleri (QT_QPA_PLATFORM=offscreen)."""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from PySide6.QtWidgets import QApplication

from a429.qt import look
from a429.qt.main_window import MainWindow
from a429.sim import SimClient


def _wait(app, win, timeout_s: float = 5.0):
    """Arka plan işi (Worker) bitene kadar olayları işler."""
    import time
    end = time.monotonic() + timeout_s
    while time.monotonic() < end:
        app.processEvents()
        if not win.busy and win.bus.pending == 0:
            break
        time.sleep(0.002)
    app.processEvents()


def _app():
    app = QApplication.instance()
    if app is None:
        app = QApplication([])
        look.apply(app)
    return app


def test_offline_window_smoke():
    app = _app()
    win = MainWindow(client=None)
    assert not win.connected
    assert not win.btn_send_rx.isEnabled()
    assert not win.btn_read_rx.isEnabled()
    assert not win.btn_send_tx.isEnabled()
    assert not win.btn_reset.isEnabled()
    assert not win.control_tab.btn_check_rx.isEnabled()
    assert not win.control_tab.btn_check_tx.isEnabled()
    assert win.res is not None
    assert win.config_tab.tv_rx_regs.rowCount() == 8
    win._closing = True
    win.close()
    win.bus.shutdown()
    app.processEvents()


def test_sim_window_read_and_dialogs(tmp_path):
    app = _app()
    sim = SimClient(num_rx=2, has_tx=True, has_txbit=True)
    win = MainWindow(client=sim)
    win.rs.out_dir = str(tmp_path)
    assert win.connected
    assert win.btn_send_rx.isEnabled()
    assert win.btn_read_rx.isEnabled()
    assert win.btn_send_tx.isEnabled()
    assert win.cb_channel.count() == 3  # RX0, RX1, TB

    # RX Config gönder + oku (worker tamamlanana kadar olayları işle)
    win.do_all()
    for _ in range(200):
        app.processEvents()
        if not win.busy:
            break
    assert not win.busy
    assert len(win.sessions) == 1
    assert win.read_tab.tv_word._model.rowCount() == 23
    assert win.read_tab.tv_err._model.rowCount() == 3

    # TX Canlı Kontrol varsayılan olarak gömülü, istenince ayrılıp geri alınabilir
    assert not win.control_tab.tx_popped_out
    assert win.control_tab.tx_card.isVisibleTo(win.control_tab)
    win.open_tx_live()
    assert win.control_tab.tx_popped_out
    assert not win.control_tab.tx_card.isVisibleTo(win.control_tab)
    win.control_tab._tx_win.close()
    assert not win.control_tab.tx_popped_out
    assert win.control_tab.tx_card.isVisibleTo(win.control_tab)

    # TX Line Driver ve TX FPGA diyalogları + TX grafik penceresi
    win.open_tx_driver_dialog()
    assert win._dialogs["tx_driver"].isVisible()
    win._dialogs["tx_driver"].close()
    win.open_tx_fpga_dialog()
    assert win._dialogs["tx_fpga"].isVisible()
    win._dialogs["tx_fpga"].close()
    win.open_chart("tx_single", "NOM")
    assert win._charts[("tx_single", "NOM")].isVisible()
    win._charts[("tx_single", "NOM")].close()
    win.open_chart("tx_example", "NOM")
    assert win._charts[("tx_example", "NOM")].isVisible()
    win._charts[("tx_example", "NOM")].close()

    # TX Canlı Kontrol'den Word Yaz + Tek Gönder -> TX Gönderilen Veriler tablosuna eklenmeli
    win.control_tab.tx_panel.write_word()
    _wait(app, win)
    win.control_tab.tx_panel.manual_send()
    _wait(app, win)
    assert len(win.tx_history) == 2
    assert win.tx_sent_tab.tv_hist._model.rowCount() == 2

    # Scheduler başlat/durdur -> Δ TX_WORD_CNT kaydedilmeli
    win.control_tab.tx_panel.toggle_scheduler()
    _wait(app, win)
    win.control_tab.tx_panel.toggle_scheduler()
    _wait(app, win)
    assert win.tx_history[-1]["kind"] == "Scheduler ⏸"
    assert "Δ TX_WORD_CNT" in win.tx_history[-1]["detail"]

    # TX BIT okuması ve RX'te açma
    win.do_read_tx_bit()
    for _ in range(200):
        app.processEvents()
        if not win.busy:
            break
    assert win.tx_sent_tab._tb_session is not None
    assert win.tx_sent_tab.tv_tb_err._model.rowCount() == 1

    # Kanal değiştir (TB)
    idx = win.cb_channel.findData("TB")
    assert idx >= 0
    win.cb_channel.setCurrentIndex(idx)
    assert win.current_channel() == "TB"

    # Karttaki aktif RX ve TX config kontrol pencereleri
    win.do_check_rx_config(show_dialog=True)
    win.do_check_tx_config(show_dialog=True)
    for _ in range(120):
        app.processEvents()
        if "rx_act_cfg" in win._dialogs and "tx_act_cfg" in win._dialogs:
            break
    assert win._dialogs["rx_act_cfg"].isVisible()
    assert win._dialogs["tx_act_cfg"].isVisible()
    assert "High Speed" in win.control_tab.rx_cfg_pill.text()
    win._dialogs["rx_act_cfg"].close()
    win._dialogs["tx_act_cfg"].close()

    win._closing = True
    win.close()
    win.bus.shutdown()
    app.processEvents()


def test_ip_health_check_ui_and_fix():
    app = _app()
    sim = SimClient()
    for name in ("RX0_CTRL", "TB_CTRL"):          # IP 2.2: logger reset'te açık; kapalı durumu sına
        sim.write(sim.rm.offset(name), 0)
    win = MainWindow(sim)
    win.show()
    _wait(app, win)
    win.do_check_ip()
    _wait(app, win)
    res = win._last_health
    assert res is not None and res["worst"] == "error"          # RX0 / TB logger kapalı
    assert "hata" in win.control_tab.health_pill.text()
    win.do_refresh_status()
    _wait(app, win)
    assert win.control_tab.rx_warn.isVisibleTo(win.control_tab)
    assert "Logger kapalı" in win.control_tab.lbl_rx_warn.text()

    win.do_check_ip_dialog()
    _wait(app, win)
    dlg = win._dialogs["ip_health"]
    assert dlg.isVisible() and dlg.btn_fix_all.isVisible()
    dlg._fix_all()
    _wait(app, win)
    _wait(app, win)
    assert sim.read(win.rm.offset("RX0_CTRL")) & 1
    assert win._last_health["counts"]["error"] == 0
    assert not win.control_tab.rx_warn.isVisibleTo(win.control_tab)

    sim.sim_line["RX0"] = (1, 1)
    win.do_refresh_status()
    _wait(app, win)
    assert "Hat 11" in win.control_tab.lbl_rx_warn.text()
    dlg.close()
    win._closing = True
    win.close()


def test_test_tab_disabled_on_sim_and_runs_on_rtl():
    app = _app()
    win = MainWindow(SimClient())
    win.show()
    _wait(app, win)
    assert win.tabs.indexOf(win.test_tab) >= 0
    assert not win.test_tab.btn_run.isEnabled()
    assert "simülatör" in win.test_tab.btn_run.toolTip()
    win._closing = True
    win.close()

    from a429 import cosim
    if not cosim.available():
        return
    cl = cosim.CosimClient()
    win = MainWindow(cl)
    win.show()
    _wait(app, win)
    assert win.test_tab.btn_run.isEnabled()
    assert list(win.test_tab._rx_boxes) == ["RX0"]
    from PySide6.QtCore import Qt
    for i in range(win.test_tab.lst.count()):          # hızlı alt küme: tek Word + parity (+ zorunlu kimlik/hazırlık)
        it = win.test_tab.lst.item(i)
        if it.data(Qt.ItemDataRole.UserRole) not in ("single", "parity") and it.flags() & Qt.ItemFlag.ItemIsEnabled:
            it.setCheckState(Qt.CheckState.Unchecked)
    win.test_tab.chk_ls.setChecked(False)
    win.test_tab._run()
    _wait(app, win, 120)
    rep = win.test_tab.report
    assert rep is not None and rep["passed"], rep
    assert [r.tid for r in rep["results"]] == ["ident", "prep", "single", "parity"]
    assert win.test_tab.tree.topLevelItemCount() == 4
    win._closing = True
    win.close()
    win.bus.shutdown()
    cl.close()


def test_test_tab_ballard_mode_ui():
    from a429.ballard import CardInfo

    app = _app()
    win = MainWindow(SimClient(num_rx=2, has_tx=True, has_txbit=True))
    win.show()
    _wait(app, win)
    tt = win.test_tab
    assert tt.mode() == "loopback"
    assert tt.mode_stack.currentIndex() == 0
    assert tt.list_stack.currentIndex() == 0
    assert tt.result_stack.currentIndex() == 0

    tt.set_mode("ballard")
    assert tt.mode() == "ballard"
    assert tt.mode_stack.currentIndex() == 1
    assert tt.list_stack.currentIndex() == 1
    assert tt.result_stack.currentIndex() == 1

    card = CardInfo(
        card_num=0, core_num=0, product="BUSBox BB1120", card_type="BUSBOX",
        rx_channels=[0, 1, 2, 3], tx_channels=[4, 5], serial=112042,
    )
    tt.set_ballard_probe_result([card], dll_path="BTICARD64.DLL")
    assert tt.cb_bb_rx_ch.count() == 4
    assert tt.cb_bb_tx_ch.count() == 2
    opts = tt.options()
    assert opts["mode"] == "ballard"
    assert opts["card_num"] == 0 and opts["core_num"] == 0
    assert opts["bb_rx_chan"] == 0 and opts["bb_tx_chan"] == 4
    assert opts["rx"] == ["RX0"]
    assert "tx_period" in opts["selected"] and "duplex" in opts["selected"]

    tt.set_mode("loopback")
    assert tt.options()["mode"] == "loopback"
    assert tt.result_stack.currentIndex() == 0

    win._closing = True
    win.close()
    win.bus.shutdown()
    app.processEvents()


def test_test_tab_pcs_mode_ui():
    from a429.pcs_test import PcsInfo

    app = _app()
    win = MainWindow(SimClient(num_rx=2, has_tx=True, has_txbit=True))
    win.show()
    _wait(app, win)
    tt = win.test_tab

    tt.set_mode("pcs")
    assert tt.mode() == "pcs"
    assert tt.mode_stack.currentIndex() == 2
    assert tt.list_stack.currentIndex() == 2
    assert tt.result_stack.currentIndex() == 2
    assert not tt.common_box.isVisibleTo(tt)
    assert tt.btn_pcs_start.isVisibleTo(tt)
    assert tt.btn_pcs_inspect.isVisibleTo(tt)

    pi = PcsInfo(name="PCS_A429", base=0x00000000, is_ip_parent=True, pcs_id=0x5EC00200, imem_aw=10, dmem_aw=8)
    tt.set_pcs_probe_result([pi])
    assert "1024" in tt.lbl_pcs_size.text()
    opts = tt.options()
    assert opts["mode"] == "pcs"
    assert opts["pcs_base"] == 0
    assert opts["pcs_name"] == "PCS_A429"
    assert opts["stop_on_fail"] is False
    assert len(opts["selected"]) == 15

    telem = {
        "mode": "pcs", "timestamp": "2026-01-01 00:00:00", "pcs_base": 0, "pcs_id": 0x5EC00200,
        "imem_size": 1024, "dmem_size": 256, "imem_cnt": 562, "pcs_state": "RUNNING", "pcs_busy": True,
        "pcs_err": False, "pcs_pc": 42, "pcs_err_code": 0, "pcs_err_text": "", "pcs_err_pc": 0,
        "pcs_err_addr": 0, "recognized": True, "signature": 0xA4292101, "run_state": "KOŞUYOR",
        "halted_on_fail": False, "stop_on_fail": False,
        "clk_hz": 50_000_000, "ip_base": 0x00010000, "gap_ms": 500.0, "max_rounds": 0,
        "total_rounds": 10, "pass_rounds": 9, "fail_rounds": 1, "pass_rate_pct": 90.0, "consec_pass": 6,
        "last_round_failed": False, "last_dur_ms": 12.5, "max_noise_clk": 0,
        "tests": [{"idx": 0, "tid": "ident", "title": "IP kimliği", "hint": "", "fails": 1, "last_failed": False, "ever_failed": True, "fail_channels": ["RX0"]}],
        "channels": [{"idx": 0, "code": 0, "name": "RX0", "fails": 1}],
        "first_fail": {"round": 4, "test_idx": 3, "test_id": "single_hs", "test_title": "HS Tek Word",
                       "channel": "RX0", "channel_code": 0, "sub_code": 10, "reason": "LAST_WORD uyuşmadı",
                       "expected": 0x12345678, "got": 0x12345679},
        "last_fail": {"round": 4, "test_idx": 3, "test_id": "single_hs", "test_title": "HS Tek Word",
                      "channel": "RX0", "channel_code": 0, "sub_code": 10, "reason": "LAST_WORD uyuşmadı",
                      "expected": 0x12345678, "got": 0x12345679},
        "passed": False,
    }
    tt.set_pcs_telemetry(telem)
    win._sync_pcs_control_state(telem)
    assert tt.pcs_tree.topLevelItemCount() == 1
    assert tt.pcs_tree.topLevelItem(0).text(0) == "GEÇTİ"
    assert tt.pcs_ch_tree.topLevelItemCount() == 1
    assert "10 tur" in tt.pill.text()
    assert tt.pill.property("state") == "ok"
    assert "9" in tt.pill_pcs_pass.text()
    assert "1" in tt.pill_pcs_fail.text()
    assert "90.0%" in tt.pill_pcs_rate.text()
    assert "6" in tt.pill_pcs_streak.text()
    assert "Tur #4" in tt.txt_pcs_log.toPlainText()
    assert win.control_tab.outdated_bar.isVisibleTo(win.control_tab)

    tt.stop_pcs_poll()
    win._closing = True
    win.close()
    win.bus.shutdown()
    app.processEvents()


def test_new_professional_test_tab_and_outdated_ui(tmp_path):
    """Yeni profesyonel TestTab & ControlTab akışlarını gerçek PySide6 üzerinde uçtan uca doğrular:
    - 4-RX çoklu kanal düzeni + modlar arası bağımsız result_stack rapor koruması,
    - ⓘ bilgi penceresi (TestInfoDialog) oluşturma,
    - HATA İLE DURDU -> renkli & hat filtreli log -> Okunan Veriler'de İncele geçişi,
    - ControlTab outdated_bar (running -> stale -> Yenile ile temizlenme)."""
    from a429 import selftest, test_docs
    from a429.qt.test_tab import TestInfoDialog

    app = _app()
    sim = SimClient(num_rx=4, has_tx=True, has_txbit=True)
    win = MainWindow(client=sim)
    win.rs.out_dir = str(tmp_path)
    win.show()
    _wait(app, win)
    tt = win.test_tab

    # 1) 4-RX kanalı her 3 modda da oluşmuş olmalı
    assert list(tt._rx_boxes) == ["RX0", "RX1", "RX2", "RX3"]
    assert list(tt._bb_rx_boxes) == ["RX0", "RX1", "RX2", "RX3"]
    assert list(tt._pcs_rx_boxes) == ["RX0", "RX1", "RX2", "RX3"]

    # 2) Loopback sonucunu ekle -> Ballard / PCS'ye geçip dönünce sonuç korunmalı
    tt.set_mode("loopback")
    r_lb = selftest.TestResult("single", "Tek Word", "HS", "PASS", [selftest.Check("RX0 OK", True, "1/1")], duration_s=0.1)
    tt.add_result(r_lb)
    tt.set_report({
        "results": [r_lb], "counts": {"PASS": 1, "FAIL": 0, "ERROR": 0, "SKIP": 0},
        "passed": True, "aborted": False, "duration_s": 0.1,
        "setup": {"rx": ["RX0"], "tb": True, "speeds": ["HS"]}, "started": "2026-11-27 12:00:00",
    })
    assert tt.tree_lb.topLevelItemCount() == 1
    assert tt.tree_lb.itemWidget(tt.tree_lb.topLevelItem(0), 5) is not None  # ⓘ düğmesi

    # 3) TestInfoDialog (ⓘ) düzgün açılıp içeriği göstermeli
    dlg = TestInfoDialog(tt, test_docs.get_test_doc("gapviol"), fail_detail="Tur #1 · [Hat: RX2] · Gap Violation")
    dlg.show()
    app.processEvents()
    assert dlg.isVisible()
    dlg.accept()
    app.processEvents()

    # 4) PCS HATA İLE DURDU -> renkli log + hat filtresi + Okunan Veriler'de İncele
    tt.set_mode("pcs")
    assert tt.result_stack.currentIndex() == 2
    t_halt = {
        "mode": "pcs", "timestamp": "2026-11-27 12:00:01", "pcs_base": 0, "pcs_id": 0x5EC00200,
        "imem_size": 1024, "dmem_size": 256, "imem_cnt": 562, "pcs_state": "RUNNING", "pcs_busy": True,
        "pcs_err": False, "pcs_pc": 300, "pcs_err_code": 0, "pcs_err_text": "", "pcs_err_pc": 0,
        "pcs_err_addr": 0, "recognized": True, "signature": 0xA4292101, "run_state": "HATA İLE DURDU",
        "halted_on_fail": True, "stop_on_fail": True,
        "clk_hz": 50_000_000, "ip_base": 0x00010000, "gap_ms": 500.0, "max_rounds": 0,
        "total_rounds": 1, "pass_rounds": 0, "fail_rounds": 1, "pass_rate_pct": 0.0, "consec_pass": 0,
        "last_round_failed": True, "last_dur_ms": 11.2, "max_noise_clk": 0,
        "tests": [
            {"idx": 3, "tid": "single_hs", "title": "HS Tek Word", "hint": "HS yol", "fails": 1, "last_failed": True, "ever_failed": True, "fail_channels": ["RX2"]},
        ],
        "channels": [
            {"idx": 0, "code": 0, "name": "RX0", "fails": 0},
            {"idx": 1, "code": 2, "name": "RX2", "fails": 1},
        ],
        "first_fail": {"round": 1, "test_idx": 3, "test_id": "single_hs", "test_title": "HS Tek Word",
                       "channel": "RX2", "channel_code": 2, "sub_code": 10, "reason": "LAST_WORD uyuşmadı",
                       "expected": 0x11111111, "got": 0x11111011},
        "last_fail": {"round": 1, "test_idx": 3, "test_id": "single_hs", "test_title": "HS Tek Word",
                      "channel": "RX2", "channel_code": 2, "sub_code": 10, "reason": "LAST_WORD uyuşmadı",
                      "expected": 0x11111111, "got": 0x11111011},
        "passed": False,
    }
    tt.set_pcs_telemetry(t_halt)
    win._sync_pcs_control_state(t_halt)
    assert tt.pcs_tree.topLevelItemCount() == 1
    assert tt.pcs_tree.topLevelItem(0).text(0) == "KALDI"
    assert tt.pcs_tree.itemWidget(tt.pcs_tree.topLevelItem(0), 5) is not None  # ⓘ düğmesi
    assert tt.pcs_ch_tree.topLevelItemCount() == 2
    assert tt._pcs_last_fail_ch == "RX2"
    assert "HATA İLE DURDU" in tt.pill.text()
    assert "RX2" in tt.txt_pcs_log.toPlainText()

    # Hat filtresini RX0 seçince RX2 hatası gizlenmeli, Tüm Hatlar'da geri gelmeli
    idx_rx0 = tt.cb_pcs_log_filter.findData("RX0")
    assert idx_rx0 >= 0
    tt.cb_pcs_log_filter.setCurrentIndex(idx_rx0)
    assert "RX2" not in tt.txt_pcs_log.toPlainText()
    tt.cb_pcs_log_filter.setCurrentIndex(0)
    assert "RX2" in tt.txt_pcs_log.toPlainText()

    # Okunan Veriler'de İncele -> RX2 seçilip Okunan Veriler sekmesine geçip okumalı
    win.do_inspect_pcs_channel("RX2")
    _wait(app, win)
    assert win.current_channel() == "RX2"
    assert win.tabs.currentWidget() is win.read_tab
    assert len(win.sessions) == 1

    # Loopback'a geri dönünce önceki Loopback sonucu hâlâ duruyor olmalı
    tt.set_mode("loopback")
    assert tt.result_stack.currentIndex() == 0
    assert tt.tree_lb.topLevelItemCount() == 1
    assert "GEÇTİ" in tt.pill.text()

    # 5) ControlTab outdated_bar döngüsü: running -> stale -> Şimdi Yenile ile temizlenme
    win.control_tab.set_outdated("running")
    assert win.control_tab.outdated_bar.isVisibleTo(win.control_tab)
    assert "AKTİF" in win.control_tab.outdated_pill.text()
    win.control_tab.set_outdated("stale")
    assert "GÜNCEL DEĞİL" in win.control_tab.outdated_pill.text()
    win.control_tab._refresh_all_now()
    _wait(app, win)
    assert not win.control_tab.outdated_bar.isVisibleTo(win.control_tab)

    tt.stop_pcs_poll()
    win._closing = True
    win.close()
    win.bus.shutdown()
    app.processEvents()





def test_line_capture_tab_and_waveform_smoke():
    """RX hat yakalama sekmesi: SimClient PCS'si ile yakala, waveform'u tüm modlarda çiz."""
    import time
    app = _app()
    win = MainWindow(client=SimClient(num_rx=2))
    _wait(app, win)
    tab = win.linecap_tab
    win.tabs.setCurrentWidget(tab)
    end = time.monotonic() + 5                      # PCS keşfi arka planda
    while tab.cb_pcs.currentData() is None and time.monotonic() < end:
        app.processEvents()
        time.sleep(0.01)
    assert tab.cb_pcs.currentData() is not None
    for w in tab.chan_checks.values():
        w.setChecked(True)
    tab.start()
    end = time.monotonic() + 1.5
    worst = 0.0
    while time.monotonic() < end:
        a = time.perf_counter()
        app.processEvents()
        worst = max(worst, time.perf_counter() - a)
        time.sleep(0.01)
    assert tab.running and len(tab.cap.t) > 20
    assert worst < 0.5                              # arayüz okuma sırasında donmamalı
    tab.open_wave()
    wave = tab.wave
    view = wave.view
    for mode in ("Birleşik", "Ayrı", "İkisi"):
        for c in range(tab.cap.k):
            view.modes[c] = mode
        view.fit()
        img = wave.grab()
        assert not img.isNull()
    assert view.describe(tab.cap.t[len(tab.cap.t) // 2])
    tab.stop()
    end = time.monotonic() + 3
    while tab.running and time.monotonic() < end:
        app.processEvents()
        time.sleep(0.01)
    assert not tab.running
    wave.close()
    win._closing = True
    win.close()


def test_capture_keeps_the_window_off_the_link():
    """RX hat yakalama sürerken pencerenin kartla ilgili işleri çalışmaz; kilit zorla bırakılırsa
    yakalama durdurulur."""
    import threading
    app = _app()
    sim = SimClient(num_rx=2, has_tx=True, has_txbit=True)
    win = MainWindow(client=sim)
    _wait(app, win)
    assert win.btn_read_rx.isEnabled()
    gate = threading.Event()
    win.linecap_tab.thread = threading.Thread(target=gate.wait, daemon=True)   # yakalama "sürüyor"
    win.linecap_tab.thread.start()
    stopped = []
    win.linecap_tab.stop = lambda: stopped.append(True)
    try:
        win._update_controls()
        assert win.capturing and not win.btn_read_rx.isEnabled() and not win.btn_send_rx.isEnabled()
        before = win.bus.pending
        win.do_refresh_status()
        assert win.bus.pending == before and not win._run_job("x", lambda: None)
        win._on_studio_event({"event": "locks_lost", "locks": [1], "reason": "forced"})
        assert stopped
    finally:
        gate.set()
        win.linecap_tab.thread.join(1)
        win.linecap_tab.thread = None
    win._update_controls()
    assert win.btn_read_rx.isEnabled()
    win._closing = True
    win.close()
    win.bus.shutdown()
    win.telem_bus.shutdown()
    app.processEvents()
