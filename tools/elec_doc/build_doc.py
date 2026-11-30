"""ARINC 429 elektriksel zamanlama raporunu üretir: şekiller + sayısal veri + PDF.

Kullanım (repo kökünden):
    pip install -r tools/elec_doc/requirements.txt
    py tools/elec_doc/build_doc.py
Çıktı: docs/elektriksel_hesaplar/ARINC429_Elektriksel_Hesaplar.pdf
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_figures  # noqa: E402


def main():
    gen_figures.main()
    try:
        import typst
    except ImportError:
        sys.exit("Typst Python paketi bulunamadı: pip install -r tools/elec_doc/requirements.txt")
    src = os.path.join(gen_figures.OUT, "ARINC429_Elektriksel_Hesaplar.typ")
    pdf = os.path.splitext(src)[0] + ".pdf"
    typst.compile(src, output=pdf, root=gen_figures.OUT)
    print("PDF:", pdf)


if __name__ == "__main__":
    main()
