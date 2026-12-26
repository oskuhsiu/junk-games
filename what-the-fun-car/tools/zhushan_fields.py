from math import ceil, cos, sin
from random import Random

import shapely as geo
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import substring

from zhushan_facades import tint
from zhushan_landmarks import Frame
from zhushan_neighborhoods import mound
from zhushan_yards import bounds, plant, planter, view


def planting_stream(word_offset, seed=20261219):
    rng = Random(seed)
    rng.getrandbits(32 * word_offset)
    return rng


def banana_clump(frame, height, rng):
    frame.box(0, 0, .17, .18, 0, height, "73623c", detail=True)
    for i in range(10):
        angle = i * 2.4 + height
        leaf = frame.turn(0, 0, complex(cos(angle), sin(angle)))
        color = rng.choice(("659334", "84a13d", "486b2a", "436c32"))
        lift = rng.uniform(.15, .55)
        root = (0, 0, height-.17)
        bend = (0, .61, height+lift)
        tip = (0, 1.64, height+2*lift-.71)
        for side in (-1, 1):
            shade = tint(color, 1+side*.13)
            elbow = (.29*side, .67, bend[2]-.08)
            end = (.19*side, 1.35, tip[2]-.09)
            leaf.face([root, bend, elbow], shade, True)
            leaf.face([bend, elbow, end, tip], shade, True)


def cultivated_plot(frame, ground, length, width, spacing, crop, rng):
    world = frame.world
    soil = {"orchard": "938550", "beds": "94734d", "net": "726c50", "stubble": "b09a63"}
    world.flat(ground, .031, tint(soil[crop], rng.uniform(.93, 1.08)), "grain", 4.8)
    interior = ground.buffer(-spacing * .48, quad_segs=1)
    count = int(width / spacing)
    for index in range(count):
        offset = spacing * (index - (count-1)/2)
        row = frame.turn(offset, 0)
        line = LineString([(p.real, p.imag) for p in (row.base, row.point(0, length))])
        for part in geo.get_parts(line.intersection(interior)):
            if part.length < spacing:
                continue
            start, end = (line.project(Point(p)) for p in (part.coords[0], part.coords[-1]))
            if crop == "stubble":
                world.slab(row.point(0, start), row.point(0, end), .29, .049, "b49c64", detail=True)
                for z in range(ceil(start), int(end), 5):
                    plant(row, "Weeds", .27, z, rng.uniform(.24, .58))
            elif crop == "orchard":
                world.slab(row.point(0, start), row.point(0, end), 1.46, .046, "635938", detail=True)
                for z in range(ceil(start), int(end), 5):
                    plant(row, "Canopy", rng.uniform(-.15, .15), z, rng.uniform(.38, .53))
                    plant(row, "Brush", .51, z+.13, rng.uniform(.37, .73))
            elif crop == "net":
                top = 2.38 + .08 * sin(index)
                for side in (-1, 1):
                    x = side*spacing*.46
                    row.face([(0, start, top+.41), (0, end, top+.41), (x, end, top), (x, start, top)],
                             "898f87" if side == -1 else "a7aea3")
                    bays = ceil(part.length / 5)
                    for j in range(bays+1):
                        z = start + part.length * j / bays
                        row.wall(x-.04, x+.04, z, 0, top, "868376", detail=True)
                        row.face([(0, z, top+.43), (x, z, top+.02), (x, z+.063, top+.02),
                                  (0, z+.063, top+.43)], "d0cabc", True)
                    row.face([(x, start, top), (x, end, top), (x, end, top-.42), (x, start, top-.42)],
                             "687267", True)
                for x in (-1.4, 0, 1.4):
                    world.slab(row.point(x, start), row.point(x, end), .9, .14, "556f38", detail=True)
                    for z in range(ceil(start), int(end), 4):
                        plant(row, "Brush", x, z, rng.uniform(.41, .74))
            else:
                color = rng.choice(("799139", "759541", "5e843e", "59743b"))
                for z in range(ceil(start), int(end), 4):
                    far = min(end, z+3.94)
                    h = rng.uniform(.14, .26)
                    row.face([(-.33, z, h), (-.33, far, h), (.33, far, h), (.33, z, h)], color, True)
                    for side in (-1, 1):
                        x = side*spacing*.36
                        row.face([(.33*side, z, h), (.33*side, far, h), (x, far, .035), (x, z, .035)],
                                 tint(color, .87 + .11*side), True)
                    for y in (z, far):
                        row.face([(-.33, y, h), (.33, y, h), (.64, y, .035), (-.64, y, .035)], "765638", True)
                    plant(row, "Brush", rng.uniform(-.18, .18), z+.46, h+.24)
                    plant(row, "Weeds", .09, (z+far)*.5, h+.44)


