from base64 import b64encode
from io import BytesIO
from math import ceil, cos, pi, sin, tau
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString, Point, Polygon


VERMILION = "ad3427"
LACQUER = "672824"
GOLD = "f2be52"
JADE = "2b786d"
STONE = "c7c2ad"
SHADOW = "382823"
PLAQUES = [
    ("宮興連", "632820", "f6bf53"),
    ("帝上天玄", "973337", "ffd266"),
    ("宮德福", "dfb052", "9d3024"),
    ("了來爾", "222754", "ffda8a"),
    ("爺眾大", "a44239", "f8ddb1"),
]


def lettering(world):
    image = Image.new("RGB", (256, 64 * len(PLAQUES)))
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(str(Path(__file__).parents[1] / "assets/type/NotoSansTC-Variable.ttf"), 49)
    font.set_variation_by_axes([800])
    for i, (text, back, ink) in enumerate(PLAQUES):
        y = i * 64
        draw.rectangle((0, y, 255, y + 63), f"#{back}")
        draw.rectangle((4, y + 4, 251, y + 59), outline=f"#{ink}", width=2)
        for j, ch in enumerate(text):
            draw.text((128 + (j - (len(text) - 1) / 2) * 57, y + 29), ch, font=font, anchor="mm", fill=f"#{ink}")
    stream = BytesIO()
    image.save(stream, format="WEBP", quality=92)
    world.materials["plaques"] = b64encode(stream.getvalue()).decode("ascii")


class Frame:
    def __init__(self, world, base, inward):
        self.world = world
        self.base = base
        self.inward = inward / abs(inward)

    def point(self, x, z):
        return self.base + self.inward * complex(z, x)

    def turn(self, x, z, direction=1):
        return Frame(self.world, self.point(x, z), self.inward * direction)

    def face(self, corners, color, detail=False, solid=False):
        points = []
        for x, z, y in corners:
            p = self.point(x, z)
            points.append((p.real, y, p.imag))
        self.world.face(points, color, detail=detail, solid=solid)

    def wall(self, x1, x2, z, low, high, color, solid=False, detail=False):
        self.world.wall(self.point(x1, z), self.point(x2, z), low, high, color, solid=solid, detail=detail)

    def box(self, x, z, width, depth, low, high, color, solid=False, detail=False):
        a, b = x - width / 2, x + width / 2
        c, d = z - depth / 2, z + depth / 2
        ring = [self.point(u, v) for u, v in [(a, c), (b, c), (b, d), (a, d)]]
        for p, q in zip(ring, ring[1:] + ring[:1]):
            self.world.wall(p, q, low, high, color, solid=solid, detail=detail)
        self.world.slab(self.point(a, z), self.point(b, z), depth, high, color, detail=detail, solid=solid)

    def plaque(self, index, x, z, width, low, high):
        top, bottom = (index + .025) / len(PLAQUES), (index + .975) / len(PLAQUES)
        self.world.wall(self.point(x - width / 2, z), self.point(x + width / 2, z), low, high, "ffffff",
                        kind="plaques", uvs=[(.01, bottom), (.01, top), (.99, top), (.99, bottom)])

    def lantern(self, x, z, y, radius, tassel):
        sides = [(x + radius * cos(i * pi / 3), z + radius * sin(i * pi / 3)) for i in range(6)]
        low, high = y - radius * .53, y + radius * .53
        for i, (a, b) in enumerate(zip(sides, sides[1:] + sides[:1])):
            self.face([(*a, high), (*b, high), (x, z, y + radius * 1.08)], "ff7644", True)
            self.face([(*a, low), (*a, high), (*b, high), (*b, low)], "f55332" if i % 2 else "df3621", True)
            self.face([(*b, low), (*a, low), (x, z, y - radius * 1.03)], "bd251c", True)
        self.wall(x - radius * .18, x + radius * .18, z, y - radius - tassel, y - radius * .85, GOLD,
                  detail=True)

    def row(self, width, z, y, count, radius, tassel=.16):
        self.wall(-width / 2, width / 2, z, y + radius, y + radius + .028, "3c302b", detail=True)
        for i in range(count):
            self.lantern(width * ((i + .5) / count - .5), z, y, radius, tassel)

    def tree(self, x, z, radius, top):
        self.box(x, z, .22 * radius, .22 * radius, 0, top - radius * .6, "74503b")
        for dx, dz, scale, tint in [(-.57, .11, .65, "457343"), (.52, -.23, .67, "538a39"),
                                     (0, .33, .91, "689a45"), (-.11, -.44, .6, "4e7937")]:
            a = x + radius * dx
            b = z + radius * dz
            r = radius * scale
            h = top - radius * 1.34 + .5 * r
            ring = [(a + r * cos(i * tau / 7), b + r * sin(i * tau / 7), h) for i in range(7)]
            for u, v in zip(ring, ring[1:] + ring[:1]):
                self.face([u, v, (a, b, h + .91 * r)], tint, True)
                self.face([v, u, (a, b, h - .71 * r)], "345d37", True)

    def roof(self, radius, half_depth, eave, rise, tile="be5230", ornate=False):
        lift = min(1.04, radius * .17)
        stations = [(-1, 1), (-.89, .31), (-.66, 0), (.66, 0), (.89, .31), (1, 1)]
        sections = [(0, 1), (.48, .37), (1, 0)]
        for side in (-1, 1):
            def at(u, upsweep, v, slope, offset=0):
                return (radius * u * (.91 + .09 * v), half_depth * v * side,
                        eave + slope * rise + upsweep * lift + offset)

            for a, b in zip(stations, stations[1:]):
                for c, d in zip(sections, sections[1:]):
                    self.face([at(*a, *c), at(*a, *d), at(*b, *d), at(*b, *c)], tile)
                for y, depth, color in [(0, .14, "e18953"), (-.14, .15, LACQUER)]:
                    self.face([at(*a, 1, 0, y), at(*b, 1, 0, y), at(*b, 1, 0, y - depth),
                               at(*a, 1, 0, y - depth)], color)
                if side == -1:
                    self.face([at(*a, 0, 1, -.12), at(*a, 0, 1, .22), at(*b, 0, 1, .22), at(*b, 0, 1, -.12)], JADE)
                    self.face([at(*a, 0, 1, .22), at(*a, 0, 1, .29), at(*b, 0, 1, .29), at(*b, 0, 1, .22)], GOLD)
            for u in (-1, 1):
                for c, d in zip(sections, sections[1:]):
                    self.face([at(u, 1, *c), at(u, 1, *d), at(u, 1, *d)[:2] + (eave - .2,),
                               at(u, 1, *c)[:2] + (eave - .2,)], "f2dfbd" if ornate else "a94931")
                    self.face([at(u, 1, *c), at(u, 1, *d), at(u, 1, *d, .13), at(u, 1, *c, .13)], JADE)
                    if ornate:
                        for h, color in [(0, "66433b"), (-.17, "bc4d36"), (-.34, "43826f")]:
                            self.face([at(u * 1.005, 1, *c, h), at(u * 1.005, 1, *d, h),
                                       at(u * 1.005, 1, *d, h - .17), at(u * 1.005, 1, *c, h - .17)], color)
                if ornate:
                    gable = self.turn(u * radius * .978, 0, -u * 1j)
                    gable.dragon(half_depth * -.31, 0, eave + rise * .38, min(.86, half_depth * .32))
                    x = u * radius
                    self.face([(x, side * half_depth, eave + lift - .09),
                               (x * 1.12, side * half_depth * 1.08, eave + lift + .83),
                               (x * .975, side * half_depth * .77, eave + lift + .22)], JADE)
            if ornate:
                lines = ceil(radius / .21)
                for i in range(-lines + 1, lines):
                    u = i / lines
                    bend = max(0, (abs(u) - .66) * 1.348, .31 + (abs(u) - .89) * 6.27)
                    for c, d in zip(sections, sections[1:]):
                        self.face([at(u, bend, *c, .033), at(u, bend, *d, .033), at(u + .048 / radius, bend, *d, .033),
                                   at(u + .048 / radius, bend, *c, .033)], "f5a663", True)
                for x in range(-int(radius * 2), int(radius * 2) + 1):
                    h = eave + lift * max(0, abs(x / 2 / radius) - .65) * 1.9
                    self.wall(x / 2 - .097, x / 2 + .097, side * (half_depth + .025), h - .21, h - .06, GOLD, detail=True)
        self.world.slab(self.point(-radius, 0), self.point(radius, 0), 2 * half_depth, eave - .2, "703527")
        crown = eave + rise
        for u in (-1, 1):
            x = u * radius * .91
            self.face([(x * .86, 0, crown + .26), (x * 1.09, 0, crown + lift + .83),
                       (x, 0, crown + lift * .72)], GOLD)
            if ornate:
                self.dragon(x * .79, 0, crown + .38, -u * min(1, radius * .23))
        if ornate:
            self.face([(-.36, 0, crown + .23), (0, 0, crown + 1.21), (.36, 0, crown + .23)], "e9622f")
            self.face([(-.21, -.02, crown + .22), (0, -.02, crown + .85), (.21, -.02, crown + .22)], GOLD)

    def dragon(self, x, z, y, scale):
        curve = [(-.92, 1.1), (-.75, .54), (-.39, .09), (0, .25), (.43, .68), (.89, .5),
                 (1.18, .06), (1.46, .17), (1.65, .9), (1.84, 1.04), (2.15, .89)]

        def pt(q, dy=0, dz=0):
            return x + scale * q[0], z + dz, y + abs(scale) * (q[1] + dy)

        for i, (a, b) in enumerate(zip(curve, curve[1:])):
            self.face([pt(a, -.12), pt(a, .12), pt(b, .12), pt(b, -.12)], JADE, True)
            self.face([pt(a, -.15, -.02), pt(a, -.055, -.02), pt(b, -.055, -.02), pt(b, -.15, -.02)], GOLD, True)
            if i < 8:
                self.face([pt(a, .07), pt((a[0] - .13, a[1]), .36), pt(b, .09)], "c44728", True)
        self.face([pt(curve[8]), pt((1.25, 1.51)), pt(curve[9])], GOLD, True)


