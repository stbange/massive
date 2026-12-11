#!/usr/bin/env python3
"""Rebuild the external combat HUD atlas from original artwork and the bundled fonts."""

from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game/assets/ui"
ATLAS = Image.new("RGBA", (1024, 512))
INK, IRON, OCHRE, BRASS, GOLD = "#161516", "#49413b", "#81613f", "#b08b5f", "#e3c18e"
RNG = random.Random(72)


def globe():
    base = Image.new("RGBA", (128, 128))
    d = ImageDraw.Draw(base)
    for side in (-1, 1):

        def points(p):
            return [(64 + side * x, y) for x, y in p]

        d.polygon(
            points(
                [
                    (28, 120),
                    (51, 116),
                    (55, 100),
                    (62, 92),
                    (57, 82),
                    (61, 56),
                    (53, 67),
                    (50, 56),
                    (44, 92),
                    (24, 108),
                ]
            ),
            fill=IRON,
            outline=INK,
            width=2,
        )
        d.line(points([(30, 112), (47, 107), (56, 85), (54, 74), (58, 62)]), fill=BRASS, width=2)
        d.line(points([(27, 116), (48, 112), (51, 102)]), fill=OCHRE, width=2)
        for k in range(3):
            yy = 90 + k * 6
            d.line(
                points([(48 - k * 3, yy), (56 - k * 3, yy - 7), (54 - k * 2, yy - 12)]),
                fill="#706352",
                width=2,
            )
    for r, col in (
        (53, INK),
        (51, "#847462"),
        (50, "#352e29"),
        (48, BRASS),
        (47, "#181415"),
        (46, "#312b2c"),
    ):
        d.ellipse((64 - r, 58 - r, 64 + r, 58 + r), fill=col)
    for deg in range(0, 360, 12):
        a = math.radians(deg)
        x, y = 64 + 50 * math.cos(a), 58 + 50 * math.sin(a)
        d.line((x, y, x + 1.6 * math.cos(a), y + 1.6 * math.sin(a)), fill="#b2946b", width=1)
    for x, y in ((64, 4), (12, 58), (116, 58), (64, 111)):
        d.polygon([(x, y - 4), (x + 3, y), (x, y + 5), (x - 3, y)], fill="#997b56", outline=INK)
    return base


def liquid(palette):
    im = Image.new("RGBA", (128, 128))
    pixels = im.load()
    for y in range(12, 104):
        for x in range(18, 111):
            u, v = (x - 64) / 46, (y - 58) / 46
            r2 = u * u + v * v
            if r2 >= 1:
                continue
            depth = math.sqrt(1 - r2)
            veins = math.sin(v * 18 + math.sin(u * 7 + v) * 2.4) + math.sin(v * 27 - u * 4)
            light = max(
                0,
                min(
                    1,
                    0.13
                    + 0.47 * depth
                    + 0.25 * (v + 1) / 2
                    + 0.11 * veins
                    + 0.13 * math.cos(u * 2 - v * 6),
                ),
            )
            glint = 0.66 * math.exp(
                -((u + 0.42) ** 2 / 0.020 + (v + 0.53) ** 2 / 0.009)
            ) + 0.17 * math.exp(-((u + 0.25) ** 2 / 0.23 + (v + 0.65) ** 2 / 0.009))
            pixels[x, y] = tuple(
                min(255, round(a + (b - a) * light + glint * c))
                for a, b, c in zip(palette[0], palette[1], (250, 237, 215))
            ) + (255,)
    return im


def emblem(i):
    colors = [
        ("#332c23", "#675139"),
        ("#341e18", "#773a26"),
        ("#192829", "#395451"),
        ("#302923", "#665338"),
    ][i]
    im = Image.new("RGBA", (64, 64))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 63, 63), fill=INK, outline="#947753", width=2)
    for y in range(3, 60):
        h = (59 - y) / 58
        c = [
            round(int(colors[0][j : j + 2], 16) * (1 - h) + int(colors[1][j : j + 2], 16) * h)
            for j in (1, 3, 5)
        ]
        d.line((3, y, 60, y), fill=tuple(c))
    for _ in range(105):
        x, y = RNG.randrange(4, 59), RNG.randrange(4, 59)
        d.point((x, y), fill="#655444")
    if i == 0:  # Tempered blade, crossguard and a wrapped grip.
        d.polygon(
            [(12, 51), (42, 14), (52, 8), (49, 20), (21, 50)], fill="#b9b8a0", outline=INK, width=2
        )
        d.line((18, 47, 49, 12), fill="#fff0cc", width=2)
        d.line((22, 44, 47, 17), fill="#777e77", width=2)
        d.line((10, 41, 26, 54), fill=INK, width=6)
        d.line((10, 39, 26, 52), fill=BRASS, width=4)
        d.line((18, 48, 11, 56), fill="#a17b51", width=5)
        d.ellipse((6, 53, 13, 60), fill=GOLD, outline=IRON)
    elif i == 1:
        d.polygon(
            [
                (27, 55),
                (16, 47),
                (14, 37),
                (25, 23),
                (24, 34),
                (37, 15),
                (35, 23),
                (48, 7),
                (45, 27),
                (49, 22),
                (46, 42),
                (39, 50),
            ],
            fill="#cd6336",
            outline="#3c261d",
            width=2,
        )
        d.polygon(
            [(27, 51), (21, 42), (27, 31), (28, 39), (40, 22), (36, 37), (43, 32), (36, 46)],
            fill="#f3a650",
        )
        d.polygon([(27, 47), (27, 41), (35, 34), (32, 44)], fill="#ffebae")
        d.line((10, 51, 17, 45), fill="#e89c53", width=2)
    elif i == 2:
        d.polygon(
            [
                (33, 13),
                (48, 16),
                (40, 34),
                (45, 40),
                (54, 43),
                (52, 49),
                (39, 49),
                (24, 44),
                (15, 43),
                (16, 36),
                (29, 32),
            ],
            fill="#b6af82",
            outline=INK,
            width=2,
        )
        d.line((34, 14, 46, 16, 43, 21, 32, 19), fill="#f1d6a2", width=3)
        d.line((19, 43, 40, 50, 53, 49), fill="#4c473a", width=3)
        for y in (22, 28, 34):
            d.line((7, y + 6, 23, y), fill="#a3bfad", width=2)
    else:
        d.ellipse((30, 9, 51, 30), fill=BRASS, outline=INK, width=2)
        d.ellipse((36, 14, 46, 24), fill="#392e25", outline=GOLD)
        d.line((36, 26, 15, 51), fill="#261d18", width=8)
        d.line((36, 25, 15, 50), fill=BRASS, width=5)
        d.line((34, 25, 13, 49), fill=GOLD, width=2)
        d.line((20, 41, 27, 46, 23, 51), fill=BRASS, width=4)
        d.line((16, 46, 22, 51), fill=GOLD, width=3)
    for a, b in (((3, 3), (10, 3)), ((3, 3), (3, 10)), ((60, 60), (53, 60)), ((60, 60), (60, 53))):
        d.line((a, b), fill=GOLD)
    return im


