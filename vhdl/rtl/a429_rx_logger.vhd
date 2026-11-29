--------------------------------------------------------------------------------
-- Dosya    : a429_rx_logger.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : RX logger
--
-- Görev:
--   Bir RX veya TX BIT kanalının kayıt motoru: alınan Word'leri, Bit
--   Diagnostic ölçümlerini ve hataları zaman damgasıyla kanalın üç RAM'ine
--   dairesel olarak yazar; sayaçları, FREEZE / DROP ve wrap durumunu yönetir.
--
-- Çalışma:
--   * Zaman damgası: decoder'ın word_start darbesinde ts_now ts_word_lat'e
--     alınır; Word kaydı bu Word başı zamanıyla yazılır. Error kayıtları ise
--     hatanın oluştuğu andaki ts_now ile yazılır.
--   * Yazma yolu kombinasyoneldir: kaynak sinyaller (decoder / checker
--     çıkışları) zaten register'lı olduğu için ara yazma register'ı
--     kullanılmaz. RAM'e yazma olayın (word_valid, bit_valid, hata) geldiği
--     clock'ta yapılır; adres o anki sayaç değeridir (word_cnt / err_cnt'nin
--     alt bitleri). Sayaç bir sonraki clock'ta artar, böylece sıradaki kayıt
--     bir sonraki adrese düşer.
--   * Bit Diagnostic RAM adresi {word_cnt alt bitleri, bit_idx} olur: her
--     Word için 32 satır; son 2^G_BITDIAG_WORDS_LOG2 Word'ün bitleri tutulur.
--   * Hata kodu: aynı clock'taki tüm hata kaynakları tek kodda OR'lanır (hiçbir
--     hata biti kaybolmaz). addr / data alanları en öncelikli kaynaktan alınır:
--     1. decoder (FSM), 2. Label filtresi (bu sürümde yok), 3. Word Checker.
--   * enable = '0' iken hiçbir şey yazılmaz ve sayaçlar artmaz; decoder arka
--     planda çalıştığı için kanal açıldığında ilk Word kaçmaz.
--   * frozen (freeze OR global_freeze) = '1' iken RAM'e yazılmaz; gelen Word
--     ve hata kayıtları DROP_CNT ile sayılır. Host bu sırada RAM'i tutarlı
--     okuyabilir.
--   * Sayaçlar 32 bittir; RAM bir kez dolunca wrap bayrağı kalıcı '1' olur
--     (en eski kayıtların üzerine yazılmaya başlandığını gösterir).
--
-- Gereksinimler:
--   REQ-1 : word_start = '1' anında 64-bit ts_now yakalanır (ts_word_lat) ve
--           Word RAM kaydının [143:80] alanına yazılır (Word başı zamanı).
--   REQ-2 : enable = '0' iken hiçbir RAM'e yazılmaz ve sayaçlar artmaz;
--           decoder arka planda çalışmaya devam eder.
--   REQ-3 : frozen = (freeze OR global_freeze) = '1' iken gelen Word ve Error
--           kayıtları RAM'e yazılmaz, bunun yerine drop_cnt artar; Bit
--           Diagnostic yazmaları da durur.
--   REQ-4 : Dairesel RAM formatları (vhdl/doc/DESIGN.md §3):
--             Word (144b)    : ts(64) & word(32) & gap(32) & gap_err(16)
--             Error (128b)   : ts(64) & code(16) & addr(16) & data(32)
--             Bit Diag (64b) : pulse(16) & pulse_err(16) & null(16) & null_err(16)
--           RAM tam dolduğunda word_wrap / err_wrap kalıcı '1' olur.
--   REQ-5 : Aynı clock'ta birden fazla kaynaktan hata gelirse code bitleri
--           OR'lanır (hata kaybı olmaz); addr / data önceliği: 1. FSM,
--           2. Label filtresi, 3. Word Checker.
--   REQ-6 : clear = '1' veya rst_n = '0' (kanal soft reset'i dahil) tüm
--           sayaçları, last_word'ü ve wrap bayraklarını sıfırlar.
--   REQ-7 : RAM yazması olayın geldiği clock'ta kombinasyonel olarak yapılır;
--           geniş ara yazma register'ı yoktur. Tüm register'lar tek senkron
--           reset koşulu (rst_n, clear) kullanır; veri register'ı ts_word_lat
--           reset almaz.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.a429_pkg.all;

entity a429_rx_logger is
    generic (
        G_WORD_DEPTH_LOG2    : positive := 8;      -- Word RAM derinliği (log2)
        G_ERR_DEPTH_LOG2     : positive := 8;      -- Error RAM derinliği (log2)
        G_BITDIAG_WORDS_LOG2 : positive := 3;      -- Bit Diagnostic'te tutulan Word sayısı (log2)
        G_BITDIAG_EN         : boolean  := true    -- Bit Diagnostic kaydı açık
    );
    port (
        clk                 : in  std_logic;                        -- IP clock'u
        rst_n               : in  std_logic;                        -- senkron reset, aktif-düşük (kanal reseti)

        ts_now              : in  std_logic_vector(63 downto 0);    -- ortak zaman damgası

        -- Kontrol
        enable              : in  std_logic;                        -- CTRL.ENABLE: kayıt yapılır
        freeze              : in  std_logic;                        -- CTRL.FREEZE: kanal kaydını dondur
        global_freeze       : in  std_logic;                        -- GLOBAL_FREEZE: tüm kanalları dondur
        clear               : in  std_logic;                        -- CTRL.CLEAR darbesi: sayaçları sıfırla

        -- Decoder çıkışları: Word
        word_start          : in  std_logic;                        -- Word başı (zaman damgasını yakala)
        word_data           : in  std_logic_vector(31 downto 0);    -- alınan Word
        word_gap_dur        : in  std_logic_vector(31 downto 0);    -- önceki gap süresi (clk)
        word_gap_err_cnt    : in  std_logic_vector(15 downto 0);    -- gap'teki glitch clk
        word_valid          : in  std_logic;                        -- hatasız Word (1 clock)

        -- Decoder çıkışları: Bit Diagnostic
        bit_idx             : in  std_logic_vector(4 downto 0);     -- bit numarası
        bit_pulse_dur       : in  std_logic_vector(15 downto 0);    -- pulse süresi
        bit_null_dur        : in  std_logic_vector(15 downto 0);    -- null süresi
        bit_pulse_err_cnt   : in  std_logic_vector(15 downto 0);    -- pulse glitch clk
        bit_null_err_cnt    : in  std_logic_vector(15 downto 0);    -- null glitch clk
        bit_valid           : in  std_logic;                        -- bit ölçümü geçerli (1 clock)

        -- Decoder çıkışları: hatalar
        err_bus_fault       : in  std_logic;
        err_noise_violation : in  std_logic;
        err_gap_violation   : in  std_logic;
        err_bit_early       : in  std_logic;
        err_pulse_glitch    : in  std_logic;
        err_pulse_stuck     : in  std_logic;
        err_bit_timeout     : in  std_logic;
        err_parity          : in  std_logic;
        err_addr            : in  std_logic_vector(15 downto 0);    -- decoder hatasının yeri
        err_data            : in  std_logic_vector(31 downto 0);    -- decoder hatasının verisi

        -- Opsiyonel Label filtresi ve Word Checker hataları (bağlanmazsa 0)
        err_label_filtered  : in  std_logic := '0';                 -- ayrılmış (Label filtresi yok)
        chk_mismatch        : in  std_logic := '0';                 -- checker: WORD_MISMATCH
        chk_no_echo         : in  std_logic := '0';                 -- checker: NO_ECHO
        chk_unexpected      : in  std_logic := '0';                 -- checker: UNEXPECTED_WORD
        chk_addr            : in  std_logic_vector(15 downto 0) := (others => '0');   -- checker FIFO indeksi
        chk_data            : in  std_logic_vector(31 downto 0) := (others => '0');   -- checker Word'ü

        -- Word RAM yazma portu
        word_we             : out std_logic;
        word_waddr          : out std_logic_vector(G_WORD_DEPTH_LOG2 - 1 downto 0);
        word_wdata          : out std_logic_vector(143 downto 0);

        -- Error RAM yazma portu
        err_we              : out std_logic;
        err_waddr           : out std_logic_vector(G_ERR_DEPTH_LOG2 - 1 downto 0);
        err_wdata           : out std_logic_vector(127 downto 0);

        -- Bit Diagnostic RAM yazma portu
        bit_we              : out std_logic;
        bit_waddr           : out std_logic_vector(G_BITDIAG_WORDS_LOG2 + 4 downto 0);
        bit_wdata           : out std_logic_vector(63 downto 0);

        -- Durum ve sayaçlar
        frozen              : out std_logic;                        -- STATUS.FROZEN
        word_wrap           : out std_logic;                        -- STATUS.WORD_WRAP
        err_wrap            : out std_logic;                        -- STATUS.ERR_WRAP
        word_cnt            : out std_logic_vector(31 downto 0);    -- WORD_CNT
        err_cnt             : out std_logic_vector(31 downto 0);    -- ERR_CNT
        drop_cnt            : out std_logic_vector(31 downto 0);    -- DROP_CNT
        last_word           : out std_logic_vector(31 downto 0);    -- LAST_WORD
        rx_err_any          : out std_logic                         -- decoder bu clock'ta hata verdi (checker'a)
    );
