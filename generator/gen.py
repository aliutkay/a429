"""AXIL Studio HDL generator of the ARINC 429 IP ("scope": "ip": one configuration for the IP).

The settings are those of vhdl/scripts/gen_axil_spec.py. The result is the IP's register map for
these settings (regspec) and the VHDL top arinc429_ip.vhd with the configuration built in (files);
AXIL Studio makes the AXI4-Lite slave (arinc429_axil.v / arinc429_axil_pk.v) from the register map.
The other files of vhdl/rtl do not change.
"""
import importlib.util
import os
import re
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, REPO)

import axil_gen  # noqa: E402  (generators/sdk of AXIL Studio)
from axil_gen import Field, Result, run  # noqa: E402
from a429 import ipmap, presets  # noqa: E402

_spec = importlib.util.spec_from_file_location("gen_axil_spec", os.path.join(REPO, "vhdl", "scripts", "gen_axil_spec.py"))
gas = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gas)

MODULE = "arinc429_axil"        # the slave module (AXIL Studio sends the project's own name)
TOP_FILE = "arinc429_ip.vhd"


def _pow2(lo, hi):
    out, n = [], lo
    while n <= hi:
        out.append((n, str(n)))
        n *= 2
    return out


FIELDS = [
    Field("clock_mhz", {"en": "System clock (S_AXI_ACLK)", "tr": "Sistem saati (S_AXI_ACLK)"}, "float", 50.0,
          unit="MHz", min=1, max=1000,
          help={"en": "HS / LS presets are computed for this clock", "tr": "HS / LS preset'leri bu saate göre hesaplanır"}),
    Field("num_rx", {"en": "RX channels", "tr": "RX kanal sayısı"}, "int", 1, min=0, max=ipmap.MAX_RX),
    Field("tx", {"en": "TX channel", "tr": "TX kanalı"}, "bool", True),
    Field("txbit", {"en": "TX BIT channel (listens to the TX line)", "tr": "TX BIT kanalı (TX hattını dinler)"}, "bool",
          True, enabled=lambda s: s["tx"]),
    Field("word_depth", {"en": "Word RAM depth (per channel)", "tr": "Word RAM derinliği (kanal başına)"}, "choice", 256,
          choices=_pow2(2, 65536), unit="word"),
    Field("err_depth", {"en": "Error RAM depth (per channel)", "tr": "Error RAM derinliği (kanal başına)"}, "choice", 256,
          choices=_pow2(2, 65536), unit="entry"),
    Field("bitdiag", {"en": "Bit Diagnostic RAM", "tr": "Bit Diagnostic RAM"}, "bool", True),
    Field("bitdiag_words", {"en": "Bit Diagnostic words", "tr": "Bit Diagnostic Word sayısı"}, "choice", 8,
          choices=_pow2(2, 256), unit="word", enabled=lambda s: s["bitdiag"]),
    Field("ram_style", {"en": "RAM style", "tr": "RAM stili"}, "text", "auto",
          help={"en": "auto, block, distributed (Vivado), M10K, MLAB, logic (Quartus), lsram, uram, registers (Libero)",
                "tr": "auto, block, distributed (Vivado), M10K, MLAB, logic (Quartus), lsram, uram, registers (Libero)"}),
    Field("packed", {"en": "Top ports", "tr": "Top portları"}, "choice", True,
          choices=[(True, {"en": "packed AXI (SLAVE_AXI_REQ / RSP, HDL Designer)",
                           "tr": "paketli AXI (SLAVE_AXI_REQ / RSP, HDL Designer)"}),
                   (False, {"en": "plain S_AXI_* ports", "tr": "düz S_AXI_* portları"})]),
]


def _log2(n):
    return n.bit_length() - 1


def config(s):
    """Settings -> the configuration of gen_axil_spec.py (build_regspec / build_top_vhd)."""
    return dict(num_rx=s["num_rx"], has_tx=s["tx"], has_txbit=s["tx"] and s["txbit"], has_bitdiag=s["bitdiag"],
                clk_hz=round(s["clock_mhz"] * 1e6), wdepth_log2=_log2(s["word_depth"]),
                edepth_log2=_log2(s["err_depth"]), bitdiag_log2=_log2(s["bitdiag_words"]))


def module():
    m = str(axil_gen.REQUEST.get("module") or MODULE)
    return m if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", m) else MODULE


def compute(s):
    r = Result()
    cfg = config(s)
    mod = module()
    if not re.fullmatch(r"[A-Za-z0-9_]+", s["ram_style"] or ""):
        r.errors.append({"en": "RAM style: only letters, digits and '_'", "tr": "RAM stili: yalnızca harf, rakam ve '_'"})
        return r
    try:
        hw = presets.hw_presets(cfg["clk_hz"])
        spec = ipmap.build_regspec(module=mod, packed=s["packed"], **cfg)
    except ValueError as exc:
        r.errors.append(str(exc))
        return r
    r.regspec = spec
    r.files = {TOP_FILE: gas.build_top_vhd(module=mod, packed=s["packed"], ram_style=s["ram_style"], **cfg)}
    span = max(int(x["offset"], 0) for x in spec["registers"]) + 4
    if s["num_rx"] == 0 and not s["tx"]:
        r.warnings.append({"en": "no RX and no TX channel", "tr": "ne RX ne TX kanalı var"})
    mark = lambda v: "✓" if v else "✗"  # noqa: E731
    r.summary = (f"{cfg['num_rx']} RX, TX {mark(cfg['has_tx'])}, TX BIT {mark(cfg['has_txbit'])}, "
                 f"{s['clock_mhz']:g} MHz, Word {s['word_depth']} / Error {s['err_depth']}")
    hs, ls = hw["rx_hs"], hw["rx_ls"]
    r.info = [
        ({"en": "Clock", "tr": "Saat"}, f"{s['clock_mhz']:g} MHz"),
        ({"en": "RX channels", "tr": "RX kanalı"}, str(cfg["num_rx"])),
        ({"en": "TX / TX BIT", "tr": "TX / TX BIT"}, f"{mark(cfg['has_tx'])} / {mark(cfg['has_txbit'])}"),
        ({"en": "Word / Error RAM", "tr": "Word / Error RAM"}, f"{s['word_depth']} / {s['err_depth']}"),
        ({"en": "Registers", "tr": "Register sayısı"}, str(len(spec["registers"]))),
        ({"en": "Register span", "tr": "Register alanı"}, f"0x{span:X}"),
        ({"en": "RX HS bit (clocks, min–max)", "tr": "RX HS bit (çevrim, min–max)"}, f"{hs['min_bit']}–{hs['max_bit']}"),
        ({"en": "RX LS bit (clocks, min–max)", "tr": "RX LS bit (çevrim, min–max)"}, f"{ls['min_bit']}–{ls['max_bit']}"),
        ({"en": "Bit Diagnostic", "tr": "Bit Diagnostic"},
         f"{s['bitdiag_words']} word" if s["bitdiag"] else "✗"),
        ({"en": "RAM style", "tr": "RAM stili"}, s["ram_style"]),
        ({"en": "VHDL top", "tr": "VHDL top"}, f"{TOP_FILE} ({'packed' if s['packed'] else 'S_AXI'})"),
    ]
    return r


if __name__ == "__main__":
    raise SystemExit(run({"en": "ARINC 429 IP generator", "tr": "ARINC 429 IP üreteci"}, FIELDS, compute))
