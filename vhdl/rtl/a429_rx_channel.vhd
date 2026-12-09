--------------------------------------------------------------------------------
-- Dosya    : a429_rx_channel.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : RX kanalı
--
-- Görev:
--   Tek bir alıcı kanalını oluşturur. Aynı entity hem RX kanalları
--   (G_HAS_CHECKER = false) hem TX BIT kanalı (G_HAS_CHECKER = true) için
--   kullanılır.
--
-- Çalışma:
--   * Veri yolu: pin -> a429_rx_core (CDC + glitch filtresi + decoder) ->
--     a429_rx_logger -> üç a429_sdp_ram (Word, Error, Bit Diagnostic).
--     a429_rx_cfg_sel kanalın aktif config'ini decoder'a ve filtreye verir.
--   * TX BIT kanalında a429_word_checker, TX'in gönderdiği Word'leri bu
--     kanalın aldığı Word'lerle karşılaştırır ve hatalarını logger'a verir.
--   * Kanal reseti: rst_n (core'dan gelen senkron donanım reseti) ve soft_rst
--     (SOFT_RESET.RXn / TXBIT / RST_ALL) tek bir register'da ch_rst_n olarak
--     birleşir; tüm alt bloklar yalnızca ch_rst_n'i görür.
--   * RAM okuma işaretçileri (host tarafı): her RAM için bir işaretçi
--     (r_*_ptr) vardır.
--       - *_RADDR yazıldığında (wr_strobe) işaretçi o adrese yüklenir.
--       - Kaydın son register'ı okunduğunda (rd_strobe) işaretçi dairesel
--         olarak 1 artar; Bit işaretçisinde {word_idx, bit_idx} birlikte
--         arttığı için bit 31'den sonra bir sonraki Word'ün bit 0'ına geçilir.
--       - RAM okuması 1 clock gecikmelidir. İşaretçinin bir sonraki değeri
--         (next_*_ptr) doğrudan RAM'in raddr girişine verildiği için RAM
--         çıkışı, işaretçi register'ı güncellendiği clock'ta hazır olur.
--   * Akış (stream) okuma: WORD_STREAM / ERR_STREAM / BIT_STREAM register'ları
--     her okunuşta kaydın sıradaki 32-bit parçasını verir (r_*_part). Kaydın
--     son parçası okununca parça sayacı 0'a döner ve işaretçi 1 artar; böylece
--     sabit adresli tek bir burst okuma (Word: 5N, Error: 4N, Bit: 2N okuma)
--     RAM'deki N kaydı baştan sona okur. *_RADDR yazımı, CTRL.CLEAR, kanal
--     reseti veya kaydın eski usul son register okuması parça sayacını sıfırlar.
--   * Register okuma eşlemesi: RAM satırları alanlarına bölünerek reg_out
--     record'una (RD_* register'ları) verilir.
--
-- Gereksinimler:
--   REQ-1 : G_HAS_CHECKER = true iken Word Checker sentezlenir; false iken
--           checker kaynak harcamaz ve ilgili çıkışlar açıkça '0' sürülür.
--   REQ-2 : G_BITDIAG_EN = true iken 2^G_BITDIAG_WORDS_LOG2 × 32 satırlık
--           64-bit Bit Diagnostic RAM sentezlenir; false iken okuma '0' döner.
--   REQ-3 : Otomatik artan okuma işaretçileri (wr_strobe + rd_strobe):
--             * *_RADDR yazıldığında (*_raddr_wr = '1') işaretçi o adrese yüklenir.
--             * Kaydın son RD register'ı okunduğunda (*_rd_last = '1') işaretçi
--               dairesel 1 artar (BIT'te bit 31 -> sonraki Word bit 0).
--             * next_*_ptr doğrudan RAM raddr'a sürülerek 1 clock gecikme gizlenir.
--   REQ-4 : Kanal reseti (rst_n / soft_rst) veya CTRL.CLEAR okuma
--           işaretçilerini de sıfırlar.
--   REQ-5 : Akış register'ları: parça sırası Word = TS_MSB, TS_LSB, DATA, GAP,
--           GAP_ERR; Error = TS_MSB, TS_LSB, INFO, DATA; Bit = PULSE, NULL
--           (RD_* register'larıyla aynı bit düzeni). Son parçada işaretçi +1.
--           Ardışık iki akış okuması arasında en az 2 clock olmalıdır (RAM ve
--           parça sayacı strobe'dan 2 clock sonra güncellenir).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.a429_pkg.all;
use work.a429_presets_pkg.all;

entity a429_rx_channel is
    generic (
        G_PRESET_HS          : t_rx_cfg := C_RX_PRESET_HS;   -- High Speed preset (clk)
        G_PRESET_LS          : t_rx_cfg := C_RX_PRESET_LS;   -- Low Speed preset (clk)
        G_SYNC_STAGES        : positive := 4;                -- giriş CDC kademe sayısı
        G_WORD_DEPTH_LOG2    : positive := 8;                -- Word RAM derinliği (log2)
        G_ERR_DEPTH_LOG2     : positive := 8;                -- Error RAM derinliği (log2)
        G_BITDIAG_WORDS_LOG2 : positive := 3;                -- Bit Diagnostic Word sayısı (log2)
        G_BITDIAG_EN         : boolean  := true;             -- Bit Diagnostic RAM'i sentezle
        G_HAS_CHECKER        : boolean  := false;            -- Word Checker sentezle (TX BIT kanalı)
        G_CHK_FIFO_DEPTH     : positive := 4;                -- checker beklenen Word FIFO derinliği
        G_RAM_STYLE          : string   := "auto"            -- a429_sdp_ram RAM stili (araç attribute'ları)
    );
    port (
        clk           : in  std_logic;                       -- IP clock'u
        rst_n         : in  std_logic;                       -- senkron donanım reseti, aktif-düşük (core'dan)
        soft_rst      : in  std_logic;                       -- kanal yumuşak reseti (SOFT_RESET.RXn / TXBIT / RST_ALL)

        -- Fiziksel girişler (alıcı entegresi ROUTA / ROUTB)
        pin_high      : in  std_logic;                       -- alıcı ROUTA (asenkron)
        pin_low       : in  std_logic;                       -- alıcı ROUTB (asenkron)

        -- Global sinyaller
        ts_now        : in  std_logic_vector(63 downto 0);   -- ortak zaman damgası
        global_freeze : in  std_logic;                       -- GLOBAL_FREEZE: tüm logger'ları dondur

        -- Checker için TX olayları (G_HAS_CHECKER = true ise kullanılır)
        tx_word_start : in  std_logic := '0';                -- TX Word göndermeye başladı
        tx_word_tx    : in  std_logic_vector(31 downto 0) := (others => '0');   -- gönderilen Word

        -- AXI4-Lite register arayüzü
        reg_in        : in  t_rx_reg_in;                     -- kanal kontrol / config / RADDR register'ları
        reg_out       : out t_rx_reg_out                     -- kanal durum / sayaç / RAM okuma register'ları
    );
end entity a429_rx_channel;

architecture rtl of a429_rx_channel is
    signal ch_rst_n            : std_logic;   -- rst_n AND NOT soft_rst (register'lı kanal reseti)
    signal act_cfg             : t_rx_cfg;    -- aktif config (cfg_sel -> rx_core, ACT_*)
    signal act_mode            : std_logic_vector(1 downto 0);   -- aktif mod (STATUS.ACT_CFG)

    -- rx_core -> logger / checker: Word, Bit Diagnostic ve hata olayları
    signal word_start          : std_logic;
    signal word_data           : std_logic_vector(31 downto 0);
    signal word_gap_dur        : std_logic_vector(31 downto 0);
    signal word_gap_err_cnt    : std_logic_vector(15 downto 0);
    signal word_valid          : std_logic;

    signal bit_idx             : std_logic_vector(4 downto 0);
    signal bit_pulse_dur       : std_logic_vector(15 downto 0);
    signal bit_null_dur        : std_logic_vector(15 downto 0);
    signal bit_pulse_err_cnt   : std_logic_vector(15 downto 0);
    signal bit_null_err_cnt    : std_logic_vector(15 downto 0);
    signal bit_valid           : std_logic;

    signal err_bus_fault       : std_logic;
    signal err_noise_violation : std_logic;
    signal err_gap_violation   : std_logic;
    signal err_bit_early       : std_logic;
    signal err_pulse_glitch    : std_logic;
    signal err_pulse_stuck     : std_logic;
    signal err_bit_timeout     : std_logic;
    signal err_parity          : std_logic;
    signal err_addr            : std_logic_vector(15 downto 0);
    signal err_data            : std_logic_vector(31 downto 0);
    signal rx_err_any          : std_logic;

    -- Not: Başlangıç değeri (:=) kullanılmaz; checker / BITDIAG kapalıyken bu
    -- sinyaller aşağıdaki gen_no_* bloklarında açıkça '0' sürülür (başlangıç
    -- değerini desteklemeyen sentez araçları / ASIC akışları için taşınabilir).
    signal chk_mismatch        : std_logic;
    signal chk_no_echo         : std_logic;
    signal chk_unexpected      : std_logic;
    signal chk_addr            : std_logic_vector(15 downto 0);
    signal chk_data            : std_logic_vector(31 downto 0);
    signal chk_ok_cnt          : std_logic_vector(31 downto 0);
    signal chk_err_cnt         : std_logic_vector(31 downto 0);
    signal chk_fifo_level      : std_logic_vector(3 downto 0);
    signal chk_fifo_ovf        : std_logic;

    -- RAM portları ve host okuma işaretçileri (r_*_ptr: mevcut, next_*_ptr: bir sonraki)
    signal word_we             : std_logic;
    signal word_waddr          : std_logic_vector(G_WORD_DEPTH_LOG2 - 1 downto 0);
    signal word_wdata          : std_logic_vector(143 downto 0);
    signal word_rdata          : std_logic_vector(143 downto 0);
    signal r_word_ptr          : unsigned(G_WORD_DEPTH_LOG2 - 1 downto 0);
    signal next_word_ptr       : unsigned(G_WORD_DEPTH_LOG2 - 1 downto 0);

    signal err_we              : std_logic;
    signal err_waddr           : std_logic_vector(G_ERR_DEPTH_LOG2 - 1 downto 0);
    signal err_wdata           : std_logic_vector(127 downto 0);
    signal err_rdata           : std_logic_vector(127 downto 0);
    signal r_err_ptr           : unsigned(G_ERR_DEPTH_LOG2 - 1 downto 0);
    signal next_err_ptr        : unsigned(G_ERR_DEPTH_LOG2 - 1 downto 0);

    signal bit_we              : std_logic;
    signal bit_waddr           : std_logic_vector(G_BITDIAG_WORDS_LOG2 + 4 downto 0);
    signal bit_wdata           : std_logic_vector(63 downto 0);
    signal bit_rdata           : std_logic_vector(63 downto 0);
    signal r_bit_ptr           : unsigned(G_BITDIAG_WORDS_LOG2 + 4 downto 0);
    signal next_bit_ptr        : unsigned(G_BITDIAG_WORDS_LOG2 + 4 downto 0);

    -- Akış okuma parça sayaçları (kaydın sıradaki 32-bit parçası)
    signal r_word_part         : unsigned(2 downto 0);   -- 0..4
    signal r_err_part          : unsigned(1 downto 0);   -- 0..3
    signal r_bit_part          : std_logic;              -- 0..1
    signal word_adv            : std_logic;              -- Word işaretçisi +1
    signal err_adv             : std_logic;              -- Error işaretçisi +1
    signal bit_adv             : std_logic;              -- Bit işaretçisi +1
begin

    -- Kanal reseti (reset almayan tek register): donanım reseti (rst_n, senkron)
    -- ve kanal yumuşak reseti (soft_rst) burada birleşir. Alt modüller yalnızca
    -- ch_rst_n'e bakar; reset kanal başına ayrı bir ağdan dağıtılır.
    process (clk)
    begin
        if rising_edge(clk) then
            ch_rst_n <= rst_n and not soft_rst;
        end if;
    end process;

    -- Aktif config seçimi (HS / LS / Custom, CFG.APPLY ile)
    u_cfg : entity work.a429_rx_cfg_sel
        generic map (G_PRESET_HS => G_PRESET_HS, G_PRESET_LS => G_PRESET_LS)
        port map (
            clk       => clk,
            rst_n     => ch_rst_n,
            cfg_sel   => reg_in.cfg_sel,
            cfg_apply => reg_in.cfg_apply,
            cust_cfg  => reg_in.cust,
            act_cfg   => act_cfg,
            act_mode  => act_mode
        );

    -- RX ön ucu: pin -> CDC -> glitch filtresi -> decoder
    u_core : entity work.a429_rx_core
        generic map (
            G_SYNC_STAGES => G_SYNC_STAGES,
            G_SIZE_W      => 16,
            G_DUR_W       => 16,
            G_GAP_W       => 32,
            G_CNT_W       => 16
        )
        port map (
            clk                 => clk,
            rst_n               => ch_rst_n,
            pin_high            => pin_high,
            pin_low             => pin_low,
            cfg_glitch_size     => act_cfg.glitch_filter_size,
            cfg_min_pulse       => act_cfg.min_pulse,
            cfg_max_pulse       => act_cfg.max_pulse,
            cfg_min_bit         => act_cfg.min_bit,
            cfg_max_bit         => act_cfg.max_bit,
            cfg_max_pulse_err   => act_cfg.max_pulse_err,
            cfg_max_null_err    => act_cfg.max_null_err,
            cfg_max_gap_err     => act_cfg.max_gap_err,
            cfg_parity_mode     => act_cfg.parity_mode,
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
            glitch_tick         => open,
            glitch_total_cnt    => open,
            line_high           => reg_out.status_line_high,
            line_low            => reg_out.status_line_low,
            sync_wait           => reg_out.status_sync_wait
        );

    -- TX BIT Word Checker (yalnızca G_HAS_CHECKER = true)
    gen_checker : if G_HAS_CHECKER generate
        u_chk : entity work.a429_word_checker
            generic map (G_FIFO_DEPTH => G_CHK_FIFO_DEPTH)
            port map (
                clk            => clk,
                rst_n          => ch_rst_n,
                chk_en         => reg_in.chk_enable,
                chk_clear      => reg_in.chk_clear,
                chk_timeout    => reg_in.chk_timeout,
                chk_route_ok   => '1',
                ts_now         => ts_now,
                tx_word_start  => tx_word_start,
                tx_word_tx     => tx_word_tx,
                rx_word_data   => word_data,
                rx_word_valid  => word_valid,
                rx_err_any     => rx_err_any,
                chk_mismatch   => chk_mismatch,
                chk_no_echo    => chk_no_echo,
                chk_unexpected => chk_unexpected,
                chk_addr       => chk_addr,
                chk_data       => chk_data,
                chk_ok_cnt     => chk_ok_cnt,
                chk_err_cnt    => chk_err_cnt,
                chk_fifo_level => chk_fifo_level,
                chk_fifo_ovf   => chk_fifo_ovf
            );
    end generate;

    -- Checker yoksa çıkışları açıkça sıfıra bağla (başlangıç değerine güvenilmez)
    gen_no_checker : if not G_HAS_CHECKER generate
        chk_mismatch   <= '0';
        chk_no_echo    <= '0';
        chk_unexpected <= '0';
        chk_addr       <= (others => '0');
        chk_data       <= (others => '0');
        chk_ok_cnt     <= (others => '0');
        chk_err_cnt    <= (others => '0');
        chk_fifo_level <= (others => '0');
        chk_fifo_ovf   <= '0';
    end generate;

    -- Kayıt motoru: Word / Error / Bit Diagnostic RAM'lerine yazar, sayaçları tutar
    u_logger : entity work.a429_rx_logger
        generic map (
            G_WORD_DEPTH_LOG2    => G_WORD_DEPTH_LOG2,
            G_ERR_DEPTH_LOG2     => G_ERR_DEPTH_LOG2,
            G_BITDIAG_WORDS_LOG2 => G_BITDIAG_WORDS_LOG2,
            G_BITDIAG_EN         => G_BITDIAG_EN
        )
        port map (
            clk                 => clk,
            rst_n               => ch_rst_n,
            ts_now              => ts_now,
            enable              => reg_in.ctrl_enable,
            freeze              => reg_in.ctrl_freeze,
            global_freeze       => global_freeze,
            clear               => reg_in.ctrl_clear,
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
            err_label_filtered  => '0',
            chk_mismatch        => chk_mismatch,
            chk_no_echo         => chk_no_echo,
            chk_unexpected      => chk_unexpected,
            chk_addr            => chk_addr,
            chk_data            => chk_data,
            word_we             => word_we,
            word_waddr          => word_waddr,
            word_wdata          => word_wdata,
            err_we              => err_we,
            err_waddr           => err_waddr,
            err_wdata           => err_wdata,
            bit_we              => bit_we,
            bit_waddr           => bit_waddr,
            bit_wdata           => bit_wdata,
            frozen              => reg_out.status_frozen,
            word_wrap           => reg_out.status_word_wrap,
            err_wrap            => reg_out.status_err_wrap,
            word_cnt            => reg_out.word_cnt,
            err_cnt             => reg_out.err_cnt,
            drop_cnt            => reg_out.drop_cnt,
            last_word           => reg_out.last_word,
            rx_err_any          => rx_err_any
        );

    -- Otomatik artan okuma işaretçileri: RADDR yazılınca yüklenir, kaydın son RD
    -- register'ı okununca dairesel 1 artar. next_* kombinasyonel olarak RAM'in
    -- raddr girişine verilir; böylece RAM'in 1 clock'luk okuma gecikmesi gizlenir.
    -- Akış okumasında kaydın son parçası okununca da işaretçi artar.
    word_adv <= '1' when reg_in.word_rd_last = '1' or (reg_in.word_stream_rd = '1' and r_word_part = 4) else '0';
    err_adv  <= '1' when reg_in.err_rd_last = '1' or (reg_in.err_stream_rd = '1' and r_err_part = 3) else '0';
    bit_adv  <= '1' when reg_in.bit_rd_last = '1' or (reg_in.bit_stream_rd = '1' and r_bit_part = '1') else '0';

    next_word_ptr <= unsigned(reg_in.word_raddr(G_WORD_DEPTH_LOG2 - 1 downto 0)) when reg_in.word_raddr_wr = '1' else
                     r_word_ptr + 1                                               when word_adv = '1' else
                     r_word_ptr;

    next_err_ptr  <= unsigned(reg_in.err_raddr(G_ERR_DEPTH_LOG2 - 1 downto 0))   when reg_in.err_raddr_wr = '1' else
                     r_err_ptr + 1                                                when err_adv = '1' else
                     r_err_ptr;

    next_bit_ptr  <= unsigned(reg_in.bit_raddr_word(G_BITDIAG_WORDS_LOG2 - 1 downto 0) & reg_in.bit_raddr_bit)
                                                                                  when reg_in.bit_raddr_wr = '1' else
                     r_bit_ptr + 1                                                when bit_adv = '1' else
                     r_bit_ptr;

    -- İşaretçi register'ları (kanal reseti veya CTRL.CLEAR ile sıfırlanır)
    process (clk)
    begin
        if rising_edge(clk) then
            if ch_rst_n = '0' or reg_in.ctrl_clear = '1' then
                r_word_ptr <= (others => '0');
                r_err_ptr  <= (others => '0');
                r_bit_ptr  <= (others => '0');
            else
                r_word_ptr <= next_word_ptr;
                r_err_ptr  <= next_err_ptr;
                r_bit_ptr  <= next_bit_ptr;
            end if;
        end if;
    end process;

    -- Akış parça sayaçları: RADDR yazımı / CLEAR / reset / işaretçi artışı ile 0,
    -- akış okumasında +1.
    process (clk)
    begin
        if rising_edge(clk) then
            if ch_rst_n = '0' or reg_in.ctrl_clear = '1' then
                r_word_part <= (others => '0');
                r_err_part  <= (others => '0');
                r_bit_part  <= '0';
            else
                if reg_in.word_raddr_wr = '1' or word_adv = '1' then
                    r_word_part <= (others => '0');
                elsif reg_in.word_stream_rd = '1' then
                    r_word_part <= r_word_part + 1;
                end if;
                if reg_in.err_raddr_wr = '1' or err_adv = '1' then
                    r_err_part <= (others => '0');
                elsif reg_in.err_stream_rd = '1' then
                    r_err_part <= r_err_part + 1;
                end if;
                if reg_in.bit_raddr_wr = '1' or bit_adv = '1' then
                    r_bit_part <= '0';
                elsif reg_in.bit_stream_rd = '1' then
                    r_bit_part <= '1';
                end if;
            end if;
        end if;
    end process;

    -- Word RAM: ts(64) & word(32) & gap(32) & gap_err(16)
    u_word_ram : entity work.a429_sdp_ram
        generic map (G_ADDR_W => G_WORD_DEPTH_LOG2, G_DATA_W => 144, G_RAM_STYLE => G_RAM_STYLE)
        port map (
            clk   => clk,
            we    => word_we,
            waddr => word_waddr,
            wdata => word_wdata,
            raddr => std_logic_vector(next_word_ptr),
            rdata => word_rdata
        );

    -- Error RAM: ts(64) & code(16) & addr(16) & data(32)
    u_err_ram : entity work.a429_sdp_ram
        generic map (G_ADDR_W => G_ERR_DEPTH_LOG2, G_DATA_W => 128, G_RAM_STYLE => G_RAM_STYLE)
        port map (
            clk   => clk,
            we    => err_we,
            waddr => err_waddr,
            wdata => err_wdata,
            raddr => std_logic_vector(next_err_ptr),
            rdata => err_rdata
        );

    -- Bit Diagnostic RAM: pulse(16) & pulse_err(16) & null(16) & null_err(16),
    -- adres {Word indeksi, bit numarası}
    gen_bit_ram : if G_BITDIAG_EN generate
        u_bit_ram : entity work.a429_sdp_ram
            generic map (G_ADDR_W => G_BITDIAG_WORDS_LOG2 + 5, G_DATA_W => 64, G_RAM_STYLE => G_RAM_STYLE)
            port map (
                clk   => clk,
                we    => bit_we,
                waddr => bit_waddr,
                wdata => bit_wdata,
                raddr => std_logic_vector(next_bit_ptr),
                rdata => bit_rdata
            );
    end generate;

    gen_no_bit_ram : if not G_BITDIAG_EN generate
        bit_rdata <= (others => '0');
    end generate;

    -- Register okuma eşlemeleri: RAM satırlarının alanları RD_* register'larına
    reg_out.status_act_cfg   <= act_mode;
    reg_out.act              <= act_cfg;

    reg_out.word_rd_ts_msb   <= word_rdata(143 downto 112);
    reg_out.word_rd_ts_lsb   <= word_rdata(111 downto 80);
    reg_out.word_rd_data     <= word_rdata(79 downto 48);
    reg_out.word_rd_gap      <= word_rdata(47 downto 16);
    reg_out.word_rd_gap_err  <= word_rdata(15 downto 0);

    reg_out.err_rd_ts_msb    <= err_rdata(127 downto 96);
    reg_out.err_rd_ts_lsb    <= err_rdata(95 downto 64);
    reg_out.err_rd_code      <= err_rdata(63 downto 48);
    reg_out.err_rd_addr      <= err_rdata(47 downto 32);
    reg_out.err_rd_data      <= err_rdata(31 downto 0);

    reg_out.bit_rd_pulse     <= bit_rdata(63 downto 48);
    reg_out.bit_rd_pulse_err <= bit_rdata(47 downto 32);
    reg_out.bit_rd_null      <= bit_rdata(31 downto 16);
    reg_out.bit_rd_null_err  <= bit_rdata(15 downto 0);

    -- Akış register'ları: parça sayacına göre RD_* register'larıyla aynı düzen
    with r_word_part select reg_out.word_stream <=
        word_rdata(143 downto 112)          when "000",
        word_rdata(111 downto 80)           when "001",
        word_rdata(79 downto 48)            when "010",
        word_rdata(47 downto 16)            when "011",
        x"0000" & word_rdata(15 downto 0)   when others;

    with r_err_part select reg_out.err_stream <=
        err_rdata(127 downto 96)                        when "00",
        err_rdata(95 downto 64)                         when "01",
        err_rdata(47 downto 32) & err_rdata(63 downto 48) when "10",   -- INFO: ADDR[31:16], CODE[15:0]
        err_rdata(31 downto 0)                          when others;

    reg_out.bit_stream <= bit_rdata(47 downto 32) & bit_rdata(63 downto 48) when r_bit_part = '0' else   -- PULSE: ERR, DUR
                          bit_rdata(15 downto 0) & bit_rdata(31 downto 16);                               -- NULL: ERR, DUR

    reg_out.chk_ok_cnt       <= chk_ok_cnt;
    reg_out.chk_err_cnt      <= chk_err_cnt;
    reg_out.chk_fifo_level   <= chk_fifo_level;
    reg_out.chk_fifo_ovf     <= chk_fifo_ovf;

end architecture rtl;
