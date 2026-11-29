--------------------------------------------------------------------------------
-- Dosya    : a429_tx_cfg_sel.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : TX config seçici
--
-- Görev:
--   TX kanalının aktif süre ve eğim config'ini seçer: High Speed preset, Low
--   Speed preset veya Custom (TX_CUST_* register'ları). Config'in Word
--   ortasında değişmesini engeller.
--
-- Çalışma:
--   * Host'un yazdığı TX_CFG.SEL ve TX_CUST_* değerleri (shadow) doğrudan
--     vericiye gitmez; vericinin kullandığı değerler bu bloğun register'larında
--     tutulur (active).
--   * TX_CFG.APPLY geldiğinde verici boştaysa (tx_busy = '0') seçim 1 clock
--     içinde uygulanır; host bunu TX_ACT_* register'larından hemen geri
--     okuyabilir.
--   * Verici bir Word gönderirken APPLY gelirse istek, seçim ve Custom
--     değerleriyle birlikte beklemeye (pend) alınır ve tx_busy '0' olduğu ilk
--     clock'ta uygulanır. Böylece gönderilmekte olan Word'ün süreleri
--     değişmez.
--   * Word Transmitter ayrıca süreleri gönderim başında kendi içine kopyalar;
--     bu blok config'in en azından Word sınırında değişmesini garanti eder.
--
-- Gereksinimler:
--   REQ-1 : Reset (rst_n = '0', senkron; kanal soft reset'i dahil) sonrasında
--           G_PRESET_HS (act_mode = "00", SLP = '1') yüklenir ve bekleyen
--           istek temizlenir.
--   REQ-2 : cfg_apply = '1' gelmeden cfg_sel / cust_cfg değişiklikleri aktif
--           çıkışları etkilemez (shadow izolasyonu).
--   REQ-3 : cfg_apply = '1' geldiğinde tx_busy = '0' ise 1 clock içinde
--           uygulanır (AXIL Studio geri okuma doğrulamasıyla uyumlu).
--   REQ-4 : cfg_apply = '1' geldiğinde tx_busy = '1' ise seçim ve Custom
--           değerler beklemeye (pend) alınır; gönderim bitip tx_busy = '0'
--           olduğu ilk clock'ta otomatik uygulanır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.a429_pkg.all;
use work.a429_presets_pkg.all;

entity a429_tx_cfg_sel is
    generic (
        -- HS / LS preset değerleri (clk). Varsayılan 50 MHz; arinc429_ip
        -- (gen_axil_spec.py) sistem saatine göre hesaplanmış değerleri verir.
        G_PRESET_HS : t_tx_cfg := C_TX_PRESET_HS;   -- High Speed preset (TX_CFG.SEL = "00")
        G_PRESET_LS : t_tx_cfg := C_TX_PRESET_LS    -- Low Speed preset (TX_CFG.SEL = "01")
    );
    port (
        clk       : in  std_logic;                     -- IP clock'u
        rst_n     : in  std_logic;                     -- senkron reset, aktif-düşük (kanal reseti)
        tx_busy   : in  std_logic;                     -- Word Transmitter meşgul
        cfg_sel   : in  std_logic_vector(1 downto 0);  -- TX_CFG.SEL: "00" HS, "01" LS, "10" Custom
        cfg_apply : in  std_logic;                     -- TX_CFG.APPLY darbesi
        cust_cfg  : in  t_tx_cfg;                      -- TX_CUST_* register'ları (shadow)
        act_cfg   : out t_tx_cfg;                      -- aktif config (Word Transmitter, TX_ACT_*)
        act_mode  : out std_logic_vector(1 downto 0)   -- aktif mod (TX_STATUS.ACT_CFG)
    );
end entity a429_tx_cfg_sel;

architecture rtl of a429_tx_cfg_sel is
    signal r_cfg     : t_tx_cfg;                       -- aktif config register'ı
    signal r_mode    : std_logic_vector(1 downto 0);   -- aktif mod register'ı
    signal pend      : std_logic;                      -- meşgulken gelmiş, bekleyen APPLY isteği
    signal pend_sel  : std_logic_vector(1 downto 0);   -- bekleyen isteğin seçimi
    signal pend_cust : t_tx_cfg;                       -- bekleyen isteğin Custom değerleri
begin

    process (clk)
        -- Seçime göre aktif config'i ve modu yükle
        procedure load_cfg(sel : std_logic_vector(1 downto 0); c : t_tx_cfg) is
        begin
            case sel is
                when C_CFG_LS =>
                    r_cfg  <= G_PRESET_LS;
                    r_mode <= C_CFG_LS;
                when C_CFG_CUSTOM =>
                    r_cfg  <= c;
                    r_mode <= C_CFG_CUSTOM;
                when others =>
                    r_cfg  <= G_PRESET_HS;
                    r_mode <= C_CFG_HS;
            end case;
        end procedure;
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                r_cfg     <= G_PRESET_HS;
                r_mode    <= C_CFG_HS;
                pend      <= '0';
                pend_sel  <= C_CFG_HS;
                pend_cust <= C_TX_CFG_ZERO;
            elsif cfg_apply = '1' then
                if tx_busy = '0' then
                    -- Verici boşta: hemen uygula
                    load_cfg(cfg_sel, cust_cfg);
                    pend <= '0';
                else
                    -- Verici meşgul: isteği beklet
                    pend      <= '1';
                    pend_sel  <= cfg_sel;
                    pend_cust <= cust_cfg;
                end if;
            elsif pend = '1' and tx_busy = '0' then
                -- Gönderim bitti: bekleyen isteği uygula
                load_cfg(pend_sel, pend_cust);
                pend <= '0';
            end if;
        end if;
    end process;

    act_cfg  <= r_cfg;
    act_mode <= r_mode;

end architecture rtl;
