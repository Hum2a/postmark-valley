#!/usr/bin/env python3
"""Original 64x64 achievement icons (#96), drawn in code with PIL.

One unlocked + one locked (greyscale, dimmed) PNG per achievement in
scripts/achievements.gd, written to assets/achievements/. Steamworks
wants exactly 64x64. Re-run after editing DEFINITIONS:
    python3 tools/make_achievement_icons.py
"""
import math
import os
import re

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "achievements")
SS = 4  # supersample factor
SIZE = 64 * SS

# id -> (background, glyph) ; glyphs are simple original shapes below.
ICONS = {
    "FIRST_DELIVERY": ((0.72, 0.22, 0.20), "envelope"),
    "DELIVERIES_10": ((0.85, 0.45, 0.20), "envelope10"),
    "DELIVERIES_50": ((0.85, 0.62, 0.15), "envelope50"),
    "DELIVERIES_100": ((0.95, 0.78, 0.20), "crown"),
    "FIRST_ROUND": ((0.30, 0.55, 0.35), "tick"),
    "ROUNDS_7": ((0.25, 0.50, 0.55), "calendar"),
    "DAY_7": ((0.35, 0.55, 0.80), "sun"),
    "GATE_OPEN": ((0.55, 0.40, 0.25), "gate"),
    "TRUST_25": ((0.80, 0.35, 0.50), "heart"),
    "BELL_25": ((0.90, 0.70, 0.25), "bell"),
    "SEASON_SPRING": ((0.55, 0.80, 0.45), "flower"),
    "SEASON_SUMMER": ((0.95, 0.80, 0.30), "sun"),
    "SEASON_AUTUMN": ((0.85, 0.50, 0.20), "leaf"),
    "SEASON_WINTER": ((0.65, 0.80, 0.95), "snow"),
    "ALL_SEASONS": ((0.45, 0.45, 0.75), "four"),
    "NIGHT_OWL": ((0.16, 0.20, 0.42), "moon"),
    "PHOTOGRAPHER": ((0.30, 0.35, 0.45), "camera"),
    "MAP_READER": ((0.80, 0.72, 0.50), "map"),
}


def c(rgb, a=255):
    return tuple(int(v * 255) for v in rgb) + (a,)


CREAM = c((0.98, 0.95, 0.88))
INK = c((0.20, 0.16, 0.14))


