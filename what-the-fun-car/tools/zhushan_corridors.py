import csv
import math
from base64 import b64encode
from io import BytesIO
from itertools import groupby
from pathlib import Path
from random import Random

import shapely as geo
from PIL import Image, ImageDraw, ImageFont
from shapely.ops import substring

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


def traffic_cone(f, x, z):
    f.box(x, z, .33, .35, .011, .057, "4b4038", detail=True)
    for j in range(6):
        a, b = j*math.pi/3, (j+1)*math.pi/3
        for y, y2, color in ((.057, .31, "c95026"), (.31, .41, "ded6bd"), (.41, .59, "d25529")):
            f.face([(x+(.16-h*.22)*math.cos(t), z+(.16-h*.22)*math.sin(t), h)
                    for t, h in ((a, y), (a, y2), (b, y2), (b, y))], color, True)


def east_zhushan(world, nodes):
    f = view(world, nodes, 22, 45)
    utility_pole(f, 3.18, 4.64, 7.86, False)
    f.box(2.76, 4.30, .39, .15, .82, 2.82, "ceb56a", detail=True)
    for y in (1.28, 2.61):
        f.box(2.96, 4.4, .51, .053, y, y+.057, "74736a", detail=True)
        f.box(3.17, 4.47, .057, .22, y, y+.057, "74736a", detail=True)
    f.box(3.16, 4.38, .68, .23, .13, 1.01, "8a968f", detail=True)
    for x in (2.88, 3.18):
        f.wall(x, x+.27, 4.247, .18, .96, "adada1", detail=True)
        for k in range(4):
            y = .25+k*.052
            f.wall(x+.046, x+.223, 4.236, y, y+.016, "616961", detail=True)
    f.box(3.11, 4.59, .061, .064, .04, 3.79, "b4b0a2", detail=True)
    f.box(3.12, 4.33, .29, .18, 3.08, 3.23, "d9d7cb", detail=True)
    f.wall(3.02, 3.14, 4.22, 3.1, 3.2, "555454", detail=True)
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
    for i in range(4):
        x = 2.77+.058*i
        z = 5.57+.62*i
        for j in range((1, 3, 2, 2)[i]):
            y = .04+.24*j
            wing.box(x, z, .49, .59, y, y+.23, "ede8d6", detail=True)
            wing.box(x, z, .51, .61, y+.177, y+.23, ("c84e36", "48678c", "b2a468")[(i+j)%3], detail=True)
    for x, z in ((2.48, 4.39), (2.94, 4.79), (3.41, 4.29), (2.47, 5.18)):
        traffic_cone(wing, x, z)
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
                utility_pole(f, x, z, y, stripes=abs(x) < 4.7 or n in (2, 13, 45, 46, 64, 153, 157, 159, 178))
                areas.append(bounds(f, x-.114, x+.114, z-.12, z+.12))
                poles.append((x, z, y-.21))
            for (a, b, c), (x, z, y) in zip(poles, poles[1:]):
                span = math.hypot(x-a, z-b)
                for i in (-1, 0, 1):
                    dx = i*.48
                    suspended_line(f, (a+dx, b, c), (x+dx, z, y), span*(.033+i*.004), .031)
                if n in (2, 13, 22, 33, 41, 45, 46, 64, 107, 157, 159, 172, 178, 237, 252):
                    suspended_line(f, (a, b, c-1.4), (x, z, y-1.4), span*.021, .052)
                    suspended_line(f, (a, b, c-1.65), (x, z, y-1.65), span*.024, .024)
            a, b, c = poles[0]
            f.box(a, b-.195, .32, .28, c-2.13, c-1.62, "777573", detail=True)
            for j in range(4):
                y = c-2+j*.094
                f.wall(a-.12, a+.12, b-.342, y, y+.032, "494749", detail=True)
            if n in (2, 13, 39, 46, 107, 172, 237):
                x, z, y = poles[1]
                f.box(x, z, 1.13, .18, y-1.49, y-1.38, "555853", detail=True)
                for sign in (-1, 1):
                    u = x+sign*.35
                    for j in range(8):
                        (p, v), (q, w) = [(u+.186*math.cos(k*math.pi/4), z+.186*math.sin(k*math.pi/4))
                                          for k in (j, j+1)]
                        f.face([(p, v, y-1.38), (q, w, y-1.38), (q, w, y-.74), (p, v, y-.74)],
                               "697b78" if j%2 else "80928e", True)
                        f.face([(p, v, y-.74), (q, w, y-.74), (u, z, y-.68)], "9aa9a1", True)
                    f.box(u, z, .091, .093, y-.74, y-.56, "3c443f", detail=True)
                    f.wall(u-.031, u+.031, z, y-.58, y, "3a3938", detail=True)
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
    bank = view(world, nodes, 3, 150)
    rail = bank.turn(4.46, 6.42, 1+.194j)
    for x in (-.63, .63, 1.89):
        rail.box(x, 0, 1.19, .17, .01, .073, "87847d", detail=True)
        for u in (x-.51, x+.51):
            rail.box(u, 0, .048, .048, .071, .48, "8b8d88", detail=True)
        rail.box(x, 0, 1.065, .048, .472, .53, "c6c5b9", detail=True)
    for x in (-1.78, 1.83):
        world.slab(bank.point(x, 7.42), bank.point(x, 12.53), .095, .03, "ebe8db", kind="paint")
    world.slab(bank.point(-1.79, 7.45), bank.point(.08, 7.45), .23, .03, "efe8db", kind="paint")
    world.slab(bank.point(.03, 7.48), bank.point(.03, 10.74), .097, .03, "efe8db", kind="paint")
    world.slab(bank.point(-1.78, 10.74), bank.point(.03, 10.74), .097, .03, "efe8db", kind="paint")
    for side in (-1, 1):
        world.slab(bank.point(2.06*side, 7.28), bank.point(2.06*side, 11.72), .09, .027, "b94741", kind="paint")
    garden(bank, 5.15, 6.63, 3.92, 1.02, "aaa69e")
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
    return [apron, bounds(bank, -3.1, 3.1, 4.6, 7.63), bounds(rail, -1.23, 2.5, -.09, .09),
            retail, bounds(f, 5.32, 7.73, 7.55, 15.53)]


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
    areas.append(dali_approach(world, nodes))
    areas.append(junction_signs(world, nodes))
    areas.append(jishan_station(view(world, nodes, 5, 329)))
    f = view(world, nodes, 84, 282)
    areas.append(bounds(f, -26.1, 16.34, 6.42, 24.27))
    f = view(world, nodes, 212, 247)
    areas.append(bounds(f, -13, 15, 4.7, 26.3))
    garden(f, .8, 16.7, 23, 14.6, "a49989")
    for x in (-9.64, -7.13, -4.62, -2.11, .4, 2.91, 5.42, 7.93, 10.44):
        world.slab(f.point(x, 9.63), f.point(x, 14.67), .079, .033, "dcd8bd", kind="paint", detail=True)
    world.slab(f.point(-9.64, 14.67), f.point(10.44, 14.67), .078, .033, "dcd8bd", kind="paint", detail=True)
    for j in range(8):
        x = j*3.21-10.6
        plant(f, "Brush", x, 27.67, 1.41+.25*math.sin(j))
    creek = view(world, nodes, 103, 40)
    creek.box(-6.07, 4.93, 12.18, .26, 0, .63, "797668", True)
    creek.box(-6.07, 4.93, 12.22, .27, .62, .69, "98958c")
    areas.append(bounds(creek, -12.17, .04, 4.78, 5.08))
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


