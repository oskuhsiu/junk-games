import csv
import math
from itertools import groupby
from pathlib import Path

from zhushan_landmarks import Frame
from zhushan_yards import bounds, garden, hatchback, plant, planter, scooter, suspended_line, utility_pole, view


def jishan_station(f):
    roof = f.turn(13.76, 14.12)
    roof.box(0, 0, 17.8, 16.72, 5.41, 6.23, "dfdfd9")
    for side in (1, 1j):
        edge = roof.turn(0, 0, side)
        span, depth = (8.9, 8.36) if side == 1 else (8.36, 8.9)
        for y, color in ((5.43, "315688"), (5.76, "ad4044")):
            edge.wall(-span, span, -depth-.018, y, y+.154, color)
        for x in (-6, 0, 6):
            edge.box(x, -depth+1.75, 2.18, .26, 5.31, 5.42, "f6e9cd", detail=True)
    for x in (8.7, 16.02):
        for z in (8.32, 17.78):
            pump = f.turn(x, z)
            pump.box(0, 0, 1.66, 4.81, .02, .19, "365388", True)
            pump.box(0, 0, .94, .96, .18, 5.43, "ece6dd", True)
            pump.box(0, 0, .99, .99, .19, 1.15, "48484c", detail=True)
            pump.box(0, 0, 1.01, 1.01, 1.15, 1.23, "b24a48", detail=True)
            for sign in (-1, 1):
                face = pump.turn(0, sign*1.39, 1j)
                face.box(0, 0, 1.14, .61, .18, 1.79, "aca9a0")
                for a, b, tone in ((.24, .8, "3c6383"), (.83, 1.13, "cfc8bc"), (1.19, 1.64, "282d32")):
                    face.wall(-.49, .49, -.32, a, b, tone, detail=True)
                for i in range(3):
                    u = -.44+i*.32
                    face.wall(u, u+.21, -.334, .94, 1.09, "bdd3bf", detail=True)
                    face.wall(u, u+.2, -.337, 1.23, 1.43, "98aaa0", detail=True)
                for a in (-.58, .58):
                    for k in range(6):
                        x1, x2 = (a-.44*math.sin(j*math.pi/6) for j in (k, k+1))
                        y1, y2 = 1.65-.23*k, 1.42-.23*k
                        face.face([(x1, -.21, y1), (x1+.045, -.21, y1),
                                   (x2+.045, -.21, y2), (x2, -.21, y2)], "343334", True)
    office = f.turn(21.61, 13.2, 1j)
    office.box(0, 0, 14.28, 3.44, .02, 3.57, "d8d5c7", True)
    for i in range(8):
        x = -6.88+i*1.73
        office.wall(x, x+1.67, -1.74, .78, 2.69, "384043")
    office.wall(-7.1, 7.1, -1.75, 2.78, 3.03, "2f5583")
    hatchback(f.turn(11.61, 12.16, -1), "b6b9ae")
    hatchback(f.turn(6.06, 16.52, -1), "34373a")
    for x in (5.28, 13.51):
        f.face([(x-.13, 9, .028), (x+.13, 9, .028), (x+.13, 6.83, .028),
                (x-.13, 6.83, .028)], "eee9d7", True)
        f.face([(x-.62, 7.06, .028), (x+.62, 7.06, .028), (x, 5.84, .028)], "eee9d7", True)
    f.box(-4.24, 14.1, .1, 15.8, 0, 1.95, "bdcdb6", True)
    f.box(-9.55, 6.24, 10.7, .12, 0, 1.95, "bbceb9", True)
    for i in range(46):
        z = 6.28+i*.34
        f.face([(-4.17, z, .05), (-4.17, z+.042, .05), (-4.17, z+.042, 1.91),
                (-4.17, z, 1.91)], "7f998c", True)
    for i in range(6):
        x = -2.34+i*.84
        f.face([(x, 5.12, .021), (x+.33, 5.12, .021), (x+.33, 7.34, .021),
                (x, 7.34, .021)], "ded9c9", True)
    utility_pole(f, 4.22, 5.48, 7.49, False)
    f.box(1.08, 5.48, 6.42, .12, 6.11, 6.22, "8f9291", detail=True)
    f.box(-1.57, 5.48, 1.82, .37, 5.73, 6.35, "303737")
    for i, tint in enumerate(("873937", "bc8746", "52bc86")):
        f.wall(-2.28+i*.55, -1.94+i*.55, 5.27, 5.89, 6.22, tint)
    return bounds(f, 4.37, 24.02, 5.21, 27.56)


