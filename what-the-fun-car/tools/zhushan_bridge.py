from math import ceil, cos, pi, sin
from random import Random

from shapely.geometry import Polygon

from zhushan_landmarks import Frame, plot
from zhushan_neighborhoods import disc, railing
from zhushan_yards import bounds, garden, hatchback, plant, planter


def bow_ornament(f, center, radius):
    for band in range(3):
        span = radius - band * .33
        height = .84 - band * .168
        points = [(center - span * cos(i * pi / 12), 1 + height * sin(i * pi / 12)) for i in range(13)]
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            f.face([(x1, -.051, y1 - .051), (x2, -.051, y2 - .051),
                    (x2, -.051, y2 + .051), (x1, -.051, y1 + .051)], "cb843b")
            f.face([(x1, .051, y1 - .051), (x2, .051, y2 - .051),
                    (x2, .051, y2 + .051), (x1, .051, y1 + .051)], "cb843b")
            f.face([(x1, -.051, y1 + .051), (x2, -.051, y2 + .051),
                    (x2, .051, y2 + .051), (x1, .051, y1 + .051)], "efb85e", True)
    disc(f, center, 0, 1.76, .438, "c56d33", 18)
    for side in (-1, 1):
        disc(f, center, side * .069, 1.76, .428, "dc8039", 16)
        disc(f, center, side * .083, 1.76, .338, "b98592", 16)
        disc(f, center, side * .099, 1.83, .143, "f2cc83", 8)
        f.wall(center - .163, center + .163, side * .097, 1.57, 1.68, "fae2a4", detail=True)


def zhaode_rail(deck, side, length):
    span = length - (2.67 if side == 1 else .41)
    f = deck.turn(4.12 * side, .32, -1j)
    world = f.world
    world.slab(deck.point(side * 3.51, 0), deck.point(side * 3.51, span + .32), 1.02, .014, "acaaa0")
    world.slab(deck.point(side * 3.09, .04), deck.point(side * 3.09, length - .12), .102, .032, "cc4d3a",
               kind="paint")
    f.box(span / 2, 0, span + .42, .41, .01, .38, "c99148", True)
    f.box(span / 2, 0, span + .42, .43, .38, .445, "e3b363")
    for y in (.645, 1.01):
        f.wall(0, span, 0, y - .065, y + .065, "b57139", True)
        for j in range(6):
            a, b = j * pi / 3, (j + 1) * pi / 3
            f.face([(x, .077 * cos(u), y + .077 * sin(u)) for x, u in [(0, a), (0, b), (span, b), (span, a)]],
                   ("dfa04e", "edb964", "dea04a", "ba7435", "b37134", "d28c40")[j])
    for i in range(13):
        x = i * span / 12
        end = i in (0, 12)
        w = .34 if end else .141
        height = 1.25 if end else 1.07
        f.box(x, 0, w, w, .41, height, "d99e4a", True)
        f.box(x, 0, w + .086, w + .086, height, height + .077, "edb968")
        if i in (2, 6, 10):
            bow_ornament(f, x, span * .092)
        if i in (4, 8):
            sign = f.turn(x, 0)
            sign.box(0, 0, .47, .08, 1.06, 1.77, "c49792")
            sign.box(0, 0, .71, .12, 1.63, 2.12, "ebbc88")
            for u, h, r in [(-.29, 2.01, .231), (.26, 2.14, .241), (-.07, 2.34, .323)]:
                disc(sign, u, -.01, h, r, "f7d697")
            sign.wall(-.14, .16, -.076, 1.76, 2.09, "eed1a0", detail=True)
    for i in range(1, 36):
        z = i * span / 36
        world.slab(deck.point(side * 3.19, z), deck.point(side * 3.886, z), .023, .021, "76736b", detail=True)
    return bounds(f, -.27, span + .27, -.29, .29)


