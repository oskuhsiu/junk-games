from base64 import b64encode
from io import BytesIO
from math import ceil, cos, pi, sin, tau
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont
from shapely.ops import substring

from zhushan_corridors import corner_mirror
from zhushan_landmarks import Frame, plot, turned
from zhushan_yards import bounds, crown, double_gate, garden, hatchback, mesh_fence, painted_fence, plant, planter, scooter, tank, utility_pole, vendor, view


def titles(world):
    image = Image.new("RGB", (416, 352))
    draw = ImageDraw.Draw(image)
    root = Path(__file__).parents[1] / "assets" / "type"
    draw.rectangle((0, 0, 383, 63), fill="#ac432e")
    font = ImageFont.truetype(str(root / "Barlow-SemiBold.ttf"), 38)
    draw.text((192, 31), "LOUISA COFFEE", font=font, anchor="mm", fill="#fff1dc")
    for y, size, words, paper, ink in [
        (64, 49, ("廟", "德", "福"), "#e5dabb", "#c74d2c"),
        (128, 21, ("公佈欄", "小小創作家", "生活花絮"), "#257744", "#fcf4d3")
    ]:
        font = ImageFont.truetype(str(root / "NotoSansTC-Variable.ttf"), size)
        font.set_variation_by_axes([740])
        for i, text in enumerate(words):
            x = i * 128
            h = 64 if y == 64 else 32
            draw.rectangle((x, y, x + 127, y + h - 1), paper)
            draw.text((x + 64, y + h * .45), text, anchor="mm", font=font, fill=ink)
    for y, size, words, paper, ink in [
        (160, 23, "南投縣政府消防局第三大隊", "9a5649", "edce91"),
        (192, 24, "南投縣竹山國民小學", "bdb6a7", "26251f"),
        (224, 24, "竹 山 游 泳", "c4d1d6", "555453"),
        (256, 25, "湯姆幼兒園", "a73933", "f7d47f"),
        (288, 25, "728", "de8c50", "fff4c3"),
        (320, 25, "POYA 寶雅", "af3056", "fff0e5"),
    ]:
        font = ImageFont.truetype(str(root / "NotoSansTC-Variable.ttf"), size)
        font.set_variation_by_axes([750])
        draw.rectangle((0, y, 351, y + 31), "#" + paper)
        draw.text((176, y + 14), words, font=font, anchor="mm", fill="#" + ink)
    draw.rectangle((352, 160, 383, 319), "#dcc796")
    font = ImageFont.truetype(str(root / "NotoSansTC-Variable.ttf"), 18)
    font.set_variation_by_axes([810])
    for i, ch in enumerate("國立竹山高級中學"):
        draw.text((368, 169 + i * 20), ch, font=font, anchor="mm", fill="#402d22")
    draw.rectangle((384, 0, 415, 191), "#383836")
    font = ImageFont.truetype(str(root / "NotoSansTC-Variable.ttf"), 26)
    font.set_variation_by_axes([725])
    for i, ch in enumerate("竹山國民中學"):
        draw.text((400, 14 + i * 32), ch, font=font, anchor="mm", fill="#eadcbc")
    draw.rectangle((384, 192, 415, 351), "#253970")
    for i, ch in enumerate("培真幼兒園"):
        draw.text((400, 206 + i * 32), ch, font=font, anchor="mm", fill="#f6ecbc")
    output = BytesIO()
    image.save(output, "WEBP", quality=92)
    world.materials["neighborhood"] = b64encode(output.getvalue()).decode("ascii")


def label(frame, x, z, w, y, h, bounds):
    a, b, c, d = bounds
    u, v, r, t = (a + 1) / 416, (b + 1) / 352, (c - 1) / 416, (d - 1) / 352
    frame.world.wall(frame.point(x - w / 2, z), frame.point(x + w / 2, z), y, y + h,
                     "ffffff", kind="neighborhood", uvs=[(u, t), (u, v), (r, v), (r, t)])


def disc(frame, x, z, y, r, color, count=12):
    for j in range(count):
        a, b = j * tau / count, (j + 1) * tau / count
        frame.face([(x, z, y), (x + r * cos(a), z, y + r * sin(a)),
                    (x + r * cos(b), z, y + r * sin(b))], color, True)


def rod(frame, x1, y1, x2, y2, z, width, color):
    normal = complex(y2 - y1, x1 - x2)
    offset = normal * (.5 * width / abs(normal))
    a, b = complex(x1, y1), complex(x2, y2)
    frame.face([(v.real, z, v.imag) for v in (a - offset, a + offset, b + offset, b - offset)], color, True)


def glazing(frame, x0, x1, z, low, high, count, glass, rim="444943"):
    frame.wall(x0, x1, z, low, high, glass)
    width = (x1 - x0) / count
    for i in range(count):
        x = x0 + width * i
        frame.wall(x, x + .071, z - .033, low, high, rim, detail=True)
        frame.face([(x + .074, z - .02, high - .17), (x + width - .032, z - .02, high - .17),
                    (x + width - .032, z - .02, high - .66), (x + .074, z - .02, high - .88)], "647377", True)
    frame.wall(x1 - .068, x1, z - .033, low, high, rim, detail=True)
    frame.wall(x0, x1, z - .04, high - .14, high, rim, detail=True)
    frame.wall(x0, x1, z - .04, low, low + .12, rim, detail=True)


def garden_bed(frame, x, z, length, width, height):
    frame.box(x, z, length, width, 0, height, "c4bda7", True)
    n = ceil(length / .41)
    for i in range(n):
        cx = x + (i + .5) * length / n - length / 2
        frame.box(cx, z, length / n, width * .79, height, height + .16 + .11 * sin(i * 1.7),
                  ("a7a43c", "babb4b", "e3ba46", "929938")[i % 4], detail=True)


def traffic_cone(f, x, z):
    f.box(x, z, .31, .36, 0, .065, "634234", detail=True)
    for i in range(7):
        a, b = i * tau / 7, (i + 1) * tau / 7
        for low, high, tint in ((.065, .4, "df5329"), (.4, .49, "f0dbc1"), (.49, .72, "e5582a")):
            f.face([(x + (.17 - .18 * y) * cos(t), z + (.17 - .18 * y) * sin(t), y)
                    for t, y in ((a, low), (a, high), (b, high), (b, low))], tint, True)


def cafe(world, nodes):
    road = view(world, nodes, 264, 337)
    drive = road.turn(1.21, 4.39, 1 - .33j)
    ground = plot(road, -21, 12.4, 3.23, 33.8, "a47559")
    world.slab(drive.point(0, -.58), drive.point(0, 26), 4.85, .043, "aaa8a1")
    for side in (-1, 1):
        world.slab(drive.point(2.38 * side, -.6), drive.point(2.38 * side, 26), .068, .056, "ecac3d")
    for i in range(1, 9):
        world.slab(drive.point(-2.36, i * 2), drive.point(2.36, i * 2), .028, .055, "797674", detail=True)
    for i in range(8):
        z = 3.42 + i * .21
        world.slab(road.point(-10.13, z), road.point(7.16, z), .026, .054, "8a654e", detail=True)
        for j in range(16):
            x = j * .44 - 1.86 + (i % 2) * .22
            world.slab(road.point(x, z), road.point(x, z + .214), .019, .055, "9a674a", detail=True)
    for i, x in enumerate((-4.11, -2.81, -1.3)):
        scooter(road.turn(x, 4.07, -.21 + 1j), ("514541", "343d46", "343537")[i])
    drive.box(-7.71, 18, 9.38, 14.2, 0, 8.8, "453e3b", True)
    drive.box(-3.09, 18, .46, 14.8, 0, 9.26, "e1dece", True)
    drive.box(-7.71, 17.98, 9.99, 15.16, 8.78, 9.16, "eee5d5")
    glazing(drive, -12.3, -3.36, 10.84, .02, 3.23, 7, "2e2c29", "2d2723")
    glazing(drive, -12.33, -3.36, 10.84, 4.35, 8.78, 12, "353744", "282b32")
    drive.box(-7.84, 10.64, 9.21, .52, 3.16, 4.47, "bb482e")
    label(drive, -6.44, 10.35, 5.94, 3.23, 1.17, (0, 0, 384, 64))
    drive.wall(-11.91, -3.5, 10.79, 4.48, 6.46, "9e3e2c")
    for j in range(11):
        x = -11.58 + j * .77
        drive.wall(x, x + .05, 10.74, 4.51, 8.65, "302c2a", detail=True)
    for j in range(21):
        a, b = (k / 24 * tau + .33 for k in (j, j + 1))
        rod(drive, -8.04 + 1.63 * cos(a), 6.34 + 1.63 * sin(a),
            -8.04 + 1.63 * cos(b), 6.34 + 1.63 * sin(b), 10.65, .067, "eee2d1")
    contour = [(-9.41, 6.19), (-8.89, 6.41), (-8.36, 7.39), (-8.06, 7.54), (-7.63, 7.23),
               (-7.52, 6.91), (-7.18, 6.65), (-7.34, 6.51), (-7.32, 6.16), (-7.74, 6), (-8.13, 5.38), (-7.66, 5.28)]
    for a, b in zip(contour, contour[1:]):
        rod(drive, *a, *b, 10.61, .071, "efe7db")
    drive.box(4.89, 19.47, 4.89, 14.72, 0, 8.54, "e2d8bf", True)
    drive.box(-.14, 19.45, 5.63, 14.72, 3.81, 8.54, "e6dfcc", True)
    world.slab(drive.point(-2.91, 19.45), drive.point(2.68, 19.45), 14.69, 3.81, "948d79")
    for i in range(5):
        x = -2.65 + i * .98
        drive.wall(x, x + .51, 12.06, 4.53, 7.06, "272b2c")
        drive.wall(x, x + .51, 12.04, 4.49, 4.6, "aeab96")
    drive.box(4.95, 11.8, 4.78, 1.02, 4.22, 8.12, "d9ad94")
    glazing(drive, 2.91, 7.05, 11.25, 4.49, 7.87, 4, "263137")
    glazing(drive, 2.96, 7.11, 12.04, .26, 3.78, 4, "303638")
    for x in (-2.78, 2.54, 7.03):
        drive.box(x, 12.51, .44, .62, 8.49, 9.98, "efe2ca")
    drive.box(2.13, 12.54, 10.24, .62, 9.91, 10.34, "e1dccd")
    drive.face([(2.74, 12.4, 9.83), (6.83, 12.4, 9.83), (4.1, 14.35, 9.11)], "c8562b")
    drive.box(-3.62, 20, 8.86, 8, 9.15, 13.53, "d2ccbb")
    glazing(drive, -7.74, .45, 15.97, 9.4, 13.15, 5, "415153")
    drive.box(-.52, 32, 11.3, 6.5, 0, 4.7, "9f9683", True)
    glazing(drive, -4.98, 4.61, 28.66, .47, 3.96, 4, "505c57")
    garden_bed(road, -5.78, 5.63, 5.93, .88, .81)
    road.box(-1.97, 4.76, .089, .097, 0, 3.81, "61503c", detail=True)
    for j in range(7):
        x = -1.97 + .77 * sin(j * 2.32)
        y = 3.58 + .53 * cos(j * 2.32)
        rod(road, -1.97, 1.87 + .21 * j, x, y, 4.76, .031, "5a4b36")
        for k in range(9):
            a = x + .27 * sin(k * 1.86)
            b = y + .27 * cos(k * 1.86)
            road.face([(x, 4.76, y), (a, 4.47 + .09 * k, b), (a + .071, 4.38 + .09 * k, b + .034)],
                      ("5c6331", "6d8c46", "477841")[k % 3], True)
    for x in (-4.88, -7.13):
        drive.box(x, 7.81, 1.28, .84, .69, .78, "c68e56", detail=True)
        for dx in (-.47, .47):
            drive.box(x + dx, 7.81, .076, .71, 0, .7, "705039", detail=True)
            drive.box(x + dx, 6.82, .48, .51, .37, .48, "c18d57", detail=True)
            drive.box(x + dx, 6.6, .5, .08, .1, .89, "936842", detail=True)
    for x in (-9, -9.8, -10.54):
        planter(drive, x, 9.46, .51)
    for x in (1.91, -2.13):
        drive.box(x, 14.63, .21, .17, .07, 2.55, "544b42", True)
        drive.wall(x - .24, x + .25, 14.52, 1.71, 2.42, "dccdb2")
    for i in range(3):
        garden_bed(drive.turn(3.25, i * 3.84 + 2.15, -1j), 0, 0, 3.84, .78, .52 + .23 * i)
    drive.box(5.66, 6.23, .28, 11.46, .02, 1.2, "c7bea8", True)
    drive.box(6.24, .74, 1.34, .24, .33, .48, "cb3727", detail=True)
    for x in (5.67, 6.79):
        drive.box(x, .74, .15, .15, 0, .89, "c82b1f", detail=True)
    road.box(4.69, 6.23, .14, .17, .02, 3.03, "a6a7a3")
    road.box(7.11, 6.23, 4.93, .15, 2.91, 3.05, "a6a7a3")
    for dx in (4.21, 4.78):
        road.box(dx, 6.07, .13, .16, 0, .78, "b82625")
        road.box(dx + .37, 6.07, .83, .14, .76, .88, "ba2720")
    drive.box(.11, 5.41, .45, .44, .06, .14, "4c3c36")
    for i in range(3):
        r = .33 - i * .09
        drive.box(.11, 5.41, r, r, .14 + i * .21, .35 + i * .21, "dc3727" if i != 1 else "e7dfcd")
    for i in range(6):
        plant(road, "Canopy", 10.12 + i * 3.21, 25.76 + i % 3 * 2.72, 1.16 + .22 * cos(i))
        plant(road, "Hedge", 9.41 + i * 2.83, 19.46, 2.06)
    return ground


def yu_ying_wall(world, nodes):
    road = view(world, nodes, 72, 139)
    lot = plot(road, -11.5, 2.87, 3.38, 14.2, "a39e88")
    road.box(-3.83, 5.81, 13.72, 4.46, 0, .17, "6b675b", True)
    road.box(-4.28, 10.73, 13.86, 7.46, .02, .88, "96604a", True)
    for i in range(6):
        road.wall(-3.5, 2.63, 6.984, .28 + .102 * i, .291 + .102 * i, "b77b62", detail=True)
    road.box(-4.33, 10.76, 13.51, 7.53, .87, .97, "739041")
    road.face([(-11, 7, .95), (2.47, 7, .95), (2.11, 13.8, 1.67), (-10.41, 13.8, 2.08)], "85a548")
    for x, z, r, height in [(-2.03, 6.23, 1.33, 4.19), (-2.31, 6.4, .91, 4.68),
                            (-1.11, 6.61, .84, 3.84), (2.02, 9.46, 1.26, 4.65)]:
        road.box(x, z, .16, .17, .08, 1.61, "594734")
        for j in range(8):
            a, b = j * tau / 8, (j + 1) * tau / 8
            p = (x + .69 * r * cos(a), z + .57 * r * sin(a), height - 2.02 + .18 * sin(3 * a))
            q = (x + .69 * r * cos(b), z + .57 * r * sin(b), height - 2.02 + .18 * sin(3 * b))
            road.face([p, q, (x - .17, z, height)], "315729" if j % 2 else "506e35")
            road.face([q, p, (x, z, 1.07)], "2e4c25")
            road.face([p, q, (x + .78 * r * cos(a), z + .57 * r * sin(a), height - .92)],
                      "3d622e" if j % 2 else "274827", True)
    for x in (-5.84, -3.37, -.92):
        road.box(x, 6.95, 2.41, .54, .26, 1.16, "858272")
        road.wall(x - .98, x + .98, 6.66, .51, 1.04, "c9bd9e")
        road.box(x - 1.23, 6.98, .23, .73, .16, 1.41, "ada58d")
    road.box(-4.18, 7.1, .59, .48, 1.14, 1.81, "8d826f")
    road.wall(-4.34, -4.04, 6.83, 1.22, 1.69, "544e44")
    altar = road.turn(2.51, 5.84)
    altar.box(0, 0, 1.59, .74, .17, .36, "675b4b", True)
    altar.box(0, .08, 1.3, .17, .74, 1.95, "6b3327", True)
    altar.wall(-.56, .56, -.05, .84, 1.76, "362422")
    altar.wall(-.51, .51, -.08, .94, 1.68, "794839")
    for i in range(-7, 8):
        x = i * .062
        altar.wall(x, x + .017, -.1, .99, 1.6, "a36f51", detail=True)
    for x in (-.62, .62):
        altar.box(x, 0, .146, .255, .32, 2.11, "ccb18e", True)
    altar.box(0, -.04, 1.24, .19, .71, .85, "c1ac89")
    altar.box(0, -.06, 1.64, .53, 1.94, 2.15, "aa3424")
    for a, b in zip([-1, -.79, -.45, .45, .79], [-.79, -.45, .45, .79, 1]):
        for sign in (-1, 1):
            altar.face([(a, sign * .61, 2.11 + .21 * a ** 6), (b, sign * .61, 2.11 + .21 * b ** 6),
                        (b * .72, 0, 2.43), (a * .72, 0, 2.43)], "386849")
    for i in range(-10, 11):
        x = i * .096
        y = 2.113 + .219 * x ** 6
        altar.face([(x, -.63, y), (x + .052, -.63, y), (.72 * x + .05, 0, 2.47),
                    (.72 * x, 0, 2.47)], "7e9e68", True)
        disc(altar, x + .026, -.637, y, .036, "98ac74", 6)
    altar.box(0, 0, 1.74, .14, 2.4, 2.54, "45734e")
    altar.box(1.05, .03, .06, .07, .11, 1.8, "635b52")
    altar.wall(.93, 1.19, -.04, .94, 1.7, "dfc997")
    for i, x in enumerate((-4.36, -3.31, -2.14, -.48, 1.22, 2.72)):
        pot = road.turn(x, 4.85 + .062 * i)
        for y, h, w, tint in [(.18, .39, .34, "467668"), (.38, .44, .41, "c7c9ad"), (.44, .5, .41, "57856b")]:
            pot.box(0, 0, w, w, y, h, tint, detail=True)
        for k in range(-2, 3):
            rod(pot, 0, .48, .087 * k, .76 + .11 * sin(k), -.02, .047, "4e742b")
            disc(pot, .09 * k, -.05, .74 + .11 * sin(k), .069, ("cc5939", "cc497d", "e6a53c", "669139")[i % 4], 6)
    road.box(3.33, 4.54, .49, .67, .24, 1.71, "9cafa6", True)
    road.box(3.33, 4.54, .73, .74, 0, .27, "453c2c")
    for i in range(3):
        road.wall(3.09, 3.17, 4.193, .51 + i * .33, .68 + i * .33, "ec7542")
    road.box(-1.4, 4.39, .29, .34, 0, .12, "9f5349")
    road.face([(-1.55, 4.39, .11), (-1.25, 4.39, .11), (-1.4, 4.39, .62)], "e48487")
    world.slab(road.point(-10.3, 3.07), road.point(3.28, 3.07), .047, .027, "d54e52", detail=True)
    road.box(-2.91, 17.71, 9.62, 5.41, 0, 3.44, "c9c1a4", True)
    road.face([(-7.82, 14.99, 3.39), (-2.9, 14.99, 5.06), (2.01, 14.99, 3.39)], "c9c1a4")
    for x in (-8.14, 2.26):
        road.face([(x, 14.71, 3.33), (-2.9, 14.71, 5.11), (-2.9, 20.7, 5.11), (x, 20.7, 3.33)], "7c3930")
        road.face([(x, 14.71, 3.33), (-2.9, 14.71, 5.11), (-2.9, 14.71, 5.24), (x, 14.71, 3.46)], "844136")
    for x in (-6.3, -4.66, -2.8):
        road.wall(x, x + .82, 14.97, 1.61, 2.24, "5c5146")
    for x in (-1.27, .04):
        road.box(x, 14.84, .82, .28, 2.56, 3.19, "e3dacd")
        disc(road, x, 14.68, 2.87, .227, "706961")
    road.box(-13.6, 20.44, 9.86, 11.1, 0, 10.3, "bba985", True)
    road.box(-13.46, 20.44, 9.23, 10.67, 10.3, 11.16, "85755a")
    for h in (3.26, 6.48, 9.63):
        glazing(road, -18.03, -9.2, 14.86, h - 1.71, h - .21, 7, "514841")
        road.box(-13.6, 14.73, 9.34, .41, h - .24, h + .18, "ab5041")
    road.box(-.19, 13.58, .16, .16, 0, 7.12, "666453", True)
    for i in range(4):
        rod(road, -.21, 6.38 - i * .22, 14.61, 8.52 - i * .39, 13.58, .031, "504b42")
    shed = road.turn(8.38, 8, 1j)
    shed.box(-3.74, 3.64, 15.36, 7, 0, 8.16, "807e73", True)
    shed.wall(-11.42, 3.94, .1, 5.4, 6.2, "a05642")
    shed.wall(-11.42, 3.94, .08, 6.27, 8.23, "adaca0")
    for k in range(4):
        x = -10.77 + k * 3.78
        shed.wall(x, x + 1.38, .03, 3.44, 4.12, "414139")
    return [lot, plot(road, -18.61, 2.01, 14.61, 20.73, "90887e"),
            plot(shed, -11.42, 3.9, .09, 7.07, "787368")]


def fude_lane(world, nodes):
    view_axis = view(world, nodes, 95, 307)
    gate = view_axis.turn(-.83, 6.58)
    for x in (-2.89, 2.89):
        gate.box(x, 0, .42, .44, .02, .34, "aaa28b", True)
        gate.box(x, 0, .197, .24, .31, 4.14, "a54241", True)
        gate.box(x * .78, 0, .157, .16, 4.03, 5.68, "a54241")
        for i in range(13):
            gate.wall(x - .038, x + .038, -.137, 1.87 + i * .147, 1.96 + i * .147, "66322b", detail=True)
    gate.box(0, 0, 6.8, .21, 3.98, 4.15, "b2453c")
    for i in range(-9, 9):
        x = i * .34
        rod(gate, x, 5.38 + .069 * x * x, x + .34, 5.38 + .069 * (x + .34) ** 2, .02, .142, "ac3732")
    for i, x in enumerate((-1.22, 0, 1.22)):
        gate.box(x, 0, .96, .09, 4.21, 5.17, "70594b")
        label(gate, x, -.074, .9, 4.24, .89, (i * 128 + 32, 64, i * 128 + 96, 128))
        for side in (-.31, .31):
            gate.wall(x + side, x + side + .025, 0, 5.14, 5.38 + .07 * (x + side) ** 2, "373632")
    for x in (-.22, 0, .22):
        disc(gate, x, -.02, 5.64, .205, "c6c197")
    gate.tree(-3.14, -.32, .284, 1.28)
    house = view_axis.turn(3.09, 6.23)
    house.box(3.41, 8.67, 7.23, 12.6, 0, 10.22, "af725f", True)
    house.box(3.41, 1.31, 7.23, 2.63, 3.31, 10.22, "b97863", True)
    for x in (.02, 2.15, 6.73):
        house.box(x, .31, .42, .64, 0, 3.52, "a56855", True)
    house.wall(.16, 6.64, 2.31, .06, 3.25, "272628")
    glazing(house, .26, 2.01, 2.25, .08, 2.68, 2, "554a3f", "b7a687")
    for i in range(13):
        house.wall(2.51, 6.51, 2.25, .24 * i, .24 * i + .024, "393b43", detail=True)
    for x in (.21, 3.08):
        glazing(house, x, x + 2.37, -.041, 4.67, 6.36, 3, "758c89")
        glazing(house, x, x + 2.37, -.041, 7.54, 9.52, 3, "6e8581")
    for i in range(12):
        house.wall(-.17, 6.88, -.025, 3.42 + .095 * i, 3.433 + .095 * i, "834d43", detail=True)
    for x in range(35):
        house.wall(x * .19, x * .19 + .017, -.031, 3.35, 4.55, "834d43", detail=True)
    side = house.turn(-.23, 7.34, 1j)
    for x in (-4.2, -.7, 2.67):
        glazing(side, x - 1.12, x + 1.14, 0, 1.1, 2.63, 3, "53493d")
        side.face([(x - 1.18, 0, 3.17), (x + 1.18, 0, 3.17), (x + 1.18, -.67, 2.84),
                   (x - 1.18, -.67, 2.84)], "548452")
    back = view_axis.turn(-3.57, 31.44)
    back.box(0, 2.33, 4.36, 4.25, 0, 2.65, "91463b", True)
    back.wall(-1.81, 1.81, .19, .1, 2.41, "372621")
    for side in (-1, 1):
        back.box(side * 1.97, -.44, .18, .18, 0, 2.66, "b33425", True)
        back.face([(0, -.91, 3.4), (side * 2.39, -.91, 2.63), (side * 2.39, 4.83, 2.63), (0, 4.83, 3.4)], "a14130")
    plant(back, "Canopy", 3.1, 4.22, 1.57)
    plant(back, "Canopy", -3.81, 4.12, 1.68)
    wing = view_axis.turn(-7.89, 20.96, -1j)
    wing.box(0, 3.21, 19.21, 6.33, 0, 9.45, "d4aba1", True)
    for j in range(5):
        x = j * 3.6 - 8.82
        glazing(wing, x, x + 2.03, .014, 1.36, 2.35, 3, "413d36")
        glazing(wing, x, x + 2.03, .014, 4.16, 5.55, 2, "63524a")
        glazing(wing, x, x + 2.03, .014, 7.58, 8.77, 2, "63524a")
        wing.box(x, -.21, .8, .48, 2.74, 3.28, "d2cabc", detail=True)
        disc(wing, x, -.47, 3, .217, "837963")
    wing.wall(-9.48, 9.48, -.014, 3.45, 3.67, "987763")
    far = view_axis.turn(.83, 24.34, 1j)
    far.box(0, 3.45, 16, 6.81, 0, 8.37, "b2a997", True)
    for j in range(4):
        x = -7.7 + j * 3.9
        glazing(far, x, x + 3.16, 0, .39, 2.78, 3, "403c35")
        glazing(far, x, x + 3.16, 0, 4.61, 6.86, 3, "4e534d")
        far.face([(x, 0, 3.48), (x + 3.16, 0, 3.48), (x + 3.16, -.39, 2.96),
                  (x, -.39, 2.96)], "647f54")
    for i, z in enumerate((13.96, 18.56, 23.4)):
        hatchback(view_axis.turn(-5.18 - .57 * i, z, -1), ("c7c6bd", "4d5451", "6e7875")[i])
    scooter(view_axis.turn(3.16, 5.27, -1j), "c47b83")
    scooter(house.turn(4.2, 1.32, -.89 + .24j), "abafb1")
    for dx in (-4.07, -3.85):
        planter(view_axis, dx, 8.12 + (dx + 4) * 3, .29)
    for j in range(5):
        world.slab(view_axis.point(-4.03, 5.32 + j * .084), view_axis.point(2.57, 5.32 + j * .084),
                   .041, .038, "453f37", detail=True)
    return [plot(house, -.25, 7.16, -.41, 15.1, "8b8279"), plot(back, -2.33, 2.43, -.64, 4.5, "8e867d"),
            plot(wing, -9.69, 9.68, -2.33, 6.4, "867f77"), plot(far, -8.2, 8.24, -.14, 6.96, "948e83")]


def court_wall(frame, left, right):
    frame.box((left + right) / 2, 0, right - left, .19, 0, 2.09, "993625", True)
    frame.wall(left, right, -.119, 0, .32, "e4ddcd")
    frame.box((left + right) / 2, 0, right - left, .28, 1.96, 2.12, "e2dac7")
    for y in (2.16, 3.17, 4.23):
        frame.wall(left, right, -.072, y, y + .052, "4a8545")
    count = ceil((right - left) / 1.76)
    for i in range(count + 1):
        x = left + (right - left) * i / count
        frame.box(x, 0, .056, .074, 2.09, 4.27, "468044")
        if i % 2 == 0:
            frame.wall(x - .091, x + .091, -.151, .24, 2.05, "dcd6c3", detail=True)
    for i in range(17):
        y = .39 + .091 * i
        frame.wall(left, right, -.142, y, y + .013, "c4775c", detail=True)
        for j in range(-16, 16):
            x = j * .41 + (i % 2) * .2
            frame.wall(x, x + .014, -.139, y, y + .09, "b45847", detail=True)
    for u in (-1, 1):
        for i in range(-54, 55):
            x = i * .16
            rod(frame, x, 2.13, x + u * 2.06, 4.19, .018, .013, "678264")


def school_court(world, nodes):
    court = view(world, nodes, 12, 40.3)
    flank = court.turn(-21.38, 64.12, 1j)
    court_wall(court.turn(0, 4.95), -21.49, 23.37)
    court_wall(flank, -33.73, 59.16)
    court.wall(-11.25, .91, 4.804, .33, 1.95, "7d3329", detail=True)
    court.box(-.92, 49.2, 36.9, 83.6, 6.31, 6.57, "8e8b74")
    world.slab(court.point(-19.47, 49.2), court.point(17.62, 49.2), 83.5, 6.31, "635f4d")
    world.slab(court.point(-20.91, 49.2), court.point(19.1, 49.2), 88, .023, "557456")
    for i in range(15):
        z = 8.54 + i * 5.83
        court.box(-.94, z, 37.63, .26, 5.92, 6.31, "174965")
        for x in (-19.06, -5.53, 6.26, 17.12):
            court.box(x, z, .33, .4, 0, 6.19, "247294", True)
            court.box(x, z, .45, .5, 0, 2.76, "215485")
            for sign in (-1, 1):
                rod(court, x, 4.17, x + sign * 1.7, 6.13, z, .16, "164768")
    for x in range(-19, 18):
        world.slab(court.point(x, 7.53), court.point(x, 90.92), .114, 6.269, "373c38", detail=True)
    for x in (-19.06, -5.53, 6.26, 17.12):
        edge = court.turn(x, 64.12, 1j)
        edge.wall(-26.48, 56.59, 0, 3.74, 3.89, "347d90")
        edge.wall(-26.48, 56.59, 0, 5.91, 6.18, "225773")
        for i in range(14):
            a = -26.04 + i * 5.83
            rod(edge, a, 3.87, a + 5.82, 6.1, -.22, .103, "377b93")
            rod(edge, a, 6.1, a + 5.82, 3.87, -.23, .103, "498598")
    for z in (20.94, 38.43, 55.92, 73.41):
        for x in (-12.54, .36, 11.7):
            court.wall(x - .99, x + .99, z, 2.96, 4.06, "d7d5bf")
            court.wall(x - .37, x + .37, z - .03, 3.11, 3.16, "af5134", detail=True)
            court.wall(x - .051, x + .051, z, 4.03, 6.17, "5e645f")
            world.slab(court.point(x - 5.6, z), court.point(x + 5.6, z), .102, .039, "e6e3d3", detail=True)
    for z in (13, 29, 48, 64, 86):
        plant(court, "Canopy", 21.21, z, 1 + .14 * sin(z))
    court.face([(-.02, 5.42, 5.13), (3.44, 5.49, 5.11), (3.05, 5.55, 3.72), (.11, 5.58, 3.82)], "999889")
    for x, radius in [(2.44, .491), (3.82, .32)]:
        court.box(x, 4.44, .082, .084, 0, 2.31, "bebfb3", True)
        for i in range(4):
            court.wall(x - .044, x + .045, 4.381, .13 + i * .37, .28 + i * .37, "be322e")
        disc(court, x, 4.4, 2.51, radius, "b64932", 20)
        disc(court, x, 4.366, 2.51, radius - .036, "839197", 20)
        court.wall(x - radius * .69, x + radius * .69, 4.312, 2.31, 2.52, "997d66", detail=True)
        for j in range(-2, 3):
            u = x + radius * j * .25
            court.wall(u, u + .058, 4.271, 2.39, 2.51, "474d4a", detail=True)
        court.wall(x - radius * .47, x + radius * .57, 4.27, 2.54, 2.61, "e2d1b1", detail=True)
    flank.box(.82, -.58, .115, .12, 0, 8.4, "c5c4b4", True)
    flank.wall(.48, .96, -.65, .94, 1.88, "d69051", detail=True)
    flank.wall(.52, .93, -.67, 1.11, 1.85, "e4c299", detail=True)
    scooter(flank.turn(.01, -.74, 1j), "3a3a3a")
    return plot(court, -22, 23.82, 3.78, 97.93, "827467")