def shrine(frame, width, depth, height, ornate=False, base=0, tile="b94c2f"):
    r = width / 2
    frame.box(0, depth / 2, width, depth, base, height, "caad82", solid=True)
    frame.wall(-r, r, -.018, base, height - .16, LACQUER)
    bays = 3 if width > 7 else 1
    span = width / bays
    for i in range(bays):
        x = (i - (bays - 1) / 2) * span
        w = min(1.32, span * .37)
        frame.wall(x - w, x + w, -.04, base + .16, height - 1.1, SHADOW)
        for side in (-1, 1):
            sx = x + w * side
            frame.wall(sx - .064, sx + .064, -.067, base + .19, height - 1.1, GOLD, detail=True)
            if x or not ornate:
                frame.wall(x + w * .92 * side, x, -.06, base + .2, height - 1.16, "773021")
                for j in range(1, 6):
                    u = x + w * side * j * .145
                    frame.wall(u, u + .053, -.08, base + .99, height - 1.19, "d48e4e", detail=True)
                frame.wall(x, x + side * .95 * w, -.09, base + .86, base + .98, GOLD, detail=True)
        if not x and ornate:
            frame.wall(-w * .6, w * .6, -.096, base + .18, base + 1, "9f3627")
            frame.wall(-w * .7, w * .7, -.112, base + .9, base + 1.01, GOLD)
            for j in [-.48, 0, .48]:
                frame.wall(j - .09, j + .09, -.125, base + .98, base + 1.35, GOLD, detail=True)
    for i in range(bays + 1):
        x = (-r + span * i) * .92
        for a, b, radius, tint in [(base, base + .55, .28, "968978"), (base + .55, height - .86, .18, VERMILION),
                                     (height - .86, height - .56, .31, GOLD), (height - .56, height, .5, JADE)]:
            frame.box(x, -.75, 2 * radius, 2 * radius, a, b, tint)
    for y, h, color in [(-1.09, .15, GOLD), (-.94, .49, LACQUER), (-.45, .18, JADE)]:
        frame.wall(-r, r, -.99, height + y, height + y + h, color)
    if ornate:
        for i in range(-int(r / .45), int(r / .45) + 1):
            x = i * .45
            frame.face([(x - .17, -1.05, height - .54), (x, -1.12, height - .82),
                        (x + .17, -1.05, height - .54)], GOLD, True)
    frame.turn(0, depth * .5 - .45).roof(r + .65, depth * .5 + .98, height, min(3.5, width * .222), tile, ornate)


def pagoda(frame, radius, levels, height):
    for level in range(levels):
        r = radius * (1 - level * .14)
        h = height * level
        frame.box(0, 0, 2 * r, 2 * r, h, h + height, "aa4830" if not level else "ddaf7b", solid=not level)
        for side in (1, 1j, -1, -1j):
            wall = frame.turn(0, 0, side)
            wall.wall(-r * .42, r * .42, -r - .02, h + .33, h + height - .42, SHADOW)
            wall.wall(-r, r, -r - .04, h + height - .24, h + height, GOLD, detail=True)
        frame.roof(r + .36, r + .31, h + height, .59, "366e64" if level % 2 else "c86241")
    frame.box(0, 0, .23, .23, height * levels + .36, height * levels + 1.27, GOLD)


def arcade(frame, span, n, start, bottom, shoulders, peak, top, color, z=0):
    for i in range(n):
        x = start + span * i
        frame.box(x, z, .36, .38, bottom, top, color, solid=bottom == 0)
        for j in range(6):
            def at(k, crest):
                u = k / 6
                y = top if crest else shoulders + (peak - shoulders) * (1 - (2 * u - 1) ** 2)
                return (x + u * span, z - .19, y)

            frame.face([at(j, False), at(j, True), at(j + 1, True), at(j + 1, False)], color)
    frame.box(start + span * n, z, .36, .38, bottom, top, color, solid=bottom == 0)


def opposite_arcade(world):
    from zhushan_yards import hatchback, scooter

    row = Frame(world, -40.20 + 13.52j, -9.5 - 16.46j).turn(-1.94, 0)
    width = 19
    cream = "e4d9bf"
    row.box(9.5, 5.23, width, 5.54, 0, 7.89, "b1a58f", True)
    arcade(row, 4.75, 4, 0, 0, 3.17, 3.5, 4.13, cream)
    arcade(row, 4.75, 4, 0, 4.22, 6.24, 6.58, 7.76, "edddbc")
    row.box(9.5, 1.21, width, 2.54, 3.59, 4.68, cream)
    row.box(9.5, 1.21, width, 2.54, 7.09, 8.08, "dfd1b1")
    row.wall(0, width, -.218, 4.61, 4.74, "a1967c")
    for i in range(4):
        x = (i + .5) * 4.75
        row.wall(x - 2.24, x + 2.24, 2.41, 0, 3.69, "887562" if i == 0 else "554b40")
        row.wall(x - 1.8, x + 1.8, 2.38, .16, 2.91, "353a33")
        row.wall(x - 1.45, x + 1.44, 2.34, 2.3, 2.69, "6b776d")
        for dx in (-1.78, -1.11, 0, .79, 1.78):
            row.wall(x + dx - .034, x + dx + .034, 2.28, .11, 2.96, "a6957d", detail=True)
        row.wall(x - 2.2, x + 2.2, .042, 4.56, 6.65, "435f58" if i > 1 else "484a46")
        for j in range(-11, 12):
            a = x + j * .188
            if i < 2 or j % 4 == 0:
                row.wall(a, a + (.033 if j % 4 else .085), 0, 4.56, 6.55, "a9a799", detail=True)
        for y in (4.91, 5.82, 6.07):
            row.wall(x - 2.2, x + 2.2, -.04, y, y + .064, "9b9d8f", detail=True)
        row.wall(x - 1.56, x + 1.56, -.211, 3.94, 4.04, "ad9d82", detail=True)
        row.wall(x - 1.37, x + 1.37, -.23, 7.54, 8.13, "98513c", detail=True)
        for k in range(10):
            dx = x + (k - 4.5) * .259
            row.wall(dx - .064, dx + .064, -.259, 7.62, 8.01, "603e30", detail=True)
        for h in (7.46, 8.12):
            row.wall(x - 1.53, x + 1.53, -.292, h, h + .066, "756756", detail=True)
    row.box(14.4, 4.47, 9.1, 5.87, 7.91, 10.43, "baac91")
    row.box(14.64, 5.67, 7.21, 4.37, 10.42, 12.08, "756050")
    row.box(14.13, 3.87, 9.42, 6.8, 10.28, 10.54, "6c564b")
    for x0, x1, z, h in ((.1, 9.66, 3.38, 9.96), (9.62, 13.72, .62, 13.91), (13.8, 18.53, 1.12, 12.64)):
        row.face([(x0, z, h), (x1, z, h), (x1, 7.91, h - .23), (x0, 7.91, h - .23)], "453830")
        row.wall(x0, x1, z, h, h + .15, "807369")
        for x in (x0, (x0 + x1) / 2, x1):
            row.box(x, z + .14, .103, .105, 8.04, h, "544a42", detail=True)
            molding(row, [(x, z, h - .09), (x, 7.91, h - .31)], .161, "604b3f")
        for y in (8.87, h - .89):
            row.wall(x0, x1, z + .11, y, y + .074, "5d5042", detail=True)
    row.wall(9.66, 13.64, .75, 10.59, 11.52, "bbb09c")
    for i in range(22):
        x = 9.69 + i * .424
        row.wall(x, x + .045, .54, 8.08, 8.93, "615346", detail=True)
    row.face([(2.61, .02, 2.96), (7.12, .02, 2.96), (7.12, -1.98, 2.56),
              (2.61, -1.98, 2.56)], "70c6bb")
    row.wall(2.61, 7.12, -1.98, 2.28, 2.56, "338985")
    row.wall(2.74, 7.04, -.24, 2.96, 3.43, "285b54")
    for x in (2.66, 7.04):
        molding(row, [(x, .02, 2.46), (x, -1.98, 2.56)], .066, "8b8776")
    tower = row.turn(19.49, 1.43)
    tower.box(3, 3.51, 6, 7, 0, 11.63, "a19789", True)
    tower.wall(.87, 5.13, -.022, 0, 3.38, "857466")
    for i in range(1, 20):
        tower.wall(.87, 5.12, -.055, i * .165, i * .165 + .034, "a5917f", detail=True)
    for h in (3.56, 6.45, 9.32):
        tower.box(3, -.12, 5.61, .53, h, h + .28, "918578")
        tower.wall(.36, 5.64, -.024, h + .37, h + 2.22, "4b534d")
        tower.wall(.36, 5.64, -.057, h + .39, h + .94, "6f7368")
        for x in (.19, .59, 2.33, 3.27, 5.31, 5.76):
            tower.wall(x, x + .118, -.097, h + .3, h + 2.42, "b3ac9a")
        for j in range(9):
            tower.wall(.64 + .52 * j, .74 + .52 * j, -.26, h + .38, h + .94, "915546", detail=True)
    tower.box(3, 3.13, 6.4, 7.59, 11.61, 11.86, "5d715d")
    tower.box(3, 4.57, 6.12, 4.71, 11.86, 12.4, "514943")
    tower.wall(.41, 5.59, -.13, 3.41, 3.56, "bbab95")
    truck = row.turn(13.37, -1.69, 1j)
    hatchback(truck, "d8ccb1", pickup=True)
    scooter(row.turn(8.79, -.64, .8 + .3j), "5b5344")
    return [Polygon([(p.real, p.imag) for p in (f.point(0, 0), f.point(w, 0), f.point(w, d), f.point(0, d))])
            for f, w, d in [(row, 19, 8), (tower, 6, 7)]]


def plot(frame, left, right, start, end, color):
    area = Polygon([(p.real, p.imag) for p in [frame.point(left, start), frame.point(right, start),
                                                frame.point(right, end), frame.point(left, end)]])
    frame.world.flat(area, .015, color)
    return area


def molding(frame, points, width, color):
    for a, b in zip(points, points[1:]):
        dx, dz, dy = (v - u for u, v in zip(a, b))
        delta = complex(dx, dy) if abs(dx) >= abs(dz) else complex(dz, dy)
        w = delta * (.5j * width / abs(delta))
        d = (w.real, 0, w.imag) if abs(dx) >= abs(dz) else (0, w.real, w.imag)
        frame.face([tuple(u + sign * v for u, v in zip(p, d)) for p, sign in [(a, -1), (a, 1), (b, 1), (b, -1)]],
                   color, True)


def turned(frame, x, z, profile, sides=8):
    rings = []
    for y, r, _ in profile:
        rings.append([(x + r * cos(j * tau / sides), z + r * sin(j * tau / sides), y) for j in range(sides)])
    for (_, _, color), a, b in zip(profile, rings, rings[1:]):
        for j in range(sides):
            frame.face([a[j - 1], a[j], b[j], b[j - 1]], color, True)


