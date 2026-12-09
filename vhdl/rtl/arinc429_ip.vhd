--------------------------------------------------------------------------------
-- Dosya    : arinc429_ip.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : ARINC 429 IP üst modülü
--
-- Görev:
--   AXIL Studio'nun ürettiği arinc429_axil_pk.v (HDL Designer paketli AXI4-Lite slave,
--   içinde arinc429_axil.v / ZipCPU easyaxil)
--   ile saf VHDL arinc429_core çekirdeğini tek üst modülde birleştirir.
--
-- Çalışma:
--   * AXI4-Lite slave her register alanını ayrı bir o_* (yazılan) veya i_*
--     (okunan) portu olarak verir. Bu dosya bu portları arinc429_core'un
--     kanal başına record portlarının (tx_reg_in/out, tb_reg_in/out,
--     rx_reg_in/out) alanlarına birebir bağlar.
--   * RADDR register'ları RAM derinliği kadar bit genişliğindedir;
--     record'daki 16 / 8 bitlik alana s_*_raddr ara sinyalleri üzerinden
--     sıfırla genişletilerek bağlanır.
--   * HS / LS preset'leri --clk-hz ile verilen sistem saati için
--     a429/presets.py tarafından hesaplanır ve C_IP_*_PRESET_* sabitleri
--     olarak çekirdeğe generic ile geçirilir.
--
-- Gereksinimler:
--   REQ-1 : Dış bus arayüzü HDL Designer uyumlu paketli 32-bit AXI4-Lite Slave
--           (SLAVE_AXI_REQ / SLAVE_AXI_RSP) olup tek saat domain'inde
--           (S_AXI_ACLK, S_AXI_ARESETN) çalışır. Paket düzeni (arinc429_axil_pk.v):
--             REQ[110:0] = AWADDR[110:79] AWPROT[78:76] AWVALID[75] WDATA[74:43]
--                          WSTRB[42:39] WVALID[38] BREADY[37] ARADDR[36:5]
--                          ARPROT[4:2] ARVALID[1] RREADY[0]
--             RSP[40:0]  = AWREADY[40] WREADY[39] BRESP[38:37] BVALID[36]
--                          ARREADY[35] RDATA[34:3] RRESP[2:1] RVALID[0]
--   REQ-2 : Tüm o_* / i_* register portları ve RAM wr_strobe / rd_strobe
--           sinyalleri arinc429_core record portlarına 1-1 bağlanır.
--   REQ-3 : Bu dosya vhdl/scripts/gen_axil_spec.py ile otomatik üretilir;
--           farklı RX kanal sayılarında tek komutla yenilenebilir.
--   REQ-4 : S_AXI_ARESETN, AXI4 kuralına uygun olarak S_AXI_ACLK'ye senkron
--           bırakılmış (sistem reset senkronizöründen gelen) reset'tir; AXIL
--           slave onu doğrudan kullanır. Çekirdek kendi a429_rst_sync'i ile
--           assert anında (saat olmasa da) tx_high/tx_low'u '00'a çeker.
--   REQ-5 : Yapılandırma (elle DEĞİŞTİRMEYİN, generator ile yeniden üretin):
--             Sistem saati      : 50000000 Hz (--clk-hz; HS/LS preset'leri buna göre)
--             Word RAM derinliği: 256 (--word-depth)
--             Error RAM derinliği: 256 (--err-depth)
--             Bit Diagnostic    : 8 Word (--bitdiag-words)
--             RAM stili         : auto (--ram-style; ram_style / ramstyle / syn_ramstyle)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.a429_pkg.all;

entity arinc429_ip is
    generic (
        G_SYNC_STAGES        : positive := 4;   -- alıcı girişi CDC kademe sayısı
        G_CHK_FIFO_DEPTH     : positive := 4    -- TX BIT checker FIFO derinliği
    );
    port (
        -- AXI4-Lite Slave, HDL Designer paketli (AXIL Studio arinc429_axil_pk)
        S_AXI_ACLK    : in  std_logic;                        -- IP clock'u (AXI ve ARINC mantığı ortak)
        S_AXI_ARESETN : in  std_logic;                        -- AXI reset'i, aktif-düşük
        SLAVE_AXI_REQ : in  std_logic_vector(110 downto 0);   -- paketli AXI4-Lite istek kanalları
        SLAVE_AXI_RSP : out std_logic_vector(40 downto 0);    -- paketli AXI4-Lite yanıt kanalları

        -- Fiziksel ARINC 429 pinleri
        tx_high       : out std_logic;                        -- line driver TX1IN
        tx_low        : out std_logic;                        -- line driver TX0IN
        tx_slp        : out std_logic;                        -- line driver eğim pini (1: High Speed)
        txbit_rx_high : in  std_logic := '0';                 -- TX hattını dinleyen alıcının ROUTA'sı
        txbit_rx_low  : in  std_logic := '0';                 -- TX hattını dinleyen alıcının ROUTB'si
        rx_high       : in  std_logic_vector(0 downto 0) := (others => '0');   -- RX alıcıları ROUTA
        rx_low        : in  std_logic_vector(0 downto 0) := (others => '0')    -- RX alıcıları ROUTB
    );
end entity arinc429_ip;

architecture rtl of arinc429_ip is

    component arinc429_axil_pk is
        port (
            S_AXI_ACLK                     : in  std_logic;
            S_AXI_ARESETN                  : in  std_logic;
            o_soft_reset_rst_all           : out std_logic;
            o_soft_reset_tx                : out std_logic;
            o_soft_reset_txbit             : out std_logic;
            o_soft_reset_rx0               : out std_logic;
            o_global_freeze                : out std_logic;
            o_ts_ctrl_enable               : out std_logic;
            o_ts_ctrl_clear                : out std_logic;
            i_ts_lsb                       : in  std_logic_vector(31 downto 0);
            o_ts_lsb_rd                    : out std_logic;
            i_ts_msb                       : in  std_logic_vector(31 downto 0);
            o_tx_ctrl_transmitter_en       : out std_logic;
            o_tx_ctrl_msg_sched_en         : out std_logic;
            o_tx_ctrl_builder_en           : out std_logic;
            o_tx_ctrl_sched_en             : out std_logic;
            o_tx_word_label_val            : out std_logic_vector(7 downto 0);
            o_tx_word_sdi                  : out std_logic_vector(1 downto 0);
            o_tx_word_data                 : out std_logic_vector(18 downto 0);
            o_tx_word_ssm                  : out std_logic_vector(1 downto 0);
            o_tx_word_parity_type          : out std_logic;
            o_tx_send_cmd_send             : out std_logic;
            o_tx_ext_data                  : out std_logic_vector(31 downto 0);
            o_tx_ext_line_high             : out std_logic;
            o_tx_ext_line_low              : out std_logic;
            o_tx_initial_delay             : out std_logic_vector(31 downto 0);
            o_tx_inter_word_gap            : out std_logic_vector(31 downto 0);
            o_tx_sched_count               : out std_logic_vector(31 downto 0);
            o_tx_cfg_sel                   : out std_logic_vector(1 downto 0);
            o_tx_cfg_apply                 : out std_logic;
            o_tx_cust_timing_pulse_dur     : out std_logic_vector(15 downto 0);
            o_tx_cust_timing_null_dur      : out std_logic_vector(15 downto 0);
            o_tx_cust_gap_dur              : out std_logic_vector(31 downto 0);
            o_tx_cust_slp                  : out std_logic;
            i_tx_act_timing_pulse_dur      : in  std_logic_vector(15 downto 0);
            i_tx_act_timing_null_dur       : in  std_logic_vector(15 downto 0);
            i_tx_act_gap_dur               : in  std_logic_vector(31 downto 0);
            i_tx_act_slp                   : in  std_logic;
            i_tx_status_busy               : in  std_logic;
            i_tx_status_sched_active       : in  std_logic;
            i_tx_status_act_cfg            : in  std_logic_vector(1 downto 0);
            i_tx_status_sched_done         : in  std_logic;
            i_tx_word_cnt                  : in  std_logic_vector(31 downto 0);
            o_tb_ctrl_enable               : out std_logic;
            o_tb_ctrl_freeze               : out std_logic;
            o_tb_ctrl_clear                : out std_logic;
            i_tb_status_frozen             : in  std_logic;
            i_tb_status_word_wrap          : in  std_logic;
            i_tb_status_err_wrap           : in  std_logic;
            i_tb_status_act_cfg            : in  std_logic_vector(1 downto 0);
            i_tb_status_line_high          : in  std_logic;
            i_tb_status_line_low           : in  std_logic;
            i_tb_status_sync_wait          : in  std_logic;
            o_tb_cfg_sel                   : out std_logic_vector(1 downto 0);
            o_tb_cfg_apply                 : out std_logic;
            o_tb_cust_pulse_min            : out std_logic_vector(15 downto 0);
            o_tb_cust_pulse_max            : out std_logic_vector(15 downto 0);
            o_tb_cust_bit_min              : out std_logic_vector(15 downto 0);
            o_tb_cust_bit_max              : out std_logic_vector(15 downto 0);
            o_tb_cust_noise_pulse_err      : out std_logic_vector(15 downto 0);
            o_tb_cust_noise_null_err       : out std_logic_vector(15 downto 0);
            o_tb_cust_filter_glitch_size   : out std_logic_vector(15 downto 0);
            o_tb_cust_filter_gap_err       : out std_logic_vector(15 downto 0);
            o_tb_cust_parity               : out std_logic_vector(1 downto 0);
            i_tb_act_pulse_min             : in  std_logic_vector(15 downto 0);
            i_tb_act_pulse_max             : in  std_logic_vector(15 downto 0);
            i_tb_act_bit_min               : in  std_logic_vector(15 downto 0);
            i_tb_act_bit_max               : in  std_logic_vector(15 downto 0);
            i_tb_act_noise_pulse_err       : in  std_logic_vector(15 downto 0);
            i_tb_act_noise_null_err        : in  std_logic_vector(15 downto 0);
            i_tb_act_filter_glitch_size    : in  std_logic_vector(15 downto 0);
            i_tb_act_filter_gap_err        : in  std_logic_vector(15 downto 0);
            i_tb_act_parity                : in  std_logic_vector(1 downto 0);
            i_tb_word_cnt                  : in  std_logic_vector(31 downto 0);
            i_tb_err_cnt                   : in  std_logic_vector(31 downto 0);
            i_tb_drop_cnt                  : in  std_logic_vector(31 downto 0);
            i_tb_last_word_label_val       : in  std_logic_vector(7 downto 0);
            i_tb_last_word_sdi             : in  std_logic_vector(1 downto 0);
            i_tb_last_word_data            : in  std_logic_vector(18 downto 0);
            i_tb_last_word_ssm             : in  std_logic_vector(1 downto 0);
            i_tb_last_word_parity          : in  std_logic;
            o_tb_word_raddr                : out std_logic_vector(7 downto 0);
            o_tb_word_raddr_wr             : out std_logic;
            i_tb_word_rd_ts_msb            : in  std_logic_vector(31 downto 0);
            i_tb_word_rd_ts_lsb            : in  std_logic_vector(31 downto 0);
            i_tb_word_rd_data              : in  std_logic_vector(31 downto 0);
            i_tb_word_rd_gap               : in  std_logic_vector(31 downto 0);
            i_tb_word_rd_gap_err           : in  std_logic_vector(15 downto 0);
            o_tb_word_rd_gap_err_rd        : out std_logic;
            i_tb_word_stream               : in  std_logic_vector(31 downto 0);
            o_tb_word_stream_rd            : out std_logic;
            o_tb_err_raddr                 : out std_logic_vector(7 downto 0);
            o_tb_err_raddr_wr              : out std_logic;
            i_tb_err_rd_ts_msb             : in  std_logic_vector(31 downto 0);
            i_tb_err_rd_ts_lsb             : in  std_logic_vector(31 downto 0);
            i_tb_err_rd_info_code          : in  std_logic_vector(15 downto 0);
            i_tb_err_rd_info_addr          : in  std_logic_vector(15 downto 0);
            i_tb_err_rd_data               : in  std_logic_vector(31 downto 0);
            o_tb_err_rd_data_rd            : out std_logic;
            i_tb_err_stream                : in  std_logic_vector(31 downto 0);
            o_tb_err_stream_rd             : out std_logic;
            o_tb_bit_raddr_bit_idx         : out std_logic_vector(4 downto 0);
            o_tb_bit_raddr_word_idx        : out std_logic_vector(2 downto 0);
            o_tb_bit_raddr_wr              : out std_logic;
            i_tb_bit_rd_pulse_dur          : in  std_logic_vector(15 downto 0);
            i_tb_bit_rd_pulse_err          : in  std_logic_vector(15 downto 0);
            i_tb_bit_rd_null_dur           : in  std_logic_vector(15 downto 0);
            i_tb_bit_rd_null_err           : in  std_logic_vector(15 downto 0);
            o_tb_bit_rd_null_rd            : out std_logic;
            i_tb_bit_stream                : in  std_logic_vector(31 downto 0);
            o_tb_bit_stream_rd             : out std_logic;
            o_tb_chk_ctrl_enable           : out std_logic;
            o_tb_chk_ctrl_clear            : out std_logic;
            o_tb_chk_timeout               : out std_logic_vector(31 downto 0);
            i_tb_chk_ok_cnt                : in  std_logic_vector(31 downto 0);
            i_tb_chk_err_cnt               : in  std_logic_vector(31 downto 0);
            i_tb_chk_status_fifo_level     : in  std_logic_vector(3 downto 0);
            i_tb_chk_status_fifo_ovf       : in  std_logic;
            o_rx0_ctrl_enable              : out std_logic;
            o_rx0_ctrl_freeze              : out std_logic;
            o_rx0_ctrl_clear               : out std_logic;
            i_rx0_status_frozen            : in  std_logic;
            i_rx0_status_word_wrap         : in  std_logic;
            i_rx0_status_err_wrap          : in  std_logic;
            i_rx0_status_act_cfg           : in  std_logic_vector(1 downto 0);
            i_rx0_status_line_high         : in  std_logic;
            i_rx0_status_line_low          : in  std_logic;
            i_rx0_status_sync_wait         : in  std_logic;
            o_rx0_cfg_sel                  : out std_logic_vector(1 downto 0);
            o_rx0_cfg_apply                : out std_logic;
            o_rx0_cust_pulse_min           : out std_logic_vector(15 downto 0);
            o_rx0_cust_pulse_max           : out std_logic_vector(15 downto 0);
            o_rx0_cust_bit_min             : out std_logic_vector(15 downto 0);
            o_rx0_cust_bit_max             : out std_logic_vector(15 downto 0);
            o_rx0_cust_noise_pulse_err     : out std_logic_vector(15 downto 0);
            o_rx0_cust_noise_null_err      : out std_logic_vector(15 downto 0);
            o_rx0_cust_filter_glitch_size  : out std_logic_vector(15 downto 0);
            o_rx0_cust_filter_gap_err      : out std_logic_vector(15 downto 0);
            o_rx0_cust_parity              : out std_logic_vector(1 downto 0);
            i_rx0_act_pulse_min            : in  std_logic_vector(15 downto 0);
            i_rx0_act_pulse_max            : in  std_logic_vector(15 downto 0);
            i_rx0_act_bit_min              : in  std_logic_vector(15 downto 0);
            i_rx0_act_bit_max              : in  std_logic_vector(15 downto 0);
            i_rx0_act_noise_pulse_err      : in  std_logic_vector(15 downto 0);
            i_rx0_act_noise_null_err       : in  std_logic_vector(15 downto 0);
            i_rx0_act_filter_glitch_size   : in  std_logic_vector(15 downto 0);
            i_rx0_act_filter_gap_err       : in  std_logic_vector(15 downto 0);
            i_rx0_act_parity               : in  std_logic_vector(1 downto 0);
            i_rx0_word_cnt                 : in  std_logic_vector(31 downto 0);
            i_rx0_err_cnt                  : in  std_logic_vector(31 downto 0);
            i_rx0_drop_cnt                 : in  std_logic_vector(31 downto 0);
            i_rx0_last_word_label_val      : in  std_logic_vector(7 downto 0);
            i_rx0_last_word_sdi            : in  std_logic_vector(1 downto 0);
            i_rx0_last_word_data           : in  std_logic_vector(18 downto 0);
            i_rx0_last_word_ssm            : in  std_logic_vector(1 downto 0);
            i_rx0_last_word_parity         : in  std_logic;
            o_rx0_word_raddr               : out std_logic_vector(7 downto 0);
            o_rx0_word_raddr_wr            : out std_logic;
            i_rx0_word_rd_ts_msb           : in  std_logic_vector(31 downto 0);
            i_rx0_word_rd_ts_lsb           : in  std_logic_vector(31 downto 0);
            i_rx0_word_rd_data             : in  std_logic_vector(31 downto 0);
            i_rx0_word_rd_gap              : in  std_logic_vector(31 downto 0);
            i_rx0_word_rd_gap_err          : in  std_logic_vector(15 downto 0);
            o_rx0_word_rd_gap_err_rd       : out std_logic;
            i_rx0_word_stream              : in  std_logic_vector(31 downto 0);
            o_rx0_word_stream_rd           : out std_logic;
            o_rx0_err_raddr                : out std_logic_vector(7 downto 0);
            o_rx0_err_raddr_wr             : out std_logic;
            i_rx0_err_rd_ts_msb            : in  std_logic_vector(31 downto 0);
            i_rx0_err_rd_ts_lsb            : in  std_logic_vector(31 downto 0);
            i_rx0_err_rd_info_code         : in  std_logic_vector(15 downto 0);
            i_rx0_err_rd_info_addr         : in  std_logic_vector(15 downto 0);
            i_rx0_err_rd_data              : in  std_logic_vector(31 downto 0);
            o_rx0_err_rd_data_rd           : out std_logic;
            i_rx0_err_stream               : in  std_logic_vector(31 downto 0);
            o_rx0_err_stream_rd            : out std_logic;
            o_rx0_bit_raddr_bit_idx        : out std_logic_vector(4 downto 0);
            o_rx0_bit_raddr_word_idx       : out std_logic_vector(2 downto 0);
            o_rx0_bit_raddr_wr             : out std_logic;
            i_rx0_bit_rd_pulse_dur         : in  std_logic_vector(15 downto 0);
            i_rx0_bit_rd_pulse_err         : in  std_logic_vector(15 downto 0);
            i_rx0_bit_rd_null_dur          : in  std_logic_vector(15 downto 0);
            i_rx0_bit_rd_null_err          : in  std_logic_vector(15 downto 0);
            o_rx0_bit_rd_null_rd           : out std_logic;
            i_rx0_bit_stream               : in  std_logic_vector(31 downto 0);
            o_rx0_bit_stream_rd            : out std_logic;
            SLAVE_AXI_REQ                  : in  std_logic_vector(110 downto 0);
            SLAVE_AXI_RSP                  : out std_logic_vector(40 downto 0)
        );
    end component;

    signal rst_all       : std_logic;
    signal rst_tx        : std_logic;
    signal rst_txbit     : std_logic;
    signal rst_rx        : std_logic_vector(0 downto 0) := (others => '0');
    signal global_freeze : std_logic;
    signal ts_en         : std_logic;
    signal ts_clr        : std_logic;
    signal ts_lsb_rd     : std_logic;
    signal ts_lsb        : std_logic_vector(31 downto 0);
    signal ts_msb        : std_logic_vector(31 downto 0);

    signal tx_reg_in     : t_tx_reg_in  := C_TX_REG_IN_ZERO;
    signal tx_reg_out    : t_tx_reg_out;
    signal tb_reg_in     : t_rx_reg_in  := C_RX_REG_IN_ZERO;
    signal tb_reg_out    : t_rx_reg_out;
    signal rx_reg_in     : t_rx_reg_in_arr(0 to 0) := (others => C_RX_REG_IN_ZERO);
    signal rx_reg_out    : t_rx_reg_out_arr(0 to 0);

    -- HS / LS preset'leri: 50000000 Hz için a429/presets.py ile hesaplandı (clk sayısı)
    constant C_IP_RX_PRESET_HS : t_rx_cfg := (
        glitch_filter_size => u16(20),
        min_pulse          => u16(81),
        max_pulse          => u16(408),
        min_bit            => u16(463),
        max_bit            => u16(539),
        max_pulse_err      => u16(8),
        max_null_err       => u16(9),
        max_gap_err        => u16(185),
        parity_mode        => C_PAR_ODD
    );
    constant C_IP_RX_PRESET_LS : t_rx_cfg := (
        glitch_filter_size => u16(245),
        min_pulse          => u16(980),
        max_pulse          => u16(2915),
        min_bit            => u16(3704),
        max_bit            => u16(4306),
        max_pulse_err      => u16(98),
        max_null_err       => u16(106),
        max_gap_err        => u16(1481),
        parity_mode        => C_PAR_ODD
    );
    constant C_IP_TX_PRESET_HS : t_tx_cfg := (
        pulse_dur => u16(250),
        null_dur  => u16(250),
        gap_dur   => u32(2000),
        slp       => '1'
    );
    constant C_IP_TX_PRESET_LS : t_tx_cfg := (
        pulse_dur => u16(2000),
        null_dur  => u16(2000),
        gap_dur   => u32(16000),
        slp       => '0'
    );
    signal s_tb_word_raddr : std_logic_vector(7 downto 0);
    signal s_tb_err_raddr  : std_logic_vector(7 downto 0);
    signal s_tb_bit_widx   : std_logic_vector(2 downto 0);
    signal s_rx0_word_raddr : std_logic_vector(7 downto 0);
    signal s_rx0_err_raddr  : std_logic_vector(7 downto 0);
    signal s_rx0_bit_widx   : std_logic_vector(2 downto 0);

begin

    -- RADDR alanlarını record'daki 16 / 8 bitlik alanlara sıfırla genişleterek bağla
    tb_reg_in.word_raddr <= (15 downto 8 => '0') & s_tb_word_raddr;
    tb_reg_in.err_raddr  <= (15 downto 8 => '0') & s_tb_err_raddr;
    tb_reg_in.bit_raddr_word <= (7 downto 3 => '0') & s_tb_bit_widx;
    rx_reg_in(0).word_raddr <= (15 downto 8 => '0') & s_rx0_word_raddr;
    rx_reg_in(0).err_raddr  <= (15 downto 8 => '0') & s_rx0_err_raddr;
    rx_reg_in(0).bit_raddr_word <= (7 downto 3 => '0') & s_rx0_bit_widx;

    -- AXI4-Lite slave (AXIL Studio): register dosyası ve RAM okuma strobe'ları
    u_axil : arinc429_axil_pk
        port map (
            S_AXI_ACLK                     => S_AXI_ACLK,
            S_AXI_ARESETN                  => S_AXI_ARESETN,
            o_soft_reset_rst_all           => rst_all,
            o_soft_reset_tx                => rst_tx,
            o_soft_reset_txbit             => rst_txbit,
            o_soft_reset_rx0               => rst_rx(0),
            o_global_freeze                => global_freeze,
            o_ts_ctrl_enable               => ts_en,
            o_ts_ctrl_clear                => ts_clr,
            i_ts_lsb                       => ts_lsb,
            o_ts_lsb_rd                    => ts_lsb_rd,
            i_ts_msb                       => ts_msb,
            o_tx_ctrl_transmitter_en       => tx_reg_in.transmitter_en,
            o_tx_ctrl_msg_sched_en         => tx_reg_in.msg_sched_en,
            o_tx_ctrl_builder_en           => tx_reg_in.builder_en,
            o_tx_ctrl_sched_en             => tx_reg_in.sched_en,
            o_tx_word_label_val            => tx_reg_in.label_val,
            o_tx_word_sdi                  => tx_reg_in.sdi,
            o_tx_word_data                 => tx_reg_in.data,
            o_tx_word_ssm                  => tx_reg_in.ssm,
            o_tx_word_parity_type          => tx_reg_in.parity_type,
            o_tx_send_cmd_send             => tx_reg_in.send_cmd,
            o_tx_ext_data                  => tx_reg_in.ext_data,
            o_tx_ext_line_high             => tx_reg_in.ext_high,
            o_tx_ext_line_low              => tx_reg_in.ext_low,
            o_tx_initial_delay             => tx_reg_in.initial_delay,
            o_tx_inter_word_gap            => tx_reg_in.inter_word_gap,
            o_tx_sched_count               => tx_reg_in.sched_count,
            o_tx_cfg_sel                   => tx_reg_in.cfg_sel,
            o_tx_cfg_apply                 => tx_reg_in.cfg_apply,
            o_tx_cust_timing_pulse_dur     => tx_reg_in.cust.pulse_dur,
            o_tx_cust_timing_null_dur      => tx_reg_in.cust.null_dur,
            o_tx_cust_gap_dur              => tx_reg_in.cust.gap_dur,
            o_tx_cust_slp                  => tx_reg_in.cust.slp,
            i_tx_act_timing_pulse_dur      => tx_reg_out.act.pulse_dur,
            i_tx_act_timing_null_dur       => tx_reg_out.act.null_dur,
            i_tx_act_gap_dur               => tx_reg_out.act.gap_dur,
            i_tx_act_slp                   => tx_reg_out.act.slp,
            i_tx_status_busy               => tx_reg_out.busy,
            i_tx_status_sched_active       => tx_reg_out.sched_active,
            i_tx_status_act_cfg            => tx_reg_out.act_cfg,
            i_tx_status_sched_done         => tx_reg_out.sched_done,
            i_tx_word_cnt                  => tx_reg_out.word_cnt,
            o_tb_ctrl_enable               => tb_reg_in.ctrl_enable,
            o_tb_ctrl_freeze               => tb_reg_in.ctrl_freeze,
            o_tb_ctrl_clear                => tb_reg_in.ctrl_clear,
            i_tb_status_frozen             => tb_reg_out.status_frozen,
            i_tb_status_word_wrap          => tb_reg_out.status_word_wrap,
            i_tb_status_err_wrap           => tb_reg_out.status_err_wrap,
            i_tb_status_act_cfg            => tb_reg_out.status_act_cfg,
            i_tb_status_line_high          => tb_reg_out.status_line_high,
            i_tb_status_line_low           => tb_reg_out.status_line_low,
            i_tb_status_sync_wait          => tb_reg_out.status_sync_wait,
            o_tb_cfg_sel                   => tb_reg_in.cfg_sel,
            o_tb_cfg_apply                 => tb_reg_in.cfg_apply,
            o_tb_cust_pulse_min            => tb_reg_in.cust.min_pulse,
            o_tb_cust_pulse_max            => tb_reg_in.cust.max_pulse,
            o_tb_cust_bit_min              => tb_reg_in.cust.min_bit,
            o_tb_cust_bit_max              => tb_reg_in.cust.max_bit,
            o_tb_cust_noise_pulse_err      => tb_reg_in.cust.max_pulse_err,
            o_tb_cust_noise_null_err       => tb_reg_in.cust.max_null_err,
            o_tb_cust_filter_glitch_size   => tb_reg_in.cust.glitch_filter_size,
            o_tb_cust_filter_gap_err       => tb_reg_in.cust.max_gap_err,
            o_tb_cust_parity               => tb_reg_in.cust.parity_mode,
            i_tb_act_pulse_min             => tb_reg_out.act.min_pulse,
            i_tb_act_pulse_max             => tb_reg_out.act.max_pulse,
            i_tb_act_bit_min               => tb_reg_out.act.min_bit,
            i_tb_act_bit_max               => tb_reg_out.act.max_bit,
            i_tb_act_noise_pulse_err       => tb_reg_out.act.max_pulse_err,
            i_tb_act_noise_null_err        => tb_reg_out.act.max_null_err,
            i_tb_act_filter_glitch_size    => tb_reg_out.act.glitch_filter_size,
            i_tb_act_filter_gap_err        => tb_reg_out.act.max_gap_err,
            i_tb_act_parity                => tb_reg_out.act.parity_mode,
            i_tb_word_cnt                  => tb_reg_out.word_cnt,
            i_tb_err_cnt                   => tb_reg_out.err_cnt,
            i_tb_drop_cnt                  => tb_reg_out.drop_cnt,
            i_tb_last_word_label_val       => tb_reg_out.last_word(7 downto 0),
            i_tb_last_word_sdi             => tb_reg_out.last_word(9 downto 8),
            i_tb_last_word_data            => tb_reg_out.last_word(28 downto 10),
            i_tb_last_word_ssm             => tb_reg_out.last_word(30 downto 29),
            i_tb_last_word_parity          => tb_reg_out.last_word(31),
            o_tb_word_raddr                => s_tb_word_raddr,
            o_tb_word_raddr_wr             => tb_reg_in.word_raddr_wr,
            i_tb_word_rd_ts_msb            => tb_reg_out.word_rd_ts_msb,
            i_tb_word_rd_ts_lsb            => tb_reg_out.word_rd_ts_lsb,
            i_tb_word_rd_data              => tb_reg_out.word_rd_data,
            i_tb_word_rd_gap               => tb_reg_out.word_rd_gap,
            i_tb_word_rd_gap_err           => tb_reg_out.word_rd_gap_err,
            o_tb_word_rd_gap_err_rd        => tb_reg_in.word_rd_last,
            i_tb_word_stream               => tb_reg_out.word_stream,
            o_tb_word_stream_rd            => tb_reg_in.word_stream_rd,
            o_tb_err_raddr                 => s_tb_err_raddr,
            o_tb_err_raddr_wr              => tb_reg_in.err_raddr_wr,
            i_tb_err_rd_ts_msb             => tb_reg_out.err_rd_ts_msb,
            i_tb_err_rd_ts_lsb             => tb_reg_out.err_rd_ts_lsb,
            i_tb_err_rd_info_code          => tb_reg_out.err_rd_code,
            i_tb_err_rd_info_addr          => tb_reg_out.err_rd_addr,
            i_tb_err_rd_data               => tb_reg_out.err_rd_data,
            o_tb_err_rd_data_rd            => tb_reg_in.err_rd_last,
            i_tb_err_stream                => tb_reg_out.err_stream,
            o_tb_err_stream_rd             => tb_reg_in.err_stream_rd,
            o_tb_bit_raddr_bit_idx         => tb_reg_in.bit_raddr_bit,
            o_tb_bit_raddr_word_idx        => s_tb_bit_widx,
            o_tb_bit_raddr_wr              => tb_reg_in.bit_raddr_wr,
            i_tb_bit_rd_pulse_dur          => tb_reg_out.bit_rd_pulse,
            i_tb_bit_rd_pulse_err          => tb_reg_out.bit_rd_pulse_err,
            i_tb_bit_rd_null_dur           => tb_reg_out.bit_rd_null,
            i_tb_bit_rd_null_err           => tb_reg_out.bit_rd_null_err,
            o_tb_bit_rd_null_rd            => tb_reg_in.bit_rd_last,
            i_tb_bit_stream                => tb_reg_out.bit_stream,
            o_tb_bit_stream_rd             => tb_reg_in.bit_stream_rd,
            o_tb_chk_ctrl_enable           => tb_reg_in.chk_enable,
            o_tb_chk_ctrl_clear            => tb_reg_in.chk_clear,
            o_tb_chk_timeout               => tb_reg_in.chk_timeout,
            i_tb_chk_ok_cnt                => tb_reg_out.chk_ok_cnt,
            i_tb_chk_err_cnt               => tb_reg_out.chk_err_cnt,
            i_tb_chk_status_fifo_level     => tb_reg_out.chk_fifo_level,
            i_tb_chk_status_fifo_ovf       => tb_reg_out.chk_fifo_ovf,
            o_rx0_ctrl_enable              => rx_reg_in(0).ctrl_enable,
            o_rx0_ctrl_freeze              => rx_reg_in(0).ctrl_freeze,
            o_rx0_ctrl_clear               => rx_reg_in(0).ctrl_clear,
            i_rx0_status_frozen            => rx_reg_out(0).status_frozen,
            i_rx0_status_word_wrap         => rx_reg_out(0).status_word_wrap,
            i_rx0_status_err_wrap          => rx_reg_out(0).status_err_wrap,
            i_rx0_status_act_cfg           => rx_reg_out(0).status_act_cfg,
            i_rx0_status_line_high         => rx_reg_out(0).status_line_high,
            i_rx0_status_line_low          => rx_reg_out(0).status_line_low,
            i_rx0_status_sync_wait         => rx_reg_out(0).status_sync_wait,
            o_rx0_cfg_sel                  => rx_reg_in(0).cfg_sel,
            o_rx0_cfg_apply                => rx_reg_in(0).cfg_apply,
            o_rx0_cust_pulse_min           => rx_reg_in(0).cust.min_pulse,
            o_rx0_cust_pulse_max           => rx_reg_in(0).cust.max_pulse,
            o_rx0_cust_bit_min             => rx_reg_in(0).cust.min_bit,
            o_rx0_cust_bit_max             => rx_reg_in(0).cust.max_bit,
            o_rx0_cust_noise_pulse_err     => rx_reg_in(0).cust.max_pulse_err,
            o_rx0_cust_noise_null_err      => rx_reg_in(0).cust.max_null_err,
            o_rx0_cust_filter_glitch_size  => rx_reg_in(0).cust.glitch_filter_size,
            o_rx0_cust_filter_gap_err      => rx_reg_in(0).cust.max_gap_err,
            o_rx0_cust_parity              => rx_reg_in(0).cust.parity_mode,
            i_rx0_act_pulse_min            => rx_reg_out(0).act.min_pulse,
            i_rx0_act_pulse_max            => rx_reg_out(0).act.max_pulse,
            i_rx0_act_bit_min              => rx_reg_out(0).act.min_bit,
            i_rx0_act_bit_max              => rx_reg_out(0).act.max_bit,
            i_rx0_act_noise_pulse_err      => rx_reg_out(0).act.max_pulse_err,
            i_rx0_act_noise_null_err       => rx_reg_out(0).act.max_null_err,
            i_rx0_act_filter_glitch_size   => rx_reg_out(0).act.glitch_filter_size,
            i_rx0_act_filter_gap_err       => rx_reg_out(0).act.max_gap_err,
            i_rx0_act_parity               => rx_reg_out(0).act.parity_mode,
            i_rx0_word_cnt                 => rx_reg_out(0).word_cnt,
            i_rx0_err_cnt                  => rx_reg_out(0).err_cnt,
            i_rx0_drop_cnt                 => rx_reg_out(0).drop_cnt,
            i_rx0_last_word_label_val      => rx_reg_out(0).last_word(7 downto 0),
            i_rx0_last_word_sdi            => rx_reg_out(0).last_word(9 downto 8),
            i_rx0_last_word_data           => rx_reg_out(0).last_word(28 downto 10),
            i_rx0_last_word_ssm            => rx_reg_out(0).last_word(30 downto 29),
            i_rx0_last_word_parity         => rx_reg_out(0).last_word(31),
            o_rx0_word_raddr               => s_rx0_word_raddr,
            o_rx0_word_raddr_wr            => rx_reg_in(0).word_raddr_wr,
            i_rx0_word_rd_ts_msb           => rx_reg_out(0).word_rd_ts_msb,
            i_rx0_word_rd_ts_lsb           => rx_reg_out(0).word_rd_ts_lsb,
            i_rx0_word_rd_data             => rx_reg_out(0).word_rd_data,
            i_rx0_word_rd_gap              => rx_reg_out(0).word_rd_gap,
            i_rx0_word_rd_gap_err          => rx_reg_out(0).word_rd_gap_err,
            o_rx0_word_rd_gap_err_rd       => rx_reg_in(0).word_rd_last,
            i_rx0_word_stream              => rx_reg_out(0).word_stream,
            o_rx0_word_stream_rd           => rx_reg_in(0).word_stream_rd,
            o_rx0_err_raddr                => s_rx0_err_raddr,
            o_rx0_err_raddr_wr             => rx_reg_in(0).err_raddr_wr,
            i_rx0_err_rd_ts_msb            => rx_reg_out(0).err_rd_ts_msb,
            i_rx0_err_rd_ts_lsb            => rx_reg_out(0).err_rd_ts_lsb,
            i_rx0_err_rd_info_code         => rx_reg_out(0).err_rd_code,
            i_rx0_err_rd_info_addr         => rx_reg_out(0).err_rd_addr,
            i_rx0_err_rd_data              => rx_reg_out(0).err_rd_data,
            o_rx0_err_rd_data_rd           => rx_reg_in(0).err_rd_last,
            i_rx0_err_stream               => rx_reg_out(0).err_stream,
            o_rx0_err_stream_rd            => rx_reg_in(0).err_stream_rd,
            o_rx0_bit_raddr_bit_idx        => rx_reg_in(0).bit_raddr_bit,
            o_rx0_bit_raddr_word_idx       => s_rx0_bit_widx,
            o_rx0_bit_raddr_wr             => rx_reg_in(0).bit_raddr_wr,
            i_rx0_bit_rd_pulse_dur         => rx_reg_out(0).bit_rd_pulse,
            i_rx0_bit_rd_pulse_err         => rx_reg_out(0).bit_rd_pulse_err,
            i_rx0_bit_rd_null_dur          => rx_reg_out(0).bit_rd_null,
            i_rx0_bit_rd_null_err          => rx_reg_out(0).bit_rd_null_err,
            o_rx0_bit_rd_null_rd           => rx_reg_in(0).bit_rd_last,
            i_rx0_bit_stream               => rx_reg_out(0).bit_stream,
            o_rx0_bit_stream_rd            => rx_reg_in(0).bit_stream_rd,
            SLAVE_AXI_REQ                  => SLAVE_AXI_REQ,
            SLAVE_AXI_RSP                  => SLAVE_AXI_RSP
        );

    -- ARINC 429 çekirdeği: reset, timestamp, TX, TX BIT ve RX kanalları
    u_core : entity work.arinc429_core
        generic map (
            G_RX_PRESET_HS       => C_IP_RX_PRESET_HS,
            G_RX_PRESET_LS       => C_IP_RX_PRESET_LS,
            G_TX_PRESET_HS       => C_IP_TX_PRESET_HS,
            G_TX_PRESET_LS       => C_IP_TX_PRESET_LS,
            G_NUM_RX             => 1,
            G_TX_EN              => true,
            G_TXBIT_EN           => true,
            G_SYNC_STAGES        => G_SYNC_STAGES,
            G_WORD_DEPTH_LOG2    => 8,
            G_ERR_DEPTH_LOG2     => 8,
            G_BITDIAG_WORDS_LOG2 => 3,
            G_BITDIAG_EN         => true,
            G_CHK_FIFO_DEPTH     => G_CHK_FIFO_DEPTH,
            G_RAM_STYLE          => "auto"
        )
        port map (
            clk           => S_AXI_ACLK,
            rst_n         => S_AXI_ARESETN,
            rst_all       => rst_all,
            rst_tx        => rst_tx,
            rst_txbit     => rst_txbit,
            rst_rx        => rst_rx,
            global_freeze => global_freeze,
            ts_en         => ts_en,
            ts_clr        => ts_clr,
            ts_lsb_rd     => ts_lsb_rd,
            ts_lsb        => ts_lsb,
            ts_msb        => ts_msb,
            tx_reg_in     => tx_reg_in,
            tx_reg_out    => tx_reg_out,
            tb_reg_in     => tb_reg_in,
            tb_reg_out    => tb_reg_out,
            rx_reg_in     => rx_reg_in,
            rx_reg_out    => rx_reg_out,
            tx_high       => tx_high,
            tx_low        => tx_low,
            tx_slp        => tx_slp,
            txbit_rx_high => txbit_rx_high,
            txbit_rx_low  => txbit_rx_low,
            rx_high       => rx_high,
            rx_low        => rx_low
        );

end architecture rtl;
