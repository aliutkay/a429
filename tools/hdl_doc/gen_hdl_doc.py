#!/usr/bin/env python3
"""ARINC 429 IP — etkileşimli HDL dokümantasyonu üreteci.

vhdl/rtl altındaki VHDL dosyalarını ayrıştırır (entity, generic, port, iç sinyal,
alt blok örnekleri, port map bağlantıları, generate koşulları, process'ler ve paket
record'ları) ve internet bağlantısı gerektirmeyen tek bir HTML sayfası üretir:

    python tools/hdl_doc/gen_hdl_doc.py            # -> vhdl/doc/arinc429_ip_hdl.html
    python tools/hdl_doc/gen_hdl_doc.py --json m.json   # ayrıştırılmış modeli de yaz

Açıklamalar HDL yorumlarından alınır:
  * dosya başlığı: "Blok :", "Görev:", "Çalışma:", "Yapı:", "Gereksinimler:" bölümleri
  * generic / port / sinyal satırlarının sonundaki "-- açıklama"
  * port listesindeki yalnız yorum satırları: port grubu başlığı
  * alt blok örneğinin ve process'in hemen üstündeki yorum bloğu
AXIL Studio'nun ürettiği AXI4-Lite slave (Verilog) portları, register haritasının tek
kaynağı a429/ipmap.py ve vhdl/axil/arinc429_axil.regspec.json ile açıklanır.

Yalnızca Python standart kütüphanesini kullanır.
"""
from __future__ import annotations

import argparse
import datetime
import html
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RTL = os.path.join(ROOT, "vhdl", "rtl")
TEMPLATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "template.html")
DEFAULT_OUT = os.path.join(ROOT, "vhdl", "doc", "arinc429_ip_hdl.html")
TOP = "arinc429_ip"

# Referans çıkarımında sinyal sayılmayan VHDL anahtar kelimeleri ve fonksiyonlar
_NOT_SIGNAL = {
    "and", "or", "not", "xor", "nand", "nor", "xnor", "when", "else", "others", "open", "to", "downto",
    "std_logic_vector", "std_logic", "unsigned", "signed", "resize", "to_unsigned", "to_signed",
    "to_integer", "shift_left", "shift_right", "rising_edge", "falling_edge", "true", "false",
    "mod", "rem", "abs", "u16", "u32", "max_nat", "natural", "integer", "positive", "boolean",
}


# ------------------------------------------------------------------------------------------
# Yardımcılar
# ------------------------------------------------------------------------------------------
def split_comment(line: str) -> tuple[str, str]:
    """Satırı (kod, yorum) olarak ayırır; string / karakter literal içindeki '--' korunur."""
    in_str = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == '"':
            in_str = not in_str
        elif not in_str and line.startswith("--", i):
            return line[:i], line[i + 2:].strip()
        i += 1
    return line, ""


