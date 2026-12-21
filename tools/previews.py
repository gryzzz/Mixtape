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
COVER_GRAY = COVER.convert("L").convert("RGB")
MONO = False
EMOJI_DIR = os.path.join(ROOT, "windows", "Mixtape", "Emoji")
EMOJI_LINE = "On brûle toute la nuit"
EMOJIS = [(1, "1f525"), (4, "1f319")]


def cover_img():
    return COVER_GRAY if MONO else COVER


def theme(a, b, mono=False):
    """Change les couleurs du halo et des accents (thèmes de l'app)."""
    global ACCENT, ACCENT2, MONO
    ACCENT, ACCENT2, MONO = a, b, mono


def emoji_png(code, size):
    im = Image.open(os.path.join(EMOJI_DIR, code + ".png")).convert("RGBA")
    return im.resize((size, size), Image.LANCZOS)


def paste_emoji(img, code, cx, cy, size, t):
    """Emoji qui surgit (t en secondes depuis le mot chanté), puis s'envole."""
    if t < 0:
        return
    if t < 0.45:
        k = t / 0.45
        scale = 0.2 + 0.8 * (1 - math.exp(-6 * k) * math.cos(9 * k))
        rot, dy, alpha = -30 + 40 * min(1, k * 1.4), 0, min(1, t / 0.15)
    elif t < 1.4:
        scale, rot, dy, alpha = 1, 10, 0, 1
    else:
        k = min(1, (t - 1.4) / 0.9)
        scale, rot, dy, alpha = 1 - 0.2 * k, 10 + 12 * k, -size * 1.3 * k * k, 1 - k * k
    if alpha <= 0.01:
        return
    sz = max(4, int(size * scale))
    em = emoji_png(code, sz).rotate(-rot, resample=Image.BICUBIC, expand=True)
    if alpha < 1:
        a = em.getchannel("A").point(lambda v: int(v * alpha))
        em.putalpha(a)
    img.alpha_composite(em, (int(cx - em.width / 2), int(cy + dy - em.height / 2)))


# ── Briques de la scène ────────────────────────────────────────────

def background(w, h, zoom=1.15):
    bg = cover_img().resize((int(w * zoom), int(w * zoom)))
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
    c = cover_img().resize((s, s)).convert("RGBA")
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


def giant_words(img, cx, cy, words, lit, size=104, emoji=None, emoji_t=0.8):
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
                for idx, code in (emoji or []):
                    if idx == i:
                        # chaque emoji part quand son mot est chanté (0,55 s par mot dans l'animation)
                        t = emoji_t if isinstance(emoji_t, (int, float)) else emoji_t.get(idx, 0.8)
                        paste_emoji(img, code, x + ww + size * 0.06, y - size * 0.5, int(size * 0.8), t)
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


