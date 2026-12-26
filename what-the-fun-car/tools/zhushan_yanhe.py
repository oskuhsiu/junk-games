from base64 import b64encode
from io import BytesIO
from math import ceil, cos, pi, sin, tau
from pathlib import Path
from random import Random

import shapely as geo
from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString, Polygon
from shapely.ops import substring

from zhushan_bridge import pitched_sheets
from zhushan_corridors import corner_mirror
from zhushan_facades import draw_front, tint
from zhushan_landmarks import Frame, plot
from zhushan_neighborhoods import corrugated_hall, disc, glazing, guardhouse, hatching, railing, rod, school_wing
from zhushan_yards import bounds, hatchback, plant, planter, scooter, suspended_line, tank, utility_pole


ANNEX = Polygon([(900, -523), (927, -547), (1211, -474), (1201, -248),
                 (1129, -244), (1051, -192), (1005, -193), (956, -289)])
SIDE_STREETS = [
    (343399580, "鹿山路56巷", 4.2, [(1169.79, -447.06), (1162.77, -414.32), (1161.77, -405.63),
                                (1160.37, -393.5), (1164.55, -348.66), (1168.41, -322.19),
                                (1169.61, -313.51), (1168.37, -307.88), (1161.95, -302.03),
                                (1141.61, -292.68), (1113.7, -280.32), (1105.94, -276.57), (1098.68, -272.28)]),
    (660067821, "鹿山路56巷7弄", 4.3, [(1161.77, -405.63), (1216.61, -389.97)]),
    (660067822, "鹿山路56巷63弄", 4.3, [(1161.95, -302.03), (1197.68, -304.21), (1218.71, -318.15)]),
    (660067818, "和育一巷26弄", 4.3, [(970.67, -271.94), (977.42, -253.45), (980.08, -249.44), (987.74, -242.23)]),
    (660067819, "", 3.7, [(984.74, -276.37), (962.62, -332.96), (971.92, -341.6),
                         (984.47, -341.49), (1012.05, -336), (1012.52, -326.39)]),
    (660067820, "", 3.7, [(1064.86, -270.5), (1064.35, -285.95), (1044.1, -322.98)]),
    (660067817, "", 3.7, [(1091.24, -266.1), (1092.52, -256.51), (1041.8, -202.65)]),
    (665770184, "", 3.7, [(995.91, -489.3), (995.17, -485.67), (994.86, -484.53), (994.14, -480.39)]),
    (665770185, "", 3.7, [(985.49, -477.11), (987.2, -478.84), (989.33, -480.02), (991.71, -480.55),
                         (994.14, -480.39), (996.54, -479.49), (998.56, -477.92), (1000.01, -475.82),
                         (1000.77, -473.39), (1000.78, -470.84), (999.89, -468.17), (998.18, -465.95),
                         (995.82, -464.38), (993.09, -463.69), (990.28, -463.91), (987.69, -465.04),
                         (985.62, -466.95), (984.3, -469.42), (983.86, -472.2), (984.35, -474.96), (985.49, -477.11)]),
    (665770187, "", 3.7, [(1000.78, -470.84), (1044.03, -459.18)]),
]


def signs(world):
    board = Image.new("RGB", (576, 256), "#116452")
    draw = ImageDraw.Draw(board)
    font = ImageFont.truetype(str(Path(__file__).parents[1] / "assets/type/NotoSansTC-Variable.ttf"), 42)
    font.set_variation_by_axes([790])
    draw.rectangle((0, 64, 575, 127), fill="#eddabc")
    draw.text((288, 93), "延 和 國 中", font=font, fill="#633a2a", anchor="mm")
    draw.rectangle((0, 0, 575, 63), fill="#2f302e")
    draw.text((288, 18), "南 投 縣 立 延 和 國 民 中 學", font=font, fill="#f6ce77", anchor="mm")
    draw.text((288, 51), "Y A N   H E   J U N I O R   H I G H   S C H O O L", font=font.font_variant(size=14),
              fill="#d8c18c", anchor="mm")
    font = font.font_variant(size=34)
    font.set_variation_by_axes([730])
    for i, text in enumerate(("鹿山路", "鹿山路56巷", "和育一巷", "和育巷", "大智路", "和育一巷26弄")):
        x, y = i % 3 * 192, 128 + i // 3 * 64
        draw.rectangle((x + 3, y + 3, x + 188, y + 60), outline="#fffdee", width=2)
        draw.text((x + 96, y + 30), text, font=font if i != 5 else font.font_variant(size=26),
                  fill="#fffdee", anchor="mm")
    stream = BytesIO()
    board.save(stream, "WEBP", quality=94)
    world.materials["yanhe"] = b64encode(stream.getvalue()).decode("ascii")


