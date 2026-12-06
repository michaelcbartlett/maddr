"""Separate the original gothic lab painting into an editable Godot stage."""

from pathlib import Path
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "godot/art/lab"
PARTS = ART / "scenery"
SCENE = ROOT / "godot/ui/lab_scenery.tscn"
REFERENCE = "gothic-lab-scientist-v1"
EMPTY = "gothic-lab-empty-v1"
SIZE = (1672, 941)
PADDING = 14

# Back-to-front within each layer. Points trace the native pixels of the
# reference. Depth is the object's resting distance in the 540 px stage.
# Overlapping shapes reserve the hidden portion of an object for rebuilding.
PIECES = [
    ("Architecture", "gothic_window", 183, "window",
     "751,254 749,97 760,72 797,28 847,0 1152,0 1178,27 1204,73 1200,251"),
    ("Architecture", "balcony", 239, "",
     "740,253 759,215 803,193 856,182 920,177 979,180 1030,192 1092,223 1120,250 1074,304 1019,289 957,276 905,266 843,267 780,282 745,291"),
    ("Architecture", "bookshelves", 209, "",
     "0,0 479,0 505,43 497,177 475,191 0,135"),
    ("Architecture", "copper_pipe_left", 255, "",
     "504,0 581,0 580,60 567,93 536,109 527,127 545,129 572,127 599,143 613,166 614,218 611,246 597,262 561,280 550,292 552,454 524,454 519,302 526,275 545,252 575,235 580,216 580,180 573,161 547,155 495,159 490,129 501,103 523,77 527,45 513,27"),
    ("Architecture", "copper_pipe_right", 241, "",
     "1392,0 1435,0 1436,40 1452,51 1502,63 1532,79 1549,103 1556,133 1555,196 1588,211 1608,237 1612,271 1590,311 1562,340 1533,322 1565,279 1571,250 1560,240 1521,236 1500,222 1495,195 1495,131 1485,115 1449,104 1421,92 1400,71 1390,40"),
    ("Architecture", "coolant_pipe_right", 257, "",
     "1514,106 1526,137 1484,155 1454,164 1448,197 1442,232 1420,249 1377,267 1368,293 1370,549 1343,549 1338,285 1345,259 1361,239 1397,227 1414,210 1424,161 1443,138 1476,126"),
    ("Architecture", "sconce_left", 190, "",
     "610,86 621,74 625,59 637,69 642,86 650,82 656,76 664,90 662,109 647,114 645,136 633,145 621,135 620,114 610,104"),
    ("Architecture", "sconce_right", 186, "",
     "1290,88 1300,72 1308,76 1314,54 1325,71 1328,89 1338,71 1346,83 1346,112 1329,120 1327,141 1315,145 1304,131 1304,117 1291,106"),
    ("Architecture", "sconce_corner", 190, "",
     "1594,40 1604,15 1615,24 1626,3 1637,18 1639,36 1649,14 1663,4 1669,29 1671,57 1656,72 1653,92 1641,94 1632,79 1628,59 1610,68 1598,60"),
    ("Architecture", "dna_banner_left", 231, "",
     "683,116 756,116 755,124 747,124 750,218 738,238 729,228 721,247 708,230 700,232 695,203 695,126 683,125"),
    ("Architecture", "dna_banner_right", 229, "",
     "1607,110 1671,92 1671,189 1662,208 1652,213 1644,232 1634,215 1626,215 1614,195 1614,118"),
    ("Architecture", "gallery_rail", 258, "",
     "0,47 104,73 222,101 342,129 508,168 683,202 688,217 604,207 591,243 503,228 366,199 214,168 102,133 0,105"),
    ("Architecture", "ladder", 348, "", ""),  # Rails and rungs are traced separately.
    ("Architecture", "research_board", 320, "",
     "0,208 55,216 93,236 345,298 359,320 365,575 347,599 0,622"),
    ("Architecture", "research_silhouettes", 320, "",
     "35,351 81,354 83,363 120,362 120,368 151,368 154,446 130,449 123,442 87,445 85,452 27,442 28,396 34,397"),
    ("Architecture", "research_dna_chart", 320, "",
     "151,326 222,324 230,388 226,439 234,490 232,514 195,524 139,513 140,488 150,461 145,407"),
    ("Architecture", "research_anatomy_sketch", 320, "",
     "227,310 260,313 284,317 289,312 329,322 327,348 333,359 334,407 353,417 340,455 322,450 314,511 274,520 241,515 233,478 233,432 221,397"),
    ("Architecture", "hanging_lamp", 300, "",
     "28,180 45,163 78,159 87,131 106,115 130,116 150,134 159,162 172,180 176,193 198,207 215,227 218,242 202,251 156,257 120,251 109,244 108,224 124,202 144,191 143,162 134,140 120,130 104,135 93,157 91,222 71,222 71,173 49,177 49,195 29,195"),
    ("Equipment", "clone_vat_left", 334, "",
     "375,318 384,297 402,284 391,272 375,247 382,234 396,238 415,276 430,270 421,252 426,235 440,225 460,224 475,235 482,254 477,272 490,280 503,254 517,243 524,251 516,267 507,289 530,309 541,346 540,518 557,545 557,574 538,591 415,593 397,578 393,544 391,350 375,341"),
    ("Equipment", "return_vat_housing", 320, "",
     "568,326 588,310 607,302 593,283 591,264 602,259 614,274 628,293 639,292 632,279 633,264 645,250 666,249 680,258 684,276 677,290 688,298 699,270 711,266 718,274 710,289 701,306 718,314 730,329 736,346 734,516 746,540 738,567 617,575 598,559 584,529 578,365 568,355"),
    ("Equipment", "return_vat_glass", 320, "vat",
     "569,347 590,341 610,353 619,349 702,348 721,340 734,344 743,365 751,491 736,510 720,519 610,522 588,512 565,485 559,379"),
    ("Equipment", "clone_vat_middle", 308, "",
     "749,344 767,324 777,321 772,310 758,300 758,290 770,290 788,314 798,313 791,297 799,283 810,278 826,283 834,295 831,311 837,318 848,301 858,293 865,297 856,313 853,325 871,341 879,363 878,511 889,524 885,554 764,563 750,550 750,502"),
    ("Equipment", "clone_vat_right", 340, "",
     "1417,333 1432,307 1458,296 1450,282 1440,263 1444,251 1456,249 1472,281 1485,278 1481,263 1486,246 1497,234 1517,228 1532,235 1544,249 1544,265 1537,279 1544,288 1557,259 1570,244 1580,251 1578,264 1567,282 1562,301 1580,317 1591,348 1587,525 1599,545 1592,569 1554,588 1434,582 1418,564 1416,536"),
    ("Equipment", "remote_anatomy_monitor", 309, "",
     "1585,274 1671,255 1671,371 1597,387 1585,371"),
    ("Equipment", "right_vat_console", 337, "",
     "1515,496 1539,481 1558,440 1596,434 1606,410 1615,390 1671,382 1671,549 1640,574 1514,574"),
    ("Equipment", "rear_scanner", 317, "",
     "874,416 885,406 905,404 917,411 919,530 889,547 878,542 878,496 866,490 868,470 876,463"),
    ("Equipment", "vat_console_middle", 335, "",
     "716,452 736,449 759,462 774,481 780,501 775,549 750,561 732,555 727,512 715,497 709,469"),
    ("Equipment", "vat_console_left", 350, "",
     "535,449 578,447 594,460 604,480 619,498 619,558 603,577 550,570 542,551 543,509 533,481"),
    ("Equipment", "left_floor_cable", 347, "",
     "551,546 572,554 586,569 616,577 643,576 656,585 656,596 643,603 595,601 569,592 547,575"),
    ("Equipment", "teleport_cable", 369, "",
     "828,618 848,607 890,606 916,601 930,581 956,571 982,578 965,601 949,621 932,638 884,646 838,637 826,630"),
    ("Equipment", "teleport_chamber", 386, "tube",
     "1021,289 1040,265 1064,250 1053,235 1041,220 1041,205 1048,194 1032,181 1038,166 1052,155 1068,160 1077,175 1074,187 1085,198 1091,216 1112,231 1126,216 1115,193 1110,176 1118,154 1137,136 1160,130 1181,131 1205,143 1219,163 1220,186 1210,204 1200,214 1217,229 1233,227 1241,208 1238,190 1252,181 1263,169 1265,153 1278,141 1291,140 1305,153 1307,166 1299,178 1285,181 1281,201 1272,228 1257,247 1282,241 1316,247 1340,263 1353,298 1340,324 1352,348 1348,607 1338,655 1287,689 1018,690 983,668 969,639 975,602 1005,579 1021,544"),
    ("Equipment", "teleport_door", 366, "",
     "913,317 923,286 943,272 962,268 996,274 1024,287 1047,303 1064,325 1079,357 1078,540 1067,563 1040,573 960,585 926,582 907,570 902,547 908,371"),
    ("Equipment", "teleport_controls", 383, "",
     "1266,465 1280,458 1348,459 1355,485 1371,480 1376,440 1373,420 1383,405 1399,406 1410,419 1403,430 1396,480 1411,489 1414,532 1406,579 1387,590 1377,637 1336,646 1327,583 1268,578 1260,558"),
    ("Foreground", "bench_left_pipe", 519, "",
     "701,812 725,817 751,833 774,851 788,887 778,924 777,940 725,940 734,906 739,879 727,872 709,874"),
    ("Foreground", "bench_right_pipe", 522, "",
     "948,916 969,887 1008,870 1010,852 1021,831 1038,819 1067,813 1100,815 1128,831 1124,864 1067,856 1056,874 1050,940 1007,940 1009,905 985,916 976,940 947,940"),
    ("Foreground", "workbench_left", 492, "",
     "0,698 155,655 410,684 502,723 699,772 729,790 732,818 704,863 657,940 0,940"),
    ("Foreground", "workbench_right", 507, "",
     "1048,851 1090,830 1124,805 1127,773 1166,747 1228,741 1268,722 1356,712 1671,711 1671,940 1036,940"),
    ("Foreground", "bench_left_cloth", 511, "",
     "212,818 261,805 355,804 401,834 441,850 426,875 391,894 362,940 239,940 268,913 275,895 244,879 183,871 188,849"),
    ("Foreground", "bench_right_cloth", 510, "",
     "1119,916 1137,850 1138,781 1157,757 1190,745 1242,744 1266,757 1237,773 1209,797 1215,868 1239,892 1228,923 1204,940 1190,940 1179,913 1152,922"),
    ("Foreground", "bench_right_strap", 520, "",
     "1638,818 1671,823 1671,852 1653,846 1632,858 1604,915 1584,940 1548,940 1573,904 1605,849"),
    ("Foreground", "desk_lamp", 450, "",
     "18,577 8,563 10,547 30,533 33,516 52,497 99,480 107,466 128,461 143,474 146,486 164,493 169,505 198,522 221,545 235,565 230,581 194,605 150,621 113,623 105,614 108,579 120,549 139,530 133,521 112,522 58,554 51,567 68,632 79,646 96,651 104,674 97,696 113,704 139,714 149,731 138,746 124,753 44,759 25,746 24,725 40,707 56,699 54,686 46,672 49,650 33,617"),
    ("Foreground", "glass_flask_left", 445, "",
     "1,595 29,594 34,603 31,618 27,623 26,647 47,659 54,674 50,727 39,738 0,737"),
    ("Foreground", "amber_bottle", 437, "",
     "94,575 122,574 124,581 121,592 117,594 117,617 128,628 132,675 105,694 82,681 82,634 97,617 97,595 93,588"),
    ("Foreground", "round_flask", 445, "",
     "129,574 160,574 166,582 161,594 157,595 157,616 177,627 184,646 182,684 167,704 126,704 110,693 108,651 114,634 132,616 133,594 127,588"),
    ("Foreground", "rear_tube_rack", 443, "",
     "183,613 193,608 197,594 218,593 220,605 225,608 229,593 247,593 251,606 257,607 258,593 279,594 287,615 289,675 300,683 285,697 181,705 177,688 188,679"),
    ("Foreground", "rear_books", 440, "",
     "278,629 297,625 298,604 304,597 343,599 350,607 348,625 405,627 417,633 455,637 467,647 464,660 437,667 455,675 464,684 456,696 395,702 300,697 280,686"),
    ("Foreground", "book_stack", 462, "",
     "429,686 471,669 520,670 562,665 581,678 574,687 565,689 564,705 582,720 578,735 593,743 588,762 542,780 464,780 443,762 434,726"),
    ("Foreground", "open_notebook", 480, "",
     "117,721 145,702 194,691 239,679 290,684 341,669 392,670 414,680 447,722 487,764 501,797 480,811 416,815 377,822 351,820 320,836 312,821 255,835 198,851 181,844 149,806"),
    ("Foreground", "front_tube_rack", 508, "",
     "0,755 18,748 47,753 59,767 78,766 91,772 108,763 133,771 143,785 154,802 153,855 175,871 174,889 131,908 23,897 0,880"),
    ("Foreground", "syringe_tray", 478, "",
     "494,784 516,764 551,748 671,748 707,753 713,769 702,799 685,819 630,830 534,826 497,817"),
    ("Foreground", "scissors_and_forceps", 509, "",
     "340,900 353,886 377,871 422,848 501,818 518,815 526,821 524,831 509,841 524,844 524,856 487,878 442,895 417,923 397,929 384,917 378,904 353,920 343,916"),
    ("Foreground", "gears_and_fittings", 520, "",
     "454,912 470,896 492,894 509,872 534,863 546,847 571,839 590,839 617,851 635,868 633,890 617,902 594,910 564,928 514,933 490,921 465,935 455,929"),
    ("Foreground", "bench_slips", 518, "",
     "149,896 184,868 217,864 250,866 277,875 296,870 305,881 291,896 257,909 208,923 177,912"),
    ("Foreground", "photo_bottle", 455, "",
     "1275,631 1294,632 1300,640 1297,649 1292,661 1292,698 1317,717 1323,738 1319,750 1304,757 1268,753 1262,740 1265,699 1275,682 1278,657 1273,652"),
    ("Foreground", "keepsake_vial", 454, "",
     "1320,663 1348,665 1352,674 1347,682 1346,736 1336,752 1320,744"),
    ("Foreground", "framed_portrait", 464, "",
     "1333,621 1351,602 1381,601 1408,592 1450,596 1485,604 1518,604 1531,617 1528,648 1506,763 1491,780 1436,770 1386,763 1340,755 1324,743"),
    ("Foreground", "rose_cloche", 459, "",
     "1537,623 1540,598 1555,571 1575,554 1597,546 1617,551 1635,562 1650,580 1662,611 1661,692 1670,711 1667,733 1643,752 1572,753 1541,738 1529,720 1528,703 1535,688"),
    ("Foreground", "standing_rose", 459, "",
     "1568,613 1573,601 1584,595 1595,590 1614,587 1629,596 1640,611 1630,627 1616,637 1608,640 1606,650 1618,651 1637,663 1634,674 1625,679 1609,673 1605,680 1610,694 1629,703 1623,713 1591,716 1581,711 1585,703 1593,697 1594,668 1586,670 1570,675 1563,668 1574,652 1587,647 1594,649 1590,639 1580,634 1577,623"),
    ("Foreground", "table_candle", 485, "",
     "1531,716 1531,702 1544,689 1554,697 1555,716 1564,723 1562,746 1579,751 1581,761 1570,768 1565,779 1586,787 1591,800 1578,808 1528,805 1515,798 1517,787 1534,780 1532,768 1523,763 1524,751 1534,742"),
    ("Foreground", "fallen_rose", 483, "",
     "1294,772 1308,757 1327,752 1348,760 1366,761 1382,749 1400,756 1398,771 1412,773 1420,781 1448,787 1447,800 1429,803 1413,799 1387,807 1366,801 1344,798 1323,808 1308,801 1297,791"),
    ("Foreground", "right_book_stack", 497, "",
     "1591,754 1614,749 1644,754 1671,754 1671,820 1616,827 1594,818 1587,808 1593,793 1614,787 1614,777 1594,772"),
]

