--------------------------------------------------------------------------------
-- Dosya    : a429_glitch_filter.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Glitch filtresi
--
-- Görev:
--   Senkronlanmış 2-bitlik ARINC 429 hat durumundaki (00 NULL, 10 HIGH,
--   01 LOW, 11 BUS_FAULT) kısa gürültüleri bastırır ve gürültü miktarını
--   decoder'ın limit kontrolü için clk cinsinden ölçer.
--
-- Çalışma:
--   * İki hat biti tek bir sembol olarak filtrelenir. Bitler ayrı
--     filtrelenseydi, ikisinin farklı anlarda geçmesi sahte "11" veya "00"
--     geçişleri üretirdi.
--   * Üç durum tutulur: cur_state (girişin şu anki değeri), last_state (son
--     görülen aday durum) ve stable_state (kabul edilmiş, çıkışa verilen
--     durum). timer, last_state'in kaç clock'tur değişmeden durduğunu sayar.
--   * Giriş değişince yeni değer aday olur ve timer 1'den başlar. Aday,
--     timer >= glitch_size olana kadar değişmeden kalırsa stable_state'e
--     kabul edilir; yani bir durumun kabul edilmesi için kesintisiz
--     glitch_size + 1 clock gerekir. Her geçiş aynı süre geciktiği için
--     pulse, null ve gap süreleri korunur.
--   * Aday, kabul edilmeden önce yeniden değişirse bu bir glitch'tir:
--     1 clock'luk glitch_tick verilir, glitch_total_cnt (olay sayısı) artar
--     ve glitch'in sürdüğü clock sayısı (timer) glitch_win_cnt'ye eklenir.
--   * glitch_win_cnt yeni bir stable durum kabul edilince sıfırlanır. Böylece
--     decoder her fazın (pulse, null, gap) gürültüsünü o faz boyunca biriken
--     glitch clk toplamı olarak görür. Tüm sayaçlar doyumludur, taşıp
--     sıfıra dönmezler.
--
-- Gereksinimler:
--   REQ-1 : rx_high_in & rx_low_in birlikte tek sembol olarak filtrelenir;
--           ayrı filtrelemeden doğacak sahte "11" / "00" geçişleri oluşmaz.
--   REQ-2 : Yeni aday durum kesintisiz en az (glitch_size + 1) clock sabit
--           kalırsa çıkışa kabul edilir; tüm geçişler eşit geciktiği için
--           pulse / null süreleri korunur.
--   REQ-3 : Aday durum kabul edilmeden değişirse 1 clock'luk glitch_tick
--           üretilir ve glitch_total_cnt (glitch olayı sayısı) doyumlu 1 artar.
--   REQ-4 : glitch_win_cnt, mevcut stable durum boyunca hattın glitch'li
--           kaldığı toplam clock sayısıdır: her glitch bitince süresi
--           (1..glitch_size clk) doyumlu eklenir, yeni stable durumda
--           sıfırlanır. Decoder'ın MAX_PULSE_ERR / MAX_NULL_ERR / MAX_GAP_ERR
--           limitleri bu yüzden clk cinsindendir.
--   REQ-5 : rst_n = '0' (senkron; kanal soft reset'i dahil) iken çıkış NULL
--           ("00") olur, tüm sayaçlar ve timer sıfırlanır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity a429_glitch_filter is
    generic (
        G_SIZE_W : positive := 16;   -- glitch_size ve timer genişliği
        G_CNT_W  : positive := 16    -- glitch sayaçlarının genişliği
    );
    port (
        clk              : in  std_logic;                                -- IP clock'u
        rst_n            : in  std_logic;                                -- senkron reset, aktif-düşük (kanal reseti)

        -- Config
        glitch_size      : in  std_logic_vector(G_SIZE_W - 1 downto 0);  -- bastırılacak en uzun glitch (clk)

        -- Senkronlanmış ham hat (a429_cdc_sync çıkışı)
        rx_high_in       : in  std_logic;                                -- alıcı ROUTA
        rx_low_in        : in  std_logic;                                -- alıcı ROUTB

        -- Filtrelenmiş hat (decoder'a)
        rx_high_out      : out std_logic;                                -- kabul edilmiş HIGH biti
        rx_low_out       : out std_logic;                                -- kabul edilmiş LOW biti

        -- Gürültü ölçümü
        glitch_tick      : out std_logic;                                -- her glitch olayında 1 clock
        glitch_total_cnt : out std_logic_vector(G_CNT_W - 1 downto 0);  -- toplam glitch olayı sayısı (doyumlu)
        glitch_win_cnt   : out std_logic_vector(G_CNT_W - 1 downto 0)   -- mevcut stable durumdaki glitch clk toplamı
    );
end entity a429_glitch_filter;

architecture rtl of a429_glitch_filter is

    constant C_CNT_MAX  : unsigned(G_CNT_W - 1 downto 0)  := (others => '1');   -- sayaç doyum değeri
    constant C_TMR_MAX  : unsigned(G_SIZE_W - 1 downto 0) := (others => '1');   -- timer doyum değeri

    signal cur_state    : std_logic_vector(1 downto 0);   -- girişin şu anki sembolü
    signal last_state   : std_logic_vector(1 downto 0);   -- son görülen aday sembol
    signal stable_state : std_logic_vector(1 downto 0);   -- kabul edilmiş (çıkıştaki) sembol

    signal timer        : unsigned(G_SIZE_W - 1 downto 0);  -- adayın değişmeden durduğu clock sayısı
    signal total_cnt    : unsigned(G_CNT_W - 1 downto 0);   -- glitch olayı sayacı
    signal win_cnt      : unsigned(G_CNT_W - 1 downto 0);   -- stable pencere içindeki glitch clk toplamı

begin

    cur_state <= rx_high_in & rx_low_in;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                last_state   <= "00";
                stable_state <= "00";
                timer        <= (others => '0');
                total_cnt    <= (others => '0');
                win_cnt      <= (others => '0');
                glitch_tick  <= '0';
            else
                glitch_tick <= '0';

                if cur_state /= last_state then
                    -- Hat değişti. Önceki aday kabul edilmeden değiştiyse bu bir glitch'tir.
                    if last_state /= stable_state then
                        glitch_tick <= '1';
                        if total_cnt /= C_CNT_MAX then
                            total_cnt <= total_cnt + 1;
                        end if;
                        -- Glitch'in süresi (timer = adayın kaldığı clock) pencereye doyumlu eklenir.
                        -- Karşılaştırma taşmayı önlemek için genişletilmiş bit sayısında yapılır.
                        if resize(timer, G_CNT_W + G_SIZE_W) >=
                           resize(C_CNT_MAX - win_cnt, G_CNT_W + G_SIZE_W) then
                            win_cnt <= C_CNT_MAX;
                        else
                            win_cnt <= win_cnt + resize(timer, G_CNT_W);
                        end if;
                    end if;
                    -- Yeni değer aday olur; değişmeden durduğu süreyi 1'den saymaya başla
                    last_state <= cur_state;
                    timer      <= to_unsigned(1, G_SIZE_W);

                elsif last_state /= stable_state then
                    -- Aday değişmeden duruyor: yeterince uzun süredir sabit mi?
                    if timer >= unsigned(glitch_size) then
                        stable_state <= last_state;
                        win_cnt      <= (others => '0');   -- yeni stable durum: yeni gürültü penceresi
                    elsif timer /= C_TMR_MAX then
                        timer <= timer + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    rx_high_out      <= stable_state(1);
    rx_low_out       <= stable_state(0);
    glitch_total_cnt <= std_logic_vector(total_cnt);
    glitch_win_cnt   <= std_logic_vector(win_cnt);

end architecture rtl;