def plate():
    im = Image.new("RGBA", (384, 64))
    d = ImageDraw.Draw(im)
    for y in range(64):
        m = round(13 + 9 * math.sin(math.pi * y / 64))
        d.line((0, y, 383, y), fill=(m + 6, m + 3, m, 247))
    for _ in range(600):
        x, y = RNG.randrange(384), RNG.randrange(64)
        d.point((x, y), fill=(64, 54, 46, 240))
    for i, c in enumerate((INK, BRASS, IRON, INK)):
        d.rectangle((i, i, 383 - i, 63 - i), outline=c)
    for edge in (0, 383):
        s = 1 if edge == 0 else -1
        for y in (7, 55):
            d.line(
                (edge + 6 * s, y, edge + 13 * s, y, edge + 18 * s, abs(y - 5)), fill=OCHRE, width=2
            )
    return im


def make():
    OUT.mkdir(exist_ok=True)
    seal = Image.new("RGBA", (64, 64))
    pen = ImageDraw.Draw(seal)
    pen.polygon(
        [(32, 2), (56, 12), (52, 41), (32, 62), (12, 41), (8, 12)],
        fill="#231e19",
        outline=BRASS,
        width=2,
    )
    pen.line(
        [(32, 7), (51, 15), (48, 38), (32, 55), (16, 38), (13, 15), (32, 7)], fill=OCHRE, width=2
    )
    pen.polygon(
        [
            (20, 38),
            (21, 20),
            (31, 31),
            (42, 17),
            (44, 39),
            (40, 42),
            (39, 27),
            (31, 39),
            (25, 29),
            (25, 42),
        ],
        fill=GOLD,
    )
    seal.save(ROOT / "web/favicon.png")
    ATLAS.paste(globe(), (0, 0))
    for i, p in enumerate([((38, 8, 14), (205, 42, 44)), ((7, 23, 43), (64, 151, 220))]):
        ATLAS.paste(liquid(p), (128 + 128 * i, 0))
    for i in range(4):
        ATLAS.paste(emblem(i), (512 + i * 64, 0))
    ATLAS.paste(plate(), (0, 132))
    ATLAS.paste(Image.open(ROOT / "game/assets/sprites/weapons.png"), (512, 68))
    seals = Image.open(ROOT / "game/assets/sprites/grimoires.png")
    ATLAS.paste(seals.crop((0, 0, 480, 48)), (0, 444))
    d = ImageDraw.Draw(ATLAS)
    d.rectangle((1012, 0, 1023, 11), fill="white")
    metrics = []
    for row, (name, size, weight) in enumerate([("source-sans", 24, 550), ("cinzel", 22, 600)]):
        font = ImageFont.truetype(str(ROOT / "web/fonts" / f"{name}.ttf"), size)
        font.set_variation_by_axes([weight])
        widths = []
        for i in range(95):
            char = chr(i + 32)
            x = (i % 32) * 32
            y = 210 + row * 112 + i // 32 * 35
            d.text((x + 1, y + 25), char, font=font, fill="white", anchor="ls")
            widths.append(str(round(font.getlength(char))))
        metrics.append("    {" + ",".join(widths) + "}")
    (ROOT / "game/scripts/hud_metrics.lua").write_text(
        "-- Generated by tools/draw_hud.py. ASCII advances for Source Sans 3 and Cinzel.\nreturn {\n"
        + ",\n".join(metrics)
        + "\n}\n"
    )
    ATLAS.save(OUT / "hud.png", optimize=True)


if __name__ == "__main__":
    make()
