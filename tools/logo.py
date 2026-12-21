#!/usr/bin/env python3
"""Logo Mixtape : une bulle de paroles blanche avec un « M » violet → bleu néon,
sur un fond sombre violet profond → bleu nuit. Plat, sans halo.

Régénère toutes les icônes depuis la même géométrie :
  docs/logo.svg                      icône complète (squircle macOS), vectorielle
  docs/logo-mark.svg                 la bulle + M seule, fond transparent
  docs/icon.png  (512)               README, site, aperçus
  docs/favicon.png (64)              onglet et barre du site
  mac/Icon/AppIcon.iconset/*.png     → AppIcon.icns (iconutil, dans build.sh / package.sh)
  windows/Mixtape/mixtape.ico        exe, installateur, icône près de l'horloge (16 → 256)

À 32 px et moins : fond plein cadre, bulle plus grande, queue plus courte, M plus épais.

    pip install cairosvg pillow
    python3 tools/logo.py [--planche sortie.png]
"""
import io
import math
import os
import sys

import cairosvg
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

BG = ("#3B0F70", "#1A1446", "#0A2A4A")       # fond : violet profond → bleu nuit
M_GRAD = ("#9333EA", "#4F46E5", "#0EA5E9")   # M : violet → bleu néon
BUBBLE = "#F8F6FF"                           # blanc à peine teinté


def squircle(cx, cy, r, n=4.2, steps=240):
    """Superellipse proche de la forme des icônes macOS."""
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        c, s = math.cos(t), math.sin(t)
        x = cx + r * math.copysign(abs(c) ** (2 / n), c)
        y = cy + r * math.copysign(abs(s) ** (2 / n), s)
        pts.append(f"{x:.1f},{y:.1f}")
    return "M" + " L".join(pts) + "Z"


def bubble(x0, y0, x1, y1, r, tail_x, tail_w, tail_h):
    """Rectangle arrondi + petite queue triangulaire en bas."""
    return (f"M{x0 + r} {y0} H{x1 - r} A{r} {r} 0 0 1 {x1} {y0 + r} V{y1 - r} "
            f"A{r} {r} 0 0 1 {x1 - r} {y1} H{tail_x + tail_w} L{tail_x} {y1 + tail_h} V{y1} "
            f"H{x0 + r} A{r} {r} 0 0 1 {x0} {y1 - r} V{y0 + r} A{r} {r} 0 0 1 {x0 + r} {y0}Z")


# (bulle, (x gauche, y bas, y haut, y creux, x droite) du M, épaisseur du M)
GEO = {
    "big": (bubble(180, 250, 844, 740, 110, 434, 120, 104),
            (362, 640, 380, 520, 662), 100),
    "small": (bubble(104, 178, 920, 790, 150, 380, 150, 90),
              (318, 650, 340, 530, 706), 150),
}


def defs():
    return (
        '<defs>'
        '<linearGradient id="bg" x1="150" y1="120" x2="880" y2="910" gradientUnits="userSpaceOnUse">'
        f'<stop offset="0" stop-color="{BG[0]}"/><stop offset=".5" stop-color="{BG[1]}"/>'
        f'<stop offset="1" stop-color="{BG[2]}"/></linearGradient>'
        '<linearGradient id="m" x1="330" y1="360" x2="690" y2="660" gradientUnits="userSpaceOnUse">'
        f'<stop offset="0" stop-color="{M_GRAD[0]}"/><stop offset=".55" stop-color="{M_GRAD[1]}"/>'
        f'<stop offset="1" stop-color="{M_GRAD[2]}"/></linearGradient>'
        '</defs>'
    )


def symbol(kind="big"):
    b, (xl, yb, yt, yv, xr), w = GEO[kind]
    return (f'<path d="{b}" fill="{BUBBLE}"/>'
            f'<path d="M{xl} {yb} V{yt} L512 {yv} L{xr} {yt} V{yb}" fill="none" stroke="url(#m)" '
            f'stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')


def svg(kind="big", bg="mac"):
    """bg : 'mac' (squircle 824/1024), 'full' (carré arrondi plein cadre), None (transparent)."""
    back = ""
    if bg == "mac":
        back = f'<path d="{squircle(512, 512, 412)}" fill="url(#bg)"/>'
    elif bg == "full":
        back = '<rect x="0" y="0" width="1024" height="1024" rx="200" fill="url(#bg)"/>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
            f'{defs()}{back}{symbol(kind)}</svg>')


def render(size, bg="mac"):
    small = size <= 32
    kind, bg = ("small", "full") if small else ("big", bg)
    ss = 8 if size <= 64 else (2 if size < 256 else 1)    # suréchantillonnage
    data = cairosvg.svg2png(bytestring=svg(kind, bg).encode(),
                            output_width=size * ss, output_height=size * ss)
    im = Image.open(io.BytesIO(data)).convert("RGBA")
    return im.resize((size, size), Image.LANCZOS) if ss > 1 else im


def write_all():
    docs = os.path.join(ROOT, "docs")
    with open(os.path.join(docs, "logo.svg"), "w") as f:
        f.write(svg("big", "mac") + "\n")
    with open(os.path.join(docs, "logo-mark.svg"), "w") as f:
        f.write(svg("big", None) + "\n")
    render(512).save(os.path.join(docs, "icon.png"), optimize=True)
    render(64).save(os.path.join(docs, "favicon.png"), optimize=True)

    iconset = os.path.join(ROOT, "mac", "Icon", "AppIcon.iconset")
    os.makedirs(iconset, exist_ok=True)
    cache = {}
    for base in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            px = base * scale
            if px not in cache:
                cache[px] = render(px, "mac")
            name = f"icon_{base}x{base}{'@2x' if scale == 2 else ''}.png"
            cache[px].save(os.path.join(iconset, name), optimize=True)

    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    imgs = [render(s, "full") for s in sizes]
    ico = os.path.join(ROOT, "windows", "Mixtape", "mixtape.ico")
    imgs[-1].save(ico, format="ICO", sizes=[(s, s) for s in sizes], append_images=imgs[:-1])
    print("✓ logo.svg, logo-mark.svg, icon.png, favicon.png, AppIcon.iconset, mixtape.ico")


def planche(path):
    sizes = [1024, 256, 64, 32, 16]
    w = 40 + sum(min(s, 512) + 40 for s in sizes)
    sheet = Image.new("RGBA", (w, 2 * 592), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheet)
    try:
        from PIL import ImageFont
        fnt = ImageFont.truetype("Inter-Medium.otf", 15)
    except OSError:
        fnt = None
    for row, (bgc, fg) in enumerate([((244, 244, 247), (40, 40, 50)), ((18, 18, 22), (220, 220, 230))]):
        y0 = row * 592 + 20
        d.rectangle([0, y0 - 20, w, y0 + 572], fill=(*bgc, 255))
        x = 40
        for s in sizes:
            im = render(s, "mac")
            disp = im.resize((512, 512), Image.LANCZOS) if s == 1024 else im
            top = y0 + (512 - disp.height) // 2
            sheet.alpha_composite(disp, (x, top))
            if s <= 64:   # dessous : la version Windows (.ico)
                sheet.alpha_composite(render(s, "full"), (x, top + s + 12))
            d.text((x, y0 + 520), f"{s} px", fill=(*fg, 255), font=fnt)
            x += min(s, 512) + 40
    sheet.convert("RGB").save(path)
    print("✓", path)


if __name__ == "__main__":
    write_all()
    if "--planche" in sys.argv:
        planche(sys.argv[sys.argv.index("--planche") + 1])