def daycare(world, nodes):
    lane = view(world, nodes, 38, 220)
    lot = plot(lane, -16.23, 8.83, 4.63, 15.47, "9d8e79")
    frame = lane.turn(-.26, 6.08, 1 + .032j)
    frame.box(-4.13, 8.08, 19.08, 2.24, 0, 3.46, "98516e", True)
    for i in range(10):
        x = i * 1.88 - 13.37
        glazing(frame, x, x + 1.48, 6.93, .68, 2.73, 2, "343343", "a88e95")
    frame.box(-3.23, 4.03, 21.48, 8.64, 4.1, 4.25, "4a714e")
    world.slab(frame.point(-13.92, 4), frame.point(7.43, 4), 8.61, 4.09, "3d3e46")
    for x in (-13.33, -8.37, -2.33, 1.46, 6.63):
        frame.box(x, .68, .132, .137, 0, 4.14, "265540", True)
    for i in range(22):
        a, b = -13.81 + i * .97, -12.84 + i * .97
        zs = (-.25 - .09 * sin(i), -.25 - .09 * sin(i + 1))
        low = (2.96 + .08 * sin(i * .71), 2.96 + .08 * sin((i + 1) * .71))
        frame.face([(a, zs[0], low[0]), (a, -.26, 4.11), (b, -.26, 4.11), (b, zs[1], low[1])],
                   ("1a70bb", "1876c8", "1c7ace")[i % 3])
        frame.wall(a, b, -.38, 4.12, 4.2, "345b4e")
    frame.box(-3.26, 0, 20.12, .24, 0, 1.56, "eac453", True)
    for i in range(-42, 42):
        x = i * .137
        frame.wall(x, x + .089, -.148, .05 + .03 * sin(i), .36, "c98d39", detail=True)
        frame.wall(x, x + .011, 0, 1.55, 2, "9d9079", detail=True)
    for i in range(4):
        frame.wall(-5.74, 5.74, -.032, 1.59 + .13 * i, 1.61 + .13 * i, "b7b5ac", detail=True)
    for i in range(3):
        x = -4.69 + 3.39 * i
        frame.wall(x, x + 3.38, -.17, .32, 1.49, "ffe8a1")
        label(frame, x + 2.4, -.21, 1.67, 1.04, .36, (128 * i, 128, 128 * (i + 1), 160))
        for j in range(10):
            a = x + .18 + j % 5 * .257
            y = .88 + j // 5 * .241 - i * .165
            frame.wall(a, a + .217, -.206, y, y + .202, ("a9bbaa", "bc846c", "ced3c5", "9a9795")[j % 4], detail=True)
        for dx, y in [(0, .76), (.23, .95)]:
            for k in range(5):
                disc(frame, x + dx + .094 * sin(k * tau / 5), -.243, y + .094 * cos(k * tau / 5), .088, "c47341", 6)
            disc(frame, x + dx, -.267, y, .066, "e9b952", 6)
    for x in (-4.67, 5.21):
        disc(frame, x, -.277, 1.04, .22, "ce8a32")
        for dx in (-.145, .145):
            disc(frame, x + dx, -.272, 1.21, .081, "96552b", 7)
            disc(frame, x + .48 * dx, -.292, 1.08, .024, "443e32", 6)
        frame.wall(x - .14, x + .14, -.26, .48, .92, "398678")
    for i, color in enumerate(("cc6876", "e8b83d", "539783", "c95340")):
        frame.box(2.22 + i * .79, 2.2, .74, .73, .1, 2.34 + .15 * cos(i), color)
    disc(frame, -3.42, .33, 2.24, .3, "adb4aa")
    for k in range(3):
        rod(frame, -3.42, 2.24, -3.42 + .26 * sin(k * tau / 3), 2.24 + .26 * cos(k * tau / 3), .29, .084, "6c7777")
    return lot


def covered_market(world, nodes):
    aisle = view(world, nodes, 109, 224).turn(.64, 4.25, 1 + .15j)
    for side in (-1, 1):
        x = side * (2.07 if side < 0 else 5.76)
        aisle.face([(x, -.76, 4.29), (0, -.76, 6.31), (0, 17.43, 6.31), (x, 17.43, 4.29)], "a6957a")
        for k in range(5):
            u = (k + .26) / 5
            y = 6.28 - 2.02 * u
            aisle.world.wall(aisle.point(x * u, -.77), aisle.point(x * u, 17.44), y - .09, y, "51443a", detail=True)
        for j in range(6):
            z = j * 3.39
            rod(aisle, 0, 6.25, x, 4.24, z, .113, "473127")
            rod(aisle, 0, 5.89, x, 3.99, z, .084, "593f38")
            for i in range(9):
                a = i / 9
                b = (i + 1) / 9
                rod(aisle, a * x, 6.24 - 2 * a, b * x, 5.87 - 1.9 * b, z, .035, "594033")
            aisle.box(x * .97, z, .14, .15, 0, 4.33, "66483b", True)
    aisle.wall(-1.88, 5.48, 17.26, 3.99, 4.28, "655854")
    aisle.face([(-1.88, 17.26, 4.27), (0, 17.26, 6.22), (5.48, 17.26, 4.27)], "736654")
    for j in range(5):
        z = 2.16 + j * 3.42
        aisle.wall(.19, .243, z, 4.58, 5.94, "4e4234", detail=True)
        aisle.box(.21, z, 1.7, .164, 4.5, 4.6, "fffbe4", detail=True)
    aisle.wall(-2.13, -1.92, 1.3, .1, 3.3, "786645")
    wall = aisle.turn(-2.32, 3.19, -1j)
    wall.box(0, 0, 5.77, .28, 0, 3.23, "7d7160", True)
    for j in range(5):
        x = -2.7 + j * 1.12
        wall.wall(x, x + 1.06, -.182, .94, 2.36, "aaa08b")
        wall.wall(x + .72, x + .78, -.207, 1.49, 1.68, "44392e")
        wall.wall(x, x + 1.06, -.184, 2.54, 3.06, "715a47")
        wall.box(x + .51, -.27, 1.11, .31, .79, .91, "b2997f", detail=True)
    aisle.wall(-2.47, -1.91, 1.71, .17, 2.14, "a49c8d")
    aisle.wall(-2.45, -1.91, 1.68, 1.17, 1.24, "615445")
    kitchen = aisle.turn(5.53, 7.16, 1j)
    garden(aisle, 3.81, 7.81, 3.78, 15.57, "726455")
    kitchen.wall(-6.84, 7.08, 0, .09, 4.23, "9a664f", solid=True)
    for j in range(24):
        h = 1.93 + .092 * j
        kitchen.wall(-6.81, 7.06, -.029, h, h + .017, "b58368", detail=True)
        for k in range(-8, 9):
            x = k * .57 + (j % 2) * .275
            kitchen.wall(x, x + .015, -.034, h, h + .093, "785743", detail=True)
    for x in (-5.1, -1.28, 1.56, 5.35):
        kitchen.box(x, -.089, .21, .28, 0, 4.24, "96897a", True)
    kitchen.wall(1.77, 5.19, -.07, 0, 2.33, "787f82")
    for i in range(17):
        kitchen.wall(1.81, 5.16, -.09, .19 + i * .123, .215 + i * .123, "626d73", detail=True)
    kitchen.wall(-4.88, 1.41, -.08, .08, 2.15, "5c3b2f")
    for j in range(4):
        x = -4.79 + j * 1.47
        kitchen.wall(x, x + 1.33, -.13, .25, 2.04, ("7b5847", "58473a")[j % 2])
        kitchen.wall(x + .25, x + .72, -.147, 1.44, 1.94, ("d0a39c", "c88e63")[j % 2], detail=True)
        kitchen.box(x + .44, -.58, 1.4, .75, .1, .91, "827263", True)
        kitchen.box(x + .44, -.63, 1.42, .86, .93, 1.01, "b4ada0", detail=True)
    kitchen.wall(-5.09, 1.32, -.21, 1.17, 1.23, "91714f", detail=True)
    for j in range(9):
        x = -4.32 + .61 * j
        kitchen.box(x, -.63, .19, .31, 1, 1.17 + .08 * cos(j), ("b3875c", "9c4b2e", "d4c1a1")[j % 3], detail=True)
    for x in (-3.68, -2.41, -.43, .59):
        kitchen.box(x, -1.38, .48, .43, .41, .49, "ad5144", detail=True)
        for u in (-.18, .18):
            kitchen.box(x + u, -1.38, .057, .38, 0, .41, "9c4743", detail=True)
    for x in (1.52, 4.22):
        kitchen.box(x, -1.61, 1.48, .78, .11, .79, "6c695f", True)
        kitchen.box(x, -1.61, 1.52, .81, .79, .88, "b9aea1", detail=True)
        for i in range(4):
            u = x - .49 + i * .31
            kitchen.box(u, -1.61, .29, .31, .89, 1.16 + .11 * sin(i), "a29d94", detail=True)
    kitchen.box(-2.67, -2.39, 6.19, .088, .48, .536, "7f715c")
    kitchen.box(-2.67, -2.39, 6.19, .088, 1.2, 1.26, "8b806c")
    for j in range(22):
        x = j * .28 - 5.67
        kitchen.wall(x, x + .031, -2.41, .24, 1.24, "6a5f4f", detail=True)
    kitchen.wall(-1.36, -.62, -2.46, .48, 1.26, "aa4544", detail=True)
    kitchen.wall(-1.16, -.74, -2.47, .67, 1.12, "dfc7b3", detail=True)
    kitchen.box(-.14, -3.01, .16, .214, 0, 5.25, "888273", True)
    for i in range(2):
        h = 2.06 + .56 * i
        kitchen.box(-.14, -3.12, .32, .258, h, h + .4, "948b80", detail=True)
        kitchen.wall(-.25, -.021, -3.271, h + .08, h + .29, "66655e", detail=True)
        disc(kitchen, -.14, -3.31, h + .187, .075, "aaa8a2")
    for j in range(3):
        rod(kitchen, -.15, 3.63 + j * .08, 1.27 + j * .61, 4.92, -3.04, .026, "343131")
    kitchen.box(3.02, -1.12, 2.56, .09, 3.84, 3.94, "e0dac9", detail=True)
    for side in (-1, 1):
        panel = aisle.turn(3.77, 3.07 + side * 1.44)
        panel.box(0, 0, 2.65, .126, 0, 3.38, "725642", True)
        panel.wall(-1.18, 1.2, -.078, .95, 3.13, "927a5f")
        for j in range(9):
            panel.wall(-1.22, 1.23, -.098, 1.08 + j * .214, 1.1 + j * .214, "695040", detail=True)
        vendor(panel, .68, -.5, "845d39", True)
    for i in range(4):
        z = 5.86 + 3.34 * i
        wall = aisle.turn(-2.13, z, -1j)
        wall.wall(-1.69, 1.69, -.02, .17, 2.96, "948672")
        wall.wall(-1.68, 1.68, -.07, .78, 1.94, "5a4c3e")
        wall.box(0, -.082, 3.28, .242, .87, .98, "ad9e85")
        for x in (-1.51, -.32, 1.17):
            wall.wall(x, x + .066, -.1, .15, 2.95, "594a3a")
    for side in (-1, 1):
        truss = aisle.turn(side * .11, -.11)
        for step in range(4):
            x = (step + .15) * side * .37
            y = 6.23 - abs(x) * (.94 if side < 0 else .33)
            truss.face([(x, 0, y), (x, 16.81, y), (x + .05, 16.81, y), (x + .05, 0, y)],
                       "574a41", True)
    for j in range(6):
        z = 13.71 + j * .64
        aisle.box(.06, z, 3.81, .14, 4.03, 4.14, "6a655e", detail=True)
    counter = aisle.turn(2.43, 1.52)
    for j in range(3):
        x = .13 + .65 * j
        counter.wall(x, x + .61, 0, 1.47, 3.04, "877965", detail=True)
        for k in range(5):
            u = x + .12 * k
            counter.wall(u, u + .023, -.021, 1.48, 3.04, "aea493", detail=True)
    counter.wall(.79, 1.24, -.04, 1.78, 2.61, "d39546", detail=True)
    disc(counter, 1.01, -.057, 2.23, .144, "a94224")
    counter.box(.72, -.21, 1.21, .38, 1.13, 1.19, "b8aa90", detail=True)
    for x in (.27, .62, .99):
        counter.box(x, -.24, .27, .32, 1.19, 1.36, "ded4c1", detail=True)
    scooter(aisle.turn(2.99, .23, 1j), "35373a")
    world.slab(aisle.point(0, -.1), aisle.point(0, 17.3), 3.68, .031, "696359")
    return bounds(aisle, -1.88, 6.45, -.28, 17.43)


def entrance(world, nodes):
    drive = view(world, nodes, 262, 257)
    drive.box(6.45, 16.17, 6.46, 8.26, 0, 8.16, "d9d9d4", True)
    drive.box(7.52, 16.53, 4.72, 7.56, 8.14, 12.3, "cbc9c4", True)
    for i in range(4):
        y = 1.1 + i * 2.8
        glazing(drive, 5.4, 9.36, 12.0 if i < 3 else 12.73, y, y + 1.32, 4, "5d7074", "e1e5e4")
    drive.box(4, 14.14, 1.84, 4.92, 0, 6.58, "f1ede4")
    drive.wall(3.66, 4.93, 11.64, 4.28, 5.34, "717f89")
    side = drive.turn(3.17, 16.33, 1j)
    for i in range(3):
        glazing(side, -3.42, .05, 0, .94 + i * 2.74, 2.42 + i * 2.74, 3, "566266", "deded9")
        drive.box(7.26, 12, 4.6, .34, .69 + i * 2.8, .84 + i * 2.8, "b7b9b5")
    drive.box(7.41, 17.49, 5.54, 5.87, 12.3, 15.27, "efeee8")
    for x in (5.21, 7.19, 9.17):
        glazing(drive, x-.47, x+.47, 14.51, 13.17, 14.75, 2, "68777f", "d3d6d5")
    drive.box(7.41, 17.43, 5.69, 5.97, 15.27, 15.48, "e0e1dd")
    drive.wall(1.91, 10.47, 8.63, .0, .87, "999887", True)
    for x in (-7.14, 1.8, 4.66):
        drive.box(x, 8.61, .46, .44, 0, 1.94, "c4bdb0", True)
        drive.box(x, 8.59, .53, .56, 1.94, 2.08, "7b7369")
    for i in range(36):
        x = 2.22 + i * .233
        drive.wall(x, x + .051, 8.54, .84, 1.71, "444e4d", detail=True)
    drive.wall(2.18, 10.45, 8.53, 1.45, 1.51, "465155")
    for left, count in ((-6.95, 1), (-1.25, 6)):
        for j in range(count):
            x = left + j * .46
            rod(drive, x, .16, x + .46, 1.46, 8.63, .044, "777972")
            rod(drive, x + .46, .16, x, 1.46, 8.63, .045, "949890")
            drive.wall(x - .016, x + .058, 8.59, .12, 1.51, "766e64")
    for side in (-1, 1):
        for i in range(6):
            x = -3.91 + 1.77 * i
            a = max(-3.8, x - 1.28)
            b = min(5.72, x + 1.28)
            y, z = (5.74 + side * (v - x) for v in (a, b))
            world.slab(drive.point(a, y), drive.point(b, z), .079, .039, "e3b353")
    for a, b in [((-3.83, 4.48), (5.72, 4.48)), ((5.72, 4.48), (5.72, 7.02)),
                 ((5.72, 7.02), (-3.83, 7.02)), ((-3.83, 7.02), (-3.83, 4.48))]:
        world.slab(drive.point(*a), drive.point(*b), .085, .04, "dfb257")
    for i in range(5):
        plant(drive, "Canopy", -8.49 - i * 1.78, 9.13 + .71 * i, 1.21 + .18 * cos(i))
        plant(drive, "Hedge", -7.75 - i * 1.68, 7.28, 1.23)
    for j in range(4):
        plant(drive, "Canopy", -3.6 + j * 2.27, 39, 1.22)
    for j in range(5):
        z = 14.54 + 2.61 * j
        hatchback(drive.turn(-8.76, z, 1j), ("777d82", "e2e0d6", "444946", "c4bfb6", "898f85")[j])
        world.slab(drive.point(-11.22, z - 1.27), drive.point(-6.21, z - 1.27), .07, .041, "e9e8da")
    for j in range(4):
        scooter(drive.turn(-10.31 + .86 * j, 11.48, -.88 - .33j), ("474b48", "823329", "322f30", "405565")[j])
    hatchback(drive.turn(3.52, 6.32, -.63 + 1j), "262e33", True)
    plant(drive, "Canopy", .94, 11.09, .63)
    drive.box(5.77, 6.12, .186, .194, 0, 8.77, "797573", True)
    for j in range(4):
        drive.box(5.77, 6.12, .208, .221, .19 + .37 * j, .35 + .37 * j, "cb983e")
    return plot(drive, -13.23, 9.72, 4.34, 26.38, "a09e94")


def park_boundary(world, nodes, station, heading, left, count):
    arched = station != 185
    width = 3.28 if arched else 2.47
    end = left + count * width
    road = view(world, nodes, station, heading)
    z = 7.86 if arched else 6.25
    border = road.turn(0, z)
    for j in range(count):
        x = left + width * j
        border.wall(x, x + width, 0, 0, .71 if arched else .36, "aba993", True)
        for height in (.19, .39, .61) if arched else (.16,):
            border.wall(x, x + width, -.024, height, height + .019, "7d7566", detail=True)
        high = 1.44 if arched else 1.01
        shade = "afa992" if arched else ("865e55", "64734c", "867f4f", "4d8685")[j % 4]
        border.wall(x, x + width, -.03, high - .084, high + (.31 if arched else .052), shade)
        for k in range(1, 12):
            u = x + k * width / 12
            border.wall(u, u + .101, -.049, .57 if arched else .31, high, shade, detail=True)
        if arched:
            border.box(x, 0, .82, .36, 0, 1.83, "c3bca4", True)
            border.wall(x - .246, x + .246, -.2, .13, 1.8, "b1ad97", detail=True)
            for k in range(10):
                a, b = pi * k / 10, pi * (k + 1) / 10
                border.face([(x + .42 * cos(a), -.19, 1.83 + .42 * sin(a)),
                             (x + .42 * cos(b), -.19, 1.83 + .42 * sin(b)),
                             (x + .26 * cos(b), -.19, 1.83 + .26 * sin(b)),
                             (x + .26 * cos(a), -.19, 1.83 + .26 * sin(a))], "c0bda6", True)
            border.box(x + width / 2, -.89, width, .92, 0, .18, "716451", True)
            for k in range(3):
                border.box(x + width * (k + .5) / 3, -.89, width / 3, .79, .18,
                           .51 + .061 * sin(k + j), ("51712f", "647941", "567636")[k], detail=True)
        else:
            border.box(x, 0, .26, .28, 0, 1.26, "adac9a", True)
        if j % 2 == 0:
            plant(border, "Canopy", x + 2.26, 7.34 + 2.6 * sin(j), 1.73 + .26 * sin(j * 2))
        if arched or j % 2 == 1:
            plant(border, "Canopy", x + .69, 1.92 if arched else .81, 1.14 + .22 * sin(3 * j))
        if arched:
            for k in range(3):
                plant(border, "Hedge", x + (k + .5) * width / 3, -.91, .59)
    world.slab(road.point(left, z - 2.84), road.point(end, z - 2.84), .64, .024, "73934c")
    if not arched:
        garden(road, (left + end) / 2, 5.07, end - left, 1.88, "a5927c")
        for i in range(6):
            depth = 4.36 + i * .31
            world.slab(road.point(left, depth), road.point(end, depth), .023, .039, "866f62", detail=True)
        for i in range(count):
            x = left + i * width + .77
            world.slab(road.point(x, 4.16), road.point(x, 6.02), .052, .04, "85715e", detail=True)
            if i % 2 == 0:
                plant(road, "Canopy", x, 5.13, .94 + .19 * sin(i))
        road.box(-.22, 6.02, .112, .112, 0, 7.68, "a9aaa4", True)
    return plot(road, left - .43, end + .41, z - 3.29 if arched else 5.95, z + 1.41, "aaa79a")


def service_truck(frame, color, stripe, cargo):
    frame.box(0, 1.02, 2.24, 1.93, .38, 2.36, color, True, True)
    frame.box(0, 3.64, 2.21, 3.28, .57, 2.48, cargo, True, True)
    frame.wall(-1.04, 1.04, .022, 1.29, 2.24, "334042", detail=True)
    frame.wall(-.48, .48, -.015, .56, .89, "303332", detail=True)
    frame.wall(-1.14, 1.14, -.025, .35, .54, "b5b6ad", detail=True)
    for s in (-1, 1):
        side = frame.turn(s * 1.13, 0, -s * 1j)
        side.wall(.14 * s, 1.71 * s, 0, 1.39, 2.19, "253236", detail=True)
        side.wall(2.05 * s, 5.19 * s, 0, 1.06, 1.31, stripe, detail=True)
        for z in (1.12, 4.41):
            disc(side, s * z, -.022, .47, .47, "1b2226")
            disc(side, s * z, -.036, .47, .245, "777b7c")
        frame.wall(.63 * s, 1.01 * s, -.018, .62, .81, "ebe1c4", detail=True)
        frame.box(.7 * s, .29, .62, .24, 2.37, 2.52, stripe, detail=True)
        frame.box(.77 * s, .94, .32, .68, .17, .49, "282928", detail=True)
        frame.box(.79 * s, 4.41, .34, .73, .16, .61, "2b2b28", detail=True)
        rod(frame, .16 * s, 1.33, .76 * s, 1.49, .002, .036, "222523")
    frame.wall(-.039, .039, .008, 1.28, 2.27, "3c3e3b", detail=True)
    frame.wall(-.16, .16, -.041, .44, .57, "e4dfcb", detail=True)
    for y in (.645, .732, .819):
        frame.wall(-.47, .47, -.035, y, y + .034, "aba69a", detail=True)


def fire_hall(world, nodes):
    f = view(world, nodes, 263, 257)
    lot = plot(f, -15.2, 28.94, 4.66, 32.77, "aba69b")
    f.box(6.78, 26.14, 43.95, 13.16, 0, 13.22, "a16053", True)
    f.box(6.78, 14.75, 43.95, 9.76, 4.12, 13.22, "a86152", True)
    world.slab(f.point(-15.2, 14.75), f.point(28.8, 14.75), 9.72, 4.12, "73655a")
    f.box(-9.76, 14.76, 10.89, 9.71, 0, 4.11, "ac675c", True)
    f.wall(-4.33, 28.62, 19.52, .12, 4.09, "342e2c")
    for x in (-1.26, 8.24, 15.16, 22, 28.56):
        f.box(x, 14.63, .4, 9.52, 3.51, 4.12, "b4aba1")
        f.box(x, 18.97, .51, .57, 0, 3.51, "bcaca0", True)
        for j in range(5):
            f.wall(x - .26, x + .25, 18.65, .28 + j * .37, .45 + j * .37, "c48d33", detail=True)
    for x in (.14, 2.47, 5.47, 10.34, 13.45, 17.12, 20.07):
        f.box(x, 14.5, 2.61, 7.91, .015, .026, "756d66", detail=True)
        f.box(x, 11.45, 1.54, .16, 3.97, 4.09, "fff7ce", detail=True)
    for j in range(8):
        f.wall(-15.16, 28.61, 9.846, 4.43 + j * .157, 4.456 + j * .157, "8d4f41", detail=True)
    for x in (-14.9, -6.22, -1.26, 8.24, 15.16, 22, 28.56):
        f.box(x, 10.14, .61, .87, 0, 4.39, "e0d9c9", True)
    for y in (4.28, 5.81, 9.63, 12.99):
        f.box(6.72, 9.81, 44.16, .23, y, y + .134, "dfd6c8")
    for i in range(13):
        x = -14.95 + 3.38 * i
        f.wall(x, x + .31, 9.755, 5.95, 12.95, "eee4d2")
        for h in (6.16, 9.85):
            glazing(f, x + .32, x + 3.31, 9.82, h, h + 1.77, 3, "5f5550", "d6c9bc")
    glazing(f, -14.54, -4.86, 9.82, 1.02, 3.81, 8, "544e4b", "bdbbb3")
    label(f, 8.15, 9.756, 10.64, 4.65, .78, (0, 160, 352, 192))
    for x in (0.04, 2.44):
        ambulance = f.turn(x, 12.11, -1)
        hatchback(ambulance, "e2e5d6", van=True)
        ambulance.box(0, 1.05, 1.23, .21, 1.85, 2.01, "c63b31", detail=True)
        ambulance.wall(-.78, .78, 2.06, .43, .56, "cbcb3d", detail=True)
    for x, z in ((5.47, 9.33), (10.34, 10.48), (13.45, 10.37)):
        truck = f.turn(x, z)
        service_truck(truck, "b13027", "f09c42", "91352c")
        truck.box(0, .24, 1.63, .28, 2.42, 2.65, "c3312b", detail=True)
        truck.wall(-.18, .18, .082, 2.42, 2.64, "f3e5cb", detail=True)
        truck.wall(-.8, .8, -.041, .86, 1.14, "3a3532", detail=True)
        for i in range(4):
            truck.wall(-.76, .76, -.057, .89 + i * .071, .92 + i * .071, "aaa89a", detail=True)
        for s in (-1, 1):
            truck.box(s * 1.17, -.09, .15, .15, 1.53, 2.06, "343533", detail=True)
            truck.box(s * .65, 3.36, .06, 3.8, 2.54, 2.68, "bfb5a0", detail=True)
        for i in range(8):
            truck.box(0, 1.54 + .51 * i, 1.3, .074, 2.56, 2.64, "b9ac94", detail=True)
    for x in (-11, -8.17, -5.34, -.3, 8.25, 15.16):
        world.slab(f.point(x, 4.79), f.point(x, 9.3), .067, .03, "e2dfcb")
    hatchback(f.turn(-5.05, 7.31, -1 - .29j), "7c3230")
    garden(f, -2.53, 6.16, 1.12, 1.16, "42628c")
    for j in range(11):
        a, b = (j + 1) * tau / 12, (j + 2) * tau / 12
        world.slab(f.point(-2.57 + .31 * cos(a), 6.07 + .31 * sin(a)),
                   f.point(-2.57 + .31 * cos(b), 6.07 + .31 * sin(b)), .06, .041, "eee7dc", detail=True)
    for a, b, x, z in ((-2.57, 6.07, -2.57, 6.51), (-2.57, 6.07, -2.16, 6.07), (-2.16, 6.07, -2.11, 5.81)):
        world.slab(f.point(a, b), f.point(x, z), .077, .042, "eee7dc", detail=True)
    traffic_cone(f, -3.73, 9.11)
    traffic_cone(f, -1.41, 9.01)
    for i in range(6):
        x = -1.04 + i * 1.3
        world.slab(f.point(x, 4.86), f.point(x + .08, 8.74), .046, .037, "847e73", detail=True)
    f.box(-3.27, 12.14, 1.96, 4.14, 0, 4.09, "ae6351", True)
    glazing(f, -4.16, -1.44, 9.79, 1.03, 3.59, 6, "635e5a", "d0cabb")
    for x in (-4.23, -1.37, 5.6, 7.9):
        f.box(x, 9.59, .73, .39, 6.19, 6.74, "ccc7bd", detail=True)
        disc(f, x, 9.36, 6.45, .19, "686966")
    f.box(-19.71, 17.37, 8.23, 8.81, 0, 4.83, "d2ccab", True)
    for x in (-21.97, -18.2):
        glazing(f, x-1.02, x+1.02, 12.91, 3.18, 4.19, 4, "5b625c")
    plant(f, "Canopy", -17.33, 12.12, 1.27)
    return [lot, bounds(f, -24, -15.42, 12.01, 21.79)]


def mural(f, left, right, setback, mist):
    n = ceil((right - left) / 1.31)
    step = (right - left) / n
    f.box((left + right) / 2, setback, right - left, .22, 0, 1.97, "afa48c", True)
    f.wall(left, right, setback - .136, .09, 1.88, "79b9d3" if mist else "cbbd90")
    for i in range(n):
        x, u = left + step * i, left + step * (i + 1)
        for j, color in enumerate(("528d96", "67ac8f", "d7ba78", "2a5652") if mist else
                                  ("91ad97", "729880", "6e9697", "698b65")):
            a, b = (1.33 - j * .32 + .21 * sin(k * 1.1 + j * 1.4) + .047 * sin(k * 3) for k in (i, i + 1))
            z = setback - .153 - j * .013
            f.face([(x, z, .081), (x, z, a), (u, z, b), (u, z, .081)], color, True)
        if mist:
            for k in range(3):
                disc(f, x + k * step / 3, setback - .216, .3 + .16 * sin(i * .54 + k), .19 + k * .036,
                     ("284652", "1c4846", "375659")[k], 7)
        if i % 5 == 1:
            rod(f, x, .09, x + .52, 1.69, setback - .231, .066, "345d3f")
            for k in range(4):
                y = .6 + k * .25
                a = x + k * .078 + .17
                f.face([(a, setback - .238, y), (a - .41, setback - .238, y - .18),
                        (a - .16, setback - .238, y + .14)], "385a34", True)
        if not mist and i % 3 == 0:
            disc(f, x, setback - .244, 1.43, .148, "e9b852", 8)
            f.wall(x - .23, x + .23, setback - .229, .32, .81, "dcd3bc", detail=True)
            f.face([(x - .34, setback - .252, .81), (x, setback - .252, 1.06),
                    (x + .34, setback - .252, .81)], "97423a", True)
    return bounds(f, left, right, setback - .34, setback + 1.1)


