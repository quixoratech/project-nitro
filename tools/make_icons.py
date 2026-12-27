#!/usr/bin/env python3
"""Draw the on-screen button icons.

The game has no imported art, and a HUD made of text labels is what it looked like.
These are drawn here rather than downloaded, so the set is reproducible, weighs a few
kilobytes in total, and needs no external editor to change a colour.

Every icon is drawn at 4x and downsampled, which is where the anti-aliasing comes
from. The disc and its ring are baked into the PNG, so a button is one textured quad
and the HUD costs no extra draw calls.

    python3 tools/make_icons.py

Writes ui/*.png. Requires Pillow.
"""

import math
import os

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "ui")
SS = 4  # supersampling factor
SIZE = 192  # final pixel size

DISC = (8, 12, 24, 150)
RING = (255, 255, 255, 70)
WHITE = (245, 248, 255, 255)
GREEN = (74, 222, 128, 255)
RED = (248, 90, 90, 255)
CYAN = (80, 220, 255, 255)
AMBER = (255, 176, 66, 255)


def canvas():
    img = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def disc(d):
    r = SIZE * SS * 0.47
    c = SIZE * SS / 2
    d.ellipse([c - r, c - r, c + r, c + r], fill=DISC, outline=RING, width=int(SIZE * SS * 0.014))


def chevron(d, cx, cy, w, h, thick, colour, up=True):
    """A thick V with round caps. Screen y grows downwards, so "up" is the small y."""
    apex_y = cy - h * 0.5 if up else cy + h * 0.5
    arm_y = cy + h * 0.5 if up else cy - h * 0.5
    pts = [(cx - w * 0.5, arm_y), (cx, apex_y), (cx + w * 0.5, arm_y)]
    d.line(pts, fill=colour, width=thick, joint="curve")
    r = thick / 2
    for p in pts:
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=colour)


def chevron_side(d, cx, cy, w, h, thick, colour, left=True):
    apex_x = cx - w * 0.5 if left else cx + w * 0.5
    arm_x = cx + w * 0.5 if left else cx - w * 0.5
    pts = [(arm_x, cy - h * 0.5), (apex_x, cy), (arm_x, cy + h * 0.5)]
    d.line(pts, fill=colour, width=thick, joint="curve")
    r = thick / 2
    for p in pts:
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=colour)


def pedal(d, colour):
    """A pedal plate: the shape your foot lands on, which is not an arrow."""
    c = SIZE * SS / 2
    w, h = SIZE * SS * 0.30, SIZE * SS * 0.46
    top, bot = c - h / 2, c + h / 2
    d.rounded_rectangle([c - w / 2 * 0.72, top, c + w / 2 * 0.72, top + h * 0.16], radius=h * 0.04, fill=colour)
    d.polygon(
        [
            (c - w / 2 * 0.72, top + h * 0.18),
            (c + w / 2 * 0.72, top + h * 0.18),
            (c + w / 2, bot),
            (c - w / 2, bot),
        ],
        fill=colour,
    )
    for i in range(3):
        y = top + h * (0.34 + i * 0.18)
        d.line([(c - w * 0.28, y), (c + w * 0.28, y)], fill=DISC, width=int(SIZE * SS * 0.018))


def bolt(d, colour):
    c = SIZE * SS / 2
    s = SIZE * SS
    d.polygon(
        [
            (c + s * 0.03, c - s * 0.34),
            (c - s * 0.16, c + s * 0.02),
            (c - s * 0.01, c + s * 0.02),
            (c - s * 0.05, c + s * 0.34),
            (c + s * 0.17, c - s * 0.05),
            (c + s * 0.01, c - s * 0.05),
        ],
        fill=colour,
    )


def arc_arrow(d, colour):
    c = SIZE * SS / 2
    r = SIZE * SS * 0.28
    d.arc([c - r, c - r, c + r, c + r], start=-100, end=140, fill=colour, width=int(SIZE * SS * 0.075))
    tip = (c + r * math.cos(math.radians(-100)), c + r * math.sin(math.radians(-100)))
    a = math.radians(-100)
    for off in (math.radians(35), math.radians(-70)):
        p = (tip[0] + r * 0.42 * math.cos(a + off), tip[1] + r * 0.42 * math.sin(a + off))
        d.line([tip, p], fill=colour, width=int(SIZE * SS * 0.075))