def east_zhushan(world, nodes):
    f = view(world, nodes, 22, 45)
    utility_pole(f, 3.18, 4.64, 7.86, False)
    f.box(3.16, 4.37, .39, .15, .82, 2.82, "ceb56a", detail=True)
    for j in range(4):
        f.wall(3.05, 3.27, 4.27, 1.19+j*.38, 1.46+j*.38, "b05543", detail=True)
    for i in range(4):
        f.box(3.18, 4.64, .35, .31, 3.79+i*.63, 3.89+i*.63, "696c65", detail=True)
    for x, z in ((3.37, 11.67), (4.05, 11.89), (4.71, 11.83)):
        plant(f, "Brush", x, z, 1.04)
        for j in range(8):
            a = j*math.tau/8
            u = x+.46*math.cos(a)
            h = 1.35+.43*math.sin(a)
            f.face([(u, z-.11, h), (u+.14, z-.13, h+.07), (u+.04, z-.22, h+.21)],
                   "c55275" if j%2 else "ae394f", True)
    for j in range(6):
        planter(f, -4.19, 14.27+j*.72, .43+j*.035)
    shrine = view(world, nodes, 22, 315)
    for x, z in ((-.99, 7.49), (-.96, 9.12), (3.72, 9.66), (3.78, 11.13)):
        scooter(shrine.turn(x, z, complex(-1, .12)), "474448")
    for x in (-.89, 1.87):
        shrine.box(x, 5.91, .93, .09, .01, .077, "727574", detail=True)
        for u in (x-.46, x+.46):
            shrine.box(u, 5.91, .044, .076, .07, .74, "858384", detail=True)
        shrine.box(x, 5.91, .96, .062, .75, .795, "bbb8a8", detail=True)
    wing = view(world, nodes, 22, 135)
    wing.face([(-2.88, 9.7, 4.21), (3.8, 9.7, 4.21), (3.8, 12.7, 4.72),
               (-2.88, 12.7, 4.72)], "c28f71")
    wing.wall(-2.88, 3.8, 9.7, 4.07, 4.21, "a06756")
    for j in range(24):
        x = -2.84+j*.274
        wing.face([(x, 9.7, 4.23), (x+.044, 9.7, 4.23), (x+.044, 12.7, 4.74), (x, 12.7, 4.74)],
                  "d6af8d", True)
    for x in (-2.78, 3.65):
        wing.box(x, 9.77, .13, .15, .01, 4.23, "7e7366", True)
        wing.box(x, 12.55, .14, .15, .01, 4.73, "7e7366", True)
    f = view(world, nodes, 23, 46)
    for z in (5.04, 6.55, 8.13):
        planter(f, -4.28, z, .52)
    for j in range(4):
        x = 3.91
        z = 14.32+j*3.51
        planter(f, x, z, .48)
    f = view(world, nodes, 18, 319)
    for j in range(13):
        plant(f, "Hedge", -5.67, 10.26+j*1.22, .91)
    f.box(-5.73, 17.29, .64, 16.09, 0, .55, "82796b", True)
    for j in range(4):
        x = -5.92+j*.83
        f.box(x, 4.22, .036, .045, .06, .91, "8a8c87", detail=True)
        f.box(x-.37, 4.22, .78, .046, .87, .92, "9a988a", detail=True)
    return [bounds(f, -6.91, -3.14, 3.96, 32.47), bounds(wing, -3, 3.68, 8.31, 14.52)]


