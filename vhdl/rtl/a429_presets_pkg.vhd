--------------------------------------------------------------------------------
-- Dosya    : a429_presets_pkg.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Preset paketi
--
-- Görev:
--   High Speed (100 kbps) ve Low Speed (12.5 kbps) RX / TX preset'lerinin
--   50 MHz için hesaplanmış VARSAYILAN değerlerini tutar.
--
-- Çalışma:
--   * Kanallar reset sonrası ve CFG.SEL = "00" / "01" seçilip CFG.APPLY
--     verildiğinde preset değerlerini aktif config'e yükler.
--   * Asıl kullanılan preset'ler bu sabitler DEĞİLDİR: gen_axil_spec.py,
--     --clk-hz ile verilen sistem saatine göre preset'leri a429/presets.py ile
--     hesaplar ve üretilen arinc429_ip.vhd içinden arinc429_core -> kanal ->
--     cfg_sel zincirine G_*_PRESET_HS/LS record generic'leriyle geçirir.
--   * Bu paketteki sabitler yalnızca o generic'lerin varsayılanıdır; birim
--     testleri ve core'u generator'sız kullanan tasarımlar 50 MHz değerlerini
--     görür.
--
-- Gereksinimler:
--   REQ-1 : Tüm preset süreleri sıfırdan büyük ve geçerli ARINC 429 zamanlama
--           sınırları içinde olmalıdır (reset sonrası alıcı kilitlenmemelidir).
--   REQ-2 : Değerler ARINC 429 Test Aracı modeliyle (a429/model.py,
--           a429/txcfg.py) 50 MHz, HI-8591 alıcı, HI-8597 line driver ve
--           LVCMOS33 için hesaplanmıştır. Farklı saat için bu dosya
--           DEĞİŞTİRİLMEZ; top gen_axil_spec.py --clk-hz ile yeniden üretilir.
--   REQ-3 : Preset'lerde parity modu Odd (C_PAR_ODD), TX eğim pini HS için
--           '1' (1.5 µs), LS için '0' (10 µs) olmalıdır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.a429_pkg.all;

package a429_presets_pkg is

    -- RX High Speed (100 kbps @ 50 MHz). Bit 10 µs = 500 clk; kabul aralıkları
    -- ±%2.5 bit toleransı, ±%5 test toleransı, alıcı eşik/gecikme etkileri ve
    -- ±50 ppm saat toleransı ile genişletilmiştir.
    constant C_RX_PRESET_HS : t_rx_cfg := (
        glitch_filter_size => u16(21),     -- 0.42 µs
        min_pulse          => u16(87),     -- 1.74 µs
        max_pulse          => u16(401),    -- 8.02 µs
        min_bit            => u16(463),    -- 9.26 µs
        max_bit            => u16(539),    -- 10.78 µs
        max_pulse_err      => u16(8),      -- pulse fazında en fazla 8 glitch clk
        max_null_err       => u16(10),     -- null fazında en fazla 10 glitch clk
        max_gap_err        => u16(185),    -- gap'te en fazla 185 glitch clk
        parity_mode        => C_PAR_ODD
    );

    -- RX Low Speed (12.5 kbps @ 50 MHz). Bit 80 µs = 4000 clk.
    constant C_RX_PRESET_LS : t_rx_cfg := (
        glitch_filter_size => u16(259),    -- 5.18 µs
        min_pulse          => u16(1039),   -- 20.78 µs
        max_pulse          => u16(2850),   -- 57 µs
        min_bit            => u16(3704),   -- 74.08 µs
        max_bit            => u16(4306),   -- 86.12 µs
        max_pulse_err      => u16(103),
        max_null_err       => u16(112),
        max_gap_err        => u16(1481),
        parity_mode        => C_PAR_ODD
    );

    -- TX High Speed (100 kbps @ 50 MHz): 5 µs pulse, 5 µs null, 40 µs (4 bit) gap, SLP = 1
    constant C_TX_PRESET_HS : t_tx_cfg := (
        pulse_dur => u16(250),
        null_dur  => u16(250),
        gap_dur   => u32(2000),
        slp       => '1'
    );

    -- TX Low Speed (12.5 kbps @ 50 MHz): 40 µs pulse, 40 µs null, 320 µs (4 bit) gap, SLP = 0
    constant C_TX_PRESET_LS : t_tx_cfg := (
        pulse_dur => u16(2000),
        null_dur  => u16(2000),
        gap_dur   => u32(16000),
        slp       => '0'
    );

end package a429_presets_pkg;