def star(d, cx, cy, r, fill):
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        rad = r if i % 2 == 0 else r * 0.45
        pts.append((cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
    d.polygon(pts, fill=fill)


def envelope(d, cx, cy, w, label=None):
    h = w * 0.66
    d.rounded_rectangle([cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2],
                        radius=8 * SS // 4, fill=CREAM, outline=INK, width=3 * SS // 4)
    d.line([cx - w / 2, cy - h / 2, cx, cy + h * 0.08], fill=INK, width=3 * SS // 4)
    d.line([cx + w / 2, cy - h / 2, cx, cy + h * 0.08], fill=INK, width=3 * SS // 4)
    star(d, cx + w * 0.32, cy - h * 0.28, 7 * SS // 4, c((0.85, 0.25, 0.22)))
    if label:
        font = ImageFont.load_default(size=11 * SS)
        d.text((cx, cy + h * 0.30), label, font=font, fill=INK, anchor="mm")


def draw_glyph(d, glyph):
    cx = cy = SIZE / 2
    u = SS  # unit
    if glyph == "envelope":
        envelope(d, cx, cy, 40 * u)
    elif glyph == "envelope10":
        envelope(d, cx, cy, 40 * u, "10")
    elif glyph == "envelope50":
        envelope(d, cx, cy, 40 * u, "50")
    elif glyph == "crown":
        envelope(d, cx, cy + 8 * u, 38 * u)
        d.polygon([(cx - 16 * u, cy - 12 * u), (cx - 16 * u, cy - 24 * u),
                   (cx - 6 * u, cy - 16 * u), (cx, cy - 27 * u),
                   (cx + 6 * u, cy - 16 * u), (cx + 16 * u, cy - 24 * u),
                   (cx + 16 * u, cy - 12 * u)], fill=c((1.0, 0.85, 0.25)),
                  outline=INK)
    elif glyph == "tick":
        d.ellipse([cx - 20 * u, cy - 20 * u, cx + 20 * u, cy + 20 * u],
                  fill=CREAM, outline=INK, width=3 * u // 2)
        d.line([cx - 11 * u, cy, cx - 3 * u, cy + 9 * u, cx + 12 * u, cy - 10 * u],
               fill=c((0.25, 0.6, 0.3)), width=6 * u, joint="curve")
    elif glyph == "calendar":
        d.rounded_rectangle([cx - 18 * u, cy - 16 * u, cx + 18 * u, cy + 18 * u],
                            radius=4 * u, fill=CREAM, outline=INK, width=3 * u // 2)
        d.rectangle([cx - 18 * u, cy - 16 * u, cx + 18 * u, cy - 6 * u],
                    fill=c((0.72, 0.22, 0.2)))
        font = ImageFont.load_default(size=16 * u)
        d.text((cx, cy + 7 * u), "7", font=font, fill=INK, anchor="mm")
    elif glyph == "sun":
        for i in range(8):
            ang = i * math.pi / 4
            d.line([cx + 15 * u * math.cos(ang), cy + 15 * u * math.sin(ang),
                    cx + 22 * u * math.cos(ang), cy + 22 * u * math.sin(ang)],
                   fill=c((0.9, 0.55, 0.1)), width=4 * u)
        d.ellipse([cx - 13 * u, cy - 13 * u, cx + 13 * u, cy + 13 * u],
                  fill=c((1.0, 0.9, 0.4)), outline=INK, width=2 * u)
    elif glyph == "gate":
        for x in (-14, -5, 5, 14):
            d.rectangle([cx + (x - 2) * u, cy - 16 * u, cx + (x + 2) * u,
                         cy + 18 * u], fill=CREAM, outline=INK)
        d.rectangle([cx - 18 * u, cy - 4 * u, cx + 18 * u, cy], fill=CREAM,
                    outline=INK)
        star(d, cx, cy - 20 * u, 6 * u, c((0.85, 0.25, 0.22)))
    elif glyph == "heart":
        d.ellipse([cx - 17 * u, cy - 16 * u, cx, cy + 2 * u], fill=c((0.9, 0.35, 0.45)))
        d.ellipse([cx, cy - 16 * u, cx + 17 * u, cy + 2 * u], fill=c((0.9, 0.35, 0.45)))
        d.polygon([(cx - 16 * u, cy - 4 * u), (cx + 16 * u, cy - 4 * u),
                   (cx, cy + 20 * u)], fill=c((0.9, 0.35, 0.45)))
    elif glyph == "bell":
        d.pieslice([cx - 15 * u, cy - 20 * u, cx + 15 * u, cy + 14 * u],
                   180, 360, fill=c((1.0, 0.85, 0.3)), outline=INK, width=2 * u)
        d.rectangle([cx - 15 * u, cy - 3 * u, cx + 15 * u, cy + 8 * u],
                    fill=c((1.0, 0.85, 0.3)), outline=INK, width=2 * u)
        d.ellipse([cx - 5 * u, cy + 10 * u, cx + 5 * u, cy + 20 * u],
                  fill=INK)
        for s in (-1, 1):
            d.arc([cx + s * 18 * u - 8 * u, cy - 16 * u,
                   cx + s * 18 * u + 8 * u, cy + 8 * u],
                  -60 if s > 0 else 120, 60 if s > 0 else 240,
                  fill=CREAM, width=3 * u)
    elif glyph == "flower":
        for i in range(6):
            ang = i * math.pi / 3
            px, py = cx + 12 * u * math.cos(ang), cy + 12 * u * math.sin(ang)
            d.ellipse([px - 8 * u, py - 8 * u, px + 8 * u, py + 8 * u],
                      fill=c((0.95, 0.6, 0.75)), outline=INK)
        d.ellipse([cx - 7 * u, cy - 7 * u, cx + 7 * u, cy + 7 * u],
                  fill=c((1.0, 0.85, 0.3)), outline=INK)
    elif glyph == "leaf":
        d.pieslice([cx - 20 * u, cy - 20 * u, cx + 20 * u, cy + 20 * u],
                   90, 270, fill=c((0.9, 0.55, 0.2)), outline=INK)
        d.pieslice([cx - 20 * u, cy - 20 * u, cx + 20 * u, cy + 20 * u],
                   270, 90, fill=c((0.8, 0.4, 0.15)), outline=INK)
        d.line([cx - 14 * u, cy + 16 * u, cx + 14 * u, cy - 16 * u],
               fill=INK, width=3 * u)
    elif glyph == "snow":
        for i in range(6):
            ang = i * math.pi / 3
            x2, y2 = cx + 20 * u * math.cos(ang), cy + 20 * u * math.sin(ang)
            d.line([cx, cy, x2, y2], fill=CREAM, width=4 * u)
            for s in (-0.6, 0.6):
                bx = cx + 13 * u * math.cos(ang)
                by = cy + 13 * u * math.sin(ang)
                d.line([bx, by, bx + 7 * u * math.cos(ang + s),
                        by + 7 * u * math.sin(ang + s)], fill=CREAM, width=3 * u)
    elif glyph == "four":
        cols = [(0.55, 0.8, 0.45), (0.95, 0.8, 0.3),
                (0.85, 0.5, 0.2), (0.65, 0.8, 0.95)]
        for i, col in enumerate(cols):
            x = cx + (-13 if i % 2 == 0 else 13) * u
            y = cy + (-13 if i < 2 else 13) * u
            d.ellipse([x - 11 * u, y - 11 * u, x + 11 * u, y + 11 * u],
                      fill=c(col), outline=CREAM, width=2 * u)
        envelope(d, cx, cy, 24 * u)
    elif glyph == "moon":
        d.ellipse([cx - 18 * u, cy - 20 * u, cx + 18 * u, cy + 20 * u],
                  fill=c((0.98, 0.92, 0.7)))
        d.ellipse([cx - 4 * u, cy - 22 * u, cx + 26 * u, cy + 14 * u],
                  fill=c((0.16, 0.20, 0.42)))
        star(d, cx + 14 * u, cy + 12 * u, 6 * u, CREAM)
        envelope(d, cx - 6 * u, cy + 14 * u, 22 * u)
    elif glyph == "camera":
        d.rounded_rectangle([cx - 20 * u, cy - 13 * u, cx + 20 * u, cy + 15 * u],
                            radius=4 * u, fill=CREAM, outline=INK, width=3 * u // 2)
        d.rectangle([cx - 8 * u, cy - 19 * u, cx + 8 * u, cy - 12 * u],
                    fill=CREAM, outline=INK)
        d.ellipse([cx - 9 * u, cy - 8 * u, cx + 9 * u, cy + 10 * u],
                  fill=c((0.35, 0.6, 0.85)), outline=INK, width=2 * u)
        d.ellipse([cx - 3 * u, cy - 2 * u, cx + 3 * u, cy + 4 * u], fill=CREAM)
    elif glyph == "map":
        d.polygon([(cx - 20 * u, cy - 14 * u), (cx - 7 * u, cy - 18 * u),
                   (cx + 7 * u, cy - 13 * u), (cx + 20 * u, cy - 17 * u),
                   (cx + 20 * u, cy + 15 * u), (cx + 7 * u, cy + 19 * u),
                   (cx - 7 * u, cy + 14 * u), (cx - 20 * u, cy + 18 * u)],
                  fill=CREAM, outline=INK)
        d.line([cx - 14 * u, cy + 10 * u, cx - 2 * u, cy - 4 * u,
                cx + 10 * u, cy + 4 * u], fill=c((0.72, 0.22, 0.2)),
               width=3 * u, joint="curve")
        star(d, cx + 12 * u, cy - 6 * u, 7 * u, c((0.85, 0.55, 0.1)))


def achievement_ids():
    src = open(os.path.join(ROOT, "scripts", "achievements.gd")).read()
    return re.findall(r'\{"id": "([A-Z0-9_]+)"', src)


def main():
    os.makedirs(OUT, exist_ok=True)
    ids = achievement_ids()
    missing = [i for i in ids if i not in ICONS]
    assert not missing, f"no icon design for {missing}"
    for api_name in ids:
        bg, glyph = ICONS[api_name]
        img = Image.new("RGBA", (SIZE, SIZE), c(bg))
        d = ImageDraw.Draw(img)
        # Postmark ring, like a stamped envelope corner.
        d.ellipse([SIZE - 30 * SS, -14 * SS, SIZE + 14 * SS, 30 * SS],
                  outline=(255, 255, 255, 90), width=2 * SS)
        draw_glyph(d, glyph)
        img = img.resize((64, 64), Image.LANCZOS)
        img.save(os.path.join(OUT, f"{api_name.lower()}.png"))
        locked = img.convert("L").convert("RGBA")
        locked = Image.blend(locked, Image.new("RGBA", (64, 64), (40, 40, 48, 255)), 0.35)
        locked.save(os.path.join(OUT, f"{api_name.lower()}_locked.png"))
    print(f"wrote {len(ids) * 2} icons to {OUT}")


if __name__ == "__main__":
    main()