def overhead(world, nodes):
    areas = []
    with Path(__file__).with_name("zhushan_overhead.tsv").open() as file:
        records = csv.DictReader(file, delimiter="\t")
        for (n, h), rows in groupby(records, key=lambda r: (int(r["node"]), int(r["heading"]))):
            f = view(world, nodes, n, h)
            poles = []
            for row in rows:
                x, z = float(row["right_m"]), float(row["forward_m"])
                y = 7.64+.68*math.sin(x+z*.147)
                utility_pole(f, x, z, y, stripes=abs(x) < 4.7)
                areas.append(bounds(f, x-.114, x+.114, z-.12, z+.12))
                poles.append((x, z, y-.21))
            for (a, b, c), (x, z, y) in zip(poles, poles[1:]):
                span = math.hypot(x-a, z-b)
                for i in (-1, 0, 1):
                    dx = i*.48
                    suspended_line(f, (a+dx, b, c), (x+dx, z, y), span*(.033+i*.004), .031)
            a, b, c = poles[0]
            f.box(a, b-.195, .32, .28, c-2.13, c-1.62, "777573", detail=True)
            for j in range(4):
                y = c-2+j*.094
                f.wall(a-.12, a+.12, b-.342, y, y+.032, "494749", detail=True)
    return areas


def corner_mirror(f, x, z):
    f.box(x, z, .088, .084, .02, 2.32, "79736a", True)
    for i in range(12):
        a, b = i*math.pi/6, (i+1)*math.pi/6
        p, q = [(x + .47*math.cos(t), z, 2.59 + .47*math.sin(t)) for t in (a, b)]
        face = [(x + .412*math.cos(t), z-.038, 2.59 + .412*math.sin(t)) for t in (a, b)]
        f.face([p, q, *reversed(face)], "ca6338", True)
        f.face([*face, (x, z-.104, 2.59)], "a8b7bc" if i < 6 else "696966", True)


def freight_truck(f):
    f.box(0, 0, 2.23, 7.8, .38, 1.06, "343438", True, True)
    f.box(0, 2.89, 2.06, 1.93, 1.05, 2.92, "e6e4df", True, True)
    f.wall(-.91, .91, 3.87, 1.81, 2.76, "454d55", detail=True)
    f.box(0, -.98, 2.17, 5.68, 1.02, 3.19, "572d35", True, True)
    f.box(0, -.98, 2.23, 5.71, 3.15, 3.44, "b73335", detail=True)
    f.wall(-1.05, 1.05, -3.834, 1.14, 3.12, "353844", detail=True)
    for side in (-1, 1):
        flank = f.turn(side*1.1, -.98, -side*1j)
        flank.wall(-2.86, 2.86, -.006, 1.07, 1.28, "b63837", detail=True)
        for i in range(7):
            x = -2.84+i*.934
            flank.wall(x, x+.072, -.021, 1.13, 3.23, "ad3033", detail=True)
        for i in range(5):
            y = 1.37+i*.391
            flank.wall(-2.84, 2.84, -.036, y, y+.049, "c0443e", detail=True)
        f.box(side*.74, -3.92, .39, .106, .72, .89, "ac2823", detail=True)
        f.wall(side*.42, side*.56, -3.918, 1, 2.57, "bfa996", detail=True)
        f.face([(side*1.05, z, h) for z, h in ((2.32, 1.86), (3.64, 1.86),
                (3.64, 2.68), (2.32, 2.68))], "4b5664", True)
        for hub in (-2.59, -1.52, 2.72):
            for k in range(8):
                a, b = math.pi*k/4, math.pi*(k+1)/4
                p = [(side*1.13, hub+.46*math.cos(t), .46+.46*math.sin(t)) for t in (a, b)]
                f.face([*p, (side*1.13, hub, .46)], "1b1b1c", True)
                f.face([*p, (side*.84, p[1][1], p[1][2]), (side*.84, p[0][1], p[0][2])], "25252a", True)