FLOOR_EDGE = "0,606 337,593 526,567 752,550 918,543 1212,550 1460,567 1671,581 1671,940 0,940"
MEDALLION = "573,676 611,656 670,641 734,635 792,634 853,642 901,656 926,676 933,696 920,713 893,729 851,742 787,751 724,751 664,742 614,729 583,713 568,695"


def mask(outline):
    result = Image.new("L", SIZE)
    points = [tuple(map(int, point.split(","))) for point in outline.split()]
    ImageDraw.Draw(result).polygon(points, fill=255)
    return result


def make_tile():
    """Pitted blue slate, with seams at the edges of the repeating cell."""
    rng = random.Random(277)
    tile = Image.new("RGB", (32, 32), "#35415c")
    draw = ImageDraw.Draw(tile)
    for _ in range(92):
        x, y = rng.randrange(1, 31), rng.randrange(1, 31)
        draw.line((x, y, min(30, x + rng.randrange(1, 5)), y),
                  fill=rng.choice(("#39465f", "#3f4b67", "#303b54", "#434661")))
    draw.line((0, 0, 31, 0, 31, 31), fill="#1b2338")
    draw.line((1, 1, 30, 1), fill="#586078")
    return tile.resize((96, 96), Image.Resampling.NEAREST)


def floor_underlay(tile):
    # A plane with two vanishing points follows the diagonal seams in the painting.
    projection = np.array(((2060 * .12, -420 * .10, 835),
                           (520 * .12, 525 * .10, 845),
                           (.12, .10, 1)))
    inverse = np.linalg.inv(projection)
    y, x = np.ogrid[:SIZE[1], :SIZE[0]]
    divisor = inverse[2, 0] * x + inverse[2, 1] * y + inverse[2, 2]
    coords = []
    for row in inverse[:2]:
        coord = (row[0] * x + row[1] * y + row[2]) / np.maximum(divisor, .03)
        coords.append(np.floor(coord * tile.width).astype(int) % tile.width)
    pixels = np.asarray(tile)[coords[1], coords[0]].astype(float)
    # Cyan and amber pools continue beneath the props that hid the original floor.
    for cx, cy, color in [(545, 660, (19, 10, 5)), (810, 740, (0, 22, 35)), (1165, 740, (20, 9, 0))]:
        falloff = np.exp(-((x - cx) / 125) ** 2 - ((y - cy) / 170) ** 2)
        pixels += np.round(falloff[..., None] * color / 3) * 3
    return Image.fromarray(np.uint8(np.clip(pixels, 0, 255)))


