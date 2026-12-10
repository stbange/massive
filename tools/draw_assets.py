#!/usr/bin/env python3
"""Regenerate Massive's CC BY 4.0 pixel art, props, voxel parts and sounds."""

from pathlib import Path
import math
import random
import struct
import wave

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1] / 'game/assets'


def tint(rgb, amount):
    return tuple(round(max(0, min(255, c * amount))) for c in rgb)


def textures():
    bases = {
        'moor': (65, 69, 58), 'fen': (51, 65, 60), 'quarry': (75, 79, 89),
        'ash': (53, 47, 54), 'path': (99, 85, 71), 'straw': (124, 112, 82),
        'tollstone': (108, 111, 111), 'palisade': (85, 75, 64), 'slate': (72, 81, 93),
        'obsidian': (55, 53, 63), 'timber': (90, 75, 62), 'roof': (85, 58, 52),
    }
    for index, (name, base) in enumerate(bases.items()):
        rng = random.Random(4200 + index)
        size = 128
        img = Image.new('RGB', (size, size))
        noise = Image.new('L', (16, 16))
        noise.putdata([rng.randrange(65, 196) for _ in range(256)])
        noise = noise.resize(img.size, Image.Resampling.BICUBIC)
        img.putdata([tint(base, .48 + p / 245 + rng.uniform(-.10, .18)) for p in noise.tobytes()])
        d = ImageDraw.Draw(img)
        if name in ('tollstone', 'slate', 'obsidian', 'roof'):
            h = 14 if name != 'roof' else 10
            for row, y in enumerate(range(0, size, h)):
                for x in range(-32 if row % 2 else -16, size, 31):
                    dark, light = tint(base, .48), tint(base, 1.24)
                    d.line((x, y, x + 30, y), fill=dark)
                    d.line((x, y, x, y + h), fill=dark)
                    d.line((x + 1, y + 1, x + 25, y + 1), fill=light)
        else:
            for _ in range(350 if name in ('moor', 'fen', 'straw') else 180):
                x, y = rng.randrange(size), rng.randrange(size)
                color = tint(base, rng.uniform(.51, 1.46))
                if name in ('timber', 'palisade'):
                    d.line((x, y, x, y + rng.randrange(3, 28)), fill=color)
                else:
                    d.line((x, y, x + rng.randint(-1, 2), y - rng.randint(1, 4)), fill=color)
        img.save(ROOT / 'materials' / f'{name}.png', optimize=True)