def town_edges(world, nodes):
    f = view(world, nodes, 3, 330)
    apron = bounds(f, -8.6, 8.32, 6.83, 26.31)
    for i, (x, z, tone) in enumerate(((-3.41, 12.18, "a9a9a9"), (-.98, 13.14, "e5dfd0"), (1.94, 16.32, "343a3e"))):
        hatchback(f.turn(x, z, -1), tone, i == 1)
        plant(f, "Canopy", x-.53, z+3.21, 1.02+.22*i)
    f = view(world, nodes, 29, 150)
    corner_mirror(f, -4.1, 6.34)
    retail = bounds(f, 4.71, 9.43, 5.29, 25.56)
    for z in (6.41, 7.76, 12.21, 16.58, 18.19, 21.63):
        f.wall(4.37, 7.03, z, .026, .045, "dedfd3", detail=True)
        f.box(5.76, z, 2.79, .065, .021, .04, "dedfd3", detail=True)
    for side in (-1, 1):
        f.box(5.08+side*.95, 5.81, .052, .057, .06, 1.12, "d6a848", detail=True)
        f.box(5.08, 5.81, 1.94, .061, .65+side*.22, .75+side*.22, "dbb654", detail=True)
    f = view(world, nodes, 93, 195)
    corner_mirror(f, -3.78, 4.57)
    f = view(world, nodes, 150, 293)
    for j in range(11):
        x = -9.1+j*2.05
        z = 10.02+.076*j
        f.box(x, z, 2, .13, .03, 1.93, "818581" if j%3 else "7d807d", True)
        f.box(x-.94, z, .074, .213, .07, 2.12, "685f55", detail=True)
        for k in range(7):
            u = x-.81+k*.28
            f.wall(u, u+.032, z-.079, .07, 1.93, "676961", detail=True)
    f = view(world, nodes, 63, 175)
    f.face([(-3.02, 20.93, 3.84), (8.17, 20.42, 3.84), (8.17, 17.85, 3.31),
            (-3.02, 18.26, 3.31)], "457e6d")
    f.face([(-3.02, 18.26, 3.31), (8.17, 17.85, 3.31), (8.17, 17.85, 3.57),
            (-3.02, 18.26, 3.57)], "ca9538")
    for j in range(4):
        x = -2.79+j*3.57
        f.box(x, 18.46-.127*j, .101, .1, .04, 3.47, "71675a", True)
    for x in (-1.91, 4.08):
        f.box(x, 19.4, 1.3, .73, .03, .75, "534943", detail=True)
        f.wall(x-.61, x+.61, 19.02, .19, .68, "7c786b", detail=True)
    f = view(world, nodes, 245, 134)
    stand = f.turn(3.62, 10.21)
    stand.box(0, 0, .046, .046, .09, 2.65, "595451", detail=True)
    for i in range(10):
        a, b = [(.84*math.cos(j*math.tau/10), .84*math.sin(j*math.tau/10), 2.26) for j in (i, i+1)]
        stand.face([a, b, (0, 0, 2.73)], "5e73a6" if i%2 else "d9c7ab", True)
    stand.box(0, 0, .94, 1.62, .06, .88, "827255", detail=True)
    stand.box(0, 0, .98, 1.69, .88, .953, "b1a999", detail=True)
    f = view(world, nodes, 257, 251)
    freight_truck(f.turn(6.51, 11.52))
    return [apron, retail, bounds(f, 5.32, 7.73, 7.55, 15.53)]


