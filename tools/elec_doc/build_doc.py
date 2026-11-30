"""A429 test platformu teknik raporunu üretir: şekiller + sayısal veri + (isteğe bağlı) ekran görüntüleri + PDF.

Kullanım (repo kökünden):
    pip install -r tools/elec_doc/requirements.txt
    py tools/elec_doc/build_doc.py            # şekiller, veri ve PDF
    py tools/elec_doc/build_doc.py --shots    # ayrıca uygulama ekran görüntülerini yeniden üretir (PySide6 gerekir)
Çıktı: docs/teknik_rapor/A429_Test_Platformu_Teknik_Rapor.pdf
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_figures  # noqa: E402

DOC = "A429_Test_Platformu_Teknik_Rapor"


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--shots", action="store_true", help="uygulama ekran görüntülerini de yeniden üret")
    args = ap.parse_args()
    gen_figures.main()
    if args.shots:
        # Qt uygulaması ayrı süreçte çalışır (matplotlib Agg ayarıyla karışmaması için)
        subprocess.run([sys.executable, os.path.join(HERE, "screenshots.py")], check=True)
    try:
        import typst
    except ImportError:
        sys.exit("Typst Python paketi bulunamadı: pip install -r tools/elec_doc/requirements.txt")
    src = os.path.join(gen_figures.OUT, DOC + ".typ")
    pdf = os.path.join(gen_figures.OUT, DOC + ".pdf")
    typst.compile(src, output=pdf, root=gen_figures.OUT)
    print("PDF:", pdf)


if __name__ == "__main__":
    main()