def dakeng_banks(f):
    rng = Random(417)
    areas = []
    for side in (-1, 1):
        bank = f.turn(4.43 * side, 18.12 - side * 2.4, side * 1j)
        area = Polygon([(p.real, p.imag) for p in (bank.point(-7.66, 0), bank.point(7.66, 0),
                                                  bank.point(20.99, 24.72), bank.point(5.67, 24.72))])
        for left, right, color, low, high in [(-7.66, -6.26, "a19d8c", .4, .21), (-6.26, -1.37, "a5a492", .21, .09),
                                               (-1.37, -.98, "8d8f80", .09, .058), (-.98, 1.02, "547670", .058, .058),
                                               (1.02, 1.46, "838574", .058, .09), (1.46, 6.26, "aaa897", .09, .21),
                                               (6.26, 7.66, "9c9989", .21, .4)]:
            bank.face([(left, 0, low), (right, 0, high), (right + 13.33, 24.72, high),
                       (left + 13.33, 24.72, low)], color)
        for i in range(19):
            x, z = rng.uniform(-.75, .84), rng.uniform(.1, 23.2)
            x += .54 * z
            bank.face([(x, z, .084), (x + .18, z + .42, .084), (x + .36, z + .93, .084)], "94aca3", True)
        for edge in (-1, 1):
            a = bank.point(edge * 7.42, 0)
            b = bank.point(edge * 7.42 + 13.33, 24.72)
            f.world.wall(a, b, 0, .94, "898276", solid=True)
            f.world.slab(a, b, .31, .94, "b6ae9b")
            for j in range(11):
                z = .66 + j * 2.19
                plant(bank, "Weeds", edge * rng.uniform(1.51, 6.24) + .54 * z, z, rng.uniform(.46, .95))
                if j % 3 == 1:
                    plant(bank, "Brush", edge * 5.42 + .54 * z, z, rng.uniform(.62, 1.34))
        for x, z, size in ((5.44, 23.44, 1.76), (8.09, 24.02, 1.57), (11.14, 24.72, 1.81),
                           (14.96, 25.19, 1.72), (16.37, 24.11, 2.19), (19.34, 23.26, 1.36)):
            plant(bank, "Brush", x, z, size)
        for x, z in ((7.67, 25.94), (15.83, 26.87), (20.9, 25.58)):
            plant(bank, "Canopy", x, z, 1.09 + .32 * cos(z))
        areas.append(area)
    return areas


def approach_garden(f, length):
    f.box(0, length / 2, 1.29, length, .015, .26, "ae9d85", True)
    f.box(0, length / 2, 1.36, length + .09, .26, .33, "e3d2b8")
    f.box(0, length / 2, 1.14, length - .09, .331, .358, "5e6744")
    rng = Random(round(length * 34))
    for j in range(ceil(length / .66)):
        z = .29 + .65 * j
        plant(f, "Hedge", .08 * cos(j), z, .71 + .12 * sin(j))
        for i in range(5):
            x = rng.uniform(-.46, .46)
            y = rng.uniform(.67, .92)
            u = z + rng.uniform(-.19, .19)
            f.face([(x, u, y), (x - .077, u - .048, y + .102), (x + .077, u + .034, y + .089)],
                   "efbd36", True)
            f.face([(x, u, y), (x - .039, u + .089, y + .118), (x + .032, u - .071, y + .073)],
                   "f4d557", True)


def zhaode(world, roads):
    bridge = next(r.line for r in roads if r.tags["osm_id"] == 258071770)
    a, b = (complex(*v) for v in bridge.coords)
    deck = Frame(world, a, b - a)
    areas = [zhaode_rail(deck, side, bridge.length) for side in (-1, 1)]
    areas.extend(dakeng_banks(deck))
    f = Frame(world, 201.204 - 168.702j, .69466 - .71934j)
    areas.append(plot(f, -24.9, -2.59, -9.64, 1.51, "a49f93"))
    areas.append(plot(f, -24.91, -11.43, 1.51, 7.04, "a49f93"))
    f.face([(-11.43, 1.51, .015), (-2.68, 1.51, .015), (-11.43, 7.04, .015)], "a49f93")
    for i in range(6):
        x = -21.36 + 2.62 * i
        world.slab(f.point(x, -9.49), f.point(x, -4.92), .102, .038, "e7e4cd", detail=True)
    for i in range(4):
        x = -22.42 + 2.61 * i
        world.slab(f.point(x, 1.86), f.point(x, 6.54), .102, .038, "e7e4cd", detail=True)
    for x, z, color in [(-18.51, 4.26, "d3d3ce"), (-13.74, -7.16, "737774"), (-19.96, -7.17, "bdc0bf")]:
        hatchback(f.turn(x, z, -1 if z > 0 else 1), color)
    for i in range(5):
        x = -26.8 + .22 * sin(i)
        plant(f, "Canopy", x, -7.71 + i * 4.54, 1.15 + .18 * cos(i))
        plant(f, "Brush", x + .24, -6.36 + i * 4.12, 1.38)
    for x, z in ((-7.41, 4.21), (-13.36, 8.21), (-18.77, 12.63)):
        plant(deck, "Canopy", x, z, 1.07 + .21 * cos(x))
        plant(deck, "Brush", x - .61, z + 1.51, 1.25)
    for x in (-26.3, -22.8, -17.82):
        plant(f, "Canopy", x, 9.47, 1.32)
    areas.append(plot(f, 4.54, 19.69, -5.42, 5.71, "bbb5a9"))
    areas.append(plot(f, 5.39, 19.64, 10.58, 13.34, "bcb3a4"))
    for i in range(10):
        x = 5.2 + i * 1.47
        world.slab(f.point(x, -5.27), f.point(x, 5.69), .032, .025, "888578", detail=True)
    for i in range(7):
        z = -4.37 + i * 1.56
        world.slab(f.point(4.59, z), f.point(19.58, z), .032, .025, "888578", detail=True)
    approach_garden(f.turn(5.51, -4.91), 7.73)
    approach_garden(f.turn(5.91, 11.63, 1j), 12.91)
    railing(f, 5.36, 19.23, 12.71, "9c957b", 1.17)
    for x, z in ((8.7, -2.84), (13.67, -3.49), (18.27, 2.84)):
        plant(f, "Canopy", x, z, .96)
        planter(f, x - .27, z + .54, .61)
    return areas