def wall_underlay():
    wall = Image.new("RGB", SIZE, "#302d44")
    draw = ImageDraw.Draw(wall)
    rng = random.Random(427)
    for row, y in enumerate(range(-4, SIZE[1], 33)):
        for x in range(-41 * (row % 2), SIZE[0], 82):
            draw.rectangle((x, y, x + 79, y + 30),
                           fill=rng.choice(("#322d43", "#382f45", "#353147", "#2d2d42", "#393348")))
            draw.line((x + 2, y + 2, x + 75, y + 2), fill="#41364c", width=2)
    return wall


def bench_underlay():
    bench = Image.new("RGB", SIZE, "#5d3d48")
    draw = ImageDraw.Draw(bench)
    rng = random.Random(152)
    for y in range(570, SIZE[1], 22):
        draw.line((0, y, SIZE[0], y + 90), fill="#302334", width=3)
        draw.line((0, y + 4, SIZE[0], y + 94), fill="#906052", width=2)
    for _ in range(3000):
        x, y = rng.randrange(SIZE[0]), rng.randrange(600, SIZE[1])
        draw.line((x, y, x + rng.randrange(2, 15), y), fill=rng.choice(("#684349", "#764d4d", "#563745")), width=2)
    return bench


def trace_ladder():
    cutout = Image.new("L", SIZE)
    art = Image.new("RGB", SIZE, "#4c303b")
    mask_draw = ImageDraw.Draw(cutout)
    art_draw = ImageDraw.Draw(art)
    for y in range(144, 598, 32):
        x = round(275 + (y - 120) * .224)
        shape = [(x, y), (x + 38, y - 3), (x + 41, y + 9), (x + 3, y + 12)]
        mask_draw.polygon(shape, fill=255)
        art_draw.polygon(shape, fill="#43303c")
        art_draw.line((x + 2, y + 3, x + 38, y), fill="#a16053", width=3)
    for points in [
        [(262, 101), (277, 109), (392, 603), (377, 606)],
        [(290, 105), (307, 115), (428, 601), (412, 603)],
    ]:
        mask_draw.polygon(points, fill=255)
        art_draw.polygon(points, fill="#5a3b43")
        art_draw.line((points[1], points[2]), fill="#a76959", width=4)
    return cutout, art


