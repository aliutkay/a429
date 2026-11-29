--------------------------------------------------------------------------------
-- Dosya    : a429_tx_core.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : TX çekirdeği
--
-- Görev:
--   ARINC 429 verici çekirdeği. Üç bağımsız alt bloğu (a429_tx_word_builder,
--   a429_tx_scheduler, a429_tx_transmitter) vhdl/doc/DESIGN.md §4'teki 3 MUX
--   mimarisiyle birleştirir.
--
-- Çalışma:
--   * MUX 1 gönderilecek Word'ün kaynağını, MUX 2 gönderimi başlatan tetiği,
--     MUX 3 hattı süren kaynağı seçer. Böylece IP; alanlardan Word üretip
--     periyodik gönderen bir verici, hazır Word'leri komutla gönderen bir
--     verici veya hattı doğrudan süren bir test kaynağı olarak kullanılabilir.
--   * Override modunda (TRANSMITTER_EN = '0') Word Transmitter tetiklenmez;
--     hat TX_EXT_LINE ile doğrudan sürülür ("11" = HIGH-Z, line driver
--     destekliyorsa).
--   * MUX 3 çıkışı register'lıdır; MUX seçimi değişirken hatta glitch oluşmaz.
--
-- Yapı:
--
--     [Label/SDI/Data/SSM/Parity] -> u_builder ─┐
--                                               ├─► MUX 1 (builder_en) ──► mux1_word
--     [EXT_DATA] ───────────────────────────────┘                              │
--                                                                              ▼
--     [INITIAL_DELAY/GAP/SCHED_EN]-> u_sched ───┐                        u_transmitter
--                                               ├─► MUX 2 (msg_sched_en) ─►    │
--     [SEND_CMD] ───────────────────────────────┘                              ▼
--                                                                         wt_high/low
--     [EXT_HIGH / EXT_LOW] ────────────────────────────────────────────────────┤
--                                                                              ▼
--                                                                   MUX 3 (transmitter_en)
--                                                                      (kayıtlı çıkış)
--                                                                              │
--                                                                       tx_high, tx_low
--
-- Gereksinimler:
--   REQ-1 : MUX 1 (builder_en): '1' -> a429_tx_word_builder çıkışı, '0' -> ext_data.
--   REQ-2 : MUX 2 (msg_sched_en): '1' -> a429_tx_scheduler tetiği, '0' -> send_cmd.
--           transmitter_en = '0' (override) iken u_transmitter tetiklenmez.
--   REQ-3 : MUX 3 (transmitter_en): '1' -> u_transmitter (wt_high/wt_low),
--           '0' -> hat override (ext_high/ext_low; "11" = HIGH-Z). Çıkışlar
--           glitch önlemek için kayıtlıdır (1 clk).
--   REQ-4 : tx_slp doğrudan aktif TX config'ten (act_cfg.slp) sürülür.
--   REQ-5 : rst_n = '0' (senkron; kanal soft reset'i dahil) iken tüm alt
--           bloklar ve tx_high / tx_low çıkışları sıfırlanır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.a429_pkg.all;

entity a429_tx_core is
    port (
        clk            : in  std_logic;                      -- IP clock'u
        rst_n          : in  std_logic;                      -- senkron reset, aktif-düşük (kanal reseti)

        -- Aktif TX config
        act_cfg        : in  t_tx_cfg;                       -- pulse / null / gap süreleri ve SLP

        -- TX register girişleri
        transmitter_en : in  std_logic;                      -- MUX 3: '1' Word Transmitter, '0' hat override
        msg_sched_en   : in  std_logic;                      -- MUX 2: '1' Scheduler, '0' SEND_CMD
        builder_en     : in  std_logic;                      -- MUX 1: '1' Word Builder, '0' EXT_DATA
        label_val      : in  std_logic_vector(7 downto 0);   -- Word Builder: Label
        sdi            : in  std_logic_vector(1 downto 0);   -- Word Builder: SDI
        data           : in  std_logic_vector(18 downto 0);  -- Word Builder: Data
        ssm            : in  std_logic_vector(1 downto 0);   -- Word Builder: SSM
        parity_type    : in  std_logic;                      -- Word Builder: '1' Odd, '0' Even
        sched_en       : in  std_logic;                      -- Scheduler'ı başlat / durdur
        initial_delay  : in  std_logic_vector(31 downto 0);  -- Scheduler: ilk gecikme (clk)
        inter_word_gap : in  std_logic_vector(31 downto 0);  -- Scheduler: Word'ler arası ek bekleme (clk)
        sched_count    : in  std_logic_vector(31 downto 0) := (others => '0');  -- Scheduler: 0 sınırsız, N Word
        send_cmd       : in  std_logic;                      -- tek Word gönder darbesi
        ext_data       : in  std_logic_vector(31 downto 0);  -- hazır Word (BUILDER_EN = 0)
        ext_high       : in  std_logic;                      -- hat override HIGH (TRANSMITTER_EN = 0)
        ext_low        : in  std_logic;                      -- hat override LOW

        -- Çıkışlar
        tx_high        : out std_logic;                      -- line driver TX1IN (register'lı)
        tx_low         : out std_logic;                      -- line driver TX0IN (register'lı)
        tx_slp         : out std_logic;                      -- line driver eğim pini
        tx_busy        : out std_logic;                      -- Word gönderiliyor
        tx_sched_act   : out std_logic;                      -- Scheduler çalışıyor
        tx_sched_done  : out std_logic;                      -- Scheduler sched_count Word'ü bitirdi
        tx_word_tx     : out std_logic_vector(31 downto 0)   -- gönderilen Word (TX BIT Checker'a)
    );
end entity a429_tx_core;

architecture rtl of a429_tx_core is
    signal built_word : std_logic_vector(31 downto 0);   -- Word Builder çıkışı
    signal mux1_word  : std_logic_vector(31 downto 0);   -- MUX 1 çıkışı: gönderilecek Word

    signal sched_enable : std_logic;                     -- Scheduler etkin (üç enable birlikte)
    signal sched_trig   : std_logic;                     -- Scheduler tetiği
    signal mux2_trig    : std_logic;                     -- MUX 2 çıkışı: gönderim tetiği
    signal wt_start     : std_logic;                     -- Word Transmitter başlatma (override'da kapalı)

    signal wt_high    : std_logic;                       -- Word Transmitter hat HIGH çıkışı
    signal wt_low     : std_logic;                       -- Word Transmitter hat LOW çıkışı
    signal busy_i     : std_logic;                       -- Word Transmitter meşgul
begin

    -- Alt blok 1: Word Builder
    u_builder : entity work.a429_tx_word_builder
        port map (
            label_val   => label_val,
            sdi         => sdi,
            data        => data,
            ssm         => ssm,
            parity_type => parity_type,
            word_out    => built_word
        );

    -- MUX 1: Word kaynağı seçimi (Word Builder vs EXT_DATA)
    mux1_word <= built_word when builder_en = '1' else ext_data;

    -- Alt blok 2: Message Scheduler (yalnızca Word Transmitter ve Scheduler modu açıkken çalışır)
    sched_enable <= transmitter_en and msg_sched_en and sched_en;

    u_scheduler : entity work.a429_tx_scheduler
        port map (
            clk            => clk,
            rst_n          => rst_n,
            enable         => sched_enable,
            tx_busy        => busy_i,
            initial_delay  => initial_delay,
            inter_word_gap => inter_word_gap,
            sched_count    => sched_count,
            sched_trig     => sched_trig,
            sched_active   => tx_sched_act,
            sched_done     => tx_sched_done
        );

    -- MUX 2: Gönderim tetik seçimi (Message Scheduler vs SEND_CMD); override modunda tetik kapatılır
    mux2_trig <= sched_trig when msg_sched_en = '1' else send_cmd;
    wt_start  <= mux2_trig and transmitter_en;

    -- Alt blok 3: Word Transmitter
    u_transmitter : entity work.a429_tx_transmitter
        port map (
            clk        => clk,
            rst_n      => rst_n,
            act_cfg    => act_cfg,
            start_trig => wt_start,
            word_in    => mux1_word,
            line_high  => wt_high,
            line_low   => wt_low,
            tx_busy    => busy_i,
            word_tx    => tx_word_tx
        );

    -- MUX 3: Hat çıkış seçimi (Word Transmitter vs EXT_HIGH / EXT_LOW override).
    -- Çıkış register'lıdır: seçim değişirken hatta glitch oluşmaz.
    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                tx_high <= '0';
                tx_low  <= '0';
            elsif transmitter_en = '1' then
                tx_high <= wt_high;
                tx_low  <= wt_low;
            else
                tx_high <= ext_high;
                tx_low  <= ext_low;
            end if;
        end if;
    end process;

    tx_slp  <= act_cfg.slp;
    tx_busy <= busy_i;

end architecture rtl;
