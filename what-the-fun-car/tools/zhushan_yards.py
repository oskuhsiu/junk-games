import csv
import math
from pathlib import Path
from random import Random

from shapely.geometry import Polygon

from zhushan_landmarks import Frame, turned


def view(world, nodes, n, heading):
    angle = math.radians(heading)
    return Frame(world, nodes[n][1], complex(math.sin(angle), -math.cos(angle)))


def bounds(frame, left, right, front, back):
    return Polygon([(p.real, p.imag) for p in (frame.point(left, front), frame.point(right, front),
                                              frame.point(right, back), frame.point(left, back))])


def garden(frame, x, z, width, length, color):
    frame.world.flat(bounds(frame, x-width/2, x+width/2, z-length/2, z+length/2), .025, color, "grain", 3.4)


def plant(frame, variety, x, z, scale):
    p = frame.point(x, z)
    angle = (x * 2.79 + z * 1.73) % math.tau
    frame.world.groves[variety][int(p.real // 64), int(p.imag // 64)].append([p.real, p.imag, scale, angle])


def crown(frame, rng, x, z, y, width, height, count=7):
    tones = ["243e21", "355332", "465f31", "375226", "557339"]
    directions = [math.tau * (j + rng.uniform(-.18, .18)) / count for j in range(count)]
    rings = []
    for size, level in ((.7, -.62), (1, .05), (.72, .71)):
        layer = []
        for t in directions:
            radius = size * width * rng.uniform(.85, 1.13)
            layer.append((x + radius * math.cos(t), z + radius * math.sin(t),
                          y + height * (level + rng.uniform(-.18, .12))))
        rings.append(layer)
    lower, middle, upper = rings
    for i, point in enumerate(middle):
        frame.face([lower[i-1], lower[i], (x, z, y - .84*height)], rng.choice(tones[:2]))
        frame.face([lower[i-1], lower[i], point, middle[i-1]], rng.choice(tones[:4]))
        frame.face([middle[i-1], point, upper[i], upper[i-1]], rng.choice(tones[1:]))
        frame.face([upper[i-1], upper[i], (x, z, y + height)], rng.choice(tones[2:]))
        for anchor in (upper[i], point):
            dx, dz = anchor[0] - x, anchor[1] - z
            shoulder = (anchor[0] - .29 * dz, anchor[1] + .29 * dx, anchor[2] - .18 * height)
            edge = (anchor[0] + .25 * dx, anchor[1] + .25 * dz, anchor[2] - .31 * height)
            tip = (edge[0] + .13 * dz, edge[1] - .13 * dx, edge[2] - rng.uniform(.12, .37)*height)
            frame.face([anchor, shoulder, edge], rng.choice(tones))
            frame.face([anchor, edge, tip], rng.choice(tones))


def foliage(world, name):
    world.prototype = name
    frame = Frame(world, 0j, 1)
    rng = Random(name)
    if name == "Canopy":
        frame.box(0, 0, .21, .22, 0, 3.25, "5f5240")
        for i in range(5):
            t = i * math.tau / 5
            x, z = math.cos(t) * 1.34, math.sin(t) * 1.34
            frame.face([(-.1, 0, 1.6), (0, .08, 2.25), (x, z, 3.55)], "695942")
            crown(frame, rng, x, z, rng.uniform(3.8, 4.5), 1.73, 1.52)
        crown(frame, rng, .2, .1, 5, 2.42, 1.39)
    elif name == "Brush":
        crown(frame, rng, 0, 0, .67, .88, .72, 5)
    elif name == "Hedge":
        for i in range(2):
            t = math.pi * i
            crown(frame, rng, .23 * math.cos(t), .24 * math.sin(t), .54 + i * .05, .57, .62)
    elif name == "Bamboo":
        for _ in range(4):
            x, z = rng.uniform(-.49, .49), rng.uniform(-.46, .46)
            lean, h = rng.uniform(-1.24, 1.24), rng.uniform(4.8, 6.24)
            color = rng.choice(["625a34", "536938", "324d2c"])
            frame.face([(x-.043, z, 0), (x+.043, z, 0), (x+lean+.025, z, h), (x+lean-.025, z, h)], color)
            frame.face([(x, z-.043, 0), (x, z+.043, 0), (x+lean, z+.025, h), (x+lean, z-.025, h)], color)
            for i in range(5):
                y = h * (.29 + i * .145)
                u = x + lean * y / h
                t = rng.uniform(0, math.tau)
                a, b = math.cos(t) * 1.29, math.sin(t) * 1.29
                frame.face([(u, z, y), (u, z, y+.18), (u+a, z+b, y+.41)], "4a5728")
                for j in range(8):
                    k = j * .12
                    stem = u + a*k, z + b*k, y + .41*k
                    side = .22 if j % 2 else -.22
                    tip = stem[0] + a*.39-b*side, stem[1] + b*.39+a*side, stem[2] - rng.uniform(.38, .9)
                    frame.face([stem, (stem[0]+a*.21, stem[1]+b*.21, stem[2]+.14), tip],
                               rng.choice(["38542c", "466333", "6e8a46", "718842", "2d4822"]))
    elif name == "Weeds":
        for i in range(28):
            x, z = rng.uniform(-.58, .58), rng.uniform(-.58, .58)
            t = rng.uniform(0, math.tau)
            u, v = math.cos(t), math.sin(t)
            frame.face([(x-.075*v, z+.075*u, 0), (x+.075*v, z-.075*u, 0),
                        (x+.34*u, z+.34*v, rng.uniform(.27, .92))], rng.choice(["5f853f", "536529", "92a14a", "48672c"]))


def planter(frame, x, z, size):
    foot = frame.turn(x, z)
    top = size * .92
    for j in range(8):
        t, u = j*math.pi/4, (j+1)*math.pi/4
        end = [(math.cos(r)*size*.46, math.sin(r)*size*.46, top) for r in (u, t)]
        start = [(math.cos(r)*size*.31, math.sin(r)*size*.31, .01) for r in (t, u)]
        foot.face([*start, *end], "a66040", True)
        foot.face([*end, (0, 0, top)], "513d26", True)
        for k in (1, 1.52):
            p = (math.cos(t)*size*.39, math.sin(t)*size*.39, top+size*k*.75)
            q = (math.cos(t+.27)*size*.41, math.sin(t+.27)*size*.41, top+size*k*.74)
            tip = (math.cos(t)*size*.79, math.sin(t)*size*.79, top+.39*size*k)
            foot.face([(0, 0, top), p, q], "406632", True)
            foot.face([p, q, tip], "70983d", True)


def hatchback(frame, paint, van=False, pickup=False):
    def panel(y, width, rear, front, inset):
        return [(u, v, y) for u, v in [(-width+inset, rear), (width-inset, rear), (width, rear+inset),
                                    (width, front-inset), (width-inset, front), (-width+inset, front),
                                    (-width, front-inset), (-width, rear+inset)]]

    def loft(a, b, palette, solid=False):
        for i in range(8):
            frame.face([a[i-1], a[i], b[i], b[i-1]], palette[i % len(palette)], True, solid)

    roof = 1.85 if van or pickup else 1.54
    rocker = panel(.26, .773, -1.91, 1.88, .165)
    bumper = panel(.40, .868, -2, 2, .193)
    sides = panel(.76, .874, -1.967, 1.961, .18)
    base = panel(.91, .831, -1.89, 1.93, .196)
    loft(rocker, bumper, ["353a3b"])
    loft(bumper, sides, [paint], True)
    loft(sides, base, [paint])
    rear = .28 if pickup else -1.91
    hood = 1.92 if pickup else 1.67
    rim = panel(.91, .831, rear, hood, .19)
    glass = panel(roof-.104, .73, rear+.06 if pickup else (-1.70 if van else -1.49),
                  1.59 if pickup else (1.06 if van else .84), .139)
    cap = panel(roof-.045, .719, glass[0][1]+.05, glass[4][1]-.05, .152)
    loft(rim, glass, [paint, "26343c", paint, "384449", paint, "344147", paint, "30383b"])
    loft(glass, cap, [paint])
    for i in range(8):
        frame.face([cap[i-1], cap[i], (0, (cap[0][1]+cap[4][1])*.5, roof)], paint, True)
    if paint == "ca993a":
        frame.box(0, -.3, 1.32, 2.67, roof-.033, roof+.051, "34795e", detail=True)
        for sign in (-1, 1):
            frame.face([(sign*.871, -1.71, .36), (sign*.871, 1.71, .36), (sign*.889, 1.71, .521),
                        (sign*.889, -1.71, .521)], "37755e", True)
    if pickup:
        frame.box(0, -.83, 1.6, 2.2, .86, .93, "293446", detail=True)
        frame.box(0, -1.936, 1.68, .084, .77, 1.29, paint, detail=True)
        frame.box(0, -.85, 1.49, 2.1, 1.54, 1.66, "213048", detail=True)
        for i in range(6):
            frame.wall(-.77, .77, -1.986, .79+i*.08, .808+i*.08, "48618d", detail=True)
    else:
        frame.face([base[4], base[5], rim[5], rim[4]], paint, True)
        frame.box(0, -1.89, 1.39, .12, .8, .906, paint, detail=True)
        frame.wall(-.196, .196, -1.968, .817, .863, "9ba2a2", detail=True)
        frame.wall(-.36, .36, glass[0][1]-.033, roof-.106, roof-.072, "a42525", detail=True)
    for sign in (-1, 1):
        if pickup:
            frame.box(sign*.81, -.84, .082, 2.25, .8, 1.29, paint, detail=True)
            for z in (-1.87, .18):
                frame.box(sign*.73, z, .045, .046, 1.24, 1.64, "6c797a", detail=True)
        else:
            for z in (-.45, -1.18):
                frame.face([(sign*.845, z, .89), (sign*.845, z+.071, .89),
                            (sign*.739, z+.096, roof-.091), (sign*.739, z, roof-.091)], "1e2528", True)
                frame.box(sign*.867, z+.16, .037, .18, .769, .805, "b7b7ac", detail=True)
        frame.box(sign*.84, 1.21, .21, .19, .95, 1.08, paint, detail=True)
        frame.box(sign*.622, -1.957, .34, .107, .658, .821, "af2723", detail=True)
        frame.wall(sign*.74, sign*.56, -2.017, .722, .754, "fbcbb2", detail=True)
        frame.box(sign*.61, 1.96, .36, .1, .606, .776, "f5eddd", detail=True)
        for hub in (-1.24, 1.25):
            for k in range(10):
                a, b = math.tau*k/10, math.tau*(k+1)/10
                p = [(sign*.884, hub+.315*math.cos(t), .326+.315*math.sin(t)) for t in (a, b)]
                frame.face([*p, (sign*.884, hub, .326)], "202323", True)
                frame.face([*p, (sign*.62, p[1][1], p[1][2]), (sign*.62, p[0][1], p[0][2])], "1f2222", True)
                frame.face([(sign*.891, hub+.189*math.cos(t), .326+.189*math.sin(t)) for t in (a, b)]
                           +[(sign*.891, hub, .326)], "9d9d96" if k%2 else "777978", True)
    frame.wall(-.24, .24, -2.017, .455, .596, "e3e1dc", detail=True)
    frame.wall(-.45, .45, 2.009, .408, .626, "292c30", detail=True)


def scooter(frame, paint):
    for hub in (-.57, .57):
        for k in range(8):
            t, u = k * math.pi / 4, (k+1) * math.pi / 4
            rim = [(hub + .235 * math.cos(angle), .25 + .235 * math.sin(angle)) for angle in (t, u)]
            frame.face([(x, v, h) for x, (v, h) in zip([-.085, -.085, .085, .085], rim+rim[::-1])], "202321", True)
            for x in (-.085, .085):
                frame.face([(x, v, h) for v, h in rim]+[(x, hub, .25)], "272929", True)
                frame.face([(x*1.07, hub+.135*math.cos(a), .25+.135*math.sin(a)) for a in (t, u)]+[(x*1.07, hub, .25)], "8c8e8a", True)
    frame.box(0, -.38, .5, .85, .38, .72, paint, detail=True)
    frame.box(0, -.39, .48, .77, .72, .82, "292b2c", detail=True)
    frame.wall(-.18, .18, -.817, .49, .64, "b32b26", detail=True)
    frame.wall(-.11, .11, -.83, .29, .42, "eee9dd", detail=True)
    frame.box(0, .23, .43, .58, .35, .43, "333738", detail=True)
    frame.box(0, .47, .37, .15, .43, 1.07, paint, detail=True)
    frame.box(0, .46, .84, .084, 1.04, 1.1, "272628", detail=True)
    for side in (-1, 1):
        frame.wall(side*.28, side*.30, .44, 1.08, 1.29, "292d33", detail=True)
        frame.box(side*.29, .44, .16, .064, 1.27, 1.37, "839394", detail=True)


def mesh_fence(f, start, end, z, height):
    count = math.ceil((end-start)/2.1)
    for i in range(count+1):
        x = start+(end-start)*i/count
        f.box(x, z, .042, .042, 0, height+.06, "696d66", True)
    for y in (.07, height):
        f.wall(start, end, z, y, y+.028, "959992", detail=True)
    for i in range(1, math.ceil((end-start+height)/.239)):
        x = start+i*.239
        a, b = min(x, end), max(x-height, start)
        for low, high in ((x-a, x-b), (height-x+a, height-x+b)):
            f.face([(a, z, low), (a, z, low+.013), (b, z, high+.013), (b, z, high)], "7f827b", True)


def canvas_parking(f, count):
    for i in range(count):
        x = i*2.86
        shade = ("394236", "363d43", "484c3f", "2c3336")[i%4]
        for j in range(6):
            a, b = x+j*.478, x+(j+1)*.478
            y, h = [1.96+.391*math.sin(k*math.pi/6) for k in (j, j+1)]
            f.face([(a, 0, y), (a, 5.13, y), (b, 5.13, h), (b, 0, h)], shade)
            f.face([(a, 0, y), (b, 0, h), (b, 0, h-.12), (a, 0, y-.12)], "262b2e", True)
            f.face([(a, -.011, y), (b, -.011, h), (b, -.011, h-.036), (a, -.011, y-.036)], "939a90", True)
        for u in (x, x+2.86):
            f.box(u, 0, .051, .051, 0, 1.96, "828881", True)
        f.wall(x, x+2.86, 5.13, .08, 2.21, "303633", True)
        if i in (1, 3):
            hatchback(f.turn(x+1.43, 2.35, -1), "aeb0b1" if i == 1 else "423b39")
    for x in (0, count*2.86):
        f.box(x, 2.58, .051, 5.14, .03, 1.96, "495042", True)


def dali_yards(world, nodes):
    f = view(world, nodes, 264, 157)
    frame = f.turn(-1.83, 6.15)
    garden(frame, -16.3, 3.66, 33.9, 11.45, "846653")
    frame.box(-16.45, 4.24, 33.31, 9.24, .021, .27, "9d978b", True)
    frame.box(-16.45, 8.24, 33.31, .27, .26, 3.26, "766f66", True)
    for j in range(8):
        x = -j*4.68
        frame.box(x, .073, .51, .63, .24, 3.38, "b4ae9f", True)
        frame.box(x, 4.09, .42, .47, .24, 3.38, "a6a196", True)
        if j == 7:
            break
        frame.wall(x-4.44, x-.23, 7.95, .31, 3.22, "756e66" if j%2 else "504d4a")
        for dz in (1.23, 2.29, 3.15):
            frame.box(x-1.91, dz, 2.2, .79, .28, .58+dz*.14, "71665a" if j%2 else "8e8880", detail=True)
    frame.box(-16.34, 3.91, 33.51, 9.35, 3.32, 16.14, "867d71")
    for face, length, color in ((frame.turn(.33, -.84), 33.47, "a49a90"),
                                (frame.turn(.42, 8.72, -1j), 9.58, "497969")):
        face.wall(-length, 0, 0, 3.33, 16.41, color)
        panels = round(length/2.1)
        for k in range(panels+1):
            x = -k*length/panels
            face.box(x, -.053, .045, .046, 3.16, 16.52, "656259", detail=True)
            if k == panels:
                break
            face.box(x-.14, -.04, .067, .14, 3.07, 3.34, "805d46", detail=True)
            for j in range(9):
                h = 3.58+j*1.37
                for u in (x-.34, x-.98, x-1.64):
                    face.wall(u, u+.087, -.023, h, h+.108, "635f59", detail=True)
        for k in range(9):
            h = 3.25+k*1.42
            face.wall(-length, 0, -.077, h, h+.035, "5c6259", detail=True)
        face.wall(-length, 0, -.08, 15.71, 17.25, "3d7866")
    frame.box(.021, 4.36, .16, 8.15, .31, 3.38, "68877b", True)
    f.box(8.44, 5.31, 15.65, .122, 0, 2.24, "c2c0b8", True)
    for j in range(99):
        x = .68+j*.157
        f.wall(x, x+.051, 5.23, .09, 2.24, "969890", detail=True)
    across = view(world, nodes, 264, 337)
    mesh_fence(across, 10.74, 34.91, 5.92, 1.41)
    for x, color in ((14.75, "2e4567"), (20.69, "c3bfae"), (25.31, "8a9092")):
        hatchback(across.turn(x, 4.37, 1j), color)
    lot = view(world, nodes, 10, 355)
    garden(lot, 3.42, 11.66, 27.41, 15.1, "817b70")
    canvas_parking(lot.turn(2.76, 5.03), 4)
    canvas_parking(lot.turn(-6.58, 12.99), 4)
    mesh_fence(lot, -10.18, -2, 4.2, 1.07)
    mesh_fence(lot, 1.92, 12.56, 4.21, 1.07)
    for x in (-8.43, -6.26, -3.13, 15.31):
        plant(lot, "Brush", x, 6.91, 1.46)
    for x in (-11.12, 1.83, 5.1, 9.3, 15.2):
        plant(lot, "Canopy", x, 19.33, 1.66)
    for i in range(4):
        planter(lot, 8.24+i*.59, 3.76, .45+.12*math.sin(i))
    fence = view(world, nodes, 11, 210)
    fence.box(-1.68, 7.13, 16.84, .14, .025, 1.34, "b5b6ae", True)
    for i in range(103):
        x = -10.06+i*.164
        fence.wall(x, x+.031, 7.052, .025, 1.34, "8b8e88", detail=True)
    fence.box(-18.23, 7.13, 16.25, .13, .022, .23, "7e7568", True)
    fence.wall(-26.35, -10.11, 7.12, 1.23, 1.29, "605a51")
    for i in range(83):
        x = -26.34+i*.197
        fence.wall(x, x+.032, 7.12, .22, 1.27, "514d46", detail=True)
    for i in range(8):
        plant(fence, "Canopy", -25+i*4.31, 9.74+.75*math.sin(i), 1.41+.14*math.cos(i))
    return [bounds(f, -35.1, -.24, 3.98, 15.54), bounds(f, .59, 16.27, 5.11, 5.41),
            bounds(across, 10.61, 35.11, 3.12, 6.03), bounds(lot, -10.41, 17.31, 3.53, 20.31),
            bounds(fence, -26.35, 6.76, 7.01, 10.94)]


def double_gate(wall, center):
    for side in (-1, 1):
        leaf = wall.turn(center+side*2.78, .06, 1+.35j*side)
        for y in (.17, .43, 1.62):
            leaf.wall(0, -2.65*side, 0, y, y+.057, "4b4845")
        for j in range(15):
            x = -side*(.1+j*.18)
            leaf.wall(x, x+.046, 0, .17, 1.93-.012*j, "343831", detail=True)
        for i in range(12):
            ring = [(r*math.cos(t)-side*2, -.04, 1+r*math.sin(t))
                    for t, r in ((i*math.pi/6, .52), ((i+1)*math.pi/6, .52),
                                 ((i+1)*math.pi/6, .46), (i*math.pi/6, .46))]
            leaf.face(ring, "948458", True)


def residential_gates(world, nodes):
    f = view(world, nodes, 228, 134)
    wall = f.turn(0, 14.24, 1-.446j)
    for a, b in ((-17.21, -4.04), (1.96, 13.87)):
        wall.box((a+b)/2, 0, b-a, .23, .02, 1.82, "c3ae85", True)
        wall.box((a+b)/2, 0, b-a, .32, 1.82, 1.91, "a59981", detail=True)
        for i in range(9):
            y = .17+i*.185
            wall.wall(a, b, -.129, y, y+.019, "a6906f", detail=True)
            for j in range(int(b-a)):
                x = a+.15+j+.43*(i%2)
                wall.wall(x, x+.022, -.128, y, y+.185, "ad9979", detail=True)
        for x in (a, b):
            wall.box(x, 0, .46, .45, 0, 2.07, "89867e", True)
            wall.box(x, 0, .54, .55, 2.06, 2.19, "a9a697", detail=True)
            turned(wall, x, 0, [(2.19, .091, "c2bfaf"), (2.31, .176, "e1dccd"),
                                (2.44, .11, "d2cbb9"), (2.49, 0, "e4dfd1")])
        for j in range(5):
            plant(wall, "Hedge", a+1.06+j*2.47, 2.51, 2.17+.13*math.cos(j))
    double_gate(wall, -1.04)
    for offset in (-2.02, 2.02):
        world.slab(wall.point(-17.23, -3.12+offset), wall.point(14.39, -3.12+offset),
                   .106, .023, "c45249", kind="paint")
    gravel = Polygon([(p.real, p.imag) for p in (f.point(-8.41, 3.14), f.point(11.65, 3.14), f.point(11.65, 13.27))])
    world.flat(gravel, .025, "a79d87", "grain", 2.4)
    world.slab(f.point(-8.32, 2.91), f.point(11.8, 2.91), .111, .023, "c05447", kind="paint")
    for x in (5.11, 7.43, 8.18, 10.73):
        plant(f, "Weeds", x, 4.13+.26*x, 1.04)
    row = view(world, nodes, 228, 314)
    for x in (11.96, 17.6):
        row.box(x, 4.46, 4.92, .21, .03, 1.31, "c6b798", True)
        row.box(x, 4.46, 4.98, .29, 1.3, 1.39, "e1d7c4", detail=True)
        for j in range(34):
            u = x-2.4+j*.146
            row.wall(u, u+.024, 4.42, 1.38, 1.84, "716c5d", detail=True)
        row.wall(x-2.41, x+2.41, 4.42, 1.82, 1.86, "97978a", detail=True)
        plant(row, "Hedge", x+.69, 6.69, 1.76)
    f = view(world, nodes, 83, 39)
    side = f.turn(-.62, 5.41, .43-1j)
    side.box(3.13, 0, 6.52, .18, .025, 1.27, "92918c", True)
    side.box(3.13, 0, 6.58, .26, 1.26, 1.32, "ada9a1", detail=True)
    for j in range(10):
        side.wall(-.12, 6.37, .094, .1+j*.119, .114+j*.119, "6f7273", detail=True)
    for x in (-4.99, -.62):
        f.box(x, 5.41, .52, .49, .025, 1.69, "a9a8a5", True)
        for k in range(4):
            u = x-.19+k*.124
            f.wall(u, u+.012, 5.151, .032, 1.68, "75716f", detail=True)
        f.box(x, 5.41, .55, .52, 1.69, 1.76, "cac6b9", detail=True)
        for y, h, width, color in ((1.76, 1.89, .111, "464743"), (1.89, 2.17, .193, "e6dfbd"),
                                   (2.17, 2.24, .247, "444741"), (2.24, 2.35, .096, "575855")):
            f.box(x, 5.41, width, width, y, h, color, detail=True)
    turned(f, -.39, 4.71, [(.015, .22, "346699"), (.23, .242, "508abd"), (.261, .244, "3263a1"),
                         (.68, .227, "305587"), (.713, .248, "5487b9"), (.74, .249, "578acf"), (.743, 0, "4673b2")], 10)
    for x in (-4.12, -3.72):
        planter(f, x, 5.97, .43)
    villa = view(world, nodes, 61, 41)
    low = villa.turn(4.29, 5.27, 1j)
    garden(low, -1.99, 1.19, 4.18, 2.48, "78884d")
    low.box(-2.03, 0, 4.12, .21, .03, .56, "736f67", True)
    for x in (-4.04, -2.03, -.02):
        low.box(x, 0, .27, .28, 0, 1.16, "918c82", True)
        low.box(x, 0, .33, .33, 1.16, 1.23, "a8aa9f", detail=True)
    for y in (.61, 1.04):
        low.wall(-4.03, 0, 0, y, y+.049, "a4a7a1", detail=True)
    for i in range(23):
        x = -3.91+i*.172
        low.wall(x, x+.032, 0, .56, 1.05, "949992", detail=True)
    plant(low, "Hedge", -1.52, 1.33, 1.34)
    bank = view(world, nodes, 174, 43).turn(8.76, 6.51)
    bank.box(13.45, 0, 26.9, .28, 0, 1.41, "985446", True)
    for y in (.08, 1.39):
        bank.box(13.45, 0, 26.91, .41, y, y+.133, "cac5b8", detail=True)
    for k in range(10):
        x = k*2.97
        bank.box(x, 0, .125, .151, 1.39, 2.57, "838984", detail=True)
        plant(bank, "Canopy", x+.84, 3.58+.47*math.cos(k), 1.34+.21*math.sin(k))
    for y in (1.78, 2.13, 2.51):
        bank.wall(0, 26.73, 0, y, y+.043, "a1a5a1", detail=True)
    for i in range(11):
        x = 1.41*i
        bank.wall(x, x+1.42, -.151, .16, 1.39, "557579" if i%3 else "456985", detail=True)
        for j, color in enumerate(("7598b1", "b8c57c", "759879")):
            y = .79-j*.23
            bank.face([(x, -.172-j*.014, .13), (x+1.41, -.172-j*.014, .13),
                       (x+1.41, -.172-j*.014, y+.19*math.sin(i+j+1)),
                       (x, -.172-j*.014, y+.19*math.sin(i+j))], color, True)
    for x, paint in ((2.27, "373a3c"), (3.39, "572d30"), (4.21, "aea698")):
        scooter(bank.turn(x, -1.18, -.94+.21j), paint)
    return [bounds(bank, -.22, 27.16, -2.09, 5.73), bounds(wall, -17.53, 14.12, -.31, 2.64),
            gravel, bounds(row, 9.38, 20.11, 4.21, 6.87),
            bounds(f, -5.27, -.15, 4.42, 5.72), bounds(side, -.16, 6.48, -.12, .16),
            bounds(low, -4.19, .21, -.2, 2.52)]


def curb_details(world, nodes):
    areas = [bounds(view(world, nodes, 107, 330), -7, 6, 1.72, 7)]
    corner_stores(world, nodes)
    areas.extend(market_lanes(world, nodes))
    areas.extend(side_lanes(world, nodes))
    areas.extend(street_fronts(world, nodes))
    areas.extend(dali_yards(world, nodes))
    areas.extend(residential_gates(world, nodes))
    lane = view(world, nodes, 99, 239)
    for sign in (-1, 1):
        for i in range(2):
            z = 4.5 + i * 6.2
            p = lane.point(sign * 3.12, z)
            middle = lane.point(0, z + 1.6)
            world.face([(p.real, 6.8, p.imag), (middle.real, 6.47, middle.imag),
                        (middle.real, 6.50, middle.imag), (p.real, 6.83, p.imag)], "34322d", detail=True)
        for i in range(9):
            planter(lane, sign*(2.92+i*.06), 4.3 + i*3.6, .3 if i%2 else .56)
    for i, (x, z) in enumerate([(-2.63, 8.1), (-2.83, 14.1), (2.94, 12.2), (3.19, 18.3), (-3.22, 21)]):
        scooter(lane.turn(x, z, complex(1, .21)), ["b4b6ae", "30373b", "635964", "41413e", "a5a9ad"][i])
    for x, z, h in [(-2.91, 5, .53), (-2.66, 5.7, .82), (-2.73, 6.1, .63)]:
        lane.box(x, z, .49, .43, .05, h, "a2825c", detail=True)
        lane.box(x, z, .08, .46, h, h+.023, "ceb07d", detail=True)
    rear = lane.turn(5.17, 45.49, complex(1, .549))
    for x in (-13, -9, -6, -2.1):
        rear.wall(x-.94, x+.94, -.04, 5.36, 7.02, "424743", detail=True)
        for i in range(7):
            u = x-.83+i*.27
            rear.wall(u, u+.058, -.10, 5.36, 7.02, "998e7b", detail=True)
        rear.box(x, -.07, 2.17, .36, 5.2, 5.38, "c0b69e", detail=True)
    rear.box(-7, -.45, 14.18, 1.15, 3.4, 3.62, "745245", detail=True)
    rear.wall(-14, .1, -.08, 3.64, 3.84, "c8b99b", detail=True)
    for x in (-2.6, -6.6, -10.6):
        rear.wall(x-1.61, x+1.61, -.035, .11, 3.34, "504843", detail=True)
        rear.wall(x-.13, x+.13, -.062, .11, 3.34, "958c7f", detail=True)
    reverse = view(world, nodes, 99, 59)
    for i in range(14):
        a, b = math.pi * i / 14, math.pi * (i+1) / 14
        x, z = 2.5+3.7*math.cos(a), 2.5+3.7*math.cos(b)
        y, w = 4.1+1.77*math.sin(a), 4.1+1.77*math.sin(b)
        reverse.face([(x, 25.8, 4.08), (z, 25.8, 4.08), (z, 25.8, w), (x, 25.8, y)], "c3b99e")
        reverse.face([(x, 25.55, y), (z, 25.55, w), (z, 27.4, w), (x, 27.4, y)], "73433a")
    reverse.wall(-1.2, 6.2, 26, .05, 4.1, "434442", True)
    for i in range(10):
        reverse.wall(-1.2, 6.2, 25.95, 3+i*.11, 3.08+i*.11, "a19d90", detail=True)
    for s in (-1, 1):
        reverse.box(2.5+s*3.55, 26.1, .32, .4, 0, 4.24, "e3dfce", True)
    areas.extend((bounds(lane, -4, 4, 2.9, 37), bounds(reverse, -3, 7, 2.9, 27)))
    row = view(world, nodes, 163, 273)
    hatchback(row.turn(-3.5, 7.02, complex(1, .044)), "b8b4a8", True)
    hatchback(row.turn(1.18, 7.42), "525557")
    scooter(row.turn(5.37, 6.41, complex(1, .42)), "6e7469")
    scooter(row.turn(6.72, 6.71, complex(1, .13)), "393a3d")
    planter(row, -1.07, 4.83, .52)
    row.box(-1.03, 4.12, .23, .23, 0, 9.3, "858278", True)
    for j in range(4):
        row.box(-1.03, 4.12, .242, .242, .36+j*.42, .54+j*.42, "d4a638", detail=True)
    planter(row, 4.13, 5.23, .53)
    areas.append(bounds(row, -6.1, 7.9, 3.05, 11.1))
    driveway = view(world, nodes, 28, 332)
    hatchback(driveway.turn(-3.28, 6.6, complex(1, -.1)), "72757a")
    hatchback(driveway.turn(4.14, 11.4, complex(1, -.14)), "254779", pickup=True)
    scooter(driveway.turn(2.98, 8.62, complex(.89, -.35)), "293235")
    driveway.box(7.75, 13.8, .22, 16.2, 0, 2.22, "748c7e", True)
    plant(driveway, "Canopy", 5.5, 9.8, 1.56)
    for i in range(8):
        plant(driveway, "Hedge", 6.98+.45*math.sin(i*3), 6.6+i*1.1, 1.42)
    garden(driveway, 0, 13.1, 17, 17.6, "877d6a")
    for z in range(9, 22, 3):
        planter(driveway, 1.2, z, .43)
    areas.append(bounds(driveway, -11, 9, 3.9, 23))
    shed = view(world, nodes, 14, 149)
    for side in (shed.turn(6.421, 4.81, -1j), shed.turn(4.389, 8.89, 1j)):
        side.box(2.04, .085, 4.08, .17, .08, 3.17, "cec589", detail=True)
        side.box(2.04, 0, 4.44, .41, 3.14, 3.24, "8c482b", detail=True)
        for i in range(29):
            side.wall(.141*i, .141*i+.025, -.018, .13, 3.17, "ad9968", detail=True)
        for u in (1, 3.11):
            side.wall(u-.48, u+.48, -.046, 1.01, 2.07, "515a48", detail=True)
            for i in range(7):
                q = u-.48+.157*i
                side.wall(q, q+.039, -.089, 1.01, 2.07, "bfc3ae", detail=True)
            for y in [1.08, 1.53, 2.02]:
                side.wall(u-.49, u+.5, -.086, y, y+.035, "c8c6af", detail=True)
    shed.wall(5.04, 9.16, 9.98, .064, 9.53, "d9dcda", detail=True)
    shed.box(7.09, 10.18, 4.27, .58, 9.38, 9.61, "cbc6b7", detail=True)
    shed.box(9.17, 11.94, .16, 3.85, 3.51, 3.71, "bdb2a0", detail=True)
    for x in (-3.92, 4.29):
        for i in range(3):
            z = 9.90 + i * 11.6
            shed.box(x, z, .107, .095, .02, 4.91, "777667", detail=True)
            if i:
                suspended_line(shed, (x, z - 11.6, 4.87), (x, z, 4.87), .48, .03)
    for x, z in ((-5.33, 33.8), (6.31, 35.8), (12.8, 26.6), (11.85, 24.3)):
        plant(shed, "Canopy", x, z, 1.09)
    for j in range(12):
        if j%3:
            planter(shed, 11.96+j*.5, 1.2+j*1.3, .55 if j%2 else .37)
    for x, z in [(-3.9, 6), (-3.87, 9.4), (4.15, 6.3), (6.61, 6.2), (6.81, 7.2)]:
        plant(shed, "Hedge", x, z, 1.24)
    hatchback(shed.turn(4.85, 2.47, complex(1, .29)), "dcddd8")
    hatchback(shed.turn(10.72, 14.85, complex(-1, -.26)), "b9c1be", True)
    for z in (2.18, 3.48):
        shed.box(6.63, z, .36, .36, 0, .053, "84644a", detail=True)
        for j in range(6):
            a, b = j*math.pi/3, (j+1)*math.pi/3
            shed.face([(6.63+.167*math.cos(t), z+.167*math.sin(t), .053) for t in (a, b)]+[(6.63, z, .61)], "d0774c", True)
    shed.box(3.7, 4.55, .19, .19, 0, 8.5, "807f78", True)
    shed.box(-3.57, 4.55, .19, .19, 0, 7.6, "807f78", True)
    shed.box(14.68, 4.55, .12, .115, .4, 6.14, "77685e", detail=True)
    shed.box(14.73, 4.566, 1.14, .085, 5.83, 5.91, "6a6761", detail=True)
    for j in range(3):
        v = 4.61+j*.59
        for a, b in [(-3.57, 3.7), (3.7, 14.68)]:
            m = (a+b)*.5
            shed.face([(a, 4.55, v), (m, 4.55, v-.52), (m, 4.55, v-.49), (a, 4.55, v+.03)], "292b31", True)
            shed.face([(b, 4.55, v), (m, 4.55, v-.52), (m, 4.55, v-.49), (b, 4.55, v+.03)], "292b31", True)
    areas.append(bounds(shed, -8, 17, .22, 31))
    market = view(world, nodes, 2, 320)
    covered_passage(market)
    for x in [-2.88, 2.74]:
        market.box(x, 6.15, .32, .3, 0, 3.65, "999483", True)
    market.box(-.27, 6.24, 6.39, .26, 3.22, 3.57, "716954", detail=True)
    for j in range(11):
        a, b = -1.48+j*.423, -1.48+(j+1)*.423
        market.face([(a, 5.78, 3.4), (b, 5.78, 3.4), (b, 4.61, 2.85), (a, 4.61, 2.85)], "43c5c6", True)
        market.face([(a, 4.61, 2.85), (b, 4.61, 2.85), (b, 4.61, 2.51), ((a+b)/2, 4.61, 2.42)], "36b1b9", True)
        market.face([(a, 4.61, 2.85), ((a+b)/2, 4.61, 2.42), (a, 4.61, 2.51)], "36b1b9", True)
    hatchback(market.turn(1.319, 6.95, complex(1, -.04)), "dedfda")
    scooter(market.turn(-2.21, 4.81, complex(.75, -.73)), "38403d")
    for x in (-4.31, -3.68, -3.19):
        planter(market, x, 5.27, .6)
        market.wall(x-.035, x+.035, 5.31, 2.79, 3.63, "535047", detail=True)
        market.box(x, 5.31, .36, .34, 2.64, 2.95, "785342", detail=True)
        for j in range(8):
            market.face([(x-.16, 5.25, 2.92), (x+.16, 5.25, 2.91),
                         (x+.47*math.cos(j*.78), 5.32+.41*math.sin(j*.78), 2.28+.3*math.sin(j))], "678245", True)
    for x in [-2.76, -2.3, -1.93]:
        planter(market, x, 5.37, .65)
    market.box(-1.71, 6.5, .17, .17, 0, 10.1, "78675a", True)
    for j in range(4):
        y = 3.7+j*.18
        market.face([(-6.2, 5.73, y+.41), (-1.68, 5.81, y), (-1.68, 5.81, y+.04), (-6.2, 5.73, y+.45)], "41403c", True)
    for i in range(7):
        for side in (-1, 1):
            plant(market, "Hedge", side*3.14-1.17, 18.5+i*1.81, 1.66)
            if i%2:
                plant(market, "Canopy", side*4.42-1.36, 18.42+i*2.21, 1.17)
    areas.append(bounds(market, -9, 12, 4.54, 16))
    gate = view(world, nodes, 166, 300)
    hatchback(gate.turn(1.21, 6.47, complex(1, -.116)), "adaaa1", True)
    for x in [-4.82, -4.0, 3.66]:
        planter(gate, x, 4.1, .48)
    areas.append(bounds(gate, -7, 6, 3.8, 11))
    snack = view(world, nodes, 148, 238)
    scooter(snack.turn(.27, 3.29, complex(.04, -1)), "952434")
    snack.box(-2.26, 3.46, .19, .21, 0, 8.28, "817b74", True)
    for j in range(3):
        snack.wall(-2.36, -2.16, 3.348, j*.39+.12, j*.39+.31, "d1a54b", detail=True)
    for j in range(12):
        a, b = j*math.pi/6, (j+1)*math.pi/6
        outer = [(-2.1+.229*math.cos(t), 3.235, 2.23+.229*math.sin(t)) for t in (a, b)]
        inner = [(-2.1+.169*math.cos(t), 3.23, 2.23+.169*math.sin(t)) for t in (a, b)]
        snack.face(outer+inner[::-1], "a94335", True)
        snack.face(inner+[(-2.1, 3.23, 2.23)], "dfdbca", True)
    snack.wall(-2.22, -1.98, 3.19, 2.161, 2.253, "323537", detail=True)
    snack.wall(-2.17, -2.03, 3.19, 2.25, 2.29, "323537", detail=True)
    areas.append(bounds(snack, -3.5, 4, 3.06, 7))
    return areas


def painted_fence(frame, start, end, setback):
    count = round((end-start)/2.6)
    step = (end-start)/count
    frame.box((start+end)/2, setback, end-start, .23, 0, .4, "998e7a", True)
    for i in range(count):
        x = start + i*step
        frame.box(x, setback, .31, .4, 0, 1.34, "dbd1bd", True)
        for j in range(4):
            frame.wall(x-.15, x+.15, setback-.216, j*.32+.26, j*.32+.274, "937e6b", detail=True)
        tint = ["a96e52", "ce9347", "bd5445", "b9a058", "5a8a91", "547648"][i%6]
        for y in [.433, 1.185]:
            frame.box(x+step*.5, setback, step, .17, y, y+.09, tint, detail=True)
        for j in range(10):
            at = x + (j+1)*step/11
            frame.wall(at-.051, at+.051, setback-.084, .5, 1.2, tint, detail=True)


def tank(frame, x, z, base):
    for i in range(12):
        a, b = i*math.pi/6, (i+1)*math.pi/6
        for y, dy, color in [(0, 1.21, "a0adb1"), (.07, .06, "637272"), (.53, .052, "758180"), (1.17, .11, "c6c9bc")]:
            r = .62 if y == 0 else .64
            points = [(x+r*math.cos(t), z+r*math.sin(t), base+h) for t, h in [(a, y), (b, y), (b, y+dy), (a, y+dy)]]
            frame.face(points, color, True)
        frame.face([(x+.62*math.cos(t), z+.62*math.sin(t), base+1.28) for t in (a, b)]+[(x, z, base+1.39)], "c6c9bb", True)


def planted_sites(world, nodes):
    rng = Random(234)
    areas = walled_gardens(world, nodes)
    areas.extend(roadside_fields(world, nodes))
    areas.extend(grassy_shoulders(world, nodes))
    areas.extend(approaches(world, nodes))
    f = view(world, nodes, 234, 42)
    garden(f, -3.4, 13.8, 22, 17.4, "766451")
    for i in range(51):
        x = rng.uniform(-9, 4.8)
        z = rng.uniform(6.38, 19.6)
        plant(f, "Bamboo", x, z, rng.uniform(.85, 1.53))
        if z > 12 and i%3 == 0:
            plant(f, "Hedge", x, z, rng.uniform(1.2, 2.1))
    for i in range(36):
        plant(f, "Weeds", rng.uniform(-12, 5.91), rng.uniform(5.7, 10.7), rng.uniform(.25, .71))
    for _ in range(122):
        x, z = rng.uniform(-9.5, 6.21), rng.uniform(5.14, 11.39)
        f.face([(x-.04, z, .029), (x+.19, z+.034, .033), (x+.04, z+.27, .038)],
               rng.choice(["978568", "70593c", "655847", "546044"]), True)
    f.box(7.28, 11.8, 1.2, 10, 0, 1.32, "494338", True)
    f.box(7.28, 11.8, 1.2, 10, 1.32, 7.28, "718070", True)
    side = f.turn(6.66, 16.8, 1j)
    for i in range(70):
        side.wall(i*.14, i*.14+.037, 0, 1.31, 7.21, "9da291", detail=True)
    side.wall(6.1, 7.45, -.026, 3.1, 4.0, "322a2a", detail=True)
    for j in range(5):
        side.wall(6.1+j*.3, 6.15+j*.3, -.05, 3.1, 4, "6e4a43", detail=True)
    for i in range(6):
        side.wall(0, 10, 0, .05+i*.2, .071+i*.2, "605044", detail=True)
    areas.append(bounds(f, -13, 10, 4.6, 22))
    f = view(world, nodes, 189, 317)
    f.box(-1.85, 6.96, 7.03, .128, 0, 2.19, "d2d1c7", True)
    for j in range(48):
        x = -5.3+j*.145
        f.wall(x, x+.039, 6.877, .043, 2.17, "aaa99f", detail=True)
    for x, z, size in [(-5.17, 7.75, 1.37), (-2.52, 8.34, 1.17), (-1.38, 12.42, 1.19)]:
        plant(f, "Canopy", x, z, size)
    for x in [-6.87, -5.97, -4.33, -3.16]:
        plant(f, "Brush", x, 6.88 if x < -5.4 else 8.82, 1.47)
    scooter(f.turn(-2.64, 5.22, complex(1, .37)), "3a3c45")
    areas.append(bounds(f, -7.6, 1.78, 5.7, 13.44))
    f = view(world, nodes, 189, 47)
    hatchback(f.turn(-7.62, 16.12, 1j), "34363e", True)
    hatchback(f.turn(-7.63, 22.73, complex(-.13, .99)), "47494e")
    areas.append(bounds(f, -9.85, -5.26, 14.72, 24.04))
    f = view(world, nodes, 195, 2)
    garden(f, -6.1, 8.1, 4.9, 7.4, "82735d")
    for i in range(9):
        plant(f, "Weeds", rng.uniform(-7, -4.1), rng.uniform(4.21, 7.16), rng.uniform(.5, .91))
    plant(f, "Canopy", -6.43, 8.16, 1.25)
    areas.append(bounds(f, -8, -3.6, 4, 15))

    f = view(world, nodes, 186, 123)
    garden(f, 3, 5.86, 29, 3.1, "897f6b")
    garden(f, 3, 4.44, 29, 1.4, "667444")
    garden(f, -3.05, 4.43, 2.8, 1.5, "b3ab93")
    painted_fence(f, -11.5, 18, 7.62)
    for i in range(10):
        x = -11.8+i*3.2
        plant(f, "Canopy", x, 5.21, rng.uniform(.86, 1.09))
        plant(f, "Canopy", x+.4, 10.8, rng.uniform(1.15, 1.86))
    for i in range(15):
        plant(f, "Hedge", i*1.9-11, 10.4, rng.uniform(.7, 1.14))
    for i in range(18):
        plant(f, "Hedge", i*1.54-11, 11.6, rng.uniform(1.96, 3.13))
    for i in range(9):
        f.wall(-11, 16, 5.1+i*.311, .039, .047, "624e48", detail=True)
        f.face([(-11, 5.1+i*.311, .028), (16, 5.1+i*.311, .028), (16, 5.115+i*.311, .028),
                (-11, 5.115+i*.311, .028)], "624e48", True)
    hatchback(f.turn(4.38, 4.29, -1j), "2c3537")
    f.wall(-11.5, 16, 5.72, 4.24, 4.27, "393b3c", detail=True)
    areas.append(bounds(f, -11.5, 18, 3.3, 17))

    f = view(world, nodes, 170, 207)
    garden(f, 0, 15.8, 36, 20, "748644")
    for x in range(-15, 16, 2):
        f.box(x, 4.51, .19, .2, 0, 1.29, "96958e", True)
        for y in [.38, .76, 1.15]:
            f.box(x+1, 4.51, 1.86, .078, y, y+.066, "a4aba5", True, True)
            f.wall(x-.039, x+.039, 4.397, y-.025, y+.05, "574f3d", detail=True)
    f.box(-1.7, 4.15, .18, .18, 0, 8.25, "a2a5a0", True)
    f.wall(-18, 18, 4.23, 4.59, 4.625, "25272a", detail=True)
    for i in range(24):
        plant(f, "Canopy", rng.uniform(-30, 30), rng.uniform(26, 46), rng.uniform(.92, 1.73))
    for i in range(36):
        plant(f, "Brush", rng.uniform(-16, 17), rng.uniform(9.4, 22), rng.uniform(.59, 1.12))
        plant(f, "Weeds", rng.uniform(-7, 8), rng.uniform(5.1, 13), rng.uniform(.8, 1.41))
    for i in range(15):
        plant(f, "Canopy", rng.uniform(3.51, 11), rng.uniform(9, 18), rng.uniform(.72, 1.3))
    for i in range(23):
        plant(f, "Hedge", rng.uniform(2.21, 9), rng.uniform(8.4, 12), rng.uniform(1.3, 2.7))
    for i in range(43):
        plant(f, "Brush", rng.uniform(-15, 2.1), rng.uniform(16.8, 24.9), rng.uniform(1.24, 2.54))
    for x in range(-15, 16, 2):
        for y in (.44, .9):
            f.wall(x-.048, x+.048, 4.38, y, y+.086, "c69b47", detail=True)
    areas.append(bounds(f, -16, 16, 3.6, 26))

    f = view(world, nodes, 81, 79)
    garden(f, 0, 7.3, 17.8, 6.1, "647744")
    f.box(-6.1, 12, 7.43, 6.22, 0, 3.7, "d3c8af", True)
    f.box(-6.08, 11.84, 7.8, 6.82, 3.69, 3.96, "ddd5c2", True)
    for x in (-8.42, -4.55):
        f.wall(x-1.09, x+1.09, 8.87, 1.95, 2.78, "536b6a", detail=True)
        f.wall(x-.043, x+.043, 8.84, 1.95, 2.78, "604438", detail=True)
    f.box(-7.69, 14.32, 4.2, 4.14, 3.91, 9.2, "d9d1be", True)
    for y in [4.64, 7.28]:
        f.wall(-9.51, -6.17, 12.22, y, y+1.37, "455651", detail=True)
        f.box(-7.83, 12.08, 3.42, .58, y+1.3, y+1.41, "56705e", detail=True)
        for j in range(3):
            u = -7.8+(j-1)*.84
            f.wall(u, u+.067, 12.17, y, y+1.37, "c5c6b9", detail=True)
    for x in (-5.45, -3.99, -2.43):
        f.box(x, 9.72, .087, 1.86, 4.93, 5, "697275", detail=True)
        for z in (8.91, 10.61):
            f.box(x, z, .092, .092, 3.91, 5.95, "616968", detail=True)
    for z in (8.91, 10.61):
        for y in (4.91, 5.96):
            f.box(-3.96, z, 3.14, .098, y, y+.075, "646e6a", detail=True)
    tank(f, -4.73, 9.8, 5.03)
    tank(f, -3.22, 9.8, 5.03)
    f.box(-.62, 8.61, 3.84, .37, 0, 3.84, "d3cab8", True)
    f.box(-.62, 8.57, 3.96, .54, 3.8, 3.98, "eae0ca", detail=True)
    f.wall(-2.21, -.55, 8.39, 1.85, 2.72, "425452", detail=True)
    f.wall(-1.35, -1.29, 8.34, 1.85, 2.72, "483930", detail=True)
    f.box(3, 8.34, 3.6, .49, 0, 1.7, "b5ac96", True)
    for y in (1.7, 2.52):
        f.wall(1.37, 4.8, 8.07, y, y+.15, "f2ebd9", detail=True)
    for i in range(12):
        x = 1.49+i*.28
        f.wall(x, x+.077, 8.12, 1.85, 2.52, "ddd9cb", detail=True)
    for x in (2.52, 4.18):
        f.box(x, 8.15, .25, .24, 1.72, 4.76, "b73930", detail=True)
    f.box(3.12, 8.2, 3.66, 1.04, 4.63, 4.91, "6d4c39", detail=True)
    for i in range(6):
        x = -3.52+i*.97
        f.box(x, 4.75, .94, .078, 0, 1.26+math.sin(i)*.027, "97a99e" if i < 2 else "318c80", True)
        f.wall(x-.46, x-.42, 4.69, .01, 1.34, "a4a895", detail=True)
        for j in range(9):
            left = x+rng.uniform(-.45, .27)
            base = rng.uniform(.05, 1.2)
            f.face([(left, 4.7, base), (left+.14, 4.7, base+.02), (left+.11, 4.7, base+.093)],
                   rng.choice(["baaf8b", "bcd5bc", "697752"]), True)
    for x, z, h in [(-7.8, 8, .77), (1.04, 6.83, .68), (6.23, 6.5, 1.12)]:
        plant(f, "Canopy", x, z, h)
    for i in range(38):
        plant(f, "Weeds", rng.uniform(-7, 5), rng.uniform(4.91, 7.32), rng.uniform(1, 1.9))
    for i in range(14):
        plant(f, "Hedge", rng.uniform(2.9, 5.8), rng.uniform(5.22, 7.79), rng.uniform(.61, 1.21))
    areas.append(bounds(f, -10, 8, 3.75, 18))

    f = view(world, nodes, 119, 164)
    garden(f, -.42, 11.8, 4.65, 13.5, "8c8676")
    for side in (-1, 1):
        for j in range(14):
            p = -.046*(j+6)+side*2.74
            f.box(p, j+6, .32, 1.02, 0, 1.02, "74685a", True)
            for k in range(3):
                for n in (0, 1):
                    stone = f.turn(p-side*.174, j+6+n*.47-.34, -side*1j)
                    stone.wall(-.203, .203, 0, .04+k*.31, .313+k*.31, rng.choice(["756f5e", "716458", "816f61", "84785e"]), detail=True)
            f.box(p, j+6, .48, 1.05, .95+.048*math.sin(j*1.6), 1.09+.048*math.sin(j*1.6), "a29884", detail=True)
            if j%2 == 0:
                planter(f, p-side*.415, j+6, .43)
            plant(f, "Hedge", p+side*1.61, j+7, rng.uniform(.68, 1.57))
            if j%3 == 0:
                plant(f, "Canopy", p+side*4.22, j+8, rng.uniform(.92, 1.62))
        f.box(side*2.72-.26, 5.8, .68, .7, 0, 1.59, "aea68f", True)
        f.box(side*2.72-.26, 5.8, .85, .86, 1.59, 1.75, "888575", detail=True)
        f.box(side*2.72-.26, 5.8, .52, .5, 1.75, 2.05, "537979", detail=True)
    for j in range(13):
        f.box(-4.19, 5.82, .15, .28, j*.096, j*.096+.086, "8f5341", detail=True)
        f.wall(-10.1, -3.24, 5.84, j*.096, j*.096+.085, "a25846", detail=True)
    f.box(6.79, 5.91, 8.14, .37, 0, 1.21, "756e60", True)
    f.box(6.11, 30.14, 15.1, .46, 0, 2.21, "948c77", True)
    f.box(-.44, 30.03, 1.25, 1.2, 0, 3.48, "b1aa92", True)
    f.box(-.44, 30.03, 1.61, 1.51, 3.48, 3.72, "797568", detail=True)
    f.box(-.44, 30.03, 1.13, .93, 3.72, 4.17, "506d6a", detail=True)
    for i in range(23):
        plant(f, "Hedge", rng.uniform(-13.4, 9.1), rng.uniform(31.9, 37), rng.uniform(1.64, 3.4))
        plant(f, "Canopy", rng.uniform(-14, 11.95), rng.uniform(33, 42), rng.uniform(.89, 1.75))
    for i in range(13):
        plant(f, "Hedge", 1.75+i, 29.42, 1.51)
    for z in [6.8, 7.8, 8.9, 10.2, 11.5, 12.7, 14.1, 15.7, 17.1]:
        for side in (-1, 1):
            planter(f, side*2.26-.044*z, z, .39+.14*math.cos(z*4))
    areas.append(bounds(f, -10, 10, 4.9, 27))

    f = view(world, nodes, 11, 30)
    f = f.turn(-4.16, 0)
    garden(f, 0, 10.6, 10.81, 12.8, "6e6657")
    for side in [-1, 1]:
        for i in range(6):
            if side < 0 or i > 3:
                plant(f, "Canopy", side*(5.1+i*.38), 8+.76*i, rng.uniform(.95, 1.39))
            plant(f, "Hedge", side*3.81, 7+i*1.65, rng.uniform(.91, 1.61))
            if i%3 == 0:
                planter(f, side*2.87, 6.1+i, .53)
    for i in range(15):
        plant(f, "Hedge", rng.choice([-1, 1])*rng.uniform(2.49, 6.3), rng.uniform(14.8, 19), rng.uniform(2.12, 3.86))
    for i in range(4):
        plant(f, "Canopy", -3.7+i*3, 18, 1.85)
    for i in range(9):
        plant(f, "Hedge", -5.36-i*.66, 4.85+i*.16, rng.uniform(1.03, 2.27))
    f.box(-3.93, 4.55, .095, .095, 0, 1.86, "747369", True)
    f.wall(-4.41, -3.45, 4.49, 1.08, 1.96, "eaaa37")
    for y in [-1, 1]:
        f.face([(-3.93, 4.46, 1.52), (-3.58, 4.46, 1.52+y*.4), (-3.90, 4.46, 1.52+y*.4), (-4.29, 4.46, 1.52)], "303237")
    areas.append(bounds(f, -9, 5.54, 3.35, 19))
    return areas


def covered_passage(f):
    f.box(-.1, 8.78, 6.35, 5.15, 3.72, 9.65, "938f80", True)
    f.box(-.1, 11, 6.15, 10.46, 3.31, 3.74, "554e46", True)
    f.face([(-3.18, 5.83, 3.3), (3.03, 5.83, 3.3), (3.03, 16.21, 3.3), (-3.18, 16.21, 3.3)], "343333")
    for x in (-2.82, 2.83):
        f.box(x, 11.1, .25, 9.92, 0, 3.36, "49463f", True)
    for z in (7, 9, 11, 13, 15):
        f.box(-.07, z, 5.71, .14, 3.05, 3.31, "393632", detail=True)
    f.box(-2.14, 11.53, .69, 7.95, 0, 3.3, "373431", True)
    f.box(-.35, 14.69, 4.14, 2.93, 2.76, 3.14, "3b3736", True)
    f.wall(.5, 2.79, 9.22, .03, 3.35, "282729", True)
    for j in range(8):
        f.wall(.52, 2.75, 9.19, .19+j*.39, .23+j*.39, "5b5245", detail=True)
    f.box(.64, 6.04, .055, .03, 3.41, 9.45, "564e45", detail=True)
    for y in (4.08, 7.05):
        for x in (-2.11, -.16, 1.9):
            f.wall(x-.85, x+.85, 6.17, y, y+1.77, "4b5858", detail=True)
            f.box(x, 6.11, 1.97, .29, y-.18, y, "b3aa96", detail=True)
            for j in range(7):
                k = x-.8+j*.26
                f.wall(k, k+.041, 5.98, y, y+1.69, "b6b5a6", detail=True)
        for x in (-.73, 1.2):
            f.box(x, 5.87, .85, .46, y-.29, y+.36, "c3bdb0", detail=True)
            f.wall(x-.33, x+.15, 5.62, y-.18, y+.26, "606669", detail=True)


def corner_stores(world, nodes):
    junction = view(world, nodes, 19, 329)
    for shop, facing, side, start, end, finish in [
        ("watch", 329, -2.86, 3.44, 9.37, "9c8b7b"), ("gold", 329, 3.70, 3.97, 8.37, "952124"),
        ("grill", 149, -3.21, 3.11, 10.83, "e2d8c2"), ("herbs", 149, 3.74, 5.13, 10.43, "787061")
    ]:
        base = view(world, nodes, 19, facing)
        sign = math.copysign(1, side)
        axis = complex(1, -.021) if shop == "grill" else 1
        f = base.turn(side-sign*.066, start, axis)
        length = end-start
        face = f.turn(0, 0, sign*1j)
        left, right = sorted((0, -sign*length))
        face.wall(left, right, 0, .12, 2.89, "302d2b", detail=True)
        if shop == "watch":
            face.wall(.28, 2.48, -.05, .18, 2.58, "384044", detail=True)
            for x in (.28, 1.38, 2.46):
                face.box(x, -.09, .084, .113, .11, 2.67, "ba965e", detail=True)
            face.box(1.37, -.14, 2.21, .18, .56, .88, "705346", detail=True)
            for i in range(8):
                face.wall(.41+i*.25, .57+i*.25, -.154, .89, 1.02+.023*(i%3), "d6c6ae", detail=True)
            for i in range(21):
                face.wall(2.78, right-.29, -.083, .25+i*.118, .354+i*.118, "565755", detail=True)
            face.box(2.64, -.09, .28, .24, .12, 2.88, "cdad69", detail=True)
        elif shop == "gold":
            face.box(-1.92, -.13, 3.24, .31, .04, .23, "534743", detail=True)
            face.wall(-3.57, -.31, -.068, .23, 2.71, "232827", detail=True)
            for x in (-3.57, -2.41, -1.37, -.33):
                face.wall(x, x+.073, -.132, .23, 2.69, "a9a698", detail=True)
            for y in (.36, 2.35, 2.62):
                face.wall(-3.54, -.31, -.137, y, y+.055, "b0a994", detail=True)
            face.box(-.83, -.17, .93, .18, .42, .89, "7a5342", detail=True)
            for j in range(3):
                x = -1.11+j*.28
                face.face([(x-.11, -.16, .91), (x, -.16, 1.16), (x+.11, -.16, .91)], "d5b370", True)
            face.box(-3.83, -.13, .34, .31, .12, 2.91, "ba984f", detail=True)
        elif shop == "grill":
            face.wall(.03, right, -.027, .06, 2.82, "d7cebc", detail=True)
            for j in range(12):
                face.wall(.18, right-.19, -.036, .19+j*.22, .207+j*.22, "adab9d", detail=True)
            face.wall(1.21, 3.04, -.074, .06, 2.46, "332a22", detail=True)
            face.wall(4.63, 6.88, -.074, .06, 2.52, "4b4840", detail=True)
            for x in (4.62, 5.76, 6.85):
                face.wall(x, x+.079, -.077, .11, 2.51, "c0ae83", detail=True)
            face.face([(4.41, -.79, 2.36), (7.04, -.79, 2.36), (7.04, -.09, 2.77), (4.41, -.09, 2.77)],
                      "487359", True)
            for j in range(12):
                x = 4.41+j*.219
                face.wall(x, x+.22, -.79, 2.16+.037*(j%2), 2.37, "56836b", detail=True)
            for i in range(14):
                x = .16+.236*i
                color = ("7f9eac", "d4bbb3", "d9d4bd", "91aabd")[i%4]
                face.face([(x, -.66, 2.18), (x+.24, -.66, 2.18), (x+.24, -.12, 2.66),
                           (x, -.12, 2.66)], color, True)
                face.wall(x, x+.24, -.66, 2.04, 2.18, color, detail=True)
            face.box(1.84, -.24, 1.87, .45, .13, 1.12, "91867a", detail=True)
            face.wall(.91, 2.78, -.482, .75, 1.09, "c99c42", detail=True)
            for j in range(7):
                x = 1.02+j*.22
                face.box(x, -.28, .13, .29, 1.13, 1.24, "8b4433", detail=True)
        else:
            for x in (-4.34, -1.68):
                face.wall(x-.76, x+.76, -.071, .14, 2.56, "424442", detail=True)
                for y in (.43, .92, 1.38, 1.93):
                    face.box(x, -.116, 1.49, .14, y, y+.041, "797b73", detail=True)
                    for j in range(6):
                        u = x-.69+j*.23
                        face.wall(u, u+.16, -.154, y+.052, y+.21+.06*(j%2),
                                  ("a98971", "8c645a", "908568", "c2b69f")[j%4], detail=True)
                for dx in (-.76, 0, .76):
                    face.box(x+dx, -.16, .043, .074, .1, 2.63, "aea99b", detail=True)
            face.wall(-3.54, -2.48, -.031, .13, 2.72, "232525", detail=True)
            face.box(-.79, -.13, .31, .33, .05, 2.87, "afa998", detail=True)
        for x in (left+.14, right-.14):
            face.box(x, -.086, .265, .24, .05, 3.1, "9f8f70", detail=True)
        face.box((left+right)*.5, -.14, length, .39, 2.82, 3.54, finish, detail=True)
        face.box((left+right)*.5, -.13, length, .41, 3.54, 3.61, "67544a", detail=True)
        if shop == "gold":
            face.wall(left+.21, right-.21, -.176, 3.64, 5.63, "c28779", detail=True)
            for x in (-3.24, -1.21):
                face.wall(x-.36, x+.36, -.19, 4.06, 5.11, "555452", detail=True)
                for i in range(9):
                    face.wall(x-.34, x+.34, -.218, 4.1+i*.11, 4.164+i*.11, "c5c3b3", detail=True)
        else:
            color = {"watch":"5d6261", "grill":"ddd5c8", "herbs":"6c6861"}[shop]
            face.wall(left+.21, right-.21, -.176, 3.64, 5.63, color, detail=True)
            for i in range(9):
                x = left+.19+(right-left-.41)*i/8
                face.wall(x, x+.064, -.223, 3.62, 5.68, "b0a393", detail=True)
        if shop == "grill":
            for x in (left+.81, right-.74):
                face.box(x, -.38, .79, .47, 3.92, 4.46, "c4bcaa", detail=True)
                face.wall(x-.33, x+.146, -.626, 4.01, 4.36, "5d5c55", detail=True)
        if facing == 329:
            for y, color in ((2.87, finish), (3.55, "967963")):
                width = 2.22 if side < 0 else 1.83
                base.wall(side, side+sign*width, start-.157, y, y+(.66 if y < 3 else .06), color, detail=True)
        f.box(-sign*.36, length-.45, .61, .147, 3.18, 4.62, finish, detail=True)
        if shop == "grill":
            for i in range(5):
                planter(f, .18, 3.56+i*.67, .42+.11*(i%2))
    for y in (5.42, 6.14):
        junction.wall(-3.57, 4.56, 5.74, y, y+.025, "3f403d", detail=True)


def verges(world, nodes):
    areas = []
    paints = {"dark":"3a4244", "white":"d5d5cc", "silver":"a9adaf", "red":"96372b", "pale":"a59f93",
            "pickup":"325282", "van":"bfc3bc", "gold":"ca993a", "rose":"be678f"}
    with Path(__file__).with_name("zhushan_verges.tsv").open() as file:
        for row in csv.DictReader(file, delimiter="\t"):
            frame = view(world, nodes, int(row["node"]), int(row["heading"]))
            f = frame.turn(float(row["right_m"]), float(row["forward_m"]), 1j if int(row["turn"]) else 1)
            kind = row["feature"]
            rng = Random((row["node"]+":"+row["heading"]+":"+kind))
            if kind in paints:
                facing = -1j if kind == "rose" or row["node"] in {"20", "21", "136"} else rng.choice([-1j, 1j])
                hatchback(f.turn(0, 0, facing), paints[kind], kind in {"van", "gold", "rose"}, kind == "pickup")
                if kind == "rose":
                    f.box(.7, 0, 2.22, 1.71, .77, 1.87, "c17196", detail=True)
                    f.box(.66, 0, 2.31, 1.76, 1.86, 2.02, "d8c9b4", detail=True)
                    f.wall(.14, 1.71, -.87, 1.12, 1.67, "db9bb7", detail=True)
                areas.append(bounds(f, -2.14, 2.14, -1.07, 1.07))
            elif kind == "parking":
                garden(f, 0, 0, 7.48, 4.56, "99948b")
                for i in (-1, 0, 1):
                    at = i*2.38
                    hatchback(f.turn(at, 0, rng.choice([1, -1])), paints[rng.choice(["white", "dark", "silver", "pale"])], i == 1)
                    f.face([(at-1.24, -2.16, .031), (at-1.17, -2.16, .031),
                            (at-1.17, 2.1, .031), (at-1.24, 2.1, .031)], "c9c7b4", True)
                areas.append(bounds(f, -3.74, 3.74, -2.28, 2.28))
            elif kind == "scooters":
                for side in (-1, 1):
                    scooter(f.turn(side*.5, 0, complex(-1, rng.uniform(-.31, .31))), rng.choice(["b2afa5", "333437", "494858", "63343a"]))
                areas.append(bounds(f, -1.08, 1.08, -.83, .83))
            elif kind == "tin":
                f.box(0, 0, 7, .16, 0, 2.14, rng.choice(["799689", "8c9990", "96a8a4"]), True)
                for j in range(52):
                    u = j*.134-3.45
                    f.wall(u, u+.028, -.089, .07, 2.14, "718582", detail=True)
                f.box(0, 0, 7.01, .21, 2.14, 2.2, "786d59", detail=True)
                areas.append(bounds(f, -3.5, 3.5, -.105, .105))
            elif kind == "pots":
                for j in range(3):
                    planter(f, (j-1)*.51, rng.uniform(-.05, .05), rng.uniform(.31, .59))
                areas.append(bounds(f, -.8, .8, -.37, .37))
            elif kind == "garden":
                for i in (-1, 1):
                    plant(f, "Hedge", i*.7, 0, rng.uniform(.63, 1.1))
                    planter(f, i*1.32, -.56, .38)
                areas.append(bounds(f, -1.61, 1.61, -.85, .85))
            elif kind in {"grass", "field"}:
                w, h = (6.8, 7.51) if kind == "field" else (3.89, 4.52)
                garden(f, 0, 0, w, h, rng.choice(["798852", "748446", "736f47"]))
                for i in range(11):
                    plant(f, "Weeds", w*rng.uniform(-.41, .41), h*rng.uniform(-.43, .43), rng.uniform(.54, 1.48))
                areas.append(bounds(f, -w*.5, w*.5, -h*.5, h*.5))
            elif kind in {"trees", "shrubs", "bamboo", "hedge"}:
                w, h, count, plant_type = {"trees":(4.4, 3.5, 2, "Canopy"), "shrubs":(3.11, 2.2, 4, "Brush"),
                                      "bamboo":(3.52, 3.34, 4, "Bamboo"), "hedge":(4.48, 1.94, 4, "Brush")}[kind]
                for i in range(count):
                    x = w*((i+.5)/count-.5)
                    plant(f, plant_type, x, h*rng.uniform(-.3, .3), rng.uniform(.91, 1.42))
                    if kind == "trees":
                        plant(f, "Brush", x, -1.27, rng.uniform(.9, 1.84))
                areas.append(bounds(f, -w*.5, w*.5, -h*.5, h*.5))
            elif kind == "canopy":
                plant(f, "Canopy", 0, 0, rng.uniform(.92, 1.35))
                areas.append(bounds(f, -.91, .91, -.91, .91))
            elif kind == "palms":
                for x in (-1.25, 1.25):
                    plant(f, "Palm", x, 0, rng.uniform(.97, 1.55))
                areas.append(bounds(f, -2.4, 2.4, -.85, .85))
            else:
                raise ValueError(kind)
    return areas


def vendor(frame, x, z, color, crates):
    stand = frame.turn(x, z)
    if crates:
        for i in range(2):
            for j in range(i+1):
                u = i*.54-.33
                h = .41*j+.04
                stand.box(u, .06, .52, .64, h, h+.4, color, detail=True)
                stand.wall(u-.14, u+.14, -.271, h+.17, h+.31, "e1d8bb", detail=True)
        for i in range(3):
            u = -.48+i*.14
            stand.box(u, -.13, .128, .24, .44, .58, ("746541", "817d51", "a77d50")[i], detail=True)
    else:
        stand.box(0, 0, .73, .417, .14, .21, "514c46", detail=True)
        for s in (-1, 1):
            stand.box(s*.31, 0, .045, .054, .21, 1.41, "746a5f", detail=True)
            stand.box(s*.31, 0, .106, .106, .01, .14, "423b38", detail=True)
        stand.box(0, 0, .61, .108, .32, 1.43, "d6d4cb", detail=True)
        stand.wall(-.28, .28, -.063, .36, 1.41, color, detail=True)
        for i in range(4):
            stand.wall(-.24, .07+i*.038, -.078, .55+i*.148, .571+i*.148, "d7cab3", detail=True)
        stand.wall(-.225, .16, -.078, 1.22, 1.31, "ddccac", detail=True)


def canopy_bracket(frame, x, z):
    frame.box(x, z, .41, .36, .01, 1.34, "b78f7b", True)
    frame.box(x, z, .44, .385, 1.34, 1.42, "d2c5ac", detail=True)
    for i in range(11):
        frame.wall(x-.201, x+.201, z-.185, .107*i+.124, .107*i+.142, "8e7265", detail=True)
    for side in (-1, 1):
        frame.box(x+side*.14, z, .043, .052, 1.38, 5.48, "a7aaa1", detail=True)
        for i in range(10):
            y = 1.41+.4*i
            frame.face([(x-.152*side, z, y), (x-.102*side, z, y), (x+.15*side, z, y+.39),
                        (x+.1*side, z, y+.39)], "939995", True)


def alley_car(frame):
    hatchback(frame, "b4b2a9", van=True)
    for x in (-.58, .58):
        frame.box(x, -.36, .054, 2.31, 1.83, 1.93, "303638", detail=True)
    for i in range(14):
        a, b = math.tau*i/14, math.tau*(i+1)/14
        ring = [(.31+.391*math.cos(t), y, .769+.391*math.sin(t)) for t, y in
                ((a, -1.97), (b, -1.97), (b, -2.18), (a, -2.18))]
        frame.face(ring, "424345", True)
        frame.face([ring[2], ring[3], (.31, -2.216, .769)], "999b93", True)
    for side in (-1, 1):
        frame.wall(.31+side*.24, .31+side*.04, -2.223, .725, .78, "696a67", detail=True)
    frame.wall(-.55, -.12, -2.044, .54, .68, "98978d", detail=True)


def temple_frontage(world, nodes):
    f = view(world, nodes, 20, 147)
    canopy_bracket(f, 2.69, 3.62)
    for row in range(15):
        for col in range(6):
            x = -.98+col*.59+.21*(row%2)
            y = 3.01+row*.188
            tone = ("b6a693", "806d61", "cab7a3", "a1988c", "d3c8b6")[(row*3+col*7)%5]
            f.face([(x, y, .035), (x+.579, y, .035), (x+.579, y+.176, .035), (x, y+.176, .035)], tone, True)
    f = view(world, nodes, 20, 57)
    for x, z in [(-4.11, 10.49), (-4.14, 11.23), (-3.99, 13.51), (3.52, 15.93)]:
        planter(f, x, z, .45)
    court = Frame(world, 0j, 24.77 - 15.42j)
    paving = bounds(court, -7.5, 4.59, -38.61, -27.66)
    world.flat(paving, .011, "b6a494", "grain", 5.47)
    for i in range(7):
        x = -7.41 + i*1.84
        court.face([(x, -38, .019), (x+.028, -38, .019), (x+.028, -27.71, .019), (x, -27.71, .019)], "796e60", True)
    for j in range(6):
        z = -38.37+j*1.88
        court.face([(-7.28, z, .019), (4.3, z, .019), (4.3, z+.03, .019), (-7.28, z+.03, .019)], "796e60", True)
    f = view(world, nodes, 21, 330)
    rear = f.turn(-.45, 32.35, complex(1, .03))
    rear.wall(0, 12, 0, .12, 6.23, "dad0bd", detail=True)
    for y in (.37, 3.62, 6.15):
        rear.box(6, 0, 12, .24, y, y+.12, "a49981", detail=True)
    for x in (2.46, 4.79, 8.66):
        rear.wall(x-.83, x+.83, -.046, 4.03, 5.21, "515656", detail=True)
        for j in range(8):
            q = x-.77+j*.208
            rear.wall(q, q+.045, -.105, 4.02, 5.22, "aaa79b", detail=True)
        rear.box(x, 0, 1.94, .58, 5.27, 5.42, "707d71", detail=True)
    rear.wall(.79, 9.19, -.21, 0, 1.99, "6b6d63", detail=True)
    for i in range(30):
        x = .8+i*.282
        rear.wall(x, x+.056, -.24, .04, 1.96, "888579", detail=True)
    f = view(world, nodes, 21, 150)
    alley_car(f.turn(.86, 7.61, complex(1, -.018)))
    garden(f, -.18, 10.18, 4.46, 13.64, "706d63")
    garden(f, -.49, 19.38, 3.81, 4.72, "76644e")
    garden(f, -3.83, 4.27, 5.23, 2.82, "886755")
    for x, z, size in ((-1.06, 4.91, .57), (-1.43, 4.67, .68), (-1.72, 4.51, .42),
                     (1.82, 4.37, .54), (1.76, 4.95, .56), (-5.88, 4.66, .72), (-5.97, 3.81, .51)):
        planter(f, x, z, size)
    for x, z, scale in ((-1.47, 4.94, .73), (1.92, 4.62, .72), (-5.71, 3.76, .62)):
        plant(f, "Brush", x, z, scale)
    for i in range(3):
        x = -5.42+.34*i
        f.box(x, 5.32, .269, .3, .1, .95, "8c908e", detail=True)
        f.box(x, 5.32, .145, .14, .92, 1.06, "9c6951", detail=True)
    f.box(-.71, 11.17, .46, .65, .02, .96, "96988e", detail=True)
    for k in range(7):
        f.wall(-.89, -.55, 10.824, .16+.102*k, .201+.102*k, "555854", detail=True)
    f.box(2.37, 18.73, .29, 8.37, 0, 3.61, "98876f", True)
    f.box(2.34, 18.78, .34, 8.62, 3.59, 3.71, "846a60", detail=True)
    f.box(.38, 22.83, 4.45, .3, 0, 2.49, "8f8975", True)
    f.wall(-.52, .88, 22.66, .83, 1.99, "383a35", detail=True)
    for j in range(5):
        x = -.51+j*.31
        f.wall(x, x+.044, 22.62, .87, 1.98, "78766a", detail=True)
    for x, z, h in ((.47, 24.77, 1.15), (-1.29, 24.63, 1.37), (3.3, 23.5, 1.46)):
        plant(f, "Canopy", x, z, h)
    for j in range(16):
        plant(f, "Weeds", 1.58*math.cos(j*2.58), 14.33+j*.51, .37+.27*math.sin(j*.83))
    for x in (-.65, 1.77):
        for j in range(4):
            plant(f, "Brush", x, 17.73+j*1.27, .64+.17*math.sin(j))
    apron = bounds(f, -5.86, 3.7, 3.36, 25.87)
    f = view(world, nodes, 21, 60)
    vendor(f, 3.31, 4.94, "81463c", False)
    scooter(f.turn(3.62, 14.67, complex(.19, .98)), "ad463b")
    for j in range(3):
        vendor(f, 4.49, 15.84+j*.58, "704e3e", True)
    f.box(5.31, 10.18, .139, .16, 2.98, 7.19, "5a5148", detail=True)
    f.box(3.46, 10.18, 1.02, .194, 3.88, 7.16, "753f4a", detail=True)
    for j in range(4):
        y = 3.86+j*1.08
        f.box(4.74, 10.18, 1.61, .091, y, y+.052, "5f544e", detail=True)
        if j < 3:
            f.face([(3.98, 10.14, y), (4.052, 10.14, y), (4.93, 10.14, y+1.1), (4.86, 10.14, y+1.1)], "6a6255", True)
            f.face([(4.96, 10.14, y), (4.89, 10.14, y), (3.98, 10.14, y+1.1), (4.05, 10.14, y+1.1)], "6a6255", True)
    for h in (3.88, 7.12):
        f.box(3.46, 10.18, 1.12, .211, h, h+.052, "c7afa2", detail=True)
    for x in (2.97, 3.92):
        f.wall(x, x+.034, 10.068, 3.91, 7.11, "d4b49f", detail=True)
    for j in range(3):
        planter(f, 4.89, 18.73+j*.66, .54)
    f.world.wall(f.point(2.998, 10.054), f.point(3.922, 10.054), 3.97, 7.04, "ffffff", kind="sign",
                 uvs=[(974/1024, 94/256), (974/1024, 2/256), (1008/1024, 2/256), (1008/1024, 94/256)], detail=True)
    for x in (2.93, 3.97):
        f.box(x, 10.18, .045, .225, 3.88, 7.17, "b3844b", detail=True)
    for x in (-4.42, 3.28):
        f.box(x, 24.31, .129, .128, .03, 7.32, "7f776e", True)
        f.box(x, 24.31, 1.13, .12, 6.58, 6.69, "6a5f4f", detail=True)
    for j in range(3):
        z = 24.28+j*.13
        f.wall(-4.42, 3.28, z, 6.44+.31*j, 6.469+.31*j, "48443f", detail=True)
    f.box(4.87, 24.67, .64, .125, 3.51, 6.56, "a43d34", detail=True)
    f.box(4.9, 24.67, .88, .15, 6.55, 6.63, "7b584a", detail=True)
    for y in (4.02, 5.84):
        f.box(4.88, 24.67, .87, .13, y, y+.041, "907968", detail=True)
    f.box(3.86, 21.42, 2.24, 5.46, 3.07, 3.2, "3f6b80", detail=True)
    for i in range(8):
        z = 18.74+i*.66
        f.box(3.72, z, 1.66, .58, 2.93, 3.12, "4a7287" if i%2 else "355674", detail=True)
    for i in range(4):
        f.box(4.28, 20.83+i*.71, .64, .66, .03, .66, "705749", detail=True)
        f.box(4.28, 20.83+i*.71, .68, .71, .67, .79, "956f59", detail=True)
    vendor(f, 4.19, 19.23, "8f5440", True)
    for i in range(7):
        z = 18.76+i*.724
        low = 1.97+.31*math.sin(i*.82)
        a = 3.32+.086*math.sin(i)
        f.face([(a, z, 2.94), (a+.071, z+.68, 2.94), (a+.1, z+.67, low+.08), (a-.042, z, low)],
               "254583" if i%2 else "315492", True)
        f.box(a+.067, z+.025, .044, .049, low, 2.94, "243963", detail=True)
    stall = f.turn(3.78, 17.92, -1j)
    for y in (.28, .77, 1.19, 1.69):
        stall.box(0, -.45, 1.36, .56, y, y+.047, "994641", detail=True)
        for i in range(5):
            x = -.49+.243*i
            stall.box(x, -.4, .18, .24, y+.045, y+.216,
                      ("588368", "b18944", "b0aa83", "a04e5a", "b66a45")[i], detail=True)
    for x in (-.64, .64):
        stall.box(x, -.3, .045, .044, .02, 2.19, "8e4e43", detail=True)
    stall.wall(-.65, .65, -.73, 1.93, 2.21, "a63833", detail=True)
    f.box(5.22, 25.72, .31, 2.31, 0, 2.24, "63655b", detail=True)
    for i in range(4):
        plant(f, "Brush", 6.24+i*1.19, 29.5+.42*math.sin(i), .82)
    return [paving, apron, bounds(f, 2.75, 9.65, 3.51, 33.91)]


def suspended_line(frame, start, end, sag, gauge):
    x, z, y = start
    u, v, h = end
    direction = complex(u-x, v-z)
    side = direction/abs(direction)*gauge*1j
    steps = max(3, math.ceil(abs(direction)/5))
    points = []
    for j in range(steps+1):
        t = j / steps
        points.append((x+(u-x)*t, z+(v-z)*t, y+t*(h-y)-4*sag*t*(1-t)))
    for a, b in zip(points, points[1:]):
        frame.face([a, b, (b[0], b[1], b[2]+gauge), (a[0], a[1], a[2]+gauge)], "353539", True)
        frame.face([a, b, (b[0]+side.real, b[1]+side.imag, b[2]),
                    (a[0]+side.real, a[1]+side.imag, a[2])], "403e40", True)


def approach_lines(f):
    for x, z, top in [(-4.14, 15.16, 8.61), (-4.71, 32.2, 8.1), (-4.17, 48.82, 8.36), (3.47, 6.08, 7.77)]:
        f.box(x, z, .192, .19, .02, top, "837e74", True)
        for j in range(4):
            y = .27+j*.41
            f.box(x, z, .212, .207, y, y+.187, "d8a640", detail=True)
            f.face([(x-.107, z-.112, y+.18), (x+.107, z-.112, y+.07),
                    (x+.107, z-.112, y+.211), (x-.107, z-.112, y+.32)], "413e3a", True)
        for y in (top-.48, top-1.34):
            f.box(x, z, 1.59, .11, y, y+.084, "5d5a51", detail=True)
            for offset in (-.62, -.12, .26, .66):
                f.box(x+offset, z, .064, .086, y+.07, y+.229, "53504a", detail=True)
        brace = top-1.34
        f.face([(x-.67, z, brace+.02), (x, z, brace-.69), (x, z, brace-.63), (x-.61, z, brace+.015)], "645f57", True)
        f.box(x+.18, z-.135, .36, .29, 4.36, 4.93, "686e70", detail=True)
        for y in (4.36, 4.92):
            f.box(x+.18, z-.135, .39, .31, y, y+.052, "99978c", detail=True)
        for j in range(3):
            f.wall(x+.045, x+.312, z-.295, 4.48+j*.081, 4.505+j*.081, "494c50", detail=True)
    for j, offset in enumerate((-.62, -.12, .66)):
        anchors = [(-4.14+offset, 15.16, 8.3), (-4.71+offset, 32.2, 7.79), (-4.17+offset, 48.82, 8.05),
                   (-6.507+j*.61, 80.155-j*.012, 8.55)]
        suspended_line(f, (-4.14+offset, 15.16, 7.48), (-4.71+offset, 32.2, 6.93), .41+j*.09, .027)
        for a, b in zip(anchors, anchors[1:]):
            suspended_line(f, a, b, .48+j*.067, .026)
    for start, end in [((-4.14, 15.16, 7.48), (3.47, 6.08, 6.64)), ((-4.14, 15.16, 7.48), (4.68, 32.2, 6.59)),
                      ((-4.71, 32.2, 6.93), (3.32, 15.53, 5.69)), ((-4.71, 32.2, 6.93), (4.72, 32.64, 5.91))]:
        suspended_line(f, start, end, .51, .035)
    for j in range(3):
        x = -4.14+j*.11
        suspended_line(f, (x, 15.16, 7.5), (x+.18, 15.04, 4.96), .02, .022)
    for sign in (-1, 1):
        center = -1.02+sign*2.59
        curb = [f.point(center+.16, 16.33)]
        for j in range(7):
            angle = j*math.pi/12
            curb.append(f.point(center+sign*.84*(1-math.cos(angle)), 20.44+.81*math.sin(angle)))
        curb.append(f.point(center+sign*3.84, 21.25))
        for a, b in zip(curb, curb[1:]):
            f.world.slab(a, b, .102, .026, "ba493d", detail=True)


def market_lanes(world, nodes):
    extras = []
    f = view(world, nodes, 20, 57)
    for x, z, v in [(-3.2, 6, "66a6c9"), (-3.84, 4.17, "9f5541"), (-3.89, 13.77, "89775b"), (3.44, 4.59, "906039")]:
        vendor(f, x, z, v, x in (3.44, -3.89))
    for x, z in [(-3.8, 5.23), (-3.2, 4.27), (3.67, 4.03), (2.74, 15.86)]:
        f.box(x, z, .36, .32, .01, .047, "502f28", detail=True)
        for i in range(8):
            a, b = i*math.pi/4, (i+1)*math.pi/4
            for bottom, top, color in ((.05, .39, "d55434"), (.39, .477, "ddd7be"), (.477, .64, "d55434")):
                f.face([(x+(.18-.24*y)*math.sin(t), z+(.18-.24*y)*math.cos(t), y) for t, y in
                        ((a, bottom), (b, bottom), (b, top), (a, top))], color, True)
    scooter(f.turn(2.92, 5.61, complex(.978, -.071)), "b9b9ac")
    scooter(f.turn(3.24, 15.12, complex(.9, .21)), "282932")
    planter(f, 3.58, 5.02, .61)
    approach_lines(f)
    extras.append(bounds(f, -4.51, -3, 3, 19.8))
    extras.append(bounds(f, 2.57, 3.84, 3.06, 14))
    extras.append(bounds(f, 3.54, 12.8, 16.85, 20.7))
    extras.append(bounds(f, 3.47, 12.86, 40.71, 48.42))
    for x, z, size in ((3.27, 48.11, .54), (3.91, 48.05, .42), (7.88, 48.12, .55)):
        planter(f, x, z, size)
    f.face([(2.63, 48.72, 3.42), (8.53, 48.84, 3.42), (8.53, 47.21, 3.09),
            (2.63, 47.1, 3.09)], "918f84", True)
    for x in (2.91, 5.83, 8.37):
        z = 47.05+x*.02
        f.face([(x, z, 3.09), (x, z+.11, 3.09), (x, z+1.61, 2.39), (x, z+1.61, 2.33)], "575552", True)
    extras.extend(temple_frontage(world, nodes))
    extras.extend(crossing_stalls(world, nodes))
    extras.extend(old_market(world, nodes))
    f = view(world, nodes, 108, 226)
    for x, z, shade in [(3.14, 5.81, "826445"), (2.77, 9.13, "9b4a32"), (-3.48, 16.56, "85714d"),
                      (2.55, 17.17, "827547"), (-3.96, 23.52, "5f5541")]:
        vendor(f, x, z, shade, True)
    scooter(f.turn(3.06, 11.77, complex(1, .13)), "303c41")
    for j in range(3):
        planter(f, 2.86, 13.18+.59*j, .48)
    f.box(-3.47, 17.64, .175, .179, .02, 8.65, "696966", True)
    f.box(-3.27, 17.64, .47, .5, 5.14, 5.74, "798288", detail=True)
    f.box(-3.47, 17.64, 1.57, .147, 7.53, 7.68, "564e40", detail=True)
    f.wall(-3.47, 3.25, 17.65, 5.83, 5.865, "383537", detail=True)
    extras.append(bounds(f, 2.59, 3.67, 4.1, 18.1))
    f = view(world, nodes, 125, 317)
    f.box(.93, 8.08, 15.31, 5.91, 3.41, 3.56, "837369", True)
    f.face([(-6.68, 5.11, 3.39), (8.61, 5.11, 3.39), (8.61, 10.97, 3.39), (-6.68, 10.97, 3.39)], "594e47", True)
    for x in (-6.6, -.69, 4.58, 8.49):
        f.box(x, 5.24, .18, .18, .02, 3.49, "8f6750", True)
        f.box(x, 5.24, .201, .2, .12, .85, "aba895", detail=True)
    f.wall(-6.71, -.61, 5.09, 3.21, 3.7, "536da3", detail=True)
    f.wall(-.59, 8.61, 5.09, 3.21, 3.7, "a8927b", detail=True)
    for x in (1.1, 2.13, 3.36):
        vendor(f, x, 6.48, "886b4d", True)
    f = view(world, nodes, 127, 316)
    scooter(f.turn(-3.01, 5.05, 1j), "585a53")
    planter(f, -2.18, 5.11, .48)
    f = view(world, nodes, 243, 316)
    for z in (5.18, 7.88, 10.51, 16.37, 21.13):
        vendor(f, 3.73, z, "785636", True)
    for side in (-1, 1):
        limit = 10.37 if side < 0 else 14.8
        for j in range(4):
            z = 3.66+j*(limit-3.66)*.25
            h = z+(limit-3.66)*.245
            top = 3.26 if side < 0 else 3.43
            x = side*(3.51 if side < 0 else 4.54)
            u = side*2.72
            f.face([(x, z, top), (u, z, 2.74), (u, h, 2.74), (x, h, top)], "4561a4" if j%2 else "354f8c", True)
            f.face([(u, z, 2.74), (u, h, 2.74), (u, h, 2.45), (u, z, 2.45)], "364888", True)
    extras.append(bounds(f, 3.27, 4.48, 3.5, 20.9))
    return extras


def utility_pole(frame, x, z, height, stripes=True):
    frame.box(x, z, .185, .19, .01, height, "817f76", True)
    if stripes:
        frame.box(x, z, .211, .214, .1, 1.89, "353735", detail=True)
        for direction in (1, -1, 1j, -1j):
            face = frame.turn(x, z, direction)
            for i in range(4):
                y = .15+i*.412
                face.face([(-.109, -.113, y), (.109, -.113, y+.211),
                           (.109, -.113, y+.38), (-.109, -.113, y+.169)], "d3a244", True)
    frame.box(x, z, 1.33, .1, height-.42, height-.32, "565653", detail=True)
    for u in (x-.48, x, x+.48):
        frame.box(u, z, .069, .08, height-.32, height-.18, "564b42", detail=True)


def side_lanes(world, nodes):
    areas = []
    f = view(world, nodes, 98, 178)
    utility_pole(f, -2.26, 4.08, 7.45, False)
    for x in (-1.7, 1.7):
        f.face([(x, 3.17, .021), (x+.101, 3.17, .021), (x+.24, 31, .021),
                (x+.14, 31, .021)], "b24d40", True)
    f.box(2.61, 10.4, .17, 2.77, .06, .33, "9e9e94", detail=True)
    for i in range(7):
        planter(f, 2.61, 9.27+i*.39, .34)
    for z in [4.15, 10.45]:
        f.wall(-2.64, 4.84, z, 4.65, 4.68, "443f3c", detail=True)
    hatchback(f.turn(3.73, 9.17), "ced1cc")
    areas.append(bounds(f, -3.31, 5, 3.57, 13))
    f = view(world, nodes, 40, 294)
    garden(f, .79, 10.79, 3.71, 14.9, "bcb6ac")
    utility_pole(f, .75, 3.59, 8.2)
    utility_pole(f, 2.69, 3.68, 8.21)
    for x in (-.31, .17, .64):
        f.face([(x, 3.59, 6.11), (x+.85, 3.63, 5.78),
                (x+.85, 3.63, 5.82), (x, 3.59, 6.15)], "414244", True)
    for y in (1.88, 5.89, 6.56, 7.41):
        f.wall(.76, 2.68, 3.61, y, y+.034, "474842", detail=True)
    for i in range(3):
        f.wall(.86, 2.58, 3.57, .32+.28*i, .35+.28*i, "866247", detail=True)
        planter(f, -1.22, 4.15+i*.62, .46)
    f.box(4.77, 3.93, 4.02, .17, 0, 1.51, "c7c8c1", True)
    f.box(4.77, 3.93, 4.02, .22, 0, .32, "706951", detail=True)
    for x, z in ((1.52, 4.83), (1.8, 6.31), (1.62, 8.11), (2.39, 9.87)):
        plant(f, "Brush", x, z, 1.31)
    plant(f, "Canopy", 1.81, 6.8, .75)
    scooter(f.turn(-3.68, 4.52, .49+1j), "894239")
    areas.append(bounds(f, -6, 8, 3.14, 15.7))
    f = view(world, nodes, 25, 73)
    edge = f.turn(-3.96, 4.71, complex(1, -.029))
    face = edge.turn(0, 0, -1j)
    face.box(11.78, 0, 23.51, .123, .01, 1.86, "779082", True)
    face.box(11.78, 0, 23.51, .143, 1.86, 1.92, "727866", detail=True)
    for i in range(151):
        x = .07+.155*i
        face.wall(x, x+.054, -.08, .04, 1.84, "516f62", detail=True)
    for j in range(10):
        plant(edge, "Canopy", -2.91-.44*math.cos(j), 1.2+j*2.6, 1.06+.2*math.cos(j))
        plant(edge, "Brush", -1.29, 1.3+j*2.41, 1.94)
    edge.box(-4.68, -8.15, 10.13, 5.28, 3.12, 3.28, "818984", True)
    edge.box(-4.73, -8.15, 9.69, 5.5, 3.28, 3.37, "a7ada1", detail=True)
    for x in (-.23, -9.24):
        for z in (-10.65, -5.91):
            edge.box(x, z, .131, .115, .01, 3.14, "76807b", True)
    for i in range(5):
        at = 3.65+i*5.68
        f.box(3.74, at+2.55, 1.24, 5.66, 3.09, 3.23, "b4b3a6", detail=True)
        f.box(3.41, at, .23, .177, .01, 3.18, "a79f92", True)
        f.box(3.39, at, .279, .218, 1.04, 2.26, "984d3f", detail=True)
        for j in range(3):
            planter(f, 3.51+math.sin(j)*.13, at+.52+j*.58, .43+.1*math.cos(i+j))
    for z in (7.04, 20.3):
        scooter(f.turn(3.36, z, complex(1, .089)), "454951")
    areas.append(bounds(f, -8, 5, 2.34, 30.1))
    f = view(world, nodes, 92, 17)
    tank(f, 3.64, 5.47, .29)
    for x in (3.21, 4.05):
        f.box(x, 5.47, .076, .21, .01, .36, "747677", detail=True)
    utility_pole(f, 2.45, 5.57, 7.8, False)
    planter(f, 4.27, 4.28, .37)
    areas.append(bounds(f, 2.24, 5, 3.5, 7.8))
    f = view(world, nodes, 88, 329)
    for j in range(13):
        plant(f, "Brush", .18-j*.101, 6.85+j*.576, .66+.106*math.sin(3*j))
    f.box(-.22, 9.57, .43, 5.88, .014, .29, "645543", detail=True)
    for j in range(6):
        plant(f, "Weeds", .19-j*.023, 6.21+j*.68, .74)
    f.wall(-6.94, 3.54, 8.46, 4.93, 4.967, "443e36", detail=True)
    for x in (1, 1.65, 2.3):
        planter(f, x, 5.16, .49)
    scooter(f.turn(-7.31, 8.41, -.19-1j), "524349")
    garden(f, -6.7, 7.18, 6.42, 5.58, "857f72")
    areas.extend((bounds(f, -.76, 2.43, 4.81, 13.26), bounds(f, -10.21, -5.75, 6, 10.6)))
    f = view(world, nodes, 137, 191)
    for x, z in ((-2.02, 7.96), (-2.47, 8.12), (-2.59, 7.72), (-4.48, 5.87), (-7.48, 4.78)):
        planter(f, x, z, .58)
    areas.append(bounds(f, -8.51, -1.25, 4.2, 8.76))
    return areas


def walled_gardens(world, nodes):
    areas = []
    rng = Random(114)
    f = view(world, nodes, 232, 218)
    for j in range(8):
        plant(f, "Weeds", 1.73+.21*math.sin(j), 7.3+j*.93, .89)
    plant(f, "Brush", 1.78, 10.54, .66)
    f = view(world, nodes, 114, 163)
    garden(f, -.5, 10.86, 9.58, 14.33, "8f7f67")
    plant(f, "Canopy", -4.13, 8.52, 1.42)
    plant(f, "Canopy", -3.38, 9.32, 1.64)
    plant(f, "Brush", -3.11, 5.39, 1.42)
    f.box(.73, 4.03, 7.01, .09, .23, 1.17, "af3b32", True)
    for x in (-2.7, 4.2):
        f.box(x, 4.03, .087, .14, .04, 1.43, "786b5b", True)
    edge = f.turn(3.92, 13.6, 1j)
    edge.wall(0, 7.9, 0, .37, 8.77, "904f3b", detail=True)
    for i in range(21):
        edge.wall(0, 7.9, -.026, .56+i*.385, .59+i*.385, "ac795f", detail=True)
    for x in (.46, 5.86):
        edge.box(x, -.012, .21, .13, .35, 8.91, "797269", detail=True)
    for i in range(8):
        f.box(rng.uniform(-1.36, 3.1), rng.uniform(6, 13), .5, .51,
              .05, rng.uniform(.24, .62), rng.choice(["938476", "94745c", "706765"]), detail=True)
    areas.append(bounds(f, -8, 9, 3.34, 15.84))
    f = view(world, nodes, 142, 208)
    path = []
    for i in range(10):
        x = -1.18*math.sin(.46*i)+.17*i
        z = 3.39+i*1.54
        path.append((x, z))
    for i, ((x, z), (u, v)) in enumerate(zip(path, path[1:])):
        f.face([(x-2.57, z, .025), (x+2.47, z, .025), (u+2.47, v, .025), (u-2.57, v, .025)],
               "9d998d" if i % 2 else "a19e94", True)
        f.face([(x-.074, z, .038), (x-.033, z, .038), (u-.099, v, .038), (u-.147, v, .038)], "5e6056", True)
        if i > 1:
            plant(f, "Brush", 4.31+math.sin(i), z, rng.uniform(.7, 1.47))
    for x in (-2.82, -2.17, -.39, .37, 1.93, 2.68, 3.72):
        planter(f, x, 4.87, .55)
    wall = f.turn(-3.64, 11.76, 1j)
    wall.wall(0, 6.26, 0, .15, 3.29, "c8bc90", detail=True)
    for j in range(31):
        wall.wall(.2*j, .2*j+.031, -.032, .11, 3.17, "a9a583", detail=True)
    wall.box(3.16, -.053, 6.65, .36, 3.13, 3.31, "887d6e", detail=True)
    for x, z in [(-3.17, 6.97), (-3.23, 8.86), (-3.24, 10.36)]:
        planter(f, x, z, .76)
    for j in range(11):
        plant(f, "Brush", 4.51+j*.8, 10.07+1.68*math.cos(j), rng.uniform(.98, 2.14))
        plant(f, "Weeds", 5.06+j*.71, 8.51+.66*math.sin(j), .74)
    for x in (2.68, 6.6, 8.99):
        plant(f, "Canopy", x, 13.16, .66)
    for x, z in ((-4.34, 13.33), (-2.88, 16.9), (1.26, 16.82)):
        plant(f, "Canopy", x, z, .91)
        plant(f, "Brush", x+.44, z-.81, 1.31)
    for i in range(27):
        x, z = rng.uniform(2.7, 6.1), rng.uniform(6.27, 8.11)
        f.face([(x, z, .025), (x+.21, z-.13, .063), (x+.28, z+.083, .03)], "786a54", True)
    for i in range(12):
        planter(f, -3.3+.075*i, 6.29+i*.614, .31+.12*math.cos(i))
    for z, y in ((6.31, 5.03), (6.36, 5.21), (11.57, 4.14)):
        f.wall(-11, 12.35, z, y, y+.036, "4e463d", detail=True)
    areas.append(bounds(f, -6, 12.8, 3.37, 17.6))
    f = view(world, nodes, 168, 64)
    f.box(-1.21, 12.47, 12.21, .24, .01, .92, "d9d2be", True)
    for x in (-7.14, -2.63, 2.16, 4.76):
        f.box(x, 12.47, .34, .41, .01, 1.71, "d1c9ba", True)
        f.box(x, 12.47, .4, .46, 1.71, 1.8, "dad5c8", detail=True)
    for i in range(13):
        x = 2.33+i*.175
        f.face([(x, 12.41, .23), (x+.26, 12.41, 1.14), (x+.3, 12.41, 1.14), (x+.05, 12.41, .23)], "686864", True)
        f.face([(x, 12.36, 1.14), (x+.26, 12.36, .23), (x+.3, 12.36, .23), (x+.05, 12.36, 1.14)], "756e62", True)
    for j in range(7):
        plant(f, "Brush", -6.31+j*1.28, 12.97, 1.27)
    areas.append(bounds(f, -7.8, 4.7, 10, 15))
    f = view(world, nodes, 187, 123)
    garden(f, -3.18, 8.47, 7.4, 8.65, "a39c87")
    plant(f, "Canopy", .84, 7.74, .91)
    plant(f, "Brush", .76, 7.34, 1.53)
    plant(f, "Brush", -5.48, 9.26, 1.66)
    areas.append(bounds(f, -8.26, 2.17, 4, 13.1))
    f = view(world, nodes, 210, 297)
    f.box(.67, 6.94, 6.51, .16, 0, .44, "b7b5aa", True)
    for x in (-2.53, 1.06, 3.94):
        f.box(x, 6.94, .27, .25, 0, 1.68, "d3cfbd", True)
    for j in range(22):
        x = -2.33+j*.146
        f.wall(x, x+.04, 6.94, .42, 1.51, "767e7c", detail=True)
    for y in (.44, 1.34, 1.52):
        f.wall(-2.53, 1.09, 6.92, y, y+.057, "797876", detail=True)
    plant(f, "Canopy", 2.41, 7.37, .78)
    plant(f, "Brush", 2.62, 7.55, 1.03)
    areas.append(bounds(f, -3, 5, 5, 9))
    return areas


def roadside_fields(world, nodes):
    rng = Random(77)
    areas = []
    f = view(world, nodes, 77, 0)
    garden(f, 0, 12.95, 26, 14.7, "5c6f3a")
    f.box(0, 5.31, 23, .92, .035, .18, "93938a", detail=True)
    for i in range(22):
        x = -.96*11+i*.96
        f.wall(x, x+.024, 4.834, .016, .18, "5a5955", detail=True)
        if i%3 == 1:
            f.wall(x+.05, x+.58, 4.83, .032, .155, "2a3030", detail=True)
        for j in range(6):
            f.face([(x, 4.876+j*.143, .186), (x+.95, 4.876+j*.143, .186),
                    (x+.95, 4.9+j*.143, .186), (x, 4.9+j*.143, .186)], "696860", True)
        plant(f, "Brush", x, rng.uniform(6.67, 8.6), rng.uniform(.52, .96))
        plant(f, "Weeds", x, rng.uniform(6.22, 7.2), rng.uniform(.42, .8))
    for i in range(36):
        plant(f, "Brush", rng.uniform(-16, 16), rng.uniform(9.6, 19.75), rng.uniform(.94, 1.49))
    for x in (-12, -8.7, 11.2, 14.5):
        plant(f, "Canopy", x, 13.5, rng.uniform(.97, 1.35))
    for i in range(58):
        x, z = rng.uniform(2.48, 7.7), rng.uniform(6.72, 11.24)
        f.face([(x-.135, z, .075), (x+.116, z, .075),
                (x+rng.uniform(-.42, .41), z+.16, rng.uniform(1.64, 2.91))],
               rng.choice(["597631", "688533", "42683a"]), True)
    areas.append(bounds(f, -11, 11, 3.1, 18))
    for i in range(10):
        plant(f, "Canopy", -15+i*3.72, 20.31+1.31*math.sin(i), 1.16+.17*math.cos(3*i))
    f = view(world, nodes, 104, 220)
    for i in range(25):
        x = -10.84+i*.92
        if not .23 < x < 2.91:
            plant(f, "Brush", x, rng.uniform(6.4, 10.47), rng.uniform(.78, 1.54))
        plant(f, "Weeds", x, rng.uniform(5.11, 6.16), rng.uniform(.68, 1.43))
    for x in (-10, -5.9, 1.2, 8.97):
        plant(f, "Canopy", x, 14.84, rng.uniform(.91, 1.24))
    for i in range(44):
        x = rng.uniform(.91, 4.95)
        z = rng.uniform(5.57, 7.85)
        top = rng.uniform(.95, 2.9)
        f.face([(x-.057, z, .035), (x+.048, z, .035), (x+.019, z+.16, top)],
               rng.choice(["866744", "a08866", "654c35"]), True)
        f.face([(x, z, top*.51), (x+.047, z+.03, top*.625), (x+.35*math.cos(i), z, top*.89)],
               "846e4b", True)
    for i in range(13):
        plant(f, "Brush", -9+i*1.67, 12.31+1.31*math.sin(i), 1.96+.37*math.cos(3*i))
    for x, z in ((-6.96, 19.36), (-1.17, 20.41), (7.05, 19.62)):
        plant(f, "Canopy", x, z, 1.82)
    tower = f.turn(2.64, 17.34)
    for side in (-1, 1):
        for j in range(6):
            x = side*(2.3-j*.23)
            y = j*2.28
            tower.face([(x, 0, y), (x+.09, 0, y), (x-.135*side+.066, 0, y+2.28),
                        (x-.23*side, 0, y+2.28)], "737874", True)
            tower.face([(x, 0, y), (x+.064, 0, y), (-x+.23*side+.037, 0, y+2.28),
                        (-x+.23*side, 0, y+2.28)], "61685f", True)
    areas.append(bounds(f, -12, 12, 5, 18))
    f = view(world, nodes, 256, 134)
    for j in range(9):
        for k in range(3):
            x = -18+j*4.76
            z = 12+k*5.82
            plant(f, "Canopy", x, z, rng.uniform(.29, .45))
            plant(f, "Brush", x+.25, z, .53)
    garden(f, 0, 16, 42, 21, "6c804a")
    for j in range(51):
        plant(f, "Weeds", rng.uniform(-13, 13), rng.uniform(5.77, 12.54), rng.uniform(.54, 1.24))
    for j in range(17):
        x = -23+j*3.42
        plant(f, "Canopy", x, 30.12+math.cos(j)*2.8, 1.03+.22*math.cos(j*2.77))
    for j in range(13):
        plant(f, "Brush", -11+j*2.49, 16.09+.66*math.sin(j), 1.21+.28*math.sin(j*1.83))
    for y in (5.56, 5.68):
        f.wall(-12.43, 13.46, 7.03, y, y+.029, "49443e", detail=True)
    f.box(-10.08, 10.71, .145, 10.31, 0, 2.06, "959d98", True)
    side = f.turn(-9.98, 15.75, 1j)
    for y in range(13):
        side.wall(0, 9.98, -.014, y*.154, y*.154+.044, "626969", detail=True)
    f.box(-10.09, 7.06, .148, .16, .06, 5.8, "766e65", detail=True)
    f.box(13.39, 7.06, .148, .16, .06, 5.8, "766e65", detail=True)
    areas.append(bounds(f, -18, 22, 6.1, 28))
    return areas


def approaches(world, nodes):
    areas = []
    f = view(world, nodes, 224, 266)
    garden(f, .63, 8.16, 7.67, 9.1, "9c8e73")
    utility_pole(f, .61, 4.35, 7.93, False)
    for x in (-2.57, -1.98):
        plant(f, "Weeds", x, 4.83, .96)
    for j in range(8):
        f.box(4.29, 5.6+j*.81, .066, .065, .04, .64, "b2a793", detail=True)
    f.box(4.29, 8.44, .074, 5.86, .58, .64, "aeaa95", detail=True)
    areas.append(bounds(f, -3.5, 5.1, 3.7, 12))
    f = view(world, nodes, 93, 105)
    utility_pole(f, 4.24, 5.94, 8.03)
    f.box(4.22, 5.76, .48, .108, 1.24, 1.85, "d59b37", detail=True)
    f.wall(4.02, 4.42, 5.689, 1.49, 1.82, "275381", detail=True)
    f.box(5.81, 6.97, .136, 3.14, .06, 2.78, "3a6397", detail=True)
    f.box(7.88, 6.71, 4.64, 4.43, 2.68, 2.89, "536f9e", detail=True)
    areas.append(bounds(f, 3.91, 8.75, 4.9, 9.2))
    f = view(world, nodes, 140, 22)
    garden(f, 0, 10.37, 5.4, 11.75, "918b7b")
    for j in range(5):
        plant(f, "Brush", -2.4, 7.04+j*1.1, .85+j*.11)
    f.box(-6.42, 7.33, 6.26, .31, 2.49, 2.74, "734e3e", True)
    f.wall(-9.48, -3.42, 7.37, .07, 2.51, "77746c", True)
    for x in (-9.48, -3.43):
        f.box(x, 7.3, .35, .42, 0, 2.62, "958879", True)
    for j in range(14):
        f.wall(-9.31, -3.63, 7.32, .11+j*.17, .14+j*.17, "a8a698", detail=True)
    f.wall(-10.23, 6.65, 6.42, 4.69, 4.717, "4f443d", detail=True)
    for x in (-8.52, -4.68, -1.37, 2.37, 5.21):
        f.lantern(x, 6.42, 4.42, .228, .17)
    f = view(world, nodes, 140, 112)
    plant(f, "Canopy", 7.65, 9.73, 1.48)
    for j in range(13):
        plant(f, "Brush", 6.63+j*.085, 2.1+j*2.36, 1.6+.37*math.sin(j))
    scooter(f.turn(-5.12, 11.14, .44+1j), "555758")
    for z in (4.16, 5.24, 9.18):
        planter(f, -4.94, z, .51)
    areas.append(bounds(f, -12, 9, -9, 13.8))
    f = view(world, nodes, 242, 328)
    for x, z in ((-2.31, 4.16), (-2.95, 4.45), (2.76, 5.22), (2.83, 6.73)):
        planter(f, x, z, .54)
    f = view(world, nodes, 35, 53)
    for j in range(3):
        x = -2.51-.37*j
        f.box(x, 3.91, .27, .29, .03, .53, "c0c2b7", detail=True)
        f.box(x, 3.91, .114, .131, .53, .61, "8d918c", detail=True)
    f.box(-2.36, 4.27, .28, .175, .86, 2.35, "8e4133", detail=True)
    f = view(world, nodes, 26, 316)
    scooter(f.turn(-3.32, 3.85, -1j), "3b3b3d")
    f = view(world, nodes, 39, 59)
    for x in (-6.4, -4.6, -2.38, .69, 3.54, 5.1):
        plant(f, "Brush", x, 5.51, 1.31)
    for x in (-6.27, -3.42, .71, 3.28):
        plant(f, "Bamboo", x, 6.73, .62)
    for n, h in ((91, 126), (103, 130)):
        f = view(world, nodes, n, h).turn(0, 0, 1+.047j)
        for j in range(2 if n == 103 else 0, 12):
            plant(f, "Brush", -7.16-.4*math.sin(j), 4.37+j*2.72, 1.76+.25*math.cos(j))
            if j%3 == 0:
                plant(f, "Canopy", -9.63, 6.28+j*2.79, 1.32)
        if n == 91:
            f.box(-7.26, 16.27, .17, 25.62, 0, 1.54, "71695c", detail=True)
    f = view(world, nodes, 15, 165)
    for j in range(5):
        plant(f, "Canopy", -6.56, 5.47+j*5.72, 1.12+.19*math.cos(j))
        plant(f, "Brush", -5.34, 6.95+j*5.14, 1.54)
    for z in (7.31, 13.61, 20.2):
        plant(f, "Palm", 6.85, z, 1.73)
    f = view(world, nodes, 78, 106)
    for j in range(11):
        f.box(-3.62, j*2.71, .105, .11, .01, .94, "a9a99e", True)
        plant(f, "Brush", -5.32, j*2.71, 1.23)
    for y in (.33, .66, .93):
        f.box(-3.62, 13.6, .088, 27.16, y, y+.067, "aeada0", detail=True)
    for z in (4.46, 7.68):
        for i in range(7):
            a, b = math.pi*i/7, math.pi*(i+1)/7
            f.face([(x, z+1.5*math.cos(t), 2.13+.71*math.sin(t)) for x, t in
                    ((4.19, a), (5.96, a), (5.96, b), (4.19, b))], "a2a29b", True)
    areas.append(bounds(f, -6, 7, 2.97, 26.6))
    return areas


def street_fronts(world, nodes):
    areas = []
    f = view(world, nodes, 182, 316)
    for j in range(11):
        frame = f.turn(-5.49, 4.36+j*3.03, -1j)
        frame.box(0, 0, .205, .245, 0, 1.24, "a3a79e", True)
        frame.box(1.52, 0, 3.04, .18, 0, .206, "827d70", True)
        frame.box(1.52, 0, 3.04, .21, 1.15, 1.24, "afb1a9", detail=True)
        for a, b in ((.21, 1.16), (1.16, .21)):
            frame.face([(.07, -.126, a), (.07, -.126, a+.108), (2.97, -.126, b+.108), (2.97, -.126, b)], "d5d4c6", True)
        plant(frame, "Brush", 1.52, 1.34, 1.14)
        if j%2 == 0:
            plant(frame, "Canopy", .49, 2.39, 1.18)
    f.face([(-3.97, 3.16, .02), (-3.85, 3.16, .02), (-3.93, 37.54, .02), (-4.05, 37.54, .02)], "ae4b3e", True)
    utility_pole(f, -4.81, 6.55, 8.6)
    f.wall(-4.76, 5.06, 6.65, 6.75, 6.79, "39332f", detail=True)
    areas.append(bounds(f, -8, -4.51, 2, 38))
    f = view(world, nodes, 74, 224)
    hatchback(f.turn(-6.72, 6.81, complex(-1, -.21)), "e2dfd4")
    hatchback(f.turn(-10.21, 6.45, complex(-1, -.26)), "929894")
    for x in (-5.12, -9.39, -10.4):
        plant(f, "Brush", x, 9.05, .57)
    f.face([(3.96, 3.09, .022), (4.09, 3.09, .022), (4.12, 18.42, .022), (3.99, 18.42, .022)], "ba4a40", True)
    areas.append(bounds(f, -12, -4.6, 3.75, 10))
    f = view(world, nodes, 41, 131)
    utility_pole(f, -3.59, 8.82, 8.35, False)
    utility_pole(f, 4.58, 8.93, 7.95, False)
    f.wall(-3.61, 4.58, 8.84, 5.44, 5.48, "423d3b", detail=True)
    f.wall(-3.61, 4.58, 8.84, 5.89, 5.93, "393632", detail=True)
    f.box(-4.38, 4.56, 1.39, 5.9, 2.79, 2.96, "9e827c", detail=True)
    f.box(-3.82, 3.19, .33, .34, .03, 2.84, "b8aaa0", True)
    for i in range(22):
        x = 4.28+i*.154
        f.wall(x, x+.052, 3.28, .12, 3.11, "8e8b80", detail=True)
    f.box(5.96, 3.33, 3.86, .53, 3.02, 3.26, "a54e42", detail=True)
    f.box(-4.08, 5.66, 1.2, .87, .01, .42, "415c81", detail=True)
    f.box(-3.91, 5.66, .066, 1.01, .42, .46, "697889", detail=True)
    areas.append(bounds(f, -5.55, 6.32, 3.04, 15.85))
    f = view(world, nodes, 152, 40)
    hatchback(f.turn(-5.2, 5.52, complex(-1, -.16)), "dbd9d1")
    scooter(f.turn(.35, 6.88, complex(.91, -.16)), "554246")
    for x, z in ((-2.06, 6.9), (1.92, 6.97), (2.74, 7.17)):
        planter(f, x, z, .52)
    areas.append(bounds(f, -9, 5.5, 3.4, 8.27))
    f = view(world, nodes, 113, 72)
    f.box(7.96, 5.77, 11.76, .33, 0, .63, "796d61", True)
    f.box(7.96, 5.77, 11.87, .44, .62, .71, "988b79", detail=True)
    f.box(2.29, 5.78, .49, .56, 0, 2.22, "918977", True)
    for j in range(8):
        planter(f, 2.73+.59*j, 5.12, .52)
        plant(f, "Brush", 3.33+j*1.17, 6.67, .94)
    scooter(f.turn(-1.36, 4.85, -1j), "463f3c")
    areas.append(bounds(f, 1.88, 13.42, 4.91, 7.22))
    f = view(world, nodes, 177, 31)
    for i in range(3):
        y = 5.44+i*.167
        f.wall(-9.24, 4.15, 9.53, y, y+.029, "4a4241", detail=True)
    for x, z in [(-3.49, 6.01), (-3.53, 6.61), (-3.55, 7.17), (-3.74, 9.84), (3.04, 11.31), (3.02, 11.94), (3.04, 13.37)]:
        planter(f, x, z, .46)
    for j in range(4):
        z = 4.86+j*1.44
        f.box(3.19, z, .254, .284, .016, .057, "7e5747", detail=True)
        for k in range(7):
            a, b = k*math.tau/7, (k+1)*math.tau/7
            f.face([(3.19+.115*math.cos(t), z+.115*math.sin(t), .052)for t in(a, b)]+[(3.19, z, .69)], "c95135", True)
    areas.append(bounds(f, -4.43, 3.42, 4.22, 13.5))
    f = view(world, nodes, 221, 123)
    for x, z in [(4.76, 4.45), (4.58, 5.16), (4.69, 5.98), (4.61, 7.83), (4.77, 9.1), (-5.44, 5.77)]:
        planter(f, x, z, .55)
    scooter(f.turn(-4.99, 6.94), "615748")
    hatchback(f.turn(-7.58, 7.19, 1j), "e4e1d8", True)
    areas.append(bounds(f, -9.79, 4.97, 4.12, 9.19))
    return areas


def grassy_shoulders(world, nodes):
    f = view(world, nodes, 85, 208)
    rng = Random(85)
    for i in range(31):
        z = 2.04+i*1.22
        for j in range(3):
            plant(f, "Weeds", rng.uniform(6.2, 10.3), z+rng.uniform(-.42, .42), rng.uniform(.51, 1.36))
        if i%4 == 0:
            plant(f, "Brush", rng.uniform(8, 11), z, rng.uniform(.59, 1.31))
    for j in range(19):
        plant(f, "Brush", rng.uniform(7.48, 12.05), 3.9+j*1.89, rng.uniform(.59, 1.14))
    for x, z in ((7.5, 12.2), (8.47, 19.11), (9.35, 26.8)):
        f.box(x, z, .115, .11, .013, 3.61, "846844", detail=True)
        for j in range(9):
            base = 1.42+.241*j
            extent = .78*math.cos(j*.81)
            f.face([(x-.061, z, base), (x+.07, z, base), (x+extent, z+.26, base+.66)], "6d5d41", True)
            for side in (-1, 1):
                f.face([(x+extent, z+.21, base+.62), (x+extent+side*.31, z+.3, base+.46),
                        (x+extent+side*.17, z+.19, base+.97)], "67824c", True)
    scooter(f.turn(-4.47, 5.84, complex(.58, -1)), "4a4b4c")
    scooter(f.turn(-4.61, 7.43, complex(.55, -1)), "65433a")
    return [bounds(f, 4, 12, 1, 39)]

def old_market(world, nodes):
    areas = []
    f = view(world, nodes, 136, 57)
    vendor(f, -3.09, 5.49, "b48851", False)
    vendor(f, 4.56, 9.45, "ac5132", False)
    utility_pole(f, -3.33, 4.93, 8.56)
    for i in range(5):
        f.box(-3.19, 4.91, .22, .24, 1.81+.21*i, 1.93+.21*i, "8b7f70", detail=True)
    for z in (10.1, 10.65, 14.58):
        planter(f, -3.58, z, .46)
    for x in (-3.36, -3.09, -2.79):
        f.wall(x, 3.3, 5.13, 6.37+x*.26, 6.404+x*.26, "43413b", detail=True)
    areas.append(bounds(f, -4.12, 5.76, 3.69, 14.7))
    f = view(world, nodes, 19, 329)
    for i in range(2):
        x = 3.87+i*1.37
        for j in range(9):
            a, b = j*math.pi/9, (j+1)*math.pi/9
            f.face([(x+math.cos(t)*.49, 3.26, .12+math.sin(t)*.45+h)
                    for t, h in ((a, 0), (b, 0), (b, .055), (a, .055))], "a7a598", True)
        f.box(x, 3.26, .96, .056, .09, .13, "88837b", detail=True)
    for j in range(5):
        planter(f, 3.18, 4.01+j*.81, .42+.06*math.sin(j))
    f = view(world, nodes, 19, 149)
    for x, z, r in ((-2.96, 4.43, .34), (-3.03, 5.98, .44), (-3.22, 8.31, .39), (3.12, 5.82, .49), (3.12, 6.35, .38)):
        planter(f, x, z, r)
    for i in range(4):
        f.box(3.16, 3.65+i*.4, .57, .36, .06, .44, "645747", detail=True)
        f.box(3.16, 3.65+i*.4, .59, .39, .43, .51, "6e8055", detail=True)
    for x in (3.57, 4.17):
        plant(f, "Hedge", x, 3.32, .64)
    f = view(world, nodes, 34, 146)
    for i in range(4):
        planter(f, -3.76, 6.04+i*.69, .45)
    for x, z in ((-3.58, 9.3), (-3.49, 14.7), (3.62, 6.31)):
        scooter(f.turn(x, z, complex(1, -.073)), "575450" if x > 0 else "3d474b")
    for x, z in ((-3.43, 5.15), (3.94, -5.01)):
        f.box(x, z, .151, .16, .014, 7.26, "77756e", True)
        f.box(x, z, .227, .214, .06, .36, "a9aa9e", detail=True)
        for k in range(3):
            f.box(x, z, .165, .178, .46+k*.4, .61+k*.4, "c8a555", detail=True)
    f.face([(-3.43, 5.15, 6.58), (-3.43, 5.15, 6.62), (3.94, -5.01, 6.35), (3.94, -5.01, 6.31)], "373735", True)
    areas.append(bounds(f, -6, 6, -8.12, 14.77))
    f = view(world, nodes, 35, 143)
    for z in (6.52, 7.87, 10.87):
        f.box(3.86, z, .51, .83, .02, .67, "425657", detail=True)
        f.box(3.84, z, .53, .86, .68, .73, "6c7159", detail=True)
    for z in (12.77, 17.27):
        planter(f, 3.87+z*.021, z, .47)
    scooter(f.turn(-3.56, 8.64, 1), "535251")
    utility_pole(f, 4.1, 14.78, 8.41)
    f.box(3.84, 14.78, .48, .49, 5.38, 6.01, "9a958b", detail=True)
    for dx, x, z in ((-.48, -5.07, 53.33), (0, -5.03, 53.83), (.48, -4.98, 54.6)):
        suspended_line(f, (4.1+dx, 14.78, 8.19), (x, z, 7.79), .94, .03)
        suspended_line(f, (4.1+dx, 14.78, 8.19), (4.57+dx, -4.53, 5.93), .51, .023)
    for end in ((-4.47, 3.98, 5.69), (-4.52, 18.11, 5.41), (4.3, 10.78, 4.31)):
        suspended_line(f, (3.84, 14.78, 5.73), end, .44, .031)
    areas.append(bounds(f, -4, 5.13, 5.85, 18))
    return areas


def crossing_stalls(world, nodes):
    f = view(world, nodes, 20, 57)
    for x in (-11.47, -5.31):
        for z in (29.47, 35.82):
            f.box(x, z, .094, .094, .02, 3.27, "868580", True)
    for z in (29.44, 35.81):
        f.box(-8.34, z, 6.44, .113, 3.12, 3.29, "5c615f", detail=True)
    for i in range(9):
        a, b = 29.13+i*.769, 29.13+(i+1)*.769
        tone = ("376e99", "458ab6", "387ca6")[i%3]
        f.face([(-11.86, a, 3.63), (-4.11, a, 3), (-4.11, b, 3), (-11.86, b, 3.63)], tone, True)
        f.face([(-4.11, a, 3), (-4.11, b, 3), (-4.11, b, 2.69), (-4.11, a, 2.69)], tone, True)
    f.face([(-11.86, 29.13, 3.63), (-4.11, 29.13, 3), (-4.11, 28.68, 2.64), (-11.86, 28.68, 2.86)], "346689", True)
    f.box(-10.91, 32.64, .15, 6.09, .08, 3.31, "81786d", True)
    f.box(-8.78, 35.61, 4.18, .21, .02, 3.19, "656459", True)
    for k, x in enumerate((-9.62, -8.21, -6.73)):
        f.box(x, 30.61, 1.39, 1.04, .03, .93, "806851", True)
        f.box(x, 30.61, 1.45, 1.09, .93, 1, "9d9b8e", detail=True)
        f.box(x, 30.65, 1.37, .76, 1.02, 1.16, "5a7142", detail=True)
        for j in range(5):
            f.box(x-.54+j*.25, 30.33, .207, .36, 1.17, 1.29,
                  ("dbb247", "a96d4f", "89a057")[(k+j)%3], detail=True)
    f.box(-5.79, 33.68, .83, 2.55, .05, .92, "657e70", True)
    f.box(-5.79, 33.68, .92, 2.72, .92, 1.02, "aba69a", detail=True)
    scooter(f.turn(-4.65, 31.03, complex(1, .17)), "555457")
    for i, z in enumerate((37.72, 41.94, 45.72, 51.8, 54.24)):
        tone = ("815b43", "587368", "824138", "54687c", "91846b")[i]
        side = f.turn(-4.34, z, -1j)
        side.box(0, .31, 1.56, .66, .05, .83, tone, detail=True)
        side.box(0, .27, 1.62, .76, .81, .91, "b0a694", detail=True)
        for j in range(3):
            x = -.49+j*.49
            side.box(x, .16, .46, .45, .9, 1.09, "715737", detail=True)
            for k in range(4):
                side.box(x-.16+k*.104, .076, .094, .213, 1.09, 1.21,
                         ("db9a46", "b0523c", "648251", "b7aa79")[(i+j)%4], detail=True)
        for x in (-.736, .736):
            side.box(x, .085, .04, .05, .83, 2.75, "706959", detail=True)
        side.wall(-.76, .76, .06, 2.23, 2.63, tone, detail=True)
        side.wall(-.68, .68, .036, 2.29, 2.58, "c1b08b", detail=True)
    for a, b in ((37.08, 39.47), (43.17, 44.42), (49.54, 50.63)):
        f.face([(-4.11, a, 2.81), (-4.11, b, 2.81), (-4.22, b, 2.47), (-4.21, a, 2.48)], "2e7098", True)
        f.face([(-4.2, a, 2.58), (-4.2, b, 2.58), (-4.22, b, 2.54), (-4.22, a, 2.54)], "d7d5c6", True)
    terrace = bounds(f, -13.17, -4.19, 28.63, 36.11)
    g = view(world, nodes, 36, 135)
    for j in range(8):
        z = 11.47+j*2.63
        g.box(-4.24, z, .28, 2.59, .01, .79, "874535", True)
        g.box(-4.24, z, .34, 2.63, .77, .86, "938575", detail=True)
        g.box(-4.24, z-1.22, .38, .32, .01, 1.63, "8d4537", True)
        for i in range(4):
            y = .119+i*.15
            g.face([(-4.087, z-1.27, y), (-4.087, z+1.27, y),
                    (-4.087, z+1.27, y+.018), (-4.087, z-1.27, y+.018)], "af8272", True)
        for i in range(10):
            zm = z-1.06+i*.236
            g.face([(-4.18, zm, .84), (-4.18, zm+.035, .84),
                    (-4.18, zm+.035, 1.48), (-4.18, zm, 1.48)], "536054", True)
        plant(g, "Brush", -5.81, z, 1.45)
    for x, z, r in ((-7.31, 13.47, 1.51), (-6.63, 16.52, 1.71), (-7.08, 21.38, 1.69), (-7.74, 27.1, 1.53)):
        plant(g, "Canopy", x, z, r)
    g.box(-4.33, 10.41, .196, .21, .01, 3.98, "706c63", True)
    g.box(-4.29, 10.22, .96, .18, 2.17, 4.69, "a19981", detail=True)
    world.wall(g.point(-4.75, 10.11), g.point(-3.83, 10.11), 2.21, 4.65, "ffffff", kind="lingde",
               uvs=[(0, 1), (0, 0), (1, 0), (1, 1)], detail=True)
    for x, z, size in ((3.55, 6.67, .34), (3.64, 7.19, .4), (4.02, 11.44, .49), (4.09, 12.25, .42)):
        planter(g, x, z, size)
    return [terrace, bounds(g, -9.57, -3.96, 10.44, 31.61)]
