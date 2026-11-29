--------------------------------------------------------------------------------
-- Dosya    : a429_timestamp.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Zaman damgası (timestamp)
--
-- Görev:
--   Tüm RX ve TX BIT logger'ları ile Word Checker için ortak 64-bit zaman
--   damgası sayacını (clk cinsinden) üretir ve 32-bit bus üzerinden atomik
--   64-bit okuma sağlar.
--
-- Çalışma:
--   * cnt, TS_CTRL.ENABLE = '1' iken her clock'ta 1 artan 64-bit sayaçtır;
--     değeri ts_now ile her clock canlı olarak tüm kanallara dağıtılır.
--     50 MHz'de 64-bit sayaç pratikte taşmaz (~11 700 yıl).
--   * 32-bit bus 64-bit değeri iki okumada alır. Okumalar arasında alt 32 bit
--     taşarsa üst yarı değişeceği için iki ayrı okuma tutarsız olabilir. Bunu
--     önlemek için host önce TS_LSB'yi okur; AXI slave bu okumadan 1 clock
--     sonra ts_lsb_rd darbesi verir. msb_d1, cnt'nin üst yarısını 1 clock
--     geciktirerek tuttuğu için darbe anında msb_d1, TS_LSB'nin okunduğu
--     clock'taki üst yarıya eşittir; bu değer msb_latch'e alınır ve TS_MSB
--     okumasıyla döner. Böylece LSB ve MSB aynı ana aittir.
--   * Reset senkrondur: rst_n (donanım reseti veya SOFT_RESET.RST_ALL) ya da
--     TS_CTRL.CLEAR sayacı ve latch'leri sıfırlar.
--
-- Gereksinimler:
--   REQ-1 : ts_en = '1' iken her yükselen clock kenarında sayaç 1 artar;
--           ts_en = '0' iken değerini korur.
--   REQ-2 : ts_clr = '1' veya rst_n = '0' iken sayaç, msb_d1 ve msb_latch
--           sıfırlanır.
--   REQ-3 : TS_LSB okumasından 1 clock sonra gelen ts_lsb_rd darbesinde
--           msb_latch, TS_LSB'nin okunduğu clock'taki MSB değerini almalıdır
--           (32-bit LSB -> MSB taşma sınırında da tutarlı).
--   REQ-4 : ts_now(63 downto 0) her clock tüm logger'lara canlı olarak gider.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity a429_timestamp is
    port (
        clk       : in  std_logic;                       -- IP clock'u
        rst_n     : in  std_logic;                       -- senkron reset, aktif-düşük (donanım reseti + RST_ALL)
        ts_en     : in  std_logic;                       -- TS_CTRL.ENABLE: sayaç sayar
        ts_clr    : in  std_logic;                       -- TS_CTRL.CLEAR darbesi: sayacı sıfırla
        ts_lsb_rd : in  std_logic;                       -- TS_LSB okundu darbesi (okumadan 1 clock sonra '1')
        ts_now    : out std_logic_vector(63 downto 0);   -- canlı 64-bit zaman damgası (tüm logger'lara)
        ts_lsb    : out std_logic_vector(31 downto 0);   -- TS_LSB register'ı: sayacın alt 32 biti
        ts_msb    : out std_logic_vector(31 downto 0)    -- TS_MSB register'ı: TS_LSB okunduğu andaki üst 32 bit
    );
end entity a429_timestamp;

architecture rtl of a429_timestamp is
    signal cnt       : unsigned(63 downto 0);            -- serbest çalışan 64-bit sayaç
    signal msb_d1    : std_logic_vector(31 downto 0);    -- cnt(63:32)'nin 1 clock gecikmeli kopyası
    signal msb_latch : std_logic_vector(31 downto 0);    -- TS_MSB'nin döndüğü latch'lenmiş üst yarı
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' or ts_clr = '1' then
                cnt       <= (others => '0');
                msb_d1    <= (others => '0');
                msb_latch <= (others => '0');
            else
                -- Üst yarıyı 1 clock geciktir: ts_lsb_rd, TS_LSB okumasından
                -- 1 clock sonra geldiği için msb_d1 o anki üst yarıyı verir.
                msb_d1 <= std_logic_vector(cnt(63 downto 32));
                if ts_lsb_rd = '1' then
                    msb_latch <= msb_d1;
                end if;
                if ts_en = '1' then
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;

    ts_now <= std_logic_vector(cnt);
    ts_lsb <= std_logic_vector(cnt(31 downto 0));
    ts_msb <= msb_latch;

end architecture rtl;
