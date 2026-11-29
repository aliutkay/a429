--------------------------------------------------------------------------------
-- Dosya    : a429_sdp_ram.vhd
-- Standart : VHDL-93 / VHDL-2008
-- Blok     : Simple dual-port RAM
--
-- Görev:
--   Kanalların Word RAM'i (144 bit), Error RAM'i (128 bit) ve Bit Diagnostic
--   RAM'i (64 bit) için generic, tek clock'lu simple dual-port RAM.
--
-- Çalışma:
--   * Bir yazma portu (we, waddr, wdata) ve bağımsız bir okuma portu (raddr,
--     rdata) vardır; ikisi aynı clock'ta aynı anda çalışır. Yazma portunu
--     a429_rx_logger, okuma portunu kanalın okuma işaretçileri kullanır.
--   * Okuma senkrondur: raddr yükselen kenarda örneklenir, rdata bir sonraki
--     clock'ta geçerli olur. a429_rx_channel bu 1 clock'luk gecikmeyi
--     işaretçinin bir sonraki değerini (next_*_ptr) raddr'a vererek gizler.
--   * Şablon, tüm sentez araçlarının RAM olarak tanıdığı standart yapıdadır:
--     tek clock, senkron yazma, register'lı okuma; RAM'de ve rdata'da reset
--     yok, byte-enable yok. Araç küçük derinliklerde dağıtık RAM / LUTRAM,
--     büyüklerde blok RAM seçer; seçim G_RAM_STYLE ile zorlanabilir.
--   * mem'in başlangıç değeri yalnızca simülasyonda okunmamış adreslerin
--     'U' görünmemesi içindir; tasarımın işlevi buna dayanmaz (bazı araçlar
--     RAM başlangıç değerini desteklemez).
--
-- Gereksinimler:
--   REQ-1 : Derinlik 2^G_ADDR_W, veri genişliği G_DATA_W bit olmalıdır.
--   REQ-2 : Yazma ve okuma portları bağımsız çalışmalı, RAM tüm araçlarda
--           çıkarılabilmelidir (reset içermeyen standart SDP şablonu).
--   REQ-3 : Okuma senkron ve tam 1 clock gecikmelidir.
--   REQ-4 : Yazma yalnızca we = '1' iken waddr adresini günceller.
--   REQ-5 : G_RAM_STYLE tek bir string generic'tir ve üç aracın RAM stili
--           attribute'una aynı anda yazılır; her araç yalnızca kendi
--           attribute'unu okur, diğerlerini yok sayar:
--             ram_style    (AMD Vivado)        : "auto", "block", "distributed", "registers"
--             ramstyle     (Intel Quartus)     : "auto", "M9K", "M10K", "M20K", "MLAB", "logic"
--             syn_ramstyle (Synplify / Libero) : "lsram", "uram", "registers"
--           Varsayılan "auto": seçimi sentez aracı yapar.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity a429_sdp_ram is
    generic (
        G_ADDR_W    : positive := 8;       -- adres genişliği (derinlik = 2^G_ADDR_W)
        G_DATA_W    : positive := 32;      -- veri genişliği (bit)
        G_RAM_STYLE : string   := "auto"   -- RAM stili attribute değeri (REQ-5)
    );
    port (
        clk   : in  std_logic;                                -- IP clock'u (iki port için ortak)
        we    : in  std_logic;                                -- yazma izni
        waddr : in  std_logic_vector(G_ADDR_W - 1 downto 0);  -- yazma adresi
        wdata : in  std_logic_vector(G_DATA_W - 1 downto 0);  -- yazılacak veri
        raddr : in  std_logic_vector(G_ADDR_W - 1 downto 0);  -- okuma adresi (yükselen kenarda örneklenir)
        rdata : out std_logic_vector(G_DATA_W - 1 downto 0)   -- okunan veri (1 clock sonra geçerli)
    );
end entity a429_sdp_ram;

architecture rtl of a429_sdp_ram is
    constant C_DEPTH : positive := 2 ** G_ADDR_W;
    type t_mem is array (0 to C_DEPTH - 1) of std_logic_vector(G_DATA_W - 1 downto 0);
    signal mem : t_mem := (others => (others => '0'));

    -- RAM stili: araç başına attribute (bir araç tanımadığı attribute'u yok sayar)
    attribute ram_style    : string;
    attribute ramstyle     : string;
    attribute syn_ramstyle : string;
    attribute ram_style    of mem : signal is G_RAM_STYLE;   -- AMD Vivado
    attribute ramstyle     of mem : signal is G_RAM_STYLE;   -- Intel Quartus
    attribute syn_ramstyle of mem : signal is G_RAM_STYLE;   -- Synplify (Microchip Libero)
begin

    -- Tek clock'lu SDP şablonu: senkron yazma + register'lı (1 clock) okuma
    process (clk)
    begin
        if rising_edge(clk) then
            if we = '1' then
                mem(to_integer(unsigned(waddr))) <= wdata;
            end if;
            rdata <= mem(to_integer(unsigned(raddr)));
        end if;
    end process;

end architecture rtl;