def split_top(s: str, sep: str = ",") -> list[str]:
    """Parantez derinliği 0'daki ayırıcıya göre böler."""
    out, depth, cur = [], 0, []
    i = 0
    while i < len(s):
        c = s[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        if depth == 0 and s.startswith(sep, i):
            out.append("".join(cur))
            cur = []
            i += len(sep)
            continue
        cur.append(c)
        i += 1
    out.append("".join(cur))
    return [x.strip() for x in out if x.strip()]


def balanced(s: str, start: int) -> tuple[str, int]:
    """s[start] '(' olmalı; eşleşen ')'ye kadar içeriği ve bitiş indeksini döner."""
    assert s[start] == "("
    depth = 0
    for i in range(start, len(s)):
        if s[i] == "(":
            depth += 1
        elif s[i] == ")":
            depth -= 1
            if depth == 0:
                return s[start + 1:i], i
    raise ValueError("dengesiz parantez")


_REF_RE = re.compile(r"[A-Za-z_]\w*(?:\s*\([^()]*\))*(?:\s*\.\s*[A-Za-z_]\w*(?:\s*\([^()]*\))*)*")


def refs_of(expr: str, exclude: set[str]) -> list[str]:
    """İfadedeki sinyal yollarını (a.b(0).c) döner; literal, fonksiyon ve sabitler atılır."""
    expr = re.sub(r"'.'", " ", expr)              # karakter literal
    expr = re.sub(r"\b[xXbBoO]\s*\"[^\"]*\"", " ", expr)
    expr = re.sub(r'"[^"]*"', " ", expr)          # string / bit-string literal
    expr = re.sub(r"\b\w+\s*=>", " ", expr)       # aggregate'teki isimli eleman (alan =>)
    out = []
    for m in _REF_RE.finditer(expr):
        tok = re.sub(r"\s+", "", m.group(0))
        root = re.match(r"[A-Za-z_]\w*", tok).group(0)
        low = root.lower()
        if low in _NOT_SIGNAL or root in exclude or re.match(r"[CG]_[A-Z0-9_]+$", root):
            # Fonksiyon çağrısı ise argümanlarının içindeki referansları da tara
            inner = tok[len(root):]
            if inner.startswith("("):
                out += refs_of(inner[1:-1] if inner.endswith(")") else inner, exclude)
            continue
        if re.fullmatch(r"\d+", root):
            continue
        out.append(tok)
    return out


def comment_block_before(lines: list[str], idx: int) -> str:
    """idx satırının hemen üstündeki ardışık yorum satırlarını birleştirir."""
    out = []
    j = idx - 1
    while j >= 0:
        code, com = split_comment(lines[j])
        if code.strip() == "" and lines[j].strip().startswith("--"):
            t = lines[j].strip()[2:].strip()
            if set(t) <= set("-="):
                break
            out.append(t)
            j -= 1
            continue
        break
    return "\n".join(reversed(out))


# ------------------------------------------------------------------------------------------
# Başlık yorumu
# ------------------------------------------------------------------------------------------
_SECTIONS = ("Görev", "Çalışma", "Yapı", "Gereksinimler", "Amaç")


def parse_header(lines: list[str]) -> dict:
    head = []
    for ln in lines:
        s = ln.strip()
        if not s.startswith("--"):
            break
        head.append(s[2:])
    info: dict = {"title": "", "sections": {}}
    cur = None
    for raw in head:
        t = raw.rstrip()
        if set(t.strip()) <= set("-") and t.strip():
            continue
        m = re.match(r"\s*Blok\s*:\s*(.+)", t)
        if m:
            info["title"] = m.group(1).strip()
            cur = None
            continue
        m = re.match(r"\s*(" + "|".join(_SECTIONS) + r")\s*:\s*$", t)
        if m:
            cur = "Görev" if m.group(1) == "Amaç" else m.group(1)
            info["sections"].setdefault(cur, [])
            continue
        if re.match(r"\s*(Dosya|Standart)\s*:", t):
            cur = None
            continue
        if cur:
            info["sections"][cur].append(t[3:] if t.startswith("   ") else t.strip())
    for k, v in info["sections"].items():
        while v and not v[-1].strip():
            v.pop()
        info["sections"][k] = "\n".join(v)
    return info


# ------------------------------------------------------------------------------------------
# Generic / port listeleri
# ------------------------------------------------------------------------------------------
def parse_interface(lines: list[str], start: int, kind: str) -> tuple[list[dict], int]:
    """lines[start] 'generic (' veya 'port (' içerir; (öğeler, son satır) döner."""
    items = []
    group = ""
    pending = []                     # bir sonraki öğeye ait yorum satırları
    depth = 0
    i = start
    first = True
    while i < len(lines):
        code, com = split_comment(lines[i])
        text = code
        if first:
            text = code[code.index("(") + 1:]
            depth = 1
            first = False
        stripped = text.strip()
        if not stripped and com:
            pending.append(com)
        elif stripped:
            if pending:
                group = " ".join(pending)
                pending = []
            # Bildirimi derinlik 0'da bitir
            d0 = depth
            for c in text:
                if c == "(":
                    depth += 1
                elif c == ")":
                    depth -= 1
            decl = stripped
            if depth <= 0:
                # kapanış parantezini kes
                cut = None
                dd = d0
                for k, c in enumerate(text):
                    if c == "(":
                        dd += 1
                    elif c == ")":
                        dd -= 1
                        if dd == 0:
                            cut = k
                            break
                decl = text[:cut].strip() if cut is not None else stripped
            decl = decl.rstrip(";").strip()
            if decl:
                it = parse_decl(decl, kind)
                if it:
                    it["comment"] = com
                    it["group"] = group
                    it["line"] = i + 1
                    items.append(it)
            if depth <= 0:
                return items, i
        i += 1
    return items, i


def parse_decl(decl: str, kind: str) -> dict | None:
    m = re.match(r"(\w+)\s*:\s*(.*)", decl)
    if not m:
        return None
    name, rest = m.group(1), m.group(2)
    default = ""
    parts = split_top(rest, ":=")
    if len(parts) > 1:
        rest, default = parts[0], parts[1]
    d = {"name": name}
    if kind == "port":
        mm = re.match(r"(in|out|inout|buffer)\s+(.*)", rest.strip(), re.I)
        if not mm:
            return None
        d["dir"] = mm.group(1).lower()
        d["type"] = re.sub(r"\s+", " ", mm.group(2).strip())
    else:
        d["type"] = re.sub(r"\s+", " ", rest.strip())
    d["default"] = re.sub(r"\s+", " ", default.strip())
    return d


# ------------------------------------------------------------------------------------------
# Entity / architecture
# ------------------------------------------------------------------------------------------
def parse_vhdl_file(path: str) -> dict:
    src = open(path, encoding="utf-8").read().replace("\r\n", "\n")
    lines = src.split("\n")
    info = {"file": os.path.relpath(path, ROOT).replace("\\", "/"), "header": parse_header(lines),
            "entities": {}, "packages": {}}
    i = 0
    while i < len(lines):
        code, _ = split_comment(lines[i])
        m = re.match(r"\s*entity\s+(\w+)\s+is\b", code, re.I)
        if m:
            ent, i = parse_entity(lines, i, m.group(1))
            ent["header"] = info["header"]
            ent["file"] = info["file"]
            info["entities"][ent["name"]] = ent
            continue
        m = re.match(r"\s*architecture\s+(\w+)\s+of\s+(\w+)\s+is\b", code, re.I)
        if m:
            arch, i = parse_architecture(lines, i, m.group(2))
            info["entities"].setdefault(m.group(2), {"name": m.group(2)})["arch"] = arch
            continue
        m = re.match(r"\s*package\s+(\w+)\s+is\b", code, re.I)
        if m:
            pkg, i = parse_package(lines, i, m.group(1))
            pkg["header"] = info["header"]
            pkg["file"] = info["file"]
            info["packages"][pkg["name"]] = pkg
            continue
        i += 1
    return info


def parse_entity(lines, i, name):
    ent = {"name": name, "generics": [], "ports": [], "line": i + 1}
    i += 1
    while i < len(lines):
        code, _ = split_comment(lines[i])
        if re.match(r"\s*end\b", code, re.I):
            return ent, i + 1
        if re.match(r"\s*generic\s*\(", code, re.I):
            ent["generics"], i = parse_interface(lines, i, "generic")
        elif re.match(r"\s*port\s*\(", code, re.I):
            ent["ports"], i = parse_interface(lines, i, "port")
        i += 1
    return ent, i


def collect_statement(lines, i):
    """i. satırdan başlayan ifadeyi (derinlik 0'daki ';'ye kadar) yorumsuz birleştirir."""
    buf, depth = [], 0
    while i < len(lines):
        code, _ = split_comment(lines[i])
        for c in code:
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
        buf.append(code)
        if depth <= 0 and code.rstrip().endswith(";"):
            return " ".join(buf), i
        i += 1
    return " ".join(buf), i


def parse_assoc(text: str) -> list[dict]:
    out = []
    for a in split_top(text):
        p = split_top(a, "=>")
        if len(p) >= 2:
            out.append({"formal": re.sub(r"\s+", "", p[0]), "actual": re.sub(r"\s+", " ", "=>".join(p[1:]).strip())})
        else:
            out.append({"formal": "", "actual": re.sub(r"\s+", " ", a.strip())})
    return out


def parse_architecture(lines, i, ent_name):
    arch = {"signals": [], "instances": [], "processes": [], "assigns": [], "components": {}, "line": i + 1}
    i += 1
    in_body = False
    gen_stack: list[dict] = []
    proc = None
    proc_depth = 0
    while i < len(lines):
        raw = lines[i]
        code, com = split_comment(raw)
        s = code.strip()
        low = s.lower()
        if re.match(r"end\s+architecture\b", low) or (low.startswith("end ") and not in_body and False):
            return arch, i + 1

        if not in_body:
            m = re.match(r"signal\s+([\w\s,]+?)\s*:\s*(.+?)(?:\s*:=\s*(.+?))?\s*;\s*$", s, re.I)
            if m:
                for nm in [x.strip() for x in m.group(1).split(",")]:
                    arch["signals"].append({"name": nm, "type": re.sub(r"\s+", " ", m.group(2)),
                                            "comment": com, "gen": "", "line": i + 1})
            m = re.match(r"component\s+(\w+)\s+is\b", s, re.I)
            if m:
                cname = m.group(1)
                j = i + 1
                ports = []
                while j < len(lines):
                    cc, _ = split_comment(lines[j])
                    if re.match(r"\s*port\s*\(", cc, re.I):
                        ports, j = parse_interface(lines, j, "port")
                    if re.match(r"\s*end\s+component\b", cc, re.I):
                        break
                    j += 1
                arch["components"][cname] = {"name": cname, "generics": [], "ports": ports}
                i = j + 1
                continue
            if low == "begin":
                in_body = True
            i += 1
            continue

        # ---- process içi
        if proc is not None:
            if re.match(r"end\s+process\b", low):
                arch["processes"].append(proc)
                proc = None
            else:
                m = re.match(r"([A-Za-z_][\w.()\s,]*?)\s*<=\s*(.+)", s)
                if m and not re.match(r"(if|elsif|when|while|for|case|return)\b", low):
                    stmt, j = collect_statement(lines, i)
                    mm = re.match(r"\s*([A-Za-z_][\w.()\s,]*?)\s*<=\s*(.+);\s*$", stmt, re.S)
                    if mm:
                        lhs = re.sub(r"\s+", "", mm.group(1))
                        proc["drives"].add(re.match(r"\w+", lhs).group(0))
                        arch["assigns"].append({"lhs": lhs, "rhs": mm.group(2).strip(), "kind": "reg",
                                                "proc": proc["label"], "gen": gen_path(gen_stack), "line": i + 1})
                    i = j
            i += 1
            continue

        # ---- generate
        m = re.match(r"(\w+)\s*:\s*(if|for)\s+(.+?)\s+generate\b", s, re.I)
        if m:
            gen_stack.append({"label": m.group(1), "kind": m.group(2).lower(), "cond": m.group(3).strip()})
            i += 1
            continue
        if re.match(r"end\s+generate\b", low):
            if gen_stack:
                gen_stack.pop()
            i += 1
            continue
        if gen_stack and re.match(r"signal\s+", low):
            m = re.match(r"signal\s+([\w\s,]+?)\s*:\s*(.+?)\s*;\s*$", s, re.I)
            if m:
                for nm in [x.strip() for x in m.group(1).split(",")]:
                    arch["signals"].append({"name": nm, "type": re.sub(r"\s+", " ", m.group(2)),
                                            "comment": com, "gen": gen_path(gen_stack), "line": i + 1})
            i += 1
            continue

        # ---- process başlangıcı
        m = re.match(r"(?:(\w+)\s*:\s*)?process\b\s*(\(([^)]*)\))?", s, re.I)
        if m:
            proc = {"label": m.group(1) or f"process@{i + 1}", "sens": (m.group(3) or "").strip(),
                    "comment": comment_block_before(lines, i), "line": i + 1, "drives": set(),
                    "gen": gen_path(gen_stack)}
            i += 1
            continue

        # ---- örnek (entity veya component)
        m = re.match(r"(\w+)\s*:\s*entity\s+work\.(\w+)", s, re.I) or \
            re.match(r"(\w+)\s*:\s*(?!if\b|for\b|process\b|block\b)(\w+)\s*$", s, re.I)
        if m:
            stmt, j = collect_statement(lines, i)
            inst = {"label": m.group(1), "entity": m.group(2), "gen": gen_path(gen_stack),
                    "gen_conds": [dict(g) for g in gen_stack], "generics": [], "ports": [],
                    "comment": comment_block_before(lines, i), "line": i + 1}
            mg = re.search(r"\bgeneric\s+map\s*\(", stmt, re.I)
            if mg:
                body, _ = balanced(stmt, mg.end() - 1)
                inst["generics"] = parse_assoc(body)
            mp = re.search(r"\bport\s+map\s*\(", stmt, re.I)
            if mp:
                body, _ = balanced(stmt, mp.end() - 1)
                inst["ports"] = parse_assoc(body)
            arch["instances"].append(inst)
            i = j + 1
            continue

        # ---- eşzamanlı atama
        m = re.match(r"([A-Za-z_][\w.()\s,]*?)\s*<=\s*(.+)", s)
        if m:
            stmt, j = collect_statement(lines, i)
            mm = re.match(r"\s*([A-Za-z_][\w.()\s,]*?)\s*<=\s*(.+);\s*$", stmt, re.S)
            if mm:
                arch["assigns"].append({"lhs": re.sub(r"\s+", "", mm.group(1)), "rhs": re.sub(r"\s+", " ", mm.group(2).strip()),
                                        "kind": "comb", "proc": "", "gen": gen_path(gen_stack), "line": i + 1,
                                        "comment": comment_block_before(lines, i)})
            i = j + 1
            continue
        i += 1
    return arch, i


def gen_path(stack):
    return ".".join(g["label"] for g in stack)


def parse_package(lines, i, name):
    pkg = {"name": name, "records": {}, "constants": [], "line": i + 1}
    i += 1
    while i < len(lines):
        code, com = split_comment(lines[i])
        s = code.strip()
        if re.match(r"end\s+package\b", s, re.I):
            return pkg, i + 1
        m = re.match(r"type\s+(\w+)\s+is\s+record\b", s, re.I)
        if m:
            rec = {"name": m.group(1), "comment": comment_block_before(lines, i), "fields": [], "line": i + 1}
            i += 1
            while i < len(lines):
                c2, com2 = split_comment(lines[i])
                if re.match(r"\s*end\s+record\b", c2, re.I):
                    break
                mm = re.match(r"\s*(\w+)\s*:\s*(.+?)\s*;\s*$", c2)
                if mm:
                    rec["fields"].append({"name": mm.group(1), "type": re.sub(r"\s+", " ", mm.group(2)),
                                          "comment": com2})
                i += 1
            pkg["records"][rec["name"]] = rec
        m = re.match(r"type\s+(\w+)\s+is\s+array\s*\((.*)\)\s+of\s+(\w+)\s*;", s, re.I)
        if m:
            pkg["records"][m.group(1)] = {"name": m.group(1), "comment": comment_block_before(lines, i),
                                          "array_of": m.group(3), "fields": [], "line": i + 1}
        m = re.match(r"constant\s+(\w+)\s*:\s*([^:]+?)\s*:=\s*(.+?);\s*$", s, re.I)
        if m:
            pkg["constants"].append({"name": m.group(1), "type": m.group(2).strip(), "value": m.group(3).strip(),
                                     "comment": com})
        i += 1
    return pkg, i


# ------------------------------------------------------------------------------------------
# AXIL Studio slave (Verilog) port açıklamaları
# ------------------------------------------------------------------------------------------
def axil_port_docs() -> dict[str, str]:
    try:
        sys.path.insert(0, ROOT)
        from a429 import ipmap  # noqa: E402
    except Exception:
        return {}
    spec_path = os.path.join(ROOT, "vhdl", "axil", "arinc429_axil.regspec.json")
    try:
        spec = json.load(open(spec_path, encoding="utf-8"))
    except OSError:
        return {}
    out = {}
    for r in spec["registers"]:
        off = int(r["offset"], 16)
        for fd in r["fields"]:
            if fd["kind"] == "CONST":
                continue
            base = ipmap._field_base(r["name"], fd["name"])
            port = ("i_" if fd["kind"] in ("RO", "W1C") else "o_") + base
            hi = fd["lsb"] + fd["width"] - 1
            bits = f"[{hi}:{fd['lsb']}]" if fd["width"] > 1 else f"[{fd['lsb']}]"
            fname = r["name"] if fd["name"] == r["name"] else f"{r['name']}.{fd['name']}"
            out[port] = f"{fname} @ 0x{off:04X}{bits} {fd['kind']} — {fd.get('desc', '')}".strip(" —")
        if r.get("wr_strobe"):
            out[f"o_{r['name'].lower()}_wr"] = f"{r['name']} @ 0x{off:04X} yazıldı (wr_strobe, 1 clock)"
        if r.get("rd_strobe"):
            out[f"o_{r['name'].lower()}_rd"] = f"{r['name']} @ 0x{off:04X} okundu (rd_strobe, 1 clock)"
    return out


AXIL_DOC = {
    "title": "AXI4-Lite register dosyası (AXIL Studio)",
    "sections": {
        "Görev": "IP'nin AXI4-Lite slave arayüzü ve register dosyası. AXIL Studio (axilgen) tarafından ZipCPU\n"
                 "easyaxil.v tabanından üretilir; elle düzenlenmez.",
        "Çalışma": "* SLAVE_AXI_REQ / SLAVE_AXI_RSP paketli vektörleri içeride standart S_AXI_* kanallarına açılır\n"
                   "  (arinc429_axil_pk), register mantığı arinc429_axil içindedir.\n"
                   "* Her register alanı ayrı bir port olarak çıkar: o_* host'un yazdığı (RW / PULSE) alanlar,\n"
                   "  i_* host'un okuduğu (RO) alanlardır. PULSE alanları yazıldığında 1 clock'luk darbe üretir.\n"
                   "* *_wr / *_rd portları ilgili register yazıldığında / okunduğunda 1 clock'luk wr_strobe /\n"
                   "  rd_strobe darbesidir; kanalların RAM okuma işaretçileri bunlarla çalışır.\n"
                   "* S_AXI_ARESETN reset'i senkron kullanılır (AXI4 kuralı).\n"
                   "* Register haritasının tek kaynağı a429/ipmap.py; tam tablo vhdl/axil/arinc429_axil_regs.md.",
    },
}


# ------------------------------------------------------------------------------------------
# Model
# ------------------------------------------------------------------------------------------
def build_model() -> dict:
    entities, packages = {}, {}
    for fn in sorted(os.listdir(RTL)):
        if not fn.endswith(".vhd"):
            continue
        info = parse_vhdl_file(os.path.join(RTL, fn))
        for k, e in info["entities"].items():
            entities.setdefault(k, {}).update(e)
        packages.update(info["packages"])

    # Component olarak örneklenen harici (Verilog) bloklar
    docs = axil_port_docs()
    for e in list(entities.values()):
        for cname, comp in e.get("arch", {}).get("components", {}).items():
            if cname not in entities:
                for p in comp["ports"]:
                    if not p.get("comment"):
                        p["comment"] = docs.get(p["name"], "")
                    p["group"] = _axil_group(p["name"])
                entities[cname] = {"name": cname, "generics": [], "ports": comp["ports"], "external": True,
                                   "lang": "Verilog", "file": "vhdl/axil/arinc429_axil_pk.v (+ arinc429_axil.v)",
                                   "header": AXIL_DOC}

    # İç sinyaller ve process'lerin 'drives' kümesini JSON'a uygun yap
    for e in entities.values():
        arch = e.get("arch")
        if not arch:
            continue
        for p in arch["processes"]:
            p["drives"] = sorted(p["drives"])
        arch.pop("components", None)
        consts = {c["name"] for pk in packages.values() for c in pk["constants"]}
        gnames = {g["name"] for g in e.get("generics", [])}
        exclude = consts | gnames
        # Referanslar (ön hesap): her bağlantının ve atamanın sinyal yolları
        for inst in arch["instances"]:
            for pm in inst["ports"]:
                pm["refs"] = refs_of(pm["actual"], exclude)
            for gm in inst["generics"]:
                gm["refs"] = []
        for a in arch["assigns"]:
            a["lhs_refs"] = refs_of(a["lhs"], exclude)
            a["rhs_refs"] = refs_of(a["rhs"], exclude)

    return {"top": TOP, "entities": entities, "packages": packages,
            "generated": datetime.datetime.now().strftime("%Y-%m-%d %H:%M"),
            "source": "vhdl/rtl"}


def _axil_group(name: str) -> str:
    if name.startswith("S_AXI") or name.startswith("SLAVE_AXI"):
        return "AXI4-Lite arayüzü"
    m = re.match(r"[io]_(rx\d+|tb|tx|ts|soft_reset|global_freeze)", name)
    if not m:
        return "Global"
    k = m.group(1)
    return {"tb": "TX BIT (TB_) kanalı", "tx": "TX kanalı", "ts": "Timestamp",
            "soft_reset": "SOFT_RESET", "global_freeze": "Global"}.get(k, f"{k.upper()} kanalı")


def main():
    ap = argparse.ArgumentParser(description="ARINC 429 IP etkileşimli HDL dokümantasyonu üreteci")
    ap.add_argument("-o", "--out", default=DEFAULT_OUT, help="HTML çıktı yolu")
    ap.add_argument("--json", default="", help="Ayrıştırılmış modeli JSON olarak da yaz")
    a = ap.parse_args()
    model = build_model()
    if a.json:
        with open(a.json, "w", encoding="utf-8") as fh:
            json.dump(model, fh, ensure_ascii=False, indent=1)
    tpl = open(TEMPLATE, encoding="utf-8").read()
    data = json.dumps(model, ensure_ascii=False).replace("</", "<\\/")
    page = tpl.replace("/*__MODEL__*/null", data).replace("__GENERATED__", html.escape(model["generated"]))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(page)
    n_inst = sum(len(e.get("arch", {}).get("instances", [])) for e in model["entities"].values())
    print(f"Wrote {os.path.relpath(a.out, ROOT)} ({len(model['entities'])} blok, {n_inst} örnek)")


if __name__ == "__main__":
    main()
