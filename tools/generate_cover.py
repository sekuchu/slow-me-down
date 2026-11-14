"""Generate the SLOW ME DOWN key art and itch.io cover from a game capture.

Run from the project root:
    python tools/generate_cover.py
"""

from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent.parent
CAPTURE = ROOT / "assets" / "cover_source.png"
FONT_DISPLAY = ROOT / "assets" / "fonts" / "PressStart2P-Regular.ttf"
FONT_BODY = ROOT / "assets" / "fonts" / "VT323-Regular.ttf"

INK = (5, 8, 12, 255)
CREAM = (234, 252, 255, 255)
AMBER = (242, 193, 94, 255)
RED = (255, 48, 47, 255)
CYAN = (77, 232, 255, 255)
MUTED = (166, 178, 173, 255)
DIM = (91, 108, 101, 255)
GREEN = (33, 58, 48, 255)


def font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size)


def text_size(draw: ImageDraw.ImageDraw, text: str, f: ImageFont.FreeTypeFont) -> tuple[int, int]:
    box = draw.textbbox((0, 0), text, font=f)
    return box[2] - box[0], box[3] - box[1]


def draw_text(draw, xy, text, f, fill, *, shadow=None, stroke=0, stroke_fill=None, anchor=None):
    x, y = xy
    if shadow is not None:
        draw.text((x + 8, y + 8), text, font=f, fill=shadow, anchor=anchor)
    draw.text((x, y), text, font=f, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=stroke_fill)


def gradient_mask(size, stops):
    """stops = [(position 0..1, alpha 0..255), ...] along the gradient axis."""
    w, h = size
    img = Image.new("L", size, 0)
    px = img.load()
    for x in range(w):
        t = x / max(1, w - 1)
        a = 0
        for i in range(len(stops) - 1):
            p0, a0 = stops[i]
            p1, a1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / max(0.0001, p1 - p0)
                a = int(a0 + (a1 - a0) * k)
                break
        for y in range(h):
            px[x, y] = a
    return img


def vertical_mask(size, stops):
    w, h = size
    img = Image.new("L", size, 0)
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        a = 0
        for i in range(len(stops) - 1):
            p0, a0 = stops[i]
            p1, a1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / max(0.0001, p1 - p0)
                a = int(a0 + (a1 - a0) * k)
                break
        for x in range(w):
            px[x, y] = a
    return img


