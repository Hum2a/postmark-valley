#!/usr/bin/env python3
"""Steam capsule art set (#114) from in-game renders + logo.

Sizes (Steamworks): header 460x215, small capsule 231x87, main capsule
616x353, vertical capsule 374x448, library capsule 600x900, library
hero 3840x1240, library logo 1280x720 (transparent). Source renders are
the #113 screenshots; the logo is set in the bundled Noto Sans Bold.
Re-run after recapturing screenshots:
    python3 tools/make_capsule_art.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "docs", "store-screenshots")
OUT = os.path.join(ROOT, "assets", "capsule")
FONT = os.path.join(ROOT, "assets", "fonts", "NotoSans-Bold.ttf")

CREAM = (252, 245, 226, 255)
POST_RED = (184, 56, 51, 255)
INK = (46, 32, 26, 255)


def cover_crop(img, size, focus=(0.5, 0.45)):
    """Resize+crop to fill size, keeping the focus point centred."""
    tw, th = size
    scale = max(tw / img.width, th / img.height)
    resized = img.resize((round(img.width * scale), round(img.height * scale)),
                         Image.LANCZOS)
    x = round((resized.width - tw) * focus[0])
    y = round((resized.height - th) * focus[1])
    return resized.crop((x, y, x + tw, y + th))


def draw_logo(draw, box, align="left"):
    """POSTMARK / VALLEY stacked, cream with red outline + stamp star."""
    x, y, w, h = box
    font_size = int(h * 0.42)
    font = ImageFont.truetype(FONT, font_size)
    lines = ["POSTMARK", "VALLEY"]
    line_h = font_size * 1.04
    total_h = line_h * len(lines)
    ty = y + (h - total_h) / 2
    for line in lines:
        bbox = draw.textbbox((0, 0), line, font=font, stroke_width=max(2, font_size // 14))
        text_w = bbox[2] - bbox[0]
        tx = x if align == "left" else x + (w - text_w) / 2
        draw.text((tx, ty), line, font=font, fill=CREAM,
                  stroke_width=max(2, font_size // 14), stroke_fill=POST_RED)
        ty += line_h
    return font_size


def capsule(shot, size, logo_box, focus=(0.5, 0.45), darken_bottom=True):
    source = Image.open(os.path.join(SHOTS, shot)).convert("RGBA")
    # Crop out the HUD bands (top objective/status, bottom hint) —
    # capsule art must be clean key art, not a HUD screenshot.
    source = source.crop((0, int(source.height * 0.14), source.width,
                          int(source.height * 0.92)))
    img = cover_crop(source, size, focus)
    if darken_bottom:
        overlay = Image.new("RGBA", size, (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        for row in range(size[1]):
            alpha = int(120 * max(0.0, (row / size[1] - 0.45)) / 0.55)
            od.line([(0, row), (size[0], row)], fill=(20, 16, 24, alpha))
        img = Image.alpha_composite(img, overlay)
    draw_logo(ImageDraw.Draw(img), logo_box)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = {
        # name: (shot, size, logo box, focus)
        "header_460x215.png": ("01_spawn.jpg", (460, 215), (18, 118, 300, 84), (0.5, 0.35)),
        "small_capsule_231x87.png": ("02_village_overview.jpg", (231, 87), (8, 44, 170, 40), (0.5, 0.4)),
        "main_capsule_616x353.png": ("01_spawn.jpg", (616, 353), (24, 218, 400, 118), (0.5, 0.35)),
        "vertical_capsule_374x448.png": ("03_post_office.jpg", (374, 448), (20, 330, 330, 104), (0.5, 0.4)),
        "library_capsule_600x900.png": ("09_village_autumn.jpg", (600, 900), (28, 742, 520, 140), (0.5, 0.45)),
        "library_hero_3840x1240.png": ("02_village_overview.jpg", (3840, 1240), (140, 820, 1500, 360), (0.5, 0.42)),
    }
    for name, (shot, size, logo_box, focus) in jobs.items():
        img = capsule(shot, size, logo_box, focus)
        assert img.size == size
        img.convert("RGB").save(os.path.join(OUT, name))
        print(name, size)
    # Library logo: transparent, centred, readable small.
    logo = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    draw_logo(ImageDraw.Draw(logo), (90, 170, 1100, 380), align="center")
    logo.save(os.path.join(OUT, "library_logo_1280x720.png"))
    print("library_logo_1280x720.png (1280, 720) transparent")
    # Readability proof: logo at small-capsule height.
    small = logo.resize((231, 130), Image.LANCZOS)
    small.save(os.path.join(OUT, "logo_readability_231px.png"))
    print("logo_readability_231px.png")


if __name__ == "__main__":
    main()