def scooter_box(f):
    for z in (0, 3.17):
        f.world.slab(f.point(.26, z), f.point(2.34, z), .128, .019, "efe9d6", kind="paint")
    for x in (.31, 2.29):
        f.world.slab(f.point(x, 0), f.point(x, 3.16), .104, .019, "efe9d6", kind="paint")
    for x in (.86, 1.74):
        f.world.slab(f.point(x, 1.24), f.point(x, 1.89), .153, .021, "e1ddcf", kind="paint")
        f.world.slab(f.point(x, 1.89), f.point(1.3, 2.1), .127, .021, "e1ddcf", kind="paint")
        f.world.slab(f.point(x, 1.71), f.point(1.3, 1.71), .099, .021, "e1ddcf", kind="paint")
    f.world.slab(f.point(1.3, .73), f.point(1.3, 2.05), .234, .021, "e1ddcf", kind="paint")
    for k in range(10):
        f.face([(1.3+.21*math.cos(t), 2.42+.267*math.sin(t), .023)
                for t in (k*math.pi/5, (k+1)*math.pi/5)] + [(1.3, 2.42, .023)], "efe9dc", True)


def heyu_crossing(world):
    f = Frame(world, 841.77-226.44j, 21.98+15.11j)
    for i in range(5):
        world.slab(f.point(i-2, 6.17), f.point(i-2, 8.69), .5, .019, "efe9d6", kind="paint")
    return bounds(f, -3.08, 3.08, 5.93, 8.94)


def dazhi_crossing(world, station):
    arms = {
        115: [(-29.62-19.24j, 2.86, 4.92, 3.82, 6.24)],
        117: [(-67.67+70.53j, 4.11, 2.52, 3.83, 6.35), (48.84-53.79j, 4.11, 2.38, 7.08, 8.17)],
        137: [(33.93+8.27j, 4.11, 7.07, 2.53, 8.22)]
    }
    bands = []
    for direction, radius, left, right, start in arms[station]:
        f = Frame(world, 646.48+9.72j, direction)
        for sign, distance in ((-1, left), (1, right)):
            x = sign*radius
            world.slab(f.point(x, distance), f.point(x, start+3.97), .115, .019, "c95446", kind="paint")
        count = round(radius*2)
        for i in range(count):
            x = i-(count-1)*.5
            world.slab(f.point(x, start), f.point(x, start+2.53), .48, .019, "efe9d6", kind="paint")
        stop = start+3.36
        bands.append(bounds(f, -radius-.15, radius+.15, -.1, stop))
        if station == 117 and direction.real < 0:
            scooter_box(f.turn(0, stop+3.17, -1))
        else:
            world.slab(f.point(-radius+.52, stop), f.point(-.12, stop), .22, .019, "efe9d6", kind="paint")
    return geo.union_all(bands)


def dali_crossing(world):
    f = Frame(world, -678.67-502.22j, 28.54+17.62j)
    for i in range(-3, 4):
        world.slab(f.point(i*.84, 31.24), f.point(i*.84, 33.36), .421, .019, "efe9d6", kind="paint")
    scooter_box(f.turn(0, 27.29))
    for side in (-1, 1):
        world.slab(f.point(side*2.91, 25.48), f.point(side*2.91, 36.3), .109, .027, "c94a3b", kind="paint")
    return bounds(f, -3, 3, 31.08, 33.54)


def yunlin_crossing(world):
    f = Frame(world, -103-37.5j, .53+.848j)
    for i in range(-2, 3):
        world.slab(f.point(i, 3.38), f.point(i, 5.94), .49, .019, "efe9d6", kind="paint")
    world.slab(f.point(-2.52, 6.84), f.point(-.13, 6.84), .24, .019, "efe9d6", kind="paint")
    for side in (-1, 1):
        curb = [(side*6.09, 2.36), (side*3.68, 2.36), (side*3.16, 2.55), (side*2.88, 3.12), (side*2.88, 8.91)]
        for a, b in zip(curb, curb[1:]):
            world.slab(f.point(*a), f.point(*b), .104, .025, "c54c41", kind="paint")
    return bounds(f, -3, 3, 3.1, 6.3)