def pitched_sheets(f, width, depth, eave, rise, color, seams):
    ridge = depth * .5
    for x in (0, width):
        f.face([(x, 0, eave), (x, ridge, eave + rise), (x, depth, eave)], seams)
    f.box(width / 2, ridge, width + .71, .21, eave + rise - .04, eave + rise + .092, seams, detail=True)
    for edge in (-.32, depth + .32):
        f.face([(-.34, edge, eave), (width + .34, edge, eave),
                (width + .34, ridge, eave + rise), (-.34, ridge, eave + rise)], color)
        f.wall(-.34, width + .34, edge, eave - .136, eave + .014, seams)
        for x in (-.34, width + .34):
            f.face([(x, edge, eave), (x, ridge, eave + rise), (x, ridge, eave + rise - .117),
                    (x, edge, eave - .117)], seams)
        for j in range(ceil(width / .51)):
            x = j * .51
            f.face([(x, edge, eave + .016), (x + .044, edge, eave + .016),
                    (x + .044, ridge, eave + rise + .016), (x, ridge, eave + rise + .016)], seams, True)


def zhushan_sheds(world, blocks):
    tags, lot = next((tags, lot) for tags, lot, _ in blocks if tags["id"].startswith("1146ea47"))
    a, b, c, _ = (complex(*point) for point in lot.exterior.coords[:-1])
    tower = Frame(world, a, c - b)
    width, depth, high = abs(b - a), abs(c - b), tags["estimated_height_m"]
    tower.box(width / 2, depth / 2, width, depth, high, high + 1.52, "d6d6c6")
    pitched_sheets(tower, width, depth, high + 1.52, .81, "85938b", "a2a99e")
    gable = tower.turn(width + .035, 0, -1j)
    for j in range(27):
        x = j * depth / 27
        gable.wall(x, x + .049, 0, high + .03, high + 1.49, "a8ad9f", detail=True)
    tower.wall(.02, width, -.042, high + .16, high + .25, "8c9790")
    f = Frame(world, 145.829 - 109.847j, .682 - .73135j)
    left = f.turn(-3.16, -3.67, -1j)
    left.box(14.5, 0, 29, .26, 0, .49, "908979", True)
    for j in range(12):
        x = j * 2.62
        left.box(x, 0, .124, .137, .49, 1.65, "596f64", True)
    left.wall(0, 28.89, 0, 1.52, 1.62, "637b70")
    for j in range(119):
        x = .235 + j * .24
        left.wall(x, x + .032, 0, .49, 1.55, "60776d", detail=True)
    garden(left, 14.51, 1.49, 29.53, 2.67, "666e4d")
    for j in range(19):
        x = .13 + 1.56 * j
        plant(left, "Brush", x, 1.53, 1.04 + .31 * cos(j))
        if j % 4 == 2:
            plant(left, "Canopy", x, 2.61, .67 + .11 * cos(j))
    for x in (5.17, 7.31, 14.72, 15.44, 22.18):
        planter(left, x, -.39, .49)
    screen = f.turn(4.96, 23.09, 1j)
    screen.box(13.31, 0, 26.62, .102, .01, 1.96, "819485", True)
    screen.box(13.31, 0, 26.65, .151, 1.96, 2.04, "9ba796")
    for i in range(13):
        screen.wall(0, 26.6, -.076, i * .147 + .048, i * .147 + .077, "5f736b", detail=True)
    for i in range(11):
        screen.box(.024 + i * 2.65, 0, .107, .212, .01, 2.08, "a0ada0", True)
    for x, width, depth, height, tile in [(.73, 11.61, 8.46, 2.86, "66705c"), (12.43, 13.95, 7.92, 3.21, "727861")]:
        f = screen.turn(x, .97)
        f.box(width / 2, depth / 2, width, depth, .01, height, "817966", True)
        pitched_sheets(f, width, depth, height, 1.15, tile, "525947")
        for j in range(3):
            u = width * (j + .51) / 3
            f.wall(u - .74, u + .86, -.038, height - .71, height - .19, "41473d")
            f.wall(u, u + .068, -.063, height - .71, height - .19, "a19d8e", detail=True)
    return [bounds(left, -.18, 29.32, -.74, 3.53), bounds(screen, -.08, 26.76, -.13, 9.91)]


