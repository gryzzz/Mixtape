"""
Fabrique les images d'aperçu du README (docs/*.png et docs/demo.gif).
Pochette et paroles sont inventées (aucun contenu protégé).
Lancer :  python3 tools/previews.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs")
os.makedirs(OUT, exist_ok=True)

ANTON = "/usr/share/fonts/truetype/google-fonts/ofl/anton/Anton-Regular.ttf"
INTER = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"
INTER_SEMI = "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf"
INTER_REG = "/usr/share/fonts/opentype/inter/Inter-Regular.otf"

W, H = 1600, 1000
ACCENT = (255, 60, 110)
ACCENT2 = (255, 120, 190)

TITLE = "Néons"
ARTIST = "Nuit Blanche"
LINES = [
    "On roule tard sous la pluie",
    "La ville brille comme un écran",
    "Sous les néons on oublie tout",
    "Le son monte jusqu'au matin",
    "Et la nuit ne finit jamais",
]
CURRENT = 2


def font(path, size):
    return ImageFont.truetype(path, size)


# ── Pochette inventée ──────────────────────────────────────────────

def make_cover(size=900):
    img = Image.new("RGB", (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / size
        r = int(40 + 200 * t)
        g = int(10 + 30 * t)
        b = int(90 - 30 * t)
        d.line([(0, y), (size, y)], fill=(r, g, b))
    # soleil
    for i in range(60, 0, -1):
        rad = size * 0.22 + i * 3
        a = int(255 * (1 - i / 60) ** 2)
        d.ellipse([size / 2 - rad, size * 0.45 - rad, size / 2 + rad, size * 0.45 + rad],
                  outline=(255, 120 + i, 150), width=3)
    d.ellipse([size * 0.28, size * 0.23, size * 0.72, size * 0.67], fill=(255, 180, 120))
    # bandes façon « synthwave »
    for k in range(9):
        y = int(size * 0.5 + k * k * 4 + k * 10)
        d.rectangle([0, y, size, y + 4 + k], fill=(40 + k * 8, 10, 70))
    # immeubles
    import random
    random.seed(7)
    x = 0
    while x < size:
        w = random.randint(40, 110)
        h = random.randint(int(size * 0.12), int(size * 0.38))
        d.rectangle([x, size - h, x + w, size], fill=(18, 8, 30))
        for wy in range(size - h + 12, size - 10, 22):
            for wx in range(x + 8, x + w - 8, 18):
                if random.random() < 0.35:
                    d.rectangle([wx, wy, wx + 7, wy + 10], fill=(255, 200, 120))
        x += w + random.randint(4, 14)
    f = font(ANTON, int(size * 0.12))
    d.text((size * 0.07, size * 0.05), "NÉONS", font=f, fill=(255, 235, 245))
    f2 = font(INTER, int(size * 0.035))
    d.text((size * 0.075, size * 0.19), "NUIT BLANCHE", font=f2, fill=(255, 220, 235))
    return img


COVER = make_cover()


# ── Briques de la scène ────────────────────────────────────────────

def background(w, h, zoom=1.15):
    bg = COVER.resize((int(w * zoom), int(w * zoom)))
    top = (bg.height - h) // 2
    left = (bg.width - w) // 2
    bg = bg.crop((left, top, left + w, top + h))
    bg = bg.filter(ImageFilter.GaussianBlur(w / 40))
    # assombrir haut / bas
    shade = Image.new("L", (1, h))
    for y in range(h):
        t = y / h
        if t < 0.35:
            a = 128 - (128 - 31) * (t / 0.35)
        elif t < 0.65:
            a = 31 + 25 * ((t - 0.35) / 0.3)
        else:
            a = 56 + 144 * ((t - 0.65) / 0.35)
        shade.putpixel((0, y), int(a))
    shade = shade.resize((w, h))
    black = Image.new("RGB", (w, h), (0, 0, 0))
    bg = Image.blend(bg, black, 0.35)
    return Image.composite(black, bg, shade).convert("RGBA")


def glow(img, strength=1.0, thick=120):
    """Halo sur les bords : couleur 2 à gauche/droite, couleur 1 en haut/bas."""
    import numpy as np
    w, h = img.size
    t = thick * (w / 1600) * (0.85 + 0.4 * strength)
    xs = np.arange(w)[None, :].repeat(h, 0).astype(float)
    ys = np.arange(h)[:, None].repeat(w, 1).astype(float)
    dx = np.minimum(xs, w - 1 - xs)
    dy = np.minimum(ys, h - 1 - ys)
    ax = np.clip(1 - dx / t, 0, 1) ** 1.6
    ay = np.clip(1 - dy / t, 0, 1) ** 1.6
    k = 210 * (0.45 + 0.55 * strength)
    rgba = np.zeros((h, w, 4), dtype=float)
    total = ax + ay + 1e-6
    for c in range(3):
        rgba[..., c] = (ACCENT[c] * ay + ACCENT2[c] * ax) / total
    rgba[..., 3] = (1 - (1 - ax) * (1 - ay)) * k
    layer = Image.fromarray(rgba.astype("uint8"), "RGBA")
    return Image.alpha_composite(img, layer)


def shadowed_text(img, xy, text, fnt, fill, anchor="mm", blur=10, shadow=150):
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((xy[0], xy[1] + 4), text, font=fnt, fill=(0, 0, 0, shadow), anchor=anchor)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    img.alpha_composite(sh)
    # texte sur un calque à part pour que la transparence soit bien mélangée
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).text(xy, text, font=fnt, fill=fill, anchor=anchor)
    img.alpha_composite(layer)


def spaced(s):
    return "\u2009".join(s)


def clock(img, cx, top, scale=1.0, time="21:17"):
    shadowed_text(img, (cx, top), spaced("DIMANCHE 20 DÉCEMBRE"), font(INTER_SEMI, int(17 * scale)), (255, 255, 255, 205))
    shadowed_text(img, (cx, top + 125 * scale), time, font(ANTON, int(190 * scale)), (255, 255, 255, 240), blur=18)


def cover_3d(img, cx, cy, size, tilt=0.12, bounce=1.0):
    s = int(size * bounce)
    c = COVER.resize((s, s)).convert("RGBA")
    # coins arrondis
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], radius=int(s * 0.05), fill=255)
    c.putalpha(mask)
    # fausse perspective : le bord droit plus petit
    dy = int(s * tilt * 0.5)
    coeffs = find_coeffs(
        [(0, 0), (s, dy), (s, s - dy), (0, s)],
        [(0, 0), (s, 0), (s, s), (0, s)])
    c = c.transform((s, s), Image.PERSPECTIVE, coeffs, Image.BICUBIC)
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([cx - s / 2 + 10, cy - s / 2 + 30, cx + s / 2 + 10, cy + s / 2 + 30],
                                         radius=20, fill=(0, 0, 0, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(30))
    img.alpha_composite(sh)
    img.alpha_composite(c, (int(cx - s / 2), int(cy - s / 2)))


def find_coeffs(pa, pb):
    import numpy as np
    matrix = []
    for p1, p2 in zip(pa, pb):
        matrix.append([p1[0], p1[1], 1, 0, 0, 0, -p2[0] * p1[0], -p2[0] * p1[1]])
        matrix.append([0, 0, 0, p1[0], p1[1], 1, -p2[1] * p1[0], -p2[1] * p1[1]])
    A = np.array(matrix, dtype=float)
    B = np.array(pb).reshape(8)
    res = np.linalg.solve(A, B)
    return res.tolist()


def giant_words(img, cx, cy, words, lit, size=104):
    f = font(ANTON, size)
    rows, cur, length = [], [], 0
    for i, w in enumerate(words):
        if cur and (length + len(w) > 14 or len(cur) >= 3):
            rows.append(cur); cur, length = [], 0
        cur.append((i, w)); length += len(w) + 1
    if cur:
        rows.append(cur)
    line_h = size * 1.12
    y = cy - (len(rows) - 1) * line_h / 2
    d = ImageDraw.Draw(img)
    for row in rows:
        widths = [d.textlength(w, font=f) for _, w in row]
        total = sum(widths) + 22 * (len(row) - 1)
        x = cx - total / 2
        for (i, w), ww in zip(row, widths):
            if i < lit:
                color = (*ACCENT, 255) if i == lit - 1 else (255, 255, 255, 255)
                shadowed_text(img, (x + ww / 2, y), w, f, color, blur=12)
            x += ww + 22
        y += line_h


def glass_bar(img, cx, bottom, width=1000):
    w, h = img.size
    x0, y0, x1, y1 = cx - width / 2, bottom - 64, cx + width / 2, bottom
    region = img.crop((int(x0), int(y0), int(x1), int(y1))).filter(ImageFilter.GaussianBlur(14))
    mask = Image.new("L", region.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, region.width - 1, region.height - 1], radius=32, fill=255)
    img.paste(region, (int(x0), int(y0)), mask)
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    d.rounded_rectangle([x0, y0, x1, y1], radius=32, fill=(18, 18, 22, 190), outline=(255, 255, 255, 36), width=1)
    img.alpha_composite(over)
    d = ImageDraw.Draw(img)
    art = COVER.resize((46, 46))
    img.paste(art, (int(x0 + 12), int(y0 + 9)))
    d.text((x0 + 70, y0 + 14), TITLE, font=font(INTER, 15), fill=(255, 255, 255))
    d.text((x0 + 70, y0 + 34), ARTIST, font=font(INTER_REG, 12), fill=(200, 200, 205))
    # boutons
    bx = x0 + 300
    d.ellipse([bx + 60, y0 + 9, bx + 106, y0 + 55], fill=(255, 255, 255))
    d.rectangle([bx + 77, y0 + 22, bx + 81, y0 + 42], fill=(0, 0, 0))
    d.rectangle([bx + 86, y0 + 22, bx + 90, y0 + 42], fill=(0, 0, 0))
    for off, pts in ((0, [(bx + 30, y0 + 32), (bx + 44, y0 + 22), (bx + 44, y0 + 42)]),
                     (1, [(bx + 136, y0 + 32), (bx + 122, y0 + 22), (bx + 122, y0 + 42)])):
        d.polygon(pts, fill=(230, 230, 235))
    # barre de progression
    px0, px1 = bx + 190, x1 - 190
    d.rounded_rectangle([px0, y0 + 30, px1, y0 + 34], radius=2, fill=(255, 255, 255, 60))
    d.rounded_rectangle([px0, y0 + 30, px0 + (px1 - px0) * 0.42, y0 + 34], radius=2, fill=ACCENT)
    d.text((px0 - 42, y0 + 25), "1:24", font=font(INTER_REG, 11), fill=(200, 200, 205))
    d.text((px1 + 10, y0 + 25), "3:18", font=font(INTER_REG, 11), fill=(200, 200, 205))


def scene(style="giant", lit=3, strength=0.8, intro=False, bar=True, w=W, h=H):
    img = background(w, h)
    img = glow(img, strength)
    s = w / 1600
    clock(img, w / 2, 95 * s, s)
    cover_3d(img, w - 300 * s, h / 2 + 50 * s, int(330 * s), bounce=1 + 0.04 * strength)
    words = LINES[CURRENT].split()
    if intro:
        shadowed_text(img, (650 * s, 470 * s), spaced("EN COURS"), font(INTER, int(14 * s)), (*ACCENT, 255))
        shadowed_text(img, (650 * s, 570 * s), TITLE, font(ANTON, int(120 * s)), (255, 255, 255, 255), blur=14)
        shadowed_text(img, (650 * s, 670 * s), ARTIST, font(INTER, int(32 * s)), (255, 255, 255, 210))
    elif style == "giant":
        giant_words(img, 650 * s, 560 * s, words, lit, int(110 * s))
        shadowed_text(img, (650 * s, 760 * s), LINES[CURRENT + 1], font(ANTON, int(28 * s)), (255, 255, 255, 100))
    elif style == "karaoke":
        for k, i in enumerate(range(CURRENT - 2, CURRENT + 3)):
            y = (400 + k * 92) * s
            if i == CURRENT:
                f = font(ANTON, int(64 * s))
                d = ImageDraw.Draw(img)
                total = d.textlength(LINES[i], font=f)
                x = 650 * s - total / 2
                for j, wd in enumerate(LINES[i].split()):
                    ww = d.textlength(wd + " ", font=f)
                    shadowed_text(img, (x, y), wd, f, (*ACCENT, 255) if j < lit else (255, 255, 255, 255), anchor="lm")
                    x += ww
            else:
                shadowed_text(img, (650 * s, y), LINES[i], font(ANTON, int(38 * s)),
                              (255, 255, 255, 80 if i < CURRENT else 120))
    else:  # discret
        f = font(ANTON, int(36 * s))
        d = ImageDraw.Draw(img)
        tw = d.textlength(LINES[CURRENT], font=f)
        y = h - 190 * s
        over = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(over).rounded_rectangle([w / 2 - tw / 2 - 30, y - 34 * s, w / 2 + tw / 2 + 30, y + 30 * s],
                                               radius=40, fill=(0, 0, 0, 100), outline=(*ACCENT, 140))
        img.alpha_composite(over)
        x = w / 2 - tw / 2
        for j, wd in enumerate(LINES[CURRENT].split()):
            ww = d.textlength(wd + " ", font=f)
            shadowed_text(img, (x, y), wd, f, (255, 255, 255, 255 if j < lit else 110), anchor="lm")
            x += ww
    if bar:
        glass_bar(img, w / 2, h - 34 * s)
    return img


def save(img, name, width=None):
    if width:
        img = img.resize((width, int(img.height * width / img.width)), Image.LANCZOS)
    img.convert("RGB").save(os.path.join(OUT, name), quality=90)
    print("✓", name)


if __name__ == "__main__":
    import sys
    save(scene("giant", lit=6), "apercu-mots-geants.png")
    if "--un" in sys.argv:
        sys.exit(0)
    save(scene("karaoke", lit=3, bar=False), "apercu-karaoke.png", 1200)
    save(scene("minimal", lit=4, bar=False), "apercu-discret.png", 1200)
    save(scene(intro=True, bar=False), "apercu-transition.png", 1200)

    # Animation : les mots apparaissent un par un et le halo bat au tempo
    frames = []
    words = LINES[CURRENT].split()
    fps, seconds, bpm = 12, 5, 96
    for f in range(fps * seconds):
        t = f / fps
        lit = min(len(words), 1 + int(t / 0.55)) if t < 4.2 else len(words)
        beats = t * bpm / 60
        phase = beats - math.floor(beats)
        strength = math.exp(-phase * 5.5) * (1 if int(beats) % 4 == 0 else 0.72)
        frames.append(scene("giant", lit=lit, strength=strength, bar=False, w=800, h=500).convert("RGB"))
    pal = [fr.quantize(colors=128, method=Image.Quantize.MEDIANCUT) for fr in frames]
    pal[0].save(os.path.join(OUT, "demo.gif"), save_all=True, append_images=pal[1:],
                duration=int(1000 / fps), loop=0, optimize=True)
    print("✓ demo.gif")