def label(f, index, x, z, width, y, height):
    u = 0 if index < 2 else (index - 2) % 3 / 3
    v = index / 4 if index < 2 else (2 + (index - 2) // 3) / 4
    end = 1 if index < 2 else u + 1 / 3
    if index >= 2:
        f.box(x, z + .04, width + .045, .06, y - .018, y + height + .018, "1f5946", detail=True)
    f.world.wall(f.point(x - width / 2, z), f.point(x + width / 2, z), y, y + height,
                 "ffffff", kind="yanhe", uvs=[(u, v + .247), (u, v + .003),
                                              (end, v + .003), (end, v + .247)])


def streets(world, roads):
    strips = [r.line.buffer(r.width / 2, quad_segs=3) for r in roads]
    for index, r in enumerate(roads):
        if r.tags["osm_id"] in (665770184, 665770185, 665770186, 665770187):
            continue
        line, width = r.line, r.width
        cuts = geo.union_all([strip for i, strip in enumerate(strips) if i != index]).buffer(.38)
        for side in (-1, 1):
            edge = line.offset_curve(side * (width / 2 + .2), join_style="mitre").difference(cuts)
            world.flat(edge.buffer(.13, cap_style="flat"), .008, "716f68", "paint")
            for part in geo.get_parts(edge):
                for t in range(4, int(part.length), 14):
                    drain = substring(part, t - .35, t + .35)
                    world.flat(drain.buffer(.16, cap_style="flat"), .012, "373c39", "paint")
                    for j in range(5):
                        grate = substring(drain, .14 * j, .14 * j + .044)
                        world.flat(grate.buffer(.16, cap_style="flat"), .016, "9d9d90", "paint")
    road = next(r.line for r in roads if r.name == "鹿山路")
    for start, end in [(7, 72), (89, 143), (164, 251), (264, road.length)]:
        path = substring(road, start, end)
        for side in (-1, 1):
            center = path.offset_curve(side * .13, join_style="mitre")
            world.flat(center.buffer(.055, cap_style="flat"), .02, "efc340", "paint")
            edge = path.offset_curve(side * 3.74, join_style="mitre")
            world.flat(edge.buffer(.07, cap_style="flat"), .02, "efeada", "paint")
    crossing = Frame(world, 913.75 - 510.56j, 1 + .26j)
    hatching(crossing, 0, -4.1, 8.2, 8.2)
    world.flat(bounds(crossing, -4.1, 4.1, 7.3, 9.85), .022, "439981", "paint")
    for i in range(9):
        x = (i - 4) * .92
        world.slab(crossing.point(x, 7.3), crossing.point(x, 9.85), .49, .027, "f4efe0", kind="paint")
    for angle, board in [(1, 6), (-1, 6), (1j, 2), (-1j, 2)]:
        lamp = crossing.turn(0, 0, angle)
        lamp.box(5.63, 6.5, .18, .18, 0, 5.69, "85867e", True)
        lamp.box(3.24, 6.5, 4.98, .13, 5.41, 5.54, "555d55")
        lamp.box(1.39, 6.5, 1.44, .32, 4.98, 5.53, "273936")
        label(lamp, board, 3.82, 6.41, 1.96, 5.02, .61)
        colors = ("743930", "856934", "66d384") if angle in (1, -1) else ("db4736", "775338", "324d40")
        for j, color in enumerate(colors):
            x = .96 + j * .43
            disc(lamp, x, 6.31, 5.25, .16, color)
            lamp.box(x, 6.27, .35, .26, 5.4, 5.46, "2c433b", detail=True)
    for p, direction, index in [(1174 - 441j, 1 + .25j, 3), (1089 - 270j, 1 - .47j, 4),
                                (1039 - 267j, .72 - .69j, 5), (973 - 275.4j, 1 - .28j, 7)]:
        post = Frame(world, p, direction)
        post.box(0, 0, .088, .088, .02, 2.91, "737e77", True)
        label(post, index, 0, -.06, 1.52, 2.43, .48)


def solar_roof(f, width, depth, y):
    for side in (-1, 1):
        z = depth / 2
        f.face([(-width / 2, z, y + .78), (width / 2, z, y + .78),
                (width / 2, z + side * depth / 2, y), (-width / 2, z + side * depth / 2, y)], "364550")
        for i in range(ceil(width / 2) + 1):
            x = width * (i / ceil(width / 2) - .5)
            f.face([(x, z, y + .8), (x + .058, z, y + .8), (x + .058, z + side * z, y + .02),
                    (x, z + side * z, y + .02)], "98a3a8", True)
        for i in range(5):
            v = z + side * z * i / 4
            f.world.slab(f.point(-width / 2, v), f.point(width / 2, v), .093,
                         y + .81 - .78 * i / 4, "bfc2b9")
        f.face([(side * width / 2, 0, y), (side * width / 2, z, y + .78),
                (side * width / 2, depth, y)], "d9d5be")


def athletic_field(world):
    track = Frame(world, 1089.7 - 389.5j, -.256 + 1j)
    center = LineString([(p.real, p.imag) for p in (track.point(0, -25), track.point(0, 25))])
    course = center.buffer(19.3, quad_segs=12)
    world.flat(course.difference(center.buffer(12.8)), .012, "b85f47", "grain", 4)
    for i in range(7):
        line = center.buffer(12.8 + i * 1.07, quad_segs=12).exterior
        world.flat(line.buffer(.035), .02, "edd9bc", "paint")
    plot(track, -19.3, -12.8, -55, 48, "bc5e46")
    for i in range(7):
        x = -12.8 - i * 1.07
        world.slab(track.point(x, -55), track.point(x, 48), .06, .023, "f1d5af", kind="paint")
    for z in (-54, -47, 43, 47):
        world.slab(track.point(-19.3, z), track.point(-12.8, z), .09, .027, "f3dec5", kind="paint")
    for x in (0, 1):
        f = Frame(world, 1049.4 - 430.8j, -.25 + 1j).turn(-15.6 * x, 0)
        world.flat(bounds(f, -7.71, 7.71, -14.9, 14.9).difference(bounds(f, -7.18, 7.18, -14, 14)), .015, "a95340")
        plot(f, -7.18, 7.18, -14, 14, "68816d")
        for side in (-1, 1):
            end = f.turn(0, 0, side)
            end.world.flat(bounds(end, -2.36, 2.36, 8, 14), .022, "b45642")
            end.world.slab(end.point(-7, 14), end.point(7, 14), .1, .035, "f5e5c9")
            end.world.slab(end.point(7, -14), end.point(7, 14), .079, .035, "f5e5c9")
            end.box(0, 14.5, .13, .13, 0, 3.46, "30594e", True)
            end.box(0, 13.2, 1.81, .11, 2.91, 4, "ebe5cf")
            end.box(0, 12.91, .48, .5, 3.03, 3.1, "d75b32")
            for i in range(16):
                a, b = [i * pi / 16, (i + 1) * pi / 16]
                end.world.slab(end.point(6.2 * cos(a), 12.9 - 6.2 * sin(a)),
                               end.point(6.2 * cos(b), 12.9 - 6.2 * sin(b)), .08, .032, "e7dfc8")
        world.slab(f.point(-7, 0), f.point(7, 0), .09, .033, "f5e5c9")


def school(world):
    f = Frame(world, 995.9 - 489.3j, -.251 + 1j)
    path = LineString([(1137.5, -449.4), (995.2, -485.7), (935.1, -501.2),
                       (920.8, -502.6), (919.8, -463.2), (917.8, -445.5), (914.5, -429),
                       (901.8, -385.6), (891.1, -349.6)])
    walk = path.offset_curve(-1.45, join_style="mitre")
    world.flat(walk.buffer(.92, cap_style="flat"), .042, "c2b8a6", "grain", 3.1)
    world.flat(walk.offset_curve(.85).buffer(.086), .05, "c14c3b", "paint")
    plot(f, -10, 10, 4.4, 30, "bc7d58")
    island = geo.Point(992.3, -472)
    world.flat(island.buffer(5), .024, "dad1b7")
    world.flat(island.buffer(4.49), .027, "628243", "leaves", 3)
    plant(f, "Canopy", -.9, 17.6, 1.68)
    for i in range(16):
        a = i * pi / 8
        plant(f, "Hedge", -.9 + 3.83 * cos(a), 17.6 + 3.83 * sin(a), 1.53)
    for x in (6.5, -6.5, -63, -79):
        if abs(x) < 10:
            world.flat(bounds(f, x - 1.51, x + 1.51, -3.98, 3.98), .021, "439981", "paint")
        for i in range(8):
            world.slab(f.point(x - 1.51, i - 3.49), f.point(x + 1.51, i - 3.49),
                       .46, .027, "f7f0da", kind="paint")
    hatching(f, 0, -3.84, 9.18, 7.68)
    for start, end in [(-146, -80.6), (-61.5, -9.2), (9.2, 58.5)]:
        railing(f, start, end, 6.97, "496c62", 1.62)
        for i in range(ceil((end - start) / 3)):
            plant(f, "Hedge", start + 1.5 + 3 * i, 8.01, 1.64)
    for x in (-8.43, 8.43):
        f.box(x, 7.02, 1.03, 1.03, 0, 2.67, "a19d94", True)
        f.box(x, 7.02, 1.19, 1.19, 2.67, 2.85, "d3cec1")
        for i in range(6):
            a, b = (pi * (j / 6 - .5) for j in (i, i + 1))
            for j in range(10):
                f.face([(x + .41 * cos(t) * cos(u), 7.02 + .41 * cos(t) * sin(u), 3.26 + .41 * sin(t))
                        for t, u in ((a, j * tau / 10), (b, j * tau / 10),
                                     (b, (j + 1) * tau / 10), (a, (j + 1) * tau / 10))], "eee9d8")
    for start, end in [(-144, -105), (-102, -84)]:
        for i in range(ceil((end - start) / 3.4) + 1):
            f.box(start + i * 3.4, 7.21, .088, .088, 1.4, 5.73, "346953")
        for i in range(12):
            f.wall(start, end, 7.2, 1.7 + i * .36, 1.737 + i * .36, "427a64", detail=True)
        for i in range(int((end - start) / .42)):
            x = start + i * .42
            f.wall(x, x + .026, 7.18, 1.66, 5.73, "427a64", detail=True)
    for i in range(5):
        x = -124 + i * 1.34
        f.box(x, 6.34, 1.21, .81, .02, 1.67, "828a80", True)
        for j in range(5):
            f.wall(x - .51, x + .51, 5.92, .26 + .062 * j, .288 + .062 * j, "525b58", detail=True)
    for x in (-43, -22, 24, 41):
        f.wall(x, x + 5.1, 6.72, .43, 1.52, "b44235")
        for i in range(8):
            f.wall(x + .22 + i * .61, x + .59 + i * .61, 6.71, .89, 1.26, "efc979", detail=True)
    for x in (-7.47, -4.71, 6.93, 22.64):
        f.box(x, 5.86, .34, .34, .06, .125, "634237")
        for angle in (1, 1j):
            cone = f.turn(x, 5.86, angle)
            cone.face([(-.14, 0, .12), (.14, 0, .12), (0, 0, .73)], "e66733")
            cone.wall(-.086, .086, -.02, .36, .46, "eee6cf")
    f.box(14.92, 6.81, 12.27, .57, 0, 2.02, "a29f94", True)
    f.box(14.92, 6.81, 12.4, .74, 2.02, 2.14, "b6b6ac")
    label(f, 0, 14.92, 6.49, 11.47, .68, 1.14)
    f.box(20.14, 6.8, 2.35, .42, 2.13, 3.33, "383733")
    for i in range(13):
        f.wall(19.17 + i * .15, 19.27 + i * .15, 6.57, 2.36, 3.08, ("a84e36", "b69536", "63784d")[i % 3], detail=True)
    f.box(14.87, 6.31, 12.19, .64, 0, .36, "777669", True)
    for i in range(34):
        plant(f, "Hedge", 9.11 + i * .35, 6.31, .57)
        disc(f, 9.11 + i * .35, 6.12, .61 + .05 * sin(i), .108, ("c34149", "e76a4f", "b51e37")[i % 3], 6)
    guardhouse(f, 11.46, 9.34, "b67d60")
    for i in range(13):
        x = 5.15 + i * .216
        f.box(x, 7.14, .092, .31, .11, 1.62, "b6bbb6", True)
        rod(f, x, .14, x + .21, 1.4, 6.96, .048, "707975")
        rod(f, x, 1.4, x + .21, .14, 6.96, .048, "909792")
    for start, end in [(-55.5, -12.4), (15, 53.1)]:
        world.flat(bounds(f, start, end, 8.74, 27.35), .013, "89877e", "grain", 4.8)
        for j in range(int((end - start) / 2.71)):
            x = start + 2.71 * j
            world.slab(f.point(x, 20.5), f.point(x, 25.93), .103, .021, "dedbcb")
            if j % 4 in (0, 3) and x < end - 2.7:
                hatchback(f.turn(x + 1.35, 23, -1), ("595d5f", "dedacf", "bbbcb8")[j % 3])
    for x in (-140, -128, -106, -99, -88, -55, -46, -42, -32, -24, -18, -12, 17, 23, 29, 35, 41, 49, 57):
        plant(f, "Camphor", x, 12.3 + 1.63 * sin(x), 1.82 + .36 * sin(1.44 * x))
    for start, end in [(-50, -6), (6, 52)]:
        wing = f.turn((start + end) / 2, 31.3)
        school_wing(wing, 0, 0, end - start, 10.9, 3, "e2bf9f")
        solar_roof(wing, end - start + .44, 11.4, 10.54)
        for x in (-13, 0, 13):
            wing.face([(x - 4.14, -1.06, 10.05), (x, -1.06, 12.11),
                       (x + 4.14, -1.06, 10.05)], "e1c096")
            for side in (-1, 1):
                rod(wing, x, 12.11, x + side * 4.16, 10.05, -1.09, .29, "f1e2bd")
        for y in (3.1, 6.48, 9.86):
            wing.box(0, -.51, end - start, 1, y, y + .19, "edddba")
        for i in range(6):
            wing.box((end - start) * (i / 5 - .5), -.97, .37, .45, 0, 10.04, "a59688")
    f.box(0, 35.7, 12, 15, 0, 10.86, "e0bb9b", True)
    glazing(f, -4.84, 4.84, 28.15, .04, 3.6, 6, "4f6664")
    glazing(f, -4.84, 4.84, 28.15, 4.48, 8.06, 9, "627575")
    label(f, 1, 0, 28.14, 10.1, 8.7, 1.45)
    solar_roof(f.turn(0, 27.5), 12.56, 16.16, 10.94)
    for x in (-5.34, 5.34):
        f.box(x, 27.7, .78, 1.47, 0, 10.94, "8e877f", True)
    for i in range(16):
        a, b = i * .81 - 6.48, (i + 1) * .81 - 6.48
        h, k = 3.8 + .41 * cos(a * .63), 3.8 + .41 * cos(b * .63)
        f.face([(a, 24.1, h), (a, 28.31, h), (b, 28.31, k), (b, 24.1, k)], "637777")
        f.face([(a, 24.1, h), (a, 24.1, h - .22), (b, 24.1, k - .22), (b, 24.1, k)], "eee1bf")
    west = Frame(world, 925.6 - 435.5j, 1 + .258j)
    school_wing(west, 0, 0, 72, 11.92, 3, "e7cc9a")
    solar_roof(west, 72.6, 12.3, 10.58)
    school_wing(f, -2, 42.6, 13.12, 58, 3, "e6c7ae")
    school_wing(f, -11, 101.3, 94.1, 14.2, 3, "dcc69d")
    hall = Frame(world, 1050.8 - 411.9j, -.265 + 1j)
    hall.box(0, 27.4, 30.8, 54.8, 0, 10.2, "e6c690", True)
    solar_roof(hall, 31, 55, 10.22)
    for side in (-1, 1):
        wall = hall.turn(15.42 * side, 27.4, -1j * side)
        for i in range(9):
            x = i * 6 - 24
            wall.box(x - 2.83, 0, .44, .74, 0, 10.19, "d9a577")
            glazing(wall, x - 2.47, x + 2.49, -.07, 6.14, 9.27, 5, "627976")
    side_gate = Frame(world, 897.81 - 386.74j, .96 + .28j)
    hatching(side_gate, 0, -4.04, 7.8, 8.02)
    for side in (-1, 1):
        post = side_gate.turn(side * 4.42, 8.08)
        post.box(0, 0, 1.11, 1.19, 0, 2.7, "99624f", True)
        for j in range(8):
            post.wall(-.56, .56, -.61, .2 + .28 * j, .27 + .28 * j, "d7b28f")
        pitched_sheets(post.turn(-.71, -.7), 1.42, 1.42, 2.71, .54, "464a4d", "535350")
    for i in range(8):
        x = 2.61 + .167 * i
        side_gate.box(x, 8.08, .074, .23, .07, 1.38, "afb6b0", True)
        rod(side_gate, x, .28, x + .19, 1.36, 7.96, .048, "848f8d")
    for i in range(12):
        a, b = (pi * j / 12 for j in (i, i + 1))
        side_gate.face([(3 * cos(t), z, 2.81 + 1.24 * sin(t)) for t, z in
                        ((a, 12.6), (b, 12.6), (b, 26.4), (a, 26.4))], "467361")
    railing(Frame(world, 1135.3 - 446.8j, 1 + .27j), 0, 120, 0, "466953", 2.56)
    for i in range(14):
        plant(f, "Canopy", 7 + i * 2.72, 47.6 + 24 * (i % 3), 1.21 + .37 * cos(i))
    athletic_field(world)


def house(f, street, width, depth, levels, wall, door, upper, awning, color, fixture, roof):
    rng = Random(str(f.base))
    height = rng.uniform(3.7, 4.13) + (levels - 1) * rng.uniform(3.11, 3.34)
    half = width / 2
    plot(f, -half, half, -1.91, depth, "b5afa1")
    f.box(0, depth / 2 + 1.12, width, depth - 2.24, 0, height, wall, True)
    for side in (-1, 1):
        flank = f.turn(side * half, 0, -1j * side)
        flank.wall(0, side * 2.24, 0, 0, height, wall, True)
        for i in range(1, levels):
            glazing(flank, side * depth * .37 - .82, side * depth * .37 + .82, -.06,
                    1.38 + i * 3.21, 2.78 + i * 3.21, 3, "4a5251", "aaa997")
    f.box(0, depth / 2, width, depth, height - .16, height + .1, tint(wall, .87))
    f.world.wall(f.point(-half, 1.85), f.point(half, 1.85), 0, 3.8, "393733", solid=True)
    tags = dict(id=str(f.base), view=(0, 0), road=street, estimated_height_m=height, levels=levels)
    bay = dict(tags=tags, center=f.base, normal=-f.inward, width=width, depth=depth, clearance=2,
               slot=rng.uniform(.18, .82), paint=color)
    draw_front(f.world, bay, rng, door, upper, wall, awning, color, fixture, True)
    if roof == "tank":
        tank(f, half - 1, 2.03, height + .1)
        f.box(-.55, depth * .66, width * .69, 3.3, height + .1, height + 2.28, tint(wall, .89))
        f.box(-.55, depth * .66, width * .73, 3.51, height + 2.28, height + 2.5, "677575")
    elif roof == "open":
        top = height + rng.uniform(2.26, 2.98)
        for x in (-half + .18, half - .18):
            for z in (.25, depth / 2, depth - .24):
                f.box(x, z, .104, .108, height, top, "636d6c")
        f.box(0, depth * .78, width * .96, depth * .41, height + .1, top, "9c9a8a")
        pitched_sheets(f.turn(-half, 0), width, depth, top, .42, "9f4136", "bc6b5b")
    else:
        pitched_sheets(f.turn(-half, 0), width, depth, height + .12, .73, roof, tint(roof, 1.25))
    return height


def lushan(world):
    corner = Frame(world, 899 - 505j, -.224 + 1j)
    corrugated_hall(corner, 15.1, 16.2, "dcdba6", "9da775", True)
    corner.wall(-7.4, -.22, .22, .13, 3.92, "437487")
    for i in range(28):
        corner.wall(-7.46 + i * .53, -6.93 + i * .53, -.23, 2.84, 4.36,
                    ("efc154", "d68247", "89a756", "e8d178")[i % 4])
    house(corner.turn(-1.1, 16.9), "鹿山路", 12.5, 12.2, 3, "e9d9aa", "shutter", "ribbon", "-", "878481", "cooler", "tank")
    north = Frame(world, 995.91 - 489.3j, .243 - 1j)
    house(north.turn(-64, 7.9), "鹿山路", 10.8, 10.4, 2, "d6cbb2", "workshop", "grille", "awning", "59817c", "scooter", "a64a3d")
    shed = north.turn(69.8, 7.2)
    corrugated_hall(shed, 15.72, 12.45, "9a9487", "b34837", False)
    shed.wall(-7.84, 7.84, -.05, .07, 1.33, "9b5a45")
    for i in range(12):
        shed.wall(-7.84, 7.84, -.065, .15 + .1 * i, .166 + .1 * i, "bb8167", detail=True)
    for x in (-52, -42, -33, -12, 21, 33, 49, 94):
        north.box(x, 7.3, 9.1, .18, 0, 1.34 + .31 * cos(x), "887966", True)
    for i in range(43):
        x = -54 + 6.34 * i
        z = 10.7 + 4.9 * sin(i * 1.81)
        if not (59 < x < 80 or 102 < x < 130):
            plant(north, "Camphor", x, z + 3, 1.57 + .58 * cos(i))
            plant(north, "Brush", x, z + 1.7, 1.47 + .31 * sin(i))
        plant(north, "Banyan", x, 24.7 + 2.31 * cos(i), 1.76 + .48 * sin(i * 3))
    for x, paint, roof, fixture in [(147, "cfbaa3", "b1473d", "plants"), (153, "e6d5bb", "a54934", "cooler"),
                                     (159, "c4b5a7", "tank", "scooter")]:
        house(north.turn(x, 8.51), "鹿山路", 5.94, 13.2, 3, paint, "garage", "grille", "awning", "64777d", fixture, roof)
    shop = Frame(world, 1148.2 - 443.5j, -.24 + 1j)
    house(shop, "鹿山路", 15.75, 20.1, 3, "d5d6ce", "garage", "ribbon", "awning", "374f67", "cooler", "a44e40")
    shop.wall(-7.83, 7.83, -1.41, 3.02, 3.46, "ba4337")
    orchard = shop.turn(-10.32, 0)
    for fence, width in [(orchard.turn(-2.91, 0), 4.7), (orchard.turn(-2.91, 0, -1j), 28.1)]:
        fence.box(width / 2, 0, width, .084, 0, 1.19, "60836a", True)
        for j in range(int(width / .26)):
            fence.wall(j * .26, j * .26 + .035, -.066, .03, 1.99, "4a6451", detail=True)
        for j in range(6):
            fence.wall(0, width, -.043, 1.21 + .15 * j, 1.24 + .15 * j, "4b5245", detail=True)
    for i in range(6):
        plant(orchard, "Canopy", -.74, 2.35 + 4.12 * i, .75 + .21 * cos(i))
    row = Frame(world, 1177 - 438.2j, -.247 + 1j)
    height = house(row, "鹿山路", 6.03, 12.6, 3, "e5d6bb", "carport", "grille", "-", "c2b595", "plants", "open")
    flank = row.turn(3.06, 5.8, -1j)
    for floor in (4.46, 7.74):
        glazing(flank, -4.67, -.76, -.04, floor, floor + 1.79, 6, "4e5751", "efe9d8")
        for i in range(13):
            flank.box(i * .31 - 4.6, -.17, .046, .07, floor, floor + 1.84, "d4d8ca", detail=True)
    flank.box(0, .07, 11.61, .27, height - .19, height + .06, "dbcbad")
    for i in range(5):
        planter(row, 2.34 - .26 * i, -.63, .63 - .07 * i)
    for offset, color, door, roof, fixture in [(6.1, "d5b99a", "house", "b94032", "cooler"),
                                               (12.1, "ddcab1", "shutter", "open", "plants"),
                                               (18.1, "f1e0b8", "gate", "9e4737", "scooter"),
                                               (24.1, "cebd9c", "porch", "tank", "lantern")]:
        house(row.turn(-offset, .16 * sin(offset)), "鹿山路", 5.94, 12.6, 3, color, door, "balcony",
              "awning", "7a7671", fixture, roof)
    annex = Frame(world, 1169.1 - 422.7j, 1 + .204j)
    house(annex, "鹿山路56巷", 6.32, 8.48, 1, "e5c97b", "shutter", "small", "-", "455f76", "-", "bc4035")
    street = Frame(world, 1172.5 - 402.58j, -.27 + 1j)
    for side in (-1, 1):
        for i, (door, upper, color, fixture) in enumerate([
            ("porch", "grille", "dac7a0", "plants"), ("gate", "tile", "cdc3af", "scooter"),
            ("shutter", "balcony", "bcb2a2", "cooler"), ("garage", "rail", "e4ccaa", "plants"),
            ("carport", "tile", "d4ad93", "lantern")]):
            start = street.turn(-i * 6.01, 4.35 * side, side)
            house(start, "鹿山路56巷7弄", 5.95, 10.8, 2 + (side == 1), color, door if side == 1 else ("shutter", "porch", "house", "gate", "garage")[i],
                  upper, "awning" if i % 2 else "-", "6c827e", fixture, "a73732" if side == -1 else "8e9994")


def factory(f, width, depth, h, wall, roof):
    plot(f, -width / 2, width / 2, -4.7, depth, "bab6a7")
    f.box(0, depth / 2, width, depth, 0, h, wall, True)
    pitched_sheets(f.turn(-width / 2, 0), width, depth, h, 1.17, roof, tint(roof, 1.13))
    for i in range(int(width / .26)):
        x = i * .26 - width / 2
        f.wall(x, x + .043, -.025, 0, h, tint(wall, 1.26), detail=True)
    glazing(f, -width / 2 + .8, width / 2 - .8, -.06, h - 1.74, h - .57, 15, "545f59")
    f.box(.72, -.14, width * .63, .26, 0, h - 2.21, "aaa8a0")
    for i in range(int((h - 2.31) / .14)):
        f.wall(.72 - width * .31, .72 + width * .31, -.29, .12 + i * .14, .14 + i * .14, "6f736d", detail=True)


def lane56(world):
    warehouse = Frame(world, 1173.4 - 289j, 1j)
    factory(warehouse, 22.74, 31.3, 8.12, "474e51", "5a6062")
    factory(warehouse.turn(27, 11), 26.3, 24.7, 6.76, "43675b", "5d7362")
    hatchback(warehouse.turn(8.3, -2.63, 1j), "d1d0c6", pickup=True)
    for i in range(4):
        warehouse.box(11.95 + 1.25 * i, -1.03, 1.12, .65, .08, 1.57, "a19f90", True)
        warehouse.wall(11.51 + 1.25 * i, 12.36 + 1.25 * i, -1.38, .3, .49, "595952")
    for x in (13, 21, 26, 33):
        utility_pole(warehouse, x, 3.07 + (x - 22) * .4, 7.87)
    field = Frame(world, 1160.37 - 393.5j, 1 - .11j)
    for i in range(54):
        plant(field, "Hedge", 15.3 + 1.14 * i, 3.46 + .42 * cos(i), .98 + .33 * sin(i))
    for side, start, end in [(-1, -53, 1), (-1, -73, -65)]:
        fence = field.turn(0, 3.37 * side, side)
        fence.box((start + end) / 2, 0, end - start, .14, 0, 1.48, "8fb5a0", True)
        for i in range(int((end - start) / .25)):
            x = start + i * .25
            fence.wall(x, x + .054, -.08, .05, 1.48, "739789", detail=True)
        for j in range(ceil(end - start)):
            x = start + j
            plant(fence, "Weeds", x, 1.16, 2.31 + .91 * cos(j))
            if j % 4 == 0:
                plant(fence, "Brush", x, 2.76, 1.82 + .7 * sin(j))
    corrugated_hall(field.turn(56, -6.68, -1), 14, 9.1, "a89977", "994435", True)
    for i in range(21):
        t = (i + .2) / 21
        plant(warehouse, "Bamboo", 73.1 + 19.6 * t, -5.5 - 24.4 * t, 1.22 + .44 * cos(i))
        plant(warehouse, "Brush", 62.4 + 21.7 * t, -12.6 - 21.2 * t, 1.84 + .45 * sin(i))
    for i in range(13):
        t = (i + .4) / 13
        palm = Frame(world, 1116 - 286j + (43 - 20j) * t, 1)
        plant(palm, "Palm", 0, 0, 1.5 + .34 * cos(i))
        plant(palm, "Brush", -.18, -2.5, 1.75 + .53 * sin(i))
    for i in range(16):
        plant(field, "Camphor", i * 5.3, -17 - .32 * i - 2.4 * sin(i), 1.24 + .36 * sin(i))
    for i in range(24):
        plant(field, "Banyan", 18.3 + i * 2.71, 21.4 + 6.9 * cos(i), 1.75 + .52 * sin(i))
    for i in range(13):
        plant(field, "Hedge", 71.15 + .44 * i, 3.87, 1.73)
    for i in range(11):
        plant(warehouse, "Banyan", 54.11 + 2.16 * i, 34 + 3.56 * cos(i), 1.63 + .48 * sin(i))
    for i in range(9):
        plant(warehouse, "Brush", 56 + 2.14 * i, 25.4 + 1.78 * cos(i), 2.11 + .43 * sin(i))
    for i in range(8):
        plant(warehouse, "Hedge", 42.1, 14.23 + i * 2.01, 1.96)
    world.flat(Polygon([(1117, -276), (1169, -298), (1189, -299), (1188, -281), (1123, -266)]),
               .009, "bcb7ab", "grain", 3.2)
    for i in range(15):
        plant(field, "Hedge", 56 + i * 1.4, 3.56, 1.1 + .23 * cos(i))
    for i in range(12):
        plant(field, "Banyan", 76 + .63 * i, 19 + 7.45 * sin(i), 1.76 + .34 * cos(i))
    corner_mirror(Frame(world, 1162 - 309j, .64 + 1j), 0, 0)
    poles = [(1171.44, -432.21), (1164.4, -409.52), (1163.45, -390.33), (1167.5, -350.9),
             (1171.8, -320.7), (1162.4, -306.5), (1130.9, -292.1), (1109.2, -281.8),
             (1090.6, -270.5), (1061, -267.4), (1048.5, -266.1), (1025.5, -245.3)]
    field = Frame(world, 0j, 1)
    for i, (x, z) in enumerate(poles):
        utility_pole(Frame(world, complex(x, z), -1 if i < 6 else 1j), 0, 0, 8.76)
        if i > 0:
            a, b = poles[i - 1]
            for dx, y in [(-.44, 8.61), (.02, 8.61), (.46, 8.61), (.11, 6.8)]:
                suspended_line(field, (b + dx, a, y), (z + dx, x, y), .65, .033)


def heyu_arcade(f, width, reach, accent):
    half = width / 2
    f.box(0, -reach / 2, width, reach, 3.34, 3.68, "dad5c7")
    f.box(0, -reach / 2, width, reach, 6.59, 6.86, "dacfc7")
    f.box(0, -reach / 2, width, reach, 9.35, 9.57, "d8d0c3")
    f.box(0, -reach + .13, width, .22, 3.67, 4.43, "ddd7c7")
    f.box(0, -reach + .13, width, .22, 6.86, 7.54, "dfd9cf")
    for y in (3.41, 4.24, 6.67, 7.36, 9.39):
        f.wall(-half, half, -reach - .023, y, y + .094, "973f36")
    for side in (-1, 1):
        x = side * (half - .17)
        f.box(x, -reach + .2, .34, .41, 0, 3.34, "955e4d", True)
        for i in range(17):
            f.wall(x - .17, x + .17, -reach - .019, i * .19, i * .19 + .023, "d29e7b", detail=True)
        f.box(x, -reach + .2, .32, .37, 3.68, 9.37, "d7d4ca")
    glazing(f, -half + .34, half - .34, -reach + .32, 4.39, 6.57, 6, "505b58", "b7b9b0")
    for i in range(23):
        x = -half + .36 + i * (width - .76) / 22
        f.wall(x, x + .039, -reach - .071, 4.33, 6.59, "a7a7a3", detail=True)
    for y in (4.51, 5.4, 5.61, 6.4):
        f.wall(-half, half, -reach - .08, y, y + .045, "989793", detail=True)
    f.box(0, -reach / 2, width, reach + .32, 9.59, 9.71, accent)
    plot(f, -half, half, -reach, 0, "ab9f8f")


def arched_porch(f, width, reach, frame, roof):
    half = width / 2
    f.box(0, -.215, width, .13, 3.72, 7.35, "e7e4d8")
    f.box(0, -reach / 2, width, reach, 2.94, 3.09, roof)
    plot(f, -half, half, -reach, 0, "a9a297")
    for i in range(13):
        x = -half + i * width / 13
        f.wall(x, x + .019, -.289, 3.74, 7.3, "bdbdb3", detail=True)
    for side in (-1, 1):
        f.box(side * (half - .16), -reach + .15, .115, .14, .01, 3, "555657", True)
        center = side * width * .22
        f.wall(center - .79, center + .79, -.31, 4.15, 6.29, "425557")
        disc(f, center, -.32, 6.29, .79, "425557")
        for j in range(10):
            a, b = [u * pi / 10 for u in (j, j + 1)]
            rod(f, center + .79 * cos(a), 6.29 + .79 * sin(a), center + .79 * cos(b),
                6.29 + .79 * sin(b), -.36, .105, frame)
        for dx in (-.79, 0, .79):
            f.wall(center + dx - .043, center + dx + .043, -.36, 4.12, 6.29, frame)
        for y in (4.13, 5.62, 6.26):
            f.wall(center - .83, center + .83, -.37, y, y + .067, frame)
    f.box(0, -.38, width + .04, .52, 7.35, 7.5, "dcd4c1")


def heyu(world):
    row = Frame(world, 987.39 - 207.27j, -.742 - .67j)
    for i in range(5):
        f = Frame(world, 971.8 - 202.8j + i * (5.42 - 5.9j), -.737 - .676j)
        heyu_arcade(f, 7.94, 3.34, ("954336", "a04b3f", "835146", "963f33", "9d6a51")[i])
        if i in (1, 3):
            scooter(f.turn(.72, -1.48, 1j), "424f52" if i == 1 else "854537")
        if i == 2:
            for j in range(5):
                planter(f, -2.84 + .46 * j, -3.52, .44 + .12 * cos(j))
    for i, (x, z, door, glass, fixture, roof) in enumerate([
        (25.8, 6, "garage", "5a686e", "plants", "b54836"),
        (31.4, 6.1, "house", "585050", "lantern", "883d31"),
        (37.05, 5.84, "porch", "787777", "cooler", "9da5a4"),
        (42.76, 5.54, "carport", "597489", "scooter", "a74738"),
        (48.48, 6.21, "gate", "9a9e9b", "plants", "open"),
        (54.21, 6.73, "garage", "757572", "cooler", "open"),
        (59.94, 6.85, "gate", "393d44", "plants", "open"),
        (65.67, 6.61, "shutter", "52372a", "scooter", "open"),
    ]):
        f = row.turn(x, z)
        house(f, "和育巷", 5.51, min(13.6, (72.2 - x) * .78 + 1.72), 3,
              ("ded5ba", "d9d9d0", "dbd4c3", "e6e0c9")[i % 4], door,
              "tile" if i % 2 else "grille", "-", glass, fixture, roof)
        heyu_arcade(f, 5.57, z - 3.1, tint(glass, .78))
        if i in (0, 2, 5):
            scooter(f.turn(.79, -2.23, .5 + 1j), ("5c7372", "79382e", "484d52")[i % 3])
        elif i == 1:
            hatchback(f.turn(.05, -2.29, -1), "44718c")
        elif i in (3, 6):
            for j in range(4):
                planter(f, -2.43 + j * .48, -2.79, .38 + .09 * j)
    water = row.turn(70.23, 3.83)
    water.box(0, 0, 1.44, .84, .03, 2.22, "417bb2", True)
    water.wall(-.64, .64, -.44, .23, 1.97, "dde2de")
    water.wall(-.5, .2, -.47, .56, 1.64, "36576e")
    water.box(0, 0, 1.69, 1.14, 2.21, 2.43, "316997")
    for i, (door, fixture, roof) in enumerate([
        ("house", "lantern", "ac4438"), ("garage", "cooler", "934738"), ("porch", "plants", "b04b39"),
        ("shutter", "scooter", "ac3f37"), ("carport", "plants", "b2433c"), ("gate", "lantern", "tank"),
        ("house", "plants", "open"), ("garage", "scooter", "983c31"), ("shutter", "cooler", "ac433d"),
        ("porch", "plants", "b54238"), ("carport", "scooter", "tank"), ("gate", "plants", "af453a"),
        ("house", "cooler", "open")]):
        setback = 7.22 + .41 * cos(i)
        f = row.turn(3.8 + 5.84 * i, -setback, -1)
        house(f, "和育巷", 5.79, 9.99, 2, ("ded7cb", "eee3d4", "e5decd")[i % 3], door,
              "small", "-", ("756558", "666764", "795037", "577572")[i % 4], fixture,
              "open" if i in (3, 6, 9, 10, 11) else roof)
        arched_porch(f, 5.72, setback - 3.02, ("7b735d", "d7a84e", "eee6c9", "494946", "f8c64e")[i % 5],
                     ("485453", "686e68", "7a6f66")[i % 3])
        yard = f.turn(0, -setback + 3.16)
        if i in (1, 5, 6, 9, 12):
            railing(yard, -2.59, .71, 0, "292b2e", 1.35)
            for j in range(4):
                plant(yard, "Hedge", -2.13 + j * .76, .63, .85 + .18 * cos(j))
        elif i in (0, 4, 8, 11):
            for j in range(6):
                planter(yard, -2.06 + j * .77, .18 + .13 * cos(j), .48 + .141 * sin(j))
        elif i == 7:
            hatchback(f.turn(.13, -2.18), "617b93")
        else:
            scooter(yard.turn(-1.63, .65, 1j), "635550")
        if i > 1:
            rear = row.turn(3.8 + 5.84 * i, -30.1 - .31 * sin(i))
            house(rear, "和育巷", 5.73, 11.33, 2, ("e3cbb3", "d7b495")[i % 2],
                  ("garage", "house", "shutter", "gate", "porch")[i % 5],
                  ("arch", "grille", "tile")[i % 3], "awning", "83796c", "plants" if i % 2 else "cooler",
                  "ab4139" if i % 4 else "tank")
    corner = Frame(world, 1077.5 - 261.2j, -1 + .27j)
    h = house(corner, "和育巷", 8.79, 9.15, 2, "e9e4d6", "house", "tile", "-", "83483d", "cooler", "tank")
    corner.box(.61, 3.7, 6.15, 6.14, h + .11, h + 2.52, "e9d395")
    corner.box(.61, 3.7, 6.33, 6.34, h + 2.52, h + 2.68, "d9c6a3")
    corner.wall(-.84, .67, -.122, .1, 2.51, "712a25")
    corner.box(-.1, -.64, 2.34, 1.4, 2.52, 2.66, "8c4844")
    corner.box(.36, -2.14, 8.13, .31, 0, .64, "92958e", True)
    railing(corner, -3.8, .45, -2.14, "b2b5b1", 1.34)
    plant(corner, "Palm", 2.55, -1.24, .69)
    south = Frame(world, 1083 - 245j, .739 + .676j)
    for i, (wall, door, upper, roof) in enumerate([
        ("575955", "shutter", "shed", "505154"), ("e8c491", "porch", "arch", "bb5136"),
        ("dcbea8", "gate", "grille", "a84534"), ("e7d6ba", "garage", "tile", "tank"),
        ("c09376", "house", "balcony", "a24437"), ("d5c294", "carport", "rail", "a84733"),
        ("ceb598", "garage", "grille", "8e453c")]):
        house(south.turn(i * 5.96, 4.89), "和育巷", 5.87, 10.5, 2, wall, door, upper, "awning",
              "7d776f", ("plants", "cooler", "lantern")[i % 3], roof)
    bricks = Frame(world, 1019.4 - 278.75j, .15 - 1j)
    for i, (door, accent, fixture) in enumerate([
        ("shutter", "817474", "plants"), ("house", "477768", "lantern"), ("gate", "7a8477", "plants"),
        ("carport", "89897d", "scooter"), ("garage", "62655e", "plants")]):
        f = bricks.turn(6.16 * i, -.31 * cos(i))
        house(f, "和育一巷", 6.09, 12.42, 3, ("bc7158", "a65e45", "ad654c")[i % 3], door, "grille",
              "awning", accent, fixture, ("a54534", "tank", "a74134", "open", "936b5e")[i])
        f.box(0, -.31, 6.04, .82, 10.12, 10.38, ("dcd4c3", "b0d5c1")[i % 2])
        for side in (-1, 1):
            f.box(side * 2.85, -1.34, .29, 2.94, 0, 1.27, "96968b", True)
        if i == 1:
            for side in (-1, 1):
                f.wall(side * 1.17 - .089, side * 1.17 + .089, -.14, .36, 2.27, "b5302d", detail=True)
        if i == 2:
            for j in range(5):
                plant(f, "Hedge", j * .43 - 2.56, -2.58, .94)
    east = Frame(world, 1080.13 - 272.84j, -.13 - 1j)
    house(east, "和育一巷", 11.27, 14.13, 3, "ac634c", "shutter", "balcony", "awning", "9e8972", "cooler", "a34939")
    east.wall(-5.62, 5.62, -.02, 3.56, 4.06, "ead4a5")
    for k in range(3):
        f = Frame(world, 1059.8 - 302.76j, .882 - .472j).turn(7.08 * k, 4.95)
        house(f, "和育一巷", 6.91, 9.34, 2 + (k == 2), ("bb7056", "c0b5a4", "d2b59e")[k],
              ("porch", "garage", "shutter")[k], ("rail", "shed", "grille")[k],
              "awning", "81716c", ("plants", "cooler", "scooter")[k],
              ("a34133", "92635e", "a3463e")[k])
    for i, door in enumerate(("carport", "garage", "house", "porch", "gate")):
        f = Frame(world, 999 - 280.4j, .16 - 1j).turn(5.79 * i - 11.5, .32)
        house(f, "和育一巷", 5.72, 9.63, 2 + (i == 4), ("dbc7a5", "bf8162", "cba08d", "b49177", "cfb695")[i],
              door, ("grille", "tile", "arch", "balcony", "rail")[i], "awning",
              ("795552", "756855", "65747c", "ac5352", "708e88")[i],
              ("scooter", "cooler", "plants", "lantern", "plants")[i], ("b54841", "9f4a35", "tank", "8e362f", "open")[i])
    for i, door in enumerate(("garage", "carport", "gate", "porch")):
        f = Frame(world, 946.66 - 265.1j, .274 + 1j).turn(-i * 5.89, 6.77)
        house(f, "和育一巷", 5.83, 10.85, 3 + (i == 3), "e9dcc6", door, "glass", "-", "878785",
              ("cooler", "scooter", "plants", "lantern")[i], "tank")
        plot(f, -2.89, 2.89, -5.1, -1.92, "ada89e")
        f.box(0, -2.49, 5.81, 5.04, 3.11, 3.26, "373d3e")
        for x in (-2.7, 2.7):
            f.box(x, -4.87, .18, .18, .03, 3.14, "32373b", True)
            f.box(x, -4.87, .25, .25, 3.27, 3.62, "e8e3cf")
        if i in (0, 2):
            hatchback(f.turn(-.38, -2.41), "b3b6ae" if i else "43484c")
    for i in range(4):
        old = Frame(world, 937.7 - 268.1j + i * (7.3 - 2.07j), -.274 - 1j)
        old.box(0, -.57, 7.58, 1.32, 3.16, 3.33, ("8c6857", "756154", "586c6c", "875643")[i])
        old.wall(-3.79, 3.79, -1.24, 3.19, 3.43, "d68e72")
        old.box(0, -.28, 7.57, .92, 6.51, 6.74, "d89678")
        old.wall(-3.76, 3.76, -.22, 3.48, 9.49, "e8dbc8")
        old.box(0, -.08, 7.53, .93, 9.5, 9.68, "a84b3b")
        for j in range(16):
            x = -3.6 + j * .47
            old.wall(x, x + .024, -.24, 3.5, 9.49, "cab9ab", detail=True)
        for level in (4.31, 7.31):
            glazing(old, -3.21, 3.22, -.28, level, level + 1.77, 6, "515856", "676f6d")
            old.box(0, -.61, 6.53, .79, level - .13, level, "b69d85")
            old.box(0, -.61, 6.53, .79, level + 1.73, level + 1.88, "b69d85")
            for j in range(21):
                x = -3.22 + j * .315
                old.wall(x, x + .043, -.99, level, level + 1.76, "adada2", detail=True)
            for y in (level, level + .61, level + 1.71):
                old.wall(-3.27, 3.23, -1, y, y + .052, "b5b6ac", detail=True)
        if i != 1:
            shade = ("b2b7b4", "d0d0c7", "848989", "cbbf9f")[i]
            old.wall(-3.21, 3.22, -.18, .1, 3.16, shade)
            for j in range(25):
                old.wall(-3.21, 3.22, -.199, .18 + j * .116, .204 + j * .116, tint(shade, .77), detail=True)
        else:
            old.wall(-2.94, -1.13, -.22, .09, 2.93, "8a9088")
            glazing(old, -2.75, -1.32, -.26, .67, 2.49, 3, "414e4e", "c9bda6")
            old.wall(-.89, 3.23, -.24, .12, 3.08, "deddd5")
            for j in range(13):
                for k in range(9):
                    x, y = -.73 + k * .448, .31 + j * .204
                    old.wall(x, x + .19, -.26, y, y + .059, "7d827b", detail=True)
            for x in (-2.96, -1.17):
                old.wall(x - .09, x + .09, -.3, .27, 2.33, "ae2b25")
        if i in (0, 1):
            for j in range(3):
                planter(old, -2.9 + j * .68, -1, .48 + .14 * j)
        else:
            scooter(old.turn(-2.3, -1.1, 1j), "545a57" if i == 2 else "633536")
    for x, z, width, depth, color, roof, door in [
        (1020, -300, 7.2, 8.7, "d2a681", "c2754a", "porch"),
        (1027, -304, 7.4, 11.52, "af745d", "b24d3a", "garage"),
        (1034, -308, 6.8, 10.71, "c49482", "9b4937", "house")]:
        house(Frame(world, complex(x, z), .53 + 1j), "和育一巷", width, depth, 2, color, door,
              "grille", "awning", "716961", "plants", roof)
    yard = Frame(world, 980 - 317j, 1 - .39j)
    corrugated_hall(yard, 18.15, 15.3, "d8caab", "d8c79a", True)
    plot(yard, 9.6, 20.5, -.2, 13.1, "9e9382")
    for i in range(5):
        plant(yard, "Banyan", 9.1 - 6.7 * i, -3.1, .94 + .24 * sin(i))
    corner_mirror(Frame(world, 1051 - 266.5j, .7 + 1j), 0, 0)


def channel(world):
    center = LineString([(896, -347.2), (915, -342), (938, -351), (966, -347.2), (992, -346.8),
                         (1045, -334), (1064, -339.4), (1081, -321), (1099, -283), (1106, -270),
                         (1117.5, -242), (1140, -239)])
    crossing = geo.Point(1103.5, -275.1).buffer(4.4)
    for side in (-1, 1):
        bank = center.offset_curve(side * 2.04)
        world.flat(bank.buffer(.33, join_style="mitre").difference(crossing), .056, "a6a395", "grain", 2.7)
        for t in range(5, int(bank.length), 8):
            a, b = (complex(*bank.interpolate(t + v).coords[0]) for v in (-1, 1))
            if abs(a - (1103 - 275j)) > 12:
                plant(Frame(world, a, b - a), "Brush", 0, 0, 1.04 + .32 * cos(t))
    deck = Frame(world, 1103.5 - 275.1j, 1 - .561j)
    world.flat(center.buffer(1.86).difference(bounds(deck, -3, 3, -4.7, 4.7)), .032, "50746c", "grain", 2.3)
    plot(deck, -2.61, 2.61, -4.71, 4.71, "828178")
    for side in (-1, 1):
        deck.box(side * 2.67, 0, .39, 9.65, 0, .69, "64645c", True)
        deck.box(side * 2.67, 0, .425, 9.65, .69, .79, "838379")
    corner_mirror(deck.turn(3.61, -4.36, .79 + 1j), 0, 0)


def draw_yanhe(world, roads):
    for species in ("Banyan", "Camphor"):
        cells = world.groves[species]
        for cell, trees in list(cells.items()):
            trees[:] = [p for p in trees if not (p[0] >= 940 and geo.contains_xy(ANNEX, *p[:2]))
                        and not (916 < p[0] < 923 and -526 < p[1] < -516)]
            if not trees:
                del cells[cell]
    signs(world)
    streets(world, roads)
    world.architecture = True
    school(world)
    lushan(world)
    lane56(world)
    heyu(world)
    channel(world)
    world.architecture = False
