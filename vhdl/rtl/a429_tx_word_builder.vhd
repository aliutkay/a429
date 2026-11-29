--------------------------------------------------------------------------------
-- Dosya    : a429_tx_word_builder.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : TX Word Builder
--
-- Görev:
--   ARINC 429 alanlarından (Label, SDI, Data, SSM) ve seçilen parity tipinden
--   (Odd / Even) 32-bitlik Word'ü kombinasyonel olarak oluşturur. a429_tx_core
--   içindeki MUX 1'in (BUILDER_EN = '1') kaynağıdır.
--
-- Çalışma:
--   * Alanlar ARINC 429 Word düzeninde yan yana konur (31 bit):
--     [30:29] SSM, [28:10] Data, [9:8] SDI, [7:0] Label.
--   * 31 bitin XOR'u '1' sayısının tek mi çift mi olduğunu verir. Odd
--     parity'de parity biti bu XOR'un tersi, Even parity'de kendisidir; böylece
--     32 bitlik Word'deki toplam '1' sayısı istenen paritede olur.
--   * Blok tamamen kombinasyoneldir. Word Transmitter gönderime başladığı
--     clock'ta Word'ü kendi içine alır (latch); gönderim sırasında alanlar
--     değişse bile hattaki Word bozulmaz.
--
-- Gereksinimler:
--   REQ-1 : Çıkış Word yerleşimi vhdl/doc/DESIGN.md ve a429_rx_decoder ile
--           birebir uyumlu olmalıdır:
--             word_out[7:0]   = Label (bit 7 = Label MSB, hatta ilk çıkan bit)
--             word_out[9:8]   = SDI
--             word_out[28:10] = Data (19 bit)
--             word_out[30:29] = SSM
--             word_out[31]    = parity biti
--   REQ-2 : parity_type = '1' (Odd) iken 32 bitteki toplam '1' sayısı tek,
--           parity_type = '0' (Even) iken çift olmalıdır.
--   REQ-3 : Tamamen kombinasyoneldir (0 clock gecikme); Word Transmitter
--           gönderim başında çıkışı yakalar.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity a429_tx_word_builder is
    port (
        label_val   : in  std_logic_vector(7 downto 0);    -- Label (sekizli 000-377)
        sdi         : in  std_logic_vector(1 downto 0);    -- Source / Destination Identifier
        data        : in  std_logic_vector(18 downto 0);   -- Data alanı (19 bit)
        ssm         : in  std_logic_vector(1 downto 0);    -- Sign / Status Matrix
        parity_type : in  std_logic;                       -- '1': Odd parity, '0': Even parity
        word_out    : out std_logic_vector(31 downto 0)    -- oluşturulan 32-bit Word
    );
end entity a429_tx_word_builder;

architecture rtl of a429_tx_word_builder is
begin

    process (label_val, sdi, data, ssm, parity_type)
        variable w31     : std_logic_vector(30 downto 0);  -- parity hariç 31 bit
        variable xor_all : std_logic;                      -- 31 bitin XOR'u ('1' sayısının paritesi)
        variable par_bit : std_logic;                      -- hesaplanan parity biti
    begin
        w31     := ssm & data & sdi & label_val;
        xor_all := '0';
        for i in 0 to 30 loop
            xor_all := xor_all xor w31(i);
        end loop;

        if parity_type = '1' then
            par_bit := not xor_all;   -- Odd: toplam '1' sayısı tek
        else
            par_bit := xor_all;       -- Even: toplam '1' sayısı çift
        end if;

        word_out <= par_bit & w31;
    end process;

end architecture rtl;