def zushi_crossing(world, hatching):
    f = Frame(world, 19.2-116.76j, 44.68-29.8j)
    hatching(f, 0, -2.86, 5.27, 5.84)
    world.slab(f.point(-2.48, 3.16), f.point(-.06, 3.16), .229, .019, "f4efe1", kind="paint")
    for side in (-1, 1):
        world.slab(f.point(side*.145, 3.24), f.point(side*.145, 48.72), .134, .016, "ffc832", kind="paint")
        world.slab(f.point(side*2.42, 3.24), f.point(side*2.42, 10.31), .13, .012, "efe9d6", kind="paint")
        curb = [(2.88, 17.89), (2.88, 4.01), (3.03, 3.43), (3.41, 3.06), (4.21, 2.97), (7.04, 2.97)]
        for (x, z), (u, v) in zip(curb, curb[1:]):
            world.slab(f.point(side*x, z), f.point(side*u, v), .103, .027, "bc5044", kind="paint")
    for z in (5.67, 8.41, 11.79, 15.65, 18.27, 20.61, 23.06, 25.63, 28.69):
        traffic_cone(f, 3.27+.057*math.sin(z), z)
    return bounds(f, -3.3, 3.3, -3.02, 10.3)


def median_details(world, middle, tangent, width, distance):
    f = Frame(world, middle, tangent)
    for end in (-2, 2):
        f.wall(-width*.5, width*.5, end, .012, .28, "938b75", detail=True)
        f.wall(-width*.425, width*.425, end, .28, .79, "57713e", detail=True)
    if distance % 48 in (7, 11, 15):
        for sign in (-1, 1):
            curb = f.turn(sign*(width/2+.012), 0, -sign*1j)
            curb.wall(-1.99, 1.99, 0, .016, .275, "444138", detail=True)
            for i in range(5):
                x = -1.99+i*.8
                curb.face([(x, -.012, .02), (x+.38, -.012, .02), (x+.57, -.012, .27),
                           (x+.19, -.012, .27)], "dcb24e", True)
    if distance % 32 != 11:
        return
    f.box(0, 0, .26, .26, .28, 1.24, "96968d", detail=True)
    f.box(0, 0, .164, .169, 1.24, 7.83, "777c7c", detail=True)
    for side in (-1, 1):
        arc = [(0, 7.64), (.12, 8.14), (.45, 8.63), (1, 8.98), (1.8, 9.22), (2.45, 9.36)]
        for (a, h), (b, y) in zip(arc, arc[1:]):
            f.face([(side*a, 0, h), (side*b, 0, y), (side*b, 0, y+.108), (side*a, 0, h+.108)],
                   "72797a", True)
            f.face([(side*a, -.05, h), (side*b, -.05, y), (side*b, .05, y), (side*a, .05, h)],
                   "838882", True)
        f.box(side*2.7, 0, .68, .33, 9.29, 9.48, "737574", detail=True)
        world.slab(f.point(side*2.43, 0), f.point(side*2.97, 0), .28, 9.277, "f1ebd8", detail=True)


def driveway_aprons(world, bays, streets, occupied):
    sites = []
    spans = []
    for bay in bays:
        if bay["secondary"] or not .52 < bay["clearance"] < 9.5 or bay["width"] < 2:
            continue
        center, normal = bay["center"], bay["normal"]
        f = Frame(world, center, normal)
        half = bay["width"]*.5-.06
        radius = bay["clearance"]+3
        targets = streets.query(bounds(f, -half, half, .02, radius), predicate="intersects")
        if len(targets) != 1:
            continue
        road = streets.geometries[targets[0]]
        corners = []
        for x in (-half, half):
            p, q = f.point(x, .04), f.point(x, radius)
            edge = geo.LineString([(p.real, p.imag), (q.real, q.imag)]).intersection(road)
            if edge.is_empty:
                break
            corners.append(p+normal*(geo.Point(p.real, p.imag).distance(edge)-.071))
        if len(corners) != 2:
            continue
        points = [f.point(-half, .04), f.point(half, .04), *reversed(corners)]
        site = geo.Polygon([(p.real, p.imag) for p in points])
        if site.intersects(road) or len(occupied.query(site, predicate="intersects")):
            continue
        sites.append(site)
        spans.append((points, bay))
    neighbours = geo.STRtree(sites)
    aprons = []
    for i, (corners, bay) in enumerate(spans):
        if any(j < i for j in neighbours.query(sites[i], predicate="intersects")):
            continue
        aprons.append(sites[i])
        rng = Random(f"{bay['tags']['id']}/{bay['index']}")
        a, b, c, d = corners
        paved = bay["retail"] and rng.random() < .46
        tint = rng.choice(("bbab97", "a1988c", "b09d91", "bba59a") if paved else
                          ("9a9995", "b1aba2", "b1aeaa", "a5a399", "a29d94"))
        pitch = rng.choice((.045, .058, .077))
        width = abs(b-a)
        count = max(2, round(width/(1.25 if paved else rng.uniform(2, 3.3))))
        surface = [(a, pitch), (d, .012), (c, .012), (b, pitch)]
        world.face([(v.real, h, v.imag) for v, h in surface], tint, kind="grain",
                   uvs=[(v.real/3.3, v.imag/3.3) for v, _ in surface], detail=True)
        for j in range(1, count):
            left, start = a+(b-a)*j/count, d+(c-d)*j/count
            seam = (b-a)*(.026/width)
            world.face([(p.real, h, p.imag) for p, h in ((left, pitch+.007), (start, .021),
                        (start+seam, .021), (left+seam, pitch+.007))], "726e65", kind="paint", detail=True)
        if paved:
            for t in (.09, .18, .82, .91):
                world.slab(a+(d-a)*t, b+(c-b)*t, .041, pitch*(1-t)+.012*t+.009, "8e7667",
                           kind="paint", detail=True)
        elif bay["clearance"] > 1.75:
            world.slab(d, c, .109, .023, "787770", kind="paint", detail=True)
            if rng.random() < .37:
                p = d+(c-d)*rng.uniform(.1, .86)+.17*(a-d)/abs(a-d)
                step = (c-d)/abs(c-d)
                world.slab(p, p+.48*step, .22, .034, "595c5b", kind="paint", detail=True)
                world.slab(p+.04*step, p+.44*step, .16, .043, "8e9087", kind="paint", detail=True)
    return aprons