def old_burial_ground(world, roads, allocate, rng):
    east = next(r.line for r in roads if r.tags["osm_id"] == 493765408)
    west = next(r.line for r in roads if r.tags["osm_id"] == 493765409)
    for line, side, start, end, depth in (
        (east, -1, 24, 162, 31), (east, 1, 50, 206, 43), (east, 1, 258, 361, 25),
        (east, -1, 185, 300, 21), (east, -1, 340, 394, 25), (east, -1, 399, 536, 46),
        (east, 1, 414, 479, 20), (east, -1, 548, 570, 15),
        (west, -1, 144, 189, 29), (west, 1, 162, 260, 42), (west, -1, 199, 295, 39),
        (west, 1, 472, 546, 17), (west, -1, 487, 623, 52),
    ):
        reach = substring(line, start, end)
        strip = reach.offset_curve(side*5, join_style="mitre").buffer(side*depth, single_sided=True)
        plot = allocate(strip)
        world.flat(plot, .023, rng.choice(("667c47", "6b7941", "78884a")), "leaves", 5.2)
        clear = plot.buffer(-2.6)
        geo.prepare(clear)
        for d in range(start, end, 4):
            a, b = (complex(*line.interpolate(t).coords[0]) for t in (d, d+1))
            verge = Frame(world, a, (b-a)*side*1j)
            z = 8.6+sin(d*.12)
            p = verge.point(0, z)
            if geo.contains_xy(clear, p.real, p.imag):
                plant(verge, "Weeds", 0, z, rng.uniform(.65, 1.18))
                if sin(d*.07) > .18:
                    plant(verge, "Brush", 1.03, z+.32, rng.uniform(.66, 1.24))
        at = start + 4
        while at < end:
            a, b = (complex(*line.interpolate(d).coords[0]) for d in (at, at+2))
            patch = Frame(world, a, (b-a)*side*1j)
            for j in range(rng.randint(2, 5)):
                x = j*4.5 - 4.1
                z = rng.uniform(9, min(18, depth))
                for _ in range(rng.randrange(1, 6)):
                    grave = patch.turn(x+rng.uniform(-.38, .38), z, 1+rng.uniform(-.45, .44)*1j)
                    if geo.contains_xy(clear, grave.base.real, grave.base.imag):
                        stone = rng.choice(("988f7d", "ae9e8d", "925e45", "6d6963", "b5b09b"))
                        mound(grave, 0, .38, 1.32, rng.uniform(.37, .84), ("62623a", "625537", "777447"))
                        grave.box(0, -.67, 1.95, .47, .023, .24, stone, detail=True)
                        top = rng.uniform(.77, 1.36)
                        grave.box(0, -.58, .83, .18, .23, top, tint(stone, .83), detail=True)
                        if top > 1.07:
                            grave.box(0, -.58, 1.08, .34, top, top+.11, stone, detail=True)
                            grave.wall(-.27, .27, -.69, .32, top-.08, "524947", detail=True)
                        for sign in (-1, 1):
                            wing = grave.turn(sign*1.12, -.98, 1+.49j*sign)
                            wing.box(0, 0, .21, 1.05, .026, .42, stone, detail=True)
                        plant(grave, "Weeds", -1.24, .11, rng.uniform(.61, 1.46))
                    z += 5.6
            at += rng.randint(22, 36)


