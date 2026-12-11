"""AXIL Studio HDL generator of the ARINC 429 IP ("wrap": false: it writes each instance's HDL).

Every instance has its own settings (those of vhdl/scripts/gen_axil_spec.py), so one design can hold
ARINC 429 blocks with different channels, depths and clocks. The result is the instance's register map
(regspec, slave module <instance>_axil) and its VHDL top <instance>_ip.vhd with the configuration
built in (files); AXIL Studio makes the slave (<instance>_axil.v / _pk.v) from the register map. The
other files of vhdl/rtl are shared and do not change; vhdl/rtl/arinc429_ip.vhd (the repository's own
top) is not needed (drop).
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

MODULE = "arinc429_axil"        # the slave module (AXIL Studio sends the instance's: <instance>_axil)
REPO_TOP = "arinc429_ip.vhd"    # the repository's top: each instance has its own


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


def _ident(v, default):
    v = str(v or "")
    return v if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", v) else default


def module():
    return _ident(axil_gen.REQUEST.get("module"), MODULE)


def entity():
    """The instance's top entity: <instance>_ip (the slave <instance>_axil -> <instance>_ip)."""
    m = module()
    return (m[:-5] if m.endswith("_axil") else m) + "_ip" if m != MODULE else "arinc429_ip"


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
    top = entity()
    r.files = {f"{top}.vhd": gas.build_top_vhd(module=mod, packed=s["packed"], ram_style=s["ram_style"],
                                               entity=top, **cfg)}
    r.drop = [REPO_TOP]
    span = max(int(x["offset"], 0) for x in spec["registers"]) + 4
    if s["num_rx"] == 0 and not s["tx"]:
        r.warnings.append({"en": "no RX and no TX channel", "tr": "ne RX ne TX kanalı var"})
    mark = lambda v: "✓" if v else "✗"  # noqa: E731
    r.summary = (f"{cfg['num_rx']} RX, TX {mark(cfg['has_tx'])}, TX BIT {mark(cfg['has_txbit'])}, "
                 f"{s['clock_mhz']:g} MHz, Word {s['word_depth']} / Error {s['err_depth']}")
    hs, ls = hw["rx_hs"], hw["rx_ls"]
    r.info = [
        ({"en": "Registers", "tr": "Register sayısı"}, str(len(spec["registers"]))),
        ({"en": "Register span", "tr": "Register alanı"}, f"0x{span:X}"),
        ({"en": "RX HS bit (clocks)", "tr": "RX HS bit (çevrim)"}, f"{hs['min_bit']}–{hs['max_bit']}"),
        ({"en": "RX LS bit (clocks)", "tr": "RX LS bit (çevrim)"}, f"{ls['min_bit']}–{ls['max_bit']}"),
        ({"en": "VHDL top", "tr": "VHDL top"}, f"{top}.vhd"),
    ]
    return r


if __name__ == "__main__":
    raise SystemExit(run({"en": "ARINC 429 IP generator", "tr": "ARINC 429 IP üreteci"}, FIELDS, compute))
