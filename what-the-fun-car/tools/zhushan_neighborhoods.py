from base64 import b64encode
from io import BytesIO
from math import ceil, cos, pi, sin, tau
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont
from shapely.ops import substring

from zhushan_corridors import corner_mirror
from zhushan_landmarks import Frame, plot
from zhushan_yards import bounds, crown, garden, hatchback, painted_fence, plant, planter, scooter, tank, vendor, view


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
        (192, 24, "南投縣前山國民小學", "bdb6a7", "26251f"),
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
    hatchback(drive.turn(3.52, 6.32, -.63 + 1j), "262e33", True)
    plant(drive, "Canopy", .94, 11.09, .63)
    drive.box(5.77, 6.12, .186, .194, 0, 8.77, "797573", True)
    for j in range(4):
        drive.box(5.77, 6.12, .208, .221, .19 + .37 * j, .35 + .37 * j, "cb983e")
    return bounds(drive, -13.23, 9.72, 4.34, 22.91)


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


def fire_hall(world, nodes):
    f = view(world, nodes, 263, 257)
    lot = plot(f, -15.2, 28.94, 4.66, 32.77, "aba69b")
    f.box(6.78, 26.14, 43.95, 13.16, 0, 13.22, "a16053", True)
    f.box(6.78, 14.75, 43.95, 9.76, 4.12, 13.22, "a86152", True)
    world.slab(f.point(-15.2, 14.75), f.point(28.8, 14.75), 9.72, 4.12, "73655a")
    f.box(-9.76, 14.76, 10.89, 9.71, 0, 4.11, "ac675c", True)
    f.wall(-4.33, 28.62, 19.52, .12, 4.09, "342e2c")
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
        service_truck(f.turn(x, z), "b13027", "f09c42", "91352c")
    for x in (-11, -8.17, -5.34, -.3, 8.25, 15.16):
        world.slab(f.point(x, 4.79), f.point(x, 9.3), .067, .03, "e2dfcb")
    hatchback(f.turn(-5.05, 7.31, -1 - .29j), "7c3230")
    garden(f, -2.53, 6.16, 1.12, 1.16, "42628c")
    f.box(-3.27, 12.14, 1.96, 4.14, 0, 4.09, "ae6351", True)
    glazing(f, -4.16, -1.44, 9.79, 1.03, 3.59, 6, "635e5a", "d0cabb")
    for x in (-4.23, -1.37, 5.6, 7.9):
        f.box(x, 9.59, .73, .39, 6.19, 6.74, "ccc7bd", detail=True)
        disc(f, x, 9.36, 6.45, .19, "686966")
    f.box(-19.71, 11.7, 8.23, 8.81, 0, 4.83, "d2ccab", True)
    f.wall(-23.66, -15.79, 7.26, 0, 2.87, "4a5047")
    plant(f, "Canopy", -17.33, 18.35, 1.27)
    return [lot, bounds(f, -24, -15.42, 6.35, 19.34)]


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


