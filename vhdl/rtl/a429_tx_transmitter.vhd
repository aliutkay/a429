--------------------------------------------------------------------------------
-- Dosya    : a429_tx_transmitter.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : TX Word Transmitter
--
-- Görev:
--   32-bit ARINC 429 Word'ünü RZ (return-to-zero) bipolar formatta (HIGH / LOW)
--   seri olarak hatta sürer. a429_tx_core içindeki MUX 3'ün
--   (TRANSMITTER_EN = '1') hat kaynağıdır.
--
-- Çalışma:
--   * FSM durumları:
--       WT_IDLE  : hat NULL; start_trig gelince Word ve süreleri iç kopyaya alır.
--       WT_PULSE : bitin değerine göre pulse_dur clock HIGH ("10") veya LOW
--                  ("01") sürer.
--       WT_NULL  : null_dur clock NULL ("00") sürer; 32 bit bitince WT_GAP'e,
--                  değilse sonraki bitin WT_PULSE'una geçer.
--       WT_GAP   : Word'ler arası zorunlu gap'i (gap_dur - 1 clock) bekler.
--   * dur_cnt her fazın süresini geriye sayar; 0'a ulaşınca faz biter.
--   * Bit sırası ARINC 429'a uygundur: ilk 8 bit Label MSB'den LSB'ye
--     (word_in(7) .. word_in(0)), kalan 24 bit LSB'den MSB'ye
--     (word_in(8) .. word_in(31)). wire_bit fonksiyonu bu sıralamayı yapar.
--   * Gap'in son clock'u WT_IDLE'da geçer; yeni tetik orada örneklenir. Bu
--     yüzden hattaki gap tam gap_dur clock'tur ve tx_busy Word sonunda
--     gap_dur - 1 clock '1' kalır.
--
-- Gereksinimler:
--   REQ-1 : Yalnızca WT_IDLE durumundayken ve start_trig = '1' iken gönderime
--           başlar; gönderim sırasında (tx_busy = '1') gelen tetikler yok sayılır.
--   REQ-2 : Başlangıç anında word_in ile aktif config (pulse_dur, null_dur,
--           gap_dur) iç kopyaya alınır; böylece Word ortasında veri veya süre
--           değişse bile devam eden Word bozulmaz. Sıfır süre girilmişse en az
--           1 clk'e sabitlenir.
--   REQ-3 : Hat bit sırası ARINC 429 standardına ve a429_rx_decoder'a uygundur:
--             Bit 0..7  : word_in(7 downto 0) — Label MSB önce (bit 7 -> bit 0)
--             Bit 8..31 : word_in(31 downto 8) — SDI, Data, SSM, Parity LSB önce
--   REQ-4 : Her bit pulse_dur clk HIGH ("10" = bit 1) veya LOW ("01" = bit 0),
--           ardından null_dur clk NULL ("00") sürülür. 32. bitin null'undan sonra
--           hatta tam gap_dur clk zorunlu Word Gap ("00") oluşur: gap_dur - 1 clk
--           WT_GAP + yeni tetiğin örneklendiği en az 1 clk WT_IDLE (gap_dur = 1
--           ise WT_GAP atlanır). Böylece sürekli tetikte (SEND_CMD) Word'ler arası
--           NULL = null_dur + gap_dur, Scheduler'da null_dur + gap_dur +
--           inter_word_gap olur (clk hassasiyetinde, tb_a429_timing).
--   REQ-5 : tx_busy 32 bit + (gap_dur - 1) clk boyunca '1', WT_IDLE'da '0'.
--           word_tx yakalanan 32-bit Word'ü (TX BIT Checker için) dışarı verir.
--   REQ-6 : rst_n = '0' (senkron; kanal soft reset'i dahil) anında FSM WT_IDLE'a, çıkışlar
--           NULL ("00") durumuna döner.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.a429_pkg.all;

entity a429_tx_transmitter is
    port (
        clk        : in  std_logic;                      -- IP clock'u
        rst_n      : in  std_logic;                      -- senkron reset, aktif-düşük (kanal reseti)

        -- Config ve tetik
        act_cfg    : in  t_tx_cfg;                       -- aktif config (pulse / null / gap süreleri)
        start_trig : in  std_logic;                      -- gönderimi başlat (MUX 2 çıkışı, 1 clock)
        word_in    : in  std_logic_vector(31 downto 0);  -- gönderilecek Word (MUX 1 çıkışı)

        -- Hat ve durum
        line_high  : out std_logic;                      -- line driver TX1IN (HIGH pulse)
        line_low   : out std_logic;                      -- line driver TX0IN (LOW pulse)
        tx_busy    : out std_logic;                      -- gönderim sürüyor (32 bit + gap)
        word_tx    : out std_logic_vector(31 downto 0)   -- gönderilmekte olan Word (TX BIT Checker'a)
    );
end entity a429_tx_transmitter;

architecture rtl of a429_tx_transmitter is
    type t_wt_state is (WT_IDLE, WT_PULSE, WT_NULL, WT_GAP);

    signal state    : t_wt_state;
    signal lat_word : std_logic_vector(31 downto 0);  -- gönderim başında yakalanan Word
    signal bit_idx  : natural range 0 to 31;          -- gönderilen bit numarası
    signal dur_cnt  : unsigned(31 downto 0);          -- mevcut fazın geri sayacı
    signal r_pulse  : unsigned(15 downto 0);          -- gönderim başında yakalanan pulse süresi
    signal r_null   : unsigned(15 downto 0);          -- gönderim başında yakalanan null süresi
    signal r_gap    : unsigned(31 downto 0);          -- gönderim başında yakalanan gap süresi
    signal wt_high  : std_logic;                      -- hat HIGH çıkışı (register'lı)
    signal wt_low   : std_logic;                      -- hat LOW çıkışı (register'lı)

    -- Hattaki k. bitin Word'deki karşılığı: ilk 8 bit Label MSB önce, kalanı LSB önce
    function wire_bit(w : std_logic_vector(31 downto 0); k : natural) return std_logic is
    begin
        if k < 8 then
            return w(7 - k);
        else
            return w(k);
        end if;
    end function;
begin

    process (clk)
        variable v_p : unsigned(15 downto 0);   -- pulse süresi (0 ise 1)
        variable v_n : unsigned(15 downto 0);   -- null süresi (0 ise 1)
        variable v_g : unsigned(31 downto 0);   -- gap süresi (0 ise 1)
        variable v_b : std_logic;               -- gönderilecek bitin değeri
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                state    <= WT_IDLE;
                bit_idx  <= 0;
                dur_cnt  <= (others => '0');
                wt_high  <= '0';
                wt_low   <= '0';
            else
                case state is
                    when WT_IDLE =>
                        -- Hat NULL; tetik gelince Word ve süreleri yakala, bit 0'ın pulse'ını başlat
                        wt_high <= '0';
                        wt_low  <= '0';
                        if start_trig = '1' then
                            v_p := unsigned(act_cfg.pulse_dur);
                            v_n := unsigned(act_cfg.null_dur);
                            v_g := unsigned(act_cfg.gap_dur);
                            if v_p = 0 then v_p := to_unsigned(1, 16); end if;
                            if v_n = 0 then v_n := to_unsigned(1, 16); end if;
                            if v_g = 0 then v_g := to_unsigned(1, 32); end if;

                            lat_word <= word_in;
                            r_pulse  <= v_p;
                            r_null   <= v_n;
                            r_gap    <= v_g;
                            bit_idx  <= 0;
                            dur_cnt  <= resize(v_p - 1, 32);
                            v_b      := wire_bit(word_in, 0);
                            wt_high  <= v_b;
                            wt_low   <= not v_b;
                            state    <= WT_PULSE;
                        end if;

                    when WT_PULSE =>
                        -- Pulse süresi doldu mu? Dolduysa NULL fazına geç
                        if dur_cnt = 0 then
                            wt_high <= '0';
                            wt_low  <= '0';
                            dur_cnt <= resize(r_null - 1, 32);
                            state   <= WT_NULL;
                        else
                            dur_cnt <= dur_cnt - 1;
                        end if;

                    when WT_NULL =>
                        -- NULL süresi doldu mu? 32. bitse gap'e, değilse sonraki bitin pulse'ına geç
                        wt_high <= '0';
                        wt_low  <= '0';
                        if dur_cnt = 0 then
                            if bit_idx = 31 then
                                -- Gap'in son clk'i WT_IDLE'da geçer (tetik orada örneklenir)
                                if r_gap <= 1 then
                                    state   <= WT_IDLE;
                                else
                                    dur_cnt <= r_gap - 2;
                                    state   <= WT_GAP;
                                end if;
                            else
                                bit_idx <= bit_idx + 1;
                                dur_cnt <= resize(r_pulse - 1, 32);
                                v_b     := wire_bit(lat_word, bit_idx + 1);
                                wt_high <= v_b;
                                wt_low  <= not v_b;
                                state   <= WT_PULSE;
                            end if;
                        else
                            dur_cnt <= dur_cnt - 1;
                        end if;

                    when WT_GAP =>
                        -- Word'ler arası zorunlu gap (son clock WT_IDLE'da geçer)
                        wt_high <= '0';
                        wt_low  <= '0';
                        if dur_cnt = 0 then
                            state <= WT_IDLE;
                        else
                            dur_cnt <= dur_cnt - 1;
                        end if;
                end case;
            end if;
        end if;
    end process;

    line_high <= wt_high;
    line_low  <= wt_low;
    tx_busy   <= '0' when state = WT_IDLE else '1';
    word_tx   <= lat_word;

end architecture rtl;