def market_gardens(world, nodes):
    f = view(world, nodes, 258, 151)
    for j in range(14):
        plant(f, "Brush", -13+j*.97, 18.47+4*math.sin(j), 1.08)
        plant(f, "Bamboo", -15.66+j*.52, 22.43+j*1.22, 1.34)
        plant(f, "Weeds", 3.36+j*.68, 14.57+3*math.sin(2*j), 1.08)
    yard = f.turn(17.5, 49.7)
    yard.box(0, 0, 31.8, 5.91, .02, 10.12, "bcbfb2", True)
    for level in (1, 2):
        floor = 3.37*level
        yard.wall(-15.7, 15.7, -3.01, floor+.44, floor+2.83, "474e51")
        yard.box(0, -3.87, 32.22, 1.99, floor, floor+.23, "c0beae")
        yard.wall(-16, 16, -4.77, floor+.23, floor+1, "cdcdbd", detail=True)
        for j in range(13):
            x = -15.64+j*2.6
            yard.wall(x, x+.19, -3.06, floor+.27, floor+3.38, "a8aaa0", detail=True)
            if j%2 == 0:
                yard.box(x, -4.62, .29, .29, floor+.23, floor+3.42, "b4b4a9", detail=True)
    yard.box(0, -.95, 32.92, 8.24, 10.08, 10.24, "656e6c")
    yard.box(0, -5.57, 33, 5.45, 2.98, 3.23, "79969b")
    yard.wall(-16.5, 16.5, -8.31, 2.73, 3.24, "869c64")
    for i in range(7):
        yard.box(-15.8+i*5.23, -7.91, .18, .18, .03, 3.12, "827b69", True)
    for x in (-11.53, -8.83, -5.54, 1.78, 4.76, 9.57, 12.33):
        plant(yard, "Brush", x, -9.44, 1.37)
    f = view(world, nodes, 239, 133)
    f.face([(-3.18, 4.53, 3.69), (10.6, 4.84, 3.41), (10.6, 8.88, 4.69), (-3.18, 8.42, 4.37)], "35765c")
    f.face([(-3.18, 4.53, 3.69), (10.6, 4.84, 3.41), (10.6, 4.84, 3.24), (-3.18, 4.53, 3.51)],
           "39528e", True)
    for x in (-2.02, .39, 4, 7.63, 10.31):
        f.box(x, 7.77, .092, .09, .01, 4.24, "858381", detail=True)
        f.face([(x, 7.82, 4.31), (x+.08, 7.82, 4.31), (x+.08, 4.7, 3.54), (x, 4.7, 3.54)], "4d6d6e", True)
    for j, tone in enumerate(("c0623d", "416796", "daac43", "478263", "8d3f35")):
        x = -5.9+j*.54
        f.face([(x, 6.47, 2.43), (x+.54, 6.47, 2.43), (x+.54, 7.99, 3.16), (x, 7.99, 3.16)], tone, True)
    return [bounds(yard, -16, 16, -8.49, 3.2), bounds(f, -5.92, 10.69, 4.5, 8.62)]


def inner_corridors(world, nodes):
    areas = east_zhushan(world, nodes)
    areas.append(jishan_station(view(world, nodes, 5, 329)))
    f = view(world, nodes, 84, 282)
    areas.append(bounds(f, -26.1, 16.34, 6.42, 24.27))
    f = view(world, nodes, 212, 247)
    areas.append(bounds(f, -13, 15, 4.7, 26.3))
    garden(f, .8, 16.7, 23, 14.6, "a49989")
    for j in range(8):
        x = j*3.21-10.6
        plant(f, "Brush", x, 27.67, 1.41+.25*math.sin(j))
    f = view(world, nodes, 242, 58)
    for j in range(11):
        x = -19.47+j*2.89
        z = 19.73-x*.46
        f.box(x, z, .19, .193, .05, 1.38, "8b806f", detail=True)
        for y in (.31, 1.31):
            f.face([(x, z, y), (x, z, y+.08), (x+2.92, z-1.34, y+.08), (x+2.92, z-1.34, y)],
                   "858984", True)
        plant(f, "Brush", x+.42, z+2, 1.13+.34*math.cos(j))
    f = view(world, nodes, 246, 135)
    for x, z in ((-6, 13), (-6, 17), (-6, 25), (-6, 29), (6, 21), (6, 25), (6, 29)):
        plant(f, "Hedge", x, z, 1.48)
        plant(f, "Canopy", x*1.4, z, 1.25)
    for node, heading, left, right, near, far in (
            (11, 120, 4.25, 7.11, 7.85, 24.34), (79, 216, -2.31, 2.93, 4.5, 13.6),
            (134, 69, -2.3, 5.2, 4.4, 11.79), (184, 307, 3.77, 6.52, 8.16, 26.13),
            (228, 314, -9.54, 8.81, 4.21, 12.7)):
        areas.append(bounds(view(world, nodes, node, heading), left, right, near, far))
    areas.extend(market_gardens(world, nodes))
    areas.extend(town_edges(world, nodes))
    return areas