def painted_grounds(world, nodes, roads):
    f = view(world, nodes, 8, 261)
    a = view(world, nodes, 7, 281)
    c = view(world, nodes, 9, 263)
    d = view(world, nodes, 120, 157)
    areas = [mural(a, -20, 13.2, 5.87, False), mural(f, -29.1, 17.2, 5.48, False),
             mural(c, -17.4, 24.3, 5.7, False), mural(d, -23.62, 19.21, 6.43, True)]
    areas.append(plot(f, -34, 15.8, 6.1, 18.8, "739459"))
    for z in (7.46, 17.88):
        for j in range(10):
            x = -33.2 + j * 5.29
            f.box(x, z, .18, .2, 0, 5.01, "6d3928", True)
            if j < 9:
                for k in range(8):
                    s = x + k * .661
                    rod(f, s, 4.55 if k % 2 else 5.06, s + .661, 5.06 if k % 2 else 4.55,
                        z, .07, "573729")
        f.wall(-33.94, 15.61, z, 4.45, 4.55, "463831")
        f.face([(-34, z, 5.04), (15.54, z, 5.04), (15.54, 12.62, 5.83), (-34, 12.62, 5.83)], "757870")
    for x in (-33, -22, -11, 0, 11):
        world.slab(f.point(x, 8.3), f.point(x, 17.08), .09, .032, "ece5d0")
        f.wall(x - 1, x + 1, 16.93, 2.9, 3.92, "bdb8aa")
    for g, z, palette in ((a, 5.56, "5e90c2"), (f, 5.16, "63989f"), (c, 5.38, "d7cdac")):
        g.wall(-6, 6.84, z, .21, 1.71, palette)
        for i in range(-4, 5):
            x = i * 1.51
            g.wall(x, x + .046, z - .016, .21, 1.72, "a6a99a", detail=True)
        for j in range(11):
            y = .23 + j * .14
            g.wall(-5.97, 6.74, z - .018, y, y + .012, "90897d", detail=True)
    a.wall(-2.78, -.84, 5.53, .24, 1.21, "a96144")
    for j in range(6):
        x = -2.78 + j * .35
        a.wall(x, x + .19, 5.53, 1.21, 1.37, "aa6144")
    for i in range(6):
        disc(a, -.23 + i * .21, 5.46, 1.28 - .12 * i, .25, "f2e5c5")
    for j in range(-7, 8):
        x = j * .74
        rod(f, x, .28, x + .64, 1.36, 5.12, .046, "885943")
        disc(f, x + .41, 5.09, 1.19 + .12 * sin(j), .28, "498664", 7)
    f.wall(3.38, 6.53, 5.05, .24, 1.7, "293f42")
    for j in range(16):
        disc(f, 3.66 + .16 * j, 5, .89 + .56 * sin(3.1 * j), .041, "ecdaad", 5)
    rod(f, 4.69, .61, 5.36, 1.45, 4.99, .22, "ddd8bd")
    disc(f, 5.11, 4.94, 1.14, .092, "be7347")
    disc(c, -1.92, 5.31, 1.21, .34, "ecb03d")
    for j in range(11):
        x = .71 + j * .44
        y = 1.02 + .56 * sin(j)
        for k in range(5):
            rod(c, x, y, x + .143 * sin(k * tau / 5), y + .143 * cos(k * tau / 5), 5.32, .054, "38539d")
    for k in range(3):
        c.box(-2.5 + k * 2.35, 4.95, .091, .105, 0, 4.87, "6b5343", True)
    road = next(r.line for r in roads if r.tags["osm_id"] == 1419319707)
    ramp = substring(road, road.length - 6.52, road.length - 29.02)
    for offset in (-3.31, 3.31):
        side = ramp.offset_curve(offset, join_style="mitre")
        coords = [complex(*p) for p in side.coords]
        ends = [d.point(19.21, 6.43), coords[0]] if offset < 0 else [coords[0], d.point(42, 6.5)]
        edge = ends[1] - ends[0]
        areas.append(mural(Frame(world, ends[0], edge * -1j), 0, abs(edge), 0, True))
        if offset > 0:
            coords.reverse()
        for u, v in zip(coords, coords[1:]):
            wall = Frame(world, u, (v - u) * -1j)
            areas.append(mural(wall, 0, abs(v - u), 0, True))
            for j in range(int(abs(v - u) / 1.64)):
                plant(wall, "Hedge", .74 + 1.64 * j, 1.31, 1.07 + .23 * sin(j))
            world.slab(wall.point(0, -.37), wall.point(abs(v-u), -.37), .055, .029, "b7584a")
    u, v = [complex(*p) for p in ramp.coords[:2]]
    arrow = Frame(world, u, v - u)
    world.slab(arrow.point(0, .52), arrow.point(0, 2.8), .19, .038, "eee6d2")
    arrow.face([(-.48, 2.66, .039), (.48, 2.66, .039), (0, 3.68, .039)], "eee6d2")
    for site in (a, c):
        for i in range(7):
            plant(site, "Canopy", -13.33 + i * 4.1, 8.72 + 1.12 * sin(i), 1.48 + .13 * cos(i))
    for i in range(14):
        plant(d, "Hedge", -21.8 + i * 2.81, 9.4, 1.42 + .21 * sin(i))
        if i % 3 == 0:
            plant(d, "Canopy", -21 + i * 2.82, 18.14, 1.03)
    for x in (-1.26, -.27):
        d.box(x, -5.4, .078, .08, 0, 2.76, "807973", True)
        disc(d.turn(0, -5.32, -1), -x, -.019, 2.51, .44, "c86636")
        disc(d.turn(0, -5.32, -1), -x, -.055, 2.51, .392, "9ba9a1")
    return areas


def guardhouse(f, x, z, color):
    booth = f.turn(x, z)
    booth.box(0, 0, 3.47, 3.27, 0, 2.63, color, True)
    booth.box(0, 0, 3.89, 3.72, 2.63, 2.96, color)
    glazing(booth, -1.4, 1.4, -1.67, .78, 2.15, 4, "56625d", "a5a59f")
    for side in (-1, 1):
        glazing(booth.turn(1.76 * side, 0, -side * 1j), -1.15, 1.15, 0, .91, 2.1, 2, "4d5456")


def railing(f, start, end, z, color, height=1.7):
    width = end - start
    f.box((start + end) / 2, z, width, .26, 0, .32, "adae9e", True)
    f.wall(start, end, z, height - .126, height, color)
    n = ceil(width / 3.21)
    for i in range(n + 1):
        x = start + i * width / n
        f.box(x, z, .23, .37, .31, height + .11, "c6c4b6", True)
        if i != n:
            for j in range(1, 12):
                post = x + width * j / (12 * n)
                f.wall(post, post + .068, z, .3, height, color, detail=True)


def school_wing(f, x, z, width, depth, levels, color):
    wing = f.turn(x, z)
    wing.box(0, .5 * depth, width, depth, 0, 3.38 * levels, color, True)
    wing.box(0, .5 * depth, width + .54, depth + .68, 3.36 * levels, 3.38 * levels + .33, "949183")
    count = ceil(width / 4.7)
    for j in range(count):
        left = width * (j / count - .5)
        wing.box(left + .15, -.092, .24, .3, 0, 3.38 * levels, "c8c7b8")
        for k in range(levels):
            y = k * 3.38
            glazing(wing, left + .47, left + width / count - .29, -.04, 1.1 + y, 2.7 + y, 4, "495354", "cbc7b8")
    for k in range(1, levels):
        wing.wall(-width * .5, width * .5, -.19, k * 3.38 - .24, k * 3.38 + .19, "d1cfc4")
    return bounds(wing, -width / 2, width / 2, -.21, depth)


def hatching(f, x, z, width, depth):
    for dx in (-width / 2, width / 2):
        f.world.slab(f.point(x + dx, z), f.point(x + dx, z + depth), .081, .034, "deb348")
    for dz in (z, z + depth):
        f.world.slab(f.point(x - width / 2, dz), f.point(x + width / 2, dz), .081, .034, "deb348")
    for i in range(1, ceil((width + depth) / 1.92)):
        start = x - .5 * width + i * 1.92
        a = min(start, x + width * .5)
        b = max(start - depth, x - .5 * width)
        for s in (-1, 1):
            anchor = z if s == 1 else z + depth
            f.world.slab(f.point(a, anchor + s * (start - a)), f.point(b, anchor + s * (start - b)),
                         .069, .036, "e6bd4f")


def zhushan_elementary(world, nodes):
    f = view(world, nodes, 100, 41)
    entrance = plot(f, -12.52, 6.18, 5.74, 13.84, "bfb9aa")
    for i in range(24):
        z = 5.83 + i * .33
        world.slab(f.point(-12.51, z), f.point(6.18, z), .019, .024, "928e83", detail=True)
    for i in range(36):
        x = -12.4 + i * .52
        world.slab(f.point(x, 5.74), f.point(x, 13.84), .017, .023, "999384", detail=True)
    f.box(-8.16, 8.39, 8.66, .61, 0, 1.96, "bab7a5", True)
    for y in (.47, 1.85):
        f.wall(-12.49, -3.84, 8.063, y, y + .028, "777369", detail=True)
    label(f, -6.1, 8.047, 4.04, .99, .49, (0, 192, 352, 224))
    guardhouse(f, 4.35, 10.7, "aaa998")
    f.box(4.68, 8.82, 2.14, .36, 2.71, 3.98, "766f60")
    f.wall(3.73, 5.63, 8.61, 2.87, 3.85, "393735")
    f.box(4.34, 8.87, 3.89, .81, 2.44, 2.69, "b6b6aa")
    f.box(5.86, 8.74, .51, .78, 0, 3.34, "aaa898", True)
    f.box(3.99, 8.99, 2.26, .42, .66, .79, "8d897a")
    for x, y, tint in [(3.24, 1.04, "ddd6be"), (3.73, .94, "a9584a"), (4.61, 1.54, "c7c8ba")]:
        f.wall(x, x + .34, 8.97, y, y + .46, tint, detail=True)
        f.wall(x + .05, x + .29, 8.95, y + .27, y + .31, "685f4f", detail=True)
    f.box(1.4, 8.39, .46, .54, 0, 1.93, "adae9d", True)
    f.wall(1.26, 1.54, 8.105, .22, 1.66, "58564c", detail=True)
    for x in (-3.71, 1.74):
        f.box(x, 9.42, .091, 2.36, .18, .27, "455d52")
        f.box(x, 9.42, .091, 2.36, 1.42, 1.5, "455d52")
        for i in range(9):
            f.box(x, 8.22 + i * .29, .05, .062, .19, 1.51, "546559", detail=True)
    railing(f, 6.09, 20.1, 8.44, "52564b")
    railing(f, -32.9, -12.12, 9.27, "505d45")
    hatching(f, .15, .98, 11.38, 4.28)
    garden(f, -17.95, 18.77, 27.4, 10.07, "849951")
    garden(f, 15.65, 32.01, 23.16, 34.57, "7d8f4f")
    for x, z in ((-23.6, 12.9), (-16.5, 13.81), (-10.41, 12.2), (-9.44, 29.6),
                 (-4.02, 39.42), (8.96, 13.35), (13.56, 23.14), (12.44, 43.61), (26.14, 32.85)):
        plant(f, "Camphor", x, z, 1.35 + .22 * sin(x))
    rear = school_wing(f, -1.44, 54.68, 35.4, 2.49, 3, "bbbcae")
    for x in (-5.38, 6.47):
        f.box(x, 52.67, .53, 4.08, 0, 4.16, "bebfaf", True)
        f.box(x, 54.39, .63, 1.21, 4.13, 10.21, "c6c8bd")
    f.box(.53, 52.67, 13.45, 4.38, 3.74, 4.17, "b1b1a2")
    f.face([(-6.57, 54.3, 10.14), (1.27, 54.3, 13.06), (7.92, 54.3, 10.14)], "d6d4c2")
    for x in (-6.57, 7.92):
        rod(f, x, 10.14, 1.27, 13.06, 54.24, .31, "7b837f")
        rod(f, x, 4.08, .42, 6.87, 50.44, .34, "8a8c7f")
    hatchback(f.turn(4.34, 33.42, -1), "e3e3d9")
    return [entrance, rear, bounds(f, -32.9, 27.51, 7.16, 54.68)]


def campus_gates(world, nodes):
    school = view(world, nodes, 173, 223)
    lot = plot(school, -22.57, 14.77, 4.92, 21, "ad9b88")
    school.box(-2.74, 10.63, 1.09, .96, 0, 4.38, "98574a", True)
    school.box(-2.74, 10.63, 1.92, 1.42, 4.27, 4.66, "845245")
    school.face([(-3.73, 9.84, 4.63), (-2.75, 9.84, 5.47), (-1.77, 9.84, 4.63)], "ae7971")
    for s in (-1, 1):
        rod(school, -2.75, 5.54, -2.75 + 1.02 * s, 4.67, 9.81, .16, "6d5b50")
    for j in range(34):
        y = .28 + j * .112
        school.wall(-3.28, -2.21, 10.135, y, y + .017, "c4957b", detail=True)
    label(school, -2.74, 10.1, .51, .82, 3.25, (352, 160, 384, 320))
    guardhouse(school, 2.66, 10.46, "98604d")
    for left, right, low, high, shade in [(1.31, 2, .84, 1.52, "263536"), (2.09, 3.27, .84, 2, "898a80"),
                                          (3.41, 3.95, .84, 1.87, "b1c4be"), (1, 4.29, .06, .75, "d3cab3")]:
        school.wall(left, right, 8.725, low, high, shade, detail=True)
    for j in range(12):
        school.wall(1.1, 4.31, 8.795, 2.17 + j * .061, 2.179 + j * .061, "c1826a", detail=True)
    for j in range(23):
        x = 1.08 + .14 * j
        school.wall(x, x + .021, 8.7, .1, .75, "76665c", detail=True)
    school.box(1.21, 8.58, .38, .58, 0, 2.68, "afa495", True)
    school.wall(1.08, 1.36, 8.27, 1.88, 2.08, "334d81", detail=True)
    school.box(1.3, 7.82, 1.72, .49, .31, .46, "a9a392", True)
    for x in (.69, 1.97):
        school.box(x, 7.82, .16, .45, 0, .31, "897e71", True)
    school.box(7.9, 13.36, 7.98, 6.73, 0, 3.57, "a79580", True)
    school.face([(3.91, 9.77, 3.55), (11.94, 9.77, 3.55), (11.94, 13.3, 4.68), (3.91, 13.3, 4.68)], "999b98")
    school.face([(3.91, 16.98, 3.55), (11.94, 16.98, 3.55), (11.94, 13.3, 4.68), (3.91, 13.3, 4.68)], "707878")
    school.box(7.94, 9.78, 8.22, .18, 3.39, 3.59, "5e605d")
    for i in range(12):
        x = 4.12 + i * .67
        school.face([(x, 9.77, 3.57), (x + .056, 9.77, 3.57), (x + .056, 13.3, 4.7), (x, 13.3, 4.7)], "737675", True)
    for i in range(8):
        plant(school, "Brush", 5.18 + .84 * i, 9.02, 1.35 + .38 * sin(i))
    garden(school, 6.84, 8.47, 4.87, .77, "754738")
    school.box(-1.39, 12.35, .15, 3.54, .12, 1.23, "414545", True)
    school.box(-.22, 10.97, .091, .14, 0, 2.32, "ce9b4d", True)
    for j in range(5):
        school.box(-.22, 10.97, .11, .16, .11 + j * .23, .22 + j * .23, "aa4d3a", detail=True)
    for j in range(8):
        world.slab(school.point(-1.6, 15.5 + j * .48), school.point(1.2, 15.5 + j * .48), .26, .032, "ede2cf")
    school.box(9, 10.19, 9.54, .42, 0, 1.47, "dbd4bf", True)
    school.box(9, 10.19, 9.61, .51, 1.47, 1.62, "913933")
    for j in range(5):
        x = -13.4 + j * 1.31
        school.box(x, 10.69, 1.32, .127, .04, .29, "a95237", True)
        for y in (.33, 1.17):
            school.wall(x - .63, x + .63, 10.6, y, y + .091, "363637")
        for s in (-1, 1):
            rod(school, x, .72, x + .55 * s, 1.22, 10.62, .071, "293434")
            rod(school, x, .72, x + .55 * s, .32, 10.62, .071, "293434")
    hatching(school, -6.64, 5.08, 9.05, 5.09)
    for x in (3.22, 4.29, 5.35):
        traffic_cone(school, x, 5.4)
    for x in (-18, -15.4, 5.29, 8.21, 13.9):
        plant(school, "Canopy", x, 11.56, 1.33)
    rear = school_wing(school, -10, 32.4, 29, 8.02, 4, "b9a989")
    wing = school_wing(school.turn(-16.59, 19, -1j), 0, 0, 17.65, 8, 5, "b3977c")
    quad = plot(school, -16.59, 10.3, 21, 32.4, "9d9689")
    for j in range(4):
        y = 3.38 * j
        school.box(-7.22, 31.48, 24.65, 2.09, y + 3.12, y + 3.42, "c3b698")
        if j:
            school.box(-7.21, 30.67, 24.48, .18, y + .16, y + 1.11, "b5a387")
    for x in (-16.54, -10.08, -3.59, 3.1):
        school.box(x, 30.82, .39, .41, 0, 13.37, "d0c4a5", True)
    for z in (12.86, 22.61):
        school.box(-16.31, z, .72, 4.41, 0, 16.91, "d4c39e", True)
        for j in range(5):
            school.box(-15.91, z, .23, 2.92, j * 3.38 + 2.12, j * 3.38 + 2.34, "967c64")
    garden(school, -12.65, 21.1, 4.35, 12.26, "829052")
    for z in (16.11, 22.44, 25.26):
        plant(school, "Camphor", -12.56, z, 1.01)
    for x in (-50.26, -43.54, -36.35, -29.01, -21.73):
        plant(school, "Palm", x, 6.48, 1.48)
    wall = view(world, nodes, 174, 223)
    wall.box(6.95, 6.73, 48.6, .35, 0, 1.72, "d7cfba", True)
    wall.box(6.95, 6.73, 48.68, .43, 1.71, 1.86, "a3423b")
    for j in range(12):
        x = -16 + j * 4.14
        wall.wall(x, x + .77, 6.53, .44, 1.45, "873e31")
        wall.wall(x + .84, x + 3.62, 6.51, .68, 1.27, ("c8928c", "b44338", "d1a291")[j % 3], detail=True)
        wall.wall(x + .89, x + 3.54, 6.49, .76, .83, "e1c067", detail=True)
        disc(wall, x + 1.14, 6.47, 1.07, .142, "e5c260", 6)
        for k in range(4):
            u = x + .143 * k
            rod(wall, u, .49, u + .27, 1.41, 6.48, .022, "734333")
            rod(wall, u + .27, .49, u, 1.41, 6.48, .022, "734333")
        plant(wall, "Canopy", x + .9, 11.9 + .32 * sin(j), 1.1 + .14 * sin(j))
    garden(wall, 6.4, 5.36, 47.71, 1.55, "7c8f57")
    wall.box(-.23, 5.67, 1.14, .41, .35, .46, "8d877b", True)
    for x in (-.72, .26):
        wall.box(x, 5.67, .139, .36, 0, .35, "847b6c", True)
    for x in (-7.19, 1.54, 6.68):
        plant(wall, "Canopy", x, 8.56, 1.17)
    field = view(world, nodes, 101, 42)
    railing(field, -16.22, 25, 8.72, "736e5e")
    for j in range(8):
        plant(field, "Canopy", -15.11 + j * 5.32, 14.09, .9 + .23 * sin(j))
    play = view(world, nodes, 101, 222)
    painted_fence(play, -14.54, 8.3, 5.12)
    for i, tint in enumerate(["439348", "d8ad31", "2357af"]):
        play.wall(-13.64, 4.51, 5.08, 3.25 + i * .22, 3.47 + i * .22, tint)
    for x in (-13, -7.37, -2.26, 4.16):
        play.box(x, 5.08, .11, .11, 0, 3.89, "45544c", True)
    play.face([(-13.64, 5.08, 3.91), (4.52, 5.08, 3.91), (4.52, 6.38, 4.28),
               (-13.64, 10.28, 4.28)], "3464a5")
    play.box(-4.89, 12.07, 8.23, .24, 0, 3.06, "9e8473", True)
    for j in range(2):
        play.box(-8.34+7.19*j, 9.08, .21, .21, 0, 2.86, "644936", True)
    play.box(-4.98, 10.17, 8.43, 4.85, 2.91, 3.09, "624a45")
    for x in (-11.3, 5.18, 13.64):
        plant(field, "Canopy", x, 15.2, 1.77)
    return [lot, rear, wing, quad, bounds(wall, -17.36, 31.31, 4.62, 12.95), *zhushan_elementary(world, nodes),
            bounds(field, -16.62, 25, 8.47, 15), bounds(play, -14.71, 8.53, 4.81, 10.83)]


def school_fronts(world, nodes):
    court = view(world, nodes, 192, 130)
    wall = court.turn(-.66, 5.25)
    wall.box(4.29, 0, 37.63, .21, 0, 1.43, "9a4234", True)
    wall.box(4.29, 0, 37.68, .29, 1.42, 1.56, "d9d6c6")
    wall.wall(-14.39, 23.12, -.117, 0, .18, "ddd7c8")
    for i in range(14):
        wall.wall(-14.44 + i * 2.88, -14.35 + i * 2.88, -.126, .14, 1.47, "ddd7c8", detail=True)
    wall.wall(2.35, 4.97, -.128, .23, 1.42, "c2cdcb")
    wall.wall(2.35, 4.97, -.154, .17, .55, "347452")
    for j in range(5):
        disc(wall, 2.56 + j * .48, -.17, .84, .16, ("c7a042", "527b8f", "a26636")[j % 3])
    for x in (-1.62, 1.46):
        wall.box(x, -.42, .058, .073, 0, 1.8, "ada694", True)
        disc(wall, x, -.46, 1.74, .21, "a14b3f")
        disc(wall, x, -.48, 1.74, .176, "918981")
    wall.box(.74, -.41, .72, .47, 0, 1.11, "a2a49d", True)
    facade = court.turn(-.73, 11.9)
    facade.box(0, .64, 5.55, 1.29, 0, 10.42, "afa390", True)
    glazing(facade, -2.46, 2.46, -.03, 3.03, 8.88, 4, "4c5248")
    for i in range(24):
        vs = []
        for j in (i, i + 1):
            x, y = cos(j * tau / 24), sin(j * tau / 24)
            r = 2.94 / max(abs(x), abs(y))
            vs.extend([(x * r, -.21, 6.16 + y * r), (x * 1.73, -.21, 6.16 + y * 1.73)])
        facade.face([vs[0], vs[1], vs[3], vs[2]], "d5854b")
    facade.box(1.02, -.48, 1.62, 1.13, 5.62, 6.32, "bcbdb4")
    for x in (-1.18, -.21, .71):
        facade.wall(x, x+.066, -.27, 4.77, 7.13, "bdb5a7")
    facade.box(4.71, 3.27, 3.91, 5.17, 0, 11.32, "b7b4a4", True)
    for i in range(6):
        x = 3 + .6 * i
        facade.box(x, .49, .16, .54, 0, 11.49, "cbc9ba")
        for j in range(3):
            y = 1.04 + j * 3.26
            facade.wall(x + .09, x + .5, .62, y, y + 2.29, "515d58", detail=True)
    facade.box(1.94, .25, 10.2, 2.11, 2.62, 2.89, "a9a696")
    for x in (-2.87, 2.62, 6.7):
        facade.box(x, -.53, .29, .31, 0, 2.7, "c5bfad", True)
    for x in (-1.54, -.52):
        plant(court, "Palm", 1.96 * x, 7.69, 1.62)
    for x in (-10.3, -5.51, 4.78, 10.46, 16.45):
        plant(court, "Canopy", x, 7.81, 1.06)
    access = view(world, nodes, 82, 236)
    wing = school_wing(access, .12, 15.04, 28.42, 4.13, 4, "acac9f")
    for i in range(7):
        x = -14.09 + 4.06 * i
        for j in range(4):
            y = 3.38 * j
            for k in (1.49, 2.15):
                access.wall(x + .48, x + 3.77, 14.932, y + k, y + k + .07, "d6d8d1", detail=True)
            for k in range(4):
                u = x + .87 + .826 * k
                access.wall(u, u + .059, 14.95, y + 1.1, y + 2.7, "d8d8ce", detail=True)
    garden(access, .25, 10.56, 27.7, 8.21, "86905c")
    railing(access, -7.26, 24.64, 5.36, "318279")
    gate = view(world, nodes, 83, 219)
    railing(gate, -13.44, -2.14, 5.91, "47817c")
    railing(gate, 3.31, 24.45, 5.91, "398077")
    gate.box(2.66, 7.04, .16, .16, 0, 2.5, "777469", True)
    gate.box(4.19, 16.3, 4.72, 18.28, 3.3, 3.47, "706c61")
    garden(gate, -1.3, 17.59, 22.41, 22.64, "869554")
    garden(gate, 17.1, 42.34, 28.2, 48.69, "899d5a")
    world.slab(gate.point(.02, 5.87), gate.point(-.78, 27.12), 3.45, .034, "b9a584")
    world.slab(gate.point(3.95, 7.58), gate.point(3.95, 25.13), 4.68, .041, "a7a392")
    shed = gate.turn(15.42, 18.63)
    parking_canopy(shed, 12.33, 3, 9.83, 6.23)
    shed.wall(0, 12.33, -.03, 5.35, 5.96, "606963")
    for i in range(30):
        shed.wall(i * .414, i * .414 + .036, -.06, 5.35, 5.96, "8f9189", detail=True)
    for i in range(8):
        plant(gate, "Camphor", 8.49 + i * 3.88, 54 + 4.14 * sin(i), 1.17 + .24 * cos(i))
    school_wing(gate, -13.13, 20.53, 16.24, 6.32, 3, "b4b4a7")
    for i in range(3):
        y = i * 3.38
        gate.box(-4.39, 22.07, .44, 2.12, y, y + 3.38, "b7b6a5")
        gate.box(-6.34, 19.38, 4.04, 2.2, y + 3.16, y + 3.41, "bdbbab")
        gate.face([(-8.26, 18.27, y), (-8.26, 19.68, y), (-4.29, 19.68, y + 3.38),
                   (-4.29, 18.27, y + 3.38)], "9f9e96")
        rod(gate, -8.26, y + .39, -4.29, y + 3.77, 18.22, .72, "cccbbe")
        gate.box(-8.27, 18.95, .31, 1.42, y, y + 3.38, "b2ae9e")
    hatchback(gate.turn(-2.26, 15.32, -.99 + .13j), "b98542", pickup=True)
    for x, z, color in ((3.05, 13.33, "59352a"), (4.58, 13.44, "534035"), (4.66, 17.31, "314453")):
        scooter(gate.turn(x, z), color)
    for x in (-2.09, 3.22):
        gate.box(x, 5.92, .124, .119, 0, 2.09, "6b726c", True)
        gate.wall(x, x + 1.83, 5.78, 1.11, 1.19, "807766")
        gate.wall(x, x + 1.83, 5.78, .22, .28, "807766")
        for j in range(10):
            gate.wall(x + .18 * j, x + .18 * j+.026, 5.78, .22, 1.17, "928874", detail=True)
    for i in range(6):
        gate.box(1.88, 7.94 + i * 3.28, .16, .16, 0, 3.36, "68695f", True)
        gate.box(6.14, 7.94 + i * 3.28, .16, .16, 0, 3.36, "68695f", True)
    park = view(world, nodes, 199, 222)
    railing(park, -23.47, -6.3, 6.59, "358879")
    railing(park, -3.53, 21.6, 6.59, "31867a")
    garden(park, -.72, 27.15, 42.69, 38.19, "879e55")
    for i in range(3):
        world.slab(park.point(-21.94, 16.96 + i), park.point(20.51, 16.96 + i), .95, .039, "ad6854")
        world.slab(park.point(-21.94, 17.41 + i), park.point(20.51, 17.41 + i), .06, .045, "e2d3bb")
    park.box(-6.91, 5.96, .21, .19, 0, .97, "b63c2f", True)
    park.box(-6.91, 5.96, .47, .24, .63, .8, "bb4034", detail=True)
    for i in (0.16, 1.32):
        access.box(i, 4.19, .14, .15, 0, 7.52, "8b8b81", True)
    for j in range(3):
        access.box(.16, 4.19, .16, .16, .31+j*.42, .52+j*.42, "272c2b", detail=True)
    for site, starts in [(access, (-9, -7.48, 7.1, 13.6, 18.58)), (gate, (-11.11, -4.42, 10.5, 16.2, 21)),
                         (park, (-21, -14.2, -8.3, -2.41, 2.8, 7.21, 10.51, 15.9, 20.3))]:
        for i, x in enumerate(starts):
            plant(site, "Canopy", x, 9.84 + 2.17 * sin(i), 1.3 + .3 * cos(i))
            plant(site, "Hedge", x, 5.06, .96)
    return [wing, bounds(court, -15.9, 22.51, 3.77, 9.87), bounds(access, -8, 25, 5.11, 14.88),
            bounds(gate, -21.42, 28.21, 4.85, 29.02), bounds(park, -24, 22, 5.64, 46.25)]


def pitaya(world, nodes):
    lots = []
    for bearing, columns, rows in [(15, range(-6, 7), 11), (195, range(0, 6), 8)]:
        field = view(world, nodes, 138, bearing)
        width = 2.47
        ground = bounds(field, columns.start * width - 1, columns.stop * width, 5.17, 5.74 + rows * 2.24)
        world.flat(ground, .026, "847252", "grain", 2)
        lots.append(ground)
        for i in columns:
            x = i * width + .26
            world.slab(field.point(x, 5.42), field.point(x, 5.32 + rows * 2.24), 1.22, .047, "393b32")
            for j in range(rows):
                z = 6.91 + j * 2.24
                y = 1.63 + .115 * sin(i * 4.3 + j * 3.7)
                field.wall(x - .078, x + .078, z, 0, y, "675744", detail=True)
                for k in range(12 if j < 4 else 6):
                    angle = k * 2.39 + j * 1.16
                    a, b = cos(angle), sin(angle)
                    tip = y - .86 - .23 * a
                    bend = x + .73 * a, z + .73 * b, y - .16
                    side = x + .62 * a - .28 * b, z + .62 * b + .28 * a, y - .19
                    field.face([(x, z, y), bend, side], ("668232", "92a047", "4b6f29")[k % 3], True)
                    field.face([bend, side, (x + 1.11 * a - .22 * b, z + 1.11 * b + .22 * a, tip),
                                (x + 1.18 * a, z + 1.18 * b, tip + .08)], "386127" if k % 2 else "547f39", True)
                if j < 3:
                    field.world.slab(field.point(x - .72, z), field.point(x + .72, z), .071, y - .23, "565a36", detail=True)
                    disc(field, x + .79 * cos(i + j), z - .51, .81, .09, "b73f42", 5)
        for k in range(8):
            plant(field, "Canopy", columns.start * width + k * 4.52, 7.51 + rows * 2.24, 1.08 + .18 * sin(k))
    lane = view(world, nodes, 138, 15)
    lane.wall(-18.33, 18.33, 5.45, 3.74, 3.77, "534a34", detail=True)
    for i in range(-8, 9):
        x = i * 2.26
        lane.lantern(x, 5.45, 3.36 + .06 * sin(i), .161, .104)
        lane.wall(x - .012, x + .012, 5.45, 3.41, 3.77, "504535", detail=True)
    for x in (-18.26, 18.26):
        lane.box(x, 5.45, .117, .117, 0, 4.66, "6c6f64", True)
    back = view(world, nodes, 138, 195)
    for i in range(4):
        plant(back, "Canopy", -13.02 + 2.8 * i, 12.84 + 1.19 * i, 1.13 - .12 * i)
    back.box(-5.24, 5.72, .213, .216, 0, 7.04, "878576", True)
    return lots


def mound(f, x, z, r, h, colors):
    for i in range(10):
        a, b = i * tau / 10, (i + 1) * tau / 10
        f.face([(x + r * cos(a), z + r * sin(a), .029),
                (x + r * cos(b), z + r * sin(b), .029),
                (x + .27 * r, z - .12 * r, h)], colors[i % len(colors)], True)


def jianguo_sheds(world, nodes):
    farm = view(world, nodes, 195, 182)
    drive = plot(farm, -1.77, 4.18, 3.36, 33.76, "c2b79c")
    shed = corrugated_hall(farm.turn(10.59, 6.59), 12.27, 30.84, "abab9f", "647e94", False)
    side = farm.turn(4.24, 3.57, 1j)
    for j in range(17):
        x = -1.94 * j
        shade = "c6814d" if j < 2 else "3e7e55" if j < 7 else ("96956c", "aa9a6d", "917e5e")[j % 3]
        side.box(x - .97, 0, 1.94, .12, 0, 2.15, shade, True)
        for k in range(9):
            u = x - .213 * k
            side.wall(u - .032, u, -.08, 0, 2.16, "67674d", detail=True)
        side.box(x, 0, .093, .19, 0, 2.19, "7e785e", detail=True)
    side.box(-18.31, .26, 31.23, .14, 4.57, 4.73, "5276a3")
    for x in (-.68, 1.69):
        traffic_cone(farm, x, 4.24)
    for j in range(12):
        x = -.68 + j * .198
        farm.wall(x, x + .198, 4.19, .54, .59, "292c30" if j % 2 else "e7ac44", detail=True)
    garden(farm, -11.81, 21.19, 19.35, 34.85, "7a8249")
    for j in range(25):
        x, z = -3.1 - 1.38 * (j % 7), 6.6 + 1.17 * j
        plant(farm, "Weeds", -2.35 + .61 * cos(j), z, 2.28)
        plant(farm, "Brush", x, z, 1.19 + .44 * sin(j))
        if j % 3:
            continue
        plant(farm, "Palm", x - 4.11, z + 3.42, 1.52 + .44 * cos(j))
        farm.box(x, z, .2, .18, .05, 3.18, "777045", detail=True)
        for i in range(9):
            a = j + i * tau / 9
            leaf = farm.turn(x, z, complex(cos(a), sin(a)))
            y = 3.72 + .64 * cos(i)
            for s in (-1, 1):
                tint = ("627b35", "416c39", "366137", "648145")[(i + s) % 4]
                leaf.face([(0, 0, 3.11), (s * .32, .94, y - .1), (0, 1.14, y)], tint, True)
                leaf.face([(s * .32, .94, y - .1), (s * .17, 1.83, y - .48), (0, 2, y - .73),
                           (0, 1.14, y)], tint, True)
    for i in range(9):
        plant(farm, "Camphor", -18 + 4.4 * i, 43.19 + 2.84 * sin(i), 1.22 + .34 * cos(i))
    return [drive, shed, bounds(farm, -21.7, -1.75, 3.61, 38.72)]