def utility_cover(f):
    for i in range(12):
        a, b = i*math.pi/6, (i+1)*math.pi/6
        rim = [(r*math.cos(t), r*math.sin(t), .015) for r, t in ((.349, a), (.349, b), (.286, b), (.286, a))]
        f.face(rim[::-1], "46464a", True)
        f.face([*rim[2:], (0, 0, .015)], "676968", True)
    for z in (-.11, 0, .11):
        f.world.slab(f.point(-.207, z), f.point(.207, z), .041, .023, "515553", detail=True)


def street_texture(world, name, image):
    data = BytesIO()
    image.save(data, "WEBP", quality=94)
    world.materials[name] = b64encode(data.getvalue()).decode("ascii")


def northern_streets(world, nodes):
    f = view(world, nodes, 61, 41)
    for i in range(-3, 4):
        world.slab(f.point(i*.82, 1.13), f.point(i*.82, 3.33), .38, .021, "eee8d7", kind="paint")
    world.slab(f.point(-2.51, 5.12), f.point(-.26, 5.12), .227, .019, "efe9d6", kind="paint")
    for sign in (-1, 1):
        curb = [(sign*4.81, 4.14), (sign*3.73, 4.18), (sign*3.19, 4.54),
                (sign*2.94-.13, 5.21), (sign*2.94-.22, 10.32)]
        for a, b in zip(curb, curb[1:]):
            world.slab(f.point(*a), f.point(*b), .102, .026, "be5244", kind="paint")
    f = view(world, nodes, 174, 133)
    for j in range(8):
        z = j*4.76-26.8
        f.box(4.46, z, .24, 4.75, .02, .29, "827969", True)
        f.box(4.46, z, .29, 4.75, .29, .32, "aaa195", detail=True)
        f.box(4.46, z-1.62, .26, .57, .041, .128, "534b3e", detail=True)
    for z in (-18, -10.9, -4.4, 4.74):
        plant(f, "Palm", 5.73, z, 1.81+.14*math.cos(z))
    f.box(5.53, -15.7, .82, 1.62, .08, 1.21, "a8a9a3", True)
    for i in range(4):
        f.box(5.1, -15.7, .025, 1.52, .95-i*.066, .98-i*.066, "777b74", detail=True)
    for x, z in ((4.05, -2.73), (4.06, 3.17)):
        traffic_cone(f, x, z)
    f = view(world, nodes, 173, 133)
    for a, b in ((-31.6, 1.75), (11.5, 37.8)):
        world.slab(f.point(4.14, a), f.point(4.14, b), .11, .024, "c9493d", kind="paint")
    f = view(world, nodes, 192, 220.4)
    world.slab(f.point(-2.86, -18), f.point(-2.86, 13), .105, .025, "c64a3b", kind="paint")
    lane = f.turn(0, -5.44, .27+1j)
    world.slab(lane.point(-2.53, 4.57), lane.point(.18, 4.57), .25, .019, "ebe8d8", kind="paint")
    for sign in (-1, 1):
        world.slab(lane.point(sign*2.82, 4.22), lane.point(sign*2.82, 11.06),
                   .119, .021, "bd5544", kind="paint")
    f = view(world, nodes, 59, 97)
    world.slab(f.point(-4.14, .27), f.point(-3.92, 12.97), .104, .021, "c94d43", kind="paint")


def anding_bank(world, lane, at):
    rail = substring(lane, at-27, at+43).offset_curve(-4.17, quad_segs=2)
    for j in range(0, int(rail.length-2), 2):
        a, b = [complex(*rail.interpolate(t).coords[0]) for t in (j, j+2)]
        rise = .17
        f = Frame(world, a, b-a)
        f.box(0, 0, .069, .074, 0, 1.016, "868c8a", True)
        world.slab(a, b, .219, rise, "8b8577", detail=True)
        for h in (rise+.083, .978):
            world.wall(a, b, h, h+.047, "a7aaaa", detail=True)
            world.slab(a, b, .052, h+.048, "c2c7c6", detail=True)
        for k in range(1, 10):
            f.box(0, k*.2, .023, .024, .25, .995, "acb4b5", detail=True)
    edge = substring(lane, at-28, at+44).offset_curve(-3.58, quad_segs=2)
    world.flat(edge.buffer(.55, cap_style="flat"), .051, "9a8d79", "grain", 2.6)


def anding_alley(world, lane):
    curve = substring(lane, 18.1, 138.3)
    for side in (-1, 1):
        line = curve.offset_curve(side*2.023, quad_segs=3)
        world.flat(line.buffer(.059, cap_style="flat"), .018, "c34e46", "paint")
        drain = substring(lane, 23, 176).offset_curve(side*1.77, quad_segs=3)
        for step in range(1, int(drain.length-1), 7):
            a, b = [complex(*drain.interpolate(step+t).coords[0]) for t in (0, .72)]
            f = Frame(world, a, b-a)
            world.slab(a, b, .287, .015, "525559", kind="paint", detail=True)
            for k in range(9):
                z = .04+k*.08
                world.slab(f.point(-.138, z), f.point(.138, z), .038, .023, "999a93", kind="paint", detail=True)