def prepare_background(size):
    source = Image.open(CAPTURE).convert("RGB")
    bg = ImageOps.fit(source, size, method=Image.Resampling.LANCZOS, centering=(0.58, 0.48))
    bg = ImageEnhance.Brightness(bg).enhance(0.86)
    bg = ImageEnhance.Contrast(bg).enhance(1.14)
    bg = ImageEnhance.Color(bg).enhance(1.14)
    # Warm muzzle-glow behind the bomb bloom.
    glow = Image.new("RGBA", size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((int(size[0] * 0.46), int(size[1] * 0.33), int(size[0] * 0.86), int(size[1] * 0.72)), fill=(255, 74, 42, 58))
    glow = glow.filter(ImageFilter.GaussianBlur(int(size[0] * 0.035)))
    bg = bg.convert("RGBA")
    bg.alpha_composite(glow)
    # A few hard glitch slices sell the in-game chromatic speed treatment.
    rng = random.Random(11)
    for _ in range(9):
        y = rng.randrange(40, size[1] - 80)
        h = rng.randrange(2, 10)
        dx = rng.choice([-18, -12, -8, 8, 12, 18])
        strip = bg.crop((0, y, size[0], y + h))
        bg.paste(strip, (dx, y))
    # Vignette.
    vignette = Image.new("L", size, 0)
    vd = ImageDraw.Draw(vignette)
    vd.ellipse((-size[0] * 0.12, -size[1] * 0.18, size[0] * 1.12, size[1] * 1.18), fill=255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(int(size[0] * 0.04)))
    black = Image.new("RGBA", size, (0, 0, 0, 105))
    bg = bg.convert("RGBA")
    bg = Image.composite(bg, black, vignette)
    return bg


def add_ui_furniture(img, size):
    w, h = size
    draw = ImageDraw.Draw(img, "RGBA")
    # Left reading gradient / panel and bottom band hide capture HUD.
    left = gradient_mask(size, [(0.0, 246), (0.38, 230), (0.64, 120), (1.0, 0)])
    layer = Image.new("RGBA", size, (4, 8, 9, 255))
    layer.putalpha(left)
    img.alpha_composite(layer)
    bottom = vertical_mask(size, [(0.0, 0), (0.66, 0), (0.79, 150), (0.84, 255), (1.0, 255)])
    layer = Image.new("RGBA", size, (3, 6, 7, 255))
    layer.putalpha(bottom)
    img.alpha_composite(layer)
    top = vertical_mask(size, [(0.0, 120), (0.15, 0), (1.0, 0)])
    layer = Image.new("RGBA", size, (0, 0, 0, 255))
    layer.putalpha(top)
    img.alpha_composite(layer)
    right = gradient_mask(size, [(0.0, 0), (0.78, 0), (0.92, 120), (1.0, 190)])
    layer = Image.new("RGBA", size, (2, 6, 8, 255))
    layer.putalpha(right)
    img.alpha_composite(layer)
    # Scanlines + grain.
    scan = Image.new("RGBA", size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(scan)
    step = max(3, h // 300)
    for y in range(0, h, step):
        sd.line((0, y, w, y), fill=(0, 0, 0, 26), width=1)
    img.alpha_composite(scan)
    # Pixel frame and corner ticks.
    draw.rectangle((10, 10, w - 11, h - 11), outline=(20, 27, 24, 220), width=3)
    tick = max(12, w // 55)
    for (x, y, sx, sy) in [(18, 18, 1, 1), (w - 19, 18, -1, 1), (18, h - 19, 1, -1), (w - 19, h - 19, -1, -1)]:
        draw.line((x, y, x + sx * tick, y), fill=AMBER, width=2)
        draw.line((x, y, x, y + sy * tick), fill=AMBER, width=2)
    # Hazard strip just above the footer.
    strip_y = int(h * 0.858)
    strip_h = max(12, h // 60)
    draw.rectangle((0, strip_y, w, strip_y + strip_h), fill=(8, 10, 10, 245))
    for x in range(-strip_h, w, strip_h * 2):
        draw.polygon([(x, strip_y + strip_h), (x + strip_h, strip_y), (x + strip_h * 2, strip_y), (x + strip_h, strip_y + strip_h)], fill=(143, 31, 32, 230))
    draw.line((0, strip_y, w, strip_y), fill=RED, width=2)
    draw.line((0, strip_y + strip_h, w, strip_y + strip_h), fill=(53, 22, 20, 255), width=2)


def draw_title(img, size, itch=False):
    w, h = size
    draw = ImageDraw.Draw(img, "RGBA")
    # Scale all typography relative to the 1600x900 master.
    k = w / 1600.0
    x = int(70 * k)
    eyebrow = font(FONT_DISPLAY, max(10, int(14 * k)))
    title_font = font(FONT_DISPLAY, int(108 * k))
    tag_font = font(FONT_DISPLAY, max(11, int(21 * k)))
    body_font = font(FONT_BODY, max(18, int(35 * k)))
    feature_font = font(FONT_DISPLAY, max(9, int(13 * k)))
    footer_font = font(FONT_DISPLAY, max(8, int(10 * k)))
    top = int(56 * k)
    draw_text(draw, (x, top), "// PERSONAL COMPUTER 0x00A1 // BREACH DETECTED", eyebrow, RED, shadow=(0, 0, 0, 220))
    draw.line((x, top + int(27 * k), x + int(560 * k), top + int(27 * k)), fill=(158, 52, 45, 230), width=max(2, int(3 * k)))
    ty = int(121 * k)
    # Chromatic ghosts under the title.
    draw.text((x + int(12 * k), ty + int(9 * k)), "SLOW", font=title_font, fill=(98, 18, 23, 235))
    draw.text((x - int(5 * k), ty - int(3 * k)), "SLOW", font=title_font, fill=(33, 85, 91, 200))
    draw.text((x, ty), "SLOW", font=title_font, fill=CREAM)
    ty2 = ty + int(126 * k)
    draw.text((x + int(12 * k), ty2 + int(9 * k)), "ME DOWN", font=title_font, fill=(98, 18, 23, 235))
    draw.text((x - int(5 * k), ty2 - int(3 * k)), "ME DOWN", font=title_font, fill=(33, 85, 91, 200))
    draw.text((x, ty2), "ME DOWN", font=title_font, fill=AMBER)
    # Tagline.
    tag_y = ty2 + int(145 * k)
    draw_text(draw, (x, tag_y), "MOMENTUM IS THE ONLY WAY OUT.", tag_font, CREAM, shadow=(0, 0, 0, 255))
    body_y = tag_y + int(39 * k)
    draw.text((x, body_y), "A high-speed movement experiment in six dimensions of bad decisions.", font=body_font, fill=MUTED)
    # Feature stack.
    fy = body_y + int(70 * k)
    features = [
        ("SIX GEARS", "MOMENTUM COMBAT"),
        ("WAVE SURVIVAL", "ENDLESS SWARMS"),
        ("ATTRACT BOMB", "TIME FRACTURE"),
    ]
    for i, (a, b) in enumerate(features):
        yy = fy + i * int(34 * k)
        draw_text(draw, (x, yy), "■", feature_font, RED)
        draw.text((x + int(24 * k), yy), a, font=feature_font, fill=AMBER)
        draw.text((x + int(232 * k), yy), "//", font=feature_font, fill=DIM)
        draw.text((x + int(258 * k), yy), b, font=feature_font, fill=MUTED)
    # A small wave/rank badge.
    badge_x = x
    badge_y = fy + int(126 * k)
    badge_w = int(390 * k)
    badge_h = int(40 * k)
    draw.rectangle((badge_x, badge_y, badge_x + badge_w, badge_y + badge_h), fill=(9, 24, 17, 225), outline=(68, 81, 60, 255), width=max(1, int(2 * k)))
    draw.rectangle((badge_x, badge_y, badge_x + int(7 * k), badge_y + badge_h), fill=RED)
    draw.text((badge_x + int(19 * k), badge_y + int(13 * k)), "SURVIVE THE INFECTION // WAVE 01", font=footer_font, fill=CREAM)
    # Right-side speed stamp. The narrower itch crop gives the title the space
    # instead of crowding it with a second display element.
    if not itch:
        gx = int(w * 0.795)
        gy = int(h * 0.105)
        gfont = font(FONT_DISPLAY, int(136 * k))
        sfont = font(FONT_BODY, int(32 * k))
        draw.text((gx + int(8 * k), gy + int(8 * k)), "G6", font=gfont, fill=(45, 15, 18, 230))
        draw.text((gx, gy), "G6", font=gfont, fill=(242, 193, 94, 235))
        draw.text((gx + int(3 * k), gy + int(118 * k)), "315 KM/H", font=sfont, fill=CREAM)
        draw.text((gx + int(3 * k), gy + int(150 * k)), "SINGULARITY DRIVE", font=footer_font, fill=RED)
        # Top-right transmission.
        draw.text((w - int(70 * k), int(46 * k)), "// ROOTKIT ACTIVE", font=footer_font, fill=(255, 85, 76, 220), anchor="ra")
    else:
        # Compact speed mark for the narrow itch crop; the title keeps the
        # left side and this fills the otherwise empty upper-right corner.
        gx = int(w * 0.775)
        gy = int(h * 0.075)
        gfont = font(FONT_DISPLAY, max(20, int(70 * k)))
        sfont = font(FONT_BODY, max(12, int(20 * k)))
        draw.text((gx + int(5 * k), gy + int(5 * k)), "G6", font=gfont, fill=(45, 15, 18, 230))
        draw.text((gx, gy), "G6", font=gfont, fill=(242, 193, 94, 235))
        draw.text((gx + int(2 * k), gy + int(56 * k)), "315 KM/H", font=sfont, fill=CREAM)
    # Footer.
    footer_y = int(h * 0.905)
    draw.text((x, footer_y), "A PIXELATED SPEED EXPERIMENT", font=footer_font, fill=MUTED)
    draw.text((w // 2, footer_y), "SIX GEARS. ONE WAY OUT.", font=footer_font, fill=CREAM, anchor="ma")
    draw.text((w - int(70 * k), footer_y), "GODOT 4.7 // BUILD 1.0", font=footer_font, fill=DIM, anchor="ra")


def make_cover(path: Path, size, itch=False):
    bg = prepare_background(size)
    add_ui_furniture(bg, size)
    draw_title(bg, size, itch=itch)
    # Poster grain and a final hard pixel edge.
    bg = bg.convert("RGB")
    bg.save(path, "PNG", optimize=True)
    print(f"wrote {path} {bg.size}")


def main():
    make_cover(ROOT / "cover.png", (1600, 900))
    # itch.io recommends 630x500. Render 2x for crisp scaling.
    make_cover(ROOT / "cover_itch_2x.png", (1260, 1000), itch=True)
    cover = Image.open(ROOT / "cover_itch_2x.png")
    cover.resize((630, 500), Image.Resampling.LANCZOS).save(ROOT / "cover_itch.png", "PNG", optimize=True)
    print(f"wrote {ROOT / 'cover_itch.png'} (630x500)")


if __name__ == "__main__":
    main()