def cloche_underlay(source):
    # The uninterrupted glass beside the rose is the source for the inset.
    glass = source.copy()
    for y in range(582, 700):
        for x in range(1555, 1645):
            sample = 1551 + (x - 1555) % 11
            glass.putpixel((x, y), source.getpixel((sample, y)))
    glass.paste(source.crop((1566, 699, 1582, 719)).resize((54, 20), Image.Resampling.NEAREST), (1582, 699))
    return glass


def save_sprite(name, rgb, alpha, bounds=None):
    if bounds is None:
        left, top, right, bottom = alpha.getbbox()
        bounds = (max(0, left - PADDING), max(0, top - PADDING),
                  min(SIZE[0], right + PADDING), min(SIZE[1], bottom + PADDING))
    result = rgb.crop(bounds).convert("RGBA")
    result.putalpha(alpha.crop(bounds))
    result.save(PARTS / (name + ".png"), optimize=True)
    return bounds


def scene_text(sprites):
    width_scale = 960 / SIZE[0]
    height_scale = 540 / SIZE[1]
    lines = ['[gd_scene format=3]', '']
    for index, (name, *_rest) in enumerate(sprites, start=1):
        lines.append(f'[ext_resource type="Texture2D" path="res://art/lab/scenery/{name}.png" id="{index}"]')
    lines += ['', '[node name="LabScenery" type="Node2D"]', '']
    previous = None
    for index, (name, layer, depth, role, bounds) in enumerate(sprites, start=1):
        if layer != previous:
            lines += [f'[node name="{layer}" type="Node2D" parent="."]', '']
            previous = layer
        x, y = bounds[:2]
        lines += [f'[node name="{name}" type="Sprite2D" parent="{layer}"]',
                  f'position = Vector2({x * width_scale:.6f}, {y * height_scale:.6f})',
                  f'scale = Vector2({width_scale:.8f}, {height_scale:.8f})',
                  f'texture = ExtResource("{index}")', 'centered = false',
                  f'metadata/depth = {float(depth)}']
        if role:
            lines.append(f'metadata/role = "{role}"')
        lines.append('')
    return '\n'.join(lines)