def jiazheng_lane(world, road):
    f = Frame(world, complex(*road.coords[1]), complex(*road.coords[2])-complex(*road.coords[1]))
    for side in (-1, 1):
        x = side*2.32
        world.slab(f.point(side*3.27, 3.25), f.point(side*3.27, 101.57), 1.96, .009, "a09b94", kind="paint")
        world.slab(f.point(x, 3.26), f.point(x, 101.56), .2, .014, "777369", kind="paint")
        for i in range(14):
            z = 3.61+i*7.22+.28*side
            world.slab(f.point(x, z), f.point(x, z+.83), .28, .017, "424543", kind="paint", detail=True)
            for j in range(9):
                v = z+.051+j*.09
                world.slab(f.point(x-.133, v), f.point(x+.133, v), .043, .023, "989897", kind="paint", detail=True)
            world.slab(f.point(x, z), f.point(side*4.21, z), .039, .016, "8d8980", kind="paint", detail=True)
    for z in (9.44, 37.22, 67.83, 96.54):
        utility_pole(f, -4.52, z, 7.93)
    for start, end in ((9.44, 37.22), (37.22, 67.83), (67.83, 96.54)):
        for x in (-4.1, -4.52, -4.94):
            suspended_line(f, (x, start, 7.72), (x, end, 7.72), .86, .038)
        suspended_line(f, (-4.53, start, 6.4), (-4.53, end, 6.4), .57, .058)


def street_margins(world, roads, strips, sections, blocks, bays, exclusions, nodes):
    streets = geo.STRtree(strips)
    bend_markers(world, nodes)
    northern_streets(world, nodes)
    scooter_box(view(world, nodes, 207, 351).turn(0, 24.51))
    gate = Frame(world, 897.81-386.74j, .96+.28j)
    for side in (-1, 1):
        for i in range(8):
            z = i*.964-3.69
            world.slab(gate.point(side*4.16, z), gate.point(side*5.56, z+.59),
                       .329, .022, "ece6d9", kind="paint")
    for station, h, x, z in ((51, 34, -5.9, 16.13), (159, 72, -4.51, 17.64)):
        f = view(world, nodes, station, h)
        keep_right(f.turn(x, z))
        world.slab(f.point(4.15, 5.12), f.point(4.15, 15.66), .107, .027, "bf5142", kind="paint")
    for i, lane, row, at in sections:
        if row.get("node") == "259":
            south = substring(lane, 0, 27.11)
            outer = south.offset_curve(-4.88, quad_segs=2)
            world.flat(outer.buffer(.64, cap_style="flat"), .019, "489989", "paint")
            stripe = south.offset_curve(-4.15, quad_segs=2)
            world.flat(stripe.buffer(.068, cap_style="flat"), .022, "ce4837", "paint")
        if row.get("node") == "75":
            xiangxue_rails(world, substring(lane, 54.84, at-4.5), streets, i, (-1,))
            xiangxue_rails(world, substring(lane, at+14.67, lane.length), streets, i, (-1,))
            approach = substring(lane, 5.13, at+5.64)
            for side in (-1, 1):
                stripe = approach.offset_curve(side*.145, quad_segs=2)
                world.flat(stripe.buffer(.068, cap_style="flat"), .012, "ffc832", "paint")
            for step in range(int(at+10), int(lane.length-3), 10):
                a, b = [complex(*lane.interpolate(step+t).coords[0]) for t in (0, 3.2)]
                world.slab(a, b, .14, .012, "ffc832", kind="paint")
        if row.get("node") == "212":
            approach = substring(lane, at+12.46, lane.length)
            for side in (-1, 1):
                stripe = approach.offset_curve(side*.145, quad_segs=2)
                world.flat(stripe.buffer(.068, cap_style="flat"), .012, "ffc832", "paint")
        if row.get("node") == "260":
            anding_bank(world, lane, at)
        if row.get("node") in ("169", "171"):
            xiangxue_rails(world, lane, streets, i)
        if row.get("node") in ("184", "186"):
            if row["node"] == "186":
                corner = Frame(world, -913.89-144.31j, 25.96-39.43j)
                for side in (-1, 1):
                    world.slab(corner.point(side*2.84, -14), corner.point(side*2.84, -3.49),
                               .101, .021, "bd5143", kind="paint")
                world.slab(corner.point(-2.41, 4.52), corner.point(-.17, 4.52), .225, .019, "efe9d6", kind="paint")
            for step in range(2, int(at-4), 10):
                a, b = [complex(*lane.interpolate(step+t).coords[0]) for t in (0, 3.2)]
                world.slab(a, b, .14, .012, "ffc832", kind="paint", detail=True)
            approach = substring(lane, at+(6.12 if row["node"] == "184" else 19.67), lane.length)
            junctions = [strips[k] for k in streets.query(approach, predicate="intersects") if i != k]
            for side in (-1, 1):
                stripe = approach.offset_curve(side*.145, quad_segs=2)
                world.flat(stripe.buffer(.068, cap_style="flat").difference(geo.union_all(junctions)),
                           .012, "ffc832", "paint")
    cycle = [lane.offset_curve(-roads[i].width/2-.66).buffer(.73) for i, lane, row, _ in sections
             if row["edges"] == "cycle" or row.get("node") == "123"]
    occupied = geo.STRtree([p for _, p, _ in blocks] + exclusions + cycle)
    aprons = geo.STRtree(driveway_aprons(world, bays, streets, occupied))
    red_shoulders = {471844879: (4.18, 59.73), 393986186: (47.52, 82.83), 665349420: (3, 9.25),
                     665349423: (3.43, 20.01), 665349424: (4.1, 105.13)}
    for road in roads:
        if road.tags["osm_id"] in red_shoulders:
            passage = substring(road.line, *red_shoulders[road.tags["osm_id"]])
            for side in (-1, 1):
                stripe = passage.offset_curve(side*(road.width/2-.139), quad_segs=2)
                world.flat(stripe.buffer(.058, cap_style="flat"), .019, "c95045", "paint")
        if road.tags["osm_id"] in (373891211, 373891212):
            lane = substring(road.line, 14 if road.tags["osm_id"] == 373891211 else 5, road.line.length-4)
            for side in (-1, 1):
                line = lane.offset_curve(side*1.87)
                world.flat(line.buffer(.056, cap_style="flat"), .019, "ede8da", "paint")
        if road.tags["osm_id"] == 665332054:
            anding_alley(world, road.line)
        if road.tags["osm_id"] == 448090487:
            jiazheng_lane(world, road.line)
        if road.tags["osm_id"] == 343392385:
            for start, end in ((5.74, 71.2), (77.1, road.line.length)):
                line = substring(road.line, start, end).offset_curve(.268, quad_segs=2)
                world.flat(line.buffer(.068, cap_style="flat"), .012, "ffc832", "paint")
            f = Frame(world, complex(*road.line.coords[0]), complex(*road.line.coords[1])-complex(*road.line.coords[0]))
            world.slab(f.point(-2.64, 5.75), f.point(.1, 5.75), .233, .022, "e8e7d7", kind="paint")
            stop = f.turn(-1.27, 9.33, -1)
            for x, z, u, v in ((-.17, .94, -.56, .13), (-.41, .42, -.41, -.9), (.07, .95, .17, .81),
                               (-.18, .73, .55, .73), (-.08, .51, .44, .51), (-.08, .18, .44, .18),
                               (-.07, .52, -.07, .17), (.43, .52, .43, .17), (-.19, -.01, .56, -.01),
                               (-.15, 0, -.15, -.24), (.52, 0, .52, -.24), (-.07, -.33, .42, -.33),
                               (.17, -.34, .17, -.86), (.18, -.86, 0, -.83)):
                world.slab(stop.point(x, z), stop.point(u, v), .086, .022, "efe9d6", kind="paint")
        if road.tags["osm_id"] == 626767921:
            canal_banks(world, road.line, streets, blocks)
        if road.tags["osm_id"] == 371627233:
            garden_fence(world, road.line, occupied)
        if road.tags["osm_id"] == 643848955:
            a, b = (complex(*p) for p in road.line.coords)
            f = Frame(world, a, b-a)
            half = road.width/2
            length = int(road.line.length-5)
            tile = Image.new("RGB", (384, 384), "#868481")
            draw = ImageDraw.Draw(tile)
            for i in range(6):
                for j in range(-1, 6):
                    z = j*64+(i%2)*32
                    draw.rectangle((i*64+1, z+1, i*64+63, z+63),
                                   fill=("#928f8a", "#928f8d", "#999593")[(i+j*j)%3])
            street_texture(world, "pavers", tile)
            for start in range(0, length, 24):
                end = min(start+24, length)
                points = [f.point(x, z) for x, z in ((-half, start), (-half, end), (half, end), (half, start))]
                world.face([(p.real, .027, p.imag) for p in points], "ffffff", kind="pavers",
                           uvs=[(0, 0), (0, (end-start)/6), (1, (end-start)/6), (1, 0)], detail=True)
            continue
        if road.name.endswith("橋") or road.tags["osm_id"] == 258071770:
            continue
        rng = Random(road.tags["osm_id"])
        lane = road.line
        radius = road.width/2
        distance = rng.uniform(7, 30)
        while distance < lane.length-5:
            p, q = (complex(*lane.interpolate(distance+t).coords[0]) for t in (-.5, .5))
            f = Frame(world, (p+q)/2, q-p)
            offset = rng.choice((-1, 1))*min(1.53, radius*.41)
            margin = bounds(f, -radius, radius, -4.6, 4.6)
            distance += rng.uniform(49, 104)
            if len(streets.query(margin, predicate="intersects")) > 1:
                continue
            utility_cover(f.turn(offset, 0))
            if rng.random() < .63:
                width = rng.uniform(.74, 1.06)
                length = rng.uniform(1.22, 5.3)
                repair = f.turn(offset, rng.uniform(-.34, .34))
                world.slab(repair.point(0, -.51*length), repair.point(0, .49*length), width, .006,
                           rng.choice(("666764", "757572", "696967")), kind="paint", detail=True)
        if road.tags["highway"] != "service":
            continue
        for side in (-1, 1):
            edge = lane.offset_curve(side*(radius+.23), quad_segs=2)
            for step in range(rng.randrange(2, 14), int(edge.length-4), 6):
                p, q = [complex(*edge.interpolate(step+t).coords[0]) for t in (-2, 4)]
                if abs(q-p) < 5.85:
                    continue
                f = Frame(world, (p+q)/2, q-p)
                site = bounds(f, -.18, .18, -3, 3)
                if any(len(tree.query(site, predicate="intersects")) for tree in (streets, occupied, aprons)):
                    continue
                world.slab(p, q, .34, .012, "898882", kind="paint", detail=True)
                world.slab(f.point(-.161, -3), f.point(-.161, 3), .043, .019, "696b65", kind="paint", detail=True)
                for z in (-2.96, 0):
                    world.slab(f.point(-.14, z), f.point(.159, z), .034, .023, "676b63", kind="paint", detail=True)


