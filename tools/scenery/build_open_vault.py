"""Builds art/bank/vault_open.png (+ normal map) from the closed vault: the round door swings out on its hinges
and the opening shows shelves of gold. Run from the repo root: python tools/scenery/build_open_vault.py"""
from pathlib import Path
import math, random
from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parents[2] / 'godot/art/bank'
CX, CY, R = 269, 127, 74      # the door's opening inside the vault sprite

def disc(size, cx, cy, r):
    m = Image.new('L', size, 0)
    ImageDraw.Draw(m).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return m

def interior(size):
    rng = random.Random(7)
    img = Image.new('RGBA', size, (18, 15, 20, 255)); d = ImageDraw.Draw(img)
    for i, col in enumerate([(30, 26, 32), (40, 34, 38), (50, 42, 44)]):   # stepped tunnel walls
        k = R - 4 - i * 7
        d.ellipse((CX - k, CY - k, CX + k, CY + k), fill=col + (255,))
    d.rectangle((CX - 50, CY - 46, CX + 50, CY + 52), fill=(27, 23, 30, 255))
    for row in range(3):
        y = CY - 14 + row * 31
        d.rectangle((CX - 50, y, CX + 50, y + 4), fill=(104, 78, 50, 255)); d.rectangle((CX - 50, y, CX + 50, y), fill=(150, 116, 76, 255))
        x = CX - 48
        while x < CX + 34:
            if rng.random() < 0.72:                              # gold bars, stacked two or three high
                for level in range(rng.choice((2, 3, 3))):
                    top = y - 7 - level * 7
                    d.rectangle((x, top, x + 15, top + 6), fill=(196, 138, 34, 255), outline=(82, 50, 16, 255))
                    d.rectangle((x + 2, top + 1, x + 12, top + 2), fill=(255, 218, 104, 255))
            else:                                                # banded notes
                d.rectangle((x, y - 13, x + 15, y - 1), fill=(92, 142, 84, 255), outline=(30, 52, 32, 255))
                d.rectangle((x + 5, y - 13, x + 9, y - 1), fill=(222, 212, 176, 255))
            x += 18
    return img

def swing(img, hinge, width, normal=False):
    door = img.crop((CX - R, CY - R, CX + R + 1, CY + R + 1)); door.putalpha(disc(door.size, R, R, R))
    thin = door.resize((width, door.height), Image.NEAREST).transpose(Image.FLIP_LEFT_RIGHT)
    if normal:
        px = thin.load()
        for y in range(thin.height):
            for x in range(thin.width):
                r, g, b, a = px[x, y]; px[x, y] = (255 - r, g, b, a)
    return thin, (hinge, CY - R)

def main():
    base = Image.open(ART / 'vault.png').convert('RGBA'); norm = Image.open(ART / 'vault_n.png').convert('RGBA')
    hole = disc(base.size, CX, CY, R)
    out = base.copy(); out.paste(interior(base.size), (0, 0), hole)
    ring = ImageDraw.Draw(out); ring.ellipse((CX - R, CY - R, CX + R, CY + R), outline=(24, 20, 22, 255), width=3)
    ring.arc((CX - R + 3, CY - R + 3, CX + R - 3, CY + R - 3), 20, 160, fill=(150, 152, 156, 255), width=3)
    nout = norm.copy(); nout.paste((128, 128, 255, 255), (0, 0, *base.size), hole)
    width = 58
    for src, dst, is_normal in ((base, out, False), (norm, nout, True)):
        thin, at = swing(src, CX + R - 2, width, is_normal)
        if not is_normal:                                        # the door's steel edge, seen side-on
            edge = Image.new('RGBA', thin.size, (0, 0, 0, 0)); edge.paste((62, 65, 72, 255), (0, 0, *thin.size), thin.getchannel('A'))
            dst.alpha_composite(edge, (at[0] + 9, at[1])); ImageDraw.Draw(thin).ellipse((0, 0, width - 1, thin.height - 1), outline=(28, 26, 30, 255), width=2)
        dst.alpha_composite(thin, at)
    nout.putalpha(out.getchannel('A'))
    out.save(ART / 'vault_open.png'); nout.save(ART / 'vault_open_n.png')

main()
