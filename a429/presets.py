"""Donanım HS / LS preset değerleri (clk sayısı) — sistem saatine göre hesaplanır.

Tek kaynak: a429.model.compute (RX) ve a429.txcfg.compute_tx (TX), varsayılan ConfigInputs
(HI-8591 alıcı, HI-8597 line driver, LVCMOS33, ±50 ppm) ile. 50 MHz'de değerler
vhdl/rtl/a429_presets_pkg.vhd içindeki varsayılan sabitlerle birebir aynıdır.

Kullananlar:
  * vhdl/scripts/gen_axil_spec.py  -> arinc429_ip.vhd içine G_*_PRESET_* generic'leri olarak gömer,
  * a429/sim.py                    -> simülatörün ACT_* değerleri (donanımla aynı).
"""
from __future__ import annotations

from .model import ConfigInputs, compute
from .txcfg import compute_tx

HS_PROFILE = "High Speed (100k)"
LS_PROFILE = "Low Speed (12.5k)"
PARITY_ODD = 1

# (RX record alanı, CUST_* soneki, bit genişliği) — t_rx_cfg (a429_pkg.vhd) sırası
RX_FIELDS = [
    ("glitch_filter_size", "CUST_GLITCH_FILTER_SIZE", 16),
    ("min_pulse", "CUST_MIN_PULSE", 16),
    ("max_pulse", "CUST_MAX_PULSE", 16),
    ("min_bit", "CUST_MIN_BIT", 16),
    ("max_bit", "CUST_MAX_BIT", 16),
    ("max_pulse_err", "CUST_MAX_PULSE_ERR", 16),
    ("max_null_err", "CUST_MAX_NULL_ERR", 16),
    ("max_gap_err", "CUST_MAX_GAP_ERR", 16),
]
# (TX record alanı, TX_CUST_* register adı, bit genişliği) — t_tx_cfg sırası
TX_FIELDS = [
    ("pulse_dur", "TX_CUST_PULSE_DUR", 16),
    ("null_dur", "TX_CUST_NULL_DUR", 16),
    ("gap_dur", "TX_CUST_GAP_DUR", 32),
    ("slp", "TX_CUST_SLP", 1),
]


def _check(name: str, value: int, bits: int, clk_hz: int):
    if not 0 <= value < (1 << bits):
        raise ValueError(f"{clk_hz} Hz için preset {name} = {value} değeri {bits} bit alana sığmıyor "
                         f"(en fazla {(1 << bits) - 1}); daha düşük bir sistem saati seçin.")
    if bits > 1 and value == 0:
        raise ValueError(f"{clk_hz} Hz için preset {name} = 0 (saat çok düşük); daha yüksek bir sistem saati seçin.")


def rx_preset(clk_hz: int, profile: str) -> dict:
    """t_rx_cfg alan adı -> değer (parity_mode dahil)."""
    r = compute(ConfigInputs(clk_mhz=clk_hz / 1e6, profile=profile))
    out = {}
    for fld, suffix, bits in RX_FIELDS:
        if suffix not in r.rx_values:
            why = next((row[5] for row in r.regs if row[1].endswith(suffix) and row[5]), "hesaplanamadı")
            raise ValueError(f"{clk_hz} Hz için RX preset {fld}: {why}")
        v = int(r.rx_values[suffix])
        _check(f"RX {profile} {fld}", v, bits, clk_hz)
        out[fld] = v
    out["parity_mode"] = PARITY_ODD
    return out


def tx_preset(clk_hz: int, profile: str) -> dict:
    """t_tx_cfg alan adı -> değer."""
    t = compute_tx(ConfigInputs(clk_mhz=clk_hz / 1e6, profile=profile, tx_profile=profile))
    w = dict(t["writes"])
    out = {}
    for fld, reg, bits in TX_FIELDS:
        v = int(w[reg])
        _check(f"TX {profile} {fld}", v, bits, clk_hz)
        out[fld] = v
    return out


def hw_presets(clk_hz: int = 50_000_000) -> dict:
    """{"rx_hs", "rx_ls", "tx_hs", "tx_ls"} -> alan sözlükleri."""
    if clk_hz <= 0:
        raise ValueError("clk_hz sıfırdan büyük olmalı.")
    return {
        "rx_hs": rx_preset(clk_hz, HS_PROFILE),
        "rx_ls": rx_preset(clk_hz, LS_PROFILE),
        "tx_hs": tx_preset(clk_hz, HS_PROFILE),
        "tx_ls": tx_preset(clk_hz, LS_PROFILE),
    }