def junction_signs(world, nodes):
    panel = Image.new("RGB", (256, 384), "#1e7059")
    draw = ImageDraw.Draw(panel)
    white = "#f4f3df"
    font = ImageFont.truetype(str(Path(__file__).parents[1] / "assets/type/NotoSansTC-Variable.ttf"), 45)
    font.set_variation_by_axes([670])
    street = font.font_variant(size=32)
    street.set_variation_by_axes([760])
    latin = ImageFont.truetype(str(Path(__file__).parents[1] / "assets/type/Barlow-SemiBold.ttf"), 20)
    for i, destination in enumerate(("名 間", "南 投", "斗 六")):
        y = 32+i*64
        draw.rectangle((2, y-31, 253, y+30), outline=white, width=2)
        draw.text((184 if i<2 else 71, y-2), destination, font=font, fill=white, anchor="mm")
        x = 86 if i<2 else 163
        shape = [(x+u, y+v) for u, v in ((-24, -16), (0, -23), (24, -16), (18, 12), (0, 25), (-18, 12))]
        draw.polygon(shape, fill="#235392", outline=white, width=2)
        draw.text((x, y-3), "3", font=latin.font_variant(size=36), fill=white, anchor="mm")
        origin, sign = (12, 1) if i<2 else (243, -1)
        draw.polygon([(origin+u*sign, y+v) for u, v in ((0, 0), (17, -13), (17, -5), (43, -5),
                                                       (43, 5), (17, 5), (17, 13))], fill=white)
    for i, (name, en) in enumerate((("中 正 巷", "Zhongzheng Ln."), ("興 隆 街", "Xinglong St."))):
        y = 192+i*64
        draw.rectangle((3, y+2, 252, y+61), outline=white, width=2)
        draw.text((128, y+18), name, font=street, fill=white, anchor="mm")
        draw.text((128, y+48), en, font=latin, fill=white, anchor="mm")
    draw.rectangle((0, 320, 255, 383), fill="#e4dfcf")
    draw.text((64, 352), "60", font=latin.font_variant(size=62), fill="#2e3536", anchor="mm")
    small = street.font_variant(size=24)
    for i, name in enumerate(("中正三巷", "中正二巷")):
        y = 320+i*32
        draw.rectangle((128, y, 255, y+31), fill="#276c5a", outline=white)
        draw.text((192, y+14), name, font=small, anchor="mm", fill=white)
    street_texture(world, "directions", panel)

    def board(f, x, z, width, bottom, height, top, end, right=1, left=0):
        a, b = f.point(x-width/2, z), f.point(x+width/2, z)
        world.wall(a, b, bottom, bottom+height, "ffffff", kind="directions",
                   uvs=[(left+.005, end-.003), (left+.005, top+.003), (right-.005, top+.003), (right-.005, end-.003)])

    f = view(world, nodes, 13, 127).turn(4.24, 11.95)
    post = bounds(f, -.13, .13, -.13, .13)
    f.box(0, 0, .21, .21, .01, 7.19, "737c7b", True)
    f.box(0, 0, .42, .42, 0, .42, "99998c", detail=True)
    for y in (5.78, 6.78):
        f.box(-.68, 0, 1.46, .11, y, y+.094, "626564", detail=True)
    f.box(-1.11, -.14, 2.19, .091, 5.46, 7.12, "596965")
    board(f, -1.11, -.21, 2.16, 5.47, 1.64, 0, .5)
    f = view(world, nodes, 212, 157).turn(3.81, 5.46)
    corner_mirror(f, 0, 0)
    f.box(.23, .18, .106, .11, .01, 4.68, "8d9090", True)
    for i in range(2):
        sign = f.turn(.23, .18, 1 if not i else -.37+1j)
        sign.box(0, -.101, 1.57, .1, 3.28+i*.66, 3.84+i*.66, "425c53")
        board(sign, 0, -.18, 1.54, 3.29+i*.66, .54, .5+i/6, .5+(i+1)/6)
    f = view(world, nodes, 46, 265).turn(-5.85, 34.44)
    f.box(0, 0, .15, .15, .47, 5.99, "747977")
    f.box(1.86, 0, 3.86, .093, 5.76, 5.84, "727579")
    for i in range(16):
        ring = [(3.75+.48*math.cos(t*math.pi/8), -.1, 5.8+.48*math.sin(t*math.pi/8)) for t in (i, i+1)]
        f.face([(3.75, -.1, 5.8), *ring], "b53431", True)
        f.face([(3.75, -.122, 5.8), *((3.75+(x-3.75)*.79, z-.022, 5.8+(y-5.8)*.79) for x, z, y in ring)],
               "e4dfcf", True)
    board(f, 3.75, -.138, .61, 5.63, .34, 5/6, 1, .5)
    f = view(world, nodes, 41, 131)
    for i, (x, z) in enumerate(((-2.83, 20.14), (3.64, 4.27))):
        f.box(x, z-.18, 1.17, .07, 2.76, 3.09, "4d6a5f", detail=True)
        board(f, x, z-.23, 1.14, 2.77, .31, (10+i)/12, (11+i)/12, left=.5)
    return post