def glazed_roof(f, depth, eave, height, color, front=False):
    half = depth / 2
    bands = [(0, 1), (.34, .48), (.71, .13), (1, 0)]
    steps = [-6.43, -6.1, -5.47, -4.18, -2.51, -2.17, 0, 2.17, 2.51, 4.18, 5.47, 6.1, 6.43]

    def point(x, side, v, slope, dh=0):
        end = max(0, (abs(x) - 4.19) / 2.24)
        prominence = .35 * max(0, min(1, (2.51 - abs(x)) / .34)) if front else 0
        curl = end ** 3 * (.43 + slope * .54)
        return x, side * v * (half + .36 * prominence), eave + slope * height + curl + prominence + dh

    for side in (-1, 1):
        for a, b in zip(steps, steps[1:]):
            for (u, h), (v, k) in zip(bands, bands[1:]):
                f.face([point(a, side, u, h), point(a, side, v, k),
                        point(b, side, v, k), point(b, side, u, h)], color)
            for y, dy, tone in ((-.31, .105, "6a292b"), (-.205, .121, "21447a"), (-.084, .083, "bf613a")):
                f.face([point(a, side, 1, 0, y), point(b, side, 1, 0, y), point(b, side, 1, 0, y + dy),
                        point(a, side, 1, 0, y + dy)], tone)
        for i in range(-24, 25):
            x = i * .259
            tile = ("d57b51" if front else "8b9b5f") if i % 3 else ("bc5835" if front else "668768")
            for (u, h), (v, k) in zip(bands, bands[1:]):
                f.face([point(x - .063, side, u, h, .034), point(x - .063, side, v, k, .034),
                        point(x + .063, side, v, k, .034), point(x + .063, side, u, h, .034)], tile, True)
            if front:
                _, z, h = point(x, side, 1, 0)
                z += side * .028
                f.face([(x - .104, z, h), (x, z, h + .056), (x + .104, z, h),
                        (x, z, h - .155)], "d28660", True)
                if side == -1:
                    f.face([(x - .07, z - .017, h - .014), (x, z - .022, h + .045),
                            (x + .07, z - .017, h - .014), (x, z - .022, h - .079)], "edb288", True)
        f.world.slab(f.point(0, 0), f.point(0, half * side), 12.41, eave - .23, "6b3427")
    for side in (-1, 1):
        gable = f.turn(side * 6.44, 0, -side * 1j)
        for sign in (-1, 1):
            edge = [(sign * half * v, 0, eave + height * h + .43 + .54 * h) for v, h in bands]
            for a, b in zip(edge, edge[1:]):
                gable.face([a, b, (b[0], 0, eave - .23), (a[0], 0, eave - .23)], "ece2d2")
            for y, width, tint in [(-.294, .083, "713426"), (-.224, .053, "f5d0a1"),
                                   (-.109, .183, "204580"), (.065, .179, "be643b")]:
                molding(gable, [(x, -.035, h + y) for x, _, h in edge], width, tint)
            x = sign * half
            tail = [(x * .72, eave + .91), (x, eave + .56), (x + sign * .27, eave + .87),
                    (x + sign * .36, eave + 1.24), (x + sign * .26, eave + 1.46)]
            for y, width, z, tone in ((-.093, .074, -.051, "294c78"), (0, .147, -.081, JADE),
                                     (.078, .052, -.098, "eabd68")):
                molding(gable, [(u, z, h + y) for u, h in tail], width, tone)
        for i, w in enumerate((.39, .26, .31, .18, .12)):
            y = eave + height + .35 - i * .21
            gable.wall(-w / 2, w / 2, -.076, y - .22, y, ("9d512f", "896840", "665843")[i % 3], detail=True)
    apex = height + eave
    for i, (start, stop, offset) in enumerate([(-6.43, -2.21, .26), (2.21, 6.43, .26), (-2.34, 2.34, .81)]):
        ridge = []
        for j in range(13):
            t = j / 12
            x = start + (stop - start) * t
            h = apex + offset + (.94 if i == 2 else 1.05) * (2 * t - 1) ** 4
            ridge.append((x, 0, h))
        for side in (-1, 1):
            for dy, width, shade in [(-.29, .29, "ae542c"), (-.12, .113, "314c77"), (.018, .09, "e3b271")]:
                molding(f, [(x, side * .096, y + dy) for x, _, y in ridge], width, shade)
        for j, (x, _, y) in enumerate(ridge):
            f.wall(x - .064, x + .064, -.151, y - .2, y - .09, "dbb16f" if j % 2 else "96a880", detail=True)
        if front:
            for side in (-1, 1):
                molding(f, [(x, side * .353, y - .369) for x, _, y in ridge], .176, "1c477a")
                molding(f, [(x, side * .369, y - .465) for x, _, y in ridge], .034, "efc383")
                for j, (x, _, y) in enumerate(ridge[1:-1]):
                    z = side * .388
                    f.face([(x - .106, z, y - .37), (x, z, y - .283), (x + .106, z, y - .37),
                            (x, z, y - .443)], "d9b368" if j % 2 else "d5dad0", True)
            for s in (-1, 1):
                x = (start + stop) / 2 + 1.48 * s
                top = apex + offset + .48
                for j, tint in enumerate(("2b866d", "d57132", "cd4336", "2a668a", "e6ab56")):
                    u = x + s * (.106 * j - .22)
                    f.face([(u - .13, -.194, top - .37), (u + .07, -.19, top + .14 * sin(j)),
                            (u + .16, -.198, top - .24), (u + .116, -.19, top - .37)], tint, True)
        if i < 2:
            f.dragon((start + stop) * .5 + (.54 if not i else -.54), 0, apex + .42, -.8 if not i else .8)
        else:
            for s in (-1, 1):
                f.dragon(s * 1.48, 0, apex + 1.02, -s * .54)
                molding(f, [(s * 2.02, 0, apex + 1.4), (s * 2.35, 0, apex + 1.95),
                            (s * 2.53, 0, apex + 2.42)], .12, "477569")
            for k, tint in enumerate(("418170", "c76635", "dca243")):
                x = (k - 1) * .305
                turned(f, x, 0, [(apex + .86, .173, tint), (apex + 1.32, .113, "e0a968"),
                                 (apex + 1.54, .099, "2f4136"), (apex + 1.64, .063, tint)], 6)


def portal_script(hall):
    atlas = Image.new("RGB", (256, 128), "#372827")
    draw = ImageDraw.Draw(atlas)
    root = Path(__file__).parents[1] / "assets" / "type"
    font = ImageFont.truetype(str(root / "NotoSansTC-Variable.ttf"), 43)
    font.set_variation_by_axes([670])
    draw.text((129, 27), "闔 家 平 安", font=font, anchor="mm", fill="#f45143")
    for x in range(2, 256, 3):
        draw.line((x, 0, x, 61), fill="#85302e")
    draw.rectangle((0, 64, 79, 127), "#2c4466", "#ddd9cf", width=3)
    draw.text((40, 91), "28", font=font, anchor="mm", fill="#fffcf0")
    draw.rectangle((80, 64, 255, 127), "#f4d9ca")
    font = ImageFont.truetype(str(root / "NotoSansTC-Variable.ttf"), 32)
    draw.text((168, 93), "連興宮", font=font, anchor="mm", fill="#85372b")
    buffer = BytesIO()
    atlas.save(buffer, format="WEBP", quality=94)
    hall.world.materials["temple_script"] = b64encode(buffer.getvalue()).decode("ascii")
    for x, z, w, y, top, u, v, r, b in [(0, -1.016, 2.18, 3.56, 3.91, 0, 0, 256, 62),
                                      (2.39, .11, .22, 2.43, 2.59, 0, 64, 80, 128),
                                      (7.62, -1.55, 1.19, 2.11, 2.4, 80, 64, 256, 128)]:
        left, right, low, high = (u + 1) / 256, (r - 1) / 256, (b - 1) / 128, (v + 1) / 128
        hall.world.wall(hall.point(x - w / 2, z), hall.point(x + w / 2, z), y, top, "ffffff", kind="temple_script",
                        uvs=[(left, low), (left, high), (right, high), (right, low)], detail=True)


def stone_lion(f, side):
    f.box(0, 0, .49, .46, .69, 1.04, "978875", detail=True)
    f.box(0, 0, .54, .52, 1.03, 1.14, "c3b39d", detail=True)
    turned(f, 0, .014, [(1.12, .203, "91816b"), (1.41, .195, "aea28b"),
                         (1.52, .151, "ad3c33"), (1.58, .19, "837560")])
    turned(f, -.034 * side, -.098, [(1.51, .104, "81735c"), (1.59, .174, "a0947f"),
                                     (1.74, .17, "b4aa94"), (1.79, .087, "c1b8a3"), (1.81, .02, "9e917e")])
    for x in (-.095, .095):
        f.box(x, -.162, .086, .16, 1.14, 1.34, "b0a38a", detail=True)
        f.box(x, -.212, .043, .1, 1.65, 1.701, "574c40", detail=True)
        f.box(x, -.11, .079, .11, 1.735, 1.82, "a69e8a", detail=True)
    f.box(0, -.24, .178, .087, 1.57, 1.63, "c2b79f", detail=True)
    turned(f, 0, -.203, [(1.32, .044, "971c18"), (1.43, .116, "d62c23"), (1.54, .053, "ac2e1e")], 6)


def ornament(hall, side):
    f = hall.turn(side * 5.036, -.193)
    for i in range(13):
        h = .77 + i * .221
        f.wall(-.61, .61, -.021, h, h + .019, "d38b67", detail=True)
    f.wall(-.54, .54, -.054, 1.46, 3.33, "516362" if side == 1 else "747365", detail=True)
    f.wall(-.525, .525, -.061, .98, 1.38, "a67439", detail=True)
    f.wall(.62 * side, .83 * side, -.064, 1.18, 3.54, "274b78", detail=True)
    for k in range(5):
        h = 1.37 + .45 * k
        f.face([(.72 * side, -.09, h), (.64 * side, -.09, h + .2),
                (.72 * side, -.09, h + .37), (.8 * side, -.09, h + .2)], GOLD, True)
    if side > 0:
        coil = [(-.37, 1.75), (-.49, 1.96), (-.31, 2.72), (-.13, 3.01), (.28, 3.11), (.45, 2.86),
                (.36, 2.13), (.14, 1.91), (-.07, 2.11), (.11, 2.64), (-.11, 2.61), (-.33, 2.39)]
        molding(f, [(x, -.098, y) for x, y in coil], .16, "339c86")
        molding(f, [(x, -.123, y - .078) for x, y in coil], .043, "d1a548")
        for x, y in coil[:6]:
            f.face([(x - .06, -.111, y), (x + .013, -.11, y + .218), (x + .082, -.11, y)], "93768c", True)
    else:
        curve = [(-.49, 1.83), (-.28, 2.32), (-.14, 2.76), (.04, 2.87), (.27, 2.77), (.36, 1.94)]
        molding(f, [(x, -.096, y) for x, y in curve], .201, "cd8538")
        for i in range(8):
            x = -.18 + i * .06
            molding(f, [(x, -.113, 2.92), (x - .06, -.113, 2.71)], .032, "362516")
        turned(f, -.18, -.164, [(2.31, .105, "d59844"), (2.49, .21, "dda85b"), (2.64, .154, "644835")], 6)
    carved = hall.turn(side * 2.24, -.59)
    spiral = [(.25 * cos(i * .44), .25 * sin(i * .44), 1.51 + i * .118) for i in range(18)]
    molding(carved, spiral, .101, "cbbfa9")
    for level in (3.59, 3.77):
        turned(carved, 0, 0, [(level, .231, "736955"), (level + .065, .251, "b98c4b")], 10)
    bracket = hall.turn(side * 2.33, -1.148)
    for s in (-1, 1):
        molding(bracket, [(0, 0, 3.95), (.49 * s, 0, 4.21), (.6 * s, 0, 4.47)], .099, "94ad90")
    turned(bracket, 0, 0, [(3.61, .055, "c6a360"), (3.76, .073, "ac7b5f"), (3.94, .193, "b6c59a"),
                              (4.07, .152, "897660"), (4.31, .128, "895236")])
    for i in range(3):
        x = side * (1.21 + i * .37)
        for width, c, inset in [(.346, "e0d6b8", .62), (.288, "34615f", .592), (.23, "402624", .55)]:
            hall.wall(x - width / 2, x + width / 2, inset, 1.78, 3.31, c, detail=True)
        for j in range(5):
            h = 1.86 + j * .265
            hall.face([(x, .48, h), (x - .084, .48, h + .1), (x, .48, h + .21),
                       (x + .084, .48, h + .1)], "d89e4c", True)
    stone_lion(hall.turn(1.058 * side, .076), side)


