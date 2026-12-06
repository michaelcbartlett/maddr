"""Draw the gothic lab as original pixel sprites at a 480 × 270 design resolution."""

from pathlib import Path
from random import Random
from math import cos, sin, tau

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LAB = ROOT / "godot/art/lab"
ART = LAB / "scenery"
SIZE = (480, 270)
INK = "#171523"
DEEP = "#251e31"
SHADE = "#36253e"
STONE = "#392c47"
STONE_LIGHT = "#665066"
METAL = "#6e4755"
COPPER = "#a76458"
BRASS = "#d79564"
GOLD = "#ffd09a"
IVORY = "#f6daae"
WATER = "#234b64"
TEAL = "#40899a"
CYAN = "#75c9c4"
MINT = "#bcf4d9"
RED = "#a63f54"


class Stage:
    def __init__(self):
        self.parts = []

    def piece(self, layer, name, depth, paint, role="", alternate=None):
        image = paint if isinstance(paint, Image.Image) else Image.new("RGBA", SIZE)
        if not isinstance(paint, Image.Image):
            paint(ImageDraw.Draw(image))
        other = None
        bounds = image.getbbox()
        if alternate:
            other = Image.new("RGBA", SIZE)
            alternate(ImageDraw.Draw(other))
            if other.getbbox() != bounds:
                raise ValueError(f"The two states of {name} need matching bounds")
        if not bounds:
            raise ValueError(f"{name} is empty")
        x0, y0, x1, y1 = bounds
        crop = (max(0, x0 - 6), max(0, y0 - 6), min(SIZE[0], x1 + 6), min(SIZE[1], y1 + 6))
        self.parts.append((layer, name, depth, role, image, crop))
        if other:
            other.crop(crop).save(ART / "return_vat_empty.png", optimize=True)

    def save(self):
        scene = ["[gd_scene format=3]", ""]
        panorama = Image.new("RGBA", SIZE)
        for index, (_, name, _, _, _, _) in enumerate(self.parts, 1):
            scene.append(f'[ext_resource type="Texture2D" path="res://art/lab/scenery/{name}.png" id="{index}"]')
        scene += ["", '[node name="LabScenery" type="Node2D"]', ""]
        previous = ""
        for index, (layer, name, depth, role, image, crop) in enumerate(self.parts, 1):
            if layer != previous:
                scene += [f'[node name="{layer}" type="Node2D" parent="."]', ""]
                previous = layer
            image.crop(crop).save(ART / f"{name}.png", optimize=True)
            if role == "vat":
                panorama.alpha_composite(Image.open(ART / "return_vat_empty.png"), crop[:2])
            else:
                panorama.alpha_composite(image)
            scene += [f'[node name="{name}" type="Sprite2D" parent="{layer}"]',
                      f"position = Vector2({crop[0] * 2}, {crop[1] * 2})",
                      "scale = Vector2(2, 2)", f'texture = ExtResource("{index}")',
                      "centered = false", f"metadata/depth = {float(depth)}"]
            if role:
                scene.append(f'metadata/role = "{role}"')
            scene.append("")
        (ROOT / "godot/ui/lab_scenery.tscn").write_text("\n".join(scene), encoding="utf-8")
        panorama.resize((960, 540), Image.Resampling.NEAREST).convert("RGB").save(LAB / "redrawn_lab.png", optimize=True)
        print(f"Drew {len(self.parts)} separately placed pixel sprites.")


def line(draw, points, color, width=1):
    draw.line(points, fill=color, width=width, joint="curve")


def plate(draw, rect, color=METAL, shine=BRASS):
    x, y, right, bottom = rect
    draw.rounded_rectangle(rect, 3, fill=color, outline=INK, width=2)
    line(draw, [(x + 3, y + 2), (right - 3, y + 2)], shine)
    for xpos in (x + 4, right - 4):
        draw.point((xpos, bottom - 3), fill=GOLD if shine == BRASS else shine)


def stonework(draw):
    draw.rectangle((0, 0, 479, 269), fill=DEEP)
    rng = Random(57)
    face = ["#292439", "#2c263e", "#332943", "#3b2d47", "#41334c"]
    for row, y in enumerate(range(-9, 167, 13)):
        for x in range(-13 * (row % 2), 480, 26):
            tint = rng.choice(face)
            draw.rectangle((x + 1, y + 1, x + 24, y + 11), fill=tint)
            line(draw, [(x + 2, y + 1), (x + 21, y + 1)], "#48374d")
            line(draw, [(x + 2, y + 11), (x + 23, y + 11)], INK)
            if rng.random() < 0.7:
                xx, yy = x + rng.randrange(4, 15), y + rng.randrange(4, 9)
                line(draw, [(xx, yy), (xx + rng.randrange(2, 8), yy)], "#292034")
    for x in (5, 159, 203, 347, 460):
        draw.rectangle((x, 0, x + 13, 163), fill="#3b2a44", outline=INK, width=2)
        line(draw, [(x + 2, 0), (x + 2, 157)], "#785262", 2)
        line(draw, [(x + 10, 3), (x + 10, 158)], "#30213b", 2)
        for y in range(8, 162, 17):
            line(draw, [(x + 1, y), (x + 12, y)], "#251f32", 2)
        for y in (15, 83, 155):
            plate(draw, (x - 3, y, x + 16, y + 6), "#50364c", STONE_LIGHT)
    for left, right, top in [(12, 175, -61), (172, 370, -45), (343, 478, -55)]:
        draw.arc((left, top, right, 127), 181, 359, fill=INK, width=7)
        draw.arc((left + 4, top + 5, right - 4, 133), 185, 355, fill="#735060", width=3)
        draw.arc((left + 10, top + 9, right - 10, 124), 195, 340, fill="#4c3952", width=2)
    draw.rectangle((0, 153, 479, 169), fill="#281f36")
    line(draw, [(0, 156), (479, 156)], "#4e3c57", 2)


def slate_tile():
    tile = Image.new("RGB", (24, 24), "#333d59")
    draw = ImageDraw.Draw(tile)
    rng = Random(82)
    for _ in range(60):
        x, y = rng.randrange(2, 22), rng.randrange(2, 22)
        line(draw, [(x, y), (min(x + rng.randrange(1, 5), 22), y)], rng.choice(("#42475d", "#38425e", "#4a4a63", "#2e364f")))
    draw.rectangle((0, 0, 23, 23), outline="#181b2e")
    line(draw, [(1, 1), (22, 1), (22, 20)], "#53546a")
    return tile


