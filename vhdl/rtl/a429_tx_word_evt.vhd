--------------------------------------------------------------------------------
-- Dosya    : a429_tx_word_evt.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : TX Word olay üreteci
--
-- Görev:
--   TX vericisinin tx_busy sinyalinin kenarlarından 1 clock'luk tx_word_start
--   ve tx_word_done olay darbeleri üretir.
--
-- Çalışma:
--   * busy_d1, tx_busy'nin 1 clock gecikmeli kopyasıdır. tx_busy = '1' ve
--     busy_d1 = '0' ise yükselen kenar (Word başladı), tx_busy = '0' ve
--     busy_d1 = '1' ise düşen kenar (Word ve gap bitti) vardır.
--   * Çıkışlar kombinasyoneldir: kenarın görüldüğü clock'ta '1' olurlar.
--     tx_busy register'lı bir sinyal olduğu için çıkışlar glitch'sizdir.
--   * tx_word_start, TX_WORD_CNT sayacını artırır ve TX BIT Word Checker'ın
--     beklenen Word FIFO'suna yazmasını tetikler.
--
-- Gereksinimler:
--   REQ-1 : tx_busy '0' -> '1' geçişinde tam 1 clock tx_word_start = '1' olur.
--   REQ-2 : tx_busy '1' -> '0' geçişinde tam 1 clock tx_word_done = '1' olur.
--   REQ-3 : rst_n = '0' (senkron; kanal soft reset'i dahil) iken busy_d1
--           sıfırlanır.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity a429_tx_word_evt is
    port (
        clk           : in  std_logic;   -- IP clock'u
        rst_n         : in  std_logic;   -- senkron reset, aktif-düşük (kanal reseti)
        tx_busy       : in  std_logic;   -- Word Transmitter meşgul (32 bit + gap)
        tx_word_start : out std_logic;   -- Word gönderimi başladı (1 clock)
        tx_word_done  : out std_logic    -- Word gönderimi ve gap'i bitti (1 clock)
    );
end entity a429_tx_word_evt;

architecture rtl of a429_tx_word_evt is
    signal busy_d1 : std_logic;          -- tx_busy'nin 1 clock gecikmeli kopyası
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                busy_d1 <= '0';
            else
                busy_d1 <= tx_busy;
            end if;
        end if;
    end process;

    -- Kenar algılama
    tx_word_start <= tx_busy and (not busy_d1);
    tx_word_done  <= (not tx_busy) and busy_d1;

end architecture rtl;