def yanhe_wall(world):
    f = Frame(world, 652.35-589.636j, .25882-.96593j)
    line = [(1.45, -2.63), (1.45, 4.01), (3.82, 21.31), (5.25, 27.91)]
    areas = []
    for (x, z), (u, v) in zip(line, line[1:]):
        axis = complex(v-z, u-x)
        width = abs(axis)
        wall = f.turn(x, z, -axis*1j/width)
        wall.box(width/2, -.016, width, .36, .01, 1.91, "777269", True)
        wall.box(width/2, .008, width, .43, 1.91, 2.04, "9a9385")
        wall.box(width/2, -.118, width, .17, 2.03, 6.86, "d8d3be")
        wall.box(width/2, -.138, width, .44, 6.85, 7.02, "968d7b")
        wall.wall(0, width, .17, .07, .22, "555348", detail=True)
        bays = round(width/2.43)
        for j in range(bays):
            a, b = width*j/bays, width*(j+1)/bays
            wall.wall(a, a+.025, .175, .2, 1.9, "544f42", detail=True)
            bottom = (.88, 1.67, 1.46, .98)[j%4]
            wall.face([(a+.21, .175, 1.91), (a+.65, .175, 1.91),
                       (a+.72, .175, bottom+.04), (a+.31, .175, bottom)], "6d695e", True)
            for k in range(9):
                mark = a+(b-a)*k/9
                wall.face([(mark, -.021, 2.07), (mark, -.021, 6.85),
                           (mark+.055, .023, 6.85), (mark+.055, .023, 2.07)], "b0aa98", True)
        areas.append(bounds(wall, 0, width, -.29, .23))
    return areas


def market_flank(world, a, b, height):
    width = abs(b-a)
    f = Frame(world, a, (a-b)*1j)
    f.wall(0, width, -.024, .01, .57, "968f7d", detail=True)
    for y in (4.5, 7.68):
        for j in range(6):
            x = 1.21 + j*2.75
            f.wall(x-.47, x+.47, -.042, y-.42, y+.45, "515857")
            f.box(x, -.07, 1.09, .18, y-.53, y-.42, "bab3a2", detail=True)
            for i in range(-2, 3):
                u = x+i*.165
                f.wall(u-.02, u+.02, -.083, y-.42, y+.45, "a09c90", detail=True)
            f.wall(x-.47, x+.47, -.09, y, y+.046, "aeab9a", detail=True)
    for x in (1.92, 5.76, 9.47, 13.11, 16.65):
        f.box(x, .24, .102, .104, height, height+1.29, "655b4e", detail=True)
    f.face([(1.5, -.29, height+1.27), (17.11, -.29, height+1.27),
            (17.11, 6.04, height+1.96), (1.5, 6.04, height+1.96)], "747975")
    f.wall(1.5, 17.11, -.29, height+1.08, height+1.27, "887f70")


