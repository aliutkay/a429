--------------------------------------------------------------------------------
-- Dosya    : a429_tx_channel.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : TX kanalı
--
-- Görev:
--   TX kanalının üst sarmalayıcısı: a429_tx_cfg_sel + a429_tx_core (3 alt blok
--   + 3 MUX) + a429_tx_word_evt + 32-bit TX_WORD_CNT sayacı.
--
-- Çalışma:
--   * Kanal reseti: rst_n (core'dan gelen senkron donanım reseti) ve soft_rst
--     (SOFT_RESET.TX / RST_ALL) tek bir register'da ch_rst_n olarak birleşir;
--     tüm alt bloklar yalnızca ch_rst_n'i görür.
--   * tx_cfg_sel aktif süreleri ve SLP'yi seçer; tx_core Word'ü oluşturur,
--     gönderimi tetikler ve hattı sürer; tx_word_evt tx_busy kenarlarından
--     Word olaylarını üretir.
--   * TX_WORD_CNT her tx_word_start'ta (Word gönderimi başlarken) artar.
--     Scheduler testlerinde gönderilen Word sayısı bu sayaçtaki farktan ölçülür.
--   * tx_word_start ve tx_word_tx TX BIT kanalının Word Checker'ına gider.
--
-- Gereksinimler:
--   REQ-1 : Aktif TX config'i (ACT_PULSE/NULL/GAP/SLP ve TX_STATUS.ACT_CFG)
--           a429_tx_cfg_sel üzerinden yönetir ve AXIL arayüzüne sunar.
--   REQ-2 : Gönderilen her gerçek Word için tx_word_start darbesiyle
--           TX_WORD_CNT +1 artar (Scheduler Δ TX_WORD_CNT ölçümü ile uyumlu).
--   REQ-3 : tx_word_start, tx_word_done ve tx_word_tx sinyallerini TX BIT
--           Word Checker bloğuna iletir.
--   REQ-4 : soft_rst = '1' veya rst_n = '0' iken (bir clock sonra) tüm alt
--           bloklar ve TX_WORD_CNT sıfırlanır, config High Speed preset'e döner.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.a429_pkg.all;
use work.a429_presets_pkg.all;

entity a429_tx_channel is
    generic (
        G_PRESET_HS : t_tx_cfg := C_TX_PRESET_HS;   -- High Speed preset (clk)
        G_PRESET_LS : t_tx_cfg := C_TX_PRESET_LS    -- Low Speed preset (clk)
    );
    port (
        clk           : in  std_logic;                      -- IP clock'u
        rst_n         : in  std_logic;                      -- senkron donanım reseti, aktif-düşük (core'dan)
        soft_rst      : in  std_logic;                      -- kanal yumuşak reseti (SOFT_RESET.TX / RST_ALL)

        -- AXI4-Lite register arayüzü
        reg_in        : in  t_tx_reg_in;                    -- TX kontrol / Word / zamanlama / config register'ları
        reg_out       : out t_tx_reg_out;                   -- TX durum / aktif config / sayaç register'ları

        -- Fiziksel çıkışlar (line driver TX1IN, TX0IN, SLP)
        tx_high       : out std_logic;                      -- line driver TX1IN
        tx_low        : out std_logic;                      -- line driver TX0IN
        tx_slp        : out std_logic;                      -- line driver eğim pini

        -- TX BIT Checker olayları
        tx_word_start : out std_logic;                      -- Word gönderimi başladı (1 clock)
        tx_word_done  : out std_logic;                      -- Word ve gap'i bitti (1 clock)
        tx_word_tx    : out std_logic_vector(31 downto 0)   -- gönderilen Word
    );
end entity a429_tx_channel;

architecture rtl of a429_tx_channel is
    signal ch_rst_n      : std_logic;                       -- rst_n AND NOT soft_rst (register'lı kanal reseti)
    signal act_cfg       : t_tx_cfg;                        -- aktif config (cfg_sel -> tx_core, TX_ACT_*)
    signal act_mode      : std_logic_vector(1 downto 0);    -- aktif mod (TX_STATUS.ACT_CFG)
    signal busy_i        : std_logic;                       -- Word Transmitter meşgul
    signal sched_act_i   : std_logic;                       -- Scheduler çalışıyor
    signal sched_done_i  : std_logic;                       -- Scheduler bitirdi
    signal word_start_i  : std_logic;                       -- Word başladı olayı
    signal word_done_i   : std_logic;                       -- Word bitti olayı
    signal word_tx_i     : std_logic_vector(31 downto 0);   -- gönderilen Word
    signal r_word_cnt    : unsigned(31 downto 0);           -- TX_WORD_CNT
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

    -- Aktif TX config seçimi (Word sınırında uygulanır)
    u_cfg : entity work.a429_tx_cfg_sel
        generic map (G_PRESET_HS => G_PRESET_HS, G_PRESET_LS => G_PRESET_LS)
        port map (
            clk       => clk,
            rst_n     => ch_rst_n,
            tx_busy   => busy_i,
            cfg_sel   => reg_in.cfg_sel,
            cfg_apply => reg_in.cfg_apply,
            cust_cfg  => reg_in.cust,
            act_cfg   => act_cfg,
            act_mode  => act_mode
        );

    -- Verici çekirdeği: Word Builder + Scheduler + Word Transmitter + 3 MUX
    u_core : entity work.a429_tx_core
        port map (
            clk            => clk,
            rst_n          => ch_rst_n,
            act_cfg        => act_cfg,
            transmitter_en => reg_in.transmitter_en,
            msg_sched_en   => reg_in.msg_sched_en,
            builder_en     => reg_in.builder_en,
            label_val      => reg_in.label_val,
            sdi            => reg_in.sdi,
            data           => reg_in.data,
            ssm            => reg_in.ssm,
            parity_type    => reg_in.parity_type,
            sched_en       => reg_in.sched_en,
            initial_delay  => reg_in.initial_delay,
            inter_word_gap => reg_in.inter_word_gap,
            sched_count    => reg_in.sched_count,
            send_cmd       => reg_in.send_cmd,
            ext_data       => reg_in.ext_data,
            ext_high       => reg_in.ext_high,
            ext_low        => reg_in.ext_low,
            tx_high        => tx_high,
            tx_low         => tx_low,
            tx_slp         => tx_slp,
            tx_busy        => busy_i,
            tx_sched_act   => sched_act_i,
            tx_sched_done  => sched_done_i,
            tx_word_tx     => word_tx_i
        );

    -- tx_busy kenarlarından Word başladı / bitti olayları
    u_evt : entity work.a429_tx_word_evt
        port map (
            clk           => clk,
            rst_n         => ch_rst_n,
            tx_busy       => busy_i,
            tx_word_start => word_start_i,
            tx_word_done  => word_done_i
        );

    -- Gönderilen Word sayacı: word_start ile anında artar (Scheduler testinde ΔTX_WORD_CNT ile uyumlu)
    process (clk)
    begin
        if rising_edge(clk) then
            if ch_rst_n = '0' then
                r_word_cnt <= (others => '0');
            elsif word_start_i = '1' then
                r_word_cnt <= r_word_cnt + 1;
            end if;
        end if;
    end process;

    tx_word_start        <= word_start_i;
    tx_word_done         <= word_done_i;
    tx_word_tx           <= word_tx_i;

    reg_out.act          <= act_cfg;
    reg_out.busy         <= busy_i;
    reg_out.sched_active <= sched_act_i;
    reg_out.sched_done   <= sched_done_i;
    reg_out.act_cfg      <= act_mode;
    reg_out.word_cnt     <= std_logic_vector(r_word_cnt);

end architecture rtl;