def floor_image(tile):
    # Project square tiles towards two vanishing points in the back of the lab.
    matrix = np.array(((560 * .12, -160 * .11, 240),
                       (115 * .12, 107 * .11, 238),
                       (.12, .11, 1)))
    inverse = np.linalg.inv(matrix)
    y, x = np.ogrid[:SIZE[1], :SIZE[0]]
    denominator = np.maximum(inverse[2, 0] * x + inverse[2, 1] * y + inverse[2, 2], .05)
    u, v = [(row[0] * x + row[1] * y + row[2]) / denominator for row in inverse[:2]]
    sample = np.asarray(tile)[np.floor(v * 24).astype(int) % 24, np.floor(u * 24).astype(int) % 24].astype(float)
    for xx, yy, rgb in [(124, 173, (9, 15, 24)), (326, 199, (1, 22, 31)), (410, 207, (20, 7, 3))]:
        pool = np.exp(-((x - xx) / 65) ** 2 - ((y - yy) / 49) ** 2)
        sample += (pool * 6).astype(int)[..., None] / 6 * rgb
    floor = Image.fromarray(np.uint8(np.clip(sample, 0, 255))).convert("RGBA")
    alpha = Image.new("L", SIZE)
    ImageDraw.Draw(alpha).polygon([(0, 163), (110, 156), (215, 151), (353, 151), (479, 158), (479, 269), (0, 269)], fill=255)
    floor.putalpha(alpha)
    return floor


def reflections(draw):
    rng = Random(102)
    for x, y, radius, tall, colors in [
        (123, 169, 15, 38, ("#3c7a8c", "#5199a0", "#60a6a8")),
        (188, 164, 11, 55, ("#567783", "#527e94", "#69ada9")),
        (233, 163, 11, 39, ("#456775", "#579199", "#487c8d")),
        (331, 193, 38, 76, ("#37647b", "#458294", "#64aeb1")),
        (402, 180, 15, 81, ("#684957", "#945e63", "#b57e73")),
        (82, 174, 15, 42, ("#805968", "#96645e", "#ad7969")),
    ]:
        for i in range(tall):
            yy = y + i
            ratio = i / tall
            center = x + round((x - 245) * ratio * .14)
            for _ in range(2 if i < tall * .6 else 1):
                if rng.random() > (0.85 - ratio * .6):
                    continue
                dx = rng.randrange(-radius, radius + 1)
                width = rng.randrange(1, 3 + round(radius * .34))
                line(draw, [(center + dx, yy), (center + dx + width, yy)], rng.choice(colors))


def medallion(draw):
    box = (161, 182, 270, 217)
    draw.ellipse(box, fill="#33415e", outline="#171b32", width=2)
    draw.ellipse((164, 184, 267, 215), outline="#65556a", width=3)
    draw.ellipse((173, 188, 258, 211), outline="#65a7a6", width=2)
    for step in range(12):
        ang = tau * step / 12
        x, y = 215 + cos(ang) * 48, 199 + sin(ang) * 14
        draw.line((x, y, x + 3, y), fill=BRASS)
    helix(draw, 215, 190, 17, 6, CYAN, MINT)


def helix(draw, x, y, length, width, color=BRASS, rung=GOLD):
    a, b = [], []
    for i in range(length):
        offset = round(sin(i * tau / max(12, length * .63)) * width)
        a.append((x + offset, y + i))
        b.append((x - offset, y + i))
        if i % 4 == 0: line(draw, [a[-1], b[-1]], rung)
    line(draw, a, color)
    line(draw, b, color)


def arch_points():
    return [(215, 72), (215, 38), (218, 27), (225, 16), (237, 5), (253, -8), (279, -22),
            (306, -8), (325, 5), (336, 18), (342, 31), (344, 46), (344, 72)]


def stained_sky(draw):
    draw.polygon(arch_points(), fill="#294264")
    mask = Image.new("1", SIZE)
    ImageDraw.Draw(mask).polygon(arch_points(), fill=1)
    rng = Random(118)
    for y in range(0, 72):
        for _ in range(13):
            x = rng.randrange(215, 345)
            if mask.getpixel((x, y)):
                draw.point((x, y), fill=rng.choice(("#345579", "#365376", "#3b5671", "#416482")))