end entity a429_rx_logger;

architecture rtl of a429_rx_logger is
    signal ts_word_lat : std_logic_vector(63 downto 0);   -- Word başı zaman damgası
    signal r_word_cnt  : unsigned(31 downto 0);           -- yazılan Word sayısı (alt bitleri = yazma adresi)
    signal r_err_cnt   : unsigned(31 downto 0);           -- yazılan hata sayısı (alt bitleri = yazma adresi)
    signal r_drop_cnt  : unsigned(31 downto 0);           -- freeze sırasında atılan kayıt sayısı
    signal r_last_word : std_logic_vector(31 downto 0);   -- son yazılan Word
    signal r_word_wrap : std_logic;                       -- Word RAM en az bir kez doldu
    signal r_err_wrap  : std_logic;                       -- Error RAM en az bir kez doldu
    signal frozen_i    : std_logic;                       -- freeze OR global_freeze
    signal fsm_err_any : std_logic;                       -- decoder hatalarından herhangi biri

    -- Tek senkron reset / temizleme koşulu (rst_n senkronize edilmiş, aktif-düşük)
    signal clr_i       : std_logic;
    signal run_i       : std_logic;                       -- kayıt yapılabilir: reset / clear yok ve enable = '1'

    -- Birleştirilmiş hata kaydı alanları (kombinasyonel)
    signal err_code    : std_logic_vector(15 downto 0);   -- tüm kaynakların OR'lanmış hata kodu
    signal err_addr_s  : std_logic_vector(15 downto 0);   -- önceliğe göre seçilen adres
    signal err_data_s  : std_logic_vector(31 downto 0);   -- önceliğe göre seçilen veri
    signal has_err     : std_logic;                       -- bu clock'ta en az bir hata var

    signal word_wr     : std_logic;                       -- Word RAM'e yaz
    signal err_wr      : std_logic;                       -- Error RAM'e yaz
    signal bit_wr      : std_logic;                       -- Bit Diagnostic RAM'e yaz
