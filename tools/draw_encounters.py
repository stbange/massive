"""Paint the animated faction equipment and the ground loot atlas. CC BY 4.0 art."""

from pathlib import Path
import math
import wave
import struct
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1] / "game/assets/sprites"
EDGE, STEEL, BONE, GOLD = "#24212a", "#bfc9be", "#d0bd9b", "#d2ab67"
# Source body row, cloth shadow and cloth highlight for each illustrated foe.
COSTUMES = [
    (1, "#30232a", "#b99788"),
    (2, "#342824", "#c3a46f"),
    (3, "#252b33", "#abb1a6"),
    (4, "#28342e", "#adb399"),
    (4, "#31253b", "#c1a8bd"),
    (4, "#2d3232", "#b5bea7"),
    (5, "#3d292d", "#c0a99b"),
    (5, "#292730", "#b1a7be"),
    (5, "#36312b", "#c2ae88"),
    (6, "#2e2530", "#c1a1b7"),
    (6, "#2e293b", "#b1adc9"),
    (6, "#38282a", "#cfa18f"),
]


def uniform(frame, index, state, direction):
    _, dark, light = COSTUMES[index]
    grey = ImageOps.grayscale(frame)
    art = ImageOps.colorize(grey, dark, light).convert("RGBA")
    art.putalpha(frame.getchannel("A"))
    d = ImageDraw.Draw(art)
    if state == 10:
        d.line((10, 29, 25, 30), fill=light, width=2)
        return art
    side = 1 if direction < 5 else -1
    bob = (0, 1, 0, -1, 0)[state % 5] + (3 if state == 8 else 0)

    def points(coords):
        return [(19 + side * x, y + bob) for x, y in coords]

    def poly(coords, color):
        d.polygon(points(coords), fill=color, outline=EDGE)

    def line(coords, color, width=1):
        d.line(points(coords), fill=color, width=width)

    tilt = 3 if state in (5, 6, 7) else 0
    if index in (0, 6, 9):
        poly([(-4, 7), (0, 1), (5, 9), (3, 12), (-5, 12)], dark)
        for sign in (-1, 1):
            wing = 12 if index == 9 else 7
            poly(
                [
                    (sign * 4, 11),
                    (sign * (wing + 3), 5),
                    (sign * wing, 15),
                    (sign * 12, 19),
                    (sign * 4, 17),
                ],
                light,
            )
            poly([(sign * 7, 23), (sign * (13 + tilt), 13), (sign * 10, 24)], STEEL)
    elif index in (1, 8, 10):
        poly([(-9, 13), (-14, 12), (-16, 25), (-8, 26), (-5, 19)], dark)
        line([(-13, 15), (-11, 24)], GOLD, 2)
        poly(
            [(5, 20), (9, 14), (14, 15), (16, 21), (11, 24)],
            "#cb8e4d" if index != 10 else "#9cb6cf",
        )
        line([(12, 15), (14, 8), (16, 7)], BONE)
        if index == 10:
            poly([(-7, 8), (-8, 1), (-1, 6), (4, 0), (6, 9)], "#999bbe")
    elif index == 2:
        poly([(-4, 13), (-13, 10), (-16, 14), (-15, 27), (-10, 30), (-4, 26)], "#7b5444")
        line([(-10, 13), (-10, 27)], GOLD, 2)
        line([(-14, 17), (-6, 18)], GOLD)
    elif index == 3:
        poly([(-6, 10), (-2, 3), (4, 5), (6, 13)], "#55684e")
        line([(8, 7), (15, 12), (16, 23), (10, 30)], GOLD, 2)
        line([(8, 7), (9 - tilt, 19), (10, 30)], BONE)
    elif index in (4, 7):
        poly([(-6, 12), (-4, 5), (2, 2), (6, 10), (4, 16), (-1, 13)], dark)
        line([(10, 31), (11, 6)], GOLD, 2)
        line([(5, 3), (7, 8), (11, 10), (16, 6), (16, 2)], BONE, 2)
        poly([(-5, 15), (0, 18), (6, 15), (4, 28), (-6, 28)], light)
        line([(0, 17), (-1, 26)], GOLD)
    else:
        line([(-4, 31), (13 + tilt, 5)], "#a68d67", 3)
        poly([(10 + tilt, 9), (14 + tilt, 1), (15 + tilt, 8)], STEEL)
        poly([(-5, 12), (-8, 5), (-1, 6), (5, 9), (5, 13)], "#a78a6c" if index == 5 else "#b17863")
    return art


