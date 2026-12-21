#!/usr/bin/env python3
"""Logo Mixtape : un « M » dessiné par des barres d'égaliseur, dégradé violet → bleu néon.

Régénère toutes les icônes depuis la même géométrie :
  docs/logo.svg                      icône complète (fond squircle + M néon), vectorielle
  docs/logo-mark.svg                 le M seul, fond transparent
  docs/icon.png  (512)               README, site, aperçus
  docs/favicon.png (64)              onglet du site
  mac/Icon/AppIcon.iconset/*.png     → AppIcon.icns (iconutil, dans build.sh / package.sh)
  windows/Mixtape/mixtape.ico        exe, installateur, icône près de l'horloge
                                     (16 → 256 ; ≤ 32 px : M plein simplifié)

    pip install cairosvg pillow
    python3 tools/logo.py [--planche sortie.png]
"""
import io
import math
import os
import sys

import cairosvg
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

VIOLET, INDIGO, CYAN = "#B15CFF", "#7C5CFF", "#22D3EE"

# Squelette du M (canevas 1024) : jambes x = L et R, haut T, bas B, creux V
L, R, T, B, V = 262, 762, 300, 728, 598
BARS = 11          # barres de la grande version
BAR_W = 38
HALF = 74          # demi-hauteur d'une barre de diagonale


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


def defs(glow=True):
    f = ('<filter id="neon" x="-30%" y="-30%" width="160%" height="160%">'
         '<feGaussianBlur stdDeviation="22" result="b"/>'
         '<feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>') if glow else ""
    return (
        '<defs>'
        '<linearGradient id="g" x1="250" y1="300" x2="780" y2="730" gradientUnits="userSpaceOnUse">'
        f'<stop offset="0" stop-color="{VIOLET}"/><stop offset=".5" stop-color="{INDIGO}"/>'
        f'<stop offset="1" stop-color="{CYAN}"/></linearGradient>'
        '<radialGradient id="bg" cx="512" cy="300" r="680" gradientUnits="userSpaceOnUse">'
        '<stop offset="0" stop-color="#2A1652"/><stop offset=".55" stop-color="#130C2E"/>'
        '<stop offset="1" stop-color="#07051A"/></radialGradient>'
        f'{f}</defs>'
    )


def mark_bars(bars=BARS, bar_w=BAR_W, half=HALF):
    """Barres d'égaliseur qui dessinent le M (11 en grand, 7 plus épaisses en moyen)."""
    out = []
    for i in range(bars):
        x = L + i * (R - L) / (bars - 1)
        if i in (0, bars - 1):
            a, b = T, B
        else:
            d = min(x - L, R - x)
            y = T + (V - T) * d / ((R - L) / 2)
            a, b = max(T, y - half), y + half
            if i == bars // 2:
                a, b = V - half - 18, V + half - 22
        out.append(f'<rect x="{x - bar_w / 2:.1f}" y="{a:.1f}" width="{bar_w}" '
                   f'height="{b - a:.1f}" rx="{bar_w / 2}" fill="url(#g)"/>')
    return "".join(out)


def mark_solid(width=112):
    """Petite version (≤ 32 px) : le même M en un seul trait épais."""
    return (f'<path d="M{L} {B} V{T} L512 {V} L{R} {T} V{B}" fill="none" stroke="url(#g)" '
            f'stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>')


def svg(mark, bg="mac", glow=False):
    """bg : 'mac' (squircle 824/1024), 'win' (carré arrondi presque plein), None (transparent)."""
    back = ""
    if bg == "mac":
        p = squircle(512, 512, 412)
        back = (f'<path d="{p}" fill="url(#bg)"/>'
                f'<path d="{squircle(512, 512, 410)}" fill="none" stroke="#fff" stroke-opacity=".09" stroke-width="4"/>')
    elif bg == "win":
        back = ('<rect x="24" y="24" width="976" height="976" rx="200" fill="url(#bg)"/>'
                '<rect x="26" y="26" width="972" height="972" rx="198" fill="none" stroke="#fff" stroke-opacity=".10" stroke-width="4"/>')
    m = f'<g filter="url(#neon)">{mark}</g>' if glow else mark
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
            f'{defs(glow)}{back}{m}</svg>')


def _png(s, size):
    data = cairosvg.svg2png(bytestring=s.encode(), output_width=size, output_height=size)
    return Image.open(io.BytesIO(data)).convert("RGBA")


def render(size, bg="mac"):
    """Rendu raster : fond + halo néon (flou Pillow) + M net."""
    small = size <= 32
    if small:
        mark = mark_solid(150 if size <= 20 else 124)
    elif size <= 128:
        mark = mark_bars(7, 70, 118)
    else:
        mark = mark_bars()
    ss = 4 if size < 256 else 1                     # suréchantillonnage pour les petites tailles
    big = size * ss
    if small:                                        # petit : fond pleine taille, pas de marge macOS
        bg = "win"
    out = _png(svg(mark, bg), big)
    m = _png(svg(mark, None), big)
    if not small:
        glow = m.filter(ImageFilter.GaussianBlur(big / 42))
        if bg:
            mask = _png(svg("", bg).replace('url(#bg)', '#fff'), big).split()[3]
            g = Image.new("RGBA", (big, big))
            g.paste(glow, (0, 0), mask)
            glow = g
        out.alpha_composite(glow)
        out.alpha_composite(m)
    if ss > 1:
        out = out.resize((size, size), Image.LANCZOS)
    return out


def write_all():
    docs = os.path.join(ROOT, "docs")
    with open(os.path.join(docs, "logo.svg"), "w") as f:
        f.write(svg(mark_bars(), "mac", glow=True) + "\n")
    with open(os.path.join(docs, "logo-mark.svg"), "w") as f:
        f.write(svg(mark_bars(), None, glow=True) + "\n")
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
    imgs = [render(s, "win") for s in sizes]
    ico = os.path.join(ROOT, "windows", "Mixtape", "mixtape.ico")
    imgs[-1].save(ico, format="ICO", sizes=[(s, s) for s in sizes], append_images=imgs[:-1])
    print("✓ logo.svg, logo-mark.svg, icon.png, favicon.png, AppIcon.iconset, mixtape.ico")


def planche(path):
    sizes = [1024, 256, 64, 32, 16]
    w = 40 + sum(min(s, 512) + 40 for s in sizes)
    h = 2 * (512 + 80)
    sheet = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheet)
    try:
        from PIL import ImageFont
        fnt = ImageFont.truetype("Inter-Medium.otf", 15)
    except OSError:
        fnt = None
    for row, (bgc, fg) in enumerate([((244, 244, 247), (40, 40, 50)), ((18, 18, 22), (220, 220, 230))]):
        y0 = row * (512 + 80) + 20
        d.rectangle([0, y0 - 20, w, y0 + 512 + 60], fill=(*bgc, 255))
        x = 40
        for s in sizes:
            im = render(s, "mac")
            disp = im.resize((512, 512), Image.LANCZOS) if s == 1024 else im
            sheet.alpha_composite(disp, (x, y0 + (512 - disp.height) // 2))
            if s <= 32:   # version Windows (.ico) juste en dessous
                wi = render(s, "win")
                sheet.alpha_composite(wi, (x, y0 + (512 - disp.height) // 2 + s + 12))
            d.text((x, y0 + 520), f"{s} px", fill=(*fg, 255), font=fnt)
            x += min(s, 512) + 40
    sheet.convert("RGB").save(path)
    print("✓", path)


if __name__ == "__main__":
    write_all()
    if "--planche" in sys.argv:
        planche(sys.argv[sys.argv.index("--planche") + 1])
