--------------------------------------------------------------------------------
-- Dosya    : a429_word_checker.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Word Checker (TX BIT)
--
-- Görev:
--   TX BIT (wraparound) doğrulaması: TX'in gönderdiği her Word'ü, TX hattını
--   dinleyen fiziksel alıcıdan geri dönen Word ile karşılaştırır.
--
-- Çalışma:
--   * Beklenen Word FIFO'su: TX bir Word göndermeye başladığında
--     (tx_word_start) Word ve o anki zaman damgası FIFO'ya yazılır.
--   * TX BIT alıcısından hatasız bir Word geldiğinde (rx_word_valid) FIFO
--     başıyla karşılaştırılır: eşitse CHK_OK_CNT artar, farklıysa
--     WORD_MISMATCH üretilir (data = beklenen Word). FIFO boşken Word gelirse
--     UNEXPECTED_WORD üretilir.
--   * Alıcı Word'ü hatalı aldıysa (rx_err_any) FIFO başı sessizce düşülür;
--     hata zaten decoder tarafından kaydedildiği için aynı Word için ayrıca
--     NO_ECHO üretilmez.
--   * Timeout: FIFO başı CHK_TIMEOUT clock içinde eşleşmezse NO_ECHO üretilip
--     baş düşülür (yaş = ts_now - kayıt zamanı). Aynı clock'ta Word de
--     geldiyse önce karşılaştırma yapılır.
--   * Bir clock'ta önce okuma tarafı (karşılaştırma / düşürme / timeout),
--     sonra yazma tarafı (yeni beklenen Word) işlenir; doluluk değişkenleri
--     (v_cnt, v_rd, v_wr) aynı clock içinde güncellendiği için ikisi aynı
--     anda olabilir.
--   * fifo_word / fifo_ts veri dizileri reset almaz; geçerlilikleri count ve
--     rd_ptr ile belirlenir. Bu, reset yükünü azaltır ve aracın FIFO'yu
--     dağıtık RAM (LUTRAM) olarak çıkarmasına izin verir.
--
-- Gereksinimler:
--   REQ-1 : Yalnızca (chk_en = '1' AND chk_route_ok = '1') iken aktiftir.
--   REQ-2 : tx_word_start = '1' anında (tx_word_tx, ts_now) FIFO'ya eklenir;
--           FIFO doluysa yeni kayıt atılır ve chk_fifo_ovf = '1' olur.
--   REQ-3 : rx_word_valid = '1' geldiğinde FIFO boş değilse baş elemanla
--           karşılaştırılır: eşitse chk_ok_cnt artar, farklıysa
--           chk_mismatch = '1' (chk_data = beklenen Word, chk_addr = FIFO
--           indeksi) ve chk_err_cnt artar.
--   REQ-4 : FIFO boşken rx_word_valid = '1' gelirse chk_unexpected = '1'
--           (chk_data = alınan Word) ve chk_err_cnt artar.
--   REQ-5 : Alıcı hata verirse (rx_err_any = '1') FIFO başı sessizce düşülür.
--   REQ-6 : chk_timeout /= 0 ve (ts_now - fifo_ts) >= chk_timeout ise
--           chk_no_echo = '1' (chk_data = beklenen Word) üretilip baş düşülür.
--           Aynı clock'ta rx_word_valid gelmişse önce karşılaştırma yapılır.
--   REQ-7 : chk_clear = '1' FIFO'yu ve fifo_ovf'yi temizler; rst_n = '0' (kanal
--           soft reset'i dahil) ek olarak chk_ok_cnt ve chk_err_cnt'yi sıfırlar.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity a429_word_checker is
    generic (
        G_FIFO_DEPTH : positive := 4   -- beklenen Word FIFO derinliği (en fazla 15; seviye 4 bitle raporlanır)
    );
    port (
        clk            : in  std_logic;                        -- IP clock'u
        rst_n          : in  std_logic;                        -- senkron reset, aktif-düşük (kanal reseti)

        -- Kontrol
        chk_en         : in  std_logic;                        -- CHK_CTRL.ENABLE
        chk_clear      : in  std_logic;                        -- CHK_CTRL.CLEAR darbesi: FIFO'yu boşalt
        chk_timeout    : in  std_logic_vector(31 downto 0);    -- CHK_TIMEOUT: NO_ECHO süresi (clk, 0 = kapalı)
        chk_route_ok   : in  std_logic := '1';                 -- TX hattı bu alıcıya bağlı (her zaman '1')

        ts_now         : in  std_logic_vector(63 downto 0);    -- ortak zaman damgası

        -- TX tarafı
        tx_word_start  : in  std_logic;                        -- TX Word göndermeye başladı (1 clock)
        tx_word_tx     : in  std_logic_vector(31 downto 0);    -- gönderilen Word

        -- RX tarafı (TX BIT alıcısının decoder / logger çıkışları)
        rx_word_data   : in  std_logic_vector(31 downto 0);    -- alınan Word
        rx_word_valid  : in  std_logic;                        -- hatasız Word alındı (1 clock)
        rx_err_any     : in  std_logic;                        -- alıcı bu clock'ta hata verdi

        -- Logger'a giden hatalar (1 clock darbe)
        chk_mismatch   : out std_logic;                        -- WORD_MISMATCH
        chk_no_echo    : out std_logic;                        -- NO_ECHO
        chk_unexpected : out std_logic;                        -- UNEXPECTED_WORD
        chk_addr       : out std_logic_vector(15 downto 0);    -- ilgili FIFO indeksi
        chk_data       : out std_logic_vector(31 downto 0);    -- beklenen veya alınan Word

        -- Durum ve sayaçlar
        chk_ok_cnt     : out std_logic_vector(31 downto 0);    -- CHK_OK_CNT
        chk_err_cnt    : out std_logic_vector(31 downto 0);    -- CHK_ERR_CNT
        chk_fifo_level : out std_logic_vector(3 downto 0);     -- CHK_STATUS.FIFO_LEVEL
        chk_fifo_ovf   : out std_logic                         -- CHK_STATUS.FIFO_OVF
    );
end entity a429_word_checker;

architecture rtl of a429_word_checker is
    type t_word_arr is array (0 to G_FIFO_DEPTH - 1) of std_logic_vector(31 downto 0);
    type t_ts_arr   is array (0 to G_FIFO_DEPTH - 1) of unsigned(63 downto 0);

    signal fifo_word : t_word_arr;                             -- beklenen Word'ler
    signal fifo_ts   : t_ts_arr;                               -- her Word'ün gönderim zamanı
    signal wr_ptr    : natural range 0 to G_FIFO_DEPTH - 1;    -- bir sonraki yazma konumu
    signal rd_ptr    : natural range 0 to G_FIFO_DEPTH - 1;    -- FIFO başı
    signal count     : natural range 0 to G_FIFO_DEPTH;        -- FIFO doluluğu
    signal ovf       : std_logic;                              -- FIFO taştı (kalıcı, clear ile temizlenir)

    signal r_ok_cnt  : unsigned(31 downto 0);                  -- eşleşen Word sayısı
    signal r_err_cnt : unsigned(31 downto 0);                  -- checker hata sayısı
begin

    -- Senkron reset (rst_n: kanal reseti, soft reset dahil). fifo_word / fifo_ts
    -- veri dizileri reset almaz: geçerlilikleri count / rd_ptr ile belirlenir
    -- (reset yükünü azaltır ve dağıtık RAM çıkarımına izin verir).
    process (clk)
        variable v_wr     : natural range 0 to G_FIFO_DEPTH - 1;   -- bu clock sonundaki yazma işaretçisi
        variable v_rd     : natural range 0 to G_FIFO_DEPTH - 1;   -- bu clock sonundaki okuma işaretçisi
        variable v_cnt    : natural range 0 to G_FIFO_DEPTH;       -- bu clock sonundaki doluluk
        variable v_active : boolean;                               -- checker etkin
        variable v_exp    : std_logic_vector(31 downto 0);         -- FIFO başındaki beklenen Word
        variable v_age    : unsigned(63 downto 0);                 -- FIFO başının yaşı (clk)
    begin
        if rising_edge(clk) then
            -- 1 clock'luk hata çıkışlarının varsayılanı
            chk_mismatch   <= '0';
            chk_no_echo    <= '0';
            chk_unexpected <= '0';
            chk_addr       <= (others => '0');
            chk_data       <= (others => '0');

            if rst_n = '0' or chk_clear = '1' then
                wr_ptr <= 0;
                rd_ptr <= 0;
                count  <= 0;
                ovf    <= '0';
                if rst_n = '0' then
                    r_ok_cnt  <= (others => '0');
                    r_err_cnt <= (others => '0');
                end if;
            else
                v_wr     := wr_ptr;
                v_rd     := rd_ptr;
                v_cnt    := count;
                v_active := (chk_en = '1') and (chk_route_ok = '1');

                if v_active then
                    -- 1) Okuma tarafı: RX Word'ü, alıcı hatası veya timeout
                    --    (vhdl/doc/DESIGN.md §5: eşzamanlı Word + timeout'ta önce karşılaştırma)
                    if rx_word_valid = '1' then
                        if v_cnt > 0 then
                            v_exp := fifo_word(v_rd);
                            if rx_word_data = v_exp then
                                r_ok_cnt <= r_ok_cnt + 1;
                            else
                                chk_mismatch <= '1';
                                chk_addr     <= std_logic_vector(to_unsigned(v_rd, 16));
                                chk_data     <= v_exp;
                                r_err_cnt    <= r_err_cnt + 1;
                            end if;
                            v_rd  := (v_rd + 1) mod G_FIFO_DEPTH;
                            v_cnt := v_cnt - 1;
                        else
                            chk_unexpected <= '1';
                            chk_addr       <= (others => '0');
                            chk_data       <= rx_word_data;
                            r_err_cnt      <= r_err_cnt + 1;
                        end if;

                    elsif rx_err_any = '1' then
                        -- Alıcı hata kaydetti; o Word'e karşılık gelen beklenen Word'ü düşür
                        if v_cnt > 0 then
                            v_rd  := (v_rd + 1) mod G_FIFO_DEPTH;
                            v_cnt := v_cnt - 1;
                        end if;

                    elsif v_cnt > 0 and unsigned(chk_timeout) /= 0 then
                        -- FIFO başı çok bekledi mi?
                        v_age := unsigned(ts_now) - fifo_ts(v_rd);
                        if v_age >= resize(unsigned(chk_timeout), 64) then
                            chk_no_echo <= '1';
                            chk_addr    <= std_logic_vector(to_unsigned(v_rd, 16));
                            chk_data    <= fifo_word(v_rd);
                            r_err_cnt   <= r_err_cnt + 1;
                            v_rd        := (v_rd + 1) mod G_FIFO_DEPTH;
                            v_cnt       := v_cnt - 1;
                        end if;
                    end if;

                    -- 2) Yazma tarafı: TX yeni Word gönderiyor -> FIFO'ya ekle
                    if tx_word_start = '1' then
                        if v_cnt < G_FIFO_DEPTH then
                            fifo_word(v_wr) <= tx_word_tx;
                            fifo_ts(v_wr)   <= unsigned(ts_now);
                            v_wr            := (v_wr + 1) mod G_FIFO_DEPTH;
                            v_cnt           := v_cnt + 1;
                        else
                            ovf <= '1';
                        end if;
                    end if;
                end if;

                wr_ptr <= v_wr;
                rd_ptr <= v_rd;
                count  <= v_cnt;
            end if;
        end if;
    end process;

    chk_ok_cnt     <= std_logic_vector(r_ok_cnt);
    chk_err_cnt    <= std_logic_vector(r_err_cnt);
    chk_fifo_level <= std_logic_vector(to_unsigned(count, 4));
    chk_fifo_ovf   <= ovf;

end architecture rtl;
