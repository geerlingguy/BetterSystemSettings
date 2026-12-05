#!/usr/bin/env python3
"""Draws Support/AppIcon.icns and images/icon.png: a 42-tooth gear with three spokes. Needs Pillow."""
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 1024
SCALE = 4  # supersampling
S = SIZE * SCALE
C = S / 2
TEETH = 42
SPOKES = 3


def px(value):
    return value * SCALE


def circle(draw, radius, fill):
    draw.ellipse([C - radius, C - radius, C + radius, C + radius], fill=fill)


def gear_mask():
    mask = Image.new("L", (S, S), 0)
    draw = ImageDraw.Draw(mask)
    root, tip = px(268), px(300)
    pitch = 2 * math.pi / TEETH
    points = []
    for tooth in range(TEETH):
        start = tooth * pitch
        # Each tooth: root, rise to a narrower tip, back to root.
        for fraction, radius in [(0.0, root), (0.12, tip), (0.38, tip), (0.5, root)]:
            angle = start + fraction * pitch
            points.append((C + radius * math.cos(angle), C + radius * math.sin(angle)))
    draw.polygon(points, fill=255)
    circle(draw, px(214), 0)  # inside of the rim
    for spoke in range(SPOKES):
        angle = -math.pi / 2 + spoke * 2 * math.pi / SPOKES
        dx, dy = math.cos(angle), math.sin(angle)
        nx, ny = -dy * px(30), dx * px(30)
        end = px(230)
        draw.polygon([
            (C + nx, C + ny), (C + dx * end + nx, C + dy * end + ny),
            (C + dx * end - nx, C + dy * end - ny), (C - nx, C - ny),
        ], fill=255)
    circle(draw, px(82), 255)  # hub
    circle(draw, px(30), 0)  # axle hole
    return mask


def vertical_gradient(top, bottom):
    column = Image.new("RGB", (1, S))
    for y in range(S):
        t = y / (S - 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return column.resize((S, S))


def main():
    # Standard macOS tile: 824 pt rounded square on a 1024 pt canvas.
    tile = Image.new("L", (S, S), 0)
    inset = px(100)
    ImageDraw.Draw(tile).rounded_rectangle([inset, inset, S - inset, S - inset], radius=px(185), fill=255)

    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    shadow.putalpha(ImageChops.offset(tile, 0, px(10)).filter(ImageFilter.GaussianBlur(px(12))).point(lambda v: v * 0.3))
    icon.alpha_composite(shadow)
    icon.paste(vertical_gradient((250, 250, 252), (196, 198, 204)), (0, 0), tile)

    gear = gear_mask()
    icon.paste(vertical_gradient((96, 100, 110), (48, 50, 58)), (0, 0), gear)

    icon = icon.resize((SIZE, SIZE), Image.LANCZOS)
    support = Path(__file__).resolve().parent.parent / "Support"
    icon.save(support / "AppIcon.icns", sizes=[(n, n) for n in (16, 32, 64, 128, 256, 512, 1024)])
    # README image: the tile and its shadow without the empty margin.
    readme = icon.crop((70, 70, SIZE - 70, SIZE - 70)).resize((300, 300), Image.LANCZOS)
    readme.save(support.parent / "images" / "icon.png")


if __name__ == "__main__":
    main()