def portico(hall):
    hall.box(0, -.63, 11.99, .35, 3.92, 4.48, "742921")
    for y, tone in [(3.9, "ac8752"), (4.27, "3b604d"), (4.42, "734339")]:
        hall.wall(-6, 6, -.836, y, y + .103, tone)
    for x in (-3.39, 0, 3.39):
        r = 1.05 if x else .88
        hall.wall(x - r, x + r, 1.774, .72, 3.78, "1c1815")
        for u in (x - r, x + r):
            hall.box(u, .97, .16, 1.33, .69, 3.83, "7f221e", True)
            hall.wall(u - .04, u + .04, .27, .78, 3.65, "d19e5a")
        hall.box(x, .99, 2 * r, 1.43, 3.72, 3.88, "7c4332", detail=True)
        hall.wall(x - r, x + r, .217, 3.68, 3.75, "dba259", detail=True)
        if x:
            hall.wall(x - r, x + r, 1.677, .81, 1.23, "49251b")
            for side in (-1, 1):
                panel = hall.turn(x + .92 * side, .97, -1j * side)
                panel.wall(-.56, .56, 0, 1.11, 3.33, "582a20", detail=True)
                for h in (1.23, 2.74, 3.23):
                    panel.wall(-.5, .5, -.028, h, h + .04, "cb8642", detail=True)
    for j in range(-4, 5):
        x = j * .192
        height = 2.46 - abs(j) * .114
        hall.box(x, .42, .09, .09, .86, height, "babdbb", detail=True)
        hall.box(x, .42, .105, .097, height, height + .132, "b64d37", detail=True)
    hall.wall(-.9, .9, .34, 1.87, 1.94, "aaaeb2")
    hall.wall(-.93, .93, .29, .71, 1.13, "8c3224")
    for side in (-1, 1):
        x = 2.24 * side
        turned(hall, x, -.59, [(.72, .32, "9a907a"), (1.03, .28, "afa793"), (1.18, .232, "b9b5a7"),
                                (3.73, .227, "6a2626"), (4.18, .233, "b69050"), (4.31, .38, "315546")], 12)
        for i in range(10):
            a = i * tau / 10
            v = x + .301 * cos(a)
            z = -.59 + .304 * sin(a)
            hall.wall(v - .018, v + .018, z, .74, 2.74, "d2322d", detail=True)
        for y in (.74, 2.71):
            turned(hall, x, -.59, [(y, .319, "d63730"), (y + .058, .319, "d63730")], 10)
        hall.box(5.74 * side, -.11, .36, 1.48, .68, 4.42, "a7593c", True)
        hall.wall(side * 4.51, side * 5.68, -.17, .77, 3.63, "ac583b")
        ornament(hall, side)
    hall.plaque(0, 0, .268, 1.42, 3.16, 3.52)
    hall.box(0, -.976, 2.29, .051, 3.52, 3.95, "292223")
    portal_script(hall)
    for j in range(-15, 16):
        x = j * .359
        if j % 2:
            hall.lantern(x, -1.12, 4.26, .117, .13)
        else:
            turned(hall, x, -1.12, [(4.1, .03, "8c5c36"), (4.23, .145, "b48d5c"),
                                     (4.33, .123, "e8ba71"), (4.38, .064, "734f32")], 6)
            for s in (-1, 1):
                molding(hall, [(x - .099 * s, -1.22, 4.17), (x + .08 * s, -1.238, 4.33)], .022, "f3c483")


def temple_paving(frame):
    floor = plot(frame, -6.28, 10.12, -27.7, -11.79, "ae8973")
    shades = ("c89f83", "d9b69a", "d3b093", "ceab93", "d1a288")
    for i in range(11):
        x = -5.54 + i * 1.46
        for j in range(11):
            z = -26.94 + j * 1.44
            tint = shades[(i * 3 + j + i * j * 2) % len(shades)]
            if j in (8, 9):
                tint = "c38a76" if i % 2 else "cc9278"
            frame.world.slab(frame.point(x - .715, z), frame.point(x + .715, z), 1.414, .027, tint, detail=True)
            corners = [(x + .199 * cos(k * pi / 4), z + .199 * sin(k * pi / 4), .039) for k in range(8)]
            for k in (0, 2, 4, 6):
                frame.face([corners[k], corners[k + 1], corners[(k + 2) % 8], (x, z, .039)],
                           "887565" if (i + j) % 3 else "987b65", True)
    for j in range(22):
        z = -27.61 + j * .72
        frame.world.slab(frame.point(-6.26, z), frame.point(10.08, z), .014, .034, "bd9d8a", detail=True)
    return floor


def lianxing(world):
    frame = Frame(world, 0, 24.77 - 15.42j)
    areas = opposite_arcade(world)
    areas.append(temple_paving(frame))
    hall = frame.turn(0, -12.28)
    hall.box(0, 3.59, 11.9, 8.71, 0, .71, "988576", True)
    hall.box(0, 4.66, 11.78, 5.605, .7, 4.57, "eee6d7", True)
    for side in (-1, 1):
        hall.box(5.155 * side, 1.284, 1.47, 1.18, .71, 4.57, "8d3b2d", True)
        hall.box(1.61 * side, 1.284, 1.46, 1.18, .71, 4.57, "79201f", True)
    hall.box(0, 1.22, 11.72, 1.26, 3.76, 4.57, "70251f")
    hall.box(0, -.13, 11.66, 1.78, .61, .73, "b37454")
    glazed_roof(frame.turn(0, -8.7), 10.23, 4.81, 1.7, "ae4a2c", True)
    for s in (-1, 1):
        wing = frame.turn(s * 4.96, -1.89)
        wing.box(0, 0, 2.1, 5.38, 0, 4.65, "ebe1d3", True)
        wing.box(0, 0, 2.18, 5.64, 4.64, 4.92, "437455")
    frame.box(0, 7.3, 11.96, 13.36, 0, 4.98, "ece3d2", True)
    glazed_roof(frame.turn(0, 3.44), 6.05, 5.03, 1.69, "456e53")
    glazed_roof(frame.turn(0, 9.66), 6.53, 5.03, 2.14, "517254")
    frame.box(0, 14.79, 11.9, 3.46, 0, 9.43, "d6cec2", True)
    frame.box(0, 14.79, 12.13, 3.57, 9.41, 9.64, "974631")
    for s in (-1, 1):
        side = frame.turn(s * 6.01, 0, -s * 1j)
        side.wall(-11.29 * s, 12.92 * s, -.016, .04, .81, "49463c")
        side.wall(-11.29 * s, 12.92 * s, -.047, .78, .91, "938478")
        side.wall(-11.31 * s, -4.21 * s, -.033, .92, 4.63, "f5ecdf")
        side.wall(-11.31 * s, 12.86 * s, -.054, 3.37, 3.46, "ae7c63", detail=True)
        for i in range(3):
            side.wall(13.44 * s, 15.98 * s, -.01, .92 + i * 3, 2.09 + i * 3, "53544e")
    portico(hall)
    for j in range(5):
        y = .145 * j
        z = -2.34 + j * .356
        hall.box(.31, z, 10.68, .358, y, y + .145, "9f9382")
        hall.box(.31, z - .17, 10.68, .096, y + .097, y + .159, "cdc1a8", detail=True)
        for x in (-2.49, 0, 2.5, 4.45):
            hall.wall(x, x + .021, z - .223, y + .1, y + .159, "837567", detail=True)
    for x in (-4.97, -3.48, -1.63, 1.63, 3.48, 5.63):
        for s in (-.078, .078):
            hall.face([(x + s, -2.53, 0), (x + s, -2.53, .21), (x + s, -.75, .95),
                       (x + s, -.75, .72)], "857665")
        hall.face([(x - .078, -2.53, .21), (x + .078, -2.53, .21), (x + .078, -.75, .95),
                   (x - .078, -.75, .95)], STONE)
    incense_corner(frame, hall)
    side_access(frame)
    forecourt(frame)
    return areas