def farmyards(world, nodes):
    orchard = view(world, nodes, 201, 72)
    excavation = view(world, nodes, 201, 252)
    garden(orchard, .31, 15.74, 35.86, 17.14, "937952")
    for j in range(17):
        z = 7.8 + j * .947
        world.slab(orchard.point(-17.12, z), orchard.point(17.62, z), .18, .043, "a99465", detail=True)
    orchard.box(-.86, 25.11, 25.8, .22, 0, 1.38, "924a36", True)
    for j in range(7):
        plant(orchard, "Canopy", -13.52 + j * 3.66, 29.12, 1.26 + .18 * sin(j))
    orchard.box(-2.13, 6.71, .21, .21, 0, 8.77, "6c6555", True)
    garden(excavation, -.47, 19.17, 41.42, 28.19, "ac9471")
    for x, z, r in [(4.75, 8.51, 2.71), (7.63, 10.13, 2.82), (-5.31, 17.82, 3.76), (.66, 22.62, 4.13)]:
        mound(excavation, x, z, r, r * .43, ("766f66", "958975", "b0a590"))
        for k in range(13):
            a = k * tau / 13
            mound(excavation, x + .85 * r * cos(a), z + .85 * r * sin(a), .37, .58, ("7d7b72", "9f998b"))
    for i in range(14):
        plant(excavation, "Weeds", -20 + i * 2.86, 6.04, .87)
        plant(excavation, "Bamboo", -21 + i * 3.41, 32.11, 1.23)
    pagoda = view(world, nodes, 202, 228)
    garden(pagoda, -.41, 10.51, 18.42, 8.88, "a59377")
    for x in (-3.8, 1.09):
        for z in (7.43, 11.57):
            pagoda.box(x, z, .154, .154, 0, 3.15, "ba2b27", True)
    corners = [(-4.11, 7.03), (1.43, 7.03), (1.43, 12), (-4.11, 12)]
    for i, (x, z) in enumerate(corners):
        u, v = corners[i - 1]
        pagoda.face([(u, v, 3.11), (x, z, 3.11), (-1.32, 9.47, 4.04)], "a04a34" if i % 2 else "bc6144")
        pagoda.face([(u, v, 2.96), (x, z, 2.96), (x, z, 3.11), (u, v, 3.11)], "3f7e91")
    for x in (-3.12, .34):
        pagoda.box(x, 9.67, .48, 3.1, 0, .43, "9b9684", True)
    for i in range(6):
        plant(pagoda, "Canopy", -8.49 + 3.64 * i, 11.61 + 2.18 * cos(i), 1.45)
    works = view(world, nodes, 213, 205)
    garden(works, 5.19, 16.4, 24, 23.31, "ada08b")
    hatchback(works.turn(-2.17, 7.12, -1), "305d8b", pickup=True)
    scooter(works.turn(.26, 6.96, -.85 + .55j), "403932")
    truck = works.turn(7.24, 14, -1j)
    service_truck(truck, "274e82", "eabb51", "be732b")
    truck.box(0, 4.86, 2.47, 5.83, 1.13, 2.84, "c78233", True)
    truck.box(0, 6.68, 2.21, 2.68, .44, 1.13, "393833", True)
    wheels = truck.turn(-1.19, 6.68, 1j)
    for x in (-.62, .62):
        disc(wheels, x, -.07, .51, .5, "282822")
        disc(wheels, x, -.086, .51, .23, "777255")
    mound(works, 3.87, 19.66, 2.31, 1.39, ("815c46", "87674f", "9c6d52"))
    for j in range(7):
        truck.box(0, 2.21 + .84 * j, 2.58, .083, 1.25, 2.86, "dc9a4b", detail=True)
    works.box(-1.71, 4.29, .22, .23, 0, 8.55, "716b58", True)
    for i in range(4):
        works.box(-1.71, 4.29, .234, .237, i * .51, i * .51 + .229, "bfa459")
    mound(works, .35, 15.11, 3.39, 1.27, ("785949", "816e57", "86827b"))
    for k in range(10):
        plant(works, "Canopy", -4 + 3.17 * k, 25.15, 1.12)
    depot = view(world, nodes, 214, 38)
    garden(depot, .11, 10, 23, 10.5, "8c8269")
    for k in range(10):
        plant(depot, "Canopy", -13 + 2.74 * k, 21.86, 1.68)
    for k in range(12):
        plant(depot, "Bamboo", -14.83 + 2.62 * k, 12.48 + .18 * k, 1.6)
    depot.box(-3.84, 7.37, 4.47, 1.91, .44, 1.54, "cfa44b", True)
    depot.box(-3.64, 7.36, 2.34, 1.75, 1.49, 1.83, "e6b14c")
    depot.wall(-5.48, -1.93, 6.394, .64, .77, "73684f", detail=True)
    depot.box(1.25, 7.36, 3.81, 1.81, .41, 1.16, "ae843d", True)
    depot.box(.69, 7.39, 1.64, 1.78, 1.13, 1.72, "d1a242", True)
    for x, r, rubber in [(-5.44, .51, True), (-2.24, .51, True), (.06, .68, False), (2.48, .52, False)]:
        for i in range(12):
            a, b = i * tau / 12, (i + 1) * tau / 12
            depot.face([(x + r * cos(t), z, r + r * sin(t)) for t, z in ((a, 6.27), (b, 6.27), (b, 8.45), (a, 8.45))],
                       "474338" if rubber else "997048", True)
        for s in (-1, 1):
            disc(depot, x, 7.36 + s * 1.095, r, r, "3f3b35" if rubber else "c99645")
            disc(depot, x, 7.36 + s * 1.108, r, r * .5, "8e794b")
            disc(depot, x, 7.36 + s * 1.121, r, r * .41, "817566" if rubber else "d4aa5f")
    for x in (-2.27, .96):
        depot.box(x, 7.69, .58, .62, 1.54, 1.86, "624e33", detail=True)
        depot.box(x + .27, 7.69, .13, .62, 1.79, 2.07, "4f4736", detail=True)
        for dx in (-.55, .54):
            depot.wall(x + dx, x + dx + .053, 6.43, 1.33, 2.16, "886435", detail=True)
        depot.wall(x - .54, x + .55, 6.43, 2.09, 2.15, "a7813d", detail=True)
    depot.box(4.97, 8.64, 1.27, 1.43, .13, 2.04, "c7b09c", True)
    depot.box(4.97, 8.64, 1.36, 1.53, 2.04, 2.19, "96948a")
    depot.wall(4.6, 5.36, 7.898, .24, 1.88, "9b9284", detail=True)
    depot.wall(4.67, 5.29, 7.883, 1.36, 1.81, "39434a", detail=True)
    for k in range(6):
        depot.box(6.44 + .85 * k, 9.12, .8, 1.91, 0, .71 + .22 * sin(k), "79766c", detail=True)
    return [bounds(orchard, -16, 6.78, 6.31, 32.46), bounds(excavation, -20, 20, 5.32, 32.1),
            bounds(pagoda, -10.53, 9.58, 6.08, 15), bounds(works, -6.46, 17, 5.41, 28),
            bounds(depot, -13, 13, 5.34, 17.1)]


def cottage(f, width, depth, h, plaster, tile):
    r = width / 2
    f.box(0, depth / 2, width, depth, 0, h, plaster, True)
    f.wall(-r, r, -.022, 0, .61, "86473b")
    for s in (-1, 1):
        f.face([(-r - .38, depth / 2 + s * (depth / 2 + .48), h), (r + .38, depth / 2 + s * (depth / 2 + .48), h),
                (r + .38, depth / 2, h + 1.38), (-r - .38, depth / 2, h + 1.38)], tile)
        f.face([(s * r, 0, h), (s * r, depth / 2, h + 1.38), (s * r, depth, h)], plaster)
    count = max(1, int(width / 3.42))
    for i in range(count):
        x = -r + (i + .5) * width / count
        f.wall(x - .54, x + .54, -.039, 0, 2.19, "5c4234")
        f.wall(x - .49, x + .48, -.061, 2.14, 2.34, "b8342b")
        f.wall(x - .63, x - .54, -.053, .61, 2.17, "ad352a")
        f.wall(x + .53, x + .62, -.053, .61, 2.17, "ad352a")
    return bounds(f, -r, r, -.25, depth)


def rural_homes(world, nodes):
    lane = view(world, nodes, 249, 345)
    garden(lane, 4.58, 13.96, 11.02, 16.73, "84944b")
    main = lane.turn(8.94, 19.1)
    long_house = cottage(main, 18.78, 7.95, 3.21, "ece2c4", "3b526e")
    porch = main.turn(.21, 0)
    for x in (-3.88, 3.88):
        porch.box(x, -3.09, .167, .17, 0, 3.1, "a4ab9e", True)
    porch.face([(-4.26, -3.33, 3.14), (4.26, -3.33, 3.14), (4.26, .12, 3.38), (-4.26, .12, 3.38)], "4a5771")
    scooter(porch.turn(-2.4, -2.12, 1j), "302f2e")
    yellow = cottage(lane.turn(-5.44, 7.64, 1j), 3.24, 3.87, 2.34, "ebc85a", "bdbcb1")
    glazing(lane, -8.04, -6.72, 5.98, 1.32, 2.07, 4, "393937")
    for i in range(6):
        plant(lane, "Canopy", -16.3 + 7.62 * i, 35.11, 2.16)
    for k in range(4):
        main.box(-6.65 + 4.25 * k, -.39, .14, .14, 0, 3.31, "e2dbcc")
    lane.box(-3.74, 3.68, 15.32, .23, 0, 1.59, "6c675c", True)
    lane.box(15.82, 4.21, 10.6, .23, 0, 1.51, "ccc3af", True)
    for x, z in [(3.94, 3.66), (10.44, 4.2)]:
        lane.box(x, z, .43, .43, 0, 1.81, "e0d4bd", True)
        disc(lane, x, z - .21, 1.95, .136, "feae44")
    for i in range(9):
        plant(lane, "Bamboo", -9 + 4 * i, 30.41, 1.59)
    plant(lane, "Hedge", -2, 6.1, 1.75)
    hill = view(world, nodes, 248, 325)
    hill.box(-.3, 4.84, 23, .37, 0, 1.23, "68604e", True)
    for i in range(24):
        x = -11.5 + i * .96
        hill.box(x, 4.43, .91, .51, 0, .49 + .21 * cos(i), "716c61", detail=True)
        hill.box(x + .13, 4.53, .91, .34, .69, 1.11, "837866", detail=True)
        if i % 3:
            plant(hill, "Hedge", x, 4.72, 1.94)
    hill.box(2.71, 12.96, 10.86, 8.4, 0, 6.1, "59605a", True)
    hill.wall(-2.31, 3.25, 8.73, 1.41, 5.58, "282724")
    hill.face([(-2.64, 8.9, 6.21), (3.6, 8.9, 6.21), (3.6, 5.22, 5.03), (-2.64, 5.22, 5.03)], "90948b")
    for x in (-2.42, 3.48):
        hill.box(x, 5.37, .112, .114, 1.26, 5.03, "6c716c")
    for x in (-9, -4, 8.87, 13.7):
        plant(hill, "Canopy", x, 8, 1.45)
    return [long_house, yellow, bounds(lane, -11.92, 20.72, 3.47, 5.89),
            bounds(hill, -12.45, 15, 4, 17.76)]


def construction(world, nodes):
    street = view(world, nodes, 229, 134)
    worksite = plot(street, -17.28, 19.36, 4.23, 21.84, "898984")
    street.box(.86, 14.52, 35.72, 14.84, 4.17, 13.7, "807c86", True)
    street.box(.86, 19.84, 35.72, 4.28, 0, 4.19, "504c44", True)
    for i in range(8):
        x = -16.76 + i * 4.94
        street.box(x, 8.17, .69, 1.93, 0, 4.23, "948e85", True)
        street.box(x, 11.52, .56, .58, 0, 4.32, "857f76", True)
    street.box(.81, 8, 35.68, 1.87, 3.47, 4.22, "aa9e8b")
    street.box(.81, 4.99, 35.82, .16, 0, 1.65, "d2d0cd", True)
    for j in range(23):
        x = -16.96 + j * 1.57
        deflection = .11 * sin(j * 1.47)
        street.face([(x, 6.92, 4.16), (x + .31, 6.76, 7.86), (x + 1.554, 6.94, 7.86),
                     (x + 1.54, 6.84 + deflection, 4.16)], ("a19fa8", "9998a0", "93959b")[j % 3])
        street.wall(x, x + .03, 6.71, 4.17, 13.69, "55545b", detail=True)
        street.wall(x, x + .04, 4.89, 0, 1.65, "8c8b84", detail=True)
        for y in (4.86, 5.79, 6.78):
            disc(street, x + .68, 6.66, y + deflection, .073, "504e50", 6)
    for x in (-9.13, -1.44, 9.94):
        street.wall(x - 2.42, x + 2.42, 4.832, .15, 1.77, "dd9967")
        label(street, x - .15, 4.81, 1.66, .79, .71, (128, 288, 224, 320))
        for j in range(6):
            u = x + 1.06 + j * .18
            street.wall(u, u + .16, 4.79, .31, 1.1 + .07 * j, "e6d9ce", detail=True)
            for k in range(3):
                street.wall(u, u + .13, 4.765, .39 + .226*k, .52 + .226*k, "647077", detail=True)
    office = view(world, nodes, 229, 314)
    office.box(-1.96, 8.3, 4.24, 5.65, 0, 4, "e6decd", True)
    glazing(office, -3.75, -1.87, 5.44, .91, 2.62, 2, "4a4744", "dad3c5")
    glazing(office, -1.65, -.37, 5.44, .08, 2.63, 1, "473d36", "c3bca6")
    for j in range(14):
        x = -4.18 + j * .311
        color = "536d7b" if j % 2 else "e0dccb"
        office.face([(x, 5.36, 3.31), (x + .311, 5.36, 3.31), (x + .311, 4.74, 2.85), (x, 4.74, 2.85)],
                    color, True)
        office.wall(x, x + .311, 4.74, 2.7, 2.86, color, detail=True)
    tank(office, -2.36, 6.71, 4.04)
    office.box(2.1, 8.09, 2.89, 6.74, 0, 2.73, "2d6592", True)
    office.face([(.34, 4.51, 3.31), (3.87, 4.51, 3.84), (3.87, 11.62, 3.84), (.34, 11.62, 3.31)], "6a747c")
    for x in (.78, 3.38):
        office.box(x, 4.87, .065, .076, 2.71, 3.71, "575752", detail=True)
    glazing(office, 1.09, 3.16, 4.68, .94, 1.85, 5, "647575", "e9dbc9")
    label(office, 2.06, 4.63, 1.76, 1.91, .69, (128, 288, 224, 320))
    office.wall(.97, 3.22, 4.65, .1, .81, "dc8841")
    for x in (-3.47, -2.66, .43, 3.81):
        planter(office, x, 4.32, .46)
    plant(office, "Hedge", -3.47, 4.19, 1.14)
    fence = view(world, nodes, 190, 137)
    fence.box(-.93, 6.44, 8.97, .17, 0, 1.78, "597272", True)
    for x in (-1.76, .42):
        fence.box(x, 6.33, .08, .14, 0, 3.33, "554c46")
    fence.wall(-1.74, .38, 6.39, 1.72, 3.25, "295775")
    fence.wall(.58, 2.8, 6.4, 1.77, 2.84, "e8e2c2")
    hatchback(fence.turn(-.94, 4.91, -1j), "8f8067", True)
    scooter(fence.turn(2.23, 5.61, .3 + 1j), "494544")
    for j in range(6):
        plant(fence, "Canopy", -4.34 + 2.6 * j, 10.71 + sin(j), 1.07 + .13 * j)
    garden_drive = view(world, nodes, 164, 262)
    garden(garden_drive, .14, 17.79, 3.72, 25.54, "a69f91")
    house = school_wing(garden_drive, 1.52, 25.86, 6.28, 4.88, 3, "bec9a9")
    garden_drive.box(5.81, 6.61, 5.9, .15, 0, .56, "644843", True)
    for x in (3.04, 4.27, 5.56, 6.49, 7.21, 8.57):
        planter(garden_drive, x, 5.64, .54)
        plant(garden_drive, "Hedge", x, 7.44, 1.76)
        plant(garden_drive, "Canopy", x + .55, 10.99 + .62 * x, .68 + .072 * x)
    return [worksite, bounds(office, -4.46, 4.41, 3.83, 12.44), bounds(fence, -5.65, 11.85, 3.28, 12.55),
            bounds(garden_drive, -1.62, 11.51, 4.58, 24.83), house]


def pool(world, nodes):
    poolside = view(world, nodes, 230, 47)
    poolside.box(-5.71, 13.65, 15.36, 5.31, 0, 9.02, "dbe7ed", True)
    poolside.box(-5.71, 10.42, 15.38, 1.35, 3.37, 5.51, "cedfe5")
    glazing(poolside, -7.52, -4.46, 10.96, .54, 3.29, 4, "2d3130", "ebeddf")
    glazing(poolside, -10.26, -8.26, 10.96, 1.13, 3.12, 2, "4e5050", "ede7d3")
    for j in range(9):
        poolside.wall(-12.28, .83, 10.96, 5.67 + j * .25, 5.82 + j * .25, "727c77", detail=True)
    label(poolside, -5.98, 9.71, 4.17, 4.14, .92, (103, 224, 249, 256))
    for j in range(4):
        poolside.box(-6.2, 7.26 + j * .44, 6.17, .446, 0, (j + 1) * .135, "b6ad99", detail=True)
    poolside.box(-6.2, 10, 6.17, 2.44, 0, .54, "b9b09d", True)
    poolside.box(9.55, 12.93, 14.94, 5.95, 0, 6.25, "d2ccbc", True)
    glazing(poolside, 2.33, 16.86, 9.924, 2.62, 3.52, 13, "525655", "e8e6d3")
    for x in (-1.66, 1.62, 5.31, 9.68, 13.52):
        plant(poolside, "Canopy", x, 8.08, 1.2)
    day = view(world, nodes, 230, 227)
    day.box(2.04, 11.39, 7.46, 1.36, 0, 6.99, "b38881", True)
    day.wall(-1.34, 5.38, 10.68, 2.96, 6.77, "a0a2a2")
    for x, y, radius, c in [(2.81, 5.11, .44, "267447"), (3.85, 4.42, .32, "b85264"), (2.19, 6.04, .23, "528595")]:
        disc(day, x, 10.62, y, radius, c)
    day.box(.14, 7.69, 20.03, .24, 0, 1.82, "c0a58e", True)
    for x, c in enumerate(("548b30", "d08e37", "325caa")):
        day.wall(-9.38, -.29, 7.67, 3.28 + .17 * x, 3.45 + .17 * x, c)
    for x in (-8.43, -4.31, -.5, 3.77, 7.36):
        day.box(x, 7.71, .09, .09, 1.68, 3.74, "655d59")
    day.face([(-.47, 7.53, 3.59), (9, 7.53, 3.32), (9, 11.17, 3.92), (-.47, 11.17, 3.93)], "445e94")
    day.box(-6.87, 6.92, 4.62, .16, 2.12, 3.44, "a13c31")
    label(day, -6.87, 6.81, 4.49, 2.24, 1.13, (85, 256, 267, 288))
    for i, c in enumerate(("bcb5ab", "e4e6d4", "d1d2c9")):
        x = i * 2.91 - 2.39
        hatchback(day.turn(x, 5.31, 1 if not i else -1), c, i == 2)
        world.slab(day.point(x - 1.19, 3.29), day.point(x - 1.19, 7.39), .052, .03, "fff4d2")
    return [bounds(poolside, -13.37, 17.26, 6.76, 16.41), plot(day, -9.9, 10.32, 3.24, 8.75, "9f8977")]


def dali_store(world, nodes):
    shop = view(world, nodes, 13, 217)
    shop.box(7.79, 10.03, 17.46, .91, 0, 8.94, "d4c2a8", True)
    shop.wall(-.83, 16.46, 9.51, 3.64, 8.72, "af3056")
    for j in range(14):
        a = -.83 + j * 1.23
        b = a + 1.23
        h1, h2 = (4.93 - .41 * sin(k * .51) for k in (j, j + 1))
        shop.face([(a, 9.47, 3.64), (a, 9.47, h1), (b, 9.47, h2), (b, 9.47, 3.64)], "d8c2a5")
        shop.face([(a, 9.43, h1), (a, 9.43, h1 + .62), (b, 9.43, h2 + .62), (b, 9.43, h2)], "d07a92")
    label(shop, 3.31, 9.41, 3.58, 5.65, .79, (105, 320, 247, 352))
    disc(shop, .63, 9.37, 6.01, .752, "fbf0dd", 20)
    disc(shop, .63, 9.33, 6.01, .69, "bc354a", 20)
    for i in range(13):
        a = i * tau / 13
        disc(shop, .52 + .38 * cos(a), 9.28, 6.09 + .36 * sin(a), .147,
             ("f5b842", "699649", "d9613b", "f9dc71")[i % 4], 6)
    for x in (-.76, 4.22, 9.3, 14.52):
        shop.box(x, 6.04, .139, .154, .04, 3.27, "ded5c5", True)
        shop.box(x, 6.04, .207, .217, .01, .29, "a1988e", detail=True)
    shop.face([(-.98, 5.77, 3.14), (16.71, 5.77, 3.14), (16.71, 9.65, 3.65),
               (-.98, 9.65, 3.65)], "996569")
    for z, y, tint in [(5.74, 3.04, "925c64"), (5.84, 3.13, "7c5058"), (5.97, 3.22, "a36e71")]:
        shop.wall(-1.01, 16.8, z, y, y + .115, tint)
    for i in range(28):
        x = -.81 + .6 * i
        shop.wall(x, x + .033, 9.53, .08, 3.54, "a99989", detail=True)
    for i, x in enumerate((.13, 1.39, 2.21, 3.58, 4.96, 6.67, 8.38, 10.17)):
        scooter(shop.turn(x, 7.66, 1 + .15j), ("413939", "535459", "2a292e", "ac6547")[i % 4])
        world.slab(shop.point(x - .41, 6.17), shop.point(x - .41, 9.21), .038, .035, "dedbc6", detail=True)
    for x in (-5.18, -1.68):
        shop.box(x, 6.29, .24, .23, 0, .79, "b7a165", True)
        shop.box(x, 6.29, .28, .26, .77, .91, "cdc1a9", detail=True)
    shop.box(-1.66, 6.31, .089, .102, 0, 4.86, "5f5c56", True)
    sign = shop.turn(-1.66, 6.31, 1 + .67j)
    sign.box(0, 0, .87, .12, 3.56, 4.73, "333139")
    disc(sign, 0, -.11, 4.21, .282, "b1372f")
    sign.wall(-.23, .23, -.14, 4.15, 4.25, "efc458")
    shop.wall(-5.22, -2.19, 6.28, .79, .85, "f2ead6", detail=True)
    for j in range(4):
        shop.wall(-4.83 + j * .75, -4.57 + j * .75, 6.24, .79, .85, "bd3529", detail=True)
    garage = shop.turn(-10.44, 19.72)
    for x in (-5.51, 0, 5.51):
        garage.box(x, 0, .17, .19, 0, 3.72, "636c6b", True)
        garage.box(x, 0, .34, .36, 0, .48, "dfad44", True)
    for side in (-1, 1):
        garage.face([(0, -.61, 4.56), (6.24 * side, -.61, 3.62), (6.24 * side, 7.93, 3.62), (0, 7.93, 4.56)], "694842")
        rod(garage, 0, 4.49, side * 6.24, 3.54, -.61, .14, "a85d57")
    for x in (-4.23, -1.51, 1.35, 4.17):
        hatchback(garage.turn(x, 3.16), "67685c" if x < 0 else "c8c7c0")
    shop.box(-15.98, 18.94, .21, .24, 0, 5.16, "a83954", True)
    shop.box(-15.98, 18.94, 2.49, .74, 4.74, 6.35, "a83954")
    label(shop, -15.98, 18.54, 2.23, 5.19, .65, (105, 320, 247, 352))
    for j in range(7):
        world.slab(shop.point(-21.18 + j * 2.58, 9.27), shop.point(-21.18 + j * 2.58, 14.42), .08, .031, "ddc789")
    return [plot(shop, -24.11, -1.12, 4.61, 29.66, "928882"),
            plot(shop, -1.11, 16.84, 3.82, 10.62, "918b7e")]


def corrugated_hall(frame, width, depth, color, roof, opening):
    r = width / 2
    frame.box(0, 3.28 + depth / 2, width, depth - 6.56, 0, 4.64, color, True)
    for side in (-1, 1):
        x = r * side
        frame.face([(0, -.31, 5.68), (x, -.31, 4.57), (x, depth, 4.57), (0, depth, 5.68)], roof)
        frame.face([(0, 0, 5.68), (x, 0, 4.57), (0, 0, 4.57)], color)
        rod(frame, 0, 5.68, x, 4.57, -.31, .103, "888879")
        wall = frame.turn(x, 0, -side * 1j)
        wall.wall(0, side * 6.56, 0, 0, 4.62, color, True)
        for z in (3.46, 8.18):
            glazing(wall, side * z - .82, side * z + .82, -.068, 1.48, 2.72, 4, "514d43", "8e897f")
    frame.wall(-r, r, 6.49, 0, 4.58, "322f2c", True)
    if opening:
        frame.wall(-r, r, 0, 3.91, 4.64, color)
        for x in (-r + .16, 0, r - .16):
            frame.box(x, .03, .24, .24, 0, 3.92, color, True)
        frame.wall(-r + .21, -.16, .26, .14, 3.9, "514a42", True)
        for j in range(22):
            y = .28 + j * .162
            frame.wall(-r + .21, -.16, .24, y, y + .023, "6a6054", detail=True)
    else:
        frame.wall(-r, r, 0, 0, 4.64, color, True)
        for j in range(ceil(width / .171)):
            x = -r + j * .171
            frame.wall(x, x + .029, -.03, .05, 4.56, "8b9890", detail=True)
        glazing(frame, .41, r - .46, -.062, 1.35, 2.48, 5, "5d6665", "d4d4c7")
    return bounds(frame, -r, r, -.34, depth)


def xinglong_yard(world, nodes):
    yard = view(world, nodes, 86, 296)
    garden(yard, 1.53, 14.6, 18.14, 20.36, "a59777")
    sheds = [corrugated_hall(yard.turn(-5.57, 8.62), 5.31, 15.54, "aec5b9", "78857a", False),
             corrugated_hall(yard.turn(7.49, 7.81), 6.42, 15.03, "d1cbb8", "7f8079", True)]
    yard.wall(4.17, 10.81, 7.43, 4.29, 4.64, "e5d39a")
    yard.box(4.34, 6.71, .079, .079, 0, 1.37, "6e6960", detail=True)
    yard.wall(4.17, 4.48, 6.65, .83, 1.44, "e7c566", detail=True)
    for j in range(9):
        x = -7.82 + .513 * j
        yard.box(x, 7.82, .49, .44, 0, .47, "c09949", True)
        rod(yard, x - .26, .48, x + .13, .03, 7.58, .121, "363731")
    canopy = yard.turn(1.27, 10.12)
    for s in (-1, 1):
        canopy.face([(0, 0, 3.43), (s * 2.51, 0, 2.79), (s * 2.51, 4.28, 2.79), (0, 4.28, 3.43)],
                    "645087" if s < 0 else "81739e")
        rod(canopy, 0, 3.43, s * 2.51, 2.79, -.04, .09, "dcb751")
        for z in (.07, 4.18):
            canopy.box(s * 2.36, z, .056, .057, 0, 2.88, "716d68", True)
    hatchback(canopy.turn(-.49, 2.05, -1), "d7d6c3")
    hatchback(yard.turn(.06, 20.17), "88734b", pickup=True)
    vendor(yard, 3.08, 9.51, "4f7761", True)
    for i in range(6):
        x, z, w = 3.82 - .21 * i, 5.82 + .55 * i, .26 + .04 * cos(i)
        for k in range(8):
            a, b = k * pi / 4, (k + 1) * pi / 4
            yard.face([(x + w * cos(t), z + w * sin(t), y) for t, y in [(a, .04), (a, .52), (b, .52), (b, .04)]],
                      "2056ac" if i != 4 else "cf9b46", True)
            yard.face([(x + w * cos(a), z + w * sin(a), .41), (x + w * cos(b), z + w * sin(b), .41),
                       (x, z, .411)], "1e365d", True)
    for j in range(9):
        plant(yard, "Weeds", -.68 + .12 * sin(j), 5.4 + .7 * j, .46)
    return [*sheds, bounds(yard, -1.48, 4.73, 3.91, 22.82)]


def xiaping_site(world, nodes):
    site = view(world, nodes, 200, 264)
    lawn = plot(site, -16.8, .48, 5.42, 25.1, "79924d")
    garden(site, 5.61, 16.36, 8.75, 18.95, "9c998b")
    site.box(-3.29, 35.85, 10.49, 14.67, 0, 10.34, "e5e4d9", True)
    site.box(3.26, 36.62, 4.21, 14.29, 0, 7.26, "e5e4df", True)
    for j in range(3):
        y = j * 3.33
        for x in (-7.12, -2.39):
            glazing(site, x, x + 1.36, 28.45, y + 1.11, y + 2.58, 2, "434e4d", "c7c8c1")
        site.box(-3.28, 28.42, 10.55, .39, y + 3.04, y + 3.37, "afa994")
    for x in (-8.52, -5.37, 1.81):
        site.box(x, 28.21, .53, .49, 0, 10.99, "bcbba9")
    for x in (2.34, 4.86):
        site.box(x, 29.51, .22, .29, 0, 8.01, "bcbba9")
    site.wall(2.96, 4.02, 29.41, .04, 2.79, "474a45")
    guardhouse(site, 8.25, 23.47, "dfdfd7")
    site.box(8.25, 23.41, 3.91, 3.82, 2.91, 3.68, "e5e4dc")
    for x in (7.57, 9.07):
        site.box(x, 21.56, .087, .08, 3.64, 4.29, "878a81")
    site.wall(6.74, 9.56, 21.52, 4.21, 4.3, "76786c")
    for x in (1.04, 4.01, 8.34):
        site.box(x, 8.13, .47, .49, 0, 1.89, "cdc8b8", True)
    railing(site, 1.05, 3.79, 8.11, "656d6d", 1.51)
    for j in range(9):
        x = 4.26 + j * .43
        rod(site, x, .22, x + .44, 1.34, 8.08, .046, "686763")
        rod(site, x + .44, .22, x, 1.34, 8.08, .048, "9fa398")
        site.wall(x, x + .057, 8.04, .15, 1.41, "898b80")
        disc(site, x, 8.01, .12, .094, "424944", 6)
    railing(site.turn(.94, 8.26, -1j), 0, 11.64, 0, "738072", 1.7)
    railing(site, -19, .9, 19.94, "788779", 1.87)
    for x in (-13.01, -10.34, -4.85):
        plant(site, "Palm", x, 14.73, .65)
    for j in range(6):
        plant(site, "Canopy", 6.88 - 5.09 * j, 46.21, 1.88)
        plant(site, "Hedge", -8.18 - 1.15 * j, 12.78, .97)
    plant(site, "Canopy", -8.03, 8.59, 1.57)
    scooter(site.turn(-5.52, 7.28, .14 + 1j), "292c2c")
    for x in (-6.32, -5.74):
        site.box(x, 9.94, .064, .071, 0, 2.04, "767b72")
    site.wall(-6.62, -5.04, 9.9, 1.06, 1.87, "265b42")
    for j in range(7):
        site.box(-2.93, 7.72 + j, .26, .68, 0, .24, "999887")
    return [lawn, bounds(site, -12.47, 8.63, 7.31, 43.58), bounds(site, 6.19, 10.27, 21.44, 26.1)]


