--------------------------------------------------------------------------------
-- Dosya    : a429_pkg.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Ortak paket
--
-- Görev:
--   ARINC 429 IP'nin tüm blokları arasında paylaşılan sabitleri, config
--   record'larını, AXI4-Lite register arayüzü record'larını ve küçük yardımcı
--   fonksiyonları tanımlar.
--
-- Çalışma:
--   * Config record'ları (t_rx_cfg, t_tx_cfg) bir kanalın zamanlama, gürültü
--     ve parity ayarlarını tek bir sinyalde taşır. Aynı record hem host'un
--     yazdığı Custom değerler (cust) hem de kanalın o an kullandığı aktif
--     değerler (act) için kullanılır.
--   * Register record'ları (t_rx_reg_in/out, t_tx_reg_in/out), AXIL Studio'nun
--     ürettiği arinc429_axil slave'inin yüzlerce o_* / i_* portunu kanal
--     başına tek bir giriş ve tek bir çıkış bundle'ında toplar. Böylece
--     arinc429_core ve kanal modüllerinin port listeleri kısa kalır; alan
--     eşleştirmesi yalnızca üretilen arinc429_ip.vhd içinde yapılır.
--   * *_ZERO sabitleri bağlanmayan / sentezlenmeyen kanalların record'larını
--     güvenli varsayılanlara (tüm enable'lar kapalı) bağlamak içindir.
--
-- Gereksinimler:
--   REQ-1 : Config seçim kodları vhdl/doc/DESIGN.md ile birebir uyumlu olmalıdır:
--             "00" = High Speed preset (100 kbps)
--             "01" = Low Speed preset (12.5 kbps)
--             "10" = Custom (CUST_* register değerleri)
--   REQ-2 : Parity mod kodları: "00" kontrol yok, "01" Odd, "10" Even.
--   REQ-3 : Hata kodu bit indeksleri (C_ERR_BUS_FAULT = 0 ..
--           C_ERR_LABEL_FILTERED = 11) vhdl/doc/DESIGN.md §3 ve Python
--           a429/decode.py ERR_NAMES listesi ile birebir örtüşmelidir.
--   REQ-4 : t_rx_reg_in/out ve t_tx_reg_in/out record'ları AXIL Studio'nun
--           ürettiği arinc429_axil.v portlarını kanal başına gruplamalıdır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package a429_pkg is

    ----------------------------------------------------------------------------
    -- Config seçim kodları (CFG.SEL register alanı ve STATUS.ACT_CFG geri okuması)
    ----------------------------------------------------------------------------
    constant C_CFG_HS     : std_logic_vector(1 downto 0) := "00";  -- High Speed preset (100 kbps)
    constant C_CFG_LS     : std_logic_vector(1 downto 0) := "01";  -- Low Speed preset (12.5 kbps)
    constant C_CFG_CUSTOM : std_logic_vector(1 downto 0) := "10";  -- Custom: CUST_* register değerleri

    ----------------------------------------------------------------------------
    -- Parity modları (RX config record'unun parity_mode alanı)
    ----------------------------------------------------------------------------
    constant C_PAR_NONE : std_logic_vector(1 downto 0) := "00";    -- parity kontrol edilmez
    constant C_PAR_ODD  : std_logic_vector(1 downto 0) := "01";    -- Odd parity beklenir (ARINC 429 standardı)
    constant C_PAR_EVEN : std_logic_vector(1 downto 0) := "10";    -- Even parity beklenir

    ----------------------------------------------------------------------------
    -- Hata kodu bitmask indeksleri. Error RAM kaydının [63:48] alanındaki 16 bitlik
    -- kodda her hata bir bittir; aynı clk'de birden fazla hata OR'lanır.
    -- (vhdl/doc/DESIGN.md §3 & a429/decode.py ERR_NAMES)
    ----------------------------------------------------------------------------
    constant C_ERR_BUS_FAULT       : natural := 0;   -- decoder: hat "11" (iki alıcı çıkışı birden 1)
    constant C_ERR_NOISE_VIOLATION : natural := 1;   -- decoder: fazdaki glitch clk toplamı limiti aştı
    constant C_ERR_GAP_VIOLATION   : natural := 2;   -- decoder: Word'ler arası gap 4 bitten kısa
    constant C_ERR_BIT_EARLY       : natural := 3;   -- decoder: bit süresi min_bit'ten kısa
    constant C_ERR_PULSE_GLITCH    : natural := 4;   -- decoder: pulse min_pulse'tan kısa / polarite değişti
    constant C_ERR_PULSE_STUCK     : natural := 5;   -- decoder: pulse max_pulse'ı aştı
    constant C_ERR_BIT_TIMEOUT     : natural := 6;   -- decoder: bit max_bit içinde bitmedi
    constant C_ERR_PARITY          : natural := 7;   -- decoder: parity hatası (Word geçersiz sayılır)
    constant C_ERR_WORD_MISMATCH   : natural := 8;   -- checker: alınan Word gönderilenden farklı
    constant C_ERR_NO_ECHO         : natural := 9;   -- checker: gönderilen Word timeout içinde dönmedi
    constant C_ERR_UNEXPECTED_WORD : natural := 10;  -- checker: FIFO boşken Word alındı
    constant C_ERR_LABEL_FILTERED  : natural := 11;  -- ayrılmış: Label filtresi bu sürümde yok (hep 0)

    ----------------------------------------------------------------------------
    -- RX kanal config record'u. Tüm süreler IP clock'u (clk) cinsindendir.
    -- Host'un yazdığı Custom değerler (reg_in.cust) ve kanalın aktif değerleri
    -- (reg_out.act) bu tipi kullanır.
    ----------------------------------------------------------------------------
    type t_rx_cfg is record
        glitch_filter_size : std_logic_vector(15 downto 0);  -- bu süreden kısa hat değişimi glitch sayılır (clk)
        min_pulse          : std_logic_vector(15 downto 0);  -- kabul edilen en kısa pulse (clk)
        max_pulse          : std_logic_vector(15 downto 0);  -- kabul edilen en uzun pulse (clk)
        min_bit            : std_logic_vector(15 downto 0);  -- kabul edilen en kısa bit süresi, pulse + null (clk)
        max_bit            : std_logic_vector(15 downto 0);  -- kabul edilen en uzun bit süresi (clk)
        max_pulse_err      : std_logic_vector(15 downto 0);  -- pulse fazında izin verilen glitch clk toplamı
        max_null_err       : std_logic_vector(15 downto 0);  -- null fazında izin verilen glitch clk toplamı
        max_gap_err        : std_logic_vector(15 downto 0);  -- gap'te izin verilen glitch clk toplamı
        parity_mode        : std_logic_vector(1 downto 0);   -- C_PAR_NONE / C_PAR_ODD / C_PAR_EVEN
    end record;

    ----------------------------------------------------------------------------
    -- TX kanal config record'u (süreler clk cinsinden).
    ----------------------------------------------------------------------------
    type t_tx_cfg is record
        pulse_dur : std_logic_vector(15 downto 0);  -- her bitin pulse (HIGH veya LOW) süresi
        null_dur  : std_logic_vector(15 downto 0);  -- her bitin null (sıfır seviye) süresi
        gap_dur   : std_logic_vector(31 downto 0);  -- Word'ler arası en az gap süresi
        slp       : std_logic;                      -- line driver eğim pini: '1' High Speed (1.5 µs), '0' Low Speed (10 µs)
    end record;

    ----------------------------------------------------------------------------
    -- AXI4-Lite slave (arinc429_axil) -> RX / TX BIT kanalı register girişleri.
    -- *_wr alanları ilgili RADDR register'ı yazıldığında 1 clk'lik wr_strobe,
    -- *_rd_last alanları kaydın son register'ı okunduğunda 1 clk'lik rd_strobe'dur.
    ----------------------------------------------------------------------------
    type t_rx_reg_in is record
        ctrl_enable      : std_logic;                       -- CTRL.ENABLE: logger kayıt yapar
        ctrl_freeze      : std_logic;                       -- CTRL.FREEZE: RAM okumak için kaydı dondur
        ctrl_clear       : std_logic;                       -- CTRL.CLEAR darbesi: sayaçlar + okuma işaretçileri
        cfg_sel          : std_logic_vector(1 downto 0);    -- CFG.SEL: HS / LS / Custom seçimi
        cfg_apply        : std_logic;                       -- CFG.APPLY darbesi: seçimi aktif config'e uygula
        cust             : t_rx_cfg;                        -- CUST_* register'ları (Custom config)
        word_raddr       : std_logic_vector(15 downto 0);   -- WORD_RADDR: Word RAM okuma adresi
        word_raddr_wr    : std_logic;                       -- WORD_RADDR yazıldı (işaretçiyi yükle)
        word_rd_last     : std_logic;                       -- WORD_RD_GAP_ERR okundu (işaretçi +1)
        err_raddr        : std_logic_vector(15 downto 0);   -- ERR_RADDR: Error RAM okuma adresi
        err_raddr_wr     : std_logic;                       -- ERR_RADDR yazıldı
        err_rd_last      : std_logic;                       -- ERR_RD_DATA okundu (işaretçi +1)
        bit_raddr_bit    : std_logic_vector(4 downto 0);    -- BIT_RADDR.BIT_IDX: bit numarası (0..31)
        bit_raddr_word   : std_logic_vector(7 downto 0);    -- BIT_RADDR.WORD_IDX: Bit Diagnostic Word indeksi
        bit_raddr_wr     : std_logic;                       -- BIT_RADDR yazıldı
        bit_rd_last      : std_logic;                       -- BIT_RD_NULL okundu (işaretçi +1)
        word_stream_rd   : std_logic;                       -- WORD_STREAM okundu (parça +1, 5. parçada işaretçi +1)
        err_stream_rd    : std_logic;                       -- ERR_STREAM okundu (parça +1, 4. parçada işaretçi +1)
        bit_stream_rd    : std_logic;                       -- BIT_STREAM okundu (parça +1, 2. parçada işaretçi +1)
        chk_enable       : std_logic;                       -- CHK_CTRL.ENABLE (yalnızca TX BIT)
        chk_clear        : std_logic;                       -- CHK_CTRL.CLEAR darbesi: checker FIFO'sunu boşalt
        chk_timeout      : std_logic_vector(31 downto 0);   -- CHK_TIMEOUT: NO_ECHO süresi (clk, 0 = kapalı)
    end record;

    ----------------------------------------------------------------------------
    -- RX / TX BIT kanalı -> AXI4-Lite slave durum, sayaç ve RAM okuma çıkışları.
    ----------------------------------------------------------------------------
    type t_rx_reg_out is record
        status_frozen    : std_logic;                       -- STATUS.FROZEN: freeze veya global_freeze aktif
        status_word_wrap : std_logic;                       -- STATUS.WORD_WRAP: Word RAM en az bir kez doldu
        status_err_wrap  : std_logic;                       -- STATUS.ERR_WRAP: Error RAM en az bir kez doldu
        status_act_cfg   : std_logic_vector(1 downto 0);    -- STATUS.ACT_CFG: aktif config modu
        status_line_high : std_logic;                       -- STATUS.LINE_HIGH: senkronlanmış ham hat HIGH (alıcı OUTA)
        status_line_low  : std_logic;                       -- STATUS.LINE_LOW: senkronlanmış ham hat LOW (alıcı OUTB)
        status_sync_wait : std_logic;                       -- STATUS.SYNC_WAIT: decoder temiz NULL (hat senkronu) bekliyor
        act              : t_rx_cfg;                        -- ACT_* register'ları: aktif config geri okuma
        word_cnt         : std_logic_vector(31 downto 0);   -- WORD_CNT: kaydedilen geçerli Word sayısı
        err_cnt          : std_logic_vector(31 downto 0);   -- ERR_CNT: kaydedilen hata sayısı
        drop_cnt         : std_logic_vector(31 downto 0);   -- DROP_CNT: freeze sırasında atılan kayıt sayısı
        last_word        : std_logic_vector(31 downto 0);   -- LAST_WORD: en son kaydedilen Word
        word_rd_ts_msb   : std_logic_vector(31 downto 0);   -- okunan Word kaydı: timestamp [63:32]
        word_rd_ts_lsb   : std_logic_vector(31 downto 0);   -- okunan Word kaydı: timestamp [31:0]
        word_rd_data     : std_logic_vector(31 downto 0);   -- okunan Word kaydı: Word
        word_rd_gap      : std_logic_vector(31 downto 0);   -- okunan Word kaydı: önceki gap süresi (clk)
        word_rd_gap_err  : std_logic_vector(15 downto 0);   -- okunan Word kaydı: gap'teki glitch clk toplamı
        err_rd_ts_msb    : std_logic_vector(31 downto 0);   -- okunan Error kaydı: timestamp [63:32]
        err_rd_ts_lsb    : std_logic_vector(31 downto 0);   -- okunan Error kaydı: timestamp [31:0]
        err_rd_code      : std_logic_vector(15 downto 0);   -- okunan Error kaydı: hata kodu bitmask'i
        err_rd_addr      : std_logic_vector(15 downto 0);   -- okunan Error kaydı: adres (bit no, 32 = gap, FIFO idx)
        err_rd_data      : std_logic_vector(31 downto 0);   -- okunan Error kaydı: veri (süre, glitch clk, Word)
        bit_rd_pulse     : std_logic_vector(15 downto 0);   -- okunan bit kaydı: pulse süresi (clk)
        bit_rd_pulse_err : std_logic_vector(15 downto 0);   -- okunan bit kaydı: pulse glitch clk toplamı
        bit_rd_null      : std_logic_vector(15 downto 0);   -- okunan bit kaydı: null süresi (clk)
        bit_rd_null_err  : std_logic_vector(15 downto 0);   -- okunan bit kaydı: null glitch clk toplamı
        word_stream      : std_logic_vector(31 downto 0);   -- WORD_STREAM: Word kaydının sıradaki 32-bit parçası
        err_stream       : std_logic_vector(31 downto 0);   -- ERR_STREAM: Error kaydının sıradaki 32-bit parçası
        bit_stream       : std_logic_vector(31 downto 0);   -- BIT_STREAM: Bit kaydının sıradaki 32-bit parçası
        chk_ok_cnt       : std_logic_vector(31 downto 0);   -- CHK_OK_CNT: checker'da eşleşen Word sayısı
        chk_err_cnt      : std_logic_vector(31 downto 0);   -- CHK_ERR_CNT: checker hata sayısı
        chk_fifo_level   : std_logic_vector(3 downto 0);    -- CHK_STATUS.FIFO_LEVEL: beklenen Word FIFO doluluğu
        chk_fifo_ovf     : std_logic;                       -- CHK_STATUS.FIFO_OVF: FIFO taştı
    end record;

    -- Birden fazla RX kanalı için record dizileri (indeks = kanal numarası)
    type t_rx_reg_in_arr  is array (natural range <>) of t_rx_reg_in;
    type t_rx_reg_out_arr is array (natural range <>) of t_rx_reg_out;

    ----------------------------------------------------------------------------
    -- AXI4-Lite slave -> TX kanalı register girişleri.
    ----------------------------------------------------------------------------
    type t_tx_reg_in is record
        transmitter_en : std_logic;                         -- TX_CTRL.TRANSMITTER_EN: hattı Word Transmitter sürer (MUX 3)
        msg_sched_en   : std_logic;                         -- TX_CTRL.MSG_SCHED_EN: tetik Scheduler'dan gelir (MUX 2)
        builder_en     : std_logic;                         -- TX_CTRL.BUILDER_EN: Word, Word Builder'dan gelir (MUX 1)
        label_val      : std_logic_vector(7 downto 0);      -- TX_WORD.LABEL_VAL: Label (sekizli 000-377)
        sdi            : std_logic_vector(1 downto 0);      -- TX_WORD.SDI
        data           : std_logic_vector(18 downto 0);     -- TX_WORD.DATA (bit 11-29)
        ssm            : std_logic_vector(1 downto 0);      -- TX_WORD.SSM
        parity_type    : std_logic;                         -- TX_WORD.PARITY_TYPE: '1' Odd, '0' Even
        sched_en       : std_logic;                         -- TX_CTRL.SCHED_EN: Scheduler'ı başlat / durdur
        initial_delay  : std_logic_vector(31 downto 0);     -- TX_INITIAL_DELAY: ilk Word'den önceki bekleme (clk)
        inter_word_gap : std_logic_vector(31 downto 0);     -- TX_INTER_WORD_GAP: Word'ler arası ek bekleme (clk)
        sched_count    : std_logic_vector(31 downto 0);     -- TX_SCHED_COUNT: 0 sınırsız, N: N Word gönderip dur
        send_cmd       : std_logic;                         -- TX_SEND_CMD darbesi: tek Word gönder
        ext_data       : std_logic_vector(31 downto 0);     -- TX_EXT_DATA: hazır 32-bit Word (BUILDER_EN = 0)
        ext_high       : std_logic;                         -- TX_EXT_LINE.HIGH: hat override (TRANSMITTER_EN = 0)
        ext_low        : std_logic;                         -- TX_EXT_LINE.LOW: hat override
        cfg_sel        : std_logic_vector(1 downto 0);      -- TX_CFG.SEL: HS / LS / Custom
        cfg_apply      : std_logic;                         -- TX_CFG.APPLY darbesi
        cust           : t_tx_cfg;                          -- TX_CUST_* register'ları
    end record;

    ----------------------------------------------------------------------------
    -- TX kanalı -> AXI4-Lite slave durum çıkışları.
    ----------------------------------------------------------------------------
    type t_tx_reg_out is record
        act          : t_tx_cfg;                            -- TX_ACT_*: aktif config geri okuma
        busy         : std_logic;                           -- TX_STATUS.BUSY: Word gönderiliyor (32 bit + gap)
        sched_active : std_logic;                           -- TX_STATUS.SCHED_ACTIVE: Scheduler çalışıyor
        sched_done   : std_logic;                           -- TX_STATUS.SCHED_DONE: TX_SCHED_COUNT Word gönderildi
        act_cfg      : std_logic_vector(1 downto 0);        -- TX_STATUS.ACT_CFG: aktif config modu
        word_cnt     : std_logic_vector(31 downto 0);       -- TX_WORD_CNT: gönderilen Word sayısı
    end record;

    ----------------------------------------------------------------------------
    -- Güvenli varsayılan record değerleri (kullanılmayan kanal girişleri için)
    ----------------------------------------------------------------------------
    constant C_RX_CFG_ZERO : t_rx_cfg := (
        glitch_filter_size => (others => '0'),
        min_pulse          => (others => '0'),
        max_pulse          => (others => '0'),
        min_bit            => (others => '0'),
        max_bit            => (others => '0'),
        max_pulse_err      => (others => '0'),
        max_null_err       => (others => '0'),
        max_gap_err        => (others => '0'),
        parity_mode        => C_PAR_ODD
    );

    constant C_TX_CFG_ZERO : t_tx_cfg := (
        pulse_dur => (others => '0'),
        null_dur  => (others => '0'),
        gap_dur   => (others => '0'),
        slp       => '0'
    );

    constant C_RX_REG_IN_ZERO : t_rx_reg_in := (
        ctrl_enable    => '0',
        ctrl_freeze    => '0',
        ctrl_clear     => '0',
        cfg_sel        => C_CFG_HS,
        cfg_apply      => '0',
        cust           => C_RX_CFG_ZERO,
        word_raddr     => (others => '0'),
        word_raddr_wr  => '0',
        word_rd_last   => '0',
        err_raddr      => (others => '0'),
        err_raddr_wr   => '0',
        err_rd_last    => '0',
        bit_raddr_bit  => (others => '0'),
        bit_raddr_word => (others => '0'),
        bit_raddr_wr   => '0',
        bit_rd_last    => '0',
        word_stream_rd => '0',
        err_stream_rd  => '0',
        bit_stream_rd  => '0',
        chk_enable     => '0',
        chk_clear      => '0',
        chk_timeout    => (others => '0')
    );

    constant C_TX_REG_IN_ZERO : t_tx_reg_in := (
        transmitter_en => '0',
        msg_sched_en   => '0',
        builder_en     => '0',
        label_val      => (others => '0'),
        sdi            => (others => '0'),
        data           => (others => '0'),
        ssm            => (others => '0'),
        parity_type    => '1',
        sched_en       => '0',
        initial_delay  => (others => '0'),
        inter_word_gap => std_logic_vector(to_unsigned(1, 32)),
        sched_count    => (others => '0'),
        send_cmd       => '0',
        ext_data       => (others => '0'),
        ext_high       => '0',
        ext_low        => '0',
        cfg_sel        => C_CFG_HS,
        cfg_apply      => '0',
        cust           => C_TX_CFG_ZERO
    );

    -- natural -> 16 / 32 bit std_logic_vector dönüşümü (preset sabitleri için)
    function u16(n : natural) return std_logic_vector;
    function u32(n : natural) return std_logic_vector;
    -- İki natural'ın büyüğü (G_NUM_RX = 0 iken port genişliğini en az 1 tutmak için)
    function max_nat(a, b : natural) return natural;

end package a429_pkg;

package body a429_pkg is

    function u16(n : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(n, 16));
    end function;

    function u32(n : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(n, 32));
    end function;

    function max_nat(a, b : natural) return natural is
    begin
        if a >= b then
            return a;
        else
            return b;
        end if;
    end function;

end package body a429_pkg;
