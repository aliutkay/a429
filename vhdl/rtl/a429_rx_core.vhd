--------------------------------------------------------------------------------
-- Dosya    : a429_rx_core.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : RX ön ucu (rx_core)
--
-- Görev:
--   Alıcı entegresinin asenkron çıkışlarını çözülmüş Word, Bit Diagnostic ve
--   hata olaylarına çeviren RX ön ucu: a429_cdc_sync -> a429_glitch_filter ->
--   a429_rx_decoder zincirini tek blokta toplar.
--
-- Çalışma:
--   * pin_high / pin_low önce G_SYNC_STAGES kademeli CDC senkronizöründen
--     geçerek IP clock'una alınır.
--   * Senkronlanmış hat (sync_vec) iki yere gider: teşhis için doğrudan
--     line_high / line_low çıkışlarına (STATUS.LINE_HIGH / LINE_LOW; filtre
--     uygulanmamış ham seviye) ve glitch filtresine.
--   * Glitch filtresi kısa gürültüleri bastırır; filtrelenmiş hat ve faz
--     başına glitch clk toplamı (glitch_win_cnt) decoder'a verilir.
--   * Decoder Word'ü, bit ölçümlerini ve hata bayraklarını üretir; bu
--     çıkışlar doğrudan kanalın logger'ına ve (TX BIT'te) checker'ına gider.
--   * Pin'den decoder'a sabit gecikme G_SYNC_STAGES + cfg_glitch_size + 1
--     clock'tur. Tüm kenarlar aynı miktarda geciktiği için pulse, null ve gap
--     ölçümleri hattaki gerçek sürelere eşittir.
--
-- Gereksinimler:
--   REQ-1 : pin_high / pin_low önce G_SYNC_STAGES kademeli CDC
--           senkronizöründen, sonra tek sembol glitch filtresinden geçirilerek
--           a429_rx_decoder'a verilir.
--   REQ-2 : Pin -> decoder sabit gecikmesi G_SYNC_STAGES + cfg_glitch_size + 1
--           clock'tur; pulse, null ve gap süre ölçümleri korunur.
--   REQ-3 : rst_n (senkron kanal reseti, soft reset dahil) CDC senkronizörünü,
--           glitch filtresini ve decoder'ı sıfırlar.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity a429_rx_core is
    generic (
        G_SYNC_STAGES : positive := 4;    -- CDC senkronizör kademe sayısı
        G_SIZE_W      : positive := 16;   -- glitch_size genişliği
        G_DUR_W       : positive := 16;   -- pulse / null / bit süre sayaçlarının genişliği
        G_GAP_W       : positive := 32;   -- gap süre sayacının genişliği
        G_CNT_W       : positive := 16    -- glitch sayaçlarının genişliği
    );
    port (
        clk                 : in  std_logic;                                -- IP clock'u
        rst_n               : in  std_logic;                                -- senkron reset, aktif-düşük (kanal reseti)

        -- ARINC 429 alıcı entegresi çıkışları (asenkron)
        pin_high            : in  std_logic;                                -- alıcı ROUTA
        pin_low             : in  std_logic;                                -- alıcı ROUTB

        -- Config (kanalın aktif config'i)
        cfg_glitch_size     : in  std_logic_vector(G_SIZE_W - 1 downto 0);  -- glitch filtresi boyu (clk)
        cfg_min_pulse       : in  std_logic_vector(G_DUR_W - 1 downto 0);   -- en kısa pulse (clk)
        cfg_max_pulse       : in  std_logic_vector(G_DUR_W - 1 downto 0);   -- en uzun pulse (clk)
        cfg_min_bit         : in  std_logic_vector(G_DUR_W - 1 downto 0);   -- en kısa bit (clk)
        cfg_max_bit         : in  std_logic_vector(G_DUR_W - 1 downto 0);   -- en uzun bit (clk)
        cfg_max_pulse_err   : in  std_logic_vector(G_CNT_W - 1 downto 0);   -- pulse gürültü limiti (glitch clk)
        cfg_max_null_err    : in  std_logic_vector(G_CNT_W - 1 downto 0);   -- null gürültü limiti (glitch clk)
        cfg_max_gap_err     : in  std_logic_vector(G_CNT_W - 1 downto 0);   -- gap gürültü limiti (glitch clk)
        cfg_parity_mode     : in  std_logic_vector(1 downto 0);             -- "00" yok, "01" Odd, "10" Even

        -- Word
        word_start          : out std_logic;                                -- bit 0 pulse'ının ilk clock'u (1 clock)
        word_data           : out std_logic_vector(31 downto 0);            -- alınan Word
        word_gap_dur        : out std_logic_vector(G_GAP_W - 1 downto 0);   -- Word'den önceki gap (clk)
        word_gap_err_cnt    : out std_logic_vector(G_CNT_W - 1 downto 0);   -- gap'teki glitch clk
        word_valid          : out std_logic;                                -- hatasız Word (1 clock)

        -- Bit Diagnostic
        bit_idx             : out std_logic_vector(4 downto 0);             -- tamamlanan bit (0..31)
        bit_pulse_dur       : out std_logic_vector(G_DUR_W - 1 downto 0);   -- pulse süresi (clk)
        bit_null_dur        : out std_logic_vector(G_DUR_W - 1 downto 0);   -- null süresi (clk)
        bit_pulse_err_cnt   : out std_logic_vector(G_CNT_W - 1 downto 0);   -- pulse glitch clk
        bit_null_err_cnt    : out std_logic_vector(G_CNT_W - 1 downto 0);   -- null glitch clk
        bit_valid           : out std_logic;                                -- bit ölçümü geçerli (1 clock)

        -- Hatalar (her biri 1 clock)
        err_bus_fault       : out std_logic;                                -- hat "11"
        err_noise_violation : out std_logic;                                -- faz gürültüsü limiti aştı
        err_gap_violation   : out std_logic;                                -- gap 4 bitten kısa
        err_bit_early       : out std_logic;                                -- bit min_bit'ten kısa
        err_pulse_glitch    : out std_logic;                                -- pulse kısa / polarite değişti
        err_pulse_stuck     : out std_logic;                                -- pulse max_pulse'ı aştı
        err_bit_timeout     : out std_logic;                                -- bit max_bit içinde bitmedi
        err_parity          : out std_logic;                                -- parity hatası
        err_addr            : out std_logic_vector(15 downto 0);            -- hatanın yeri (bit no, 32 = gap)
        err_data            : out std_logic_vector(31 downto 0);            -- hatanın verisi

        -- Glitch istatistiği
        glitch_tick         : out std_logic;                                -- her glitch olayında 1 clock
        glitch_total_cnt    : out std_logic_vector(G_CNT_W - 1 downto 0);   -- toplam glitch olayı (doyumlu)

        -- Teşhis (STATUS): senkronlanmış ham hat seviyesi ve decoder senkron bekleme durumu
        line_high           : out std_logic;                                -- filtresiz HIGH seviyesi
        line_low            : out std_logic;                                -- filtresiz LOW seviyesi
        sync_wait           : out std_logic                                 -- decoder temiz NULL bekliyor
    );
end entity a429_rx_core;

architecture rtl of a429_rx_core is

    signal pin_vec        : std_logic_vector(1 downto 0);            -- asenkron pin çifti (HIGH & LOW)
    signal sync_vec       : std_logic_vector(1 downto 0);            -- IP clock'una senkronlanmış pin çifti
    signal rx_high_f      : std_logic;                               -- filtrelenmiş HIGH
    signal rx_low_f       : std_logic;                               -- filtrelenmiş LOW
    signal glitch_win_cnt : std_logic_vector(G_CNT_W - 1 downto 0);  -- faz başına glitch clk toplamı

begin

    pin_vec <= pin_high & pin_low;

    -- Teşhis çıkışları filtreden önce alınır: hattın gerçek seviyesini gösterir
    line_high <= sync_vec(1);
    line_low  <= sync_vec(0);

    -- 1) Asenkron pinleri IP clock'una al
    u_cdc : entity work.a429_cdc_sync
        generic map (G_STAGES => G_SYNC_STAGES, G_WIDTH => 2, G_RST_VALUE => '0')
        port map (clk => clk, rst_n => rst_n, async_in => pin_vec, sync_out => sync_vec);

    -- 2) Kısa gürültüleri bastır, faz gürültüsünü ölç
    u_filter : entity work.a429_glitch_filter
        generic map (G_SIZE_W => G_SIZE_W, G_CNT_W => G_CNT_W)
        port map (
            clk              => clk,
            rst_n            => rst_n,
            glitch_size      => cfg_glitch_size,
            rx_high_in       => sync_vec(1),
            rx_low_in        => sync_vec(0),
            rx_high_out      => rx_high_f,
            rx_low_out       => rx_low_f,
            glitch_tick      => glitch_tick,
            glitch_total_cnt => glitch_total_cnt,
            glitch_win_cnt   => glitch_win_cnt
        );

    -- 3) Bitleri ve Word'ü çöz, hataları tespit et
    u_decoder : entity work.a429_rx_decoder
        generic map (G_DUR_W => G_DUR_W, G_GAP_W => G_GAP_W, G_CNT_W => G_CNT_W)
        port map (
            clk                 => clk,
            rst_n               => rst_n,
            cfg_min_pulse       => cfg_min_pulse,
            cfg_max_pulse       => cfg_max_pulse,
            cfg_min_bit         => cfg_min_bit,
            cfg_max_bit         => cfg_max_bit,
            cfg_max_pulse_err   => cfg_max_pulse_err,
            cfg_max_null_err    => cfg_max_null_err,
            cfg_max_gap_err     => cfg_max_gap_err,
            cfg_parity_mode     => cfg_parity_mode,
            rx_high             => rx_high_f,
            rx_low              => rx_low_f,
            glitch_cnt          => glitch_win_cnt,
            word_start          => word_start,
            word_data           => word_data,
            word_gap_dur        => word_gap_dur,
            word_gap_err_cnt    => word_gap_err_cnt,
            word_valid          => word_valid,
            bit_idx             => bit_idx,
            bit_pulse_dur       => bit_pulse_dur,
            bit_null_dur        => bit_null_dur,
            bit_pulse_err_cnt   => bit_pulse_err_cnt,
            bit_null_err_cnt    => bit_null_err_cnt,
            bit_valid           => bit_valid,
            err_bus_fault       => err_bus_fault,
            err_noise_violation => err_noise_violation,
            err_gap_violation   => err_gap_violation,
            err_bit_early       => err_bit_early,
            err_pulse_glitch    => err_pulse_glitch,
            err_pulse_stuck     => err_pulse_stuck,
            err_bit_timeout     => err_bit_timeout,
            err_parity          => err_parity,
            err_addr            => err_addr,
            err_data            => err_data,
            sync_wait           => sync_wait
        );

end architecture rtl;