def main():
    PARTS.mkdir(exist_ok=True)
    reference = Image.open(ART / (REFERENCE + ".png")).convert("RGB")
    empty = Image.open(ART / (EMPTY + ".png")).convert("RGB")
    if reference.size != SIZE or empty.size != (1671, 941):
        raise ValueError("The authored tracing requires the original lab references")
    empty = empty.resize(SIZE, Image.Resampling.NEAREST)

    tile = make_tile()
    tile.save(PARTS / "slate_tile.png")
    floor = mask(FLOOR_EDGE)
    medallion = mask(MEDALLION)
    ladder_mask, ladder_underlay = trace_ladder()
    bench = bench_underlay()
    hidden_surfaces = {
        "workbench_left": bench,
        "workbench_right": bench,
        "ladder": ladder_underlay,
        "rose_cloche": cloche_underlay(reference),
        "research_board": Image.new("RGB", SIZE, "#674249"),
    }
    traces = [
        (layer, name, depth, role, ladder_mask if name == "ladder" else mask(outline))
        for layer, name, depth, role, outline in PIECES
    ]
    covered = Image.new("L", SIZE)
    sprites = []
    for layer, name, depth, role, shape in reversed(traces):
        hidden = ImageChops.multiply(shape, covered)
        rgb = reference
        if name in hidden_surfaces:
            rgb = Image.composite(hidden_surfaces[name], reference, hidden)
        else:
            # Occluded neighbouring props belong to their own sprites.
            shape = ImageChops.subtract(shape, covered)
        bounds = save_sprite(name, rgb, shape)
        if role == "vat":
            save_sprite("return_vat_empty", empty, shape, bounds)
        sprites.append((name, layer, depth, role, bounds))
        covered = ImageChops.lighter(covered, shape)
    sprites.reverse()

    medallion = ImageChops.subtract(medallion, covered)
    medallion_bounds = save_sprite("dna_floor_medallion", reference, medallion)
    floor_finish = ImageChops.subtract(floor, ImageChops.lighter(covered, medallion))
    floor_bounds = save_sprite("wet_floor", floor_underlay(tile), floor)
    finish_bounds = save_sprite("floor_finish", reference, floor_finish)
    wall_rgb = Image.composite(wall_underlay(), reference, ImageChops.lighter(covered, floor))
    wall_bounds = save_sprite("stonework", wall_rgb, Image.new("L", SIZE, 255))
    surfaces = [
        ("stonework", "Surfaces", 210, "", wall_bounds),
        ("wet_floor", "Surfaces", 0, "floor", floor_bounds),
        ("floor_finish", "Surfaces", 0, "floor", finish_bounds),
        ("dna_floor_medallion", "Surfaces", 0, "floor", medallion_bounds),
    ]
    SCENE.write_text(scene_text(surfaces + sprites), encoding="utf-8")
    print(f"Built {len(surfaces + sprites)} independently placed scenery sprites.")


if __name__ == "__main__":
    main()