def campus_gates(world, nodes):
    school = view(world, nodes, 173, 223)
    lot = plot(school, -22.57, 14.77, 4.92, 21, "ad9b88")
    school.box(-2.74, 10.63, 1.09, .96, 0, 4.38, "98574a", True)
    school.box(-2.74, 10.63, 1.92, 1.42, 4.27, 4.66, "845245")
    school.face([(-3.73, 9.84, 4.63), (-2.75, 9.84, 5.47), (-1.77, 9.84, 4.63)], "9b7362")
    label(school, -2.74, 10.1, .51, .82, 3.25, (352, 160, 384, 320))
    guardhouse(school, 2.66, 10.46, "98604d")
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
        school.box(x, 5.4, .31, .36, 0, .065, "634234")
        school.face([(x - .16, 5.41, .07), (x + .16, 5.41, .07), (x, 5.41, .72)], "e45323")
    for x in (-18, -15.4, 5.29, 8.21, 13.9):
        plant(school, "Canopy", x, 11.56, 1.33)
    rear = school_wing(school, -10, 32.4, 29, 8.02, 4, "b9a989")
    wing = school_wing(school.turn(-16.59, 19, -1j), 0, 0, 17.65, 8, 5, "b3977c")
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
    center = view(world, nodes, 100, 41)
    center.box(-8.16, 8.39, 8.66, .61, 0, 1.96, "c0bdab", True)
    label(center, -5.98, 8.047, 3.54, .86, .96, (0, 192, 352, 224))
    guardhouse(center, 4.35, 10.7, "a9a994")
    center.box(4.39, 9.06, 1.95, .62, 2.43, 3.58, "544e42")
    center.box(1.4, 8.39, .46, .54, 0, 1.9, "adae9d", True)
    railing(center, 6.09, 20.1, 8.44, "52564b")
    railing(center, -32.9, -12.12, 9.27, "505d45")
    hatching(center, .15, .98, 11.38, 4.28)
    for x in (-23.6, -16.5, -9.31, -6.1, 9, 14.86):
        plant(center, "Canopy", x, 12.9, 1.56)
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
    return [lot, rear, wing, bounds(wall, -17.36, 31.31, 4.62, 12.95), bounds(center, -32.9, 20.15, 7.16, 16.42),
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
    for x in (-1.54, -.52):
        court.box(x, 6.96, .1, .1, 0, 10.48, "877b61")
        plant(court, "Palm", x, 6.96, 1.91)
    for x in (-10.3, -5.51, 4.78, 10.46, 16.45):
        plant(court, "Canopy", x, 7.81, 1.06)
    hatching(court, -.34, -.73, 5.75, 3.37)
    access = view(world, nodes, 82, 236)
    wing = school_wing(access, .12, 15.04, 28.42, 4.13, 4, "acac9f")
    railing(access, -7.26, 24.64, 5.36, "318279")
    gate = view(world, nodes, 83, 219)
    railing(gate, -13.44, -2.14, 5.91, "47817c")
    railing(gate, 3.31, 24.45, 5.91, "398077")
    gate.box(2.66, 7.04, .16, .16, 0, 2.5, "777469", True)
    gate.box(4.19, 16.3, 4.72, 18.28, 3.3, 3.47, "706c61")
    garden(gate, .08, 11.96, 4.86, 12.53, "90914f")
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
            bounds(gate, -14.1, 25, 4.85, 26.14), bounds(park, -24, 22, 5.64, 15.82)]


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
    for x in (-2.26, 1.32):
        depot.box(x, 7.34, 3.22, 1.68, .42, 1.19, "d6aa4b", True)
        depot.box(x - .42, 7.41, 1.66, 1.56, 1.17, 1.76, "c99d48", True)
        depot.wall(x - .88, x + .23, 6.531, 1.21, 1.65, "514936")
        for dx in (-.84, -.29, .21):
            depot.wall(x + dx, x + dx + .068, 6.52, 1.2, 1.69, "e6b947")
        depot.box(x - .41, 7.36, 1.67, 1.64, 1.73, 1.84, "d79b3b", detail=True)
        for dx in (-1.03, 1.03):
            disc(depot, x + dx, 6.47, .48, .47, "463e30")
            disc(depot, x + dx, 6.44, .48, .24, "c69c46")
    depot.box(3.45, 7.35, .91, 1.8, .18, .96, "aa793b", True)
    rod(depot, 1.84, 1.12, 3.6, .48, 6.41, .13, "857656")
    rod(depot, 1.46, 1.29, 3.12, .44, 6.34, .1, "e4b451")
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