def distant_towers(draw):
    draw.ellipse((280, 9, 311, 38), fill="#91bfc0", outline="#6e909f", width=1)
    for offset in [(283, 18, 7), (301, 30, 5), (293, 13, 4), (288, 27, 3)]:
        draw.line((offset[0], offset[1], offset[0] + offset[2], offset[1]), fill="#719da8")
    draw.polygon([(216, 64), (243, 58), (259, 60), (267, 55), (285, 56), (316, 50), (342, 56), (342, 70), (216, 70)], fill="#293548")
    for x, y, w in [(260, 49, 7), (273, 31, 6), (282, 41, 8), (296, 24, 8), (310, 45, 6), (322, 42, 9)]:
        draw.rectangle((x, y, x + w, 62), fill="#25243d")
        draw.polygon([(x - 2, y), (x + w + 2, y), (x + w // 2, y - 9)], fill="#20253d")
        for yy in range(y + 4, 61, 6):
            if (yy + x) % 3: draw.point((x + 3, yy), fill=BRASS)


def window_frame(draw):
    points = arch_points()
    line(draw, points, INK, 7)
    line(draw, points, "#5d475e", 3)
    line(draw, [(217, 71), (340, 71)], INK, 6)
    for x, top in ((234, 12), (255, 0), (278, -4), (302, 0), (324, 14)):
        line(draw, [(x, top), (x, 71)], "#171b30", 3)
        line(draw, [(x + 1, top + 2), (x + 1, 70)], "#567286")
    for y in (32, 49):
        line(draw, [(217, y), (341, y)], "#171b30", 3)
    line(draw, [(221, 37), (246, 16), (278, 1), (308, 17), (337, 37)], "#211e34", 3)
    line(draw, [(221, 37), (246, 18), (278, 3), (308, 19), (337, 37)], "#6a5a71")


def rail(draw, left, right, y, rise):
    positions = list(range(left, right + 1, 4))
    top = [(x, round(y - rise * sin((x - left) * np.pi / (right - left)))) for x in positions]
    low = [(x, yy + 13) for x, yy in top]
    for x, yy in top[::2]:
        line(draw, [(x, yy), (x, yy + 15)], INK, 3)
        line(draw, [(x, yy + 1), (x, yy + 14)], METAL)
    for points in (top, low):
        line(draw, points, INK, 5)
        line(draw, points, METAL, 2)
        line(draw, [(x, yy - 1) for x, yy in points], BRASS)


def bookcase(draw):
    rng = Random(16)
    draw.rectangle((0, -1, 149, 66), fill=INK, outline=BRASS, width=2)
    for x in (2, 46, 94, 144):
        draw.rectangle((x, 0, x + 4, 65), fill=COPPER, outline=DEEP)
        line(draw, [(x, 0), (x, 65)], BRASS)
    for y in (20, 41, 63):
        for x in range(5, 145, 5):
            if x in range(43, 48) or x in range(92, 97) or rng.random() < .12:
                continue
            top = y - rng.randrange(9, 19)
            draw.rectangle((x, top, x + rng.randrange(2, 5), y - 1),
                           fill=rng.choice((SHADE, METAL, COPPER, TEAL, "#695278")), outline=INK)
            line(draw, [(x + 1, top + 3), (x + 2, top + 3)], rng.choice((GOLD, BRASS, CYAN)))
        plate(draw, (0, y, 149, y + 5), METAL, COPPER)


def pipe(draw, points, width=9, color=COPPER):
    line(draw, points, INK, width + 4)
    line(draw, points, SHADE, width)
    line(draw, [(x - 1, y - 1) for x, y in points], color, max(2, width // 2))
    line(draw, [(x - 2, y - 2) for x, y in points], BRASS if color == COPPER else CYAN)
    for a, b in zip(points, points[1:]):
        if abs(b[0] - a[0]) + abs(b[1] - a[1]) < 12:
            continue
        x, y = (a[0] + b[0]) // 2, (a[1] + b[1]) // 2
        if abs(b[0] - a[0]) > abs(b[1] - a[1]):
            plate(draw, (x - 2, y - width // 2 - 1, x + 2, y + width // 2 + 1), METAL)
        else:
            plate(draw, (x - width // 2 - 1, y - 2, x + width // 2 + 1, y + 2), METAL)


def sconce(draw, x, y):
    plate(draw, (x - 5, y - 3, x + 5, y + 13), SHADE, BRASS)
    line(draw, [(x - 8, y - 7), (x - 7, y + 1), (x, y + 5), (x + 7, y + 1), (x + 8, y - 7)], INK, 4)
    line(draw, [(x - 8, y - 5), (x - 7, y), (x, y + 3), (x + 7, y), (x + 8, y - 5)], BRASS)
    for dx in (-8, 0, 8):
        candle(draw, x + dx, y - (3 if dx == 0 else 0), False)


def candle(draw, x, y, base=True):
    draw.rectangle((x - 2, y - 8, x + 2, y - 1), fill=IVORY, outline=METAL)
    draw.polygon([(x - 3, y - 9), (x - 2, y - 13), (x, y - 18), (x + 1, y - 13), (x + 3, y - 11), (x + 2, y - 8)], fill=BRASS)
    draw.polygon([(x - 1, y - 9), (x, y - 14), (x + 1, y - 9)], fill="#fff2bf")
    if base:
        draw.ellipse((x - 8, y, x + 8, y + 5), fill=METAL, outline=INK)
        line(draw, [(x - 4, y + 2), (x + 4, y + 2)], BRASS)


def banner(draw, x, y):
    draw.polygon([(x - 11, y), (x + 11, y), (x + 11, y + 31), (x + 6, y + 34),
                  (x, y + 40), (x - 6, y + 35), (x - 11, y + 34)], fill="#6e354d", outline=INK, width=2)
    line(draw, [(x - 9, y + 1), (x - 9, y + 33), (x, y + 38), (x + 9, y + 32), (x + 9, y)], BRASS)
    plate(draw, (x - 14, y - 2, x + 14, y + 2), METAL)
    helix(draw, x, y + 6, 25, 5)


def ladder(draw):
    for y in range(38, 170, 10):
        x = round(81 + (y - 33) * .23)
        line(draw, [(x, y), (x + 12, y - 1)], INK, 4)
        line(draw, [(x, y - 1), (x + 12, y - 2)], BRASS, 2)
    for x in (80, 92):
        line(draw, [(x, 30), (x + 34, 172)], INK, 5)
        line(draw, [(x, 30), (x + 33, 171)], COPPER, 2)
        line(draw, [(x - 1, 31), (x + 32, 171)], BRASS)


def noticeboard(draw):
    draw.polygon([(1, 70), (98, 86), (100, 166), (1, 170)], fill=METAL, outline=INK, width=3)
    draw.polygon([(4, 77), (94, 91), (96, 160), (4, 163)], fill="#52364b", outline=BRASS)
    for i in range(8):
        y = 90 + i * 9
        line(draw, [(5, y), (92, y + 3)], SHADE)


def parchment(draw, x, y, w, h, sketch):
    draw.polygon([(x, y), (x + w - 2, y - 2), (x + w, y + h - 2), (x + 3, y + h), (x, y + h - 4)],
                 fill="#bb8967", outline=INK)
    draw.polygon([(x + 2, y + 1), (x + w - 4, y), (x + w - 2, y + h - 4), (x + 4, y + h - 2)],
                 fill=IVORY)
    draw.point((x + w // 2, y + 1), fill=RED)
    if sketch == "helix":
        helix(draw, x + w // 2, y + 5, h - 10, w // 4, METAL, COPPER)
    elif sketch == "profile":
        line(draw, [(x + 6, y + 15), (x + 7, y + 8), (x + 13, y + 5), (x + 18, y + 10),
                    (x + 22, y + 14), (x + 18, y + 16), (x + 19, y + 20), (x + 13, y + 23)], METAL, 2)
    elif h >= 25:
        for i in range(3):
            xx = x + 5 + i * 7
            draw.ellipse((xx, y + 11, xx + 3, y + 14), fill=METAL)
            line(draw, [(xx + 1, y + 14), (xx + 1, y + 22)], COPPER, 3)
    for i in range(3):
        yy = y + h - 4 - i * 3
        line(draw, [(x + 5, yy), (x + 13 + i * 2, yy)], "#bd956f")


def lampshade(draw, x, y, wide=22):
    draw.polygon([(x - wide // 2, y), (x - wide // 3, y - 8), (x - 2, y - 13), (x + 5, y - 12),
                  (x + wide // 3, y - 7), (x + wide // 2, y)], fill=COPPER, outline=INK, width=2)
    line(draw, [(x - wide // 3, y - 2), (x - 3, y - 9), (x + 3, y - 10)], BRASS, 2)
    draw.ellipse((x - wide // 2, y - 2, x + wide // 2, y + 6), fill=IVORY, outline=INK, width=2)
    line(draw, [(x - 4, y + 2), (x + 5, y + 2)], "#fff3bf")


def hanging_lamp(draw):
    pipe(draw, [(7, 76), (7, 62), (11, 58), (29, 58), (29, 46), (35, 40), (44, 40), (48, 45), (48, 61)], width=3)
    lampshade(draw, 48, 68, 27)


def dial(draw, x, y, radius, glow=CYAN):
    draw.ellipse((x - radius - 2, y - radius - 2, x + radius + 2, y + radius + 2), fill=COPPER, outline=INK, width=2)
    draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill="#29445c", outline=glow)
    line(draw, [(x - radius + 2, y), (x - 4, y + 2), (x, y - 4), (x + 3, y + 3),
                (x + radius - 2, y - 1)], glow)
    draw.point((x - radius + 3, y - radius + 3), fill=MINT)


def coil(draw, x, y, skew=0):
    line(draw, [(x, y + 13), (x + skew, y - 3)], INK, 5)
    line(draw, [(x, y + 13), (x + skew, y - 3)], COPPER, 2)
    for i in range(3):
        xx, yy = x + i * skew // 3, y + 9 - i * 3
        draw.ellipse((xx - 5, yy - 2, xx + 5, yy + 1), outline=CYAN)
    draw.ellipse((x + skew - 4, y - 6, x + skew + 4, y + 1), fill=BRASS, outline=INK)
    draw.point((x + skew - 1, y - 4), fill=IVORY)


def clone(draw, x, y):
    draw.polygon([(x - 3, y + 23), (x - 6, y + 34), (x - 2, y + 39), (x, y + 28), (x + 2, y + 28),
                  (x + 2, y + 38), (x + 7, y + 38), (x + 5, y + 25)], fill="#6a7b8a", outline="#2b4667")
    draw.polygon([(x - 4, y + 12), (x + 5, y + 12), (x + 9, y + 25), (x + 6, y + 28),
                  (x + 3, y + 19), (x + 5, y + 25), (x - 4, y + 25), (x - 4, y + 20),
                  (x - 7, y + 28), (x - 10, y + 25)], fill="#88aeaa", outline=WATER)
    draw.polygon([(x - 9, y + 10), (x - 11, y + 6), (x - 8, y + 4), (x - 9, y + 1), (x - 3, y),
                  (x - 1, y - 3), (x + 4, y), (x + 6, y - 2), (x + 11, y + 2), (x + 8, y + 5),
                  (x + 10, y + 8), (x + 6, y + 11)], fill=CYAN)
    draw.ellipse((x - 5, y + 3, x + 7, y + 14), fill="#bba98d", outline=WATER)
    line(draw, [(x - 5, y + 7), (x + 6, y + 7)], INK, 2)
    draw.point((x, y + 7), fill=MINT)
    draw.point((x + 4, y + 7), fill=MINT)
    line(draw, [(x + 1, y + 11), (x + 5, y + 11)], METAL)


def vat_glass(draw, x, top, bottom, filled):
    r = 17
    draw.rounded_rectangle((x - r, top, x + r, bottom), 7, fill="#20243d", outline=INK, width=2)
    if filled:
        draw.rounded_rectangle((x - r + 2, top + 3, x + r - 2, bottom - 2), 5, fill=WATER, outline=CYAN)
        draw.rectangle((x - 10, top + 5, x + 11, bottom - 4), fill="#2a5b72")
        clone(draw, x, top + 6)
        for i in range(13):
            xx, yy = x - 13 + (i * 11) % 26, top + 3 + (i * 17) % (bottom - top - 5)
            draw.point((xx, yy), fill=MINT if i % 3 == 0 else TEAL)
        line(draw, [(x - 14, bottom - 4), (x + 13, bottom - 4)], CYAN, 2)
    else:
        draw.rounded_rectangle((x - r + 3, top + 4, x + r - 3, bottom - 3), 6, fill=SHADE, outline="#5b4966")
        line(draw, [(x - 11, top + 5), (x - 11, bottom - 6)], "#493e5b", 2)
        draw.ellipse((x - 14, bottom - 10, x + 14, bottom - 2), fill=METAL, outline=INK, width=2)
    for xx in (x - r + 2, x + r - 3):
        line(draw, [(xx, top + 7), (xx, bottom - 8)], CYAN if filled else "#526785", 1)


def vat_housing(draw, x, top, bottom):
    for dx in (-20, 20):
        line(draw, [(x + dx, top + 5), (x + dx, bottom - 1)], INK, 5)
        line(draw, [(x + dx, top + 5), (x + dx, bottom - 1)], METAL, 3)
        for yy in (top + 8, bottom - 17, bottom - 7):
            plate(draw, (x + dx - 3, yy, x + dx + 3, yy + 4), COPPER)
    coil(draw, x - 14, top - 21, -5)
    coil(draw, x + 14, top - 21, 5)
    dial(draw, x, top - 23, 8)
    draw.ellipse((x - 22, top - 16, x + 22, top + 9), fill=COPPER, outline=INK, width=2)
    draw.arc((x - 20, top - 14, x + 20, top + 6), 185, 350, fill=GOLD, width=2)
    plate(draw, (x - 22, top - 4, x + 22, top + 6), COPPER)
    draw.ellipse((x - 23, bottom - 10, x + 23, bottom + 8), fill=METAL, outline=INK, width=2)
    plate(draw, (x - 23, bottom - 3, x + 23, bottom + 10), COPPER)
    for dx in (-15, 11):
        draw.rectangle((x + dx, bottom + 1, x + dx + 5, bottom + 5), fill=BRASS, outline=SHADE)
        draw.point((x + dx + 2, bottom + 2), fill=GOLD)
    line(draw, [(x - 6, bottom + 5), (x + 6, bottom + 5)], DEEP, 2)


def vat(draw, x, top, bottom):
    vat_housing(draw, x, top, bottom)
    vat_glass(draw, x, top + 5, bottom - 1, True)


def monitor(draw, x, y, width=25, tall=17, picture="pulse"):
    plate(draw, (x, y, x + width, y + tall), METAL)
    draw.rectangle((x + 3, y + 3, x + width - 3, y + tall - 4), fill="#1f354d", outline=TEAL)
    if picture == "helix":
        helix(draw, x + width // 2, y + 5, tall - 10, 4, CYAN, TEAL)
    else:
        mid = y + tall // 2
        line(draw, [(x + 5, mid), (x + 8, mid), (x + 10, mid - 4), (x + 13, mid + 3),
                    (x + 15, mid - 3), (x + width - 5, mid)], CYAN)
    draw.point((x + width - 4, y + tall - 2), fill=GOLD)


def console(draw, x, y, wide=20, tall=24):
    draw.polygon([(x, y + 9), (x + wide, y + 8), (x + wide, y + tall), (x + 4, y + tall + 2),
                  (x, y + tall)], fill=SHADE, outline=INK, width=2)
    monitor(draw, x, y, wide, 13)
    for xx in range(x + 4, x + wide - 3, 4):
        draw.rectangle((xx, y + 15, xx + 2, y + 17), fill=BRASS)
    draw.rectangle((x + 6, y + tall - 3, x + wide - 4, y + tall - 1), fill=INK)


def teleport(draw):
    x = 341
    coil(draw, x - 33, 58, -9)
    coil(draw, x + 34, 57, 9)
    dial(draw, x, 53, 13)
    draw.polygon([(x - 47, 162), (x - 50, 176), (x - 42, 195), (x + 41, 195), (x + 52, 184),
                  (x + 50, 166), (x + 34, 156), (x - 34, 156)], fill=METAL, outline=INK, width=3)
    draw.ellipse((x - 49, 151, x + 49, 174), fill=COPPER, outline=INK, width=3)
    draw.ellipse((x - 39, 150, x + 39, 163), fill="#336079", outline=CYAN, width=2)
    for dx in (-36, 30):
        plate(draw, (x + dx - 6, 176, x + dx + 11, 190), SHADE, COPPER)
        for xx in range(x + dx - 5, x + dx + 8, 5):
            line(draw, [(xx, 187), (xx + 4, 181)], BRASS, 2)
    plate(draw, (x - 17, 173, x + 17, 194), COPPER)
    for yy in (179, 183, 187):
        line(draw, [(x - 10, yy), (x + 10, yy)], INK, 2)
    draw.rounded_rectangle((x - 26, 84, x + 27, 153), 7, fill="#233850", outline=INK, width=3)
    draw.rectangle((x - 20, 92, x + 20, 149), fill="#274862")
    for i, xx in enumerate((x - 22, x - 15, x + 8, x + 21)):
        line(draw, [(xx, 91 + i), (xx, 151)], ("#426c83", "#335870", "#335870", "#548b96")[i], 2)
    draw.polygon([(x - 22, 91), (x + 19, 91), (x - 4, 141), (x - 20, 148)], fill="#2c516b")
    draw.ellipse((x - 23, 148, x + 23, 157), fill="#356980", outline=CYAN)
    draw.ellipse((x - 17, 150, x + 16, 155), fill=TEAL)
    for dx in (-28, 28):
        plate(draw, (x + dx - 4, 84, x + dx + 4, 153), SHADE, METAL)
        draw.rectangle((x + dx - 1, 100, x + dx + 1, 140), fill=TEAL)
        line(draw, [(x + dx, 101), (x + dx, 138)], CYAN)
        plate(draw, (x + dx - 5, 92, x + dx + 5, 98), COPPER)
        plate(draw, (x + dx - 5, 139, x + dx + 5, 146), COPPER)
    draw.ellipse((x - 40, 66, x + 40, 98), fill=METAL, outline=INK, width=3)
    draw.arc((x - 37, 69, x + 37, 94), 178, 359, fill=BRASS, width=3)
    plate(draw, (x - 39, 79, x + 39, 92), COPPER)
    plate(draw, (x - 14, 68, x + 14, 79), BRASS, GOLD)
    draw.ellipse((x - 25, 91, x + 25, 98), fill="#234057", outline=TEAL)
    line(draw, [(x - 15, 94), (x + 15, 94)], CYAN)


def teleport_door(draw):
    outer = [(260, 157), (261, 87), (267, 79), (277, 80), (296, 91),
             (307, 105), (307, 151), (303, 158), (266, 164)]
    inner = [(267, 155), (267, 90), (271, 86), (280, 90), (296, 100), (301, 108),
             (301, 151), (270, 158)]
    draw.polygon(outer, fill=COPPER, outline=INK, width=3)
    draw.polygon(inner, fill=(56, 119, 144, 240), outline=GOLD, width=2)
    draw.polygon([(270, 93), (276, 94), (274, 148), (270, 152)], fill="#4e939f")
    draw.polygon([(278, 104), (292, 104), (270, 141), (270, 128)], fill="#79bdc0")
    line(draw, [(298, 109), (297, 147), (274, 154)], CYAN)
    for yy in (105, 139):
        plate(draw, (258, yy, 267, yy + 8), METAL)


def bench(draw, right=False):
    if right:
        top = [(-5, 221), (57, 196), (148, 191), (163, 228), (65, 253)]
        bottom = [(1, 221), (66, 249), (161, 226), (161, 272), (5, 272)]
        left, origin = 327, 341
    else:
        top = [(-8, 195), (111, 184), (205, 211), (190, 242), (109, 266), (-8, 250)]
        bottom = [(-5, 236), (108, 251), (190, 231), (188, 274), (-8, 274)]
        left, origin = 0, 0
    def place(points):
        return [(x + left, y) for x, y in points]
    draw.polygon(place(bottom), fill="#452c3d", outline=INK, width=3)
    for x in (origin + 8, origin + 34, origin + 67, origin + 114, origin + 153):
        draw.polygon([(x, 229), (x + 12, 227), (x + 9, 269), (x, 269)], fill="#77505a", outline=INK, width=2)
        line(draw, [(x + 2, 237), (x + 2, 269)], COPPER)
    draw.polygon(place(top), fill="#875356", outline=INK, width=3)
    wood = Image.new("RGBA", SIZE)
    d = ImageDraw.Draw(wood)
    rng = Random(463 if right else 723)
    for _ in range(145):
        x, y = rng.randrange(left, min(left + 211, 480)), rng.randrange(185, 267)
        line(d, [(x, y), (x + rng.randrange(2, 10), y + (0 if right else -1))],
             rng.choice(("#a06a5d", "#925b56", "#754653", "#9b6158")))
    mask = Image.new("L", SIZE)
    ImageDraw.Draw(mask).polygon(place(top), fill=255)
    wood.putalpha(Image.fromarray(np.minimum(np.asarray(wood.getchannel("A")), np.asarray(mask))))
    # The grain is drawn as short strokes, then clipped to the timber silhouette.
    for y in range(187, 266):
        for x in range(left, min(left + 211, 480)):
            pixel = wood.getpixel((x, y))
            if pixel[3]: draw.point((x, y), fill=pixel)
    line(draw, place(top)[1:-1], BRASS, 2)
    if right:
        line(draw, [(329, 221), (392, 250), (479, 231)], "#ba7b63", 3)
        line(draw, [(337, 229), (392, 254), (479, 236)], INK, 3)
    else:
        line(draw, [(0, 247), (106, 261), (188, 238), (204, 216)], "#c9866b", 3)
        line(draw, [(0, 252), (107, 266), (190, 243)], INK, 3)


def cloth(draw, x, y, side):
    points = [(x, y), (x + 20, y - 5), (x + 29, y), (x + 27, y + 11),
              (x + 28, y + 29), (x + 20, y + 45), (x + 14, y + 42),
              (x + 7, y + 49), (x + 2, y + 41), (x + 3, y + 19)]
    draw.polygon(points, fill="#be9278" if side else "#9b7480", outline=INK, width=2)
    for dx, color in [(5, "#f2bd96"), (9, "#8d6570"), (14, "#e4ac87"), (20, "#a06f72"), (24, "#d19c83")]:
        line(draw, [(x + dx, y), (x + dx - 2, y + 17), (x + dx + 1, y + 33), (x + dx - 2, y + 41)], color, 2)


def desk_lamp(draw):
    draw.ellipse((6, 189, 38, 201), fill=METAL, outline=INK, width=2)
    draw.ellipse((9, 188, 35, 195), fill=COPPER, outline=INK)
    for points in (
        [(21, 190), (12, 159), (21, 148), (43, 136)],
        [(27, 190), (18, 158), (26, 150), (46, 142)],
    ):
        line(draw, points, INK, 5)
        line(draw, points, COPPER, 2)
    for x, y in ((24, 187), (15, 159), (45, 140)):
        draw.ellipse((x - 4, y - 4, x + 4, y + 4), fill=METAL, outline=INK)
        draw.point((x, y), fill=GOLD)
    lampshade(draw, 49, 160, 32)


def flask(draw, x, y, wide=17, tall=23, tint=TEAL):
    neck = 3
    points = [(x - neck, y - tall), (x + neck, y - tall), (x + neck, y - 13),
              (x + wide // 2, y - 9), (x + wide // 2, y - 2), (x + wide // 2 - 3, y + 1),
              (x - wide // 2 + 3, y + 1), (x - wide // 2, y - 2), (x - wide // 2, y - 9),
              (x - neck, y - 13)]
    draw.polygon(points, fill=WATER, outline=INK, width=2)
    draw.ellipse((x - wide // 2 + 2, y - 8, x + wide // 2 - 2, y), fill=tint)
    line(draw, [(x - 2, y - tall + 3), (x - 2, y - 13), (x - wide // 2 + 2, y - 8), (x - wide // 2 + 2, y - 4)], CYAN)
    plate(draw, (x - 4, y - tall - 2, x + 4, y - tall + 2), METAL)
    draw.point((x + 1, y - 4), fill=MINT)


def rack(draw, x, y, count, step=9):
    width = step * count + 4
    plate(draw, (x, y - 4, x + width, y + 4), COPPER)
    for i in range(count):
        xx = x + step * i + 4
        top = y - 22 - (i % 2) * 2
        draw.rounded_rectangle((xx, top, xx + 6, y), 3, fill=WATER, outline=INK, width=2)
        line(draw, [(xx + 2, top + 6), (xx + 2, y - 2)], (TEAL, CYAN, MINT)[i % 3], 2)
        line(draw, [(xx + 1, top + 1), (xx + 5, top + 1)], GOLD, 2)
    plate(draw, (x, y - 14, x + width, y - 12), METAL)


def books(draw, x, y, width, count):
    for i in range(count):
        yy = y - 7 * i
        w = width - 4 * (i % 2)
        draw.polygon([(x, yy), (x + w - 8, yy - 4), (x + w, yy), (x + w - 2, yy + 5), (x + 2, yy + 7)],
                     fill=(METAL, COPPER, SHADE)[i % 3], outline=INK, width=2)
        line(draw, [(x + 5, yy + 4), (x + w - 3, yy + 1)], "#d0ab85")
        line(draw, [(x + 8, yy + 2), (x + w - 8, yy - 1)], BRASS)


def notebook(draw):
    left = [(45, 213), (56, 193), (84, 190), (109, 196), (115, 222), (85, 225), (61, 232)]
    right = [(109, 196), (127, 185), (146, 189), (159, 212), (133, 214), (115, 222)]
    for points in (left, right):
        draw.polygon([(x - 1, y + 3) for x, y in points], fill=METAL, outline=INK, width=2)
        draw.polygon(points, fill=IVORY, outline="#82555b", width=2)
    line(draw, [(109, 196), (115, 222)], "#a07163", 2)
    line(draw, [(51, 214), (61, 228), (86, 222), (114, 219), (135, 211), (154, 211)], "#bb8967")
    helix(draw, 76, 198, 20, 5, COPPER, METAL)
    for x, y in ((122, 198), (136, 194), (140, 205)):
        draw.ellipse((x - 4, y - 3, x + 4, y + 3), outline=COPPER)
        draw.point((x, y), fill=METAL)
    line(draw, [(92, 201), (103, 202)], "#9a6d65")
    line(draw, [(92, 207), (106, 206)], "#9a6d65")
    draw.polygon([(111, 214), (114, 214), (117, 224), (117, 229), (114, 226)], fill=RED)


def syringe_tray(draw):
    draw.polygon([(146, 226), (158, 212), (196, 211), (202, 216), (193, 230), (148, 231)],
                 fill=METAL, outline=INK, width=2)
    draw.polygon([(151, 225), (161, 215), (194, 214), (196, 216), (191, 227)], fill=SHADE, outline=BRASS)
    line(draw, [(154, 224), (168, 220), (188, 217)], INK, 4)
    line(draw, [(163, 222), (187, 218)], CYAN, 3)
    line(draw, [(162, 221), (184, 217)], GOLD)
    line(draw, [(188, 213), (191, 222)], COPPER, 2)
    line(draw, [(178, 216), (179, 222)], METAL)


def scissors(draw):
    for dx, dy in ((0, 0), (9, 4)):
        draw.ellipse((98 + dx, 248 + dy, 107 + dx, 255 + dy), outline=INK, width=3)
        draw.ellipse((98 + dx, 247 + dy, 106 + dx, 254 + dy), outline=BRASS)
    line(draw, [(106, 251), (117, 246), (142, 238)], INK, 4)
    line(draw, [(115, 252), (117, 246), (139, 234)], BRASS, 2)
    line(draw, [(106, 250), (118, 246), (142, 237)], IVORY)
    draw.point((118, 246), fill=GOLD)


def gearing(draw):
    for x, y, size in ((156, 246, 8), (175, 238, 7), (146, 252, 4)):
        for dx, dy in ((-size, 0), (size, 0), (0, -size), (0, size), (-size + 1, -size + 1), (size - 1, size - 1)):
            draw.rectangle((x + dx - 2, y + dy - 1, x + dx + 2, y + dy + 1), fill=BRASS, outline=INK)
        draw.ellipse((x - size, y - size, x + size, y + size), fill=COPPER, outline=INK, width=2)
        draw.arc((x - size + 2, y - size + 2, x + size - 1, y + size - 1), 164, 325, fill=GOLD)
        draw.ellipse((x - 2, y - 2, x + 2, y + 2), fill=DEEP, outline=METAL)


def portrait(draw):
    draw.polygon([(381, 170), (431, 172), (428, 219), (375, 217)], fill=COPPER, outline=INK, width=3)
    draw.polygon([(384, 173), (427, 176), (424, 215), (380, 213)], fill="#4c3a4f", outline=GOLD, width=2)
    draw.polygon([(385, 179), (426, 180), (422, 212), (383, 210)], fill="#956e70")
    draw.ellipse((386, 181, 423, 204), fill="#ac8375")
    for x, y, hair, top in [(395, 192, "#c4a696", "#514157"), (412, 191, "#4e364e", "#9a4e5a")]:
        draw.ellipse((x - 7, y + 6, x + 8, y + 21), fill=top)
        draw.ellipse((x - 7, y - 7, x + 8, y + 7), fill=hair, outline=METAL)
        draw.ellipse((x - 4, y - 3, x + 5, y + 8), fill="#ddb08d", outline=COPPER)
        line(draw, [(x - 3, y + 1), (x + 5, y + 1)], SHADE)
        draw.point((x + 1, y + 5), fill=METAL)
    for x, y in ((384, 173), (427, 175), (423, 214), (380, 212)):
        draw.point((x, y), fill=IVORY)


def cloche(draw):
    glass = [(438, 205), (438, 168), (440, 160), (445, 154), (453, 151), (461, 153),
             (466, 157), (471, 168), (471, 205)]
    draw.polygon(glass, fill=(136, 107, 119, 161), outline=INK, width=2)
    line(draw, [(440, 199), (440, 169), (444, 159), (450, 155), (456, 154), (464, 158)], BRASS, 2)
    line(draw, [(443, 170), (443, 195)], "#d7a28d", 2)
    draw.ellipse((434, 201, 475, 214), fill=METAL, outline=INK, width=2)
    draw.ellipse((435, 199, 474, 209), fill=COPPER, outline=BRASS)
    line(draw, [(442, 205), (466, 205)], "#593950")


def bloom(draw, x, y, s=1):
    draw.polygon([(x - 6 * s, y), (x - 4 * s, y - 4 * s), (x - s, y - 5 * s), (x + 3 * s, y - 4 * s),
                  (x + 6 * s, y - s), (x + 4 * s, y + 3 * s), (x, y + 5 * s), (x - 4 * s, y + 3 * s)],
                 fill=RED, outline=INK)
    line(draw, [(x - 4 * s, y - s), (x - s, y - 3 * s), (x + 3 * s, y - 2 * s), (x + 1 * s, y + s),
                (x - s, y), (x, y - s)], "#eb806e", max(1, s))
    line(draw, [(x - 2 * s, y + 3 * s), (x + 2 * s, y + 2 * s), (x + 5 * s, y - s)], "#732e51")


def standing_rose(draw):
    line(draw, [(455, 201), (452, 190), (454, 180), (452, 172)], INK, 3)
    line(draw, [(455, 201), (452, 190), (454, 180), (452, 172)], "#608b80")
    draw.polygon([(452, 189), (447, 181), (443, 182), (447, 187)], fill="#508371", outline=INK)
    draw.polygon([(453, 194), (460, 186), (465, 188), (461, 193)], fill="#5a917b", outline=INK)
    bloom(draw, 453, 170, 1)


def fallen_rose(draw):
    line(draw, [(376, 225), (388, 227), (406, 224)], INK, 3)
    line(draw, [(376, 225), (388, 227), (406, 224)], "#577b71")
    draw.polygon([(392, 225), (395, 220), (403, 220), (400, 224)], fill="#537e73", outline=INK)
    bloom(draw, 375, 224)


def main():
    ART.mkdir(parents=True, exist_ok=True)
    stage = Stage()
    p = stage.piece
    tile = slate_tile()
    tile.save(ART / "slate_tile.png")
    p("Surfaces", "stonework", 210, stonework)
    p("Surfaces", "wet_floor", 0, floor_image(tile), "floor")
    p("Surfaces", "floor_finish", 0, reflections, "floor")
    p("Surfaces", "dna_floor_medallion", 0, medallion, "floor")

    layer = "Architecture"
    p(layer, "window_sky", 177, stained_sky, "window")
    p(layer, "window_view", 180, distant_towers)
    p(layer, "gothic_window", 190, window_frame)
    p(layer, "balcony", 239, lambda d: rail(d, 209, 349, 67, 14))
    p(layer, "bookshelves", 228, bookcase)
    p(layer, "copper_pipe_left", 257, lambda d: pipe(d, [(147, -9), (147, 18), (151, 29), (168, 32), (174, 40), (174, 116), (167, 126), (153, 128), (150, 134), (150, 158)]))
    p(layer, "copper_pipe_right", 252, lambda d: pipe(d, [(403, -5), (403, 14), (413, 22), (434, 23), (446, 31), (446, 66), (433, 78), (416, 83), (411, 94), (411, 143)], 11))
    p(layer, "coolant_pipe_right", 277, lambda d: pipe(d, [(467, 40), (467, 76), (457, 83), (443, 86), (440, 100), (440, 150)], 7, TEAL))
    p(layer, "sconce_left", 197, lambda d: sconce(d, 184, 32))
    p(layer, "sconce_right", 192, lambda d: sconce(d, 381, 37))
    p(layer, "sconce_corner", 196, lambda d: sconce(d, 467, 22))
    p(layer, "dna_banner_left", 231, lambda d: banner(d, 205, 50))
    p(layer, "dna_banner_right", 229, lambda d: banner(d, 473, 47))
    p(layer, "gallery_rail", 258, lambda d: rail(d, -3, 151, 53, 1))
    p(layer, "ladder", 343, ladder)
    p(layer, "research_board", 321, noticeboard)
    p(layer, "research_silhouettes", 320, lambda d: parchment(d, 9, 104, 29, 33, "figures"))
    p(layer, "research_dna_chart", 320, lambda d: parchment(d, 38, 96, 24, 51, "helix"))
    p(layer, "research_anatomy_sketch", 320, lambda d: parchment(d, 66, 98, 27, 43, "profile"))
    p(layer, "hanging_lamp", 301, hanging_lamp)

    layer = "Equipment"
    p(layer, "clone_vat_left", 334, lambda d: vat(d, 128, 99, 160))
    p(layer, "return_vat_housing", 320, lambda d: vat_housing(d, 189, 99, 155))
    p(layer, "return_vat_glass", 320, lambda d: vat_glass(d, 189, 103, 149, True), "vat",
      alternate=lambda d: vat_glass(d, 189, 103, 149, False))
    p(layer, "clone_vat_middle", 308, lambda d: vat(d, 236, 106, 152))
    p(layer, "clone_vat_right", 338, lambda d: vat(d, 435, 99, 157))
    p(layer, "remote_anatomy_monitor", 310, lambda d: monitor(d, 455, 75, 29, 28, "helix"))
    p(layer, "right_vat_console", 334, lambda d: console(d, 448, 132, 29, 30))
    p(layer, "rear_scanner", 317, lambda d: console(d, 248, 136, 21, 17))
    p(layer, "vat_console_middle", 336, lambda d: console(d, 211, 139, 19, 21))
    p(layer, "vat_console_left", 350, lambda d: console(d, 151, 130, 24, 31))
    p(layer, "left_floor_cable", 347, lambda d: pipe(d, [(160, 161), (162, 168), (168, 172), (185, 173), (192, 168), (197, 164)], 4))
    p(layer, "teleport_cable", 369, lambda d: pipe(d, [(293, 162), (275, 165), (267, 175), (256, 176), (244, 176), (238, 179), (246, 184), (269, 184), (281, 181), (292, 176)], 5))
    p(layer, "teleport_chamber", 386, teleport, "tube")
    p(layer, "teleport_door", 366, teleport_door)
    p(layer, "teleport_controls", 383, lambda d: console(d, 371, 133, 26, 37))

    layer = "Foreground"
    p(layer, "bench_left_pipe", 519, lambda d: pipe(d, [(186, 247), (193, 235), (202, 234), (213, 241), (215, 252), (212, 275)], 8))
    p(layer, "bench_right_pipe", 522, lambda d: pipe(d, [(272, 275), (279, 266), (287, 260), (301, 259), (306, 248), (314, 241), (335, 243)], 8))
    p(layer, "workbench_left", 492, bench)
    p(layer, "workbench_right", 507, lambda d: bench(d, True))
    p(layer, "bench_left_cloth", 511, lambda d: cloth(d, 57, 231, False))
    p(layer, "bench_right_cloth", 510, lambda d: cloth(d, 322, 223, True))
    p(layer, "bench_right_strap", 520, lambda d: pipe(d, [(467, 234), (460, 241), (451, 263), (443, 274)], 5, METAL))
    p(layer, "desk_lamp", 449, desk_lamp)
    p(layer, "glass_flask_left", 445, lambda d: flask(d, 3, 204, 17, 26, "#63798e"))
    p(layer, "amber_bottle", 437, lambda d: flask(d, 36, 197, 12, 22, "#9f705b"))
    p(layer, "round_flask", 445, lambda d: flask(d, 48, 198, 21, 25))
    p(layer, "rear_tube_rack", 443, lambda d: rack(d, 59, 191, 3))
    p(layer, "rear_books", 440, lambda d: books(d, 91, 185, 35, 3))
    p(layer, "book_stack", 462, lambda d: books(d, 134, 208, 35, 3))
    p(layer, "open_notebook", 480, notebook)
    p(layer, "front_tube_rack", 508, lambda d: rack(d, 5, 240, 4))
    p(layer, "syringe_tray", 478, syringe_tray)
    p(layer, "scissors_and_forceps", 509, scissors)
    p(layer, "gears_and_fittings", 520, gearing)
    p(layer, "bench_slips", 518, lambda d: parchment(d, 41, 242, 17, 13, "figures"))
    p(layer, "photo_bottle", 455, lambda d: flask(d, 366, 215, 21, 29))
    p(layer, "keepsake_vial", 454, lambda d: flask(d, 379, 215, 9, 19, "#966e79"))
    p(layer, "framed_portrait", 464, portrait)
    p(layer, "rose_cloche", 459, cloche)
    p(layer, "standing_rose", 459, standing_rose)
    p(layer, "table_candle", 485, lambda d: candle(d, 433, 223))
    p(layer, "fallen_rose", 483, fallen_rose)
    p(layer, "right_book_stack", 497, lambda d: books(d, 458, 231, 29, 3))
    stage.save()


if __name__ == "__main__":
    main()