def side_access(frame):
    wall = frame.turn(6.06, 0, -1j)
    wall.wall(-4.47, .61, -.017, .96, 4.65, "e8e1d4")
    wall.wall(-4.51, .65, -.04, 4.22, 5.15, "477448")
    for x in (-4.38, .57):
        wall.box(x, 0, .181, .19, .21, 5.28, "d6ceb9")
    wall.wall(1.69, 3.59, -.026, .86, 3.19, "5c4533")
    wall.wall(1.83, 3.46, -.066, .96, 3.11, "2b2a26")
    wall.box(2.57, -.89, 2.06, 1.73, .02, .91, "aca599", True)
    for side in (-1.77, -.07):
        wall.face([(3.58, side, 0), (3.58, side, .91), (10.34, side, .012)], "878274", solid=True)
    wall.face([(3.58, -.07, .91), (3.58, -1.77, .91), (10.34, -1.77, .015),
               (10.34, -.07, .015)], "b4aa96", solid=True)
    for i in range(9):
        x = 1.66 + i * 1.052
        h = min(.91, (10.34 - x) * .135)
        wall.box(x, -1.74, .093, .113, h, h + .91, "c6c1a7")
        wall.box(x, -1.74, .144, .169, h + .79, h + 1.04, "e6dcc3", detail=True)
    for h in (.22, .98):
        molding(wall, [(1.57, -1.74, h + .93), (3.55, -1.74, h + .93), (10.35, -1.74, h)], .123, "d3cfb6")
    wall.wall(1.54, 10.42, -.092, 3.14, 3.24, "776153")
    wall.face([(1.54, -.13, 3.31), (10.42, -.13, 3.31), (10.42, -1.87, 2.81), (1.54, -1.87, 2.81)], "397c57")
    wall.wall(1.54, 10.42, -1.88, 2.58, 2.82, "48815b")
    for x in (1.61, 5.82, 10.33):
        wall.box(x, -1.78, .044, .044, 0, 2.76, "53594f", detail=True)
    for j in range(9):
        x = -8.81 + j * 1.16
        wall.box(x, -.98, .058, .066, .03, .97, "3b594d", detail=True)
    wall.wall(-8.79, .61, -.971, .92, .977, "456253", detail=True)
    wall.box(-4.36, -.43, 8.94, .69, .01, .061, "41836e")
    for j in range(11):
        x = -8.47 + j * .8
        turned(wall, x, -.54, [(.08, .128, "92482c"), (.27, .18, "ba6444"), (.32, .15, "455b30")], 6)
        for k in (-1, 1):
            wall.face([(x, -.53, .23), (x + k * .18, -.57, .56 + .074 * cos(j)),
                       (x + k * .33, -.51, .48), (x + k * .17, -.43, .32)], "5c8135", True)
    for x in (-7.54, -5.62, -3.47, -1.62, .24):
        sapling = wall.turn(x, -.89)
        sapling.box(0, 0, .035, .043, .06, 1.63, "625236", detail=True)
        for s in (-1, 1):
            molding(sapling, [(s * .29, -.19, .04), (0, 0, 1.07)], .041, "867660")
            molding(sapling, [(s * .25, .19, .04), (0, 0, 1.07)], .032, "85745a")
        sapling.wall(-.24, .24, -.063, .97, 1.036, "89826e", detail=True)
        for k in range(10):
            t = k * tau / 10
            u, v = .41 * cos(t), .355 * sin(t)
            y = 1.43 + .17 * sin(t + x)
            sapling.face([(0, 0, 1.74), (u, v, y), (u - .65*v, v + .47*u, y - .04)],
                         "779141" if k % 2 else "668633", True)
            sapling.face([(0, 0, 1.32), (u, v, y), (u - .65*v, v + .47*u, y - .04)], "44572b", True)
    for y in (5.91, 6.13):
        frame.face([(7.7, -9.31, y + .82), (7.7, -9.31, y + .85), (8.9, 11.8, y),
                    (8.9, 11.8, y - .03)], "383630", True)


def incense_corner(frame, hall):
    furnace = frame.turn(7.51, -11.04)
    for level, (r, low, high) in enumerate(((.97, 0, 1.51), (.81, 1.51, 2.64), (.63, 2.64, 3.64))):
        furnace.box(0, 0, 2 * r, 2 * r, low, high, "a7553d", solid=level == 0)
        for s in (1, -1, 1j, -1j):
            side = furnace.turn(0, 0, s)
            for j in range(int((high - low) / .143)):
                y = low + j * .143
                side.wall(-r, r, -r - .014, y, y + .013, "d48b65", detail=True)
                for k in (-1, 0, 1):
                    x = .4 * k + .16 * (j % 2)
                    side.wall(x, x + .014, -r - .015, y, y + .133, "d1926f", detail=True)
            rim = r + .246
            side.face([(-rim, -rim, high - .16), (rim, -rim, high - .16),
                       (r * .77, -r * .77, high + .08), (-r * .77, -r * .77, high + .08)], "b95d3e")
            for j in range(-5, 6):
                a = j * rim / 5.62
                side.face([(a - .064, -rim, high - .13), (a + .064, -rim, high - .13),
                           (a * .61 + .041, -r * .74, high + .097), (a * .61 - .041, -r * .74, high + .097)],
                          "de8150", True)
            molding(side, [(rim * .61, -rim, high - .142), (rim, -rim, high - .037),
                           (rim * 1.1, -rim, high + .14), (rim, -rim, high + .21)], .078, "644235")
            if not level:
                side.wall(-.266, .266, -r - .036, .082, .89, "372622")
                for k in range(7):
                    a, b = pi*k/7, pi*(k+1)/7
                    side.face([(0, -r-.036, .887), (.266*cos(a), -r-.036, .88+.27*sin(a)),
                               (.266*cos(b), -r-.036, .88+.27*sin(b))], "372622", True)
    turned(furnace, 0, 0, [(3.55, .407, "8f8e88"), (3.74, .392, "c1c1b9"), (4.74, .384, "82837d"),
                            (4.82, .418, "797e7e"), (4.94, .305, "474b4b"), (5.09, .296, "929691"),
                            (5.11, .438, "afb0aa"), (5.22, .411, "969b98"), (5.31, .032, "90938c")], 12)
    for y in (3.89, 4.68):
        turned(furnace, 0, 0, [(y, .406, "919692"), (y + .037, .407, "727571")], 12)
    pole = frame.turn(7.62, -9.52)
    turned(pole, 0, 0, [(0, .164, "88867c"), (8.65, .109, "999b91")])
    pole.wall(-.08, .08, 0, 0, 7, "8e8e84", solid=True)
    pole.box(0, 0, 1.57, .15, 8.24, 8.38, "53575a")
    for x in (-.61, 0, .61):
        pole.box(x, 0, .09, .09, 8.34, 8.59, "7a634e")
        pole.face([(x, 0, 8.56), (x, 0, 8.58), (x + 1.31, 21.3, 7.83), (x + 1.31, 21.3, 7.81)], "33302e", True)
    pole.box(1.31, 21.3, .17, .17, 0, 8.18, "93918a", True)
    pole.box(1.31, 21.3, 1.57, .15, 7.71, 7.83, "53575a")
    hall.face([(5.87, -.29, 2.94), (9.22, -.29, 2.94), (9.22, -1.863, 2.68), (5.87, -1.863, 2.68)], "bc5b40")
    hall.wall(5.87, 9.22, -1.86, 2.57, 2.7, "993e2b")
    for i in range(19):
        x = 6 + i * .169
        hall.face([(x, -.29, 2.979), (x + .079, -.29, 2.979), (x + .079, -1.893, 2.706),
                   (x, -1.893, 2.706)], "e38353", True)
    for x in (6.26, 9.05):
        hall.box(x, -1.66, .085, .085, 0, 2.64, "985e49", solid=True)
    hall.box(7.62, -1.42, 1.84, .157, 1.24, 2.48, "cebca5")
    hall.wall(6.75, 8.48, -1.514, 1.29, 2.41, "ece0c5")
    for j in range(7):
        y = 1.4 + j * .087
        hall.wall(6.94, 8.31 - .11 * (j % 3), -1.54, y, y + .028, "815449", detail=True)
    for i in range(3):
        x = 5.93 + i * .182
        hall.box(x, -.979, .037, .046, 1.61, 5.32, "b0b2b4", detail=True)
    hall.box(6.22, -.98, 1.01, .14, 2.93, 3.61, "80362b")
    hall.box(6.22, -.98, 1.34, .58, 5.07, 5.21, "934937")
    hall.wall(5.76, 6.7, -1.066, 3.04, 3.44, "954739")
    turned(hall, 8.79, -.63, [(0, .15, "4e466c"), (.61, .201, "c2bcb1"), (.639, .213, "473e32")])
    hall.box(8.85, -1.14, .12, .185, .01, 2.41, "6f5f4b")
    hall.wall(8.77, 9.03, -1.28, .16, 1.78, "aa8653")
    from zhushan_yards import planter
    planter(hall, 5.68, -2.62, .69)
    planter(hall, 6.12, -1.93, .54)


def forecourt(frame):
    from zhushan_yards import hatchback

    hatchback(frame.turn(5.74, -25.61, -1j), "343036", van=True)
    fence = frame.turn(-12.41, -15.41, -1j)
    fence.box(2.41, 0, 6.12, .17, 0, 2.04, "898983", True)
    for i in range(21):
        x = -.57 + i * .296
        fence.wall(x, x + .03, -.111, .18, 1.96, "666561", detail=True)
    fence.box(2.44, 0, 6.37, .36, 1.94, 2.1, "423e35")
    fence.wall(-.25, 5.5, -.145, .69, .77, "3e3934", detail=True)
    for i in range(11):
        x = 6.12 - i * 1.26
        path = []
        for j in range(15):
            t = j / 14
            z = -28.02 + t * 14.36
            y = 5.09 + 1.28 * (2 * t - 1) ** 2 + .186 * cos(i * 1.67) * sin(t * pi)
            path.append((x, z, y + .225))
            if j % 2 and i == 0:
                continue
            turned(frame, x, z, [(y - .242, .064, "732421"), (y - .158, .169, "bb291d"),
                                 (y - .007, .213, "e43c26"), (y + .114, .194, "ed5435"),
                                 (y + .216, .054, "b53317")], 6)
            frame.wall(x - .026, x + .026, z, y - .367, y - .215, "d7912e", detail=True)
        molding(frame, path, .021, "403327")
    frame.wall(-9.36, 6.26, -28.02, 6.56, 6.6, "49342b", detail=True)
    frame.wall(-6.49, 6.21, -13.66, 6.56, 6.6, "49342b", detail=True)
    for x in (-6.38, 6.12):
        molding(frame, [(x, -13.66, 6.59), (x, -12.03, 5.86)], .036, "49342b")
    for x, z in ((4.64, -28.386), (6.2, -28.438)):
        molding(frame, [(x, -28.02, 6.59), (x, z, 6.35)], .036, "49342b")
        frame.box(x, z + .03, .05, .052, 3.59, 6.41, "635a53", detail=True)
        frame.box(x, z + .03, .13, .054, 3.56, 3.73, "86827b", detail=True)
    for x, z in [(-2.15, -22.4), (-.35, -22.4), (1.45, -22.4), (8.06, -16.27)]:
        rail = frame.turn(x, z)
        for dx in (-.63, .63):
            rail.box(dx, 0, .027, .031, .17, .78, "ad5546", detail=True)
            foot = [(dx, .21 * cos(k * pi / 6), .05 + .165 * sin(k * pi / 6)) for k in range(7)]
            molding(rail, foot, .033, "ac564c")
        rail.wall(-.63, .65, 0, .754, .784, "af554d")
        rail.wall(-.61, .62, 0, .29, .69, "ded5c7")
        rail.wall(-.61, .62, -.011, .58, .603, "88504b", detail=True)