def dali_approach(world, nodes):
    f = view(world, nodes, 13, 127)
    garden(f, -7.93, 12.57, 9.48, 26.31, "a09b8c")
    for i in range(6):
        x = -11.4+i*1.49
        world.slab(f.point(x, 1.42), f.point(x, 9.48), .029, .033, "766c61", detail=True)
    f.box(-11.65, 16.67, .21, 16.84, 0, 3.13, "59504b", True)
    for j in range(4):
        z = 8.32+j*5.57
        f.box(-6.05, z, .108, .114, 0, 2.82, "645d56", True)
        f.box(-6.05, z, .19, .197, .01, .27, "97998e", detail=True)
        f.face([(-11.61, z, 3.06), (-6.05, z, 2.72), (-6.05, z, 2.86), (-11.61, z, 3.22)], "413d3d", True)
    f.face([(-11.94, 8.12, 3.22), (-5.72, 8.12, 2.86), (-5.72, 25.21, 2.86),
            (-11.94, 25.21, 3.22)], "515252")
    side = f.turn(-5.72, 8.12, -1j)
    side.wall(0, 17.09, 0, 2.69, 2.88, "464342")
    for i in range(11):
        z = 8.59+i*1.52
        f.face([(-11.94, z, 3.24), (-5.72, z, 2.88), (-5.72, z+.065, 2.88),
                (-11.94, z+.065, 3.24)], "777973", True)
    for z in (9.61, 10.73, 13.72, 15.08, 16.23, 20.27, 23.78):
        planter(f, -5.16+.25*math.sin(z), z, .72+.16*math.cos(z))
        plant(f, "Brush", -6.1, z+.33, 1.16)
    for z in (14.54, 20.1):
        f.box(-9.89, z, 1.7, 4.91, .03, .81, "514c42", detail=True)
        f.box(-9.89, z, 1.87, 4.94, .8, .93, "b5a691", detail=True)
    return bounds(f, -11.98, -4.71, 8.06, 25.27)


