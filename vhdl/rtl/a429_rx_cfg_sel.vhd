--------------------------------------------------------------------------------
-- Dosya    : a429_rx_cfg_sel.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : RX config seçici
--
-- Görev:
--   Bir RX veya TX BIT kanalının aktif zamanlama / gürültü / parity config'ini
--   seçer: High Speed preset, Low Speed preset veya Custom (CUST_* register'ları).
--
-- Çalışma:
--   * Host'un yazdığı CFG.SEL ve CUST_* değerleri doğrudan kanala gitmez
--     (shadow). Kanalın kullandığı değerler bu bloğun register'larında tutulur
--     (active). Host tüm alanları yazıp CFG.APPLY darbesi verdiğinde seçili
--     kaynak 1 clock içinde aktif config'e kopyalanır.
--   * Böylece birden fazla register tek tek yazılırken kanal yarı eski /
--     yarı yeni bir config ile çalışmaz.
--   * Kopyalama anında yapılır ama Word'ü bozmaz: decoder aktif config'i
--     yalnızca Word almıyorken (ST_IDLE / ST_ERR_RECOVERY) kendi içine alır.
--     Glitch filtresi boyu ise anında etkilidir.
--   * Aktif değerler ACT_* register'larından, aktif mod STATUS.ACT_CFG'den
--     geri okunur.
--
-- Gereksinimler:
--   REQ-1 : Reset (rst_n = '0', senkron; kanal soft reset'i dahil) sonrasında
--           G_PRESET_HS yüklenir (act_mode = "00").
--   REQ-2 : cfg_sel veya cust_cfg değişse bile cfg_apply = '1' gelmeden act_cfg
--           ve act_mode DEĞİŞMEMELİDİR (shadow izolasyonu).
--   REQ-3 : cfg_apply = '1' geldiğinde 1 clock içinde seçili preset ("00" HS,
--           "01" LS) veya cust_cfg ("10" Custom) act_cfg'ye ve act_mode'a
--           aktarılır; geçersiz "11" seçimi HS kabul edilir.
--   REQ-4 : Decoder iç kopyasını yalnızca ST_IDLE / ST_ERR_RECOVERY'de
--           güncellediği için anlık aktivasyon Word ortasında bozulmaya yol
--           açmaz.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.a429_pkg.all;
use work.a429_presets_pkg.all;

entity a429_rx_cfg_sel is
    generic (
        -- HS / LS preset değerleri (clk). Varsayılan 50 MHz; arinc429_ip
        -- (gen_axil_spec.py) sistem saatine göre hesaplanmış değerleri verir.
        G_PRESET_HS : t_rx_cfg := C_RX_PRESET_HS;   -- High Speed preset (CFG.SEL = "00")
        G_PRESET_LS : t_rx_cfg := C_RX_PRESET_LS    -- Low Speed preset (CFG.SEL = "01")
    );
    port (
        clk       : in  std_logic;                     -- IP clock'u
        rst_n     : in  std_logic;                     -- senkron reset, aktif-düşük (kanal reseti)
        cfg_sel   : in  std_logic_vector(1 downto 0);  -- CFG.SEL: "00" HS, "01" LS, "10" Custom
        cfg_apply : in  std_logic;                     -- CFG.APPLY darbesi: seçimi uygula
        cust_cfg  : in  t_rx_cfg;                      -- CUST_* register'ları (shadow)
        act_cfg   : out t_rx_cfg;                      -- aktif config (decoder, filtre, ACT_*)
        act_mode  : out std_logic_vector(1 downto 0)   -- aktif mod (STATUS.ACT_CFG)
    );
end entity a429_rx_cfg_sel;

architecture rtl of a429_rx_cfg_sel is
    signal r_cfg  : t_rx_cfg;                          -- aktif config register'ı
    signal r_mode : std_logic_vector(1 downto 0);      -- aktif mod register'ı
begin

    -- Shadow -> active kopyalama: yalnızca CFG.APPLY darbesinde
    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                r_cfg  <= G_PRESET_HS;
                r_mode <= C_CFG_HS;
            elsif cfg_apply = '1' then
                case cfg_sel is
                    when C_CFG_LS =>
                        r_cfg  <= G_PRESET_LS;
                        r_mode <= C_CFG_LS;
                    when C_CFG_CUSTOM =>
                        r_cfg  <= cust_cfg;
                        r_mode <= C_CFG_CUSTOM;
                    when others =>
                        r_cfg  <= G_PRESET_HS;
                        r_mode <= C_CFG_HS;
                end case;
            end if;
        end if;
    end process;

    act_cfg  <= r_cfg;
    act_mode <= r_mode;

end architecture rtl;