def parking(world, nodes):
    site = view(world, nodes, 240, 313)
    lot = plot(site, -12.31, 10.83, 3.64, 19.78, "ada69a")
    for depth in (4.21, 18.77):
        for i in range(-5, 6):
            x = .98 + i * 2.21
            site.box(x, depth, .32, .42, 0, 1.39, "a18f79", True)
            site.box(x, depth, .36, .44, 1.36, 1.47, "b6a793")
            site.wall(x - .096, x + .096, depth - .23, .24, 1.02, "b8614a", detail=True)
            for h in (.42, .78, 1.14):
                site.wall(x - .083, x + .083, depth - .24, h, h + .11, "7f9b7c", detail=True)
            if i == 5:
                continue
            site.wall(x, x + 2.21, depth, .03, .35, "746954", solid=True)
            site.wall(x, x + 2.21, depth - .04, .34, .43, "a29a86")
            for k in range(10):
                u = x + .1 + k * .2
                y = .85 + .22 * sin(k * pi / 9)
                site.wall(u, u + .044, depth, .4, y, "948e81", detail=True)
                if k < 9:
                    rod(site, u, y, u + .2, .85 + .22 * sin((k + 1) * pi / 9), depth, .045, "99958c")
                site.wall(u, u + .148, depth - .027, .14, .27, "a75949" if k % 2 else "829275", detail=True)
            for s in (-1, 1):
                rod(site, x + 1.02, .44, x + 1.02 + .26 * s, .72, depth - .046, .037, "716c64")
                rod(site, x + 1.02, .95, x + 1.02 + .26 * s, .72, depth - .046, .037, "716c64")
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
    return [lot, bounds(roof, -5.63, 5.63, -.56, 4.56)]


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
    back = road.turn(-.25, 37.3, 1 + .024j)
    for j in range(10):
        x = -14.61 + 5.37 * j
        house = back.turn(x, .14 * (j % 2))
        house.box(0, 2.79, 5.36, 5.58, 0, 8.92, ("e2dccc", "c8b6a4", "dfcfba")[j % 3], True)
        for level in range(3):
            y = level * 2.95
            glazing(house, -1.99, 2.06, -.048, y + .44, y + 2.42, 3, "4b4b44", "7c745f")
            house.box(.03, -.48, 4.78, .96, y + .05, y + .25, "e0dfd3")
            if level:
                house.wall(-2.36, 2.42, -.901, y + .19, y + .94, "cdc7b1")
                house.wall(-2.36, 2.42, -.939, y + .95, y + 1.04, "7e6352")
        for side in (-1, 1):
            house.face([(side * 2.73, -.24, 8.84), (0, -.24, 10.71), (0, 5.63, 10.71),
                        (side * 2.73, 5.63, 8.84)], "b3644b")
            rod(house, side * 2.74, 8.84, 0, 10.71, -.27, .28, "a04f3c")
        house.face([(-2.66, 0, 8.89), (0, 0, 10.66), (2.66, 0, 8.89)], "ded4c3")
        disc(house, 0, -.017, 9.67, .34, "624935", 8)
    garden(road, 1, 15.79, 39, 18.27, "627552")
    leaves = Random(81)
    for x in (-17.31, -9.52, -1.62, 7, 15.52):
        tree = road.turn(x, 8.72)
        tree.box(0, 0, .31, .32, 0, 6.1, "544535", True)
        for side in (-1, 1):
            rod(tree, 0, 3.34, 1.76 * side, 5.41, .12, .19, "56463a")
            crown(tree, leaves, 1.78 * side, -.12, 6.59, 2.24, 1.51)
        crown(tree, leaves, .14, .13, 7.41, 2.83, 1.66)
        plant(road, "Hedge", x + .78, 6.49, .86)
    for i in range(24):
        plant(road, "Hedge", i * 1.51 - 16.51, 13.81, 1.32 + .29 * sin(i))
    world.slab(road.point(-16.87, 6.44), road.point(19.43, 6.44), .1, .041, "e0dbce")
    for x in (-5.13, 1.78):
        road.box(x, 5.34, .61, .42, .01, .068, "615e57", detail=True)
        for j in range(6):
            road.wall(x + j * .09 - .26, x + j * .09 - .23, 5.113, .024, .085, "282925", detail=True)
    return [grounds, annex, bounds(road, -18.76, 20.49, 5.19, 25.28), bounds(back, -17.41, 36.78, -1.04, 5.94)]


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
            park_boundary(world, nodes, 185, 123, -21.47, 18),
            *fire_hall(world, nodes),
            *painted_grounds(world, nodes, roads),
            *campus_gates(world, nodes),
            *school_fronts(world, nodes),
            *pitaya(world, nodes),
            *farmyards(world, nodes),
            *rural_homes(world, nodes),
            *construction(world, nodes),
            *pool(world, nodes),
            *dali_store(world, nodes),
            *xinglong_yard(world, nodes),
            *xiaping_site(world, nodes),
            *jiazheng(world, nodes),
            *parking(world, nodes),
            *dongxiang(world, nodes),
            dinglin_parking(world, nodes),
            dazhi_driveway(world, nodes),
            jishan_yard(world, nodes),
            *fangping_forecourt(world, nodes),
            *xiaping_banks(world, nodes),
            *yuying_bridge(world, nodes),
            *pedestrian_crossings(world, nodes),
            dali_court(world, nodes),
            *riverside_edges(world, nodes)]
