#!/usr/bin/env python3
"""Render playtest snapshots (from bot.js last-run.json) to PNG screenshots.

Positions / enemies / pickups / rooms come straight from the snapshot data;
only the rendering is presentation-grade: original Genesis-style pixel
sprites (string maps, nearest-neighbour), chapter floor/wall themes and a
clean HUD instead of debug circles and labels. Importable: render(s, path).
"""
import hashlib, json, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1334, 750
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

# chapter -> (floorA, floorB, wall, wallDark, accent, bg)
THEMES = [
    ((24, 92, 46), (18, 72, 36), (146, 92, 40), (92, 54, 22), (64, 200, 90), (6, 18, 26)),    # Green Shatter
    ((84, 58, 34), (66, 44, 26), (58, 58, 70), (34, 34, 44), (255, 170, 40), (14, 10, 20)),   # Clockwork Ruin
    ((44, 26, 82), (34, 18, 64), (30, 20, 58), (18, 12, 38), (190, 90, 255), (8, 6, 24)),      # The Void Egg
]

SONIC = [
"....BB........BB....",
"...BBBB......BBBB...",
"..BBBBBBBBBBBBBBBB..",
".BBBBBBBBBBBBBBBBBB.",
"BBBBBBBBBBBBBBBBBBBB",
"BBBBWWWWBBBBWWWWBBBB",
"BBBWWKKWWBBWWKKWWBBB",
"BBBWWKKWWBBWWKKWWBBB",
".BBBWWWWBBBBWWWWBBB.",
"..BBBTTTTTTTTTTBBB..",
"...BTTTTKKKKTTTTB...",
"....TTTTTTTTTTTT....",
"..TT.BBBBBBBBBB.TT..",
".TTT.BBTTTTTTBB.TTT.",
".TT..BTTTTTTTTB..TT.",
".....BTTTTTTTTB.....",
"......BBBBBBBB......",
".....BBB....BBB.....",
"....RRRR....RRRR....",
"...RRWWRR..RRWWRR...",
"..RRRRRRR..RRRRRRR..",
]
SONIC_PAL = {'B': (36, 86, 232), 'W': (255, 255, 255), 'K': (16, 16, 28),
             'T': (242, 200, 148), 'R': (227, 40, 48)}

BADNIK = [
"......KKKKKK......",
"....KKBBBBBBKK....",
"..KKBBBBBBBBBBKK..",
".KBBWWBBBBBBWWBBK.",
".KBWKKWBBBBWKKWBK.",
"KBBBBBBBBBBBBBBBBK",
"KBBBBBBBBBBBBBBBBK",
"KBBDDDDDDDDDDDDBBK",
"KBBDDKKDDKKDDDDBBK",
".KBDDDDDDDDDDDDBK.",
"..KBBBBBBBBBBBBK..",
"...KKKKKKKKKKKK...",
".....KGGGGGGK.....",
"....KGGKKKKGGK....",
"....KGGGGGGGGK....",
".....KKKKKKKK.....",
]
HEART = [".XX...XX.", "XXXX.XXXX", "XXXXXXXXX", "XXXXXXXXX",
         ".XXXXXXX.", "..XXXXX..", "...XXX...", "....X...."]

# kind -> (body, dark, scale)
KINDS = {
    'chaser':   ((227, 51, 51),   (140, 24, 24), 4),
    'shooter':  ((255, 136, 0),   (150, 74, 0), 4),
    'dasher':   ((240, 210, 30),  (150, 124, 0), 4),
    'tank':     ((150, 156, 170), (80, 86, 100), 5),
    'splitter': ((51, 204, 81),   (24, 120, 44), 4),
    'orbiter':  ((204, 51, 255),  (116, 20, 150), 4),
    'mini':     ((102, 255, 102), (40, 150, 50), 3),
    'boss':     ((255, 0, 170),   (140, 0, 96), 7),
    'turret':   ((170, 176, 190), (96, 102, 118), 4),
    'weaver':   ((0, 204, 255),   (0, 116, 150), 4),
    'bomber':   ((60, 60, 72),    (24, 24, 32), 4),
    'healer':   ((245, 245, 250), (170, 170, 190), 4),
}