def scene(style="giant", lit=3, strength=0.8, intro=False, bar=True, w=W, h=H,
          line=None, emoji=None, emoji_t=0.8):
    img = background(w, h)
    img = glow(img, strength)
    s = w / 1600
    clock(img, w / 2, 95 * s, s)
    cover_3d(img, w - 300 * s, h / 2 + 50 * s, int(330 * s), bounce=1 + 0.04 * strength)
    words = (line or LINES[CURRENT]).split()
    if intro:
        shadowed_text(img, (650 * s, 470 * s), spaced("EN COURS"), font(INTER, int(14 * s)), (*ACCENT, 255))
        shadowed_text(img, (650 * s, 570 * s), TITLE, font(ANTON, int(120 * s)), (255, 255, 255, 255), blur=14)
        shadowed_text(img, (650 * s, 670 * s), ARTIST, font(INTER, int(32 * s)), (255, 255, 255, 210))
    elif style == "giant":
        giant_words(img, 650 * s, 560 * s, words, lit, int(110 * s), emoji, emoji_t)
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

    # Emojis qui jaillissent avec les paroles
    save(scene("giant", lit=5, line=EMOJI_LINE, emoji=EMOJIS, emoji_t=0.9), "apercu-emojis.png", 1200)

    # Les 4 thèmes de couleur côte à côte
    themes = [("Pochette", (255, 60, 110), (255, 120, 190), False),
              ("Néon", (0, 235, 255), (255, 46, 219), False),
              ("Noir et blanc", (245, 245, 245), (158, 158, 158), True),
              ("Ma couleur", (51, 140, 255), (133, 186, 255), False)]
    tiles = []
    for name, a, b, mono in themes:
        theme(a, b, mono)
        tile = scene("giant", lit=6, bar=False, w=800, h=500)
        shadowed_text(tile, (400, 470), name.upper(), font(INTER, 18), (255, 255, 255, 235), blur=6)
        tiles.append(tile)
    theme((255, 60, 110), (255, 120, 190), False)
    grid = Image.new("RGBA", (1610, 1010), (0, 0, 0, 0))
    for k, tile in enumerate(tiles):
        grid.alpha_composite(tile, ((k % 2) * 810, (k // 2) * 510))
    grid.save(os.path.join(OUT, "apercu-themes.png"))
    print("✓ apercu-themes.png")

    # Image de partage (aperçu des liens GitHub, Discord, X…) : 1280 × 640
    card = Image.new("RGBA", (1280, 640), (12, 8, 14, 255))
    cd = ImageDraw.Draw(card)
    for y in range(640):
        t = y / 640
        cd.line([(0, y), (1280, y)], fill=(int(24 + 30 * t), int(10 + 4 * t), int(22 + 10 * t), 255))
    halo = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).ellipse([600, 40, 1300, 640], fill=(*ACCENT, 110))
    card.alpha_composite(halo.filter(ImageFilter.GaussianBlur(120)))
    shot = scene("giant", lit=6, bar=False, w=736, h=460)
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, shot.width - 1, shot.height - 1], radius=22, fill=255)
    shadow = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([500, 120, 500 + 736, 120 + 460], radius=22, fill=(0, 0, 0, 200))
    card.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(28)))
    shot.putalpha(mask)
    card.alpha_composite(shot, (496, 90))
    icon = Image.open(os.path.join(OUT, "icon.png")).convert("RGBA").resize((84, 84), Image.LANCZOS)
    card.alpha_composite(icon, (60, 120))
    d = ImageDraw.Draw(card)
    d.text((56, 222), "Mixtape", font=font(ANTON, 96), fill=(255, 255, 255))
    d.text((62, 360), "Your desktop becomes a", font=font(INTER_SEMI, 25), fill=(255, 255, 255, 235))
    d.text((62, 394), "live lyrics wallpaper", font=font(INTER_SEMI, 25), fill=(255, 255, 255, 235))
    d.text((62, 428), "for Spotify.", font=font(INTER_SEMI, 25), fill=(255, 255, 255, 235))
    d.text((62, 492), "macOS · Windows · free & open source", font=font(INTER, 17), fill=(*ACCENT, 255))
    card.convert("RGB").save(os.path.join(OUT, "social-preview.png"))
    print("✓ social-preview.png")

    # Animation : les mots apparaissent un par un, le halo bat au tempo, l'emoji jaillit
    frames = []
    words = EMOJI_LINE.split()
    fps, seconds, bpm = 12, 5, 96
    step = 0.55
    for f in range(fps * seconds):
        t = f / fps
        lit = min(len(words), 1 + int(t / step)) if t < 4.2 else len(words)
        beats = t * bpm / 60
        phase = beats - math.floor(beats)
        strength = math.exp(-phase * 5.5) * (1 if int(beats) % 4 == 0 else 0.72)
        frames.append(scene("giant", lit=lit, strength=strength, bar=False, w=800, h=500,
                            line=EMOJI_LINE, emoji=EMOJIS,
                            emoji_t={i: t - i * step for i, _ in EMOJIS}).convert("RGB"))
    pal = [fr.quantize(colors=160, method=Image.Quantize.MEDIANCUT) for fr in frames]
    pal[0].save(os.path.join(OUT, "demo.gif"), save_all=True, append_images=pal[1:],
                duration=int(1000 / fps), loop=0, optimize=True)
    print("✓ demo.gif")
