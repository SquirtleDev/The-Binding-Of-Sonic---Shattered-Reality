#!/usr/bin/env python3
"""Refresh Sonic: Shattered Reality cover / icon / store art.

Source of truth: key-art.png (original Genesis-style pixel art) for covers
and icon, and real playtest snapshot data (positions/enemies/rooms) rendered
by ../playtest/screenshots.py for store shots. No stretch, no watermarks.
Re-run: python3 make_art.py
"""
import importlib.util, json, os, shutil
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ART = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(ART)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
NAVY, GOLD, CYAN, WHITE = (7, 11, 30), (255, 205, 30), (110, 225, 255), (255, 255, 255)

spec = importlib.util.spec_from_file_location("screenshots", os.path.join(ROOT, "playtest", "screenshots.py"))
shots = importlib.util.module_from_spec(spec); spec.loader.exec_module(shots)


def font(n): return ImageFont.truetype(BOLD, n)

def cover_crop(im, w, h, fx=0.5, fy=0.5):
    """Crop to aspect w:h (no stretch), focal point fx/fy in 0..1."""
    s = max(w / im.width, h / im.height)
    cw, ch = int(w / s), int(h / s)
    x = min(max(int(fx * im.width - cw / 2), 0), im.width - cw)
    y = min(max(int(fy * im.height - ch / 2), 0), im.height - ch)
    return im.crop((x, y, x + cw, y + ch)).resize((w, h), Image.LANCZOS)

def checker(d, x, y, w, h, cell=32):
    for i, cx in enumerate(range(x, x + w, cell)):
        for j, cy in enumerate(range(y, y + h, cell)):
            d.rectangle([cx, cy, min(cx + cell, x + w) - 1, min(cy + cell, y + h) - 1],
                        fill=(196, 132, 62) if (i + j) % 2 == 0 else (110, 64, 28))

