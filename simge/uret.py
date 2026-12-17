#!/usr/bin/env python3
"""Uyku Kontrol simgesini üretir: simge/AppIcon.icon (Icon Composer; derle.sh actool ile
Assets.car + AppIcon.icns yapar) ve önizleme için simge/onizleme.svg.

Fincandan duman yerine hilal yükselir: uyku ile uyanıklık aynı fincanda. Tuval 1024 pt.
Çalıştır: python3 simge/uret.py
"""
import json, os, shutil

KOK = os.path.dirname(os.path.abspath(__file__))
IKON = os.path.join(KOK, "AppIcon.icon")

FINCAN = """<path d="M262 500 H690 Q712 500 712 522 V560 C712 690 628 752 476 752 C324 752 240 690 240 560 V522 Q240 500 262 500 Z" fill="#fff6e8"/>
<path d="M704 548 H738 C792 548 818 578 818 618 C818 668 776 700 716 700 H610" fill="none" stroke="#fff6e8" stroke-width="44" stroke-linecap="round" stroke-linejoin="round"/>"""
TABAK = '<rect x="206" y="774" width="540" height="46" rx="23" fill="#f2b26a"/>'
# Hilal: büyük daireden kaydırılmış küçük daire çıkar (iki yay).
HILAL = '<path d="M528 170 A136 136 0 1 0 622 356 A112 112 0 0 1 528 170 Z" fill="#ffc861"/>'
YILDIZ = ('<path d="M652 214 Q658 250 694 256 Q658 262 652 298 Q646 262 610 256 Q646 250 652 214 Z" fill="#fff0cf"/>'
          '<path d="M316 300 Q320 324 344 328 Q320 332 316 356 Q312 332 288 328 Q312 324 316 300 Z" fill="#fff0cf"/>')

def svg(govde):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n'
            '<g transform="translate(0 8)">\n' + govde + "\n</g>\n</svg>\n")

def grup(katman, golge="neutral"):
    return {
        "layers": [{"image-name": f"{katman}.svg", "name": katman, "glass": True}],
        "shadow": {"kind": golge, "opacity": 0.5},
        "translucency": {"enabled": True, "value": 0.25},
        "specular": True,
    }

def main():
    shutil.rmtree(IKON, ignore_errors=True)
    os.makedirs(os.path.join(IKON, "Assets"))
    katmanlar = {"hilal": HILAL, "fincan": FINCAN, "tabak": TABAK, "yildiz": YILDIZ}
    for ad, govde in katmanlar.items():
        with open(os.path.join(IKON, "Assets", ad + ".svg"), "w") as f:
            f.write(svg(govde))
    belge = {  # gruplar üstten alta
        "fill": {"linear-gradient": ["srgb:0.16000,0.16500,0.42000,1.00000", "srgb:0.05000,0.05000,0.17000,1.00000"]},
        "groups": [grup("fincan"), grup("hilal", "layer-color"), grup("tabak"), grup("yildiz", "layer-color")],
        "supported-platforms": {"squares": ["macOS"]},
    }
    with open(os.path.join(IKON, "icon.json"), "w") as f:
        json.dump(belge, f, indent=2)
        f.write("\n")
    zemin = ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
             '<defs><linearGradient id="z" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#292a6b"/>'
             '<stop offset="1" stop-color="#0d0d2b"/></linearGradient></defs>'
             '<rect width="1024" height="1024" rx="230" fill="url(#z)"/><g transform="translate(0 8)">')
    with open(os.path.join(KOK, "onizleme.svg"), "w") as f:
        f.write(zemin + YILDIZ + TABAK + HILAL + FINCAN + "</g></svg>\n")

if __name__ == "__main__":
    main()