begin

    frozen_i    <= freeze or global_freeze;
    fsm_err_any <= err_bus_fault or err_noise_violation or err_gap_violation or err_bit_early
                   or err_pulse_glitch or err_pulse_stuck or err_bit_timeout or err_parity;
    rx_err_any  <= fsm_err_any;

    clr_i <= (not rst_n) or clear;
    run_i <= (not clr_i) and enable;

    -- Hata kodu: aynı clock'taki tüm kaynakların bitleri OR'lanır (REQ-5)
    process (err_bus_fault, err_noise_violation, err_gap_violation, err_bit_early, err_pulse_glitch,
             err_pulse_stuck, err_bit_timeout, err_parity, chk_mismatch, chk_no_echo, chk_unexpected,
             err_label_filtered)
        variable v_code : std_logic_vector(15 downto 0);
    begin
        v_code := (others => '0');
        v_code(C_ERR_BUS_FAULT)       := err_bus_fault;
        v_code(C_ERR_NOISE_VIOLATION) := err_noise_violation;
        v_code(C_ERR_GAP_VIOLATION)   := err_gap_violation;
        v_code(C_ERR_BIT_EARLY)       := err_bit_early;
        v_code(C_ERR_PULSE_GLITCH)    := err_pulse_glitch;
        v_code(C_ERR_PULSE_STUCK)     := err_pulse_stuck;
        v_code(C_ERR_BIT_TIMEOUT)     := err_bit_timeout;
        v_code(C_ERR_PARITY)          := err_parity;
        v_code(C_ERR_WORD_MISMATCH)   := chk_mismatch;
        v_code(C_ERR_NO_ECHO)         := chk_no_echo;
        v_code(C_ERR_UNEXPECTED_WORD) := chk_unexpected;
        v_code(C_ERR_LABEL_FILTERED)  := err_label_filtered;
        err_code <= v_code;
    end process;

    has_err <= '0' when err_code = x"0000" else '1';

    -- addr / data önceliği: 1. FSM, 2. Label filtresi, 3. Checker (REQ-5)
    err_addr_s <= err_addr                      when fsm_err_any = '1' else
                  x"00" & word_data(7 downto 0) when err_label_filtered = '1' else
                  chk_addr;
    err_data_s <= err_data  when fsm_err_any = '1' else
                  word_data when err_label_filtered = '1' else
                  chk_data;

    -- RAM yazma portları: kaynak sinyaller (decoder / checker çıkışları) zaten
    -- register'lı olduğundan ara register kullanılmaz; yazma, olayın geldiği
    -- clock'ta doğrudan RAM'e yapılır (adres = o anki sayaç değeri).
    word_wr <= run_i and word_valid and not frozen_i;
    err_wr  <= run_i and has_err and not frozen_i;
    bit_wr  <= run_i and bit_valid and not frozen_i when G_BITDIAG_EN else '0';

    word_we    <= word_wr;
    word_waddr <= std_logic_vector(r_word_cnt(G_WORD_DEPTH_LOG2 - 1 downto 0));
    word_wdata <= ts_word_lat & word_data & word_gap_dur & word_gap_err_cnt;

    err_we     <= err_wr;
    err_waddr  <= std_logic_vector(r_err_cnt(G_ERR_DEPTH_LOG2 - 1 downto 0));
    err_wdata  <= ts_now & err_code & err_addr_s & err_data_s;

    bit_we     <= bit_wr;
    bit_waddr  <= std_logic_vector(r_word_cnt(G_BITDIAG_WORDS_LOG2 - 1 downto 0)) & bit_idx;
    bit_wdata  <= bit_pulse_dur & bit_pulse_err_cnt & bit_null_dur & bit_null_err_cnt;

    -- Sayaçlar ve durum: tek senkron reset koşulu (clr_i)
    process (clk)
        variable v_drop : unsigned(1 downto 0);   -- bu clock'ta atılan kayıt sayısı (Word + hata, en fazla 2)
    begin
        if rising_edge(clk) then
            if clr_i = '1' then
                r_word_cnt  <= (others => '0');
                r_err_cnt   <= (others => '0');
                r_drop_cnt  <= (others => '0');
                r_last_word <= (others => '0');
                r_word_wrap <= '0';
                r_err_wrap  <= '0';
            elsif enable = '1' then
                v_drop := (others => '0');

                -- Word kaydı: donuksa at ve say, değilse sayacı ilerlet
                if word_valid = '1' then
                    if frozen_i = '1' then
                        v_drop := v_drop + 1;
                    else
                        r_last_word <= word_data;
                        if r_word_cnt >= to_unsigned((2 ** G_WORD_DEPTH_LOG2) - 1, 32) then
                            r_word_wrap <= '1';
                        end if;
                        r_word_cnt <= r_word_cnt + 1;
                    end if;
                end if;

                -- Error kaydı: donuksa at ve say, değilse sayacı ilerlet
                if has_err = '1' then
                    if frozen_i = '1' then
                        v_drop := v_drop + 1;
                    else
                        if r_err_cnt >= to_unsigned((2 ** G_ERR_DEPTH_LOG2) - 1, 32) then
                            r_err_wrap <= '1';
                        end if;
                        r_err_cnt <= r_err_cnt + 1;
                    end if;
                end if;

                if v_drop /= 0 then
                    r_drop_cnt <= r_drop_cnt + resize(v_drop, 32);
                end if;
            end if;

            -- Word başı zaman damgası: veri register'ı, reset gerekmez (yalnızca
            -- word_start ile yüklenir ve yalnızca word_valid ile RAM'e yazılır)
            if clr_i = '0' and word_start = '1' then
                ts_word_lat <= ts_now;
            end if;
        end if;
    end process;

    frozen    <= frozen_i;
    word_wrap <= r_word_wrap;
    err_wrap  <= r_err_wrap;
    word_cnt  <= std_logic_vector(r_word_cnt);
    err_cnt   <= std_logic_vector(r_err_cnt);
    drop_cnt  <= std_logic_vector(r_drop_cnt);
    last_word <= r_last_word;

end architecture rtl;