def linan_courts(world, nodes):
    f = view(world, nodes, 178, 31)
    school = f.turn(-12.89, 19.78, 30.01-.43j)
    school.wall(-30, .07, -.22, .03, 9.61, "eabd66")
    for i in range(6):
        x = -27.5+5*i
        for y in (4.03, 7.24):
            glazing(school, x-1.76, x+1.76, -.26, y, y+1.83, 4, "485054", "e0e0cd")
            school.box(x, -.34, 3.68, .27, y-.14, y, "6c814a", detail=True)
        glazing(school, x-1.65, x+1.65, -.29, .11, 2.83, 4, "423f32", "704c3a")
        school.box(x+1.78, -.98, .35, 1.61, 0, 3.12, "ebbf6d")
        school.box(x+1.78, -1.8, .36, .18, .14, .98, "bb6046")
    school.box(-14.96, -1, 30.52, 2.42, 3.07, 3.29, "87a05b")
    school.box(-14.96, -.39, 30.35, .49, 6.19, 6.34, "667c42")
    east = f.turn(-12.89, 19.78, .039-1j)
    for i in range(9):
        a, b = [j*pi/18 for j in (i, i+1)]
        edge = [(1.94*cos(t)-2.04, 2.51+sin(t)) for t in (a, b)]
        east.face([(x, z, y) for x, (z, y) in [(-1.97, edge[0]), (13.93, edge[0]),
                                                (13.93, edge[1]), (-1.97, edge[1])]],
                  "9aaf7d" if i%2 else "879675")
        for x in (-1.97, 1.96, 5.89, 9.82, 13.93):
            east.face([(x+u, z-.028, y+.027) for u, (z, y) in [(0, edge[0]), (.08, edge[0]),
                                                                  (.08, edge[1]), (0, edge[1])]], "e4e1d6", True)
    for face, start, end in ((school, -30, .2), (east, -.31, 13.96)):
        face.box((start+end)*.5, -.31, end-start, .72, 9.42, 10.02, "748d52")
        for i in range(ceil((end-start)/.65)):
            face.box(start+.65*i, -.31, .32, .68, 10, 10.22, "88a45b", detail=True)
    for x, z in ((-28.43, .62), (-1.2, .59), (-28.35, 10.93), (-1.08, 11.84)):
        for j in range(10):
            a, b = [k*pi/5 for k in (j, j+1)]
            ring = [(x+1.45*cos(t), z+1.45*sin(t)) for t in (a, b)]
            school.face([(*ring[0], 9.74), (*ring[1], 9.74), (*ring[1], 11.4), (*ring[0], 11.4)],
                        "7ea4c2" if j%3 else "607d9c")
            school.face([*((x+1.93*cos(t), z+1.93*sin(t), 11.32) for t in (a, b)),
                         (x, z, 14.62)], ("cc694b", "de7953", "c56045")[j%3])
    plot(f, -41.93, -5.17, 5.35, 19.17, "849c4d")
    garden(f, -8.41, 25.03, 7.24, 16.52, "b1ae9e")
    side = f.turn(-5.24, 1.51, 1+.107j)
    front = f.turn(-5.24, 1.51, -1j)
    for frame, start, end in ((side, -35.55, 0), (front, 0, 16.1), (front, 21.24, 32.14)):
        railing(frame, start, end, 0, "62a592", 1.31)
        frame.box((start+end)*.5, 0, end-start, .32, .02, .48, "958f83")
        for y in (.16, .29, .41, 1.32):
            frame.wall(start, end, -.175, y, y+.033, "686860", detail=True)
    for x, z, scale in ((-32, 7, 1.61), (-24, 13, 1.12), (-14, 8.8, 1.42), (-9, 13.57, 1.19)):
        plant(f, "Canopy", x, z, scale)
    f.box(-5.87, 11.24, .15, .15, 0, 8.28, "807963", True)
    f.box(-5.87, 11.16, 1.02, .22, 2.89, 8.37, "1b3056")
    label(f, -5.87, 11.03, .97, 3.06, 5.15, (384, 192, 416, 352))
    corner_mirror(f, -4.82, 10.41)
    for j in range(74):
        x = -7.81-(j%13)*1.81+.5*sin(j)
        z = -10.53+(j//13)*.81+.39*cos(j)
        plant(f, "Weeds", x, z, 2.41+.55*cos(j))
        if j%4 == 0:
            plant(f, "Brush", x, z, 1.49+.51*sin(j))
    side.box(-1.33, -6.78, 1.13, .67, 0, 1.21, "b7b9b2", True)
    side.box(-1.33, -6.78, 1.18, .73, 1.19, 1.26, "8e908c")
    for x in (-1.58, -1.07):
        side.wall(x-.23, x+.23, -7.13, .12, .92, "d59d36")
        for y in (.32, .68):
            rod(side, x-.187, y-.132, x+.187, y+.132, -7.15, .123, "332e2d")
    office = f.turn(5.36, 12.2, 1j)
    plot(f, 5.38, 28.14, 17.68, 30.97, "738b4e")
    garden(f, 12.36, 21.46, 13.25, 5.29, "bfbbac")
    garden(f, 18.77, 26.36, 5.21, 8.98, "b8b4a6")
    for frame, span in ((office, -6.43), (office.turn(-12.17, 0), -5.71),
                        (f.turn(5.36, 12.2, 1-.231j), 23.12),
                        (f.turn(5.36, 5.02, -1+.231j), -18.72)):
        frame.box(span*.5, 0, abs(span), .33, 0, .79, "706561", True)
        frame.box(span*.5, 0, abs(span)+.03, .36, .76, .84, "8f796b")
        for y in (.15, .32, .49, .66):
            frame.wall(min(0, span), max(0, span), -.183, y, y+.021, "a09b8f", detail=True)
        for x in (0, span):
            frame.box(x, 0, .43, .48, .01, 1.29, "827b74", True)
    for j in range(12):
        plant(f, "Hedge", 7.4+1.6*j, 14.7+.36*j, .96)
    for x, z in ((8, 15.8), (13, 18), (23, 21), (27, 20), (26, 27), (13, 1), (8.4, 1.1)):
        plant(f, "Canopy", x, z, 1.97+.38*cos(x))
    corner_mirror(f.turn(5.61, 5.63, 1j), 0, 0)
    for x, z, direction, color in ((9.12, 26.33, -1, "b1b4b6"), (12.1, 26.53, -1, "383d42"),
                                   (22.97, 24.02, -1j, "e6e2db")):
        hatchback(f.turn(x, z, direction), color)
    for x, a, b in ((-4.11, 1.06, 11.94), (4.07, -8.66, 5.07), (4.02, 11.02, 16.43)):
        world.slab(f.point(x, a), f.point(x, b), .119, .022, "c55444", kind="paint")
    return [bounds(f, -41.93, -4.54, 1.32, 33.94), bounds(f, -31.52, -4.89, -12.2, -3.87),
            bounds(f, 4.81, 28.95, 11.84, 31.02), bounds(f, 5.03, 23.97, -4.57, 6.42)]


def transformer_bank(f):
    f.box(2.42, 4.35, 4.23, 1.14, 0, .23, "9d9d96", True)
    for i, (x, width) in enumerate(((.91, .94), (1.78, .69), (2.5, .68), (3.22, .68), (3.95, .69))):
        f.box(x, 4.34, width, .81, .23, 1.22, "818481" if i else "8e8e88", True)
        f.box(x, 4.34, width+.016, .87, 1.21, 1.25, "979b95", detail=True)
        f.wall(x-width*.49, x+width*.49, 3.927, .28, .36, "494e4f", detail=True)
        f.wall(x-.031, x+.031, 3.91, .57, .68, "2a3132", detail=True)
        if i:
            f.wall(x-width*.48, x+width*.48, 3.926, .668, .69, "464849", detail=True)
        for j in range(3):
            f.wall(x-.21, x-.09, 3.917, .94+j*.056, .961+j*.056, "b7b9aa", detail=True)
    for x in (4.14, 4.39):
        rod(f, x-.08, .04, x+.08, .2, 3.763, .101, "302c29")


def linan_parking(world, nodes):
    f = view(world, nodes, 67, 123)
    transformer_bank(f)
    mesh_fence(f, .26, 4.83, 5.27, 1.62)
    for x in (.26, 4.83):
        mesh_fence(f.turn(x, 5.27, -1j), -1.42, 0, 0, 1.62)
    corner_mirror(f.turn(-.28, 4.12, 1-.37j), 0, 0)
    lane = f.turn(-.22, 4.68, 1-.761j)
    lot = lane.turn(0, 0, 1j)
    plot(lot, -17.28, -2.91, -.12, 4.56, "b2ac9d")
    plot(lot, -17.28, -11.54, 4.56, 11.32, "a7a097")
    for a, b in ((-16.66, -9.03), (-4.53, -.12)):
        lot.box((a+b)/2, .62, b-a, .62, 0, .54, "986a54", True)
        for y in (.16, .32, .48):
            lot.wall(a, b, .303, y, y+.02, "c9b9a9", detail=True)
        for j in range(int((b-a)/.73)):
            plant(lot, "Hedge", a+j*.73+.38, .67, .42+.08*sin(j))
    lot.box(-9.29, .99, .87, .28, .45, 2.12, "44484a", True)
    lot.wall(-9.67, -8.93, .837, .57, 2.05, "d5d7ce")
    disc(lot, -9.29, .807, 1.83, .16, "b19b5f")
    for y in (.79, 1.12, 1.45):
        lot.wall(-9.56, -9.07, .804, y, y+.13, "445565", detail=True)
    lot.box(-8.79, 2.52, .46, .58, 0, 1.03, "c99447", True)
    lot.box(-6.62, 2.52, 4.1, .09, .86, .97, "efebd6")
    for j in range(6):
        x = -8.45+.65*j
        lot.wall(x, x+.25, 2.461, .86, .97, "b95942", detail=True)
    for x in (-9.47, -4.4):
        traffic_cone(lot, x, .01)
    for x in (-15.98, -13.44):
        world.slab(lot.point(x, 4.84), lot.point(x, 10.98), .086, .034, "ede7ce", detail=True)
    hatchback(lot.turn(-14.71, 8.33, -1), "757a7e", True)
    world.slab(lane.point(-.66, 0), lane.point(-.66, 16.71), .11, .022, "c45342", kind="paint")
    world.slab(lane.point(-.91, 0), lane.point(-.91, 16.71), .12, .022, "ede9d6", kind="paint")
    return [bounds(f, -.41, 5, 3.65, 5.42), bounds(lot, -17.28, -.12, -.14, 4.67),
            bounds(lot, -17.28, -11.54, 4.56, 11.32)]


def southern_yards(world, nodes):
    from zhushan_fields import banana_clump, cultivated_plot

    f = view(world, nodes, 233, 127)
    garden(f, 7.49, 8.4, 6.56, 9.62, "aaa392")
    for z in (3.71, 13.17):
        f.box(7.86, z, 5.78, .18, 0, .72 if z < 5 else .36, "736d64", True)
    f.box(4.99, 10.1, .17, 6.22, 0, .61, "827b6e", True)
    f.box(4.62, 9.47, .5, 1.13, .24, .73, "c8593c", detail=True)
    for j in range(5):
        planter(f, 5.23+j*.79, 2.77-.31*sin(j), .54+.14*cos(j))
    for j in range(3):
        planter(f, 6.14+1.51*j, 12.67, .69)
    areas = [bounds(f, 4.31, 10.82, 1.97, 13.33)]
    f = view(world, nodes, 233, 217)
    yard = bounds(f, -1.8, 10.84, 5.72, 22)
    areas.append(yard)
    world.flat(yard, .021, "75844c", "leaves", 4.2)
    garden(f, 3.46, 11.7, 1.19, 11.96, "8c877a")
    rng = Random(233)
    banana_clump(f.turn(-.68, 8.76), 2.73, rng)
    beds = bounds(f, -1.68, 2.52, 10.64, 18.82)
    cultivated_plot(f.turn(.42, 10.64), beds, 8.18, 4.2, 1.37, "beds", rng)
    for x, z, size in ((.53, 20.43, .92), (5.46, 19.52, .77), (8.59, 20.9, .94)):
        plant(f, "Canopy", x, z, size)
    for j in range(11):
        plant(f, "Brush", -.91+j, 19.52+.57*sin(j), .85+.26*cos(j))
        plant(f, "Weeds", -1.25+.34*j, 6.28+1.53*(j%3), .57+.21*cos(j))
        plant(f, "Brush", 5.23+.43*j, 7.88+sin(2*j), .53+.23*sin(j))
    for x, z in ((2.29, 6.22), (4.57, 6.54), (5.07, 6.27), (9.61, 9.83)):
        planter(f, x, z, .42)
    for left, right, z in ((-1.46, 2.34, 7.21), (4.62, 10.57, 11.84), (4.62, 10.57, 15.09)):
        for x in (left, right):
            f.box(x, z, .28, .28, .02, .24, "6f6256", detail=True)
            f.box(x, z, .058, .058, .24, 1.98, "787a75", detail=True)
        f.box((left+right)/2, z, right-left+.21, .052, 1.89, 1.94, "646866", detail=True)
    for x in (4.62, 10.57):
        f.box(x, 13.46, .047, 3.52, 1.94, 1.98, "91938d", detail=True)
    for x, z, hem, color in ((5.31, 11.84, .74, "353432"), (6.17, 11.84, .91, "ac3945"),
                             (7.06, 11.84, .84, "7998b6"), (8.22, 11.84, .77, "e3e0d2"),
                             (9.8, 11.84, .98, "c47a84"), (6.19, 15.09, .86, "d5cbb1"),
                             (7.44, 15.09, .62, "4e586e")):
        for side in (-1, 1):
            rod(f, x, 1.91, x+side*.25, 1.72, z, .027, "494746")
            f.face([(x, z, 1.78), (x+side*.26, z, 1.74), (x+side*.3+.08, z+.14, hem),
                    (x+.08, z+.04, hem-.04)], color, True)
            f.face([(x+side*.23, z, 1.74), (x+side*.43, z, 1.52), (x+side*.24, z, 1.39)], color, True)
    f = view(world, nodes, 198, 51)
    wall = f.turn(1.73, 4.16, 1+.145j)
    for j in range(2):
        x = .28+1.71*j
        wall.box(x, 0, .18, .31, 0, 1.63, "827e70", True)
        for k in range(4):
            wall.box(x+.86, 0, 1.68, .18, k*.37, k*.37+.34, "8d8779" if k%2 else "938e82")
    plant(f, "Canopy", 4.91, 6.88, 1.16)
    for j in range(6):
        plant(f, "Brush", 1.93+.68*j, 4.88, .61+.26*sin(j))
    corner_mirror(f, .67, 4.13)
    traffic_cone(f, 1.05, 3.77)
    areas.append(bounds(f, .58, 5.61, 3.54, 7.52))
    side = view(world, nodes, 196, 257)
    parking_canopy(side.turn(6.73, 4.31), 7.93, 2, 6.87, 3.28)
    for x, z, color in ((8.28, 6.93, "415456"), (10.84, 8.91, "484743"), (13.39, 7.42, "353636")):
        hatchback(side.turn(x, z, -1), color, x < 9)
    field = side.turn(14.7, 4.29, 1+.277j)
    mesh_fence(field, 0, 10.79, 0, 1.57)
    field.box(2.63, -.037, 1.26, .089, 0, 1.59, "a4b4a9", True)
    for j in range(19):
        plant(field, "Weeds", j*.51, 1.52+.88*cos(j), .67+.16*sin(j))
    areas.extend([bounds(side, 6.71, 14.74, 4.19, 11.22), bounds(field, -.13, 10.95, -.19, 2.61)])
    return areas


def jiazheng_banks(world, nodes):
    f = Frame(world, -200.05+548.71j, -100.16+10.36j)
    world.flat(bounds(f, -14.14, 81.28, 5.91, 22.42), .039, "637b73", "grain", 7.8)
    for x in (-13.98, 81.14):
        f.box(x, 14.21, .36, 16.59, 0, .77, "949082", True)
    f.box(33.58, 22.58, 95.31, .52, 0, 1.22, "918d82", True)
    railing(f.turn(0, 22.58), -14.1, 81.21, 0, "bbbab1", 2.18)
    for i in range(18):
        x = -12.13+i*5.28
        plant(f, "Canopy", x, 24.29+.43*sin(i), 1.07+.31*cos(i))
        for j in range(3):
            y = .21+j*.31
            f.wall(x-1.87, x+3.42, 22.3, y, y+.016, "777568", detail=True)
    for i in range(29):
        x = -13.99+i*3.38
        f.box(x, 5.88, .47, .49, 0, 1.61, "d4ccba", True)
        f.box(x, 5.88, .57, .56, 1.61, 1.74, "9d4536")
        if i == 28:
            break
        f.box(x+1.69, 5.88, 3.39, .31, 0, .49, "aba493", True)
        f.box(x+1.69, 5.88, 3.39, .1, 1.32, 1.41, "783a33")
        for j in range(14):
            u = x+.3+j*.211
            f.wall(u, u+.069, 5.87, .46, 1.38, "874537", detail=True)
        if i%4 != 1:
            f.box(x+1.69, 5.29, 3.27, .72, 0, .39, "a2927e", True)
            for j in range(3):
                plant(f, "Hedge", x+.59+j*1.1, 5.18, .77+.09*cos(i+j))
    for x in (-8.6, 3.8, 18.26):
        scooter(f.turn(x, 4.19, .16+1j), "616768")
    side = Frame(world, -167+500j, -61.73+69.32j)
    side.box(4.54, 5.09, 8.1, .24, 0, 1.53, "949388", True)
    for x in (.61, 4.53, 8.48):
        side.box(x, 5.09, .23, .34, 0, 1.66, "afab9b", True)
    garden(side, 13.48, 6.38, 8.14, 5.78, "a7a295")
    return [bounds(f, -14.21, 81.47, 3.61, 25.12), bounds(side, .38, 17.52, 4.85, 9.32)]


def southern_roadsides(world, nodes):
    from zhushan_fields import banana_clump, cultivated_plot

    f = view(world, nodes, 129, 174)
    bank = f.turn(-1.31, 8.32, -1j)
    transformer_bank(bank)
    f.box(-5.88, 13.55, 1.11, 1.63, .02, 1.61, "90958e", True)
    world.slab(f.point(-4.17, 2.91), f.point(-4.27, 22.72), .108, .021, "ba493b", kind="paint")
    areas = [bounds(f, -6.64, -4.88, 8.51, 14.52)]
    f = view(world, nodes, 234, 132)
    for side in (-1, 1):
        x = side*4.73
        face = f.turn(x, 0, side*1j)
        face.box(0, 0, 10.23, .33, 0, 1.04, "70675f", True)
        face.wall(-5.12, 5.12, -.187, .76, .97, "dba434")
        for z in (-5, 5):
            f.box(x+.48*side, z, 1.27, .32, 0, 1.04, "655e53", True)
            f.wall(x+.48*side-.61, x+.48*side+.61, z-.18, .76, .97, "dba434")
            for j in range(3):
                u = x+.48*side-.36+.28*j
                f.wall(u, u+.15, z-.18, .21, .76, "dba434", detail=True)
        areas.append(bounds(face, -5.21, 5.21, -.22, 1.14))
    f = view(world, nodes, 232, 38)
    garden(f, -3.34, 12.48, 4.87, 16.03, "a2a097")
    garden(f, 1.37, 13.72, 4.36, 18.03, "788244")
    hall = f.turn(-4.32, 21.1)
    site = corrugated_hall(hall, 7.71, 9.32, "c4c3b7", "777870", True)
    hall.wall(.14, 3.63, .06, .03, 2.81, "b9b7ac", True)
    for i in range(24):
        x = .17+i*.143
        hall.wall(x, x+.023, .032, .12, 2.81, "868679", detail=True)
    for x in (.18, 1.51):
        f.box(x, 21.1, .09, .09, 0, 5.87, "706e63", True)
    for i in range(3):
        y = i*1.86
        rod(f, .18, y, 1.51, y+1.85, 21.1, .052, "686663")
        rod(f, 1.51, y, .18, y+1.85, 21.1, .052, "686663")
    f.box(.85, 21.1, 1.8, 1.54, 5.83, 5.93, "828782")
    tank(f, .85, 21.1, 5.93)
    net = bounds(f, 3.6, 25.61, 6.54, 27.42)
    cultivated_plot(f.turn(14.6, 6.54), net, 20.88, 22, 5.4, "net", Random(232))
    areas.extend([site, net, bounds(f, -7.64, 3.59, 4.46, 22.12)])
    f = view(world, nodes, 130, 317)
    garden(f, 8.72, 2.46, 8.43, 15.88, "a7a199")
    garden(f, 9.31, 19.34, 8.65, 5.04, "c7c3b5")
    rng = Random(130)
    for i in range(7):
        banana_clump(f.turn(7.56+5.22*rng.random(), 23.76+i*.79), 1.64+.21*i, rng)
    for z in (3.94, 13.46):
        f.box(-5.31, z, .44, 1.93, .35, .51, "b4b3a6", True)
        for end in (-.66, .66):
            f.box(-5.31, z+end, .34, .16, 0, .35, "939489", True)
    areas.append(bounds(f, 5, 13.78, 16.78, 29.87))
    for n, heading, start, end in ((130, 317, -8.84, 26.23), (131, 332, -27.48, 25.53)):
        street = view(world, nodes, n, heading)
        world.slab(street.point(-4.13, start), street.point(-4.13, end), .114, .021, "e7af42", kind="paint")
    f = view(world, nodes, 131, 332)
    f.box(-4.83, 5.21, .74, 1.86, 0, 1.26, "b7c5b7", True)
    f.box(-4.83, 5.21, .84, 1.95, 1.26, 1.34, "c9d0c1")
    for z, color in ((10.25, "354d7a"), (16.52, "c8c9bf")):
        hatchback(f.turn(-5.37, z, -1), color)
    areas.append(bounds(f, -6.32, -4.41, 4.17, 18.79))
    f = view(world, nodes, 132, 248)
    garden(f, .43, 7.78, 8.69, 6.42, "a19a8a")
    hatchback(f.turn(-.91, 8.48), "546161", True)
    hatchback(f.turn(3.63, 11.56), "373b42")
    areas.append(bounds(f, -3.99, 4.82, 4.27, 14.1))
    f = view(world, nodes, 257, 251)
    for x in (4.13, 6.59):
        world.slab(f.point(x, 1.34), f.point(x-.91, 39.36), .087, .032, "e6e1d5")
    for j in range(7):
        z = 1.34+j*6.33
        world.slab(f.point(4.13-.15*j, z), f.point(6.59-.15*j, z), .087, .032, "e6e1d5")
    parking_strip = bounds(f, 4.38, 14.71, -4.1, 48.1)
    world.flat(parking_strip, .018, "a89e8c", "grain", 2.3)
    garden_bed(f, 6.2, 4.44, 2.21, 3.12, .42)
    for i in range(32):
        plant(f, "Weeds", 13.91+sin(i), i*1.58-2.44, 1.92+.36*cos(i))
        if i%3 == 0:
            plant(f, "Brush", 16.41+sin(i), i*1.58, 1.48+.21*sin(i))
    areas.append(parking_strip)
    f = Frame(world, 31.34+444.39j, -1-1j)
    orchard = plot(f, -14.43, 5.04, 5.04, 27.88, "687641")
    for x in (-13.14, -10.56, -7.98, -5.4, -2.82, -.24, 2.34):
        world.slab(f.point(x, 5.25), f.point(x, 9.63), .083, .032, "e1dfd6", detail=True)
        plant(f, "Canopy", x+.21*sin(x), 12.85+2.12*cos(x), .79+.41*sin(x))
        plant(f, "Camphor", x+.7*cos(x), 20.4+2.21*sin(x), .98+.39*cos(x))
        plant(f, "Brush", x, 10.28, .81+.34*cos(x))
    for i in range(42):
        x = -27.41+i*1.13
        plant(f, "Weeds", x, -6.34+.1*sin(i), 1.66+.43*cos(i))
        plant(f, "Brush", x+.31, -7.75+sin(i), 1.38+.27*sin(i))
    areas.append(orchard)
    return areas


def jiazheng_farm(world, nodes):
    from zhushan_fields import banana_clump

    road = Frame(world, 181.95+712.84j, .3824+.924j)
    f = road.turn(-3.47, 0, -1j)
    yard = plot(f, -5.23, 42, -.41, 20.73, "9f998a")
    for a, b in ((-5, 7.31), (15.46, 41.2)):
        f.box((a+b)/2, .12, b-a, .23, 0, 2.14, "deddd3", True)
        for j in range(int((b-a)/.28)):
            u = a+j*.28
            f.wall(u, u+.031, -.028, .14, 2.14, "a9aea8", detail=True)
        f.wall(a, b, -.034, .03, .31, "86847b")
    for x in (7.28, 15.47):
        f.box(x, .21, .43, .45, .02, 2.54, "93958e", True)
    for j in range(14):
        f.wall(7.44, 15.38, .4, .16+j*.132, .25+j*.132, "aeafaa", True)
    for j in range(5):
        f.box(7.46+j*1.98, .41, .077, .086, 0, 2.01, "777d75")
    for j in range(3):
        x = 9.63 + j*3.12
        turned(f, x, 6.9, [(1.43, .21, "786352"), (3.22, 1.31, "988573"),
                            (7.72, 1.31, "867462"), (8.61, .19, "8b8072"), (8.78, .19, "9f9384")], 12)
        for y in (3.24, 5.51, 7.65):
            turned(f, x, 6.9, [(y, 1.35, "6e665b"), (y+.081, 1.35, "71685b")], 12)
        for dx in (-1, 1):
            rod(f, x+dx, .15, x-dx, 2.88, 5.94, .083, "6b6056")
            for z in (5.97, 7.83):
                f.box(x+dx, z, .13, .13, 0, 3.33, "68625a", True)
    f.box(24.35, 9.88, 12.82, 7.74, 0, 3.25, "a8a69c", True)
    f.face([(17.48, 4.81, 3.22), (31.32, 4.81, 3.22), (31.32, 14, 4.43), (17.48, 14, 4.43)], "934334")
    f.wall(17.48, 31.32, 4.81, 3.11, 3.24, "a24a3a")
    glazing(f, 19.31, 25.45, 5.99, 1.07, 2.64, 5, "505d58")
    f.wall(26.14, 28.12, 5.97, .02, 2.78, "594b41")
    tank(f, 29.2, 12.81, 4.33)
    rng = Random(144)
    for j in range(44):
        z = j*1.69-12
        plant(road, "Weeds", 3.84+.11*cos(j), z, 1.45+.52*sin(j))
        plant(road, "Brush", 4.03+.34*sin(j), z+.41, 1.22+.48*cos(j))
        if j%3 == 1:
            banana_clump(road.turn(4.89, z), 2.84+.73*cos(j), rng)
            plant(road, "Camphor", 8.84+cos(j), z-2.49, 1.55+.28*sin(j))
        if j%7 == 1:
            plant(road, "Palm", 6.67, z+.92, 1.38)
    path = Frame(world, 407.96+663.56j, -.24448+.96965j)
    for i in range(55):
        z = i*1.22-28.36
        plant(path, "Weeds", -4.11+.13*cos(i), z, 1.64+.52*sin(i))
        plant(path, "Brush", -6.82+sin(i)*.22, z-.16, 1.26+.34*cos(i))
        if i%3 == 0:
            plant(path, "Canopy", 14.89+1.45*sin(i), z, 1.36+.28*cos(i))
            plant(path, "Brush", 11.21+sin(i), z, 1.62+.13*cos(i))
    for z, depth in ((-.22, 5.15), (5.17, 4.73)):
        grave = path.turn(depth, z, 1j)
        grave.box(0, .14, 3.46, 2.57, 0, .22, "a49d8e", True)
        mound(grave, 0, .61, 1.31, 1.27, ("747c42", "70753e", "657044"))
        grave.box(0, -.73, .97, .24, .22, 1.49, "5f5c53")
        grave.box(0, -.73, 1.09, .33, 1.49, 1.58, "777469")
        for i in range(12):
            a, b = i*pi/12, (i+1)*pi/12
            grave.face([(1.5*cos(t), 1.44*sin(t)-.31, y) for t, y in ((a,.22),(a,.65),(b,.65),(b,.22))], "8b8478")
    return [yard, bounds(road, 2.61, 10.13, -11, 60)]


def renmei_approach(world, nodes):
    f = Frame(world, -208.81+397.37j, 16.06+21.75j)
    lot = plot(f, -23.61, -4.77, 1.74, 24.55, "a5a093")
    for j in range(8):
        z = 2.31+2.74*j
        world.slab(f.point(-16.1, z), f.point(-21.31, z), .081, .034, "ebe3cc")
        if j in (1, 2, 5):
            hatchback(f.turn(-18.62, z+1.34, 1j), "4f5757" if j == 1 else "d3d3cb", j == 5)
        plant(f, "Hedge", -6.3, z, .82)
        f.box(-7.57, z, .11, .11, 0, 1.12, "dcaa34", True)
    lamp = f.turn(-9.31, 7.12)
    lamp.box(0, 0, .14, .14, .02, 4.71, "6b6a62", True)
    rod(lamp, 0, 4.64, -2.14, 6.07, 0, .16, "82827a")
    lamp.box(-2.28, 0, 1.13, .23, 6.03, 6.16, "aaa99b")
    corner_mirror(f, 5.9, -7.08)
    world.slab(f.point(4.76, -11.04), f.point(4.13, -1.12), .112, .028, "b54a38", kind="paint")
    for z in (.18, 12.8, 26.39):
        f.box(4.68, z, .47, .43, 0, 1.56, "395e9c", True)
        turned(f, 4.68, z, [(1.56, .13, "6e6562"), (1.84, .34, "efead5"), (2.08, .26, "fffbe8"), (2.23, 0, "e4e2d8")])
    shed = f.turn(-20.83, 26.77)
    shed.box(0, 2.92, 10.03, 5.78, 0, 3.79, "9ea99d", True)
    shed.box(0, 2.78, 10.42, 6.31, 3.74, 3.95, "788071")
    shed.wall(2.36, 4.73, 0, .02, 3.14, "904133")
    for k in range(40):
        x = -4.96+k*.178
        shed.wall(x, x+.038, .004, .06, 3.74, "798a7b", detail=True)
    for x, z in ((-8.62, 35.14), (5.01, 37.15)):
        f.box(x, z, 2.41, 2.53, 9.59, 11.76, "e0d5c1")
        glazing(f, x-.68, x+.68, z-1.3, 9.75, 11.53, 3, "3e4549")
        corners = [(x+a, z+b, 11.76) for a, b in ((-1.44, -1.44), (-1.44, 1.44), (1.44, 1.44), (1.44, -1.44))]
        for a, b in zip(corners, corners[1:]+corners[:1]):
            f.face([a, b, (x, z, 13.19)], "ae513b")
    return [lot, bounds(shed, -5.21, 5.21, -.38, 5.97)]


def zhongshan_banks(world, nodes):
    f = Frame(world, 479.69+406.55j, .656-.755j)
    spur = bounds(f, 2.61, 8.62, 4.17, 21.31)
    world.flat(spur, .022, "7d7c75", "grain", 3.3)
    railing(f, 9.22, 34.51, 5.26, "aaa9a1", 1.07)
    f.box(21.92, 7.39, 25.6, 2.57, .02, .078, "687a71")
    corner_mirror(f, 5.11, -5.21)
    track = bounds(f, -7.16, -2.65, -25.63, -4.51)
    world.flat(track, .018, "a39581", "grain", 3.51)
    f.box(-8.41, -7.97, 1.81, .063, .92, 2.27, "d9caac")
    f.wall(-9.24, -7.58, -7.92, 1.91, 2.21, "9e4335")
    for x in (-9.14, -7.68):
        f.box(x, -7.97, .08, .08, 0, 1.14, "79624a", True)
    for i in range(12):
        plant(f, "Bamboo", 3.91+i*1.61, -8.84+sin(i), .87+.23*cos(i))
        plant(f, "Weeds", -14.14+i*1.27, -6.71+.43*sin(i), .91)
    site = Frame(world, 736.52+627.62j, .848+.53j)
    for start, end in ((6.81, 10.17), (14.71, 18.44)):
        site.box(-4.08, (start+end)/2, .16, end-start, .02, 2.02, "dad5c3", True)
        for j in range(17):
            site.box(-4, start+j*.19, .052, .03, .23, 2.02, "9b978a", detail=True)
    for z in (10.15, 14.71):
        site.box(-4.11, z, .19, .21, .02, 3.31, "85807b", True)
    site.box(-4.11, 12.43, .19, 4.82, 3.17, 3.38, "86837e")
    garden(site, -6.01, 12.43, 3.69, 4.44, "a39c87")
    house = view(world, nodes, 232, 218)
    drive = bounds(house, 22.14, 37.44, 5.11, 19.96)
    world.flat(drive, .022, "a59883", "grain", 3.58)
    hatchback(house.turn(26.43, 15.63, -1+.23j), "dfdcd2")
    return [drive, spur, track, bounds(f, 9.14, 34.62, 4.84, 8.84), bounds(site, -7.88, -3.94, 6.74, 18.41)]


def jiazheng(world, nodes):
    lot = view(world, nodes, 111, 311)
    shed = lot.turn(-13.55, 6.99)
    buildings = corrugated_hall(shed, 8.27, 10.19, "adbaa0", "686e5e", False)
    shed.wall(-3.13, -.14, -.15, 1.46, 3.45, "e4d5b3")
    for i in range(9):
        shed.wall(-2.81, -.46, -.19, 1.69 + i * .17, 1.76 + i * .17,
                   "805d48" if i % 2 else "967f6c", detail=True)
    garden(lot, -8.19, 11.29, 8.92, 10.91, "84874c")
    garden(lot, 11.96, 12.59, 14.05, 13.89, "81884b")
    for side in (-1, 1):
        start, end = (-17.49, -3.42) if side == -1 else (3.93, 18.57)
        z = 5.4 if side == -1 else 5.09
        for j in range(7):
            x = start + (end - start) * j / 6
            lot.box(x, z, .057, .071, 0, .89, "918f86")
            plant(lot, "Bamboo", x + side * .69, 19.13 + .43 * j, 1.51)
            plant(lot, "Canopy", x, 24.6, 1.37)
        for h in (.22, .79):
            lot.wall(start, end, z, h, h + .041, "b3afa1")
        for j in range(4):
            for k in range(5):
                x = side * (4.64 + k * 1.08)
                plant(lot, "Weeds", x, 6.41 + j * 2.13 + .45 * sin(k), 1.51 + .21 * sin(j))
    lot.wall(-5.94, -4.3, 5.29, .23, .78, "b4352d")
    return [buildings, bounds(lot, -18, -3.24, 4.86, 24), bounds(lot, 3.61, 18.81, 4.82, 19.31)]


def zhongshan_garage(world, blocks):
    tags, (a, b) = next((tags, front) for tags, _, front in blocks if tags["id"].startswith("7f6affbf"))
    f = Frame(world, a, (b-a) * -1j)
    span = abs(b-a) / 8
    height = tags["estimated_height_m"]
    yard = plot(f, .02, 7*span, -8.52, 0, "928e83")
    steel = f.turn(4*span, -7.83)
    for side in (-1, 1):
        eave = side * span
        roof = [(0, -.29, height+1.97), (eave, -.29, height+.05), (eave, 26.22, height+.05), (0, 26.22, height+1.97)]
        steel.face(roof, "565656")
        steel.face([(0, 7.82, height), (eave, 7.82, height), (0, 7.82, height+1.97)], "383737")
        for z in (0, 3.83, 7.41):
            steel.box(eave*.98, z, .16, .18, .03, height, "393937", True)
            steel.wall(0, eave, z, height-.56, height-.42, "514b44")
            rod(steel, 0, height+1.97, eave, height, z, .17, "464543")
            for k in range(5):
                x = eave * k / 5
                rod(steel, x, height-.53, x, height+1.91-k*.382, z, .093, "444342")
                rod(steel, x, height-.53, x+eave/5, height+1.53-k*.382, z, .09, "444342")
        for k in range(6):
            x = eave*k/6
            steel.box(x, 3.83, .102, 7.96, height+1.83-k*.32, height+1.96-k*.32, "54524a", detail=True)
    shade = f.turn(5*span, -8.07)
    for j in range(5):
        x = j*span/2
        shade.box(x, .17, .095, .095, .02, 3.13, "797b72", True)
        shade.box(x, 4.06, .084, 8.12, 3.02, 3.17, "676f69")
        if j == 4:
            break
        middle = x+span/4
        for u in (x, x+span/2):
            shade.face([(u, 0, 3.18), (middle, .07, 3.01), (middle, 8, 3.39), (u, 8, 3.52)], "428e81")
        shade.wall(x, x+span/2, 0, 2.76, 3.21, "30746b")
    for j, paint in ((0, "d4d4ce"), (1, "3d4651"), (3, "b4af9f")):
        hatchback(shade.turn((j+.5)*span/2, 3.26, -1), paint, j == 1)
    for x in (0, span, 2*span):
        shade.box(x, -.39, .38, .41, .02, 2.16, "d3ad59", True)
    railing(shade, .24, span-.24, -.39, "b5bbb5", 1.88)
    railing(shade, span+.24, 2*span-.24, -.39, "507393", 1.28)
    shade.wall(.21, span-.21, -.59, 1.13, 1.22, "bdbeb5", detail=True)
    plant(shade, "Palm", 2*span-1.2, 6.83, 1.22)
    for j in range(4):
        plant(shade, "Brush", span+1.1+j*1.63, .67, 1.02+.24*cos(j))
    hatchback(steel.turn(-3.18, 4.19, -.86+.21j), "babab4")
    hatchback(f.turn(5.23, -3.94, 1-.12j), "e6e5dc")
    garden(f, 7.55*span, -5.93, span+1.24, 9.77, "66774a")
    f.box(7.5*span, -10.72, span, .21, 0, .64, "88837a", True)
    for y in (.68, 1.53):
        f.wall(7*span, 8*span, -10.76, y, y+.081, "3769a3")
    for j in range(33):
        x = span*(7+j/32)
        f.wall(x, x+.042, -10.73, .59, 1.57, "385d96", detail=True)
    for j in range(7):
        plant(f, "Brush", 7*span+j*1.09, -9.13+.27*sin(j), 1.21)
        if j%2 == 1:
            plant(f, "Camphor", 7*span+j*1.16, -7.31+cos(j), .91+.12*j)
    return [yard, bounds(f, 7*span, 8*span, -10.98, 0)]


def parking(world, nodes):
    site = view(world, nodes, 240, 313)
    lot = plot(site, -12.31, 10.83, 3.64, 19.78, "ada69a")
    west = view(world, nodes, 105, 331)
    bend = site.turn(-45, 8.18, 1 + .127j)
    areas = [lot, plot(west, 4.1, 73.7, 3.5, 32.4, "988e7e")]
    extension = bounds(bend, -.61, 33.3, -.5, 14.82)
    world.flat(extension, .019, "a39a89", "grain", 3.18)
    areas.append(extension)
    for fence, start, depth, count in ((site, -10.07, 4.21, 10), (site, -10.07, 18.77, 10),
                                       (west, 4.46, 3.94, 13), (west, 40.14, 3.94, 15), (bend, .38, 0, 15)):
        for i in range(count + 1):
            x = start + i * 2.21
            fence.box(x, depth, .32, .42, 0, 1.39, "a18f79", True)
            fence.box(x, depth, .36, .44, 1.36, 1.47, "b6a793")
            fence.wall(x - .096, x + .096, depth - .23, .24, 1.02, "b8614a", detail=True)
            for h in (.42, .78, 1.14):
                fence.wall(x - .083, x + .083, depth - .24, h, h + .11, "7f9b7c", detail=True)
            if i == count:
                continue
            fence.wall(x, x + 2.21, depth, .03, .35, "746954", solid=True)
            fence.wall(x, x + 2.21, depth - .04, .34, .43, "a29a86")
            for k in range(10):
                u = x + .1 + k * .2
                y = .85 + .22 * sin(k * pi / 9)
                fence.wall(u, u + .044, depth, .4, y, "948e81", detail=True)
                if k < 9:
                    rod(fence, u, y, u + .2, .85 + .22 * sin((k + 1) * pi / 9), depth, .045, "99958c")
                fence.wall(u, u + .148, depth - .027, .14, .27, "a75949" if k % 2 else "829275", detail=True)
            for s in (-1, 1):
                rod(fence, x + 1.02, .44, x + 1.02 + .26 * s, .72, depth - .046, .037, "716c64")
                rod(fence, x + 1.02, .95, x + 1.02 + .26 * s, .72, depth - .046, .037, "716c64")
    for row, start, depth, count in ((west, 5, 7.18, 11), (west, 41, 7.18, 12), (west, 41, 19.42, 11),
                                     (west, 5, 26, 20), (bend, 2, 3.37, 11)):
        for i in range(count):
            slot = row.turn(start + i * 2.55, depth)
            slot.box(0, 0, .24, 5.1, .023, .036, "a36251", detail=True)
            slot.box(1.38, 0, 2.31, 5.1, .023, .034, "a8a69d", detail=True)
            for k in range(1, 7):
                slot.box(1.38, k*.73-2.55, 2.31, .044, .034, .042, "847e73", detail=True)
            if (i + count) % 5 < 3:
                color = ("d6d3ca", "41484d", "959997", "e7e3d9", "5b5757", "596772")[(i+count) % 6]
                hatchback(slot.turn(1.38, .13, 1 if i%3 else -1), color, i in (1, 7))
    for x in (18, 47, 66):
        garden_bed(west, x, 22.46, 5.21, .88, .45)
        west.box(x, 22.46, .13, .13, .44, 7.13, "b1b4ae", True)
        for side in (-1, 1):
            west.box(x+.57*side, 22.46, 1.12, .26, 7, 7.17, "b5b6b2")
            west.box(x+.78*side, 22.46, .62, .23, 6.92, 7.01, "e6e3d7", detail=True)
    for i, (x, z, color) in enumerate([(-2.03, 7.5, "5a514c"), (.31, 7.53, "c9c9c3"), (5.13, 7.61, "afa99c"),
                                       (-7.12, 15.87, "3e494c"), (-.92, 16.16, "ebeadf"), (3.65, 16.14, "aaafad")]):
        hatchback(site.turn(x, z, -1 + (.39j if i == 2 else 0)), color, i in (1, 2))
    for x in (-7.57, 7.54):
        site.box(x, 17.82, .11, .124, 0, 6.46, "7b7c76", True)
        site.box(x, 17.82, 1.67, .27, 6.41, 6.52, "cac7ba")
    for j in range(9):
        plant(site, "Hedge", -11.62 + j * 2.51, 19.68, 1.43)
    roof = site.turn(1.66, 27.74)
    roof.box(0, 2, 10.32, 4, 0, 2.78, "d7c2a4", True)
    for s in (-1, 1):
        roof.face([(-5.63, 2 + 2.5 * s, 2.79), (-5.63, 2, 3.73), (5.63, 2, 3.73),
                   (5.63, 2 + 2.5 * s, 2.79)], "ab503b")
    return [*areas, bounds(roof, -5.63, 5.63, -.56, 4.56)]


def dongxiang(world, nodes):
    park = view(world, nodes, 7, 101)
    grounds = plot(park, -11.53, 19.17, 5, 20.11, "739052")
    for y in (.06, .92):
        park.wall(-11.67, 18.97, 5.72, y, y + .079, "909782", solid=True)
    for j in range(160):
        x = -11.67 + j * .192
        park.wall(x, x + .037, 5.701, .066, .95, "9ca18e", detail=True)
    for i in range(11):
        park.box(-11.67 + 3.06 * i, 5.7, .097, .124, 0, 1.04, "767f77", True)
    garden(park, 1.22, 13.86, 22.71, 2.08, "b69f78")
    for i in range(7):
        x = -7.75 + 3.1 * i
        park.box(x, 16.91, .14, .18, 0, 2.54, "c34736", True)
        park.box(x, 16.9, .26, .26, 2.49, 2.76, "edc148")
        if i:
            park.wall(x - 3.1, x, 16.91, 2.23, 2.34, "d4b662")
            for k in range(2):
                u = x - 2.18 + k
                park.wall(u, u + .045, 16.91, .64, 2.25, "605443", detail=True)
                park.wall(u + .55, u + .595, 16.91, .64, 2.25, "605443", detail=True)
                park.box(u + .29, 16.9, .64, .39, .61, .72, "914436", detail=True)
    park.box(-7.4, 18.72, 3.34, 2.32, .91, 1.21, "346796", True)
    for dx in (-8.65, -6.41):
        park.box(dx, 18.72, .11, .18, 0, 3.44, "4887b6", True)
    for i in range(6):
        x = -8.66 + .445 * i
        park.wall(x, x + .055, 17.67, 1.13, 2.11, "4f879f", detail=True)
    park.face([(-8.11, 17.68, 1.22), (-7.05, 17.68, 1.22), (-7.05, 14.8, .1), (-8.11, 14.8, .1)], "3d87ba")
    for x in (-8.65, -3.25, 1.04, 8, 17.23):
        plant(park, "Canopy", x, 9.92 + .76 * cos(x), .69 + .064 * sin(x))
        plant(park, "Hedge", x + 1.66, 8.11, .7)
    annex = school_wing(park, 11.59, 22.4, 9.87, 6.44, 3, "d8d7cf")
    park.box(14.32, 22.14, 1.41, .64, 0, 9.89, "c3c2bb", True)
    road = view(world, nodes, 8, 81)
    garden(road, 1, 6.86, 39, 3.12, "627552")
    frontage = Frame(world, -200.05+548.71j, 100.16-10.36j)
    court = plot(frontage, -60.52, 9.93, 3.02, 14.75, "b1aa9d")
    for i in range(11):
        x = -60.52+i*5.24
        world.slab(frontage.point(x, 3.12), frontage.point(x, 14.67), .048, .039, "918d84", detail=True)
    leaves = Random(81)
    for x in (-17.31, -9.52, -1.62, 7, 15.52):
        tree = road.turn(x, 6.84)
        lift = 2.16 if -2 < x < 8 else 0
        tree.box(0, 0, .31, .32, 0, 6.1+lift, "544535", True)
        for side in (-1, 1):
            rod(tree, 0, 3.34+lift, 1.76 * side, 5.41+lift, .12, .19, "56463a")
            crown(tree, leaves, 1.78 * side, -.12, 6.59+lift, 2.24, 1.51)
        crown(tree, leaves, .14, .13, 7.41+lift, 2.83, 1.66)
        plant(road, "Hedge", x + .78, 6.49, .86)
    for i in range(24):
        plant(road, "Hedge", i * 1.51 - 16.51, 7.28, .9 + .17 * sin(i))
    world.slab(road.point(-16.87, 6.44), road.point(19.43, 6.44), .1, .041, "e0dbce")
    for x in (-5.13, 1.78):
        road.box(x, 5.34, .61, .42, .01, .068, "615e57", detail=True)
        for j in range(6):
            road.wall(x + j * .09 - .26, x + j * .09 - .23, 5.113, .024, .085, "282925", detail=True)
    return [grounds, annex, bounds(road, -18.76, 20.49, 5.19, 8.49), court]


def parking_canopy(f, length, bays, depth, height):
    front, back = height - .3, height
    f.face([(0, 0, front), (length, 0, front), (length, depth, back), (0, depth, back)], "939895")
    for z, h in ((0, front), (depth, back)):
        f.wall(0, length, z, h - .15, h, "c2c5be")
    for j in range(bays + 1):
        x = .29 + (length - .58) * j / bays
        f.box(x, .51, .122, .14, 0, front, "b6baaf", True)
        f.box(x, depth - .39, .13, .14, 0, back, "939b97", True)
        brace = f.turn(x, 0, -1j)
        rod(brace, 0, front - .1, depth, back - .1, 0, .17, "828883")
        rod(brace, .51, front - .74, 1.23, front - .06, 0, .083, "b9bcb5")
        rod(brace, depth - .39, back - .91, depth - 1.24, back - .16, 0, .082, "abb2ad")
    for j in range(1, ceil(length * 2)):
        x = j * .5
        f.face([(x, 0, front + .018), (x + .051, 0, front + .018),
                (x + .051, depth, back + .018), (x, depth, back + .018)], "b2b6b2", True)


def dinglin_riverside(world, nodes):
    from zhushan_fields import banana_clump

    f = view(world, nodes, 129, 84)
    grass = plot(f, -87, 7, 4.33, 14.43, "738448")
    garden(f, -40.97, 8.91, 93.36, 2.32, "a17562")
    for i in range(47):
        x = -86.95 + 2*i
        f.box(x, 8.91, .032, 2.32, .025, .036, "b19a83", detail=True)
        f.wall(x, x+1.9, 12.15, .14, .21, "acaeaa")
        for k in range(10):
            u = x + .19*k
            top = .91 + .1*cos(k*pi/5)
            f.wall(u, u+.045, 12.15, .08, top, "b9bcb4", detail=True)
            rod(f, u, top, u+.19, .91+.1*cos((k+1)*pi/5), 12.15, .052, "bec1b6")
    f.box(-40, 12.23, 94.22, .31, .02, .17, "827d74", True)
    for x in (-59, -41):
        f.box(x, 10.78, 2.09, .46, .43, .51, "e1ddcb", True)
        f.box(x, 11, 2.08, .11, .59, .97, "ebe5d3", detail=True)
        for u in (x-.82, x+.82):
            f.box(u, 10.84, .16, .36, .02, .83, "aea997", True)
    for i in range(11):
        x = -84.33+i*8.44
        plant(f, "Camphor", x, 6.89, 1.01+.19*sin(i))
        if i%3 == 2:
            f.box(x+1.35, 10.46, .088, .088, 0, 3.64, "766f66", True)
            turned(f, x+1.35, 10.46, [(3.51, .19, "545046"), (3.87, .28, "eae3cb"),
                                         (3.92, .41, "963d33"), (4.11, .04, "a7483b")])
    water = bounds(f, -81.42, 8.37, 12.39, 28.02)
    world.flat(water, .038, "637971", "grain", 5.81)
    f.box(-36.53, 28.26, 89.79, .53, 0, 1.09, "877e6d", True)
    rng = Random(129)
    for i in range(32):
        x = -79.9+2.76*i
        plant(f, "Brush", x, 29.63+sin(i), 1.18+.48*cos(i))
        if i%3 == 1:
            plant(f, "Canopy", max(-75.1, x), 36.28+1.7*cos(i), .92+.33*sin(i))
    for x in (-67, -54, -51, -48):
        banana_clump(f.turn(x, 31.22), 2.74, rng)
    hall = f.turn(-60, 34)
    for x in (-7, 0, 7):
        hall.box(x, 1.38, .44, .43, 0, 3.29, "c6baa2", True)
    hall.box(0, 4.73, 14.78, 8.32, 3.28, 7.08, "e6d6b1", True)
    hall.box(0, 4.33, 15.51, 9.66, 3.15, 3.49, "8aa9b8")
    glazing(hall, -6.44, 6.44, .53, 4.47, 6.06, 9, "53646e", "e4dbca")
    for x in (-7.84, 7.84):
        hall.face([(0, .57, 7.08), (x, .57, 7.08), (0, .57, 8.86)], "e8d6ae")
        hall.face([(0, 0, 8.86), (x, 0, 7.08), (x, 9.35, 7.08), (0, 9.35, 8.86)], "437496")
    gate = f.turn(-42.1, -5.33, -1)
    court = plot(gate, -9.93, 3.55, -.28, 7.04, "ada799")
    for x in (-9.63, -5.17, .85, 2.85):
        gate.box(x, 0, .47, .47, .01, 2.01, "8b6957", True)
        gate.box(x, 0, .56, .56, 1.97, 2.08, "b19982")
        turned(gate, x, 0, [(2.08, .11, "88715b"), (2.26, .22, "ece8d7"),
                             (2.41, .19, "f1ecde"), (2.54, 0, "fffee3")])
    railing(gate, -9.3, -5.41, 0, "a9aca4", 1.44)
    for start, end, count in ((-4.93, .61, 20), (1.1, 2.59, 6)):
        step = (end-start)/count
        gate.wall(start, end, 0, .06, .51, "aaa9a1", True)
        for j in range(count):
            x = start+step*j
            h = 1.7+.41*sin(pi*j/count)
            gate.wall(x, x+.053, 0, .5, h, "b4b6ae", detail=True)
            rod(gate, x, h, x+step, 1.7+.41*sin(pi*(j+1)/count), 0, .09, "b8bbb5")
            if count == 20:
                rod(gate, x, .54 if j%2 else 1.48, x+step, 1.48 if j%2 else .54, -.04, .051, "c9c9c2")
    for x in (-7.16, 2.19):
        plant(gate, "Canopy", x, 3.07, .65)
        plant(gate, "Brush", x-.37, 2.44, .92)
    for x in (-9.8, -3.12, 3.06):
        for z in (7.1, 14.62):
            gate.box(x, z, .13, .13, 9.59, 11.78, "666765")
    gate.box(-3.4, 10.79, 13.82, 9.09, 11.71, 11.91, "a8aaa6")
    for y in (3.34, 6.55, 9.49):
        gate.wall(-10.04, 3.44, 6.06, y, y+.13, "a04836")
    return [grass, water, bounds(f, -86, 9, 28, 43.6), court]


def putou_yards(world):
    park = Frame(world, -629+378j, .2079+.9781j)
    lot = plot(park, -33.2, -11.1, 3.05, 15.63, "aba9a0")
    for x, color in ((-29.37, "e4e2dc"), (-19.52, "373538"), (-16.67, "d1d3cb")):
        hatchback(park.turn(x, 11.72), color, van=x==-16.67)
    park.box(-10.61, 5.55, 7.47, .14, 0, 1.99, "a5a398", True)
    for i in range(5):
        park.box(-14.34+1.86*i, 5.53, .15, .26, 0, 2.07, "99978b")
        park.wall(-14.27, -6.91, 5.45, .38+i*.38, .4+i*.38, "868478", detail=True)
    verge = Frame(world, -670+664j, -.7547-.6561j)
    for i in range(17):
        plant(verge, "Weeds", -6.78+.95*i, 4.02+.37*cos(i), 1.47+.44*sin(i))
        plant(verge, "Brush", -6.78+.95*i, 6.15+.37*sin(i), 1.24+.31*cos(i))
    school = Frame(world, -733+637j, -.6293-.7771j)
    railing(school, -20.87, 42.75, 4.52, "c8c6b6", 1.26)
    for i in range(20):
        x = -20.87+3.181*i
        for j in range(7):
            a, b = j*pi/7, (j+1)*pi/7
            school.face([(x+r*cos(t), 4.32, 1.32+r*sin(t))
                         for t,r in ((a,.36),(b,.36),(b,.24),(a,.24))], "e0d7c7")
        if i%3==0:
            plant(school, "Canopy", x+1.34, 8.1, .96+.21*sin(i))
    gym = school.turn(28.8, 8.62)
    gym.box(0, 3.19, 20.86, 6.38, 0, 3.64, "a45242", True)
    gym.face([(-10.92, -.59, 3.74), (10.92, -.59, 3.74),
              (10.92, 6.92, 5.13), (-10.92, 6.92, 5.13)], "888a87")
    for j in range(5):
        x = -10.11+j*4.06
        glazing(gym, x, x+3.56, -.03, 1.25, 2.92, 4, "464749")
        gym.box(x-.21, -.11, .36, .31, 0, 3.69, "d6cfbd")
    return [lot, bounds(verge, -7.41, 9.76, 3.46, 7.84), bounds(school, -21, 42.94, 4.34, 10.17),
            bounds(gym, -10.89, 10.89, -.5, 6.91)]


def jianguo_court(world):
    front = Frame(world, -957.84+371.37j, -.86-.51j)
    court = plot(front, -10.3, .52, -.06, 4.32, "a99c89")
    home = cottage(front.turn(-5.1, 4.32), 10.07, 4.86, 3.47, "bcab93", "76746e")
    for x in (-7.57, -2.57):
        front.box(x, 0, 2.68, .15, 0, 2.31, "555350", True)
        for i in range(14):
            u = x-1.26+i*.19
            front.wall(u, u+.064, -.091, .05, 2.26, "766456", detail=True)
        for side in (-1, 1):
            front.box(x+side*1.32, 0, .37, .41, 0, 2.36, "b7a390", True)
            front.box(x+side*1.92, 0, 1.16, .23, 0, .98, "955b4c", True)
            front.box(x+side*1.92, 0, 1.19, .29, .97, 1.07, "aba18d")
            front.face([(x-1.77, .61*side, 2.23), (x+1.77, .61*side, 2.23),
                        (x+1.64, 0, 2.82), (x-1.64, 0, 2.82)], "535557")
            for i in range(19):
                u = x-1.56+.17*i
                front.face([(u, .61*side, 2.27), (u+.04, .61*side, 2.27),
                            (u+.04, 0, 2.86), (u, 0, 2.86)], "636467", True)
        planter(front, x-1.8, -.44, .59)
        plant(front, "Canopy", x+.46, 2.97, .85)
    parking = Frame(world, -953.31+359.19j, -.515-.857j)
    for x in (-8.72, -4.46, 1.67):
        scooter(parking.turn(x, -1.97, -1+.16j), "454546" if x < 0 else "69544b")
    return [court, home, plot(parking, -15.69, 2.94, -6.8, -.07, "aaa8a0")]


def dazhi_trellis(world):
    field = Frame(world, -355+735j, .156-.988j)
    yard = plot(field, -20.84, -2.81, 4.86, 8.87, "85864f")
    mesh_fence(field, -20.62, -3.14, 6.18, 1.76)
    scooter(field.turn(-7.11, 5.03, 1j), "45484d")
    for i in range(24):
        x = -20.19+.7*i
        plant(field, "Hedge", x, 6.58, .84+.17*sin(i))
        field.box(x, 6.13, .046, .046, 0, 1.93, "585f49", detail=True)
        for j in range(4):
            a, y = x+.096*cos(j+i), .89+.28*j+.1*sin(i)
            field.face([(a-.25, 6.07, y), (a, 6.02, y+.11), (a+.2, 6.11, y+.04),
                        (a+.069, 6.04, y-.21)], ("688644", "4f7333", "75904a")[(i+j)%3], True)
    shed = field.turn(-20.59, -6.72, -1)
    parking_canopy(shed, 6.07, 2, 3.28, 2.84)
    shed.box(2.98, 3.21, 6.01, .14, 0, 2.84, "a9b79a", True)
    shed.wall(0, 6.07, -.028, 2.28, 2.53, "8caa8c")
    return [yard, bounds(shed, -.03, 6.15, -.14, 3.38)]


def linsen_drive(world, roads):
    lane = Frame(world, -630.68+730.06j, .9537+.3007j)
    for side in (1, -1):
        lane.box(side*3.58, 7.62, .57, .5, 0, 1.69, "a36b54", True)
        lane.box(side*3.58, 7.62, .74, .67, 1.68, 1.82, "d3c6b4")
        for i in range(24):
            plant(lane, "Hedge", side*4.26, 8.64+.92*i, .77+.03*cos(i))
        for i in range(5):
            plant(lane, "Canopy", side*(9.41+.56*cos(i)), 14.11+4.11*i, 1.47+.34*sin(i+side))
    gate = lane.turn(3.45, 7.86, 1j)
    for y in (.89, 1.34):
        gate.wall(-15.42, -.06, 0, y, y+.067, "e4dfcf")
    for i in range(64):
        x = -.12-i*.24
        gate.wall(x, x+.053, 0, .79, 1.37, "d6d3bf", detail=True)
    for i in range(9):
        t = i/8
        lane.box(3.4+t*t*3.67, 7.8-t*2.26, .47, .32, 0, .8, "935e4a", True)
    road = next(r.line for r in roads if r.tags["osm_id"] == 471844880)
    grove = substring(road, 28, 181)
    for i in range(72):
        z = i * 2.13
        p, q = [complex(*grove.interpolate(z+j).coords[0]) for j in (0, .98)]
        shoulder = Frame(world, p, q-p)
        plant(shoulder, "Weeds", 4.22+.24*sin(i), 0, 2.13+.33*cos(i))
        plant(shoulder, "Brush", 5.96+.63*cos(i), .12, 1.59+.44*sin(i))
        if i%3:
            plant(shoulder, "Bamboo", 6.43+1.12*sin(i), .5, 1.38+.44*cos(i))
        if i%4 == 1:
            plant(shoulder, "Palm", 9.51+.62*cos(i), .62, 1.71+.23*sin(i))
        if 20 < i < 50:
            plant(shoulder, "Weeds", -4.67+.54*cos(i), .77, 1.55+.32*sin(i))
    gravel = Frame(world, -575.14+768.87j, .392-.92j)
    opening = plot(gravel, -9.07, 14.7, -1.81, 3.17, "9b9886")
    old = cottage(gravel.turn(-.32, 1.55), 6.74, 5.33, 3.05, "b39577", "a35844")
    for x in (-5.22, 6.78):
        plant(gravel, "Palm", x, 4.76, 1.49)
    traffic_cone(gravel, 12.53, -1.17)
    hatchback(gravel.turn(5.36, .28, 1j), "b9b4a9", van=True)
    return [opening, old, bounds(lane, 3.01, 10.1, 7.02, 29.97), bounds(lane, -10.1, -3.01, 7.02, 29.97),
            grove.buffer(9.81, single_sided=True)]


def shuita_parking(world):
    parking = Frame(world, -493.1+564.22j, -.0033-1j)
    lot = plot(parking, -.11, 34.87, 2.44, 18.98, "98968b")
    parking.box(17.33, 3.14, 34.37, .81, 0, .47, "9c5741", True)
    parking.box(17.33, 3.14, 34.48, .88, .46, .54, "9f725b")
    for y in (.11, .23, .35):
        parking.wall(.16, 34.51, 2.72, y, y+.019, "c8aa8c", detail=True)
    for i in range(42):
        x = .63+.814*i
        if i in (12, 25):
            continue
        plant(parking, "Hedge", x, 3.16, .63+.079*sin(i))
        if i%3 != 1:
            disc(parking, x, 2.85, .75+.06*sin(i), .072, "b63e35", 6)
    for j in range(14):
        x = .36 + 2.63*j
        for z in (3.79, 13.72):
            world.slab(parking.point(x, z), parking.point(x, z+4.86), .071, .039, "eeeae1", detail=True)
            if j < 13:
                world.slab(parking.point(x, z+4.86), parking.point(x+2.63, z+4.86), .071, .039, "eeeae1", detail=True)
    for i, color in ((2, "d3d3d1"), (3, "777d80"), (6, "435666"), (9, "434249"), (11, "d9d7cf")):
        hatchback(parking.turn(1.67+2.63*i, 6.15, -1 if i in (3, 11) else 1), color, van=i==6)
    for i, color in ((1, "6a6c74"), (5, "dddedb"), (7, "896261"), (8, "4c5b5b"), (12, "cccecd")):
        hatchback(parking.turn(1.67+2.63*i, 16.13, -1), color, van=i==1)
    store = parking.turn(-4.27, 3.12)
    store.box(0, 1.55, 6.18, 3.1, 0, 3.11, "dbd7cb", True)
    glazing(store, -2.62, -1.39, -.04, .95, 2.46, 2, "525353")
    glazing(store, .98, 2.61, -.04, .16, 2.51, 2, "5e6060")
    for i in range(5):
        store.box(i*1.5-3, .17, .051, .051, 3.11, 5.21, "7f7c6f", detail=True)
    for i in range(26):
        store.wall(-3+i*.23, -2.93+i*.23, .19, 3.11, 4.09, "d3a948", detail=True)
    store.wall(-3, 3, .19, 4.07, 4.15, "e4bb55")
    store.box(0, 1.36, 6.27, 2.76, 5.17, 5.25, "cb6b24")
    for i in range(34):
        store.wall(-3.12+i*.185, -3.021+i*.185, -.05, 5.01, 5.19, "eca04c", detail=True)
    scooter(store.turn(-2.11, -.42, 1j), "4b4d54")
    return [lot, bounds(store, -3.11, 3.11, -.27, 3.13)]


def ziqiang_campus(world):
    campus = Frame(world, -819.99+511.88j, .4855+.8742j)
    wall = campus.turn(0, 7.4)
    for section, start, stop in ((wall, 1, 22), (wall.turn(0, 0, 1+.03j), -23, -1)):
        width = 3.22*(stop-start)
        left = 3.22*start
        section.box(left+width*.5, 0, width, .21, 0, 1.38, "7eaa85", True)
        section.box(left+width*.5, 0, width, .28, 1.36, 1.43, "9daca0")
        section.box(left+width*.5, 0, width, .33, 1.89, 2.01, "a35543")
        section.wall(left, left+width, -.11, .01, .31, "627d68")
        for j in range(start, stop):
            x = j*3.22
            section.box(x, 0, .38, .42, 0, 2.06, "689578", True)
            section.box(x, 0, .47, .49, 2.05, 2.15, "ad5441")
            for i in range(1, 13):
                u = x+.107+.23*i
                section.wall(u, u+.078, -.04, 1.43, 1.89, "719273", detail=True)
        garden(section, left+width*.5, -1.7, width, 3.04, "aba392")
    wall.box(0, 0, 6.45, .09, .02, 1.63, "8b908a", True)
    for j in range(10):
        wall.wall(-3.22, 3.22, -.066, .06+j*.161, .11+j*.161, "c1c3b8")
    for x in (-3.22, 3.22):
        wall.box(x, 0, .82, .61, .02, 2.28, "dad8c9", True)
        for i in range(10):
            a, b = i*pi/10, (i+1)*pi/10
            wall.face([(x+.41*cos(t), -.21, 2.28+.41*sin(t)) for t in (a,b)]+[(x, -.21, 2.28)], "d8d6cd")
        for j in range(12):
            wall.wall(x-.41, x+.41, -.318, .15+.17*j, .164+.17*j, "bbb9ae", detail=True)
    scooter(wall.turn(2.17, -1.25, -1+.32j), "34363a")
    for x, color in ((-47.12, "d9dad5"), (-42.18, "6b736e"), (-20.78, "c6c5bf"),
                     (-9.16, "3f4e54"), (12.29, "ced2d0"), (18.53, "8b8381"), (35.69, "363941"),
                     (40.82, "c2c1bb"), (46.37, "a1a5a3"), (62.51, "32373b")):
        hatchback(campus.turn(x, 5.61-min(x, 0)*.03, 1j if x < 15 else -1j), color, van=x in (-20.78, 40.82))
    for i in range(17):
        plant(campus, "Canopy", -68.1+4.61*i, 13.07+1.27*sin(i), 1.34+.39*cos(i))
    wing = school_wing(campus, 36.53, 18.92, 49.12, 10.31, 2, "9d5142")
    for i in range(11):
        x = 12.32+4.465*i
        for y in (1.1, 4.48):
            campus.box(x+1.98, 18.77, 4.18, .4, y-.17, y, "9d9992")
            campus.box(x+1.98, 18.77, 4.18, .4, y+1.6, y+1.74, "b0aaa2")
    steps = campus.turn(28.09, 16.95)
    for i in range(18):
        x = .32*i
        y = (i+1)*3.38/18
        steps.box(x, 0, .34, 1.66, y-.26, y, "aeaca1")
        if i%2 == 0:
            steps.box(x, -.8, .057, .057, y, y+.91, "858682", detail=True)
    rod(steps, -.13, 1.01, 5.97, 4.47, -.82, .08, "7c7770")
    steps.box(6.43, .5, 1.74, 2.88, 3.11, 3.38, "ada99e")
    for x in (5.71, 7.14):
        steps.box(x, -.74, .23, .23, 0, 3.11, "a19c8e", True)
    for x in (3.54, 7.17, 22.07, 53.16, 61.65, 67.36):
        plant(campus, "Canopy", x, 13.59+1.13*sin(x), 1.28+.18*cos(x))
    return [bounds(campus, -74.31, 70.94, 4.12, 15.54), wing]


def dinglin_sheds(world, nodes):
    edge = view(world, nodes, 263, 77)
    apron = plot(edge, -7.29, 1.49, 4.69, 16.72, "a19884")
    shed = edge.turn(-5.57, 8.74)
    shed.box(0, 3.6, 3.23, 7.2, .07, 2.69, "c79269", True)
    shed.face([(-1.83, -.71, 3.01), (1.88, -.71, 2.7), (1.88, 7.33, 2.7), (-1.83, 7.33, 3.01)], "b7c3c4")
    shed.face([(-1.62, 0, 2.65), (1.62, 0, 2.65), (1.62, 0, 2.72), (-1.62, 0, 2.99)], "b67d59")
    rod(shed, -1.83, 3.01, 1.88, 2.7, -.71, .098, "b4c2c4")
    for wall, count in ((shed.turn(-1.61, 0), 18), (shed.turn(1.62, 0, -1j), 40)):
        for j in range(count):
            x = j * .18
            wall.wall(x, x+.039, -.026, .12, 2.69, "af795b", detail=True)
        glazing(wall, .6, 1.71, -.06, 1.01, 1.98, 5, "4e5348", "dfdcca")
        for y in (1.19, 1.51, 1.84):
            wall.wall(.54, 1.76, -.11, y, y+.041, "e9e3d7", detail=True)
    shed.box(.78, -.23, .87, .39, 1.66, 2.31, "d4cfc5")
    disc(shed, .73, -.44, 1.97, .235, "6d6f6e")
    edge.face([(-7.22, 8.72, .53), (-4.44, 8.72, .53), (-4.44, 5.1, .05), (-7.22, 5.1, .05)], "817051")
    for side in (-1, 1):
        for j in range(7):
            x = side * (.49 + .141 * j)
            edge.wall(x, x + side*.144, 5.54, .04, 2.34 + .06*sin(j), "979382" if j%2 else "858579", detail=True)
            edge.wall(x, x + side*.036, 5.51, .04, 2.32, "656660", detail=True)
        for y in (.86, 2.06):
            edge.wall(.46*side, 1.49*side, 5.49, y, y+.06, "5b6157", detail=True)
    edge.face([(-1.81, 4.91, 2.39), (1.54, 4.91, 2.69), (1.54, 6.12, 2.89), (-1.81, 6.12, 2.61)], "447591")
    for i in range(4):
        x = i*.77 - 1.24
        h = 2.54 + .07*i
        turned(edge, x, 5.28, [(h, .307, "2b292b"), (h+.144, .31, "403d3c"), (h+.182, .276, "343332"),
                               (h+.182, .19, "1e1e1e"), (h, .19, "191918")], 12)
    plant(edge, "Canopy", -3.05, 16.21, 1.29)
    plant(edge, "Canopy", 2.84, 5.18, .77)
    for j in range(7):
        plant(edge, "Weeds", .87-j*.58, 5.57+.1*cos(j), .64)
    utility_pole(edge, -1.99, 5.19, 9.11)
    utility_pole(edge, -2.65, 6.89, 8.61, False)
    park = view(world, nodes, 263, 257).turn(-41.86, 5.61)
    shelter = plot(park, -.3, 26.31, -.86, 6.28, "aaa599")
    parking_canopy(park, 25.94, 8, 5.76, 2.78)
    park.box(12.97, 5.78, 25.94, .19, 0, 1.86, "62675f", True)
    for x, color in ((1.78, "803632"), (4.91, "ab3633")):
        hatchback(park.turn(x, 2.92, -1), color, van=True)
        traffic_cone(park, x+1.17, .01)
    scooter(park.turn(24.41, 2.17, -1+.37j), "4a4340")
    for j in range(4):
        plant(park, "Canopy", 1.66+4*j, 8.56+cos(j), 1.16+.27*sin(j))
    drive = plot(edge, 14.84, 30.23, 5.14, 16.37, "a49f8d")
    shed = edge.turn(15.06, 6.34)
    parking_canopy(shed, 5.63, 2, 4.41, 2.68)
    shed.box(5.49, 2.32, .31, 4.28, 0, .81, "b6b4a4", True)
    railing(shed, .32, 3.22, .43, "b5b7ac", 1.51)
    hatchback(edge.turn(24.2, 6.59, 1j), "3a4149")
    traffic_cone(edge, 21.39, 5.56)
    for i in range(6):
        plant(edge, "Canopy", 28.37+3*i, 10.86+sin(i), 1.16+.28*cos(i))
        plant(edge, "Hedge", 28.11+1.51*i, 7.36+.33*sin(i), 1.04)
        if i%2:
            plant(edge, "Palm", 25.91+3*i, 13.51+cos(i), 1.39)
    return [apron, shelter, drive]


def xinhe_yards(world, nodes):
    yard = view(world, nodes, 197, 58)
    wall = yard.turn(-23.26, 5.44)
    wall.box(6.94, 0, 13.86, .23, 0, 1.25, "726d62", True)
    for i in range(7):
        wall.wall(.01, 13.87, -.12, .18*i, .18*i+.169, ("777162", "726d62", "7b766a")[i%3])
        for j in range(26):
            x = j*.52+.24*(i%2)
            wall.wall(x, x+.019, -.13, .18*i, .18*i+.17, "a6a297", detail=True)
    wall.box(6.94, 0, 13.95, .32, 1.24, 1.36, "939188")
    hatchback(yard.turn(-15.35, 4.18, 1j), "7a828a")
    for i in range(7):
        plant(yard, "Weeds", -9.14+.156*i, 5.51+.66*cos(i), .71)
    plant(yard, "Canopy", -24.39, 6.14, .69)
    return bounds(yard, -24.82, -7.88, 3.09, 6.92)


def dinglin_parking(world, nodes):
    f = view(world, nodes, 207, 81)
    site = plot(f, -10.92, 9.24, 3.21, 27.81, "c2bfb2")
    f.wall(-10.83, 9.1, 27.6, 0, 1.96, "abaab0", True)
    for j in range(9):
        f.wall(j * 2.48 - 10.82, j * 2.48 - 10.72, 27.56, 0, 2.02, "6d7170")
    f.box(-10.16, 13.85, 1.39, 20.88, 0, 5.45, "464852", True)
    for i in range(7):
        f.wall(i * .19 - 10.78, i * .19 - 10.74, 3.395, .09, 5.43, "636973", detail=True)
    for side, x in [(-1, -9.39), (1, 8.82)]:
        start = 25.83 if side == -1 else 5.93
        shed = f.turn(x, start, -1j * side)
        parking_canopy(shed, 19.9, 4, 5.38, 2.84)
        shed.wall(0, 19.9, .04, 0, 1.59, "8b8c93", True)
        for j in range(9):
            z = 6.21 + 2.42 * j
            world.slab(f.point(x - side * .23, z), f.point(x - side * 5.25, z), .076, .036, "e7e4da", detail=True)
    for x, z, color in ((-6.62, 8.04, "424144"), (-6.65, 12.12, "27282d"), (-6.61, 19.18, "97968e"),
                        (6.18, 8.27, "d3d5d2"), (6.21, 16.81, "d6d4d1")):
        hatchback(f.turn(x, z, 1j if x < 0 else -1j), color)
    for left, right in [(-9.4, .57), (4.36, 8.96)]:
        for x in (left, right):
            f.box(x, 5.67, .13, .14, 0, 1.54, "828788", True)
        for y in (.11, 1.49):
            f.wall(left, right, 5.67, y - .085, y, "8d9190", True)
        for j in range(1, int((right - left) / .24)):
            x = left + .24 * j
            for sign in (-1, 1):
                rod(f, x, .1, max(left, min(right, x + sign * .78)), 1.46, 5.67, .018, "7e8587")
    for j in range(8):
        plant(f, "Canopy", -10.31 + j * 3.62, 32.51 + sin(j), .87 + .21 * cos(j))
    return site


def dazhi_driveway(world, nodes):
    f = view(world, nodes, 259, 208)
    plot(f, -17.24, 13.82, 4.52, 19.34, "bbb8aa")
    plot(f, -8.45, -1.53, 19.34, 33.52, "777873")
    garden(f, -4.99, 12, 6.91, 14.61, "747471")
    garden(f, 6.32, 18.49, 15, 4.6, "607547")
    garden(f, -12.77, 15.95, 8.5, 12.72, "78875d")
    for i in range(10):
        z = 4.87 + .44 * i
        world.slab(f.point(-.18, z), f.point(12.29, z), .032, .032, "797b6e", detail=True)
    for i in range(22):
        x = -.21 + i * .59
        world.slab(f.point(x, 4.61), f.point(x, 9.05), .029, .033, "888678", detail=True)
    railing(f, -1.46, 13.18, 9.36, "a7aaa1", 1.44)
    for j in range(6):
        x = -1.46 + 2.928 * j
        f.box(x, 9.36, .37, .41, 0, 1.77, "b8b5a9", True)
        for k in range(6):
            f.wall(x - .18, x + .18, 9.137, .28 * k + .18, .28 * k + .216, "7c796f", detail=True)
    parking_canopy(f.turn(-1.22, 9.62), 13.86, 4, 6.42, 3.38)
    f.wall(-.72, 11.89, 11.29, 3.18, 3.84, "878e8c")
    f.box(5.6, 11.79, 12.92, 1.51, 3.82, 3.94, "bdc0bc")
    for i in range(5):
        f.wall(3.11 * i - .7, 3.11 * i - .62, 11.25, 3.17, 3.84, "c3c5bd", detail=True)
    for x, z, paint in [(-4.32, 11.26, "a8adac"), (-5.21, 18.73, "e5e4de"), (2.33, 13.19, "858582")]:
        hatchback(f.turn(x, z, -1), paint)
    for x, z in [(-11.82, 13.34), (-14.48, 18.19), (1.47, 21.03), (5.74, 19.8), (9.81, 21.11), (13, 20.68)]:
        plant(f, "Canopy", x, z, 1.81 + .38 * sin(z))
        plant(f, "Bamboo", x + .34, z - 1.32, 1.56)
    f.box(-8.81, 9.52, .61, .58, 0, 1.97, "9fa094", True)
    f.box(-8.81, 9.52, .36, .36, 1.97, 2.24, "e8e6ce")
    f.box(-8.27, 9.66, .47, .49, 0, 1.11, "cd8b49", True)
    pole = f.turn(-8.89, 14.18)
    pole.box(0, 0, .08, .08, 0, 12.4, "bdc4c4", True)
    for x, width, levels, z in [(-13.12, 9.68, 5, 25.49), (-6.39, 3.78, 4, 27.62)]:
        f.box(x, z + 4.1, width, 8.2, 0, levels * 3.12 + .61, "e0dfd9", True)
        for level in range(levels):
            y = level * 3.12
            f.box(x, z, width + .27, .39, y + .04, y + .33, "909697")
            for j in range(round(width / 2.5)):
                u = x - .5 * width + 1.26 + 2.4 * j
                f.wall(u - .67, u + .67, z - .04, y + .94, y + 2.63, "3f4950")
                f.wall(u - .67, u + .67, z - .07, y + 2.03, y + 2.13, "bec5c1")
        f.box(x - width * .5, z, .32, .64, 0, levels * 3.12 + .67, "b9b9b4")
    return bounds(f, -18.14, 14.28, 4.52, 35.88)


def lattice_wall(wall, panels):
    for i in panels:
        x = 5.2 * i
        wall.box(x, 0, 2.66, .21, 0, 1.54, ("885745", "875043", "775246")[i % 3], True)
        wall.box(x + 2.6, 0, 2.62, .24, 0, .49, "797264", True)
        for dx in (-1.32, 1.32):
            wall.box(x + dx, 0, .29, .36, .05, 1.58, "ada794", True)
        for j in range(12):
            y = .099 + .12 * j
            wall.wall(x - 1.17, x + 1.17, -.116, y, y + .018, "af836a", detail=True)
        disc(wall, x, -.126, .79, .524, "b3a585")
        disc(wall, x, -.141, .79, .417, "2a3325")
        for j in range(-2, 3):
            u = .145 * j
            half = (.185 - u * u) ** .5
            wall.wall(x - half, x + half, -.158, .77 + u, .816 + u, "c2b9a2", detail=True)
            wall.wall(x + u - .023, x + u + .023, -.166, .79 - half, .79 + half, "beb39b", detail=True)
        for y in (.56, 1.33):
            wall.wall(x + 1.36, x + 3.85, 0, y, y + .052, "a09f8c")
        for j in range(11):
            p = x + 1.55 + .209 * j
            wall.wall(p, p + .045, .02, .52, 1.35, "a09f8c", detail=True)
        plant(wall, "Canopy", x + .9, 3.05 + 1.34 * cos(i), 1.07 + .31 * sin(3 * i))
        plant(wall, "Brush", x + 3.36, 1.35 + .59 * cos(i), 1.37 + .5 * sin(i))
        for j in range(4):
            plant(wall, "Weeds", x - .56 + j * 1.34, -.61, .68 + .23 * cos(i + j))


def dazhi_groves(world, nodes):
    wall = view(world, nodes, 256, 315).turn(0, 5.69)
    lattice_wall(wall, range(-8, 18))
    datong = view(world, nodes, 40, 112.5).turn(0, 5.73)
    lattice_wall(datong, range(-21, 0))
    bend = view(world, nodes, 40, 99.67).turn(0, 5.75)
    lattice_wall(bend, range(0, 2))
    grove = view(world, nodes, 118, 317).turn(-14.8, 0)
    garden(grove, -4.31, 24.14, 16.32, 33.75, "61783e")
    world.slab(grove.point(1.56, 6.83), grove.point(-8.42, 40.85), 2.61, .036, "b7b1a3")
    for i in range(9):
        z = 10.34 + 3.45 * i
        for j in range(5):
            x = -11.66 + j * 3.54 + .63 * sin(i * j)
            if abs(x - 1.56 + .29 * (z - 6.83)) > 2.61:
                plant(grove, "Brush", x, z, 1.31 + .47 * cos(j - i))
                plant(grove, "Weeds", x + .71, z + 1.41, 2.1)
                if (i + j) % 3 == 1:
                    plant(grove, "Bamboo", x - 1.42, z - .96, .85 + .25 * sin(i))
    for x in (-1.97, 3.87):
        grove.box(x, 6.93, .21, .19, 0, 1.52, "827362", True)
    for y in (.53, 1.13):
        grove.wall(-1.99, 3.92, 6.92, y, y + .067, "897b62", True)
    for x in (-1.07, 3.11):
        grove.box(x, 7.11, .08, .095, .18, 2.19, "73736a")
        grove.box(x, 7.04, .79, .061, 1.13, 2.11, "8c4c39" if x < 0 else "948e78", detail=True)
        for j in range(4):
            grove.wall(x - .29, x + .24, 6.98, 1.35 + .16 * j, 1.41 + .16 * j, "e1d4b7", detail=True)
    verge = view(world, nodes, 118, 135)
    for i in range(-10, 17):
        if -6 <= i <= 3:
            continue
        x = 2.71 * i
        verge.box(x, 5.35, 2.72, .12, .04, .93, "859083", True)
        verge.box(x + 1.29, 5.27, .11, .13, 0, 1.06, "808373", detail=True)
        for j in range(4):
            verge.wall(x - 1.35, x + 1.35, 5.262, .15 + j * .22, .19 + j * .22, "6d7064", detail=True)
        plant(verge, "Canopy", x + .64, 10.17 + 2.2 * sin(i), 1.11 + .33 * cos(2 * i))
        plant(verge, "Brush", x + .31, 6.49, 1.21 + .46 * sin(3 * i))
        if i > 4:
            plant(verge, "Palm", x + .59, 7.81, 1.35 + .36 * sin(i))
    return [bounds(wall, -43, 92.46, -.91, 4.36), bounds(grove, -12.51, 4.06, 6.46, 41.26),
            bounds(datong, -110.62, -1.26, -.91, 4.36), bounds(bend, -1.47, 9.14, -.91, 4.36),
            bounds(verge, -28.55, -17.42, 5.18, 12.46), bounds(verge, 9.47, 44.91, 5.18, 12.46)]


def dazhi_garden(world, nodes):
    f = Frame(world, 522.4+136.52j, 1+1j)
    garden(f, -6.18, 11.61, 14.32, 12.13, "788650")
    garden(f, 12.67, 12.03, 21.72, 13.41, "acaa9e")
    front = f.turn(0, 5.71)
    for a, b in ((-13.34, 4.42), (10.66, 26.44)):
        front.box((a+b)/2, 0, b-a, .33, 0, 1.68, "8b8a83", True)
        front.box((a+b)/2, 0, b-a, .41, 1.68, 1.78, "bdb9a9")
        for j in range(6):
            y = .28*j
            front.wall(a, b, -.173, y, y+.021, "636364", detail=True)
            for k in range(int(b-a)):
                x = a+k+.27+.44*(j%2)
                front.wall(x, x+.019, -.173, y, y+.28, "686766", detail=True)
        for x in (a, b):
            front.box(x, 0, .61, .57, .02, 2.13, "696b6b", True)
            front.box(x, 0, .69, .66, 2.13, 2.26, "aeab9f")
            turned(front, x, 0, [(2.26, .13, "77766f"), (2.4, .22, "eeead2"),
                                  (2.61, .21, "e7e6db"), (2.76, 0, "fffde3")])
    double_gate(front, 7.54)
    parking_canopy(f.turn(14.64, 9.18), 8.34, 2, 8.12, 3.04)
    hatchback(f.turn(20.53, 13.57, -1), "434940")
    for j in range(6):
        x = -12.04+2.78*j
        plant(f, "Canopy", x, 9.47+2.39*cos(j), 1.26+.52*sin(j))
        plant(f, "Brush", x-.78, 7.22, 1.02+.22*sin(j))
    bridge = view(world, nodes, 118, 45)
    for x in (-4.53, 4.53):
        bridge.box(x, 4.23, .32, 8.55, 0, .62, "a5a399", True)
        for z in (.19, 4.24, 8.25):
            bridge.box(x, z, .44, .43, 0, .92, "adaaa2", True)
        bridge.box(x, 4.23, .28, 8.55, .78, .91, "b7b7b0")
    return [bounds(f, -13.41, 26.86, 5.28, 18.63), bounds(bridge, -4.78, 4.78, -.04, 8.52)]


def heyu_orchard(world, nodes):
    f = Frame(world, 790.97+8.79j, 43.46+38.46j)
    garden(f, -8.01, 12.97, 43.64, 17.46, "798549")
    garden(f, 7.33, 12.49, 3.59, 18.72, "aeaa9f")
    for left, right in ((-30.14, -1.87), (-.59, 5.37), (9.27, 17.93)):
        f.box((left+right)/2, 4.31, right-left, .13, 0, 1.24, "99a19e", True)
        for i in range(ceil((right-left)/.169)):
            x = left+i*.169
            f.wall(x, x+.037, 4.231, .02, 1.24, "c3c4bc", detail=True)
        for i in range(ceil((right-left)/2.4)):
            f.box(left+i*2.4, 4.2, .08, .074, .02, 1.35, "717774", detail=True)
    for j in range(14):
        x = -28.52+j*3.15
        if 4.6 < x < 10:
            continue
        plant(f, "Canopy", x, 9.21+1.85*sin(j), .91+.22*cos(j))
        plant(f, "Brush", x+.89, 5.32, .81+.23*sin(j))
        plant(f, "Weeds", x, 3.98, .92+.24*sin(j))
        if j%3:
            plant(f, "Palm", x+1.12, 14.23+2.14*sin(j), 1.71+.39*cos(j))
    for x in (5.73, 8.98):
        for z in (6.12, 11.23):
            f.box(x, z, .087, .088, 0, 2.84, "746d66", True)
    f.face([(5.41, 5.74, 2.68), (9.31, 5.74, 2.68), (9.31, 11.57, 2.99), (5.41, 11.57, 2.99)], "96483c")
    f.wall(5.41, 9.31, 5.74, 2.54, 2.69, "ac5041")
    for i in range(16):
        x = 5.44+.24*i
        f.face([(x, 5.74, 2.71), (x+.041, 5.74, 2.71), (x+.041, 11.57, 3.02), (x, 11.57, 3.02)],
               "bc6553", True)
    return bounds(f, -30.31, 17.99, 3.63, 21.84)


def dazhi_depot(world, nodes):
    yard = view(world, nodes, 116, 315)
    site = plot(yard, -4.44, 15.68, 5.44, 29.7, "aaa18e")
    yard.box(-3.4, 7.31, 1.06, 1.15, 0, 2.07, "d6d6cb", True)
    yard.box(-3.4, 7.31, 1.18, 1.29, 2.05, 2.18, "506474")
    for j in range(4):
        yard.wall(-3.85, -2.96, 6.71, .31 + .42 * j, .34 + .42 * j, "acafa9", detail=True)
    for x, z, heading, paint in ((1.43, 17.82, 1 - .14j, "988231"), (11.1, 21.52, 1 + .15j, "6b7459")):
        truck = yard.turn(x, z, heading)
        service_truck(truck, "e1dfce", "8a8982", paint)
        for j in range(4):
            truck.wall(-.78, .78, -.041, .89 + j * .086, .94 + j * .086, "575c57", detail=True)
        for s in (-1, 1):
            truck.box(s * 1.17, .49, .15, .14, 1.66, 2.17, "383d3c", detail=True)
        if x < 2:
            truck.box(-.63, 2.52, .47, .61, 2.39, 3.41, "d78a2d")
            truck.box(-.62, 3.61, .53, 2.76, 3.18, 3.53, "e4a247")
            truck.box(-.62, 4.09, .37, 2.4, 2.88, 3.07, "a57532")
    for j in range(7):
        for i in range(4):
            x = -2.39 + .18 * sin(i + j) if j < 4 else 6.61 + .21 * sin(i)
            z = 9.31 + j * 1.12
            yard.box(x, z, 3.89 - .47 * cos(j), .87, .05 + i * .124, .148 + i * .124,
                     ("909494", "797570", "adaba1")[i % 3], i == 0, True)
    garden(yard, 5.45, 27.17, 19.8, 5.63, "818041")
    for j in range(21):
        x = -3.93 + j * .94
        plant(yard, "Weeds", x, 24.77 + .42 * cos(j), 2.22)
        plant(yard, "Brush", x, 26.62 + .48 * sin(j), 1.36 + .47 * cos(j))
        if j % 4 == 0:
            plant(yard, "Canopy", x, 28.87, 1.36 + .28 * sin(j))
    return site


def playground_edges(world, nodes):
    f = view(world, nodes, 257, 161)
    plot(f, -16.79, 16.75, 9.24, 29.69, "aca99d")
    for x, z, radius in ((-4.57, 17.83, 2.28), (4.27, 17.52, 2.34)):
        for i in range(18):
            a, b = i * tau / 18, (i + 1) * tau / 18
            u, v = [(x + radius * cos(t), z + radius * sin(t)) for t in (a, b)]
            f.face([(x, z, .055), (*u, .055), (*v, .055)], "786e6a", True)
            world.slab(f.point(*u), f.point(*v), .09, .067, "d7d1b8", detail=True)
    for x in (-14.38, -11.86):
        for z in (20.51, 22.96):
            f.box(x, z, .093, .102, 0, 2.96, "375c8c", True)
        f.box(x, 21.73, .093, 2.52, 2.87, 2.97, "346293")
    for z in (20.51, 22.96):
        f.box(-13.12, z, 2.62, .11, 2.86, 2.97, "366696")
        for x in (-13.41, -12.86):
            f.box(x, z, .025, .03, .51, 2.92, "625b44", detail=True)
        f.box(-13.14, z, .66, .32, .48, .55, "49423b", detail=True)
    for x, end, height in ((-38.91, -17.2, 1.19), (17.22, 42.24, .88)):
        f.box((x + end) / 2, 23.81, end - x, 18.33, 0, height, "bfb7a6", True)
        f.box((x + end) / 2, 23.81, end - x, 18.33, height, height + .086, "808b54")
        for j in range(11):
            u = x + (end - x) * j / 10
            f.box(u, 14.67, .075, .094, height, height + 1.09, "abaeaa", detail=True)
        for y in (height + .24, height + 1.05):
            f.wall(x, end, 14.67, y, y + .057, "b7bbb4")
        for i in range(8):
            plant(f, "Canopy", x - .88 + (end - x) * i / 7, 34.58 + 1.62 * sin(i), 1.1 + .35 * cos(i))
    f.box(11.19, 23.65, 1.66, .16, 0, 2.44, "ab9e81", True)
    f.wall(10.47, 11.91, 23.55, 1.01, 2.31, "e2dfc7")
    for i in range(5):
        f.wall(10.59, 11.69, 23.53, 1.21 + i * .21, 1.28 + i * .21, "667252", detail=True)
    for z in (12.45, 16.06, 19.46):
        f.box(6.03, z, .54, 2.74, 0, .29, "895c4c", True)
        for i in range(4):
            f.box(5.81 + i * .14, z, .12, 2.82, .29, .39, "a37555", detail=True)
    for i in range(5):
        plant(f, "Bamboo", -26.31 + i * 1.65, 12.47 + 1.34 * cos(i), 1.39 + .41 * sin(i))
    for i in range(19):
        plant(f, "Weeds", 19.74 + 1.1 * i, 11.22 + .83 * sin(i), 1.88)
    for x in (-33.2, 23.17, 37.56):
        f.box(x, 11.23, .13, .13, 0, 5.1, "43433c", True)
        f.box(x, 11.23, .52, .53, 4.85, 5.05, "ded8c3")
        f.box(x, 11.23, .71, .69, 5.05, 5.23, "3d4949")
    return bounds(f, -39.03, 42.3, 9.63, 36.51)


def west_bamboo(world, nodes):
    f = view(world, nodes, 185, 303)
    bank = plot(f, -37.2, 31.4, 4.11, 15.16, "837558")
    for j in range(36):
        x = -36.31 + 1.88 * j
        plant(f, "Bamboo", x, 9.62 + 2.19 * sin(j), 1.32 + .26 * cos(j))
        plant(f, "Brush", x, 8.15 + 1.32 * cos(j), 1.08 + .44 * sin(j))
        plant(f, "Weeds", x - .44, 6.14, .86 + .34 * sin(j))
        if j % 3 == 1:
            plant(f, "Banyan", x, 14.11, 1.01 + .32 * cos(j))
        for k in range(2):
            f.box(x + .86 * k, 5.42, .49, .38, .03, .35 + .09 * sin(j + 2 * k), "77766c", True, True)
    return bank


def jishan_fronts(world, nodes):
    west = view(world, nodes, 154, 189)
    for x, z, w, tint in ((-2.38, 16.49, 6.18, "767f6e"), (4.3, 16.58, 6.38, "a34d34"),
                          (10.98, 16.68, 6.05, "9b5838"), (17.42, 16.78, 6.22, "42645a")):
        west.box(x, z + 2.07, w + .34, 5.22, 11.52, 11.64, tint)
        west.wall(x - w / 2, x + w / 2, z - .57, 11.33, 11.56, tint)
        for s in (-1, 1):
            for depth in (.26, 4.21):
                west.box(x + s * (w / 2 - .14), z + depth, .1, .12, 9.56, 11.54, "62655e")
        west.wall(x - w / 2, x + w / 2, z + .31, 10.24, 10.31, "565958")
        for i in range(21):
            u = x + w * ((i + .5) / 21 - .5)
            west.wall(u, u + .032, z + .33, 9.68, 10.29, "646561", detail=True)
    for x, z, w in ((-2.38, 16.49, 6.18), (4.3, 16.58, 6.38)):
        for i in range(8):
            a, b = i * pi / 16, (i + 1) * pi / 16
            west.face([(x + s * w / 2, z - 1.09 * sin(t), 2.46 + .63 * cos(t))
                       for s, t in ((-1, a), (1, a), (1, b), (-1, b))], "a25240" if x < 0 else "967763", True)
    for x, z in ((-4.88, 15.49), (.44, 15.54), (13.86, 15.72), (14.61, 15.77)):
        planter(west, x, z, .36)
    for x, tint in ((-3.2, "e2cb86"), (2.18, "b3aa97")):
        west.box(x, 15.68, .6, .39, .06, .14, "706458", detail=True)
        west.box(x, 15.68, .5, .11, .13, .98, tint, detail=True)
        for j in range(3):
            west.wall(x - .16, x + .16, 15.61, .38 + j * .16, .44 + j * .16, "915634", detail=True)
    east = view(world, nodes, 159, 162)
    east.box(-6.71, 6.13, .68, 2.87, 0, .37, "915243", True)
    for j in range(4):
        east.box(-6.71, 6.13, .71, 2.89, .08 + .09 * j, .092 + .09 * j, "c09578", detail=True)
        plant(east, "Brush", -6.71, 5.13 + .71 * j, .41 + .09 * cos(j))
    for x in (-3.58, 3.84):
        world.slab(east.point(x, 4.37), east.point(x, 8.3), .036, .043, "827c72", detail=True)
    bench = Frame(world, 815.918 - 519.91j, -.02 + 1j)
    for x in (-3.16, -1.62):
        bench.box(x, -.94, .09, .51, .01, .46, "35332e", True)
        bench.box(x, -.76, .08, .07, .43, .92, "38342e", detail=True)
    for z in (-1.13, -.99, -.85):
        bench.box(-2.39, z, 2.11, .12, .41, .49, "70493c", detail=True)
    for y in (.59, .77):
        bench.box(-2.39, -.81, 2.11, .099, y, y + .14, "885343", detail=True)
    return [bounds(west, -5.44, 20.8, 15.17, 16.89), bounds(east, -7.16, -6.27, 4.56, 7.67)]


def jishan_yard(world, nodes):
    f = view(world, nodes, 25, 343)
    lot = plot(f, -10.04, 4.31, 3.31, 25.58, "bcb6ad")
    hatchback(f.turn(-3.49, 6.43, -1j), "c0c1bd")
    f.wall(-6, -.87, 14.13, .1, 3.35, "89857c", True)
    for j in range(18):
        x = -5.96 + j * .28
        f.wall(x, x + .043, 14.105, .1, 3.28, "69655d", detail=True)
    for z in (5.1, 8.14, 11.94, 13.76):
        f.box(-.92, z, .12, .14, 0, 3.16, "898a82", True)
        rod(f, -1, 2.39, -1.56, 3.12, z, .084, "8b887f")
    f.box(-2.69, 13.96, 3.65, .21, 3.12, 3.51, "939083")
    f.box(-2.73, 12.36, 2.14, 1.03, .01, 2.01, "73756e", True)
    f.box(-1.97, 23.13, 12.28, 4.72, 0, 5.91, "a4594a", True)
    f.box(-1.97, 23, 12.56, 5.04, 5.87, 6.07, "bdb49f")
    for j in range(4):
        x = -6.92 + j * 2.78
        f.wall(x, x + 1.07, 20.72, 3.21, 4.88, "564f4c")
        for k in range(4):
            f.wall(x + .066, x + 1, 20.69, 3.29 + .37 * k, 3.34 + .37 * k, "87786e", detail=True)
    for j in range(9):
        x = -.73 + .53 * j
        f.box(x, 19.48, .49, 1.25, .01, 1.64, "9c5736", True)
        for y in (.49, .96, 1.42):
            f.wall(x - .19, x + .18, 18.84, y, y + .076, "643c29", detail=True)
    for j in range(5):
        z = 8.64 + j * 2.02
        for i in range(3 + j):
            f.box(3.18 + .067 * sin(i), z, 1.27, 1.46, .016 + .191 * i, .19 * (i + 1),
                  ("a9a99d", "858578", "c8c3b5")[i % 3], True, True)
        plant(f, "Canopy", 6, z + 2.76, 1.16)
    for i in range(4):
        f.box(4.8, 10.54 + i * 4, .17, 4, 0, 1.43, "879588", True)
    return lot


def fangping_forecourt(world, nodes):
    f = view(world, nodes, 62, 254).turn(0, 0, 1 + .022j)
    for x, z, color in [(-7.96, 5.17, "313438"), (-5.8, 5.14, "a5a6a3"), (10.17, 6.17, "302d34"),
                        (12.33, 6.51, "5a424a"), (14.1, 7.03, "27303e")]:
        scooter(f.turn(x, z, .18 - 1j), color)
    for i in range(4):
        x = -2.65 + .43 * i
        f.box(x, 5.63, .38, .39, .014, .68, "344c67", True)
        f.box(x, 5.63, .41, .42, .68, .74, "61738b", detail=True)
    for x in (-.79, 4.68):
        f.box(x, 6.14, .38, .38, .01, 2.4, "965744", True)
        f.box(x, 6.14, .52, .52, 2.39, 2.54, "747168")
        f.box(x, 6.14, .29, .29, 2.54, 2.71, "938575")
    for i in range(3):
        z = 8.81 + 1.31 * i
        f.box(3.79, z, .83, .99, 0, .84, "928e82", True)
        f.box(3.79, z, .89, 1.04, .84, .89, "c4bfae", detail=True)
    for x in (-1.9, 2.04):
        f.box(x, 9.39, .092, .1, 3.54, 4.32, "858987")
    rod(f, -1.91, 4.28, 2.04, 4.28, 9.39, .098, "7a817f")
    return [bounds(f, -8.95, -.88, 4.45, 5.92), bounds(f, 9.27, 15.01, 6.27, 7.52)]


def xiaping_banks(world, nodes):
    origin = nodes[91][1]
    f = Frame(world, origin, (nodes[218][1] - origin) * -1j)
    for left, right, z in [(-8.72, 26, 8.55), (26, 82.67, 5.33)]:
        f.box((left + right) / 2, z, right - left, .24, 0, 2.03, "5d5b59", True)
        f.box((left + right) / 2, z, right - left, .29, 2.03, 2.16, "74726a")
        for j in range(ceil((right - left) / 3.34)):
            x = left + j * 3.34
            f.wall(x, x + .07, z - .13, 0, 2.034, "484744", detail=True)
    f.box(26, 6.94, .23, 3.2, .01, 2.14, "636262", True)
    for j in range(26):
        x = -8.62 + j * 3.68
        plant(f, "Canopy", x, 17.67 + 4.21 * sin(j), .99 + .42 * cos(j))
        if j < 9:
            plant(f, "Brush", x, 6.83, 1.12 + .21 * cos(j))
            plant(f, "Bamboo", x + .69, 10.13, .94)
    for j in range(9):
        plant(f, "Brush", 29 + 3.93 * j, 8.72, 1.89 + .38 * sin(j))
    for x in (73, 76.4, 81.14):
        plant(f, "Canopy", x, 12.84, 1.26)
    shed = f.turn(67.61, 12.24, 1 + 1.05j)
    cottage(shed, 7.76, 7.09, 3.39, "8c8172", "494842")
    end = shed.turn(3.89, .09, -1j)
    for i in range(13):
        end.wall(.07, 6.86, -.042, 1.14 + .16 * i, 1.19 + .16 * i, "52463e", detail=True)
    end.wall(2.72, 3.42, -.065, 3.52, 4.14, "3b3732")
    for i in range(6):
        z = 1.52 + .42 * i
        end.face([(z, -.15, 2.93), (z + .42, -.15, 2.93), (z + .42, -1.33, 2.63),
                  (z, -1.33, 2.63)], "93725a" if i % 2 else "82624a", True)
    shed.face([(-3.84, -.12, 3.25), (3.78, -.12, 3.25), (3.78, -2.18, 2.14), (-3.84, -2.18, 2.14)], "706359")
    for x in (-3.67, .67, 3.67):
        shed.box(x, -1.94, .118, .118, 0, 2.28, "574a3f", True)
    fence = view(world, nodes, 223, 244)
    for j in range(16):
        x = -20.72 + j * 1.65
        fence.box(x, 3.77, .052, .059, 0, 1.14, "a4a69c", True)
        plant(fence, "Weeds", x, 4.7, 1.61)
        for k in range(1, 5):
            u = x + k * .32
            fence.wall(u, u + .035, 3.77, .04, 1.12, "a3a399", detail=True)
    for h in (.24, 1.1):
        fence.box(-7.52, 3.77, 26.41, .063, h, h + .066, "c3c2b6")
    return [bounds(f, -8.82, 25.84, 8.31, 18.06), bounds(f, 25.84, 82.79, 5.19, 21.56),
            bounds(fence, -20.76, 5.79, 3.64, 5.81)]


def yuying_bridge(world, nodes):
    road = view(world, nodes, 65, 356).turn(13.92, .29, 1 - .56j)
    wall = road.turn(5.05, 17.57, 1j)
    wall.box(4.78, 0, 15.98, .24, .01, 2.37, "88877f", True)
    wall.box(4.78, 0, 15.99, .32, 2.37, 2.52, "79776c")
    wall.wall(4.27, 9.03, -.134, .91, 1.89, "b6b6af", detail=True)
    for j in range(12):
        x = j * 1.34 - 3.02
        wall.wall(x, x + .142, -.139, .01, 2.39, "736e61", detail=True)
        plant(wall, "Brush", x, 2.57, 1.43)
    for x in (-1.17, 5.61, 11.06):
        plant(wall, "Canopy", x, 3.26, 1.38)
    yard = view(world, nodes, 65, 176)
    apron = plot(yard, -17.33, 1.23, 16.84, 39.61, "aaaba3")
    yard.box(-8.22, 36.67, 17.16, 4.72, .01, 4.48, "bbb7ab", True)
    yard.wall(-16.51, .02, 34.28, .01, 3.29, "4a4741")
    yard.box(-8.14, 34.08, 17.91, .44, 3.21, 4.28, "c2beb2")
    yard.box(-8.14, 34.08, 17.91, .44, 4.28, 5.19, "a2453e")
    for x in (-16.52, -10.98, -5.63, -.11):
        yard.box(x, 33.97, .27, .34, 0, 3.56, "787671", True)
    for j, paint in enumerate(["d0ceca", "575751", "d2d5cb", "c3c5ba"]):
        hatchback(yard.turn(-14.68 + j * 3.08, 21.36 + .42 * cos(j), -1), paint)
    return [apron, bounds(wall, -3.29, 12.88, -.14, 4.25)]


def pedestrian_crossings(world, nodes):
    bridge = view(world, nodes, 49, 301)
    railing(bridge, -7.63, 15.62, 23.54, "c4c3ae", 1.2)
    for x in (-6.83, -3.28, 3.48, 8.15, 15.31):
        plant(bridge, "Canopy", x, 30.58 + .64 * sin(x), 1.73)
    plant(bridge, "Hedge", -5.72, 22.8, .95)
    lane = view(world, nodes, 61, 221)
    lane.box(-6.73, 9.27, 23.06, .32, 0, 2.11, "d0cfc6", True)
    lane.box(-6.73, 9.27, 23.23, .42, 2.11, 2.23, "9f9d91")
    for x in (-15.93, -11.35, -6.53, -2.22, 1.11):
        lane.wall(x - .46, x + .46, 9.088, .79, 1.62, "6f4942")
        for j in range(4):
            u = x + .19 * j - .43
            rod(lane, u, .79, u + .24, 1.62, 9.07, .03, "a58272")
            rod(lane, u + .24, .79, u, 1.62, 9.07, .03, "a58272")
        plant(lane, "Canopy", x - .37, 16.83, 1.19)
    lane.box(-2.05, 12.68, 11.65, 4.74, .03, 3.51, "b6b2a9", True)
    lane.box(-2.05, 12.68, 11.86, 4.96, 3.51, 3.71, "a4896f")
    corner_mirror(lane, 3.87, 5.43)
    for f, x, z, count in [(lane, 1.19, 6.71, 3), (bridge, 8.82, 19.92, 5)]:
        f.box(x, z, count + .51, 1.13, 0, .28, "9b9c92", True)
        for j in range(count):
            u = x - (count - 1) * .5 + j
            height = 1.15 if j == count - 1 else 1.62
            f.box(u, z, .94, .86, .28, height, "b3b6b2", True)
            f.wall(u - .38, u + .38, z - .442, .39, height - .1, "a3a8a3")
            f.wall(u + .26, u + .31, z - .466, .76, .91, "777d78", detail=True)
        for sign in (-1, 1):
            u = x + sign * count * .44
            rod(f, u - .18, .02, u + .05, .27, z - .58, .16, "dda94a")
            rod(f, u + .036, .02, u + .26, .27, z - .58, .16, "383732")
    return [bounds(bridge, -7.81, 15.78, 19.29, 23.81), bounds(lane, -18.39, 5.21, 7.97, 15.28),
            bounds(lane, -.64, 4.32, 6.32, 7.32)]


def dali_court(world, nodes):
    f = view(world, nodes, 135, 40).turn(-.47, 7.28, 1 + .012j)
    f.box(7.52, 0, 49.36, .24, .01, 2.42, "d2cdbe", True)
    f.box(7.52, 0, 49.46, .37, 2.42, 2.56, "e0d9ca")
    for j in range(12):
        x = -16.99 + j * 4.1
        f.wall(x, x + 3.95, -.143, .84, 2.28, "a14d42")
        for k in range(6):
            f.wall(x, x + 3.95, -.155, .92 + k * .21, .931 + k * .21, "7d3d36", detail=True)
        if j < 6:
            f.box(x, .14, .152, .16, 2.4, 6.06, "246281")
            f.box(x, .14, .29, .29, 2.54, 2.73, "346d92")
            f.wall(x, x + 4.1, .12, 3.14, 4.99, ("d7ae53", "ce645d", "67aab6")[j % 3])
            f.face([(x, .08, 3.14), (x + .47, .08, 4.6), (x + 2.62, .08, 3.14)], "76aa83")
            f.face([(x + 1.09, .07, 4.99), (x + 3.72, .07, 3.26), (x + 4, .07, 4.99)], "5b98b4")
            f.wall(x, x + 4.1, .14, 5.91, 6.02, "3683a2")
        if j >= 4:
            f.wall(x + .08, x + 3.83, -.176, 1.28, 2.18, "dfbc8a")
            disc(f, x + .45, -.19, 1.73, .279, "b56442")
            disc(f, x + .45, -.209, 1.73, .192, "e8bf63")
            f.wall(x + .88, x + 3.62, -.19, 1.41, 1.49, "aa6048", detail=True)
    f.box(7.62, .03, .18, .18, 2.45, 6.03, "276489")
    for j in range(64):
        x = -16.95 + j * .384
        rod(f, x, 2.58, min(x + 1.41, 7.59), 5.94, -.04, .023, "657d76")
        rod(f, x, 2.58, max(x - 1.41, -16.98), 5.94, -.04, .023, "657d76")
    for y in (3.93, 5.21):
        f.wall(-17.04, 7.63, -.042, y, y + .052, "556d64", detail=True)
    f.wall(-6.65, -.87, -.176, .86, 2.24, "bb5956")
    for i in range(25):
        x = -6.57 + i * .22
        f.wall(x, x + .035, -.19, .94, 2.19, "e9bba1", detail=True)
    for j in range(6):
        plant(f, "Canopy", 10.54 + j * 4.02, 5.63 + .49 * sin(j), 1.62)
    return bounds(f, -17.28, 32.32, -.29, 7.29)


def riverside_edges(world, nodes):
    field = view(world, nodes, 169, 34)
    for i in range(15):
        x = -9.51 + i * 1.21
        height = .79 + .24 * sin(i * 1.21)
        field.box(x, 6.12, 1.19, .049, .01, height, ("b2ada0", "d6d1c4", "c9c1bb")[i % 3], True)
        if i in (4, 9, 12):
            disc(field, x, 6.071, .57, .511, "bab9bd")
    for i in range(12):
        x = -12.64 + i * 2.78
        field.box(x, 11.21, .074, .091, 0, 1.76, "837759")
        plant(field, "Hedge", x, 11.16, 1.56)
        plant(field, "Brush", x + 1.14, 11.09, 1.48)
        plant(field, "Canopy", x, 20.3 + 3 * cos(i), 1.24)
    field.box(2.66, 11.21, 30.76, .079, 1.71, 1.8, "79725f")
    grove = view(world, nodes, 169, 214)
    for i in range(5):
        plant(grove, "Palm", -13.47 + 1.92 * i, 14.24 + 4 * cos(i), 1.57 + .39 * sin(i))
        plant(grove, "Brush", -13.84 + 1.86 * i, 12.73 + 3 * cos(i), 1.96)
    course = view(world, nodes, 75, 51)
    railing(course, -4.15, 14.54, 4.32, "71776f", 1.14)
    for y in (.55, .87):
        course.wall(-4.15, 14.54, 4.32, y, y + .054, "858b85")
    for j in range(12):
        x = -11.39 + j * 2.3
        plant(course, "Weeds", x, 8.26, 2.9 + .27 * cos(j))
        plant(course, "Brush", x + .36, 9.69, 1.79 + .49 * sin(j))
    embankment = view(world, nodes, 90, 24)
    embankment.box(14.09, 4.72, 48, .18, .01, 1.84, "5a5251", True)
    embankment.box(14.09, 4.72, 48, .24, 1.84, 1.95, "797369")
    for j in range(15):
        x = -9.6 + 3.31 * j
        embankment.wall(x, x + .13, 4.61, .09, 1.82, "514742", detail=True)
        plant(embankment, "Brush", x + .64, 8.02, 1.74 + .64 * sin(j))
    return [bounds(field, -10.13, 8.27, 6.05, 6.18), bounds(field, -12.86, 18.27, 10.99, 20.41),
            bounds(grove, -14.32, -5.07, 8.76, 19.54), bounds(course, -4.36, 14.77, 4.1, 4.56),
            bounds(embankment, -9.92, 38.19, 4.56, 4.86)]


def civic_edges(world):
    school = Frame(world, -375.933+324.655j, .73135-.682j)
    wall = school.turn(8.4, 0, 1j)
    areas = [bounds(school, 7.35, 29.74, -6.63, 18.51)]
    guardhouse(wall, -1.85, 5.67, "bbb4a2")
    wall.box(1.75, .52, 1.33, 1.06, .02, 5.36, "3a3937", True)
    wall.box(1.75, .52, 1.41, 1.16, 5.37, 5.54, "55534f", detail=True)
    label(wall, 1.75, -.035, .73, .83, 4.16, (384, 0, 416, 192))
    for a, b in ((-35.1, -8.18), (2.42, 18.27)):
        wall.box((a+b)*.5, 0, b-a, .48, .01, .98, "b2a596", True)
        wall.box((a+b)*.5, 0, b-a, .56, .98, 1.08, "d7c4a8", detail=True)
        for i in range(int((b-a)/1.34)):
            x = a+.79+i*1.34
            for u, v in ((-.69, .51), (-.57, .74), (-.42, .31)):
                wall.wall(x+u, x+u+.99, -.258, v, v+.022, "8e8477", detail=True)
            plant(wall, "Brush", x, 1.77, .86+.17*(i%2))
            if i%5 == 1:
                plant(wall, "Palm", x+.6, 4.73, 1.31)
            elif i%5 == 3:
                plant(wall, "Canopy", x+.7, 3.89, 1.34)
    for x in (-8.3, 2.6):
        wall.box(x, .21, .66, .74, 0, 2.21, "938778", True)
    for i in range(6):
        plant(school, "Canopy", 20.45+i*2.82, 14.37+2.4*cos(i), 1.38)
    court = Frame(world, 83.695-161.558j, .83867-.54464j)
    areas.append(bounds(court, 5.2, 18.64, -3.87, 17.54))
    for x, z in ((8.94, 3.11), (13.2, 9.1), (9.54, 14.92)):
        garden(court, x, z, 4.1, 2.64, "756f4f")
        plant(court, "Canopy", x, z, .97)
        for j in range(7):
            plant(court, "Hedge", x+1.76*cos(j*.89), z+1.09*sin(j*.89), .71)
        bench = court.turn(x-2.22, z, 1j)
        bench.box(0, 0, 1.84, .43, .39, .5, "8a6850", detail=True)
        for edge in (-.71, .71):
            bench.box(edge, 0, .088, .37, .03, .42, "5f5851", detail=True)
    lot = Frame(world, 277.069-170.263j, .40674+.91355j)
    areas.append(bounds(lot, 4.81, 23.46, -8.14, 30.36))
    railing(lot.turn(17.83, 0, 1j), -25.56, 6.76, .31, "75766d", 1.11)
    for i in range(9):
        plant(lot, "Canopy", 20.73+1.04*sin(i), -6.74+i*4.18, 1.26)
    for z in (-4.2, -.9, 2.4, 5.7, 9, 12.3, 15.6, 18.9, 22.2):
        world.slab(lot.point(10.89, z), lot.point(16.36, z), .083, .019, "dbd6c4", detail=True)
    barrier = lot.turn(-3.29, 9.35, -1j)
    for j in range(14):
        x = j*1.17
        barrier.box(x+.58, .24, 1.15, .103, 0, 2.12, "cad1c8" if j%2 else "567695", True)
        barrier.box(x, .24, .056, .16, 0, 2.23, "827d76", detail=True)
    field = Frame(world, -25.659-394.209j, .84805-.52992j)
    railing(field.turn(5.55, 0, 1j), -21.43, 8.74, .13, "697267", 1.41)
    for i in range(47):
        plant(field, "Weeds", 7.21+1.65*(i%6), i*.53-4.81, .79+.28*sin(i))
    field = Frame(world, -210.97+243.428j, -.69466-.71934j)
    railing(field.turn(-7.67, 0, -1j), -.8, 5.44, .27, "655e53", 1.31)
    f = Frame(world, -205.21-95.991j, .82904-.55919j)
    garden(f, -2.71, -4.78, 4.31, 7.94, "6b7448")
    f.box(-.68, -4.78, .19, 7.94, .01, .53, "964e3d", True)
    f.box(-.68, -4.78, .23, 7.94, .54, .58, "b9ada0", detail=True)
    plant(f, "Canopy", -3.48, -6.78, .77)
    for i in range(7):
        plant(f, "Brush", -1.55, -8.21+i*1.04, .77)
    f = Frame(world, 99.404+219.737j, .88295+.46947j)
    areas.append(bounds(f, 5.46, 19.46, -9.78, 10.87))
    garden(f, 12.14, 1.82, 11.69, 13.72, "aca28e")
    for i in range(9):
        plant(f, "Hedge", 6.18+1.27*i, 10.63, .81+.16*sin(i))
    f = Frame(world, 62.2-20.56j, .88295-.46947j)
    areas.append(bounds(f, -11.94, -3.57, -15.55, -8.01))
    garden(f, -7.8, -11.84, 8.27, 7.34, "938068")
    for i in range(29):
        plant(f, "Weeds", -4.41-1.35*(i%5), -.98*(i//5)-9.29+.31*sin(i), .68+.22*cos(i))
    for i in range(5):
        plant(f, "Brush", -10.19-.5*sin(i), -8.89-1.37*i, .76+.32*cos(i))
    f = Frame(world, 50.04-69.71j, .54464+.83867j)
    railing(f.turn(4.27, 0, 1j), -12.53, 6.04, .35, "666358", 1.38)
    for i in range(16):
        plant(f, "Brush", 5.56+.81*(i%5), -6.21+1.12*i, .87+.35*sin(i))
        plant(f, "Weeds", 11.57-1.17*(i%4), -6.88+1.38*i, 1.12)
    f = Frame(world, -408.84-61.25j, .98769+.15643j)
    wall = f.turn(-4.39, 0, -1j)
    railing(wall, -9.51, 24.96, .25, "4f5349", 1.72)
    wall.box(7.73, .28, 34.55, .43, .23, .83, "868176", True)
    for i in range(8):
        plant(f, "Canopy", -7.81-1.82*cos(i), -8.47+4.62*i, 1.12+.32*sin(i))
    f = Frame(world, 197.44+255.48j, .94552+.32557j)
    sheet = f.turn(5.32, 0, 1j)
    sheet.box(-3.97, 0, 21.52, .137, .035, 1.49, "939792", True)
    for i in range(43):
        x = -14.63+.5*i
        sheet.wall(x, x+.044, -.083, .04, 1.51, "717671", detail=True)
    for i in range(13):
        for side in (-1, 1):
            plant(f, "Brush", side*(6.32+1.42*(i%4)), 2.71*i-9.53, .91+.26*cos(i))
            if i%2:
                plant(f, "Canopy", side*(9.81+1.76*cos(i)), 2.27*i-7, .93+.37*sin(i))
    f = Frame(world, 461.99-180.36j, .682-.73135j)
    railing(f.turn(5.19, 0, 1j), 8.81, 15.22, .08, "554c4a", 1.48)
    for i in range(5):
        plant(f, "Brush", 6.82+.63*cos(i), -14.99+1.21*i, 1.06)
        if i%2:
            plant(f, "Palm", 8.16, -14.11+i, 1.12)
    f = Frame(world, 634.73-262.8j, .99027-.13917j)
    for i in range(9):
        plant(f, "Brush", -6.18-1.49*cos(i), .28+1.12*i, .78+.27*sin(i))
    f = Frame(world, -523.61+667.64j, -.84805-.52992j)
    areas.append(bounds(f, -15.14, -5.71, -13.41, 11.16))
    for j in range(9):
        z = -12.57+2.84*j
        world.slab(f.point(-14.4, z), f.point(-8.9, z), .087, .022, "ded8c8", detail=True)
    f = Frame(world, -990.75-155.37j, -1)
    areas.append(bounds(f, 4.58, 10.35, -9.01, 11.42))
    for i in range(11):
        plant(f, "Brush", -6.15-.54*cos(i), -11.44+2.59*i, .96)
        if i%2:
            plant(f, "Canopy", -9.15-2.72*cos(i), -12.71+2.61*i, 1.24+.37*sin(i))
    f = Frame(world, -600.27-618.99j, -.90631-.42262j)
    garden(f, -9.65, -4.86, 8.26, 16.17, "777b52")
    for i in range(18):
        plant(f, "Weeds", -9.17+3.36*sin(i), -11.85+.82*i, .86)
    f = Frame(world, 353.85+31.12j, .39073-.9205j)
    for i in range(5):
        plant(f, "Canopy", 14.55+2.96*cos(i), -7.91+7.12*i, 1.38+.39*sin(i))
    f = Frame(world, -491.79+424.9j, -.88295-.46947j)
    garden(f, -5.99, 1.68, 2.46, 10.83, "778052")
    for j in range(6):
        plant(f, "Hedge", -6.46, -2.66+1.56*j, .76)
    apron = f.turn(5.44, 0, 1j)
    railing(apron, -8.71, -1.87, .37, "5a765e", 1.22)
    for j in range(4):
        x = -8.48+2.11*j
        apron.box(x, .37, .09, .12, 1.1, 3.29, "597765", detail=True)
        apron.box(x, 1.38, .086, 2.13, 3.18, 3.26, "597765", detail=True)
        plant(apron, "Brush", x, 1.76, .91)
    apron.box(-5.18, .37, 7.14, .095, 3.16, 3.29, "617b6b")
    f = Frame(world, 86.55+93.8j, -.85717+.51504j)
    areas.append(bounds(f, 5.43, 10.64, -10.92, 11.73))
    wall = f.turn(5.65, 0, 1j)
    for a, b in ((-11.43, -2.1), (2.31, 10.52)):
        railing(wall, a, b, .17, "756863", 1.64)
        wall.box((a+b)*.5, .19, b-a, .36, .21, 1.14, "c6bdb3", True)
        for i in range(5):
            plant(wall, "Brush", a+.76+1.64*i, 1.24, .86)
    for x in (-2.12, 2.3):
        wall.box(x, .17, .45, .5, 0, 2.14, "afa495", True)
    f = Frame(world, -373.34-215.81j, .39073+.9205j)
    f.box(-5.07, 8.06, .41, 10.43, 0, 1.55, "a25f4e", True)
    f.box(-5.07, 8.06, .47, 10.53, 1.54, 1.68, "ae9b8a")
    f.box(6.42, -5.21, 4.13, 11.78, 2.78, 2.94, "999d9c")
    for z in (-10.95, -5.29, .51):
        f.box(4.51, z, .09, .11, 0, 2.81, "606562", True)
    f = Frame(world, -671.12-421.19j, .74314-.66913j)
    for i in range(5):
        plant(f, "Brush", 5.62+.45*sin(i), -7.91+1.4*i, .82)
    f = Frame(world, -317.59-31.29j, .69466+.71934j)
    plant(f, "Canopy", -6.83, 8.21, 1.12)
    f = Frame(world, 384.92-588.72j, -.97437-.22495j)
    railing(f.turn(-4.58, 0, -1j), -9.91, 8.4, .17, "637371", 1.38)
    f = Frame(world, 451.79-308.46j, .99939-.0349j)
    for i in range(7):
        plant(f, "Brush", -3.49+i*1.46, 18.3+cos(i), .93)
        if i%3 == 0:
            plant(f, "Canopy", -3.26+i*1.69, 21.61+1.25*sin(i), .87)
    f = Frame(world, -630.03-497.42j, -.64279+.76604j)
    for j in range(6):
        plant(f, "Brush", 7.31, 30.38+1.55*j, 1.04)
        if j%2:
            plant(f, "Canopy", 10.91, 30+1.66*j, 1.06)
    f = Frame(world, 767.6+646.84j, .87462+.48481j)
    areas.append(bounds(f, -8.17, -5.37, -3, 7))
    f = Frame(world, 412.92+332.94j, -.08716+.99619j)
    areas.append(bounds(f, 4.17, 11.41, -6.2, 7.94))
    f.box(4.58, -3.55, .24, 4.47, .05, .89, "a4654f", True)
    f.box(4.58, -3.55, .31, 4.54, .88, .97, "c1b7aa", detail=True)
    f.box(8.55, -3.23, 5.32, 5.69, 2.62, 2.78, "7b827b")
    for x in (6.07, 11.08):
        for z in (-5.81, -.59):
            f.box(x, z, .11, .11, 0, 2.63, "767b77", True)
    f = Frame(world, 178.05-382.11j, .43837+.89879j)
    railing(f.turn(4.54, 0, 1j), -10.24, 8.16, .22, "7b827c", .97)
    for j in range(11):
        plant(f, "Brush", 8.11+1.98*cos(j), -8.21+1.79*j, 1.19)
        plant(f, "Weeds", 6.14+.26*sin(j), -7.44+1.67*j, .82)
    return areas


def draw_neighborhoods(world, source, blocks, roads, paths, pavement, nodes):
    titles(world)
    return [*civic_edges(world), cafe(world, nodes), *yu_ying_wall(world, nodes), school_court(world, nodes), daycare(world, nodes),
            *fude_lane(world, nodes), covered_market(world, nodes), entrance(world, nodes),
            park_boundary(world, nodes, 130, 227, -10.54, 12), park_boundary(world, nodes, 131, 242, -29, 16),
            park_boundary(world, nodes, 185, 123, -61, 34),
            *fire_hall(world, nodes),
            *painted_grounds(world, nodes, roads),
            *campus_gates(world, nodes),
            *school_fronts(world, nodes),
            *pitaya(world, nodes),
            *jianguo_sheds(world, nodes),
            *farmyards(world, nodes),
            *rural_homes(world, nodes),
            *construction(world, nodes),
            *pool(world, nodes),
            *dali_store(world, nodes),
            *xinglong_yard(world, nodes),
            *xiaping_site(world, nodes),
            *linan_courts(world, nodes),
            *linan_parking(world, nodes),
            *southern_yards(world, nodes),
            *southern_roadsides(world, nodes),
            *jiazheng_farm(world, nodes),
            *renmei_approach(world, nodes),
            *zhongshan_banks(world, nodes),
            *jiazheng_banks(world, nodes),
            *jiazheng(world, nodes),
            *zhongshan_garage(world, blocks),
            *parking(world, nodes),
            *dongxiang(world, nodes),
            *dinglin_riverside(world, nodes),
            *putou_yards(world),
            *jianguo_court(world),
            *dazhi_trellis(world),
            *linsen_drive(world, roads),
            *shuita_parking(world),
            *ziqiang_campus(world),
            *dinglin_sheds(world, nodes),
            xinhe_yards(world, nodes),
            dinglin_parking(world, nodes),
            dazhi_driveway(world, nodes),
            *dazhi_groves(world, nodes),
            *dazhi_garden(world, nodes),
            heyu_orchard(world, nodes),
            dazhi_depot(world, nodes),
            playground_edges(world, nodes),
            west_bamboo(world, nodes),
            *jishan_fronts(world, nodes),
            jishan_yard(world, nodes),
            *fangping_forecourt(world, nodes),
            *xiaping_banks(world, nodes),
            *yuying_bridge(world, nodes),
            *pedestrian_crossings(world, nodes),
            dali_court(world, nodes),
            *riverside_edges(world, nodes)]
