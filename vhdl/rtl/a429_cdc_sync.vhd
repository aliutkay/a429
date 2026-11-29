--------------------------------------------------------------------------------
-- Dosya    : a429_cdc_sync.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Giriş senkronizörü (CDC)
--
-- Görev:
--   ARINC 429 alıcı entegresinin asenkron çıkışlarını (ROUTA / ROUTB),
--   metastabiliteye karşı koruyarak IP clock domain'ine alır.
--
-- Çalışma:
--   * Her bit için G_STAGES kademeli bağımsız bir FF zinciri kurulur. İlk
--     kademe asenkron girişi örnekler ve metastabil olabilir; sonraki
--     kademeler her biri bir clock periyodu çözülme süresi ekleyerek
--     metastabilitenin çıkışa ulaşma olasılığını (MTBF) üstel olarak düşürür.
--   * Bitler ayrı ayrı senkronlanır. ROUTA ve ROUTB aynı anda değişirse bir
--     clock boyunca ara bir durum ("11" veya "00") çıkabilir; bu tek clock'luk
--     durum sonraki a429_glitch_filter tarafından bastırılır.
--   * Gecikme sabittir: her kenar tam G_STAGES clock geç görünür. Tüm kenarlar
--     aynı miktarda geciktiği için pulse / null / gap süreleri korunur.
--   * Reset senkrondur: kanal reseti aktifken her clock'ta tüm kademeler
--     G_RST_VALUE'ya ("00" = ARINC NULL) çekilir; böylece reset sonrası
--     decoder hattı boşta görür.
--
-- Gereksinimler:
--   REQ-1 : G_STAGES >= 2 olmalıdır (derleme / simülasyon anında assert ile
--           kontrol edilir). Varsayılan 4 kademe yüksek MTBF sağlar.
--   REQ-2 : Her bit bağımsız G_STAGES kademeli zincirden geçer; yayılım
--           gecikmesi tam G_STAGES clock'tur.
--   REQ-3 : rst_n = '0' (senkron kanal reseti) iken her clock'ta tüm kademeler
--           G_RST_VALUE değerine çekilir.
--   REQ-4 : sync_ff üzerine Vivado (ASYNC_REG), Quartus (altera_attribute
--           SYNCHRONIZER_IDENTIFICATION, preserve) ve Synplify / Libero
--           (syn_preserve) senkronizör attribute'ları birlikte uygulanır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity a429_cdc_sync is
    generic (
        G_STAGES    : positive  := 4;      -- FF kademe sayısı (en az 2)
        G_WIDTH     : positive  := 2;      -- senkronlanacak bit sayısı
        G_RST_VALUE : std_logic := '0'     -- reset sırasında tüm kademelerin değeri (ARINC NULL = '0')
    );
    port (
        clk      : in  std_logic;                                -- IP clock'u
        rst_n    : in  std_logic;                                -- senkron reset, aktif-düşük (kanal reseti)
        async_in : in  std_logic_vector(G_WIDTH - 1 downto 0);  -- asenkron giriş (alıcı ROUTA / ROUTB)
        sync_out : out std_logic_vector(G_WIDTH - 1 downto 0)   -- IP clock'una senkronlanmış çıkış
    );
end entity a429_cdc_sync;

architecture rtl of a429_cdc_sync is

    -- sync_ff(0) ilk (metastabil olabilen) kademe, sync_ff(G_STAGES-1) çıkış kademesi
    type t_sync_chain is array (0 to G_STAGES - 1) of std_logic_vector(G_WIDTH - 1 downto 0);
    signal sync_ff : t_sync_chain;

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

    assert G_STAGES >= 2
        report "a429_cdc_sync: G_STAGES en az 2 olmalı" severity failure;

    -- Kaydırmalı senkronizör zinciri. Reset senkrondur (rst_n kanal reseti,
    -- zaten IP clock'una senkron): reset süresince çıkış G_RST_VALUE'da kalır.
    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                sync_ff <= (others => (others => G_RST_VALUE));
            else
                sync_ff(0) <= async_in;                  -- asenkron girişin örneklendiği tek nokta
                for i in 1 to G_STAGES - 1 loop
                    sync_ff(i) <= sync_ff(i - 1);        -- her kademe bir clock çözülme süresi ekler
                end loop;
            end if;
        end if;
    end process;

    sync_out <= sync_ff(G_STAGES - 1);

end architecture rtl;
