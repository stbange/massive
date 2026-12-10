"""Draw Massive's equipment icons. Code MIT, rendered art CC BY 4.0."""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
EDGE, STEEL, LIGHT = "#28272c", "#9aa9ad", "#e2e8dd"
WOOD, WRAP, BRASS = "#926649", "#583e36", "#d4ad70"


def icon(family, i):
    im = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(im)

    def shaft(top, bottom=44, x=23, width=4):
        d.line((x, top, x, bottom), fill=EDGE, width=width + 2)
        d.line((x, top, x, bottom - 1), fill=WOOD, width=width)
        d.line((x - 1, top, x - 1, bottom - 2), fill=BRASS)
        for y in range(bottom - 11, bottom - 1, 3):
            d.line((x - 2, y + 1, x + 1, y - 1), fill=WRAP, width=2)

    def metal(points):
        d.polygon(points, fill=STEEL, outline=EDGE)
        d.line(points[: max(2, len(points) // 2)], fill=LIGHT, width=1)

    if family == 0:
        length = [17, 22, 20, 20, 24, 24, 27, 27, 29, 30, 30, 32, 34, 32, 36, 36][i]
        foot, base = 41, 5 + length
        shaft(base - 1, foot)
        width = [4, 5, 3, 2, 4, 4, 6, 5, 4, 4, 3, 2, 3, 5, 6, 5][i]
        curve = 4 if i in (5, 6, 9) else 0
        edge = [(23 + curve, 4), (24 + width + curve, 12), (23 + width, base - 1)]
        if i == 15:
            edge = [(23, 3)] + [(26 + (j % 2) * 3, 7 + j * 3) for j in range(10)]
        metal(edge + [(21, base), (22 - width, 12)])
        d.line((23 + curve, 7, 23, base - 2), fill="#6a7c84")
        d.line((16 + (i < 4) * 3, base, 30 - (i < 4) * 3, base), width=3, fill=BRASS)
        if i in (5, 9, 10, 11):
            d.arc((19, base - 1, 31, 43), 255, 80, fill=BRASS, width=2)
        d.ellipse((21, 41, 25, 45), fill=BRASS, outline=EDGE)
    elif family == 1:
        shaft(12, 44, width=4 + (i >= 13))
        if i in (1, 5, 9, 13, 14):
            size = 6 + i // 3
            metal(
                [
                    (21, 10),
                    (28, 12),
                    (32, 7),
                    (33 + size // 2, 11),
                    (34 + size // 2, 21),
                    (32, 25),
                    (27, 20),
                    (22, 18),
                ]
            )
            if i == 5:
                metal([(18, 12), (23, 12), (23, 18), (18, 18)])
            if i == 14:
                metal([(24, 9), (34, 3), (40, 9), (38, 21), (33, 25), (30, 17)])
            if i == 9:
                metal([(26, 17), (33, 15), (31, 28), (27, 24)])
        elif i in (2, 8, 10, 11, 15, 4):
            w = 5 + i // 3
            metal([(22 - w, 10), (29, 9), (28 + w, 13), (27 + w, 20), (20 - w, 19)])
            if i in (2, 8, 10):
                metal([(24, 12), (13, 14), (7, 21), (17, 17), (24, 17)])
        elif i == 12:
            d.line((23, 13, 18, 8, 13, 13, 12, 19), fill=LIGHT, width=2)
            d.ellipse((7, 16, 16, 26), fill=STEEL, outline=EDGE)
            for x, y in [(8, 16), (15, 18), (9, 25)]:
                d.line((x, y, x - 2, y - 2), fill=LIGHT, width=2)
        else:
            width = 5 + i // 3
            metal(
                [
                    (23, 5),
                    (23 + width, 10),
                    (22 + width, 20),
                    (23, 24),
                    (24 - width, 18),
                    (23 - width, 10),
                ]
            )
            if i == 7:
                for x, y, tx, ty in [
                    (17, 11, 12, 8),
                    (29, 10, 33, 6),
                    (29, 17, 34, 19),
                    (23, 7, 23, 1),
                ]:
                    d.line((x, y, tx, ty), fill=LIGHT, width=2)
            for j in range(3):
                d.line((20 + j * 3, 9, 20 + j * 2, 20), fill=BRASS if i == 0 else LIGHT)
    elif family == 2:
        shaft(10, 45, width=3)
        if i == 0:
            shaft(3, 44)
            d.line((20, 7, 25, 7), fill=BRASS, width=3)
        elif i in (1, 5, 12):
            for x in (17, 23, 29):
                if i == 5 and x != 23:
                    metal([(x, 4), (x + (-3 if x < 23 else 3), 10), (x, 16)])
                if i == 12 and x != 23:
                    metal([(x, 11), (x + (-4 if x < 23 else 4), 8), (x, 20)])
                metal([(x, 3 + abs(x - 23) // 2), (x + 1, 13), (24, 21), (22, 20), (x - 1, 13)])
        elif i in (6, 7, 8, 11, 13, 14, 15):
            w = [6, 8, 10, 7, 9, 7, 6][(6, 7, 8, 11, 13, 14, 15).index(i)]
            metal([(23, 3), (24 + w, 7), (25 + w, 13), (26, 22), (22, 25), (24, 17), (21, 15)])
            if i in (6, 8, 11, 14):
                metal([(22, 10), (14, 12), (13, 20), (18, 15), (24, 15)])
            if i == 14:
                metal([(19, 9), (14, 7), (12, 12), (18, 15)])
            if i == 15:
                metal([(17, 11), (29, 11), (31, 17), (17, 18)])
        else:
            w = 2 + i % 4
            metal([(23, 2), (23 + w, 13), (24, 20), (21, 20), (23 - w, 13)])
            if i == 10:
                metal([(23, 0), (26, 16), (23, 23), (21, 15)])
                d.line((21, 22, 25, 22), fill=LIGHT, width=2)
            if i in (3, 4, 9):
                d.line((16, 18, 30, 18), fill=BRASS, width=2)
    elif i in (0, 1):
        if i == 1:
            shaft(10)
        d.line((19, 41, 15, 32, 18, 15, 23, 7, 29, 14, 31, 29, 24, 40), fill=BRASS, width=2)
        d.ellipse((18, 5, 28, 15), fill=WRAP, outline=LIGHT)
    elif i in (2, 3, 4, 5):
        if i == 3:
            for x, y in [(15, 15), (28, 5)]:
                shaft(y + 7, 42, x, 2)
                metal(
                    [
                        (x - 2, y + 5),
                        (x + 5, y + 5),
                        (x + 8, y),
                        (x + 10, y + 10),
                        (x + 6, y + 14),
                        (x, y + 11),
                    ]
                )
            return im.rotate(-32, Image.Resampling.NEAREST).resize(
                (32, 32), Image.Resampling.NEAREST
            )
        for x, y in [(15, 13), (25, 4)] if i in (2, 4) else [(23, 3)]:
            if i == 4:
                metal([(x, 33), (x + 4, 38), (x + 3, 44), (x, 40), (x - 3, 43), (x - 3, 37)])
            shaft(y + 7, 42, x, 2)
            metal([(x, y), (x + 3, y + 10), (x, y + 14), (x - 3, y + 11)])
    elif i < 12:
        w = 9 + (i % 3) * 2
        d.line(
            [(26, 4), (23 - w // 2, 9), (23 - w, 21), (22 - w, 25), (23 - w // 2, 37), (25, 44)],
            fill=EDGE,
            width=5,
        )
        d.line(
            [(26, 4), (23 - w // 2, 9), (23 - w, 21), (22 - w, 25), (23 - w // 2, 37), (25, 44)],
            fill=BRASS,
            width=3,
        )
        if i >= 9:
            d.line((26, 4, 29, 6, 25, 10), fill=LIGHT, width=2)
            d.line((25, 44, 28, 40, 25, 37), fill=LIGHT, width=2)
            if i == 10:
                d.line((19, 10, 12, 21, 13, 28, 18, 35), fill="#8d6461", width=3)
            if i == 11:
                d.line((20, 9, 10, 21, 11, 26, 19, 37), fill=STEEL, width=3)
        d.line((26, 4, 28, 23, 25, 44), fill=LIGHT)
        d.line((12, 24, 36, 24), fill=WOOD, width=2)
        metal([(37, 24), (31, 21), (31, 26)])
    else:
        shaft(6, 43, width=4 + (i == 14) * 2)
        span = 11 + (i - 12) * 2
        d.line([(23 - span, 18), (18, 10), (23, 9), (29, 10), (23 + span, 18)], fill=BRASS, width=3)
        d.line((23 - span, 18, 23, 25, 23 + span, 18), fill=LIGHT)
        if i == 15:
            d.rectangle((19, 16, 26, 29), fill=WRAP, outline=BRASS)
        metal([(23, 3), (25, 10), (21, 10)])
    return im.rotate(-32, Image.Resampling.NEAREST).resize((32, 32), Image.Resampling.NEAREST)


def atlas():
    sheet = Image.new("RGBA", (512, 128))
    for f in range(4):
        for i in range(16):
            sheet.paste(icon(f, i), (i * 32, f * 32))
    return sheet


if __name__ == "__main__":
    atlas().save(ROOT / "game/assets/sprites/weapons.png", optimize=True)