def covered_temple(world):
    lane = Frame(world, 97.12 - 56.43j, -1 - 1j)
    lot = plot(lane, -3.2, 6.86, 4.11, 25.17, "aaa7a0")
    shrine(lane.turn(1.77, 17.5), 5.42, 7.36, 4.45, True)
    lane.box(1.79, 24.11, 9.35, 1.71, 0, 5.2, "dcbf9a", True)
    lane.box(-2.6, 11.17, 1.16, 13.85, 0, 6.36, "bdb8ac", True)
    lane.box(5.67, 14.4, 2.23, 20.22, 0, 7.3, "bea27a", True)
    lane.box(1.81, 10.42, 10.18, 12.78, 6.08, 6.36, "858681")
    for i in range(6):
        z = 4.32 + i * 2.25
        lane.box(1.72, z, 8.02, .11, 5.91, 6.1, LACQUER)
        lane.box(-2, z, .17, .18, 0, 5.92, VERMILION)
        lane.row(6.43, z, 5.68, 7, .117)
        side = lane.turn(4.54, z, 1j)
        side.wall(-.92, .92, 0, .5, 2.71, "342928")
        side.wall(-.62, .62, 0, 3.92, 4.84, "52453c")
        side.wall(-.94, .94, -.07, 2.55, 2.68, "436460")
        side.wall(-.94, .94, -.07, .48, .94, "644936")
        side.wall(-.78, .78, -.09, .95, 1.06, "a68467")
        left = lane.turn(-2.0, z, -1j)
        left.wall(-1.08, 1.12, 0, .23, 2.37, STONE)
        left.wall(-.74, .76, -.03, .62, 1.98, "434d49")
        for j in range(7):
            u = -.66 + j * .22
            left.wall(u, u + .044, -.06, .62, 1.98, "d0d1c8", detail=True)
        for h in (2.35, 3.61, 4.83):
            left.wall(-1.14, 1.14, -.07, h, h + .071, "4b413d")
    for x in (-1.51, .23, 1.97):
        for u in (-.62, .62):
            lane.wall(x + u, x + u + .069, 4.4, 0, .76, "7c7f7a")
        lane.wall(x - .62, x + .69, 4.4, .71, .79, "7c7f7a")
    lane.box(-2.26, 3.7, .64, .57, 0, .61, STONE)
    lane.tree(-2.26, 3.7, .47, 1.57)
    return lot


def temple_court(world):
    yard = Frame(world, 50.46 + 181.46j, 1 - 1j).turn(-.71, 1.36)
    grounds = plot(yard, -29.66, 11.27, 4.1, 23.52, "bcb4a7")
    shrine(yard.turn(-13.65, 9.32), 18.41, 13.86, 6.23, True)
    yard.box(-26.44, 15, 6.23, 18.9, 0, 7.25, "ad8272", True)
    yard.box(-4.05, 6.41, 7.32, 4.63, 0, 3.22, "793f30", True)
    yard.wall(-6.22, -4.2, 4.06, 0, 2.21, SHADOW)
    yard.wall(-3.22, -1.35, 4.06, .94, 2.26, "30221c")
    yard.wall(-2.38, -2.29, 4.035, .94, 2.26, "916855")
    yard.wall(-3.28, -1.29, 4.035, 1.91, 2, "916855")
    yard.turn(-4.56, 6.69).roof(3.39, 2.54, 3.37, 2.0, "ad5140", True)
    for i in range(14):
        yard.wall(-7.61, -.49, 4.075, .21 * i, .21 * i + .019, "ab705a", detail=True)
        for j in range(7):
            x = -7.48 + j + .5 * (i % 2)
            yard.wall(x, x + .025, 4.075, .21 * i, .21 * (i + 1), "ab705a", detail=True)
    for i in range(17):
        x = -7.66 + .443 * i
        yard.wall(x, x + .074, 4.03, 3.22, 4.05, STONE)
    for y in (3.27, 3.92):
        yard.wall(-7.65, -.38, 4, y, y + .061, STONE)
    yard.box(-.24, 4.43, .44, .43, 0, 5.19, "80382d", True)
    yard.box(9.98, 4.43, .44, .43, 0, 5.19, "80382d", True)
    for i in range(12):
        x1, x2 = -.24 + i * .85, .61 + i * .85
        h1, h2 = (4.65 + .98 * sin(j * pi / 12) for j in (i, i + 1))
        yard.face([(x1, 4.06, h1), (x2, 4.06, h2), (x2, 4.92, h2), (x1, 4.92, h1)], "665146")
        yard.face([(x1, 4.07, h1), (x2, 4.07, h2), (x2, 4.07, h2 - .14), (x1, 4.07, h1 - .14)], "412b29")
        if i not in (4, 5, 6, 7):
            yard.lantern(x1 + .43, 4.08, h1 - .47, .215, .29)
    yard.box(4.9, 4.17, 2.67, .17, 4.47, 5.41, "5c4233")
    yard.plaque(3, 4.9, 4.04, 2.62, 4.48, 5.38)
    yard.wall(-.48, -.01, 4.18, 1.27, 4.33, "292448")
    yard.box(-.21, 4.19, .6, .54, 0, 1.19, "884230")
    for i in range(11):
        y = 1.44 + i * .25
        yard.wall(-.32, -.17, 4.158, y, y + .136, GOLD, detail=True)
    yard.box(1, 21.66, 10.4, 3, 0, 3.38, "74533f", True)
    yard.wall(-4, 6, 20.13, 0, 2.96, SHADOW)
    yard.face([(-4.41, 15, 3.27), (6.57, 15, 3.27), (6.57, 21, 3.94), (-4.41, 21, 3.94)], "b94736")
    yard.turn(1, 15).row(10.77, 0, 3.01, 17, .13)
    yard.tree(-.76, 12.42, 2.93, 8.33)
    for x in (-3.79, 1.12, 5.99):
        yard.box(x, 15.35, .16, .16, 0, 3.25, VERMILION)
    pagoda(yard.turn(8.27, 18.65), 1.58, 3, 1.95)
    return grounds


def fangping(world):
    yard = Frame(world, -283.46 - 482.35j, -48.97 + 12.88j)
    grounds = plot(yard, -28.1, 13.7, 6.2, 37.6, "bdb7a9")
    hall = yard.turn(-12.38, 22.8, .82 - .57j)
    shrine(hall, 21.86, 16.68, 8.5, True)
    hall.turn(0, 8.28).roof(9.9, 6.45, 11.67, 2.73, "c65d37")
    hall.turn(0, 7.98).roof(7.94, 5.16, 13.95, 1.88, "dc7738")
    yard.box(-11.72, 15.92, 17.71, 7.61, 0, 5.15, "7f4c39", True)
    yard.box(-11.72, 15.92, 18.31, 7.79, 5.09, 5.5, "627f70")
    for x in (-16.7, -7.1):
        tower = yard.turn(x, 15.68)
        for dx in (-2.14, 2.14):
            for dz in (-1.83, 1.83):
                tower.box(dx, dz, .54, .54, 5.5, 10.35, VERMILION)
        tower.roof(3.68, 3.13, 8.94, 1.86, "995439")
        tower.roof(2.83, 2.73, 10.74, 2.08, "b44c24", True)
    pagoda(yard.turn(-24.6, 11.36), 2.48, 4, 2.38)
    wing = yard.turn(9.57, 10.4)
    wing.box(0, 8, 9.31, 16, 0, 6.91, "aa9e89", True)
    wing.box(0, 7.8, 10.42, 16.9, 6.76, 7.32, "948f80")
    for k in range(4):
        x = k * 2.16 - 3.24
        wing.wall(x - .74, x + .74, -.04, .96, 2.64, "383933")
        wing.wall(x - .64, x + .64, -.04, 3.61, 5.86, "495458")
        wing.box(x - .94, -.067, .15, .44, 0, 6.8, "c2b5a0")
        for dx in (-.31, .31):
            wing.wall(x + dx, x + dx + .053, -.09, 3.61, 5.86, STONE)
        wing.wall(x - .64, x + .64, -.091, 5.08, 5.17, STONE)
    for i, c in enumerate(["d56446", "d6a440", "398481", "ce7769", "405d80", "b24a34"]):
        y = 2.13 + i * .221
        z = 6.72 + i * .227
        yard.face([(-.61, z, y), (4.47, z, y), (4.47, z + .228, y + .223), (-.61, z + .228, y + .223)], c)
    yard.face([(-.61, 8.06, 3.44), (4.47, 8.06, 3.44), (4.47, 16.91, 3.52), (-.61, 16.91, 3.52)], "425948")
    for x in (-.54, 4.43):
        yard.box(x, 8.09, .125, .125, 0, 3.55, "7d7870")
    for x, z, r, h in [(-4.71, 9.47, 2.52, 5.41), (-9.62, 9.55, 2.95, 5), (-19.44, 9.52, 2.66, 4.58)]:
        yard.tree(x, z, r, h)
    for i in [*range(-8, 0), 0, 1, 2]:
        x = i * 3.26 + (6.23 if i >= 0 else .83)
        front = yard.turn(x, 6.16 + max(0, x - 7) * .24)
        front.box(0, 0, 3.26, .23, 0, 2.13, "954637", True)
        front.wall(-1.48, 1.48, -.13, .34, 2.01, "e6ebe5")
        front.box(0, 0, 3.33, .31, 2.12, 2.24, "797268")
        front.face([(-.64, -.16, .81), (-1.02, -.16, 1.62), (1.02, -.16, 1.62), (.64, -.16, .81)], "632d25")
        front.face([(-.57, -.19, .86), (-.88, -.19, 1.53), (.88, -.19, 1.53), (.57, -.19, .86)], "22473a")
        for j in range(-2, 3):
            front.face([(.23 * j, -.21, .86), (.33 * j, -.21, 1.52), (.33 * j + .046, -.21, 1.52),
                        (.23 * j + .046, -.21, .86)], "57844e", True)
    return grounds


def temple_sites(world, blocks):
    areas = []
    for tags, lot, _ in blocks:
        if tags["class"] != "temple":
            continue
        site = tags["id"].split("-")[0]
        if site == "d9aa3509":
            areas.extend(lianxing(world))
        elif site == "a17afb44":
            areas.append(fangping(world))
        elif site == "94c4ebf9":
            areas.append(temple_court(world))
        elif site == "0579a0df":
            areas.append(covered_temple(world))
        elif site == "68e70bce":
            frame = Frame(world, -48.64 + 443.75j, 34 + 5.1j)
            shrine(frame.turn(0, 1.83), 22.71, 13.54, 5.22, True)
            shrine(frame.turn(0, 16.34), 22.87, 16.78, 6.72)
            frame.row(19.2, .18, 3.52, 11, .28)
            areas.append(plot(frame, -10.26, 11.35, -21.56, .08, "c9bdad"))
        elif site == "3d7b43ad":
            frame = Frame(world, -81.4 - 73.33j, -11.75 - 19.5j)
            shrine(frame.turn(0, 1.53), 19.94, 9.32, 4.7)
            shrine(frame.turn(0, 11.53), 19.84, 10.68, 5.35, tile="945446")
        elif site == "1b9df054":
            frame = Frame(world, 30.28 + 269.74j, 11.36 - 4.36j)
            shrine(frame.turn(0, 1.58), 13.58, 10.11, 4.37, tile="9d543d")
        elif site == "7b898e9a":
            frame = Frame(world, 151.15 - 35.12j, 32.31 - 40j)
            shrine(frame.turn(-5.33, 4.53), 15.83, 14.71, 5.01)
            shrine(frame.turn(.64, 21.3), 26.52, 14.21, 6.94, tile="a3533b")
            frame.box(-.41, 41.94, 29.22, 11.1, 0, 7.24, "c1ae9a", True)
            frame.turn(0, 42).roof(15.16, 6.54, 7.25, 2.81, "66736a")
        elif site == "d4f2d3c4":
            frame = Frame(world, -337.76 - 37.92j, -2.46 + 8.76j)
            shrine(frame.turn(0, .89), 4.8, 3.64, 3.27, tile="ad5240")
    return areas