def enemies():
    base = Image.open(ROOT / "characters.png").convert("RGBA")
    sheet = Image.new("RGBA", (1280, 1320))
    for index, (row, _, _) in enumerate(COSTUMES):
        for state in range(11):
            for direction in range(8):
                x, y = direction * 40, (row * 11 + state) * 40
                frame = base.crop((x, y, x + 40, y + 40))
                sheet.paste(
                    uniform(frame, index, state, direction),
                    ((index % 4 * 8 + direction) * 40, (index // 4 * 11 + state) * 40),
                )
    sheet.save(ROOT / "warbands.png", optimize=True)


def spoils():
    sheet = Image.new("RGBA", (256, 32))
    for i in range(8):
        im = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(im)
        if i in (0, 1):
            d.polygon(
                [(2, 16), (15, 12), (29, 15), (28, 26), (15, 30), (3, 25)],
                fill="#70503b",
                outline=EDGE,
                width=2,
            )
            d.polygon(
                [
                    (2, 16),
                    (3, 10 if i == 0 else 3),
                    (15, 7 if i == 0 else 1),
                    (29, 10 if i == 0 else 3),
                    (29, 15),
                    (15, 20),
                ],
                fill="#493831",
                outline=EDGE,
                width=2,
            )
            for x in (8, 21):
                d.line((x, 10 if i == 0 else 3, x, 26), fill=GOLD, width=2)
            d.rectangle((14, 17, 17, 21), fill=GOLD)
            if i == 1:
                d.polygon([(5, 16), (16, 13), (26, 16), (15, 19)], fill="#e1ae55")
        elif i == 2:
            for x, y in [(9, 22), (19, 23), (13, 19), (18, 15)]:
                d.ellipse((x - 5, y - 3, x + 5, y + 3), fill="#986639", outline=EDGE)
                d.ellipse((x - 5, y - 4, x + 5, y + 1), fill=GOLD, outline="#e7ca83")
        elif i in (3, 4):
            d.polygon(
                [(13, 7), (18, 7), (18, 12), (23, 19), (21, 26), (11, 26), (8, 20), (13, 12)],
                fill="#a44846" if i == 3 else "#5186a5",
                outline=BONE,
                width=2,
            )
            d.rectangle((13, 5, 18, 8), fill="#916e49")
            d.line((12, 17, 12, 21), fill="#f3deba", width=2)
        elif i == 5:
            d.polygon([(6, 26), (11, 17), (25, 4), (24, 11), (13, 22)], fill=STEEL, outline=EDGE)
            d.line((7, 16, 16, 24), fill=GOLD, width=3)
        elif i == 6:
            d.polygon(
                [(6, 9), (16, 5), (25, 9), (23, 21), (16, 28), (8, 21)],
                fill="#647476",
                outline=GOLD,
                width=2,
            )
            d.line((16, 8, 16, 23), fill=BONE)
        else:
            d.line((8, 5, 10, 10, 16, 15, 22, 10, 24, 5), fill=GOLD, width=2)
            d.polygon(
                [(16, 11), (22, 18), (16, 27), (10, 18)], fill="#9a88ac", outline=BONE, width=2
            )
        sheet.paste(im, (i * 32, 0))
    sheet.save(ROOT / "spoils.png", optimize=True)


def chime():
    rate = 22050
    frames = bytearray()
    for i in range(rate // 3):
        t = i / rate
        envelope = min(1.0, t * 200) * math.exp(-13 * t)
        v = math.sin(math.tau * 1120 * t) + 0.46 * math.sin(math.tau * 1683 * t)
        frames.extend(struct.pack("<h", round(6800 * envelope * v)))
    with wave.open(str(ROOT.parent / "audio" / "loot.wav"), "wb") as out:
        out.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        out.writeframes(frames)


if __name__ == "__main__":
    enemies()
    spoils()
    chime()