def lane_details(world):
    areas = yanhe_wall(world)
    f = Frame(world, 145.829-109.847j, .682-.73135j)
    for z in (5.76, 22.77):
        utility_pole(f, -2.69, z, 7.84)
    areas.append(bounds(f, -2.84, -2.53, 5.64, 22.89))
    areas.append(bounds(f, 3.76, 4.75, -.54, 23.08))
    for i in (-1, 0, 1):
        x = -2.69+.48*i
        suspended_line(f, (x, 5.76, 7.64), (x, 22.77, 7.64), .34+.04*i, .034)
    f = Frame(world, -14.333+93.92j, .52992+.84805j)
    areas.append(bounds(f, -20.3, -.95, -6.64, 10.36))
    for j in range(5):
        z = -4.8 + j*3.22
        world.slab(f.point(-18.23, z), f.point(-1.42, z), .025, .024, "837f74", detail=True)
    for x, z in ((-1.05, 7.8), (-1.13, 20.32), (-1.6, 31.2)):
        utility_pole(f, x, z, 7.42)
        f.box(x, z, .23, .25, 4.83, 5.73, "5e5a53", detail=True)
    for j in range(5):
        y = 5.11+j*.115
        p = (-1.05+.047*j, 7.8, y)
        q = (-1.13+.047*j, 20.32, y)
        suspended_line(f, p, q, .32+.03*j, .049)
        suspended_line(f, q, (-1.6+.047*j, 31.2, y), .38+.015*j, .045)
        suspended_line(f, p, (6.18, 4.71, y+.37), .43+.02*j, .041)
        suspended_line(f, q, (6.15, 18.99, y+.68), .38+.04*j, .044)
    f = Frame(world, -362.14+169.665j, -.69466+.71934j)
    areas.append(bounds(f, 1.04, 16.4, 15.28, 32.02))
    plant(f, "Canopy", 5.16, 26.78, 1.54)
    for i in range(6):
        plant(f, "Brush", 6.1+.28*math.sin(i), 24.76+.76*i, .67)
    f = Frame(world, 606.323-458.713j, .90631-.42262j)
    for x, z in ((7.42, 4.68), (7.51, 24.08)):
        utility_pole(f, x, z, 7.96)
        areas.append(bounds(f, x-.12, x+.12, z-.11, z+.11))
    for k in (-.48, 0, .48):
        suspended_line(f, (7.42+k, 4.68, 7.74), (7.51+k, 24.08, 7.74), .56+.18*k, .038)
    f = Frame(world, -42.041+518.642j, -1+1j)
    utility_pole(f, -5.83, 9, 7.51)
    for j in range(6):
        z = 15.33+j*5.19
        world.slab(f.point(4.92, z), f.point(7.54, z), .11, .041, "dedbcf", detail=True)
    f = Frame(world, -860.28+164.17j, -.80902-.58779j)
    areas.append(bounds(f, -9.8, 6.38, 2.36, 31.47))
    f.box(-9.36, 7.28, .25, 4.18, .03, 3.96, "909681", True)
    f.face([(-9.49, 5.15, 4.15), (-9.49, 9.38, 4.15),
            (-6.71, 9.38, 3.46), (-6.71, 5.15, 3.46)], "747c6b")
    for z in (5.34, 9.16):
        f.box(-6.95, z, .11, .12, .02, 3.55, "787965", True)
    return areas


def blue_rail(world, a, b):
    frame = Frame(world, a, (b-a)*-1j)
    width = abs(b-a)
    frame.box(width/2, 0, width, .32, 0, .41, "b2aba1", True)
    frame.box(width/2, 0, width, .14, 1.03, 1.17, "466499", True)
    count = max(1, round(width/4.7))
    for j in range(count):
        for i in range(9):
            u = i*math.pi/9
            v = (i+1)*math.pi/9
            x, end = (j+i/9)*width/count, (j+(i+1)/9)*width/count
            low, high = 1.2+.43*math.sin(u), 1.2+.43*math.sin(v)
            for z in (-.072, .072):
                frame.face([(x, z, low-.066), (end, z, high-.066), (end, z, high+.066), (x, z, low+.066)], "376798")
            frame.face([(x, -.072, low+.066), (end, -.072, high+.066),
                        (end, .072, high+.066), (x, .072, low+.066)], "5288b2")
            if i%2 == 0:
                frame.box(x, 0, .086, .084, .42, low-.04, "577399", detail=True)
        frame.box(j*width/count, 0, .17, .18, .38, 1.32, "42688a")
    frame.box(width, 0, .17, .18, .38, 1.32, "42688a")
