--------------------------------------------------------------------------------
-- Dosya    : a429_rx_decoder.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : RX decoder (bit / Word çözücü)
--
-- Görev:
--   Filtrelenmiş ARINC 429 hat durumundan bit sürelerini ölçer, 32-bit Word'ü
--   toplar, Bit Diagnostic ölçümlerini üretir ve 8 fiziksel / protokol
--   hatasını tespit eder.
--
-- Çalışma:
--   * Hat durumu: "00" NULL, "10" HIGH (bit = 1), "01" LOW (bit = 0),
--     "11" BUS_FAULT. ARINC 429 RZ (return-to-zero) kodludur: her bit bir
--     pulse (HIGH veya LOW) ve ardından bir null'dan oluşur; Word'ler arasında
--     en az 4 bitlik null (gap) bulunur.
--   * FSM durumları:
--       ST_ERR_RECOVERY : reset ve her hatadan sonra en az 4 × min_bit
--                         kesintisiz NULL bekler (hat senkronu). Bu sırada
--                         sync_wait = '1' olur ve yeni hata raporlanmaz.
--       ST_IDLE         : gap süresini sayar, bit 0'ın pulse'ını bekler.
--       ST_PULSE        : pulse süresini ölçer, polariteyi ve min / max
--                         pulse sınırlarını kontrol eder.
--       ST_NULL         : null süresini ölçer, bit süresi (pulse + null)
--                         min / max bit sınırlarını kontrol eder; sonraki
--                         pulse ile bir sonraki bite geçer.
--       ST_WAIT_GAP     : 32. bitten sonra en az 4 × min_bit NULL bekler,
--                         sonra parity'yi kontrol edip Word'ü yayınlar.
--   * bit_cnt her bitin başından (pulse'ın ilk clock'u) itibaren sayar;
--     pulse bitince değeri cur_pulse_dur'a alınır, null boyunca saymaya
--     devam eder. Böylece null süresi = bit_cnt - cur_pulse_dur olur.
--   * Bit 31'in sonu hattan ayırt edilemez: bit 31'in null'u doğrudan gap'e
--     karışır. Bu yüzden bit 31'in bitişi bit 31 pulse + bit 30 null olarak
--     tahmin edilir ([min_bit, max_bit] aralığına sınırlanır). Gap ve bit 31'in
--     null ölçümü bu tahmini noktadan başlar.
--   * Gürültü: glitch_cnt (filtrenin pencere sayacı) faz başına biriken
--     glitch clk toplamıdır. Fazına göre max_pulse_err / max_null_err /
--     max_gap_err ile karşılaştırılır. Gap'in gürültüsü null'dan gap'e geçişte
--     birikmiş değerden (null_err_base) çıkarılarak bulunur.
--   * Config değerleri yalnızca ST_IDLE ve ST_ERR_RECOVERY'de iç kopyaya
--     (r_*) alınır; Word ortasında CFG.APPLY gelse bile o Word eski değerlerle
--     bitirilir.
--   * Hata bayrakları, word_start, word_valid ve bit_valid 1 clock'luk
--     darbelerdir. Her hata raise ile bayrağı kurar, err_addr / err_data'yı
--     doldurur ve FSM'i go_recovery ile ST_ERR_RECOVERY'ye gönderir; bu yüzden
--     bir clock'ta en fazla bir hata bayrağı oluşur.
--
-- Gereksinimler:
--   REQ-1 : FSM akışı: ST_IDLE -> ST_PULSE -> ST_NULL (32 bit) -> ST_WAIT_GAP
--           (en az 4 × min_bit NULL) -> ST_IDLE; hata ve reset sonrası
--           ST_ERR_RECOVERY (en az 4 × min_bit temiz NULL bekler).
--   REQ-2 : Config girişleri yalnızca ST_IDLE veya ST_ERR_RECOVERY'de iç
--           kopyaya alınır (Word ortasında config değişimi Word'ü bozmaz).
--   REQ-3 : Bit 0 pulse'ının ilk clock'unda 1 clock'luk word_start darbesi
--           üretilir (logger zaman damgasını Word başında yakalar).
--   REQ-4 : Word formatı: word_data[7:0] = Label (hatta ilk gelen bit Label
--           MSB'si, bit 7), word_data[31:8] = SDI, Data, SSM, Parity.
--   REQ-5 : Bit 31'in null süresi bit 30'un null süresine eşit tahmin edilir
--           ([min_bit, max_bit] sınırlı); word_gap_dur bu tahmini bitişten
--           sonraki NULL süresidir.
--   REQ-6 : Parity (cfg_parity_mode): "00" / "11" kontrol yok, "01" Odd,
--           "10" Even. Parity hatalı Word'de word_valid ÜRETİLMEZ; yalnızca
--           err_parity (err_addr = 31, err_data = Word) üretilir.
--   REQ-7 : Tespit edilen 8 hata (clock başına en fazla 1 bayrak): BUS_FAULT,
--           NOISE_VIOLATION, GAP_VIOLATION, BIT_EARLY, PULSE_GLITCH,
--           PULSE_STUCK, BIT_TIMEOUT, PARITY.
--   REQ-8 : rst_n = '0' (senkron; kanal soft reset'i dahil) iken FSM
--           ST_ERR_RECOVERY'ye döner.
--   REQ-9 : sync_wait = '1' ancak ve ancak FSM ST_ERR_RECOVERY'deyken
--           (STATUS.SYNC_WAIT teşhis biti).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity a429_rx_decoder is
    generic (
        G_DUR_W : positive := 16;   -- pulse / null / bit süre sayaçlarının genişliği
        G_GAP_W : positive := 32;   -- gap süre sayacının genişliği
        G_CNT_W : positive := 16    -- glitch sayaçlarının genişliği
    );
    port (
        clk                : in  std_logic;                                -- IP clock'u
        rst_n              : in  std_logic;                                -- senkron reset, aktif-düşük (kanal reseti)

        -- Config (aktif değerler; decoder ST_IDLE / ST_ERR_RECOVERY'deyken iç kopyaya alınır)
        cfg_min_pulse      : in  std_logic_vector(G_DUR_W - 1 downto 0);  -- en kısa pulse (clk; 0 ise 1 kabul edilir)
        cfg_max_pulse      : in  std_logic_vector(G_DUR_W - 1 downto 0);  -- en uzun pulse (clk)
        cfg_min_bit        : in  std_logic_vector(G_DUR_W - 1 downto 0);  -- en kısa bit süresi (clk; 0 ise 2 kabul edilir)
        cfg_max_bit        : in  std_logic_vector(G_DUR_W - 1 downto 0);  -- en uzun bit süresi (clk)
        cfg_max_pulse_err  : in  std_logic_vector(G_CNT_W - 1 downto 0);  -- pulse fazında izinli glitch clk
        cfg_max_null_err   : in  std_logic_vector(G_CNT_W - 1 downto 0);  -- null fazında izinli glitch clk
        cfg_max_gap_err    : in  std_logic_vector(G_CNT_W - 1 downto 0);  -- gap'te izinli glitch clk
        cfg_parity_mode    : in  std_logic_vector(1 downto 0);            -- "00" yok, "01" Odd, "10" Even

        -- Glitch filtresinden
        rx_high            : in  std_logic;                                -- filtrelenmiş HIGH biti
        rx_low             : in  std_logic;                                -- filtrelenmiş LOW biti
        glitch_cnt         : in  std_logic_vector(G_CNT_W - 1 downto 0);  -- mevcut fazdaki glitch clk toplamı (glitch_win_cnt)

        -- Word çıkışı
        word_start         : out std_logic;                                -- bit 0 pulse'ının ilk clock'u (1 clock)
        word_data          : out std_logic_vector(31 downto 0);            -- alınan Word (word_valid ile geçerli)
        word_gap_dur       : out std_logic_vector(G_GAP_W - 1 downto 0);  -- Word'den önceki gap süresi (clk)
        word_gap_err_cnt   : out std_logic_vector(G_CNT_W - 1 downto 0);  -- o gap'teki glitch clk toplamı
        word_valid         : out std_logic;                                -- 1 clock; yalnızca hatasız Word

        -- Bit Diagnostic
        bit_idx            : out std_logic_vector(4 downto 0);             -- tamamlanan bitin numarası (0..31)
        bit_pulse_dur      : out std_logic_vector(G_DUR_W - 1 downto 0);  -- pulse süresi (clk)
        bit_null_dur       : out std_logic_vector(G_DUR_W - 1 downto 0);  -- null süresi (clk)
        bit_pulse_err_cnt  : out std_logic_vector(G_CNT_W - 1 downto 0);  -- pulse fazındaki glitch clk
        bit_null_err_cnt   : out std_logic_vector(G_CNT_W - 1 downto 0);  -- null fazındaki glitch clk
        bit_valid          : out std_logic;                                -- 1 clock; bit ölçümü geçerli

        -- Hata bayrakları (her biri 1 clock)
        err_bus_fault       : out std_logic;                               -- hat "11"
        err_noise_violation : out std_logic;                               -- faz gürültüsü limiti aştı
        err_gap_violation   : out std_logic;                               -- gap 4 bitten kısa
        err_bit_early       : out std_logic;                               -- bit min_bit'ten kısa
        err_pulse_glitch    : out std_logic;                               -- pulse kısa veya polarite değişti
        err_pulse_stuck     : out std_logic;                               -- pulse max_pulse'ı aştı
        err_bit_timeout     : out std_logic;                               -- bit max_bit içinde bitmedi
        err_parity          : out std_logic;                               -- parity hatası
        err_addr            : out std_logic_vector(15 downto 0);           -- hatanın yeri: bit no, 32 = gap
        err_data            : out std_logic_vector(31 downto 0);           -- hatanın verisi: süre, glitch clk veya Word

        -- Teşhis: '1' iken decoder ST_ERR_RECOVERY'de en az 4 × min_bit temiz NULL
        -- bekliyor (hat sürekli "11" veya sürekli pulse ise bu bit 1'de kalır ve
        -- yeni hata raporlanmaz)
        sync_wait           : out std_logic
    );
end entity a429_rx_decoder;

architecture rtl of a429_rx_decoder is

    type t_state is (ST_IDLE, ST_PULSE, ST_NULL, ST_WAIT_GAP, ST_ERR_RECOVERY);
    signal state : t_state;

    constant C_GAP_MAX  : unsigned(G_GAP_W - 1 downto 0) := (others => '1');                     -- gap sayacı doyum değeri
    constant C_ADDR_GAP : std_logic_vector(15 downto 0)  := std_logic_vector(to_unsigned(32, 16));  -- err_addr: "gap" konumu

    -- Sayaçlar ve Word birikimi
    signal gap_cnt      : unsigned(G_GAP_W - 1 downto 0);  -- NULL süresi (gap / toparlanma), doyumlu
    signal bit_cnt      : unsigned(G_DUR_W - 1 downto 0);  -- mevcut bitin başından beri geçen clock
    signal shift_reg    : std_logic_vector(31 downto 0);   -- hattan gelen bitler (ilk gelen bit en sağa kayar)
    signal parity_acc   : std_logic;                       -- alınan '1' bitlerin XOR'u
    signal cur_bit      : unsigned(4 downto 0);            -- alınmakta olan bitin numarası (0..31)

    -- Hat durumu
    signal bus_state    : std_logic_vector(1 downto 0);    -- rx_high & rx_low
    signal bus_null     : std_logic;                       -- hat "00"
    signal bus_pulse    : std_logic;                       -- hat "10" veya "01"
    signal bus_fault    : std_logic;                       -- hat "11"
    signal exp_polarity : std_logic_vector(1 downto 0);    -- mevcut bitin pulse polaritesi

    -- Config iç kopyası (Word sırasında sabit)
    signal r_min_pulse  : unsigned(G_DUR_W - 1 downto 0);
    signal r_max_pulse  : unsigned(G_DUR_W - 1 downto 0);
    signal r_min_bit    : unsigned(G_DUR_W - 1 downto 0);
    signal r_max_bit    : unsigned(G_DUR_W - 1 downto 0);
    signal r_min_gap_m1 : unsigned(G_DUR_W + 1 downto 0);  -- 4 × min_bit − 1 (gap / toparlanma eşiği)
    signal r_max_p_err  : unsigned(G_CNT_W - 1 downto 0);
    signal r_max_n_err  : unsigned(G_CNT_W - 1 downto 0);
    signal r_max_g_err  : unsigned(G_CNT_W - 1 downto 0);
    signal r_parity     : std_logic_vector(1 downto 0);

    -- Ölçüm kopyaları
    signal cur_pulse_dur : unsigned(G_DUR_W - 1 downto 0);  -- mevcut bitin pulse süresi
    signal cur_pulse_err : unsigned(G_CNT_W - 1 downto 0);  -- mevcut bitin pulse gürültüsü
    signal cur_null_err  : unsigned(G_CNT_W - 1 downto 0);  -- null / gap fazında biriken gürültü
    signal prev_null_dur : unsigned(G_DUR_W - 1 downto 0);  -- son tamamlanan bitin null süresi (bit 31 tahmini için)
    signal null_err_base : unsigned(G_CNT_W - 1 downto 0);  -- gap başındaki gürültü (gap gürültüsü = cur - base)
    signal lat_gap_dur   : unsigned(G_GAP_W - 1 downto 0);  -- Word başında yakalanan önceki gap süresi
    signal lat_gap_err   : unsigned(G_CNT_W - 1 downto 0);  -- Word başında yakalanan gap gürültüsü

    -- Hattaki bit sırasından Word formatına dönüşüm. ARINC 429'da Label (ilk
    -- 8 bit) MSB önce, geri kalanı LSB önce gönderilir; bu yüzden yalnızca
    -- Label bitlerinin sırası ters çevrilir.
    function to_word(sr : std_logic_vector(31 downto 0)) return std_logic_vector is
        variable w : std_logic_vector(31 downto 0);
    begin
        w(31 downto 8) := sr(31 downto 8);
        for i in 0 to 7 loop
            w(i) := sr(7 - i);
        end loop;
        return w;
    end function;

    -- Farklı genişlikteki gap sayacı ile eşiği taşmadan karşılaştırır (g >= th)
    function gap_ge(g : unsigned; th : unsigned) return boolean is
    begin
        if g'length > th'length then
            return g >= resize(th, g'length);
        else
            return resize(g, th'length) >= th;
        end if;
    end function;

begin

    sync_wait <= '1' when state = ST_ERR_RECOVERY else '0';

    -- Hat durumunun kod çözümü
    bus_state <= rx_high & rx_low;
    bus_null  <= '1' when bus_state = "00" else '0';
    bus_pulse <= '1' when bus_state = "10" or bus_state = "01" else '0';
    bus_fault <= '1' when bus_state = "11" else '0';

    process (clk)
        variable v_glitch   : unsigned(G_CNT_W - 1 downto 0);  -- bu clock'taki faz gürültüsü
        variable v_bit_done : boolean;                         -- bu clock'ta bir bit tamamlandı
        variable v_par_ok   : boolean;                         -- parity kontrolü sonucu
        variable v_word     : std_logic_vector(31 downto 0);   -- Word formatındaki alınan Word
        variable v_est      : unsigned(G_DUR_W downto 0);      -- bit 31'in tahmini bit süresi (pulse + önceki null)
        variable v_end      : unsigned(G_DUR_W downto 0);      -- bit 31'in kabul edilen bitiş noktası (en az min_bit)

        -- Hatadan sonra ST_ERR_RECOVERY'ye geçiş: gap ve gürültü ölçümleri sıfırdan başlar
        procedure go_recovery is
        begin
            gap_cnt       <= (others => '0');
            cur_bit       <= (others => '0');
            null_err_base <= (others => '0');
            cur_null_err  <= (others => '0');
            state         <= ST_ERR_RECOVERY;
        end procedure;

        -- Hata bayrağını kur ve hatanın yerini / verisini yayınla (1 clock)
        procedure raise(signal flag : out std_logic;
                        addr : in std_logic_vector(15 downto 0);
                        data : in std_logic_vector(31 downto 0)) is
        begin
            flag     <= '1';
            err_addr <= addr;
            err_data <= data;
        end procedure;

        -- err_addr için bit numarası (16 bit)
        function bit_addr(b : unsigned(4 downto 0)) return std_logic_vector is
        begin
            return std_logic_vector(resize(b, 16));
        end function;

        -- err_data için süre / sayaç değeri (32 bit)
        function dur32(d : unsigned) return std_logic_vector is
        begin
            return std_logic_vector(resize(d, 32));
        end function;
    begin
        if rising_edge(clk) then
            -- 1 clock'luk çıkışların varsayılanı: her clock sıfırlanır, yalnızca olay anında 1 olur
            word_start          <= '0';
            word_valid          <= '0';
            bit_valid           <= '0';
            err_bus_fault       <= '0';
            err_noise_violation <= '0';
            err_gap_violation   <= '0';
            err_bit_early       <= '0';
            err_pulse_glitch    <= '0';
            err_pulse_stuck     <= '0';
            err_bit_timeout     <= '0';
            err_parity          <= '0';
            err_addr            <= (others => '0');
            err_data            <= (others => '0');

            v_glitch := unsigned(glitch_cnt);

            -- Config iç kopyası: yalnızca Word alınmıyorken güncellenir (REQ-2).
            -- min_pulse ve min_bit 0 verilirse güvenli en küçük değerler kullanılır.
            if state = ST_IDLE or state = ST_ERR_RECOVERY then
                if unsigned(cfg_min_pulse) = 0 then
                    r_min_pulse <= to_unsigned(1, G_DUR_W);
                else
                    r_min_pulse <= unsigned(cfg_min_pulse);
                end if;
                r_max_pulse <= unsigned(cfg_max_pulse);
                if unsigned(cfg_min_bit) = 0 then
                    r_min_bit    <= to_unsigned(2, G_DUR_W);
                    r_min_gap_m1 <= to_unsigned(7, G_DUR_W + 2);
                else
                    r_min_bit    <= unsigned(cfg_min_bit);
                    r_min_gap_m1 <= shift_left(resize(unsigned(cfg_min_bit), G_DUR_W + 2), 2) - 1;
                end if;
                r_max_bit   <= unsigned(cfg_max_bit);
                r_max_p_err <= unsigned(cfg_max_pulse_err);
                r_max_n_err <= unsigned(cfg_max_null_err);
                r_max_g_err <= unsigned(cfg_max_gap_err);
                r_parity    <= cfg_parity_mode;
            end if;

            -- Senkron reset (rst_n: kanal reseti, soft reset dahil).
            -- Veri register'ları (shift_reg, lat_gap_*, word_* / bit_* çıkışları)
            -- reset almaz: yalnızca valid darbeleriyle birlikte kullanılırlar ve
            -- Word başında (ST_IDLE) / bit sonunda yeniden yüklenirler.
            if rst_n = '0' then
                state         <= ST_ERR_RECOVERY;
                gap_cnt       <= (others => '0');
                bit_cnt       <= (others => '0');
                parity_acc    <= '0';
                cur_bit       <= (others => '0');
                exp_polarity  <= "00";
                cur_pulse_dur <= (others => '0');
                cur_pulse_err <= (others => '0');
                cur_null_err  <= (others => '0');
                prev_null_dur <= (others => '0');
                null_err_base <= (others => '0');
            elsif bus_fault = '1' then
                -- "11": her durumda hata. Toparlanma (ST_ERR_RECOVERY) sırasında
                -- tekrar raporlanmaz; böylece sürekli "11" olan bir hat hata
                -- kaydını doldurmaz, yalnızca SYNC_WAIT ile görünür.
                if state /= ST_ERR_RECOVERY then
                    if state = ST_IDLE or state = ST_WAIT_GAP then
                        raise(err_bus_fault, C_ADDR_GAP, dur32(gap_cnt));
                    else
                        raise(err_bus_fault, bit_addr(cur_bit), dur32(bit_cnt));
                    end if;
                end if;
                go_recovery;

            else
                case state is

                    ------------------------------------------------------------
                    -- ST_IDLE: gap'i say, bit 0'ın pulse'ını bekle
                    ------------------------------------------------------------
                    when ST_IDLE =>
                        if v_glitch > r_max_g_err then
                            raise(err_noise_violation, C_ADDR_GAP, dur32(v_glitch));
                            go_recovery;
                        elsif bus_pulse = '1' then
                            -- Bit 0 başladı: Word başı darbesi, önceki gap'in süresini ve
                            -- gürültüsünü yakala, Word birikimini temizle
                            word_start    <= '1';
                            lat_gap_dur   <= gap_cnt;
                            lat_gap_err   <= cur_null_err - null_err_base;
                            exp_polarity  <= bus_state;
                            bit_cnt       <= to_unsigned(1, G_DUR_W);
                            cur_pulse_err <= v_glitch;
                            cur_bit       <= (others => '0');
                            shift_reg     <= (others => '0');
                            parity_acc    <= '0';
                            state         <= ST_PULSE;
                        else
                            cur_null_err <= v_glitch;
                            if gap_cnt /= C_GAP_MAX then
                                gap_cnt <= gap_cnt + 1;
                            end if;
                        end if;

                    ------------------------------------------------------------
                    -- ST_PULSE: pulse süresini ölç ve sınırlarını kontrol et
                    ------------------------------------------------------------
                    when ST_PULSE =>
                        if v_glitch > r_max_p_err then
                            raise(err_noise_violation, bit_addr(cur_bit), dur32(v_glitch));
                            go_recovery;

                        elsif bus_state = exp_polarity then
                            -- Pulse sürüyor
                            cur_pulse_err <= v_glitch;
                            if bit_cnt >= r_max_pulse then
                                raise(err_pulse_stuck, bit_addr(cur_bit), dur32(bit_cnt));
                                go_recovery;
                            else
                                bit_cnt <= bit_cnt + 1;
                            end if;

                        elsif bus_null = '1' then
                            if bit_cnt < r_min_pulse then
                                raise(err_pulse_glitch, bit_addr(cur_bit), dur32(bit_cnt));
                                go_recovery;
                                null_err_base <= v_glitch;      -- go_recovery'deki 0'ı ezer
                                cur_null_err  <= v_glitch;
                            else
                                -- Pulse bitti: bit değeri HIGH ise 1, LOW ise 0. Bit
                                -- shift_reg'e soldan girer; 32 bit sonra ilk bit en sağdadır.
                                shift_reg     <= exp_polarity(1) & shift_reg(31 downto 1);
                                parity_acc    <= parity_acc xor exp_polarity(1);
                                cur_pulse_dur <= bit_cnt;
                                bit_cnt       <= bit_cnt + 1;
                                cur_null_err  <= v_glitch;
                                state         <= ST_NULL;
                            end if;

                        else
                            -- Pulse sırasında polarite değişti (HIGH <-> LOW)
                            raise(err_pulse_glitch, bit_addr(cur_bit), dur32(bit_cnt));
                            go_recovery;
                        end if;

                    ------------------------------------------------------------
                    -- ST_NULL: null süresini ölç; sonraki pulse ile sonraki bite geç
                    ------------------------------------------------------------
                    when ST_NULL =>
                        v_bit_done := false;
                        -- Bit 31'in bitiş noktası: bit 31 pulse + bit 30 null, [min_bit, max_bit] içinde
                        v_est := resize(cur_pulse_dur, G_DUR_W + 1) + resize(prev_null_dur, G_DUR_W + 1);
                        if v_est > resize(r_max_bit, G_DUR_W + 1) then
                            v_est := resize(r_max_bit, G_DUR_W + 1);
                        end if;
                        v_end := v_est;
                        if v_end < resize(r_min_bit, G_DUR_W + 1) then
                            v_end := resize(r_min_bit, G_DUR_W + 1);
                        end if;
                        if v_glitch > r_max_n_err then
                            raise(err_noise_violation, bit_addr(cur_bit), dur32(v_glitch));
                            go_recovery;

                        elsif bus_null = '1' then
                            if cur_bit = 31 and resize(bit_cnt, G_DUR_W + 1) >= v_end then
                                -- Son bit tahmini bitişe ulaştı: Word'ün 32 biti tamam.
                                -- Gap, tahmini bitişten itibaren sayılmaya başlar.
                                v_bit_done    := true;
                                null_err_base <= cur_null_err;
                                cur_null_err  <= v_glitch;
                                gap_cnt       <= resize(resize(bit_cnt, G_DUR_W + 1) - v_est + 1, G_GAP_W);
                                state         <= ST_WAIT_GAP;
                            elsif bit_cnt >= r_max_bit then
                                raise(err_bit_timeout, bit_addr(cur_bit), dur32(bit_cnt));
                                go_recovery;
                                null_err_base <= v_glitch;
                                cur_null_err  <= v_glitch;
                            else
                                cur_null_err <= v_glitch;
                                bit_cnt      <= bit_cnt + 1;
                            end if;

                        elsif bus_pulse = '1' then
                            if bit_cnt < r_min_bit then
                                raise(err_bit_early, bit_addr(cur_bit), dur32(bit_cnt));
                                go_recovery;
                            elsif cur_bit = 31 then
                                -- 32 bit bitti ama gap gelmeden yeni pulse başladı
                                v_bit_done := true;
                                raise(err_gap_violation, C_ADDR_GAP, (others => '0'));
                                go_recovery;
                            else
                                -- Sonraki bit başladı: bit sayacı yeni bitin pulse'ından başlar
                                v_bit_done    := true;
                                exp_polarity  <= bus_state;
                                cur_bit       <= cur_bit + 1;
                                bit_cnt       <= to_unsigned(1, G_DUR_W);
                                cur_pulse_err <= v_glitch;
                                state         <= ST_PULSE;
                            end if;
                        end if;

                        -- Tamamlanan bitin ölçümlerini Bit Diagnostic çıkışına ver
                        if v_bit_done then
                            prev_null_dur     <= bit_cnt - cur_pulse_dur;
                            bit_idx           <= std_logic_vector(cur_bit);
                            bit_pulse_dur     <= std_logic_vector(cur_pulse_dur);
                            bit_pulse_err_cnt <= std_logic_vector(cur_pulse_err);
                            bit_null_dur      <= std_logic_vector(bit_cnt - cur_pulse_dur);
                            bit_null_err_cnt  <= std_logic_vector(cur_null_err);
                            bit_valid         <= '1';
                        end if;

                    ------------------------------------------------------------
                    -- ST_WAIT_GAP: en az 4 bitlik gap'i bekle, sonra Word'ü yayınla
                    ------------------------------------------------------------
                    when ST_WAIT_GAP =>
                        if v_glitch > r_max_g_err then
                            raise(err_noise_violation, C_ADDR_GAP, dur32(v_glitch));
                            go_recovery;

                        elsif bus_pulse = '1' then
                            -- Gap tamamlanmadan yeni Word başladı
                            raise(err_gap_violation, C_ADDR_GAP, dur32(gap_cnt));
                            go_recovery;

                        else
                            cur_null_err <= v_glitch;
                            if gap_cnt /= C_GAP_MAX then
                                gap_cnt <= gap_cnt + 1;
                            end if;

                            if gap_ge(gap_cnt, r_min_gap_m1) then
                                -- Gap yeterli: parity'yi kontrol et ve Word'ü yayınla
                                v_word := to_word(shift_reg);
                                case r_parity is
                                    when "01"   => v_par_ok := parity_acc = '1';   -- Odd: '1' sayısı tek olmalı
                                    when "10"   => v_par_ok := parity_acc = '0';   -- Even: '1' sayısı çift olmalı
                                    when others => v_par_ok := true;               -- kontrol yok
                                end case;

                                word_data        <= v_word;
                                word_gap_dur     <= std_logic_vector(lat_gap_dur);
                                word_gap_err_cnt <= std_logic_vector(lat_gap_err);
                                if v_par_ok then
                                    word_valid <= '1';
                                else
                                    raise(err_parity, std_logic_vector(to_unsigned(31, 16)), v_word);
                                end if;
                                state <= ST_IDLE;
                            end if;
                        end if;

                    ------------------------------------------------------------
                    -- ST_ERR_RECOVERY: en az 4 × min_bit kesintisiz NULL bekle
                    ------------------------------------------------------------
                    when ST_ERR_RECOVERY =>
                        if bus_null = '1' then
                            cur_null_err <= v_glitch;
                            if gap_cnt /= C_GAP_MAX then
                                gap_cnt <= gap_cnt + 1;
                            end if;
                            if gap_ge(gap_cnt, r_min_gap_m1) then
                                state <= ST_IDLE;
                            end if;
                        else
                            -- NULL kesildi: sayım baştan başlar
                            gap_cnt       <= (others => '0');
                            null_err_base <= (others => '0');
                            cur_null_err  <= (others => '0');
                        end if;

                end case;
            end if;

            -- Config iç kopyası reset'te varsayılana döner; ST_ERR_RECOVERY'de her
            -- clock aktif config'ten yeniden yüklendiği için bu yalnızca reset
            -- sonrasındaki ilk clock'u etkiler.
            if rst_n = '0' then
                r_min_pulse  <= to_unsigned(1, G_DUR_W);
                r_max_pulse  <= to_unsigned(1, G_DUR_W);
                r_min_bit    <= to_unsigned(2, G_DUR_W);
                r_max_bit    <= to_unsigned(2, G_DUR_W);
                r_min_gap_m1 <= to_unsigned(7, G_DUR_W + 2);
                r_max_p_err  <= (others => '1');
                r_max_n_err  <= (others => '1');
                r_max_g_err  <= (others => '1');
                r_parity     <= "01";
            end if;
        end if;
    end process;

end architecture rtl;
