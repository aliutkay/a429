--------------------------------------------------------------------------------
-- Dosya    : arinc429_core.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : ARINC 429 IP çekirdeği
--
-- Görev:
--   Bus'tan bağımsız, generic, saf VHDL ARINC 429 IP çekirdeği. Tek clock
--   domain'i içinde reset senkronizasyonunu, ortak 64-bit zaman damgasını,
--   opsiyonel TX kanalını, opsiyonel TX BIT (checker'lı) kanalını ve G_NUM_RX
--   adet RX kanalını birleştirir.
--
-- Çalışma:
--   * Reset yapısı (vhdl/doc/DESIGN.md §6):
--       - a429_rst_sync dış reset'i asenkron assert / senkron deassert ile
--         alır (rst_n_async).
--       - rst_n_sync, bunun reset almayan bir register'dan geçmiş kopyasıdır;
--         tüm kanallar bunu senkron reset olarak kullanır.
--       - Kanallar SOFT_RESET darbelerini kendi içlerinde rst_n_sync ile
--         birleştirir; timestamp için aynı birleştirme burada ts_rst_n ile
--         yapılır.
--       - TX hat pinleri rst_n_async ile maskelenir: reset geldiği anda,
--         clock olmasa bile line driver girişleri "00" (NULL) olur.
--   * Zaman damgası (ts_now) ve GLOBAL_FREEZE tüm alıcı kanallarına ortaktır;
--     bu sayede tüm kanalların kayıtları aynı zaman tabanındadır ve aynı anda
--     dondurulabilir.
--   * TX kanalının Word olayları (tx_word_start, tx_word_tx) TX BIT kanalının
--     Word Checker'ına gider.
--   * Sentezlenmeyen kanalların (G_TX_EN / G_TXBIT_EN = false) çıkışları
--     gen_no_* bloklarında açıkça sıfıra bağlanır.
--
-- Gereksinimler:
--   REQ-1 : G_TX_EN = false iken TX bloğu sentezlenmez, çıkışlar '0' kalır;
--           G_TXBIT_EN yalnızca G_TX_EN = true iken aktiftir.
--   REQ-2 : Tüm RX ve TX BIT kanalları tek a429_timestamp sayacından (ts_now)
--           ve tek global_freeze sinyalinden beslenir.
--   REQ-3 : SOFT_RESET.RST_ALL tüm alt blokları; TX, TXBIT ve RX(n) darbeleri
--           yalnızca kendi kanalını senkron olarak sıfırlar.
--   REQ-4 : Register portları AXIL Studio'nun ürettiği arinc429_axil.v
--           AXI4-Lite slave'i ile arinc429_ip.vhd üzerinden 1-1 bağlanır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.a429_pkg.all;
use work.a429_presets_pkg.all;

entity arinc429_core is
    generic (
        -- HS / LS preset'leri (clk). Varsayılanlar 50 MHz içindir; arinc429_ip.vhd
        -- (gen_axil_spec.py --clk-hz) sistem saatine göre hesaplanmış değerleri verir.
        G_RX_PRESET_HS       : t_rx_cfg := C_RX_PRESET_HS;   -- RX / TX BIT High Speed preset
        G_RX_PRESET_LS       : t_rx_cfg := C_RX_PRESET_LS;   -- RX / TX BIT Low Speed preset
        G_TX_PRESET_HS       : t_tx_cfg := C_TX_PRESET_HS;   -- TX High Speed preset
        G_TX_PRESET_LS       : t_tx_cfg := C_TX_PRESET_LS;   -- TX Low Speed preset
        G_NUM_RX             : natural  := 2;                -- RX kanal sayısı (0..16)
        G_TX_EN              : boolean  := true;             -- TX kanalını sentezle
        G_TXBIT_EN           : boolean  := true;             -- TX BIT kanalını sentezle (G_TX_EN gerekir)
        G_SYNC_STAGES        : positive := 4;                -- alıcı girişi CDC kademe sayısı
        G_WORD_DEPTH_LOG2    : positive := 8;                -- kanal başına Word RAM derinliği (log2)
        G_ERR_DEPTH_LOG2     : positive := 8;                -- kanal başına Error RAM derinliği (log2)
        G_BITDIAG_WORDS_LOG2 : positive := 3;                -- Bit Diagnostic Word sayısı (log2)
        G_BITDIAG_EN         : boolean  := true;             -- Bit Diagnostic RAM'leri
        G_CHK_FIFO_DEPTH     : positive := 4;                -- TX BIT checker FIFO derinliği
        G_RAM_STYLE          : string   := "auto"            -- log RAM'leri: ram_style / ramstyle / syn_ramstyle
    );
    port (
        clk           : in  std_logic;                       -- IP clock'u (S_AXI_ACLK)
        rst_n         : in  std_logic;                       -- dış reset, aktif-düşük (S_AXI_ARESETN)

        -- Global register sinyalleri
        rst_all       : in  std_logic;                       -- SOFT_RESET.RST_ALL darbesi
        rst_tx        : in  std_logic;                       -- SOFT_RESET.TX darbesi
        rst_txbit     : in  std_logic;                       -- SOFT_RESET.TXBIT darbesi
        rst_rx        : in  std_logic_vector(max_nat(G_NUM_RX, 1) - 1 downto 0);   -- SOFT_RESET.RXn darbeleri
        global_freeze : in  std_logic;                       -- GLOBAL_FREEZE
        ts_en         : in  std_logic;                       -- TS_CTRL.ENABLE
        ts_clr        : in  std_logic;                       -- TS_CTRL.CLEAR darbesi
        ts_lsb_rd     : in  std_logic;                       -- TS_LSB okundu darbesi
        ts_lsb        : out std_logic_vector(31 downto 0);   -- TS_LSB register'ı
        ts_msb        : out std_logic_vector(31 downto 0);   -- TS_MSB register'ı (atomik)

        -- TX register arayüzü
        tx_reg_in     : in  t_tx_reg_in := C_TX_REG_IN_ZERO;
        tx_reg_out    : out t_tx_reg_out;

        -- TX BIT (TB_) register arayüzü
        tb_reg_in     : in  t_rx_reg_in := C_RX_REG_IN_ZERO;
        tb_reg_out    : out t_rx_reg_out;

        -- RX0..RX(N-1) register arayüzü
        rx_reg_in     : in  t_rx_reg_in_arr(0 to max_nat(G_NUM_RX, 1) - 1);
        rx_reg_out    : out t_rx_reg_out_arr(0 to max_nat(G_NUM_RX, 1) - 1);

        -- Fiziksel ARINC 429 pinleri
        tx_high       : out std_logic;                       -- line driver TX1IN
        tx_low        : out std_logic;                       -- line driver TX0IN
        tx_slp        : out std_logic;                       -- line driver eğim pini
        txbit_rx_high : in  std_logic := '0';                -- TX hattını dinleyen alıcının ROUTA'sı
        txbit_rx_low  : in  std_logic := '0';                -- TX hattını dinleyen alıcının ROUTB'si
        rx_high       : in  std_logic_vector(max_nat(G_NUM_RX, 1) - 1 downto 0) := (others => '0');   -- RX alıcıları ROUTA
        rx_low        : in  std_logic_vector(max_nat(G_NUM_RX, 1) - 1 downto 0) := (others => '0')    -- RX alıcıları ROUTB
    );
end entity arinc429_core;

architecture rtl of arinc429_core is
    signal rst_n_async   : std_logic;   -- a429_rst_sync çıkışı (asenkron assert)
    signal rst_n_sync    : std_logic;   -- tüm kanallara dağıtılan senkron reset
    signal ts_rst_n      : std_logic;   -- timestamp reseti (rst_n_sync AND NOT rst_all)
    signal tx_high_i     : std_logic;   -- TX kanalının HIGH çıkışı (reset maskesinden önce)
    signal tx_low_i      : std_logic;   -- TX kanalının LOW çıkışı (reset maskesinden önce)
    signal ts_now        : std_logic_vector(63 downto 0);   -- ortak zaman damgası

    -- TX -> TX BIT Word Checker olayları
    signal tx_word_start : std_logic;
    signal tx_word_done  : std_logic;
    signal tx_word_tx    : std_logic_vector(31 downto 0);

    -- Kanal yumuşak resetleri (RST_ALL veya kanalın kendi darbesi)
    signal soft_rst_tx   : std_logic;
    signal soft_rst_tb   : std_logic;
begin

    -- Dış reset senkronizörü (tasarımdaki tek asenkron reset)
    u_rst : entity work.a429_rst_sync
        port map (
            clk        => clk,
            rst_n      => rst_n,
            rst_n_sync => rst_n_async
        );

    -- Reset dağıtım register'ı (reset almaz): tüm bloklar rst_n'i SENKRON reset
    -- olarak kullanır. Senkronizörün asenkron-assert çıkışı doğrudan mantığa
    -- (ör. RAM yazma izni) gitmez; reset bir clk gecikmeyle, tamamen senkron
    -- olarak assert / deassert edilir (tüm sentez araçlarında zamanlanabilir yol).
    process (clk)
    begin
        if rising_edge(clk) then
            rst_n_sync <= rst_n_async;
        end if;
    end process;

    -- Timestamp reseti: donanım reseti veya SOFT_RESET.RST_ALL (register'lı)
    process (clk)
    begin
        if rising_edge(clk) then
            ts_rst_n <= rst_n_sync and not rst_all;
        end if;
    end process;

    -- Ortak 64-bit zaman damgası
    u_ts : entity work.a429_timestamp
        port map (
            clk       => clk,
            rst_n     => ts_rst_n,
            ts_en     => ts_en,
            ts_clr    => ts_clr,
            ts_lsb_rd => ts_lsb_rd,
            ts_now    => ts_now,
            ts_lsb    => ts_lsb,
            ts_msb    => ts_msb
        );

    -- Hat çıkışları: rst_n_async (senkronizörün asenkron-assert çıkışı, bir FF
    -- çıkışı olduğundan glitch'siz) ile maskelenir. Reset assert edildiği anda,
    -- saat çalışmasa bile line driver girişleri '00' (NULL / hat boşta) olur.
    tx_high <= tx_high_i and rst_n_async;
    tx_low  <= tx_low_i  and rst_n_async;

    soft_rst_tx <= rst_all or rst_tx;
    soft_rst_tb <= rst_all or rst_txbit;

    -- TX kanalı
    gen_tx : if G_TX_EN generate
        u_tx : entity work.a429_tx_channel
            generic map (G_PRESET_HS => G_TX_PRESET_HS, G_PRESET_LS => G_TX_PRESET_LS)
            port map (
                clk           => clk,
                rst_n         => rst_n_sync,
                soft_rst      => soft_rst_tx,
                reg_in        => tx_reg_in,
                reg_out       => tx_reg_out,
                tx_high       => tx_high_i,
                tx_low        => tx_low_i,
                tx_slp        => tx_slp,
                tx_word_start => tx_word_start,
                tx_word_done  => tx_word_done,
                tx_word_tx    => tx_word_tx
            );
    end generate;

    -- TX yoksa çıkışları ve olayları açıkça sıfıra bağla
    gen_no_tx : if not G_TX_EN generate
        tx_high_i <= '0';
        tx_low_i  <= '0';
        tx_slp  <= '0';
        tx_reg_out <= (
            act          => C_TX_CFG_ZERO,
            busy         => '0',
            sched_active => '0',
            sched_done   => '0',
            act_cfg      => C_CFG_HS,
            word_cnt     => (others => '0')
        );
        tx_word_start <= '0';
        tx_word_done  <= '0';
        tx_word_tx    <= (others => '0');
    end generate;

    -- TX BIT kanalı: TX hattını dinleyen alıcı + Word Checker (checker'lı RX kanalı)
    gen_tb : if G_TX_EN and G_TXBIT_EN generate
        u_tb : entity work.a429_rx_channel
            generic map (
                G_PRESET_HS          => G_RX_PRESET_HS,
                G_PRESET_LS          => G_RX_PRESET_LS,
                G_SYNC_STAGES        => G_SYNC_STAGES,
                G_WORD_DEPTH_LOG2    => G_WORD_DEPTH_LOG2,
                G_ERR_DEPTH_LOG2     => G_ERR_DEPTH_LOG2,
                G_BITDIAG_WORDS_LOG2 => G_BITDIAG_WORDS_LOG2,
                G_BITDIAG_EN         => G_BITDIAG_EN,
                G_HAS_CHECKER        => true,
                G_CHK_FIFO_DEPTH     => G_CHK_FIFO_DEPTH,
                G_RAM_STYLE          => G_RAM_STYLE
            )
            port map (
                clk           => clk,
                rst_n         => rst_n_sync,
                soft_rst      => soft_rst_tb,
                pin_high      => txbit_rx_high,
                pin_low       => txbit_rx_low,
                ts_now        => ts_now,
                global_freeze => global_freeze,
                tx_word_start => tx_word_start,
                tx_word_tx    => tx_word_tx,
                reg_in        => tb_reg_in,
                reg_out       => tb_reg_out
            );
    end generate;

    -- TX BIT yoksa durum record'unu sıfıra bağla
    gen_no_tb : if not (G_TX_EN and G_TXBIT_EN) generate
        tb_reg_out <= (
            status_frozen    => '0',
            status_word_wrap => '0',
            status_err_wrap  => '0',
            status_act_cfg   => C_CFG_HS,
            status_line_high => '0',
            status_line_low  => '0',
            status_sync_wait => '0',
            act              => C_RX_CFG_ZERO,
            word_cnt         => (others => '0'),
            err_cnt          => (others => '0'),
            drop_cnt         => (others => '0'),
            last_word        => (others => '0'),
            word_rd_ts_msb   => (others => '0'),
            word_rd_ts_lsb   => (others => '0'),
            word_rd_data     => (others => '0'),
            word_rd_gap      => (others => '0'),
            word_rd_gap_err  => (others => '0'),
            err_rd_ts_msb    => (others => '0'),
            err_rd_ts_lsb    => (others => '0'),
            err_rd_code      => (others => '0'),
            err_rd_addr      => (others => '0'),
            err_rd_data      => (others => '0'),
            bit_rd_pulse     => (others => '0'),
            bit_rd_pulse_err => (others => '0'),
            bit_rd_null      => (others => '0'),
            bit_rd_null_err  => (others => '0'),
            word_stream      => (others => '0'),
            err_stream       => (others => '0'),
            bit_stream       => (others => '0'),
            chk_ok_cnt       => (others => '0'),
            chk_err_cnt      => (others => '0'),
            chk_fifo_level   => (others => '0'),
            chk_fifo_ovf     => '0'
        );
    end generate;

    -- RX0..RX(N-1) kanalları (checker'sız)
    gen_rx : for n in 0 to G_NUM_RX - 1 generate
        signal soft_rst_n : std_logic;   -- RXn yumuşak reseti (RST_ALL veya SOFT_RESET.RXn)
    begin
        soft_rst_n <= rst_all or rst_rx(n);

        u_rx : entity work.a429_rx_channel
            generic map (
                G_PRESET_HS          => G_RX_PRESET_HS,
                G_PRESET_LS          => G_RX_PRESET_LS,
                G_SYNC_STAGES        => G_SYNC_STAGES,
                G_WORD_DEPTH_LOG2    => G_WORD_DEPTH_LOG2,
                G_ERR_DEPTH_LOG2     => G_ERR_DEPTH_LOG2,
                G_BITDIAG_WORDS_LOG2 => G_BITDIAG_WORDS_LOG2,
                G_BITDIAG_EN         => G_BITDIAG_EN,
                G_HAS_CHECKER        => false,
                G_CHK_FIFO_DEPTH     => G_CHK_FIFO_DEPTH,
                G_RAM_STYLE          => G_RAM_STYLE
            )
            port map (
                clk           => clk,
                rst_n         => rst_n_sync,
                soft_rst      => soft_rst_n,
                pin_high      => rx_high(n),
                pin_low       => rx_low(n),
                ts_now        => ts_now,
                global_freeze => global_freeze,
                tx_word_start => '0',
                tx_word_tx    => (others => '0'),
                reg_in        => rx_reg_in(n),
                reg_out       => rx_reg_out(n)
            );
    end generate;

end architecture rtl;