def jishan_setback(world):
    f = Frame(world, 606.323 - 458.713j, .90631 - .42262j)
    yard = plot(f, 7.44, 24.98, 1.41, 28.03, "a29d91")
    for i, (z, width, depth, height) in enumerate([(15.35, 11.54, 7.27, 3.19), (26.68, 10.87, 6.67, 3.42)]):
        shed = f.turn(16.71 + .48 * i, z, 1j)
        pitched_sheets(shed, width, depth, height, .86, "7e8577" if i else "767e7c", "a5a698")
        shed.box(width / 2, depth - .15, width, .23, 0, height, "747d76", True)
        for u in (.12, width - .14):
            shed.box(u, depth / 2, .16, depth, 0, height, "94998e", True)
        for j in range(1, 3):
            shed.box(width * j / 3, .23, .14, .16, .02, height, "818584", True)
        shed.wall(0, width, .024, height - .27, height, "686e67")
        for k in range(11):
            x = width * k / 11
            shed.wall(x, x + .067, depth - .29, .2, height, "677168", detail=True)
    for x, z, paint, direction in [(19.46, 9.68, "45494a", -1j), (12.93, 13.57, "979b9a", 1j),
                                    (11.96, 19.34, "414850", -1.23j + .16)]:
        hatchback(f.turn(x, z, direction), paint)
    garden(f, 9.06, 5.96, 2.39, 8.4, "788054")
    garden(f, 11.46, 25.41, 7.24, 4.88, "7b7d56")
    for x, z in [(9.58, 3.41), (9.44, 8.87), (9.73, 25.46), (13.33, 26.66)]:
        plant(f, "Canopy", x, z, 1.24 + .15 * cos(z))
    for i in range(8):
        plant(f, "Hedge", 8.51, 2.09 + i * 1.11, 1.12 + .24 * cos(i))
        plant(f, "Brush", 8.63 + .83 * i, 23.31 + .47 * sin(i), 1.33 + .39 * cos(i))
    for i in range(5):
        plant(f, "Weeds", 10.1, 4.21 + i * 1.26, .81 + .18 * sin(i))
    return yard


def dazhi_bamboo(world):
    f = Frame(world, -42.041 + 518.642j, -1 + 1j)
    screens = bounds(f, -15.54, -5.91, -4.67, 43.59)
    garden(f, -10.78, 19.39, 9.44, 48.10, "596741")
    rng = Random(606)
    for i in range(19):
        z = -4.32 + i * 2.53 + rng.uniform(-.33, .33)
        x = rng.uniform(-8.73, -7.46)
        plant(f, "Bamboo", x, z, rng.uniform(.9, 1.37))
        plant(f, "Brush", x + .33, z + .49, rng.uniform(1.13, 1.86))
        plant(f, "Weeds", x + .97, z - .51, rng.uniform(.59, 1.14))
        if i % 2 == 0:
            plant(f, "Canopy", x - 2.32, z + .63, rng.uniform(1.21, 1.7))
    yard = plot(f, 4.81, 16.61, 11.18, 39.62, "9e988d")
    garden(f, 13.24, 25.41, 6.29, 27.8, "627345")
    for i in range(8):
        z = 12.4 + i * 3.58
        plant(f, "Canopy", 12.11 + .84 * sin(i), z, 1.24 + .27 * cos(i))
        plant(f, "Brush", 10.67, z + .57, 1.14 + .36 * sin(i))
    for j in range(5):
        planter(f, 5.32 + .19 * sin(j), 11.49 + .68 * j, .51 + .14 * cos(j))
    for z in (13.84, 26.67, 34.78):
        plant(f, "Canopy", 7.81, z, 1.06)
        plant(f, "Hedge", 6.48, z - .34, .83)
    for z, paint in ((17.96, "aaa9a1"), (23.06, "e4e1d5")):
        hatchback(f.turn(6.29, z, -1), paint)
    return [screens, yard]


def river_sites(world, nodes, roads, paths, pavement, blocks):
    return [*zhaode(world, roads), *zhushan_sheds(world, blocks), jishan_setback(world), *dazhi_bamboo(world)]
