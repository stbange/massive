"""Draw the school seals and their field apparitions on an external pixel-art atlas."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
COLORS = ['#d4c7a6','#c57c52','#9abac1','#aba5ca','#98a176','#b7ad94','#b4a08c','#ab93b2','#bf827b','#c1ab72']
INK, SHADE, LIGHT = '#241e23', '#51434a', '#ece1be'


def picture(index, world):
    im = Image.new('RGBA', (48, 48))
    d = ImageDraw.Draw(im)
    col = COLORS[index % 10]
    def line(points, fill=LIGHT, width=2):
        d.line(points, fill=fill, width=width)
    def poly(points, fill=col):
        d.polygon(points, fill=fill, outline=INK)
    if not world:
        d.ellipse((2,2,45,45), fill='#272228', outline='#806f55', width=2)
        d.ellipse((6,6,41,41), outline='#554537')
        for x,y in [(24,4),(43,24),(24,43),(4,24)]: d.point((x,y),fill=LIGHT)
    if index == 0:
        poly([(12,30),(16,25),(17,18),(20,13),(27,13),(31,19),(32,26),(36,30)])
        line([(14,30),(34,30)]); d.ellipse((22,31,26,34),fill=LIGHT)
        if world:
            poly([(7,43),(10,13),(23,3),(37,13),(40,43),(34,43),(32,16),(15,16),(13,43)],'#877764')
    elif index == 1:
        poly([(12,31),(10,22),(17,26),(16,16),(21,19),(25,7),(27,20),(31,16),(35,25),(33,33),(24,37),(16,35)])
        poly([(19,31),(24,20),(25,28),(29,25),(27,32),(23,35)],LIGHT)
    elif index == 2:
        for x,y in [(14,17),(25,8),(32,20)]:
            poly([(x-4,y+12),(x,y),(x+5,y+7),(x+1,36)],col);line([(x,y+3),(x,31)],LIGHT,1)
    elif index == 3:
        poly([(29,6),(15,25),(22,25),(17,39),(34,19),(26,20)],col);line([(27,12),(19,23)],LIGHT,1)
    elif index == 4:
        line([(24,40),(24,14)],col,3)
        for x,y in [(11,17),(16,10),(33,13),(37,20),(12,26),(33,25)]:
            line([(24,y+10),(x,y)],col);line([(x,y),(x-2,y-5)],LIGHT,1)
        if world: line([(3,39),(42,39)],'#8d795b',4)
    elif index == 5:
        d.ellipse((13,10,35,32),fill=col,outline=INK,width=2)
        poly([(18,26),(30,26),(29,37),(18,34)])
        for x in (17,26): d.ellipse((x,19,x+5,24),fill=INK)
        line([(24,24),(22,28)],INK);line([(21,30),(21,34)],INK,1)
    elif index == 6:
        for x in (10,16,23,30,36): line([(x,13),(x,35),(x+2,31)],col,2)
        for y in (16,22): line([(9,y),(38,y)],LIGHT)
        if world:
            for x in (4,35):
                poly([(x,43),(x,11),(x+3,11),(x+3,6),(x+7,6),(x+7,11),(x+10,11),(x+10,43)],'#968575')
    elif index == 7:
        poly([(10,17),(19,19),(24,15),(29,19),(38,16),(34,30),(25,36),(16,31)])
        line([(14,23),(21,25)],INK,3);line([(27,24),(34,21)],INK,3)
    elif index == 8:
        poly([(24,6),(28,17),(34,25),(33,32),(29,36),(22,37),(16,33),(14,27),(18,19)])
        line([(19,24),(18,29),(21,32)],LIGHT)
    elif index == 9:
        line([(12,10),(35,10)],col,3);line([(12,37),(35,37)],col,3)
        for x in (16,32):
            line([(x,11),(x,17),(24,23),(x,31),(x,36)],col)
        poly([(18,16),(30,16),(24,21)],LIGHT);poly([(17,34),(24,28),(30,34)],LIGHT)
    elif index == 10:
        poly([(4,15),(16,20),(21,21),(32,12),(39,15),(41,19),(34,19),(28,30),(19,32),(7,29),(15,25)],'#c4b8a0')
        line([(15,22),(4,9),(20,17),(25,22)],LIGHT)
    elif index == 11:
        poly([(3,22),(12,25),(23,21),(29,15),(29,9),(33,15),(37,11),(37,19),(44,22),(40,26),(34,25),(28,32),(13,32)],'#a79c86')
        for x in (12,18,26,31): line([(x,29),(x-2,39)],LIGHT)
    elif index == 12:
        d.ellipse((18,3,31,14),fill=LIGHT,outline=INK)
        for x in (20,27): d.point((x,8),fill=INK)
        for y in (17,21,25):
            line([(13,y),(22,y+3),(33,y)],'#c4b49b',3)
        for x in (13,33): line([(x,16),(x+(3 if x>20 else -3),34)],LIGHT,3)
        for x in (19,27): line([(24,16),(x,29),(x+(4 if x>20 else -4),44)],LIGHT,3)
    elif index == 13:
        line([(24,10),(24,43)],'#927449',3);line([(7,17),(39,19)],'#927449',3)
        poly([(17,15),(30,16),(34,33),(30,30),(26,36),(20,31),(14,34)],'#9e8975')
        d.ellipse((19,6,28,15),fill='#b5a079');line([(15,8),(32,8)],LIGHT)
    elif index == 14:
        poly([(18,38),(15,18),(20,9),(24,6),(29,12),(32,20),(37,38),(30,35),(27,42),(22,36)],'#9994a1')
        poly([(21,14),(25,10),(28,17),(23,18)],SHADE)
    else:
        poly([(8,11),(21,12),(24,16),(28,12),(40,10),(39,34),(28,36),(24,39),(18,35),(7,33)],'#b9aa89')
        line([(24,17),(24,36)],SHADE)
        for y in (18,23,28): line([(11,y),(19,y+1)],SHADE,1);line([(29,y),(36,y-2)],SHADE,1)
    return im


def atlas():
    sheet=Image.new('RGBA',(16*48,2*48))
    for k in range(10): sheet.paste(picture(k,False),(k*48,0))
    for k in range(16): sheet.paste(picture(k,True),(k*48,48))
    return sheet


if __name__ == '__main__':
    atlas().save(ROOT/'game/assets/sprites/grimoires.png',optimize=True)