def camera(d, colour):
    c = SIZE * SS / 2
    s = SIZE * SS
    d.rounded_rectangle([c - s * 0.30, c - s * 0.18, c + s * 0.30, c + s * 0.20], radius=s * 0.05, fill=colour)
    d.rounded_rectangle([c - s * 0.11, c - s * 0.26, c + s * 0.11, c - s * 0.15], radius=s * 0.03, fill=colour)
    d.ellipse([c - s * 0.115, c - s * 0.095, c + s * 0.115, c + s * 0.135], fill=DISC)
    d.ellipse([c - s * 0.085, c - s * 0.065, c + s * 0.085, c + s * 0.105], fill=colour)


def power(d, colour):
    c = SIZE * SS / 2
    r = SIZE * SS * 0.26
    d.arc([c - r, c - r, c + r, c + r], start=-60, end=240, fill=colour, width=int(SIZE * SS * 0.075))
    d.line([(c, c - r * 1.35), (c, c - r * 0.05)], fill=colour, width=int(SIZE * SS * 0.075))


def bars(d, colour, n):
    c = SIZE * SS / 2
    s = SIZE * SS
    w = s * 0.34
    h = s * 0.055
    for i in range(n):
        y = c + (i - (n - 1) / 2) * s * 0.12
        d.rounded_rectangle([c - w / 2, y - h / 2, c + w / 2, y + h / 2], radius=h / 2, fill=colour)


def pause(d, colour):
    c = SIZE * SS / 2
    s = SIZE * SS
    for dx in (-1, 1):
        x = c + dx * s * 0.085
        d.rounded_rectangle([x - s * 0.035, c - s * 0.20, x + s * 0.035, c + s * 0.20], radius=s * 0.02, fill=colour)


def flag(d, colour):
    c = SIZE * SS / 2
    s = SIZE * SS
    d.line([(c - s * 0.16, c + s * 0.28), (c - s * 0.16, c - s * 0.28)], fill=colour, width=int(s * 0.055))
    for i in range(3):
        for j in range(2):
            x = c - s * 0.16 + i * s * 0.15
            y = c - s * 0.26 + j * s * 0.13
            if (i + j) % 2 == 0:
                d.rectangle([x, y, x + s * 0.15, y + s * 0.13], fill=colour)


def glow(img, radius):
    """A soft halo so an icon reads on bright road as well as on tarmac."""
    halo = img.split()[3].filter(ImageFilter.GaussianBlur(radius))
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste((10, 16, 30, 90), (0, 0), halo)
    out.alpha_composite(img)
    return out


def save(img, name):
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    img = glow(img, 6)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    img.save(path, optimize=True)
    return os.path.getsize(path)


def main():
    total = 0
    specs = {
        "gas": lambda d: (chevron(d, SIZE * SS / 2, SIZE * SS * 0.54, SIZE * SS * 0.42, SIZE * SS * 0.34, int(SIZE * SS * 0.10), GREEN),),
        "brake": lambda d: (pedal(d, RED),),
        "left": lambda d: (chevron_side(d, SIZE * SS / 2, SIZE * SS * 0.5, SIZE * SS * 0.34, SIZE * SS * 0.40, int(SIZE * SS * 0.09), WHITE, True),),
        "nitro": lambda d: (bolt(d, CYAN),),
        "drift": lambda d: (arc_arrow(d, AMBER),),
        "cam": lambda d: (camera(d, WHITE),),
        "reset": lambda d: (arc_arrow(d, WHITE),),
        "engine": lambda d: (power(d, AMBER),),
        "pause": lambda d: (pause(d, WHITE),),
        "menu": lambda d: (bars(d, WHITE, 3),),
        "flag": lambda d: (flag(d, WHITE),),
    }
    for name, draw in specs.items():
        img, d = canvas()
        disc(d)
        draw(d)
        size = save(img, name + ".png")
        total += size
        print(f"{name}.png {size} bytes")
    img, d = canvas()
    disc(d)
    chevron_side(d, SIZE * SS / 2, SIZE * SS * 0.5, SIZE * SS * 0.34, SIZE * SS * 0.40, int(SIZE * SS * 0.09), WHITE, False)
    total += save(img, "right.png")
    print(f"right.png {os.path.getsize(os.path.join(OUT, 'right.png'))} bytes")
    print(f"total {total / 1024.0:.1f} KiB")


if __name__ == "__main__":
    main()