def market_arch(frame):
    rust = "83604b"
    shade = "48352d"
    for sign in (-1, 1):
        x = sign * 3.24
        frame.box(x, 0, .68, .53, 0, 6.72, rust, True)
        for i in range(11):
            y = .03 + .6 * i
            frame.face([(x - .11, -.28, y + .28), (x, -.28, y + .43), (x + .11, -.28, y + .28),
                        (x, -.28, y + .13)], shade, True)
            for side in (-1, 1):
                frame.face([(x, -.3, y + .6), (x + side * .27, -.3, y + .29),
                            (x + side * .24, -.3, y + .24), (x, -.3, y + .54)], "c4a67c", True)
    for j in range(18):
        x = -3.57 + j * 7.14 / 18
        x2 = x + 7.14 / 18
        y, y2 = (5.98 + 1.65 * (1 - (u / 3.57) ** 2) for u in (x, x2))
        for z in (-.27, .27):
            frame.face([(x, z, y), (x, z, y + .8), (x2, z, y2 + .8), (x2, z, y2)], rust)
            frame.face([(x, z * 1.09, y + .41), (x + .17, z * 1.09, y + .57),
                        (x2, z * 1.09, y2 + .41), (x + .17, z * 1.09, y + .18)], shade, True)
        for lift in (0, .8):
            frame.face([(x, -.27, y + lift), (x, .27, y + lift), (x2, .27, y2 + lift),
                        (x2, -.27, y2 + lift)], shade)


def lean_to(frame, width, depth, low, high, tint, seam, post="555653"):
    r = width * .5
    frame.face([(-r, 0, low), (r, 0, low), (r, depth, high), (-r, depth, high)], tint)
    frame.wall(-r, r, 0, low - .125, low, seam)
    for i in range(-int(r / .21), int(r / .21) + 1):
        x = i * .21
        frame.face([(x, 0, low + .022), (x + .042, 0, low + .022), (x + .042, depth, high + .022),
                    (x, depth, high + .022)], seam, True)
    for x in (-r + .17, r - .17):
        frame.box(x, .24, .13, .13, 0, low, post, True)


def annexes(lane, arch, gate):
    shed = lane.turn(5.35, 9.39)
    shed.box(0, 5.38, 3.86, 5.75, 0, 3.83, "a26a4b", True)
    shed.wall(-1.89, 1.89, 2.48, .05, 2.7, "343337")
    shed.wall(-1.89, -.67, 2.43, .05, 2.7, "323d4a")
    shed.wall(.28, .48, 2.43, .05, 2.7, "333e4d")
    shed.wall(-.62, .23, 2.34, 2.18, 2.52, VERMILION)
    lean_to(shed, 4.03, 3.23, 2.85, 4.03, "d3a384", "a4765f")
    for i in range(3):
        x = -.69 + .84 * i
        shed.box(x, -.82, .79, .66, 0, .46, "dcd1c1")
        shed.box(x, -.82, .79, .66, .46, .52, "b7623b")
    side = gate.turn(4.2, .08)
    side.box(0, 8.61, 3.85, 4.84, 0, 3.62, "916454", True)
    side.wall(-1.9, 1.9, 6.16, 0, 2.63, "3d2a23")
    lean_to(side, 4.03, .73, 2.91, 4.27, "ad4c42", "883631")
    side.wall(-2, 2, -.04, 2.44, 2.89, "c63a32")
    side.world.slab(side.point(-2.01, 3.58), side.point(2.01, 3.58), 5.75, 4.26, "a24538")
    workshop = arch.turn(3.92, .62)
    workshop.box(0, 2.05, 3.73, 4.1, 0, 3.04, "d1cec0", True)
    for i in range(-7, 8):
        x = .24 * i
        workshop.wall(x, x + .033, -.021, .06, 3.01, "898b83", detail=True)
    workshop.face([(-1.86, 0, 3.04), (0, 0, 4.13), (1.86, 0, 3.04)], "ddd6c9")
    for x in (-1.99, 1.99):
        workshop.face([(x, -.2, 3.01), (0, -.2, 4.17), (0, 4.14, 4.17), (x, 4.14, 3.01)], "898b88")
    tarp = workshop.turn(-1.9, 2.05, 1j)
    tarp.wall(-1.99, 1.99, -.05, .75, 2.84, "3464ab")
    for i in range(5):
        x = .74 * i - 1.92
        tarp.face([(x, -.08, .79), (x + .58, -.08, 2.78), (x + .71, -.08, 2.78)], "4175bd", True)
    yard = arch.turn(-14.25, 9.27)
    yard.box(0, 5.16, 6, 4.63, 0, 3.46, "8a6a4b", True)
    yard.wall(-2.81, 2.82, 2.82, 0, 2.85, "504335")
    lean_to(yard, 6.42, 3.14, 2.95, 3.59, "975341", "bf8e7e")
    return [plot(shed, -2, 2, -1.08, 8.22, "9e998d"), plot(side, -2.01, 2.01, 0, 11.02, "aea597"),
            plot(workshop, -1.86, 1.86, -.12, 4.11, "bdbbb1"), plot(yard, -3.21, 3.21, -1.77, 7.45, "afa798")]


def gates(world):
    market = Frame(world, -272.69 - 47.3j, 29.27 + 46.49j).turn(-.23, 10.64)
    market_arch(market)
    dazhi = Frame(world, 646.48 + 9.72j, 33.93 + 8.27j).turn(0, 13.04)
    for side in (-1, 1):
        x = 4.96 * side
        dazhi.box(x, 0, .84, .84, 0, .86, "423133", True)
        dazhi.box(x, 0, .66, .68, .86, 7.58, VERMILION, True)
        dazhi.box(x, 0, 1.12, 1.18, 6.75, 7.14, "ecad44")
        dazhi.wall(x - .26, x + .26, -.37, .92, 5.92, LACQUER)
        for i in range(11):
            y = 1.21 + i * .43
            dazhi.wall(x - .092, x + .09, -.397, y, y + .123, GOLD, detail=True)
    dazhi.box(0, 0, 10.14, .64, 5.92, 7.42, "742b24", True)
    for y in (5.93, 7.14, 7.31):
        dazhi.wall(-5.07, 5.07, -.36, y, y + .064, "b1b993")
    dazhi.plaque(1, 0, -.375, 5.78, 6.03, 7.09)
    dazhi.roof(6.37, 1.86, 7.46, 1.86, "d2913f", True)
    dazhi.row(9.23, -.42, 5.62, 13, .182)
    for x in (5.69, 6.22, 6.75):
        dazhi.box(x, -.79, .094, .094, 0, 3.39, "a48156")
        for j in range(5):
            dazhi.lantern(x, -.94, 1 + j * .48, .178, .093)
    gate = Frame(world, -361.21 + 228.82j, 1 - 1j).turn(-7.76, 5.06)
    for x in (-1.94, 1.94):
        gate.box(x, 0, .37, .37, 0, 4.61, VERMILION, True)
        gate.box(x, 0, .4, .4, 0, .69, "412925")
    gate.box(0, 0, 4.21, .38, 3.69, 4.59, VERMILION)
    gate.plaque(2, 0, -.24, 4.16, 3.71, 4.55)
    gate.roof(2.76, 1.1, 4.54, 1.07, "c85e49", True)
    gate.row(3.34, -.08, 3.5, 9, .12)
    gate.box(-1.34, .06, .46, .45, 0, .35, "b96544")
    gate.tree(-1.34, .06, .35, 1.19)
    arch = Frame(world, 316.89 - 293.58j, -30.94 - 31.55j).turn(7.94, 3.92)
    for x in (-2.63, 2.63):
        arch.box(x, 0, .32, .32, 0, 6.29, VERMILION, True)
        arch.box(x, 0, .37, .37, 0, .32, SHADOW)
    arch.box(0, 0, 5.32, .11, 4.42, 5.39, VERMILION, True)
    arch.box(0, 0, 5.73, .1, 6.22, 6.36, VERMILION)
    for x in (-2.04, 2.04):
        for j in range(12):
            a, b = j * tau / 12, (j + 1) * tau / 12
            arch.face([(x + .31 * cos(a), -.094, 4.91 + .31 * sin(a)), (x + .31 * cos(b), -.094, 4.91 + .31 * sin(b)),
                       (x + .24 * cos(b), -.094, 4.91 + .24 * sin(b)), (x + .24 * cos(a), -.094, 4.91 + .24 * sin(a))], GOLD, True)
        for y in (4.78, 4.89, 5):
            arch.wall(x - .22, x + .22, -.094, y, y + .034, GOLD)
    for i in range(7):
        y = 5.46 + i * .11
        arch.wall(-2.52, 2.52, 0, y, y + .014, "7d6852", detail=True)
    for x in (-1, 0, 1):
        arch.face([(x - .33, -.07, 5.81), (x, -.07, 6.16), (x + .33, -.07, 5.81), (x, -.07, 5.47)],
                  "d69342")
    areas = annexes(Frame(world, 97.12 - 56.43j, 1 + 1j), arch, gate)
    for frame, r in [(market, 3.61), (dazhi, 5.42), (gate, 2.37), (arch, 2.81)]:
        areas.append(LineString([(p.real, p.imag) for p in (frame.point(-r, 0), frame.point(r, 0))]).buffer(.84))
    return areas


