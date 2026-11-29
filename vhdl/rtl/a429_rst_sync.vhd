--------------------------------------------------------------------------------
-- Dosya    : a429_rst_sync.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Reset senkronizörü
--
-- Görev:
--   Dış aktif-düşük reset'i (rst_n) IP clock domain'ine güvenli şekilde alır:
--   reset asenkron olarak assert edilir, senkron olarak deassert edilir.
--
-- Çalışma:
--   * İki FF'lik bir zincir kullanılır. rst_n = '0' olduğu anda iki FF de
--     clock beklemeden '0'a çekilir; çıkış rst_n_sync hemen '0' olur
--     (asenkron assert). Bu sayede clock çalışmasa bile reset anında etkili
--     olur; arinc429_core bu çıkışla TX hat pinlerini '00'a maskeler.
--   * rst_n '1'e bırakıldığında zincirin girişine sabit '1' girer ve her clock
--     kenarında bir kademe ilerler. Çıkış ancak 2. yükselen kenarda '1' olur
--     (senkron deassert). İlk FF metastabil olabilir; ikinci FF ona bir tam
--     clock periyodu çözülme süresi tanır.
--   * Tasarımda asenkron reset kullanan tek blok budur. Diğer tüm bloklar
--     buradan türetilen reset'i senkron olarak kullanır (DESIGN.md §6).
--
-- Gereksinimler:
--   REQ-1 : rst_n = '0' olduğunda clock beklenmeden rst_n_sync '0' olmalıdır
--           (asenkron assert).
--   REQ-2 : rst_n = '1' bırakıldığında rst_n_sync en az 2 clock kenarı '0'
--           kalmalı, 2. yükselen kenarda '1' olmalıdır (senkron deassert).
--   REQ-3 : FF zinciri Vivado (ASYNC_REG), Quartus (altera_attribute
--           SYNCHRONIZER_IDENTIFICATION, preserve) ve Synplify / Libero
--           (syn_preserve) senkronizör attribute'larına sahip olmalıdır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity a429_rst_sync is
    port (
        clk        : in  std_logic;   -- IP clock'u
        rst_n      : in  std_logic;   -- dış reset, aktif-düşük, asenkron olabilir
        rst_n_sync : out std_logic    -- senkronize reset: asenkron assert, senkron deassert
    );
end entity a429_rst_sync;

architecture rtl of a429_rst_sync is
    -- sync_ff(0): metastabil olabilecek ilk kademe, sync_ff(1): kararlı çıkış kademesi
    signal sync_ff : std_logic_vector(1 downto 0);

    -- Senkronizör FF'leri için araç başına attribute'lar (bir araç tanımadığı
    -- attribute'u uyarı vermeden yok sayar):
    --   ASYNC_REG        (AMD Vivado)        : FF'leri yan yana yerleştir, SRL'e dönüştürme, MTBF analizi yap
    --   altera_attribute (Intel Quartus)     : zinciri senkronizör olarak tanı (metastabilite raporu)
    --   preserve         (Intel Quartus)     : FF'leri birleştirme veya silme
    --   syn_preserve     (Synplify / Libero) : FF'leri birleştirme veya silme
    attribute ASYNC_REG        : string;
    attribute altera_attribute : string;
    attribute preserve         : boolean;
    attribute syn_preserve     : boolean;
    attribute ASYNC_REG        of sync_ff : signal is "TRUE";
    attribute altera_attribute of sync_ff : signal is "-name SYNCHRONIZER_IDENTIFICATION FORCED";
    attribute preserve         of sync_ff : signal is true;
    attribute syn_preserve     of sync_ff : signal is true;
begin

    -- Asenkron assert / senkron deassert zinciri: reset aktifken iki kademe de
    -- '0'; reset bırakılınca her clock'ta '1' bir kademe sola kayar.
    process (clk, rst_n)
    begin
        if rst_n = '0' then
            sync_ff <= (others => '0');
        elsif rising_edge(clk) then
            sync_ff <= sync_ff(0) & '1';
        end if;
    end process;

    rst_n_sync <= sync_ff(1);

end architecture rtl;