def actors():
    palettes = [
        ((74, 113, 101), (243, 189, 97), (203, 151, 105)),  # farmboy
        ((110, 67, 58), (207, 100, 54), (192, 132, 93)),
        ((133, 87, 45), (218, 172, 92), (171, 120, 83)),
        ((117, 132, 143), (209, 98, 56), (200, 145, 106)),
        ((83, 106, 59), (217, 134, 61), (141, 160, 90)),
        ((131, 77, 93), (232, 150, 103), (146, 104, 90)),
        ((96, 62, 90), (231, 139, 218), (207, 106, 119)),
    ]
    size, frames = 40, 11
    atlas = Image.new('RGBA', (8 * size, len(palettes) * frames * size))
    for actor, (cloth, accent, skin) in enumerate(palettes):
        for frame in range(frames):
            for direction in range(8):
                image = Image.new('RGBA', (size, size))
                draw = ImageDraw.Draw(image)
                tilt = round(math.sin(direction * math.pi / 4) * 4)
                front = math.cos(direction * math.pi / 4)
                sx, stride = (1 if tilt >= 0 else -1), (0, 3, 1, -3, -1)[frame % 5]
                x, y = 19 + (2 if frame == 6 else 0) * sx, 16 + (4 if frame == 8 else 0)
                border = (28, 29, 34)
                highlight, shadow = tint(cloth, 1.38), tint(cloth, .57)
                if frame == 10:
                    draw.polygon(((8, 29), (10, 25), (30, 25), (34, 30), (30, 34), (11, 33)), fill=border)
                    draw.rectangle((13, 27, 24, 31), fill=shadow)
                    draw.rectangle((25, 27, 29, 30), fill=skin)
                else:
                    for side in (-1, 1):
                        foot = x + side * (3 + stride // 2) + tilt // 2
                        step = 2 if side * stride > 1 else 0
                        draw.line((x + 3 * side, y + 6, foot, 32 - step), fill=border, width=5)
                        draw.line((x + 3 * side, y + 6, foot, 31 - step), fill=(68, 51, 48), width=3)
                        draw.line((foot, 32 - step, foot + sx * 2, 32 - step), fill=(110, 82, 57), width=3)
                    if actor == 0 or actor in (5, 6):
                        wave = stride // 2
                        draw.polygon(((x - 6, y - 4), (x + 3, y - 3), (x - 3 + wave, y + 13),
                                      (x - 11 + wave, y + 11), (x - 8, y + 3)), fill=shadow, outline=border)
                    draw.polygon(((x - 5, y - 5), (x + 5, y - 5), (x + 7, y + 1), (x + 4, y + 8),
                                  (x - 5, y + 8), (x - 7, y + 1)), fill=cloth, outline=border)
                    draw.line((x - 4, y - 3, x + 4, y - 3), fill=highlight, width=2)
                    draw.line((x - 4, y + 4, x + 4, y + 4), fill=shadow, width=2)
                    if actor in (0, 3, 4):
                        draw.line((x - 5, y - 3, x, y + 1, x + 5, y - 3), fill=accent, width=2)
                    hx = x + tilt // 2
                    draw.rounded_rectangle((hx - 4, y - 13, hx + 4, y - 5), 2, fill=border)
                    hair = highlight if actor in (3, 4, 5, 6) else (87, 56, 38)
                    draw.rectangle((hx - 3, y - 12, hx + 3, y - 8), fill=hair)
                    if front > -.55:
                        draw.rectangle((hx - 2, y - 9, hx + 3, y - 6), fill=skin)
                        draw.point((hx + 2 * sx, y - 8), fill=border)
                    if actor >= 4:
                        draw.line((hx - 3, y - 11, hx - 6, y - 15), fill=accent, width=2)
                        draw.line((hx + 3, y - 11, hx + 6, y - 15), fill=accent, width=2)
                    hand = (x + sx * (12 if frame in (6, 7) else 7), y + (0 if frame == 5 else 4) + stride // 2)
                    draw.line((x + 4 * sx, y - 2, *hand), fill=border, width=5)
                    draw.line((x + 4 * sx, y - 2, *hand), fill=highlight, width=2)
                    draw.ellipse((hand[0]-1, hand[1]-1, hand[0]+1, hand[1]+1), fill=skin)
                    if frame == 7 or actor == 6:
                        draw.ellipse((hand[0]-3, hand[1]-5, hand[0]+3, hand[1]+1), fill=(251, 139, 70), outline=(249, 212, 129))
                    elif actor == 2:
                        draw.arc((hand[0]-5, hand[1]-9, hand[0]+5, hand[1]+7), 265 if sx > 0 else 85, 100 if sx > 0 else 270, fill=accent, width=2)
                    else:
                        tip = (hand[0] + sx * (8 if frame == 6 else 4), hand[1] - (1 if frame == 6 else 9))
                        draw.line((*hand, *tip), fill=(44, 49, 54), width=4)
                        draw.line((*hand, *tip), fill=(196, 209, 207), width=2)
                atlas.alpha_composite(image, (direction * size, (actor * frames + frame) * size))
    atlas.save(ROOT / 'sprites' / 'characters.png', optimize=True)
    star = Image.new('RGBA', (24, 24))
    draw = ImageDraw.Draw(star)
    draw.polygon(((12, 0), (15, 8), (24, 12), (15, 15), (12, 24), (9, 15), (0, 12), (9, 9)), fill=(255, 242, 188, 255))
    star.filter(ImageFilter.GaussianBlur(.6)).save(ROOT / 'sprites' / 'spark.png')


def mesh(name, verts, faces):
    with (ROOT / 'meshes' / f'{name}.obj').open('w', encoding='ascii') as out:
        out.write(f'# Massive - {name} - CC BY 4.0\n')
        for v in verts:
            out.write('v ' + ' '.join(f'{n:.5f}' for n in v) + '\n')
        out.write('vt 0 0\nvt 1 0\nvt 1 1\nvt 0 1\n')
        for face in faces:
            out.write('f ' + ' '.join(f'{p}/{i%4 + 1}' for i, p in enumerate(face)) + '\n')


def props():
    mesh('roof', [(-.5, 0, -.5), (.5, 0, -.5), (.5, 0, .5), (-.5, 0, .5), (0, 1, -.5), (0, 1, .5)],
         [(1, 4, 6, 5), (2, 5, 6, 3), (1, 5, 2), (4, 3, 6)])
    mesh('rock', [(-.45, 0, -.4), (.43, 0, -.4), (.5, 0, .31), (-.49, 0, .41),
                  (-.25, .6, -.25), (.21, .5, -.27), (.33, .72, .14), (-.2, .5, .26), (-.03, .89, .04)],
         [(1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 8, 4), (4, 8, 5, 1), (5, 9, 6), (6, 9, 7), (7, 9, 8), (8, 9, 5)])
    verts, faces = [], []
    for i in range(32):
        a = i * math.tau / 32
        for radius in (.92, 1):
            verts.append((math.cos(a) * radius, 0, math.sin(a) * radius))
        here, there = i * 2 + 1, (i + 1) % 32 * 2 + 1
        faces.append((here, there, there+1, here+1))
    mesh('ring', verts, faces)


def voxels():
    def chunk(tag, data, children=b''):
        return struct.pack('<4sII', tag, len(data), len(children)) + data + children

    def write(name, dims, palette, fn):
        w, h, d = dims
        cells = bytearray()
        for y in range(h):
            for z in range(d):
                for x in range(w):
                    tone = fn(x, y, z)
                    if tone:
                        cells += bytes((x, z, y, tone))
        p = b''.join(bytes((*rgb, 255)) for rgb in palette).ljust(1024, b'\x00')
        children = chunk(b'SIZE', struct.pack('<III', w, d, h))
        children += chunk(b'XYZI', struct.pack('<I', len(cells)//4) + cells)
        children += chunk(b'RGBA', p)
        (ROOT / 'voxels' / f'{name}.vox').write_bytes(b'VOX ' + struct.pack('<I', 150) + chunk(b'MAIN', b'', children))

    bases = {'brute': (101, 111, 67), 'minotaur': (130, 77, 63), 'demon': (92, 50, 85),
             'bell_ogre': (105, 99, 69), 'glasshorn': (86, 93, 117)}
    for kind, base in bases.items():
        palette = [base, tint(base, .71), tint(base, 1.27), (214, 176, 117), (254, 113, 48)]
        def torso(x, y, z):
            if kind == 'bell_ogre' and 2 <= x <= 13 and 1 <= z <= 8:
                return 4 if y in (1, 6, 9) else 2
            if kind == 'glasshorn' and y > 6 and abs(x-7.5) > 4 and z >= 4:
                return 3 if (x+y)%3 else 4
            return 1 + (x * 19 + z * 7 + y * 11) % 3 if abs(x-7.5) + abs(z-4.5) < 10 and abs(x-7.5) < 4 + y*.45 else 0
        def head(x, y, z):
            if kind == 'bell_ogre':
                if 1 <= x <= 10 and abs(z-3.5) + .25*y < 5 and y < 9:
                    return 4 if y in (0, 7) or x in (2,9) else 2
                return 0
            if kind == 'glasshorn' and y >= 7 and abs(x-5.5) + (y-7)*.7 < 6 and x%3!=1:
                return 4 if z<5 else 3
            if y >= 7 and (x in (1, 2, 9, 10)) and 2 <= z <= 5 and y <= 8 + abs(x-5.5) / 2:
                return 4
            if 2 <= x <= 9 and y <= 7 and 1 <= z <= 6:
                return 5 if z == 1 and x in (3, 8) and y in (4, 5) else 1 + (x+2*y+z)%3
            return 0
        def limb(x, y, z):
            if abs(x-2.5) + abs(z-2.5) <= 4 or (y < 3 and 1 < x < 5):
                return 4 if y == 2 and kind == 'minotaur' else 1 + (3*x+y+z)%3
            return 0
        write(f'{kind}-torso', (16, 11, 10), palette, torso)
        write(f'{kind}-head', (12, 11, 8), palette, head)
        write(f'{kind}-limb', (6, 12, 6), palette, limb)


def sounds():
    for index, (name, seconds, freq) in enumerate((('sword', .24, 240), ('spell', .47, 420),
            ('dodge', .19, 110), ('impact', .22, 87), ('checkpoint', .8, 329), ('ember', 1.9, 80))):
        rng = random.Random(138 + index)
        rate = 22050
        samples = bytearray()
        noise = 0.0
        for i in range(round(rate * seconds)):
            t = i / rate
            a = min(1, t * 70) * (1 - t / seconds) ** 2
            noise = .74 * noise + .26 * rng.uniform(-1, 1)
            if name == 'checkpoint':
                tone = sum(math.sin(math.tau * freq * k * t) for k in (1, 1.25, 1.5)) * .2
            else:
                pitch = freq * t * (1 - .39 * t / seconds)
                tone = .45 * math.sin(math.tau * pitch) + .17 * math.sin(2.8 * math.tau * pitch)
            blend = (.45 if name in ('sword', 'dodge', 'ember') else .14)
            samples += struct.pack('<h', int(18000 * a * (tone * (1-blend) + noise * blend)))
        with wave.open(str(ROOT / 'audio' / f'{name}.wav'), 'wb') as out:
            out.setparams((1, 2, rate, 0, 'NONE', 'not compressed'))
            out.writeframes(samples)


if __name__ == '__main__':
    for folder in ('materials', 'sprites', 'meshes', 'voxels', 'audio'):
        (ROOT / folder).mkdir(parents=True, exist_ok=True)
    textures()
    actors()
    props()
    voxels()
    sounds()