def draw_fields(world, roads, paths, pavement, blocks, nodes, exclusions):
    rng = Random(493765408)
    occupied = [area.buffer(.91, quad_segs=2) for area in exclusions]
    occupied.extend(line.buffer(2.4) for _, line in paths)
    occupied.extend(geo.get_parts(pavement.buffer(1.94, quad_segs=2)))
    streets = geo.STRtree([road.line for road in roads])
    for _, lot, front in blocks:
        occupied.append(lot.buffer(4.2, quad_segs=2))
        if front:
            a, b = front
            center = (a+b)/2
            point = Point(center.real, center.imag)
            distance = streets.geometries[streets.nearest(point)].distance(point)
            out = 1j*min(18, distance)*(b-a)/abs(b-a)
            occupied.append(Polygon([(p.real, p.imag) for p in (a, b, b+out, a+out)]))
    protected = geo.STRtree(occupied)
    reservations = []

    def allocate(shape):
        obstacles = protected.geometries[protected.query(shape, predicate="intersects")]
        overlap = [p for p in reservations if p.intersects(shape)]
        clear = shape.difference(geo.union_all([*obstacles, *overlap]))
        parts = [p for p in geo.get_parts(clear) if p.area > 18]
        reservations.extend(parts)
        return geo.MultiPolygon(parts)

    riverside = next(r.line for r in roads if r.tags["osm_id"] == 626767921)
    channel = riverside.offset_curve(-15.3, quad_segs=2)
    for width, course in (
        (8.4, [*channel.coords, (257, -88), (249, -130), (239, -148)]),
        (6.6, [(526, -84), (558, -44), (534, 4), (536, 39), (551, 78), (598, 118),
               (650, 151), (681, 185), (671, 208), (619, 254), (577, 272), (562, 290),
               (545, 337), (511, 398), (508, 420), (520, 416), (554, 443), (596, 483), (627, 479),
               (656, 452), (684, 447), (710, 464), (724, 494), (712, 519), (663, 574), (624, 607)]),
        (4.1, [(-192, -630), (-157, -681), (-132, -697), (-91, -684), (-64, -673),
               (-29, -683), (10, -716), (48, -789), (68, -806), (92, -824), (154, -828),
               (248, -820), (300, -853), (349, -840), (401, -889), (472, -881), (540, -872)]),
        (3.6, [(-53, 535), (-58, 605), (-61, 654), (-41, 698), (4, 733), (48, 763),
               (74, 830), (91, 882), (146, 960)]),
    ):
        line = LineString(course)
        bank = allocate(line.buffer(width+2, quad_segs=2))
        world.flat(bank, .029, "938669", "grain", 2.6)
        water = bank.intersection(line.buffer(width-.7))
        world.flat(water, .044, "637b73", "grain", 7.8)
        shore = bank.buffer(-1).difference(water.buffer(.31))
        for d in range(2, int(line.length)-3, 5):
            a, b = (complex(*line.interpolate(n).coords[0]) for n in (d, d+2))
            f = Frame(world, a, b-a)
            for side in (-1, 1):
                edge = side*width
                p = f.point(edge, 0)
                if rng.random() < .31 or not geo.contains_xy(shore, p.real, p.imag):
                    continue
                plant(f, "Weeds", edge, 0, rng.uniform(.61, .99))
                if rng.random() < .34:
                    plant(f, "Brush", edge, -.29, rng.uniform(.57, .94))
    guilin = Frame(world, 663+574j, 49-55j)
    for sign in (-1, 1):
        for j in range(11):
            x, z = sign*6.11, 6.47+3.75*j
            guilin.face([(x, z, .05), (x, z+3.75, .05), (x*1.24, z+3.75, 1.81),
                         (x*1.24, z, 1.81)], "777463" if sign < 0 else "617048")
            plant(guilin, "Brush", x*1.23, z+1.28, 1.13+.49*sin(j))
            if j%3 == 0:
                plant(guilin, "Camphor", x*1.82, z+3.29, 1.47+.25*cos(j))
    shoal = [(-6, 7), (-5.98, 29.47), (-1.72, 22.28), (-.63, 14.42), (-3.36, 9.79)]
    world.flat(Polygon([(p.real, p.imag) for p in (guilin.point(*q) for q in shoal)]), .073, "a49a82", "grain", 2.52)
    for i in range(36):
        mound(guilin, -4.14+1.26*sin(i*4.3), 11.18+i*.31, .28+.13*cos(i), .17+.08*sin(i),
              ("756a57", "958f7a", "b2aa94"))
    guilin.box(0, 32.6, 12.21, .53, .05, .27, "8c8370")
    xiangxue = Frame(world, -201-843j, .643-.766j)
    for frame, left, right, near, far in (
        (view(world, nodes, 248, 145), 1, 14, 4, 22), (view(world, nodes, 249, 165), 3, 17, 12, 27),
        (view(world, nodes, 169, 34), -19, -3, 13, 30), (xiangxue, -17, 19, 5, 21),
    ):
        patch = allocate(bounds(frame, left, right, near, far))
        world.flat(patch, .027, "647436", "leaves", 4.6)
        clear = patch.buffer(-1.85)
        for z in range(near+2, far, 3):
            for x in range(left+2, right, 3):
                clump = frame.turn(x+rng.uniform(-.7, .7), z+rng.uniform(-.7, .7))
                if geo.contains_xy(clear, clump.base.real, clump.base.imag):
                    banana_clump(clump, rng.uniform(1.31, 3.05), rng)

    palms = allocate(bounds(xiangxue, -26, 26, 21, 43))
    world.flat(palms, .031, "586b3d", "leaves", 4.8)
    for x in range(-23, 24, 3):
        for z in (25, 31, 39):
            u, v = x+rng.uniform(-1.1, 1.1), z+rng.uniform(-1.3, 1.3)
            if palms.contains(bounds(xiangxue, u-2, u+2, v-2, v+2)):
                plant(xiangxue, "Palm", u, v, rng.uniform(1.56, 2.49))

    anding = view(world, nodes, 260, 256)
    orchard = allocate(bounds(anding, 5.7, 24, 15, 49))
    world.flat(orchard, .027, "907947", "grain", 3.4)
    for x in range(8, 24, 3):
        for z in range(17, 49, 3):
            if not orchard.contains(bounds(anding, x-1.3, x+1.3, z-1.3, z+1.3)):
                continue
            tree = anding.turn(x, z)
            height = rng.uniform(1.08, 1.79)
            tree.box(0, 0, .113, .114, 0, height, "938153", detail=True)
            for i in range(8):
                angle = i*.785+height
                leaf = tree.turn(0, 0, complex(cos(angle), sin(angle)))
                h = height + rng.uniform(-.38, .39)
                leaf.face([(0, 0, height), (.27, .78, h), (0, 1.15, h-.13), (-.27, .78, h)],
                          rng.choice(("3e7228", "729736", "588239")), True)

    tunnels = view(world, nodes, 260, 348)
    shade = allocate(bounds(tunnels, 19, 33, 7, 20))
    world.flat(shade, .03, "737552", "grain", 3.7)
    for x in (23, 28.83):
        if not shade.contains(bounds(tunnels, x-2.9, x+2.9, 8, 18)):
            continue
        for z in (8, 18):
            for side in (-1, 1):
                tunnels.box(x+side*2.83, z, .12, .12, 0, 1.8, "8a8479", detail=True)
        for j in range(-5, 5):
            a, b = x+j*.57, x+(j+1)*.57
            h, k = (1.8+1.33*cos(i*.314) for i in (j, j+1))
            tunnels.face([(a, 8, h), (b, 8, k), (b, 18, k), (a, 18, h)], "c7c8b5")
            for z in (8, 10.5, 13, 15.5, 18):
                tunnels.face([(a, z, h+.026), (b, z, k+.026), (b, z+.08, k+.026), (a, z+.08, h+.026)],
                             "8a8c80", True)

    earthworks = allocate(Polygon([(469, -600), (482, -681), (549, -693), (540, -594)]))
    world.flat(earthworks, .034, "a58e73", "grain", 3.6)
    for line, width in (([(485, -641), (499, -660), (529, -674)], 3.9),
                        ([(533, -682), (523, -632), (526, -597)], 4.3),
                        ([(508, -657), (504, -605)], 1.25)):
        wheel_rut = LineString(line).buffer(width/2, quad_segs=2)
        world.flat(wheel_rut.intersection(earthworks), .047, "b39a78", "grain", 2.9)
    for x, z, radius in ((484, -616, 4), (491, -621, 6), (501, -674, 3), (511, -665, 4), (532, -650, 3)):
        if earthworks.contains(Point(x, z).buffer(radius)):
            dirt = Frame(world, complex(x, z), 1)
            mound(dirt, 0, 0, radius, radius*.38, ("85664d", "9c8062", "937354"))
            for j in range(8):
                plant(dirt, "Weeds", radius*.94*cos(j*.72), radius*.94*sin(j*.72), rng.uniform(.53, .86))

    for vertices, color in (
        ([(590, 369), (622, 372), (648, 359), (668, 377), (646, 410)], "548272"),
        ([(-143, -940), (-84, -962), (-52, -948), (-117, -918)], "a58968"),
        ([(964, 116), (988, 111), (1027, 134), (995, 166), (972, 158)], "ac965f"),
    ):
        world.flat(allocate(Polygon(vertices)), .034, color, "grain", 3.6)

    clearing = allocate(Polygon([(-598, -817), (-570, -855), (-544, -873), (-519, -855), (-579, -800)]))
    world.flat(clearing, .027, "82934a", "leaves", 6.7)
    for x, z, height in ((-570, -830, 1.81), (-557, -837, 1.69), (-548, -853, 1.97)):
        if clearing.contains(Point(x, z).buffer(4.5)):
            plant(Frame(world, complex(x, z), 1), "Banyan", 0, 0, height)

    fangping = view(world, nodes, 59, 97)
    for side in (-1, 1):
        verge = allocate(bounds(fangping, side*5, side*19, -18, 49))
        world.flat(verge, .026, "60723f", "leaves", 5.2)
        for i in range(-16, 48, 2):
            if verge.contains(bounds(fangping, side*7.26, side*9.94, i-.91, i+.91)):
                plant(fangping, "Brush", side*8.64, i, rng.uniform(1.12, 1.73))
                plant(fangping, "Weeds", side*7.41, i+.55, .94)
            if i % 4 == 0 and verge.contains(bounds(fangping, side*8.3, side*16.3, i-4, i+4)):
                plant(fangping, rng.choice(("Banyan", "Camphor")), side*12.3, i, rng.uniform(1.43, 1.89))

    dazhong = view(world, nodes, 187, 303)
    yard = allocate(bounds(dazhong, -7.2, 6.9, 5.1, 17.2))
    world.flat(yard, .025, "856f57", "grain", 2.6)
    for x, z in ((-2.51, 12.41), (2.62, 10.86)):
        if yard.contains(bounds(dazhong, x-1.9, x+1.9, z-1.9, z+1.9)):
            plant(dazhong, "Camphor", x, z, 1.45)
            plant(dazhong, "Weeds", x-1.1, z-.37, .89)

    gravel = view(world, nodes, 72, 315)
    parking = allocate(bounds(gravel, -4, 13, 5, 97))
    world.flat(parking, .027, "9e917c", "grain", 2.9)
    for z in range(6, 95, 2):
        if parking.contains(bounds(gravel, 9, 12, z-1, z+1)):
            plant(gravel, "Weeds", 10.62, z, rng.uniform(.9, 1.6))
            if z % 6 == 0:
                plant(gravel, "Brush", 11, z, 1.23)

    garden = Frame(world, -690-358j, -1-.42j)
    pots = allocate(bounds(garden, -9, 9, 4.56, 7.27))
    world.flat(pots, .032, "948164", "grain", 2.1)
    for x in (-7.2, -5.86, -3.31, 1.67, 3.08, 4.55, 7.23):
        if pots.contains(bounds(garden, x-.81, x+.81, 5, 6.83)):
            if x in (-7.2, 3.08, 7.23):
                garden.box(x, 5.9, .86, .81, .03, .39, "95573c", detail=True)
                plant(garden, "Canopy", x, 5.9, rng.uniform(.32, .41))
            else:
                planter(garden, x, 5.66, rng.uniform(.49, .76))

    for crop, spacing, plots in (
        ("orchard", 5.2, (
            (113-1024j, 121-950j, 21), (405-934j, 412-912j, 20),
            (518+214j, 590+227j, 28), (813+54j, 801+112j, 29), (916-28j, 952+4j, 26),
            (818+248j, 795+302j, 22), (230+643j, 279+652j, 23),
        )),
        ("beds", 1.8, (
            (17-872j, 26-842j, 27), (-25-795j, 12-805j, 20), (-209-794j, -174-800j, 13),
            (498-574j, 541-576j, 16), (177+273j, 169+300j, 19), (-697-359j, -715-367j, 13),
            (781+85j, 805+146j, 20), (842+165j, 806+206j, 15),
            (910+203j, 981+252j, 21), (809+312j, 801+332j, 15), (654+476j, 696+442j, 29),
            (-364+955j, -333+912j, 19), (-125+977j, -109+949j, 31), (-24+731j, 7+753j, 19),
        )),
        ("net", 5.7, (
            (-129-871j, -33-906j, 37), (897+375j, 865+492j, 26),
            (751+178j, 778+220j, 39), (984+38j, 1017+9j, 41),
        )),
        ("stubble", 1.65, (
            (362-935j, 406-943j, 27), (777+98j, 751+102j, 18), (735+248j, 760+318j, 31),
            (790+460j, 854+467j, 35), (-104+931j, -140+942j, 23),
        )),
    ):
        for a, b, width in plots:
            frame = Frame(world, a, b-a)
            length = abs(b-a)
            site = allocate(bounds(frame, -width/2, width/2, 0, length))
            cultivated_plot(frame, site, length, width, spacing, crop, rng)

    for track in (
        [(131, 569), (169, 598), (214, 612), (237, 626), (284, 635)],
        [(213, 781), (244, 758), (302, 727)],
        [(229, 625), (223, 672), (184, 705)],
    ):
        world.flat(allocate(LineString(track).buffer(1.37)), .032, "9c8a69", "grain", 3.6)

    old_burial_ground(world, roads, allocate, rng)

    dayong = next(r for r in roads if r.tags["osm_id"] == 643848955)
    start, end = (complex(*p) for p in dayong.line.coords)
    edge = Frame(world, start, (end-start)*1j)
    setback = dayong.width/2 + 3.2
    grove = allocate(bounds(edge, -118, -8, setback-1.21, setback+19))
    world.flat(grove, .028, "657442", "leaves", 5.3)
    for i in range(10, 113, 4):
        if not grove.covers(bounds(edge, -i-4, -i, setback-1.04, setback+2.1)):
            continue
        edge.box(-i-2, setback, 3.98, .25, .026, .61, "87837b", detail=True)
        edge.box(-i-2, setback, 4, .32, .61, .68, "a19f93", detail=True)
        edge.wall(-i-3.92, -i, setback-.13, .034, .14, "65685a", detail=True)
        if i in (26, 34, 54, 58, 82, 86, 90):
            planter(edge, -i-1.77, setback-.63, rng.uniform(.41, .67))
            planter(edge, -i-.89, setback-.67, rng.uniform(.31, .44))
        for x in (-i-1.11, -i-2.63):
            plant(edge, "Weeds", x, setback+.34, rng.uniform(.89, 1.39))
            plant(edge, "Brush", x, setback+1.22, rng.uniform(.93, 1.48))
        for z in (setback+4.28, setback+11.33):
            x = -i-rng.uniform(.14, 3.86)
            if grove.contains(bounds(edge, x-3.8, x+3.8, z-3.8, z+3.8)):
                plant(edge, rng.choice(("Banyan", "Camphor")), x, z, rng.uniform(1.33, 1.94))

    for kind, radius, offset, stretches in (
        ("Bamboo", 7, 28082, (
            [(-614, -756), (-568, -792), (-519, -836)], [(-532, -878), (-576, -837)],
            [(-664, -695), (-697, -647), (-744, -611)], [(-366, -862), (-391, -836), (-369, -762)],
            [(-140, -931), (-105, -911), (-61, -936)], [(-71, -824), (-51, -800), (-13, -809)],
            [(17, -730), (37, -768), (64, -794)], [(233, -837), (279, -855), (312, -880)],
            [(477, 426), (503, 448), (535, 468)], [(504, 205), (543, 247), (623, 202)],
            [(-91, 687), (-110, 746), (-85, 798)], [(15, 481), (65, 461), (108, 473)],
            [(-174, 758), (-178, 826), (-117, 886)], [(584, 513), (614, 566), (591, 632)],
            [(88, 548), (48, 568), (13, 578)], [(151, 688), (173, 737), (173, 787)],
            [(223, 689), (244, 682), (266, 681)], [(395, 613), (381, 626)],
            [(-198, -697), (-156, -729), (-119, -735)], [(500, 344), (494, 394)],
            [(-1014, -53), (-981, -91), (-953, -132)],
        )),
        ("Canopy", 13, 32216, (
            [(-576, -744), (-550, -771), (-506, -805), (-444, -845)],
            [(-486, -883), (-420, -888), (-384, -928)], [(-585, -819), (-526, -867)],
            [(-712, -702), (-689, -746), (-628, -733)], [(-777, -559), (-697, -582), (-664, -548)],
            [(-903, -356), (-860, -398), (-840, -449)], [(-1007, -124), (-983, -98)],
            [(-386, -701), (-338, -678), (-269, -615), (-193, -596)],
            [(-169, -837), (-139, -827), (-126, -791)], [(-138, -766), (-141, -710), (-163, -680)],
            [(-53, -1015), (-20, -1032), (19, -1032), (54, -1034)],
            [(-16, -974), (33, -983), (66, -955)], [(31, -888), (52, -849), (6, -817)],
            [(63, -799), (99, -804), (132, -807)],
            [(97, -945), (124, -916), (181, -914)], [(247, -882), (329, -911), (363, -893)],
            [(569, -139), (615, -97), (580, -46)], [(550, 39), (570, 74), (636, 126), (649, 162)],
            [(600, 311), (663, 283), (681, 190)], [(917, 156), (903, 283), (887, 320)],
            [(827, 371), (795, 410), (754, 413)], [(528, 492), (579, 570), (580, 631)],
            [(-572, 766), (-531, 779), (-491, 795), (-503, 867)], [(-599, 788), (-573, 818)],
            [(-496, 904), (-461, 911)], [(-190, 701), (-135, 672), (-109, 591)],
            [(186, 21), (210, -23), (221, -76), (206, -102)],
            [(137, 91), (157, 53), (184, 17)], [(177, 327), (150, 311)],
            [(-11, 557), (-16, 606), (-22, 662), (18, 687), (43, 692)],
            [(343, 613), (317, 665), (326, 708)], [(505, 545), (478, 627), (498, 681)],
            [(238, 831), (257, 887), (301, 897)], [(124, 867), (158, 916)],
            [(867, 384), (853, 421)], [(898, 479), (928, 419), (931, 375)],
            [(42, -811), (24, -799), (1, -780)], [(-37, -858), (-82, -843), (-101, -818)],
            [(-31, 551), (1, 512), (48, 491), (97, 502)], [(-54, 584), (-56, 679), (-15, 761)],
            [(-5, 657), (82, 677), (137, 710), (162, 813)], [(62, 750), (79, 813), (148, 883), (168, 945)],
            [(368, 479), (426, 469), (457, 423)], [(391, 662), (372, 686)], [(475, 868), (515, 790)],
        )),
        ("Brush", 6, 39097, (
            [(149, 247), (178, 259), (197, 265), (205, 283), (201, 299)],
            [(116, 207), (128, 162), (146, 115)], [(145, 81), (168, 40)],
            [(-129, -794), (-89, -799), (-45, -766)], [(-121, -961), (-57, -967), (-8, -1006)],
            [(-617, -744), (-557, -729)], [(-574, -806), (-520, -853), (-484, -866)],
            [(276, -868), (333, -857), (387, -881)], [(543, -681), (534, -610)],
            [(513, 387), (538, 341), (556, 291)], [(657, 468), (669, 423), (647, 413)],
            [(-246, 743), (-217, 769)], [(-538, 774), (-476, 785)], [(-463, 856), (-464, 881)],
            [(132, 510), (170, 484), (233, 478)], [(344, 559), (381, 589)],
            [(153, 610), (156, 645), (173, 667)], [(356, 788), (335, 871), (305, 947)],
            [(420, 645), (407, 738), (396, 826), (420, 922)],
            [(378, 561), (402, 590), (394, 640)], [(194, 712), (213, 728), (254, 706)],
        )),
        ("Brush", 6, 41430, (
            [(114, 497), (105, 575), (99, 632)], [(357, 497), (428, 564)],
            [(816, 338), (855, 381)], [(900, 334), (942, 353)], [(834, 458), (804, 448)],
            [(-538, -68), (-545, -55)], [(-603, -19), (-622, -42), (-631, -59)],
        )),
    ):
        rng = planting_stream(offset, 493765408)
        for points in stretches:
            tree_line = LineString(points)
            patch = allocate(tree_line.buffer(radius, quad_segs=2))
            world.flat(patch, .021, rng.choice(("5e703c", "6e773d", "687946")), "leaves", 5.3)
            open_space = patch.buffer(-radius*.37)
            geo.prepare(open_space)
            for m in range(0, int(tree_line.length), int(radius*.51)):
                a, b = (complex(*tree_line.interpolate(d).coords[0]) for d in (m, m+.7))
                frame = Frame(world, a, b-a)
                x = rng.uniform(-.59, .59)*radius
                p = frame.point(x, 0)
                if geo.contains_xy(open_space, p.real, p.imag):
                    species = rng.choice(("Camphor", "Banyan")) if kind == "Canopy" else kind
                    plant(frame, species, x, 0, rng.uniform(.89, 1.68))
                    plant(frame, "Weeds", x+.54, .47, rng.uniform(.83, 1.67))
                    if kind != "Brush":
                        plant(frame, "Brush", x-.96, .38, rng.uniform(.74, 1.38))
    return reservations