def xiaping_shelter(world):
    road = Frame(world, -255.47 - 955.27j, -8.78 - 57.81j)
    shrine_bay = road.turn(4.84, 7.56, 1 + 1j)
    for x, width, low, high in [(-2.09, 1.05, 2.45, 3.14), (0, 3.17, 2.94, 3.71), (4.84, 6.54, 2.54, 3.26)]:
        bay = shrine_bay.turn(x, 0)
        r = width / 2
        lean_to(bay, width, 1.96, low, high, "ae4b43", "c87463", VERMILION)
        bay.wall(-r, r, 1.87, 0, high, "796857", solid=True)
        bay.wall(-r, r, 1.84, 0, .39, "584335")
        bay.wall(-r, r, 1.83, 1.99, 2.25, "623c31")
        for dx in (-r + .17, r - .17):
            bay.box(dx, .24, .154, .15, 0, .25, "54413a")
    shrine_bay.box(0, .12, 2.18, .12, 2.29, 2.86, LACQUER)
    shrine_bay.plaque(4, 0, .04, 2.14, 2.31, 2.83)
    shrine_bay.wall(-1.4, 1.4, 1.81, .37, 2.29, "493f39")
    shrine_bay.wall(-.86, .86, 1.79, .37, 2.12, "512925")
    shrine_bay.wall(-.69, .69, 1.77, 1, 1.91, "28171b")
    shrine_bay.wall(-.76, .76, 1.75, 1.92, 2.08, "a23428")
    for x in (-.74, .74):
        shrine_bay.wall(x - .04, x + .04, 1.73, .87, 1.92, GOLD)
    shrine_bay.box(0, .78, 1.08, .43, .64, .76, "bcac92")
    for x in (-.44, .44):
        shrine_bay.box(x, .77, .09, .37, 0, .65, LACQUER)
    shrine_bay.wall(-.5, .5, .57, .09, .22, VERMILION)
    shrine_bay.box(0, 1.16, 1.41, .32, .87, .94, "99563c")
    for x in (-.42, 0, .42):
        shrine_bay.box(x, 1.24, .11, .16, .95, 1.25, GOLD)
    for x in (1.99, 3.85, 5.65, 7.46):
        shrine_bay.box(x, 1.19, .086, .59, 0, 1.73, "503e39")
    for y in (.17, .98, 1.69):
        shrine_bay.box(4.74, 1.18, 5.53, .58, y, y + .077, "58423b")
    for j, color in enumerate(["32556f", "a45141", "875635", "3b4947", "d0c096", "53473e"]):
        x = 2.5 + .82 * j
        shrine_bay.box(x, 1.19, .52, .46, .24, .74, color)
        shrine_bay.box(x, 1.19, .37, .32, 1.06, 1.33, "b49d80")
        shrine_bay.lantern(x, .49, 2.2, .155, .086)
    stripe = shrine_bay.turn(-2.445, .23)
    for j in range(5):
        y = .47 * j
        stripe.face([(-.1, -.091, y), (.1, -.091, y + .22), (.1, -.091, y + .41), (-.1, -.091, y + .19)], GOLD)
    workshop = road.turn(8.88, 32)
    workshop.box(0, 6.55, 8.29, 12, 0, 2, "8c8478", True)
    workshop.box(0, 6.55, 8.25, 12, 2, 7.97, "acb7b0", True)
    workshop.wall(-3.17, 3.17, .5, 1.99, 5.18, "26302c")
    workshop.wall(-3.43, 3.43, .43, 5.17, 5.39, "515552")
    for i in range(-15, 16):
        x = i * .267
        workshop.wall(x, x + .035, .51, 5.37, 7.95, "838e89", detail=True)
    for x in (-3.78, 3.78):
        workshop.face([(x, -7.68, 0), (x, .54, 2), (x, .54, 0)], "807e70", solid=True)
    workshop.face([(-3.78, -7.68, .02), (3.78, -7.68, .02), (3.78, .54, 2), (-3.78, .54, 2)], "b5ad99",
                  solid=True)
    ground = plot(shrine_bay, -2.64, 8.26, -.19, 1.98, "bab1a3")
    apron = [road.point(3.13, -1.54), road.point(9.18, -1.54), shrine_bay.point(6.31, -.19),
             shrine_bay.point(-2.21, -.19)]
    drive = Polygon([(p.real, p.imag) for p in apron])
    world.flat(drive, .015, "b9ae9d")
    return [ground, drive, plot(workshop, -4.17, 4.17, -7.69, 12.54, "91897d")]


def bamboo_art(world):
    crossing = Frame(world, 19.2 - 116.76j, 44.68 - 29.8j).turn(6.81, 11.37, 1 + .57j)
    for side in (-1, 1):
        frame = crossing.turn(side * 2.24, 0)
        upper = [(0, .41, 0), (1, .55, 0), (2.1, .77, -.1), (3.36, 1.43, -.25),
                 (3.81, .79, -.12), (4.43, .53, -.13), (4.97, .28, .22), (5.29, .035, .87)]
        for j in range(12):
            def at(q, i, rise=0):
                y, r, offset = q
                a = i * tau / 12
                return r * cos(a) - side * offset, r * sin(a), y + rise

            for k, (a, b) in enumerate(zip(upper, upper[1:])):
                frame.face([at(a, j), at(b, j), at(b, j + 1), at(a, j + 1)],
                           ("b46b38", "edab5c", "d58742")[j % 3], solid=k < 2)
                if k < 6:
                    frame.face([at(a, j, -.055), at(a, j, .027), at(a, j + 1, .027), at(a, j + 1, -.055)],
                               "734c32", True)
        for band in range(3):
            for j in range(12):
                p, q = upper[band:band + 2]
                frame.face([at(p, j), at(p, j + .13), at(q, j + .13), at(q, j)], "8e4e2e", True)
        mascot = frame.turn(side * .84, -.59)
        mascot.box(0, 0, .47, .63, .12, .58, "dc9c4a")
        mascot.box(0, -.22, .65, .52, .54, 1.06, "ffcb5a")
        for dx in (-.18, .18):
            mascot.box(dx, 0, .18, .58, 0, .22, "eac98c")
            mascot.wall(dx - .061, dx + .061, -.49, .75, .84, "392c22")
            mascot.box(dx, -.12, .17, .15, 1.05, 1.19, "ed912a")
    crossing.wall(-2.24, 2.24, 0, 3.04, 3.16, "60412c")
    crossing.tree(.69, 4, 3.08, 6.36)
    crossing.tree(4.63, 4.6, 2.64, 5.72)
    return plot(crossing, -3.76, 4.42, -1.37, 5.47, "b6b0a3")


def bridge_section(world, a, b, y1, y2, stairs, mural):
    length = abs(b - a)
    if length < .5:
        return
    frame = Frame(world, a, b - a)
    frame.face([(-1.22, 0, y1), (1.22, 0, y1), (1.22, length, y2), (-1.22, length, y2)],
               "c4c3b7", solid=True)
    depth = .38 if stairs else .69
    frame.face([(-1.22, 0, y1 - depth), (1.22, 0, y1 - depth), (1.22, length, y2 - depth),
                (-1.22, length, y2 - depth)], "a7a59d")
    if stairs:
        count = ceil(length / .34)
        for i in range(count):
            z = length * i / count
            y = y1 + (y2 - y1) * i / count
            step = length / count
            if y2 < y1:
                z += step
                y += (y2 - y1) / count
            frame.wall(-1.22, 1.22, z, y, y + abs(y2 - y1) / count + .024, "d6d7d5", detail=True)
            world.slab(frame.point(0, i * step), frame.point(0, (i + 1) * step), 2.42,
                       y + abs(y2 - y1) / count + .024, "c0c2bd", detail=True)
    else:
        for x in (-.73, .73):
            frame.box(x, length / 2, .19, length, y1 - .83, y1 - .67, "827d70", detail=True)
    for side in (-1, 1):
        x = 1.22 * side
        for lo, hi, tint in [(-depth, .13, "bdbeb8"), (.51, .56, "909898"), (1.08, 1.17, "8d9798")]:
            frame.face([(x, 0, y1 + lo), (x, 0, y1 + hi), (x, length, y2 + hi), (x, length, y2 + lo)], tint)
        for i in range(ceil(length / .67)):
            z = i * .67
            y = y1 + (y2 - y1) * z / length
            frame.face([(x, z, y), (x, z, y + 1.12), (x, z + .062, y + 1.12), (x, z + .062, y)],
                       "979f9d", True)
        if mural:
            x += side * .035
            frame.face([(x, 0, y1 - .3), (x, 0, y1 + 1.36), (x, length, y2 + 1.36), (x, length, y2 - .3)], "8ec2bd")
            count = ceil(length / 2.1)
            for i in range(count):
                start, end = length * i / count, length * (i + 1) / count
                panel = x + side * .05
                color = ("3d8057", "6c9b45", "b3c457", "e5b555", "6a9848")[i % 5]
                frame.face([(panel, start, y1 - .29), (panel, (start + end) / 2, y1 + 1.26),
                            (panel, end, y1 - .29)], color)


def stair_tower(world, center, approach, radius=2.36):
    frame = Frame(world, center, approach)
    frame.box(0, 0, 1.26, 1.26, 0, 5.97, "dbd9cf", True)
    for i in range(32):
        def step(j, r, h=0):
            a = j * tau / 24
            return r * sin(a), r * cos(a), 5.97 - j * 5.97 / 32 + h

        frame.face([step(i, .62), step(i, radius), step(i + 1, radius), step(i + 1, .62)], "d6d6d3", solid=True)
        for lo, hi, c in [(-.36, .08, "cccbc3"), (1.02, 1.11, "928e7a")]:
            frame.face([step(i, radius, lo), step(i, radius, hi), step(i + 1, radius, hi), step(i + 1, radius, lo)], c)
        x, z, y = step(i, radius - .02)
        frame.box(x, z, .059, .059, y, y + 1.07, "8a8d86", detail=True)
    return Point(center.real, center.imag).buffer(radius + .05)


def crossings(world, paths, pavement):
    sites = []
    for tags, path in paths:
        stairs = tags["highway"] == "steps"
        if not stairs and not (tags["name"] or "").endswith("橋"):
            continue
        points = [complex(*p) for p in path.coords]
        mural = tags["osm_id"] == 371367874
        if tags["osm_id"] == 1086018364:
            points.reverse()
        distance = 0
        for a, b in zip(points, points[1:]):
            h = distance / path.length * 5.97 if stairs else 5.97
            distance += abs(b - a)
            h2 = distance / path.length * 5.97 if stairs else 5.97
            bridge_section(world, a, b, h, h2, stairs, mural and abs(b - a) > 14)
        if stairs:
            sites.append(path.buffer(1.34))
            continue
        for p in points:
            if mural and abs(p - points[-1]) < .1:
                continue
            pier = Frame(world, p, points[1] - points[0])
            if not pavement.intersects(Point(p.real, p.imag).buffer(.89)):
                pier.box(0, 0, 1.24, 1.16, 0, 5.25, "cdcfca", True)
                pier.box(0, 0, 2.55, 2.13, 4.93, 5.29, "d7d9d7")
                sites.append(Point(p.real, p.imag).buffer(1.2))
        if mural:
            sites.append(stair_tower(world, 292 - 448j, -1))
            bridge_section(world, 312.06 - 417.37j, 319.23 - 408.78j, 5.97, .05, True, False)
        else:
            center = -695.26 + 68.39j
            sites.append(stair_tower(world, center, points[-1] - center, 1.47))
            bridge_section(world, points[-1], center, 5.97, 5.97, False, False)
    return sites


def draw_landmarks(world, source, blocks, roads, paths, pavement):
    lettering(world)
    areas = temple_sites(world, blocks)
    areas.extend(gates(world))
    areas.extend(xiaping_shelter(world))
    areas.append(bamboo_art(world))
    areas.extend(crossings(world, paths, pavement))
    return areas