def sprite(rows, pal, scale):
    im = Image.new('RGBA', (len(rows[0]) * scale, len(rows) * scale), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in pal:
                d.rectangle([x * scale, y * scale, (x + 1) * scale - 1, (y + 1) * scale - 1], fill=pal[c] + (255,))
    return im


def shadow(img, cx, cy, rw):
    ov = Image.new('RGBA', img.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov).ellipse([cx - rw, cy - rw // 4, cx + rw, cy + rw // 4], fill=(0, 0, 0, 110))
    img.alpha_composite(ov)


def badnik(kind):
    body, dark, sc = KINDS.get(kind, KINDS['chaser'])
    pal = {'K': (18, 18, 26), 'B': body, 'D': dark, 'W': (255, 255, 255), 'G': (90, 96, 110)}
    im = sprite(BADNIK, pal, sc)
    d = ImageDraw.Draw(im)
    w, h = im.size
    u = sc  # one pixel unit
    if kind in ('shooter', 'turret'):  # cannon barrel
        d.rectangle([w // 2 - u, -0, w // 2 + u, 3 * u], fill=(70, 76, 90, 255), outline=(18, 18, 26, 255))
        d.ellipse([w // 2 - u, 0, w // 2 + u, 2 * u], fill=(255, 60, 60, 255))
    if kind == 'dasher':  # speed fins
        for s in (-1, 1):
            d.polygon([(w // 2 + s * 7 * u, 4 * u), (w // 2 + s * 11 * u, 1 * u), (w // 2 + s * 8 * u, 7 * u)], fill=dark + (255,))
    if kind == 'splitter':  # crack
        d.line([w // 2, u, w // 2 - 2 * u, 5 * u, w // 2 + u, 9 * u], fill=(18, 18, 26, 255), width=u)
    if kind == 'orbiter':  # orbit ring
        d.ellipse([-3 * u, h // 3, w + 3 * u, 2 * h // 3], outline=(255, 220, 80, 255), width=u)
    if kind == 'healer':  # cross
        d.rectangle([w // 2 - u, 2 * u, w // 2 + u, 6 * u], fill=(255, 60, 80, 255))
        d.rectangle([w // 2 - 3 * u, 3 * u, w // 2 + 3 * u, 5 * u], fill=(255, 60, 80, 255))
    if kind == 'bomber':  # fuse + spark
        d.line([w // 2, 0, w // 2 + 2 * u, -2 * u], fill=(200, 160, 90, 255), width=u)
        d.ellipse([w // 2 + u, -3 * u, w // 2 + 3 * u, -u], fill=(255, 200, 40, 255))
    if kind == 'tank':  # armor plate + rivets
        d.rectangle([2 * u, 5 * u, w - 2 * u, 7 * u], fill=dark + (255,))
        for x in (3, 8, 13):
            d.ellipse([x * u, 5 * u, x * u + u, 6 * u], fill=(230, 235, 245, 255))
    if kind == 'weaver':  # zigzag stripe
        pts = [(2 * u + i * 3 * u, (6 if i % 2 else 4) * u) for i in range(6)]
        d.line(pts, fill=(255, 255, 255, 255), width=u)
    return im


def ring(d, cx, cy, r):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 200, 30), width=max(3, r // 3))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 240, 170), width=2)


def render(s, path=None):
    fa, fb, wall, wall_d, accent, bg = THEMES[min(2, max(0, s['chapter'] - 1))]
    img = Image.new('RGBA', (W, H), bg + (255,))
    d = ImageDraw.Draw(img)
    # subtle background checker + stars/speckle
    for x in range(0, W, 64):
        for y in range(0, H, 64):
            if (x // 64 + y // 64) % 2 == 0:
                d.rectangle([x, y, x + 63, y + 63], fill=tuple(min(255, c + 7) for c in bg))
    Y = lambda y: H - y
    # room floor (game coords: x 150..1184, y 105..660)
    for tx in range(12):
        for ty in range(7):
            x0, y1 = 150 + tx * 86, Y(105 + ty * 86)
            d.rectangle([x0, y1 - 86, x0 + 85, y1], fill=fa if (tx + ty) % 2 == 0 else fb)
            h = int(hashlib.md5(f"{s['chapter']}-{tx}-{ty}".encode()).hexdigest(), 16)
            for k in range(5):  # deterministic speckle / sparkle
                px, py = x0 + (h >> (k * 7)) % 78 + 4, y1 - 82 + (h >> (k * 5 + 3)) % 78
                d.rectangle([px, py, px + 3, py + 3], fill=tuple(min(255, c + 26) for c in (fa if (tx + ty) % 2 == 0 else fb)))
            if h % 9 == 0:  # chapter accent motif: flower / rivet / star
                cx, cy = x0 + 43, y1 - 43
                d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=accent)
                d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(255, 240, 180))
    # walls: checker blocks with lit top edge
    def wall_run(x0, y0, x1, y1, horiz):
        n = int(((x1 - x0) if horiz else (y1 - y0)) // 43)
        for i in range(n):
            c = wall if i % 2 == 0 else wall_d
            if horiz:
                d.rectangle([x0 + i * 43, y0, x0 + (i + 1) * 43 - 1, y1], fill=c)
            else:
                d.rectangle([x0, y0 + i * 43, x1, y0 + (i + 1) * 43 - 1], fill=c)
    wall_run(116, Y(694), 1218, Y(660), True)
    wall_run(116, Y(105), 1218, Y(71), True)
    wall_run(116, Y(694), 150, Y(71), False)
    wall_run(1184, Y(694), 1218, Y(71), False)
    d.rectangle([116, Y(694), 1218, Y(688)], fill=accent)
    d.rectangle([116, Y(694), 1218, Y(71)], outline=(10, 10, 18), width=3)
    d.rectangle([150, Y(660), 1184, Y(105)], outline=(10, 10, 18), width=3)
    # obstacles: breakable crate vs solid checker pillar
    for o in s['obstacles']:
        x0, y0, x1, y1 = o['x'], Y(o['y'] + o['h']), o['x'] + o['w'], Y(o['y'])
        shadow(img, (x0 + x1) // 2, y1, (x1 - x0) // 2)
        d = ImageDraw.Draw(img)
        if o.get('hp', 0) >= 9999:
            for i in range(2):
                for j in range(2):
                    d.rectangle([x0 + i * o['w'] // 2, y0 + j * o['h'] // 2,
                                 x0 + (i + 1) * o['w'] // 2 - 1, y0 + (j + 1) * o['h'] // 2 - 1],
                                fill=wall if (i + j) % 2 == 0 else wall_d)
            d.rectangle([x0, y0, x1, y0 + 8], fill=accent)
        else:
            d.rectangle([x0, y0, x1, y1], fill=(168, 108, 52), outline=(92, 54, 22), width=4)
            d.line([x0, y0, x1, y1], fill=(120, 74, 32), width=5)
            d.line([x0, y1, x1, y0], fill=(120, 74, 32), width=5)
            d.rectangle([x0, y0, x1, y1], outline=(92, 54, 22), width=4)
    # pickups
    for p in s['pickups']:
        cx, cy, kind = p['x'], Y(p['y']), str(p.get('kind', 'ring')).lower()
        shadow(img, cx, cy + 16, 18)
        d = ImageDraw.Draw(img)
        if 'key' in kind:
            d.ellipse([cx - 16, cy - 16, cx + 2, cy + 2], outline=(255, 200, 30), width=6)
            d.line([cx, cy, cx + 22, cy + 22], fill=(255, 200, 30), width=7)
            d.line([cx + 14, cy + 14, cx + 22, cy + 8], fill=(255, 200, 30), width=6)
            d.line([cx + 20, cy + 20, cx + 28, cy + 14], fill=(255, 200, 30), width=6)
        elif 'bomb' in kind:
            d.ellipse([cx - 15, cy - 12, cx + 15, cy + 18], fill=(36, 38, 52), outline=(10, 10, 18), width=3)
            d.rectangle([cx - 5, cy - 20, cx + 5, cy - 12], fill=(120, 126, 140))
        elif 'heart' in kind or 'hp' in kind:
            img.alpha_composite(sprite(HEART, {'X': (255, 60, 80)}, 4), (cx - 18, cy - 16))
            d = ImageDraw.Draw(img)
        else:
            ring(d, cx, cy, 15)
    if s.get('portal'):
        cx, cy = s['portal']['x'], Y(s['portal']['y'])
        for r, c in ((52, (0, 200, 255)), (40, (120, 240, 255)), (28, (0, 160, 255))):
            d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=c, width=7)
    # enemies (sorted by y for overlap), slim HP bar only when damaged
    for e in sorted(s['enemies'], key=lambda e: -e['y']):
        cx, cy = e['x'], Y(e['y'])
        sp = badnik(e['kind'])
        shadow(img, cx, cy + sp.height // 2 - 4, sp.width // 3)
        img.alpha_composite(sp, (int(cx - sp.width / 2), int(cy - sp.height / 2)))
        d = ImageDraw.Draw(img)
        if e['hp'] < e['maxHp']:
            bw = max(44, sp.width - 8)
            d.rectangle([cx - bw // 2, cy - sp.height // 2 - 14, cx + bw // 2, cy - sp.height // 2 - 7], fill=(10, 10, 18))
            d.rectangle([cx - bw // 2 + 1, cy - sp.height // 2 - 13,
                         cx - bw // 2 + 1 + (bw - 2) * max(0, e['hp'] / e['maxHp']), cy - sp.height // 2 - 8],
                        fill=(80, 230, 90))
    # player
    px, py = s['player']['x'], Y(s['player']['y'])
    sp = sprite(SONIC, SONIC_PAL, 4)
    shadow(img, px, py + sp.height // 2 - 2, 34)
    img.alpha_composite(sp, (int(px - sp.width / 2), int(py - sp.height / 2)))
    d = ImageDraw.Draw(img)
    # HUD: hearts + counters top-left, chapter pill centre, minimap top-right
    f = ImageFont.truetype(FONT, 24)
    for i in range(int(s['maxHp'])):
        col = (255, 60, 80) if i < int(s['hp']) else (70, 70, 88)
        img.alpha_composite(sprite(HEART, {'X': col}, 3), (24 + i * 32, 18))
    d = ImageDraw.Draw(img)
    ring(d, 42, 72, 13)
    d.text((64, 58), f"x {s['rings']}", font=f, fill=(255, 220, 80), stroke_width=2, stroke_fill=(0, 0, 0))
    d.text((150, 58), f"KEY {s['keys']}   BOMB {s['bombs']}", font=f, fill=(235, 240, 255),
           stroke_width=2, stroke_fill=(0, 0, 0))
    label = f"CHAPTER {s['chapter']}  ·  FLOOR {s['floor']}" + ("  ·  BOSS" if s['roomType'] == 'boss' else "")
    tw = d.textlength(label, font=f)
    d.rounded_rectangle([W / 2 - tw / 2 - 18, 14, W / 2 + tw / 2 + 18, 52], 19, fill=(8, 10, 26, 220), outline=accent, width=2)
    d.text((W / 2 - tw / 2, 20), label, font=f, fill=(255, 255, 255))
    rooms = [(int(r['k'].split(',')[0]), int(r['k'].split(',')[1]), r) for r in s['rooms']]
    if rooms:
        xs = [r[0] for r in rooms]; ys = [r[1] for r in rooms]
        cell = 17
        mw, mh = (max(xs) - min(xs) + 1) * cell, (max(ys) - min(ys) + 1) * cell
        ox, oy = W - 24 - mw, 16
        d.rounded_rectangle([ox - 8, oy - 8, ox + mw + 8, oy + mh + 8], 8, fill=(8, 10, 26, 220), outline=(90, 100, 140), width=2)
        for x, y, r in rooms:
            cur = (x == s['current']['x'] and y == s['current']['y'])
            c = (255, 255, 255) if cur else (255, 60, 60) if r['v'] == 'boss' else (255, 210, 40) if r['v'] == 'treasure' \
                else (0, 220, 220) if r['v'] == 'shop' else (110, 150, 190) if r['visited'] else (52, 56, 76)
            cx, cy = ox + (x - min(xs)) * cell, oy + (max(ys) - y) * cell
            d.rectangle([cx + 1, cy + 1, cx + cell - 2, cy + cell - 2], fill=c)
    out = img.convert('RGB')
    if path:
        out.save(path, optimize=True)
    return out


if __name__ == '__main__':
    data = json.load(open(os.path.join(HERE, 'last-run.json')))
    snaps = data.get('snapshots') or []
    for i, s in enumerate(snaps):
        render(s, os.path.join(HERE, f'shot-{i:02d}-floor{s["floor"]}-{s["roomType"]}.png'))
    print(f'rendered {len(snaps)} screenshots')