def xiangxue_rails(world, lane, streets, index, sides=(-1, 1)):
    for side in sides:
        edge = lane.offset_curve(side*3.46, quad_segs=3)
        for j in range(0, int(edge.length-1), 2):
            a, b = [complex(*edge.interpolate(t).coords[0]) for t in (j, j+2)]
            f = Frame(world, a, b-a)
            if any(k != index for k in streets.query(bounds(f, -.25, .25, -.17, 2.17), predicate="intersects")):
                continue
            f.box(0, 0, .124, .135, .025, .994, "9a978b", detail=True)
            f.box(0, 0, .149, .148, .98, 1.03, "b3b2a2", detail=True)
            for h in (.27, .56, .88):
                world.wall(a, b, h, h+.054, "888e8b", detail=True)
                world.slab(a, b, .052, h+.054, "b9bcb3", detail=True)


def bend_markers(world, nodes):
    f = view(world, nodes, 171, 296)
    for x, z, side in ((-3.74, 6.65, 1), (-3.54, 9.71, -1), (-2.51, 20.16, 1)):
        marker = f.turn(x, z, side*(1+.19j))
        marker.box(0, 0, .074, .083, 0, 1.89, "898e84", detail=True)
        marker.box(0, 0, .57, .068, 1.43, 2.18, "5b5d55", detail=True)
        marker.wall(-.28, .28, -.046, 1.44, 2.17, "edb23b", detail=True)
        for sign in (-1, 1):
            marker.face([(.021, -.057, 1.801), (.222, -.057, 1.801), (-.017, -.057, 1.801+.361*sign),
                         (-.219, -.057, 1.801+.361*sign)], "34363a", True)


def keep_right(f):
    f.box(0, 0, .093, .093, .03, 2.67, "777977", detail=True)
    f.face([(-.51, -.083, 1.61), (0, -.083, 2.12), (.51, -.083, 1.61), (0, -.083, 1.1)], "373633", True)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            x, y = (i-j)*.145, 1.61+(i+j)*.145
            f.wall(x-.071, x+.071, -.093, y-.071, y+.071, "f2a730", detail=True)
    for i in range(16):
        edge = [(.446*math.cos(t*math.pi/8), -.087, 2.48+.446*math.sin(t*math.pi/8)) for t in (i, i+1)]
        f.face([(0, -.087, 2.48), *edge], "22548a", True)
    f.face([(-.29, -.097, 2.67), (-.19, -.097, 2.77), (.167, -.097, 2.41), (.062, -.097, 2.31)], "f0ede0", True)
    f.face([(-.064, -.097, 2.26), (.244, -.097, 2.23), (.224, -.097, 2.56)], "f0ede0", True)


def canal_banks(world, line, streets, blocks):
    buildings = geo.STRtree([p for _, p, _ in blocks])
    for offset, start in ((-5.05, 15), (-25.65, 36)):
        bank = line.offset_curve(offset, quad_segs=2)
        for j in range(start, int(bank.length-7), 3):
            p, q = (complex(*bank.interpolate(t).coords[0]) for t in (j, j+3))
            f = Frame(world, p, (p-q)*1j)
            width = abs(q-p)
            area = bounds(f, -.13, width+.13, -.51, .51)
            if any(len(tree.query(area, predicate="intersects")) for tree in (streets, buildings)):
                continue
            world.wall(p, q, .015, .37, "716961", solid=True)
            world.slab(p, q, .31, .37, "a59b89", detail=True)
            f.box(0, 0, .14, .138, .37, 1.38, "634530", detail=True)
            f.box(0, 0, .19, .189, 1.38, 1.43, "916850", detail=True)
            for h in (.47, 1.21):
                world.wall(p, q, h, h+.079, "664533", detail=True)
                world.slab(p, q, .099, h+.079, "896249", detail=True)
            if j % 9 == 0:
                for x in (.53, 1.5, 2.47):
                    for side in (-1, 1):
                        for s in (-1, 1):
                            f.face([(x-.044, 0, .878+s*.34), (x+.044, 0, .878+s*.34),
                                    (x+side*.39+.044, 0, .878), (x+side*.39-.044, 0, .878)], "875538", True)
            else:
                for k in range(1, 10):
                    x = k*width/10
                    f.wall(x-.022, x+.022, 0, .53, 1.25, "644835", detail=True)
            if offset == -5.05 and j % 30 == 15:
                f.box(0, -.32, .29, .29, 0, .35, "958c7b", detail=True)
                f.box(0, -.32, .108, .105, .28, 3.47, "dbddd4")
                f.box(0, -.32, .34, .34, 3.44, 3.51, "615951", detail=True)
                f.box(0, -.32, .294, .296, 3.51, 3.96, "fff8db")
                f.box(0, -.32, .38, .38, 3.96, 4.04, "68655b", detail=True)
    f = Frame(world, 189.21+83.16j, -.94-.342j)
    for j in range(4):
        f.box(2.05, 4.27, 4.11, .54, .043+j*.19, .204+j*.19, ("8b5840", "7e807c")[j%2], detail=True)
        f.wall(.08, 4.04, 3.987, .061+j*.19, .093+j*.19, "543e32", detail=True)
    for x in (-.52, 4.77):
        traffic_cone(f, x, 3.63)


def garden_fence(world, line, occupied):
    fence = line.offset_curve(4.56, quad_segs=2)
    for j in range(28, 89, 3):
        p, q = (complex(*fence.interpolate(t).coords[0]) for t in (j, j+3))
        f = Frame(world, p, (q-p)*1j)
        width = abs(q-p)
        if len(occupied.query(bounds(f, -width, 0, -.15, .15), predicate="intersects")):
            continue
        f.wall(-width, 0, 0, .04, 1.11, "8eb39d" if j%4 else "81aa9a", solid=True, detail=True)
        world.slab(p, q, .068, 1.12, "b3c9ad", detail=True)
        f.box(0, 0, .083, .096, .02, 1.25, "807a67", detail=True)
        for k in range(20):
            x = -k*width/20
            f.wall(x-.039, x, -.017, .048, 1.108, "749689", detail=True)
        if j%4 == 0:
            plant(f, "Brush", -1.7, .26, 1.41)