def gradient_text(base, xy, text, fnt, top, bottom, stroke=6, anchor="mm"):
    mask = Image.new('L', base.size, 0)
    ImageDraw.Draw(mask).text(xy, text, font=fnt, fill=255, anchor=anchor, stroke_width=stroke)
    bbox = ImageDraw.Draw(base).textbbox(xy, text, font=fnt, anchor=anchor)
    grad = Image.new('RGB', base.size)
    gd = ImageDraw.Draw(grad)
    for y in range(base.height):
        t = min(1.0, max(0.0, (y - bbox[1]) / max(1, bbox[3] - bbox[1])))
        gd.line([(0, y), (base.width, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    # dark outline first, then gradient fill on the inner mask
    out_d = ImageDraw.Draw(base)
    out_d.text(xy, text, font=fnt, fill=(8, 8, 20), anchor=anchor, stroke_width=stroke + 4, stroke_fill=(8, 8, 20))
    inner = Image.new('L', base.size, 0)
    ImageDraw.Draw(inner).text(xy, text, font=fnt, fill=255, anchor=anchor)
    base.paste(grad, (0, 0), inner)

def pill(d, cx, cy, text, fnt, fg=WHITE, bg=(8, 12, 34), outline=GOLD):
    tw = d.textlength(text, font=fnt)
    d.rounded_rectangle([cx - tw / 2 - 22, cy - 26, cx + tw / 2 + 22, cy + 26], 26, fill=bg, outline=outline, width=3)
    d.text((cx, cy), text, font=fnt, fill=fg, anchor="mm")
    return tw + 44

def scrim(base, y0, strength=235):
    ov = Image.new('RGBA', base.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for y in range(y0, base.height):
        od.line([(0, y), (base.width, y)], fill=NAVY + (int(strength * (y - y0) / max(1, base.height - y0)),))
    base.alpha_composite(ov)

def save(im, name):
    p = os.path.join(ART, name)
    im.convert('RGB').save(p, optimize=True)
    print(name, im.size, f"{os.path.getsize(p)//1024} KB")
    return p


key = Image.open(os.path.join(ART, "key-art.png")).convert('RGB')
key = ImageEnhance.Color(key).enhance(1.04)
key = ImageEnhance.Sharpness(key).enhance(1.15)
print("key-art.png", key.size, "master kept as-is (enhance is in-memory only, no compounding)")

# ---- landscape cover 1920x1080: Sonic left, Eggman right, title low ----
cov = cover_crop(key, 1920, 1080, fx=0.50, fy=0.42).convert('RGBA')
scrim(cov, 700)
d = ImageDraw.Draw(cov)
checker(d, 0, 0, 1920, 20, 40)
d.rectangle([0, 20, 1920, 26], fill=GOLD)
pill(d, 960, 64, "A STORY ROGUELIKE", font(30), fg=CYAN)
gradient_text(cov, (960, 905), "SONIC: SHATTERED REALITY", font(96), (255, 240, 150), (255, 170, 0))
d = ImageDraw.Draw(cov)
d.text((960, 972), "3 chapters  ·  procedural floors  ·  boss fights", font=font(38), fill=CYAN, anchor="mm",
       stroke_width=3, stroke_fill=(0, 0, 0))
save(cov, "cover-1920x1080.png")

# ---- portrait cover 1080x1350: Sonic art up top, stacked title below ----
por = Image.new('RGBA', (1080, 1350), NAVY + (255,))
por.paste(cover_crop(key, 1080, 830, fx=0.24, fy=0.50), (0, 0))
scrim(por, 640, 200)
d = ImageDraw.Draw(por)
checker(d, 0, 830, 1080, 28, 36)
d.rectangle([0, 858, 1080, 864], fill=GOLD)
gradient_text(por, (540, 945), "SONIC:", font(104), (255, 240, 150), (255, 170, 0))
gradient_text(por, (540, 1052), "SHATTERED REALITY", font(82), (255, 240, 150), (255, 170, 0))
d = ImageDraw.Draw(por)
d.text((540, 1140), "A Binding-of-Isaac-style story roguelike", font=font(34), fill=CYAN, anchor="mm")
labels = ["3 CHAPTERS", "PROCEDURAL FLOORS", "BOSS FIGHTS"]
widths = [d.textlength(t, font=font(27)) + 44 for t in labels]
x = 540 - (sum(widths) + 24) / 2
for t, w in zip(labels, widths):
    pill(d, x + w / 2, 1235, t, font(27))
    x += w + 12
save(por, "cover-portrait.png")

# ---- icon 1024: Sonic spin-ball big and readable at small size ----
icon = cover_crop(key, 1024, 1024, fx=0.215, fy=0.56).convert('RGBA')
d = ImageDraw.Draw(icon)
d.rectangle([0, 0, 1023, 1023], outline=(8, 8, 20), width=28)
d.rectangle([28, 28, 995, 995], outline=GOLD, width=10)
save(icon, "icon-1024.png")
shutil.copyfile(os.path.join(ART, "icon-1024.png"), os.path.join(ART, "app-icon-1024.png"))
print("app-icon-1024.png (copy of icon-1024)")

# ---- store shots 1920x1080 from real snapshot data ----
data = json.load(open(os.path.join(ROOT, "playtest", "last-run.json")))
snaps = data.get('snapshots') or []
def best(chapter=None, exclude=()):
    cands = [(len(s['enemies']), i, s) for i, s in enumerate(snaps)
             if i not in exclude and (chapter is None or s['chapter'] == chapter)]
    cands.sort(reverse=True)
    return cands[0][1], cands[0][2]

picks, used = [], []
for ch in (1, 2, 3, None):
    i, s = best(ch, used); used.append(i); picks.append((i, s))
print("store snapshots:", [(i, s['chapter'], s['floor'], len(s['enemies'])) for i, s in picks])

CALLS = [
    ("TWIN-STICK RING COMBAT", "Blast through rooms of rogue Badniks"),
    ("EVERY RUN IS DIFFERENT", "Procedural floors · treasure · shops · boss rooms"),
    ("THREE SHATTERED CHAPTERS", "Green Shatter → Clockwork Ruin → The Void Egg"),
    ("STACK ITEMS. BREAK THE GAME.", "Twin rings, homing, magnet, dash & more"),
]
backdrop = cover_crop(key, 1920, 1080, fx=0.5, fy=0.45).filter(ImageFilter.GaussianBlur(14))
backdrop = ImageEnhance.Brightness(backdrop).enhance(0.42)
for n, ((i, s), (title, sub)) in enumerate(zip(picks, CALLS), 1):
    game = shots.render(s)  # 1334x750 real snapshot data
    im = backdrop.copy().convert('RGBA')
    d = ImageDraw.Draw(im)
    checker(d, 0, 0, 1920, 16, 40)
    d.rectangle([0, 16, 1920, 21], fill=GOLD)
    gradient_text(im, (960, 88), title, font(76), (255, 244, 170), (255, 166, 0), stroke=5)
    d = ImageDraw.Draw(im)
    d.text((960, 162), sub, font=font(37), fill=CYAN, anchor="mm", stroke_width=3, stroke_fill=(0, 0, 0))
    gw, gh = 1470, int(1470 * 750 / 1334)  # 1470x826, exact aspect, no stretch
    gx, gy = (1920 - gw) // 2, 205
    d.rounded_rectangle([gx - 10, gy - 10, gx + gw + 10, gy + gh + 10], 14, fill=(8, 10, 26), outline=GOLD, width=5)
    im.paste(game.resize((gw, gh), Image.NEAREST), (gx, gy))
    d = ImageDraw.Draw(im)
    pill(d, 960, 1062 - 26, f"CHAPTER {s['chapter']} · FLOOR {s['floor']}", font(27), fg=GOLD)
    save(im, f"store-{n}.png")

# ---- preview contact sheet ----
sheet_w, pad, label_h = 1920, 36, 44
cov_s = Image.open(os.path.join(ART, "cover-1920x1080.png")).resize((1240, 698), Image.LANCZOS)
por_s = Image.open(os.path.join(ART, "cover-portrait.png")).resize((560, 700), Image.LANCZOS)
ico_s = Image.open(os.path.join(ART, "icon-1024.png")).resize((560, 560), Image.LANCZOS)
store_s = [Image.open(os.path.join(ART, f"store-{n}.png")).resize((900, 506), Image.LANCZOS) for n in range(1, 5)]
row1_h = max(cov_s.height, por_s.height) + label_h
row2_h = ico_s.height + label_h
row3_h = 2 * (store_s[0].height + label_h)
sheet = Image.new('RGB', (sheet_w, 110 + row1_h + pad + row2_h + pad + row3_h + pad), NAVY)
d = ImageDraw.Draw(sheet)
checker(d, 0, 0, sheet_w, 16, 40)
d.text((pad, 58), "SONIC: SHATTERED REALITY — ART PREVIEW", font=font(44), fill=GOLD, anchor="lm")
def place(im, x, y, label):
    sheet.paste(im, (x, y))
    d.rectangle([x, y, x + im.width - 1, y + im.height - 1], outline=(90, 100, 140), width=2)
    d.text((x + 4, y + im.height + 8), label, font=font(26), fill=(200, 215, 255))
y = 110
place(cov_s, pad, y, "cover-1920x1080.png")
place(por_s, pad + 1240 + 28, y, "cover-portrait.png")
y += row1_h + pad
place(ico_s, pad, y, "icon-1024.png / app-icon-1024.png")
key_s = Image.open(os.path.join(ART, "key-art.png")).resize((1240, 590), Image.LANCZOS)
place(key_s, pad + 620, y, "key-art.png (2288x1088)")
y += row2_h + pad
for n, im in enumerate(store_s):
    place(im, pad + (n % 2) * (900 + 28), y + (n // 2) * (506 + label_h), f"store-{n+1}.png")
save(sheet, "preview-contact-sheet.png")
print("done")
