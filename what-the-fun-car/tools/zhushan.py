import base64
import csv
import io
import json
import math
import random
import re
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path

import mapbox_earcut
import numpy as np
import shapely as geo
from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import substring

from zhushan_elevations import CURVED_CORNERS
from zhushan_facades import IDENTITIES, cameras, draw_frontages, draw_flank, tint
from zhushan_shop_signs import draw_shop_signs
from zhushan_fields import draw_fields, planting_stream
from zhushan_landmarks import Frame, draw_landmarks, plot, turned
from zhushan_yards import curb_details, planted_sites, foliage, verges, plant, view, bounds, tank, hatchback, scooter, planter
from zhushan_neighborhoods import draw_neighborhoods, hatching, parking_canopy, glazing, rod
from zhushan_corridors import inner_corridors, overhead, lane_details, market_flank, blue_rail, corner_mirror
from zhushan_corridors import street_margins, median_details, dali_crossing, dazhi_crossing, heyu_crossing
from zhushan_corridors import yunlin_crossing, zushi_crossing
from zhushan_bridge import river_sites, pitched_sheets
from zhushan_yanhe import ANNEX, SIDE_STREETS, draw_yanhe


LIMIT = Point(0, 0).buffer(1050, quad_segs=24)
BOUNDARY = LIMIT.union(ANNEX)
WALKING = {"footway", "steps", "path", "cycleway"}
SOUTHERN_ROOFS = {
    "fe15a04d": (.71, "807163", "705b4f"), "19a26304": (.71, "ae5544", "863931"),
    "15d85600": (.71, "ae5544", "863931"), "530fe9f8": (1.36, "786559", "764a3c"),
    "d6d3fb71": (1.04, "878681", "66665c"), "5bef606d": (1.04, "c5aa6c", "9a4540"),
    "b3ae28c6": (1.04, "996252", "73483a"), "84eb2368": (1.04, "ceaa80", "934e3f"),
    "de85deff": (1.04, "c0bca7", "88867b"), "a5dc5cd3": (1.04, "859196", "71797a"),
}
WHITE = "fffdf0"
YELLOW = "ffc832"
FRONTS = ["竹山路", "集山路三段", "下橫街", "大明路", "大同街", "雲林路", "中山路", "林圯街", "橫街", "頂橫街"]
NAMES = {
    "三塊厝": "Sankuaicuo", "下坪": "Xiaping", "下橫": "Xiaheng", "中山": "Zhongshan",
    "中心": "Zhongxin", "中正": "Zhongzheng", "五洲": "Wuzhou", "仁美大": "Renmei",
    "光華": "Guanghua", "光復": "Guangfu", "前山": "Qianshan", "加正": "Jiazheng", "向學": "Xiangxue",
    "和山": "Heshan", "和育": "Heyu", "埔頭": "Putou", "大仁": "Daren", "大信": "Daxin",
    "大勇": "Dayong", "大同": "Datong", "大和": "Dahe", "大忠": "Dazhong", "大明": "Daming",
    "大智": "Dazhi", "大榮": "Darong", "大禮": "Dali", "大義": "Dayi", "太和": "Taihe",
    "安定": "Anding", "延和": "Yanhe", "建國": "Jianguo", "後溝": "Hougou", "新和": "Xinhe",
    "昭德": "Zhaode", "月汀": "Yueting", "枋坪": "Fangping", "林圯": "Linyi", "林杞": "Linqi",
    "桂林": "Guilin", "橫": "Heng", "水塔": "Shuita", "環河": "Huanhe", "益民": "Yimin",
    "祖師": "Zushi", "竹圍": "Zhuwei", "竹山": "Zhushan", "育德": "Yude", "育才": "Yucai",
    "育英": "Yuying", "自強": "Ziqiang", "興隆": "Xinglong", "菜園": "Caiyuan", "過坑": "Guokeng",
    "集山": "Jishan", "雲林": "Yunlin", "頂林": "Dinglin", "頂橫": "Dingheng", "鯉南": "Linan",
    "鹿山": "Lushan",
}


def english(name):
    if not name:
        return ""
    if name == "中正新村":
        return "Zhongzheng Village"
    if name.endswith("林森巷"):
        return "Linsen Lane"
    if name.endswith("鹽埕巷"):
        return "Yancheng Lane"
    root = next(key for key in NAMES if name.startswith(key))
    end = name[len(root):].translate(str.maketrans("一二三四六", "12346"))
    number = re.findall(r"[\d-]+", end)
    if end.endswith("段"):
        return f"{NAMES[root]} Road Sec. {number[0]}"
    kind = {"巷": "Lane", "弄": "Alley", "路": "Road", "街": "Street", "橋": "Bridge"}[end[-1]]
    if "東" in end:
        kind = "East " + kind
    if "西" in end:
        kind = "West " + kind
    if "橫" in end:
        kind = "Cross " + kind
    return " ".join([NAMES[root], kind, *number[-1:]])


def local_extract(source, key):
    local = json.loads((source.parent / f"{key}_local_m_ext.json").read_text())
    if local["origin"]["name"] != "竹山連興宮" or not local["axes"].startswith("x_east_m, y_north_m"):
        raise ValueError(f"Expected {key} in metres east and north of Lianxing Temple")
    return local


def footprints(source, buildings):
    metadata = json.loads((source / "buildings_ext.geojson").read_text())["features"]
    classes = {f["properties"]["id"]: f["properties"]["class"] for f in metadata}
    for row in buildings:
        row["class"] = classes.pop(row["id"])
        row["texture_same_road"] = row["road"] == row["texture_node_road"]
        shell = [(x, -y) for x, y in row.pop("polygon_xy_m")]
        holes = [[(x, -y) for x, y in ring] for ring in row.pop("holes_xy_m")]
        yield row, Polygon(shell, holes)
    if classes:
        raise ValueError(f"{len(classes)} buildings missing in the local extract")


def street_width(tags):
    if tags["osm_id"] == 372951853:
        return 5.7
    if tags["osm_id"] == 665332055:
        return 4.5
    if tags["highway"] == "primary":
        return 8.6
    if tags["oneway"] == "yes":
        return 5.1
    if tags["highway"] == "service":
        return 4.3 if tags["name"] else 3.7
    lanes = int(tags["lanes"] or 0)
    if lanes >= 3:
        return lanes * 3.2 + 1.8
    if lanes == 2 or tags["highway"] in ("secondary", "tertiary"):
        return 8.5
    return 6.0


def plane(p):
    return p.real, p.imag


def vertex(p, h):
    return p.real, h, p.imag


def unit(p):
    return p / abs(p)


def encoded(data):
    return base64.b64encode(data).decode("ascii")


def webp(image, quality=88):
    stream = io.BytesIO()
    image.save(stream, format="WEBP", quality=quality, method=6)
    return encoded(stream.getvalue())


def uv_rect(rect):
    l, t, r, b = rect
    return [(l, b), (l, t), (r, t), (r, b)]


class Surface:
    def __init__(self):
        self.vertices = []
        self.colors = []
        self.indices = []
        self.uvs = []
        self.solids = []

    def add(self, points, indices, color, uvs, solid):
        start = len(self.vertices)
        self.vertices.extend(points)
        self.colors.extend([color] * len(points))
        self.uvs.extend(uvs)
        self.indices.extend(start + i for i in indices)
        if solid:
            self.solids.extend(points[i] for i in indices)

    def pack(self, kind):
        vertices = np.round(np.array(self.vertices) * 256) / 256
        indices = np.array(self.indices, dtype="<i4").reshape(-1, 3)
        a, b, c = vertices[indices.T]
        axes = np.cross(c - a, b - a)
        lengths = np.linalg.norm(axes, axis=1)
        valid = lengths > 1e-6
        normals = np.zeros_like(vertices)
        normals[indices[valid]] = (axes[valid] / lengths[valid, None])[:, None, :]
        colors = np.array([tuple(bytes.fromhex(c)) + (255,) for c in self.colors]) / 255
        if kind == "plain":
            colors[vertices[:, 1] < .18, :3] *= .79
        data = {
            "kind": kind,
            "steps": encoded(np.diff(vertices, axis=0, prepend=np.zeros((1, 3))).astype("<f4")),
            "normal": encoded((np.round(normals * 128) / 128).astype("<f4")),
            "color": encoded(colors.astype("<f4")),
            "references": encoded(np.diff(indices[valid].ravel(), prepend=0).astype("<i4")),
        }
        if self.uvs:
            assert len(self.uvs) == len(self.vertices)
            data["uv"] = encoded((np.round(np.array(self.uvs) * 4096) / 4096).astype("<f4"))
        return data


class District:
    def __init__(self):
        self.blocks = defaultdict(lambda: defaultdict(Surface))
        self.materials = {"plain": "", "paint": ""}
        self.architecture = False
        self.prototype = ""
        self.groves = defaultdict(lambda: defaultdict(list))
        self.trunks = []

    def batch(self, p, kind, detail=False):
        if self.prototype:
            distance = 288 if self.prototype in ("Palm", "Camphor", "Banyan") else 104
            return self.blocks[self.prototype, distance][kind]
        market = -192 <= p.real < 64 and -192 <= p.imag < 128
        if detail and market:
            key, cell, distance = "MarketDetail", 32, 102
        elif detail:
            key, cell, distance = "Detail", 64, 130
        elif market and kind == "plain":
            key, cell, distance = "Market", 64, 310
        elif self.architecture:
            key, cell, distance = "Buildings", 128, 385
        else:
            key, cell, distance = "Town", 256, 0
        label = f"{key}_{int(p.real // cell)}_{int(p.imag // cell)}"
        return self.blocks[label, distance][kind]

    def face(self, points, color, kind="plain", uvs=(), solid=False, detail=False):
        indices = (0, 1, 2, 0, 2, 3) if len(points) == 4 else (0, 1, 2)
        block = self.batch(complex(points[0][0], points[0][2]), kind, detail)
        block.add(points, indices, color, uvs, solid)

    def wall(self, a, b, bottom, top, color, **options):
        self.face([vertex(a, bottom), vertex(a, top), vertex(b, top), vertex(b, bottom)], color, **options)

    def slab(self, a, b, width, y, color, **options):
        side = unit(b - a) * (width / 2) * 1j
        self.face([vertex(p, y) for p in (a - side, b - side, b + side, a + side)], color, **options)

    def flat(self, polygon, height, color, kind="plain", tile=0, solid=False):
        for part in geo.get_parts(polygon):
            if part.area < .005:
                continue
            rings = [list(r.coords)[:-1] for r in [part.exterior, *part.interiors]]
            points = np.concatenate(rings)
            ends = np.cumsum([len(r) for r in rings], dtype=np.uint32)
            indices = mapbox_earcut.triangulate_float64(points, ends).tolist()
            uv = (points / tile).tolist() if tile else []
            self.batch(complex(*points[0]), kind).add([(x, height, z) for x, z in points], indices, color, uv, solid)

    def save(self, path, roads, spawn):
        blocks = []
        solids = self.trunks
        counts = Counter()
        for (label, distance), group in self.blocks.items():
            surfaces = []
            for kind, surface in group.items():
                counts[kind] += len(surface.indices) // 3
                solids.extend(surface.solids)
                surfaces.append(surface.pack(kind))
            groups = [encoded(np.array(v, dtype="<f4")) for v in self.groves.get(label, {}).values()]
            blocks.append(dict(name=label, distance=distance, surfaces=surfaces, groups=groups))
        streets = [dict(points=list(r.line.coords), name=r.name, english=english(r.name)) for r in roads]
        self.blocks.clear()
        data = dict(streets=streets, boundary=list(BOUNDARY.exterior.coords)[:-1], spawn=spawn,
                    materials=self.materials, blocks=blocks, collision=encoded(np.array(solids, dtype="<f4")))
        path.write_text(json.dumps(data, separators=(",", ":")))
        print(f"Triangles by material: {dict(counts)}; collision: {len(solids) // 3}")


@dataclass
class Street:
    name: str
    tags: dict
    line: LineString
    width: float


def network(ways):
    roads = []
    paths = []
    clipped = 0
    extensions = []
    for tags in ways:
        line = LineString([(x, -y) for x, y in tags.pop("polyline_xy_m")])
        if tags["osm_id"] in (258127197, 393986170, 665277006, 665770186):
            extension = line.intersection(BOUNDARY).difference(LIMIT)
            extensions.append(Street(tags["name"] or "", tags, extension, street_width(tags)))
        clipped += not LIMIT.contains(line)
        for section in geo.get_parts(line.intersection(LIMIT)):
            name = tags["name"] or ""
            if tags["highway"] in WALKING:
                paths.append((tags, section))
                continue
            width = street_width(tags)
            roads.append(Street(name, tags, section, width))
    approach = next(r.line for r in roads if r.tags["osm_id"] == 258071768)
    temple = approach.project(Point(0, 0))
    a, b = [complex(*approach.interpolate(temple - d).coords[0]) for d in (84, 10)]
    spawn = [*plane(a), math.atan2(a.real - b.real, a.imag - b.imag)]
    print(f"{len(roads)} street lines, {sum(r.line.length for r in roads):.1f} m, {len(paths)} paths, {clipped} ways clipped")
    for osm_id, name, width, nodes in SIDE_STREETS:
        extensions.append(Street(name, {"osm_id": osm_id}, LineString(nodes).intersection(BOUNDARY), width))
    return roads, paths, spawn, extensions


def bespoke(tags):
    return tags["class"] == "temple" or tags["id"].startswith(("71bc1369", "a5da110e", "d5f0c7e7", "80526066"))


def curved_shop_corner(footprint):
    a, b, c, d, e = [complex(*v) for v in footprint.exterior.coords[:-1]]
    start, end = b + unit(a - b)*2.21, c + unit(d - c)*2.43
    pivot = b + (a - b)*((c - b)/(d - c)).imag/((a - b)/(d - c)).imag
    curve = []
    for i in range(6):
        t = i/5
        bend = math.sqrt(2)*t*(1 - t)
        point = ((1 - t)**2*start + bend*pivot + t*t*end)/((1 - t)**2 + bend + t*t)
        curve.append(point)
    return Polygon([plane(p) for p in (a, *curve, d, e)])


def lots(raw, roads, pavement):
    lines = [r.line for r in roads]
    index = geo.STRtree(lines)
    named = defaultdict(list)
    for road in roads:
        named[road.name].append(road.line)
    setback = pavement.buffer(.65, quad_segs=1)
    parcels = geo.STRtree([p for _, p in raw])
    occupied = {}
    blocks = []
    counts = Counter()
    heights = {"040b11d6": (2, 6.58), "7f53afc5": (1, 4.24), "8cf59e66": (1, 4.11), "be8b0f8e": (2, 6.58),
               "5581f971": (3, 9.85), "a983fa5b": (3, 9.9),
               "fe58439c": (1, 3.13), "566e8ef7": (3, 10.02),
               "f1f3d72b": (4, 12.9), "a7e10517": (4, 12.9), "934b720e": (7, 22.16),
               "e310bdf4": (2, 6.67), "a867afd7": (7, 22.4), "c49baebd": (7, 22.4),
               "065da2af": (5, 16.4), "75be6d9e": (1, 3.64), "01e2794e": (1, 4.3),
               "6ec9449e": (1, 4.05), "58f8b2ac": (3, 10.1), "e18ba360": (3, 9.86),
               "c50b9dbb": (1, 3.78), "cd0e8917": (1, 3.47), "a6953056": (1, 3.76),
               "cf895b9c": (1, 3.97), "1001cc43": (1, 3.94),
               "e5c298a0": (2, 6.68), "a275e801": (1, 3.65), "3f3495de": (1, 4.48),
               "f42df08f": (2, 6.45), "6a24136d": (1, 3.8), "314bfec5": (1, 4.25), "fdc76a16": (2, 7.61),
               "f17f570f": (1, 4.8), "46d126a4": (1, 3.7), "0ab38dc7": (1, 3.7),
               "8f597b77": (2, 6.2), "e79225c1": (2, 6.4), "4cbc002e": (1, 3.86),
               "ab45a320": (3, 9.6), "1f593e53": (3, 9.6), "3381feb4": (3, 10.93),
               "6a811d5e": (1, 3.72), "6de71344": (1, 4.42), "7d213734": (1, 3.88),
               "6cff10d6": (1, 4.37), "ded6a86b": (1, 4.83),
               "e58d75d1": (1, 4.52), "e1804f4a": (1, 3.52), "75e53efb": (3, 10.4), "5ede2c50": (1, 3.58),
               "e1853371": (1, 4.41), "539309f4": (2, 6.17),
               "cefdd37d": (3, 9.9), "8ece92e1": (3, 9.85), "5579417c": (3, 9.73),
               "45afdbe2": (4, 12.92), "3e98531e": (4, 12.52), "11f6485b": (1, 3.51),
               "33442dd2": (4, 12.8), "67b45485": (1, 4.75), "b78b52f1": (2, 6.47), "1c406209": (2, 6.15),
               "e111ecea": (1, 3.94), "e8644769": (1, 3.22), "c5c46f06": (2, 6.48),
               "d3447514": (2, 6.3), "f5e2a1c9": (1, 3.55), "50c912cb": (1, 4.3),
               "9bad1971": (1, 4.1), "9cb4054d": (2, 6.62), "a193c5ed": (1, 4.7),
               "901f0c39": (3, 8.94), "cf0462ad": (1, 3.64), "222528c8": (1, 3.31),
               "2ad173dd": (3, 9.8), "6537f9bd": (3, 9.84), "69571947": (3, 9.76),
               "8ee5afcf": (1, 3.7), "2eb4165f": (2, 6.67), "429d3dd9": (1, 3.74),
               "3dd119b0": (3, 9.49), "66b291f6": (3, 9.54), "df10c934": (1, 4.72),
               "78b84355": (4, 12.62), "d5869f72": (1, 4.27), "65c7664b": (2, 5.95),
               "74ce7879": (2, 6.66), "07e69ec3": (1, 3.72), "ec7e1b29": (1, 4.54),
               "ea4c849a": (3, 9.83), "23f791fe": (1, 3.55), "54837c33": (1, 3.87),
               "62b4c341": (1, 3.49), "db48749c": (2, 6.48), "d1aba312": (1, 3.62),
               "90f054cc": (3, 9.74), "f177025c": (3, 9.81), "b1b11956": (1, 3.51),
               "3d854094": (1, 3.63), "32245a0c": (5, 16.25), "4135a3cc": (1, 3.24),
               "bfa7544e": (1, 3.73), "52c695d3": (1, 3.47), "3a581be1": (3, 10.45),
               "f73b6663": (2, 6.75), "67e13cd8": (3, 9.87), "b4b5ce72": (3, 9.78),
               "9e09033b": (2, 6.69), "2bcd75ff": (2, 6.52), "f210fba0": (1, 3.18),
               "b6d752f2": (1, 4.25), "a8a14836": (1, 3.43),
               "b756ba61": (3, 9.59), "a69e70ec": (3, 9.18), "73c916d6": (3, 9.71),
               "43b1f46b": (2, 6.32), "0124ca90": (3, 9.85), "e55ea137": (4, 12.95),
               "8dd14e40": (2, 7.64),
               "e4b4038c": (3, 9.84), "530fe9f8": (2, 6.17), "ace7715b": (2, 6.36),
               "3b7ffca4": (2, 6.53), "d48279fc": (2, 6.39), "9427d0af": (2, 6.37), "784a9272": (3, 9.74),
               "15d85600": (1, 3.58), "c329f8fb": (2, 6.69),
               "dfa4beb2": (2, 6.51), "76bf88fa": (2, 6.3), "fe15a04d": (1, 3.39),
               "d3d52314": (2, 6.21), "88f16881": (1, 3.61), "19a26304": (1, 3.72),
               "5bef606d": (1, 4.18), "d6d3fb71": (1, 3.59), "cfc7a415": (2, 6.48),
               "b3ae28c6": (1, 3.81), "45779e52": (2, 6.53), "de85deff": (1, 3.88),
               "74150df9": (1, 3.51), "84eb2368": (1, 3.64), "e52892d4": (1, 3.13),
               "1881ffa0": (2, 6.42), "a5dc5cd3": (1, 3.82), "af6e0b98": (1, 3.84),
               "b2745cb6": (5, 16.26)}
    surveyed_edges = {
        "ace7715b": (1, (-632.492, 424.157), (-618.861, 445.519)),
        "07a3f05f": (4, (-364.839, 169.005), (-354.01, 157.762)),
        "02854113": (2, (-373.815, 178.242), (-366.183, 170.21)),
        "cefdd37d": (0, (590.923, -747.201), (598.808, -749.597)),
        "5579417c": (2, (569.242, -740.963), (583.941, -745.209)),
        "e1853371": (1, (-864.027, 170.091), (-867.909, 167.456)),
        "539309f4": (3, (-873.52, 163.763), (-885.411, 155.716)),
        "3e98531e": (2, (-5.02, 118.51), (-19.343, 97.734)),
        "ca7b9341": (4, (286.502, -267.137), (304.265, -286.655)),
        "e58d75d1": (3, (-778.92, 266.75), (-788.72, 263.293)),
        "3381feb4": (0, (-261.723, 205.47), (-287.803, 177.008)),
        "d707e197": (1, (30.878, 131.404), (18.172, 140.818)),
        "15d747de": (6, (-183.857, -111.805), (-162.975, -125.287)),
        "a550bf15": (6, (-156.156, -130.055), (-128.731, -148.856)),
        "04c687fd": (1, (-3.936, 34.748), (-9.224, 25.388)),
        "ab45a320": (0, (-860.24, -206.52), (-867.09, -190.10)),
        "c76ace7a": (0, (306.46, -243.25), (314.49, -236.52)),
        "23adcdd8": (0, (-80.45, 403.42), (-77.46, 428.43)),
        "684cca61": (2, (183.58, -465.52), (191.91, -466.25)),
        "4ab51f5f": (0, (192.05, -466.61), (198.50, -467.17)),
        "ea7ba84e": (0, (-367.4, 36.01), (-363.61, 32.35)),
        "e0e74813": (1, (-349.01, 153.14), (-328.6, 132.17)),
        "8c91067b": (0, (622.39, -561.83), (629.69, -561.07)),
    }
    for i, (tags, shape) in enumerate(raw):
        if tags["id"].startswith(("3dd33331", "0ed20167", "bb269411", "b0821cb3")):
            counts["excluded"] += 1
            continue
        if tags["id"][:8] in heights:
            tags["levels"], tags["estimated_height_m"] = heights[tags["id"][:8]]
        if tags["id"].startswith("e111ecea"):
            shape = Polygon([(-640.84, -53.06), (-648.48, -39.26), (-637.67, -33.27), (-630.03, -47.07)])
        if tags["id"].startswith("3954c591"):
            shape = Polygon([(358, 342.92), (362.32, 335.14), (361.74, 334.55),
                             (365.35, 329.41), (358.70, 325), (350.22, 338.59)])
        if tags["id"].startswith("a18dc1dc"):
            shape = Polygon([(-368.32, -145.31), (-382.76, -140.87), (-371.47, -104.64), (-357.41, -108.35)])
        if tags["id"].startswith("977c82aa"):
            shape = shape.difference(box(-337, -101, -320.6, -88.5))
        if tags["id"].startswith("314bfec5"):
            shape = Polygon([(-110.955, 92.718), (-114.539, 94.341), (-112.474, 98.605), (-108.615, 96.302)])
        if tags["id"].startswith("18e6c28b"):
            annex = Polygon([(-117.537, 84.473), (-112.908, 81.466), (-116.42, 76.07), (-120.66, 79.63)])
            shape = shape.union(annex)
        if tags["id"].startswith("1c406209"):
            yard = Polygon([(-164.38, 285.16), (-172.58, 277.23), (-184.96, 290.05), (-176.75, 297.97)])
            shape = shape.difference(yard)
        if tags["id"].startswith("03e95764"):
            shape = Polygon([(-491.73, 544.79), (-462.39, 543.74), (-462.59, 538.02), (-491.93, 539.07)])
        if tags["id"].startswith("d19f4e75"):
            shape = Polygon([(-443.57, 541.31), (-444.05, 534.53), (-451.63, 535.06), (-451.15, 541.84)])
        if tags["id"].startswith("11d4a6e8"):
            tags["levels"], tags["estimated_height_m"] = 3, 9.6
            shape = shape.union(box(451.94, -645, 460.9, -634.3))
        if tags["id"][:8] in surveyed_edges:
            start, a, b = surveyed_edges[tags["id"][:8]]
            corners = list(shape.exterior.coords)[:-1]
            corners[start], corners[(start+1) % len(corners)] = a, b
            shape = Polygon(corners)
        if tags["id"] in IDENTITIES:
            tags["levels"] = 1
            tags["estimated_height_m"] = 4.75
        lot = shape
        if lot.intersects(setback):
            lot = lot.difference(setback)
            counts["trimmed"] += 1
        for other in parcels.query(shape, predicate="overlaps"):
            if other in occupied:
                lot = lot.difference(occupied[other])
        parts = sorted((part for part in geo.get_parts(lot) if part.area >= 4), key=lambda part: -part.area)
        if not parts:
            counts["excluded"] += 1
            continue
        occupied[i] = parts[0] if len(parts) == 1 else geo.union_all(parts)
        for piece, footprint in enumerate(parts):
            part_tags = tags if not piece else dict(tags, id=f"{tags['id']}-part-{piece}")
            footprint = orient(footprint.simplify(.22), sign=-1)
            if part_tags["id"].startswith("3831513f"):
                footprint = curved_shop_corner(footprint)
            closest = lines[index.nearest(footprint)]
            if part_tags["road"] and named[part_tags["road"]]:
                matched = min(named[part_tags["road"]], key=footprint.distance)
                if matched.distance(footprint) < footprint.distance(closest) + 5:
                    closest = matched
            walls = [complex(*v) for v in footprint.exterior.coords]
            front = None
            best = 0
            for a, b in zip(walls, walls[1:]):
                mid = (a + b) / 2
                nearest = geo.shortest_line(Point(*plane(mid)), closest)
                toward = complex(*nearest.coords[-1]) - mid
                facing = (unit(toward) / unit(b - a)).imag
                score = facing * min(8, abs(b - a)) / (3 + abs(toward))
                if score > best:
                    front, best = (a, b), score
            if bespoke(part_tags) or best <= .10 or abs(front[1] - front[0]) < 2:
                front = None
            if part_tags["id"].startswith("aa558456"):
                yard = dict(part_tags, id=f"{part_tags['id']}-corner-3", view=(87, 331),
                            road="菜園路", levels=1, estimated_height_m=3.23)
                blocks.append((yard, Polygon([plane(p) for p in walls[1:7]]), (walls[3], walls[4])))
                footprint = Polygon([plane(p) for p in walls[:2] + walls[6:]])
            blocks.append((part_tags, footprint, front))
        counts["extension" if tags["is_new_ext"] else "central"] += 1
    print(f"Footprints: {dict(counts)}")
    return blocks


def frontage_lot(tags, center, azimuth, width, depth):
    angle = math.radians(azimuth)
    inward = complex(math.sin(angle), -math.cos(angle))
    half = inward * .5j * width
    offset = inward * depth
    a, b = center - half, center + half
    outline = [a, b, b + offset, a + offset]
    if tags["class"] == "corner":
        arc = [a + inward * 2.9 * complex(1 - math.sin(i * math.pi / 12),
                                         1 - math.cos(i * math.pi / 12)) for i in range(7)]
        outline = arc + outline[1:]
    if tags.get("context") in CURVED_CORNERS:
        radius = min(width*.36, depth*.48, 2.4)
        axis = inward * 1j
        if tags["id"].endswith("-return-left"):
            arc = [a + radius*(axis*(1-math.cos(i*math.pi/8)) + inward*(1-math.sin(i*math.pi/8))) for i in range(4)]
            outline = [a+axis*radius, b, b+offset, a+offset, *arc]
        elif tags["id"].endswith("-return-right"):
            arc = [b + radius*(axis*(math.sin(i*math.pi/8)-1) + inward*(1-math.cos(i*math.pi/8))) for i in range(5)]
            outline = [a, *arc, b+offset, a+offset]
        else:
            raise ValueError(tags["id"])
    lot = Polygon([plane(p) for p in outline])
    return tags, lot, None if tags["class"] == "corner" else tuple(outline[:2])


def add_frontages(nodes, blocks, pavement, paths):
    start = len(blocks)
    with Path(__file__).with_name("zhushan_frontages.tsv").open() as file:
        for row in csv.DictReader(file, delimiter="\t"):
            node = int(row["node"])
            heading = int(row["heading"])
            center = complex(float(row["east_m"]), float(row["south_m"]))
            levels = int(row["levels"])
            road, _ = nodes[node]
            eaves = 3.64 if (node, heading) == (21, 330) else levels * 3.2
            if node == 102 and levels == 1:
                eaves = 3.48
            tags = {"id": f"{node}-{heading}-{center}", "road": road, "class": row["class"],
                    "estimated_height_m": eaves, "levels": levels, "view": (node, heading)}
            blocks.append(frontage_lot(tags, center, float(row["azimuth"]), float(row["width_m"]), float(row["depth_m"])))
    for name in ("zhushan_arcades.tsv", "zhushan_infill.tsv"):
        with Path(__file__).with_name(name).open() as file:
            for row in csv.DictReader(file, delimiter="\t"):
                center = complex(float(row["east_m"]), float(row["south_m"]))
                levels = int(row["levels"])
                eaves = 3.65 if levels == 1 and row["context"].startswith("zushi-") else levels * 3.2
                if row["id"] in {"dazhi-factory-hall", "zhaode-showroom"}:
                    eaves = 5.16 if row["id"] == "dazhi-factory-hall" else 4.37
                tags = {"id": row["id"], "road": row["road"], "class": row["class"], "context": row["context"],
                        "estimated_height_m": eaves, "levels": levels}
                blocks.append(frontage_lot(tags, center, float(row["azimuth"]), float(row["width_m"]), float(row["depth_m"])))
    occupied = geo.STRtree([p for _, p, _ in blocks] + [pavement] + [line.buffer(1.3) for _, line in paths])
    for tags, lot, _ in blocks[start:]:
        if not LIMIT.contains(lot) or len(occupied.query(lot, predicate="intersects")) != 1:
            raise ValueError(f"Overlapping street-view building {tags['id']}")
    print(f"Estimated buildings from street views: {len(blocks) - start}")


def frontages(blocks, strips, roads, nodes):
    streets = geo.STRtree(strips)
    parcels = geo.STRtree([p for _, p, _ in blocks])
    views = defaultdict(list)
    with Path(__file__).with_name("zhushan_facades.tsv").open() as file:
        for view in csv.DictReader(file, delimiter="\t"):
            station, heading = int(view["node"]), int(view["heading"])
            road, camera = nodes[station]
            direction = complex(math.sin(math.radians(heading)), -math.cos(math.radians(heading)))
            views[road].append((station, heading, camera, direction))
    primary = [(tags, lot, front) for tags, lot, front in blocks if front]
    corners = []
    returns = {("2039230f", 3): (155, 57), ("73bf80cc", 3): (3, 150), ("73bf80cc", 4): (3, 150), ("9add285a", 2): (3, 150),
               ("2a530a55", 5): (22, 135),
               ("3381feb4", 0): (18, 319), ("df0965e1", 1): (18, 319), ("df0965e1", 2): (18, 319),
               ("178230c7", 9): (110, 133), ("d707e197", 1): (149, 51), ("d707e197", 2): (149, 51),
               ("ded6a86b", 0): (63, 175),
               ("172fb4d0", 7): (45, 174), ("e1804f4a", 0): (50, 122), ("e58d75d1", 2): (134, 69),
               ("f06b1f71", 1): (191, 311), ("75e53efb", 1): (260, 348), ("74ce7879", 5): (252, 224),
               ("b9cd022d", 2): (194, 143),
               ("a3f661c8", 7): (148, 238), ("a3f661c8", 8): (148, 238), ("a3f661c8", 12): (148, 238),
               ("c752d81e", 1): (92, 17), ("1f593e53", 0): (168, 64),
               ("1c406209", 0): (74, 224), ("6b480185", 0): (74, 224), ("6b480185", 1): (74, 224),
               ("1212dee1", 0): (87, 151), ("1212dee1", 1): (87, 151),
               ("33442dd2", 1): (238, 168), ("33442dd2", 2): (238, 168),
               ("67b45485", 3): (121, 239), ("04c687fd", 1): (21, 150),
               ("a550bf15", 5): (34, 56), ("15d747de", 5): (34, 236)}
    returns.update({("3831513f", k): (20, 57) for k in range(6)})
    for tags, lot, front in primary:
        if "context" in tags:
            left = tags["id"].endswith("-return-left")
            if left or tags["id"].endswith("-return-right"):
                vertices = [complex(*p) for p in lot.exterior.coords]
                start = 3 if left else 1
                side = start if left else len(vertices)-4
                for k in range(start, len(vertices) - (1 if left else 3)):
                    facing = dict(tags, id=f"{tags['id']}-corner-{k}", curved=k != side)
                    corners.append((facing, lot, (vertices[k], vertices[k+1])))
            continue
        if "view" in tags:
            if tags["id"].startswith(("88-329-(-53.", "21-150-(-3.", "21-330-(-21.", "35-233-", "34-236-(-155.75", "112-42-", "94-8-(-466.", "51-124-(-589.63")):
                vertices = [complex(*v) for v in lot.exterior.coords]
                k = 3 if tags["id"].startswith(("88-", "35-", "112-")) else 1
                corners.append((dict(tags, id=f"{tags['id']}-corner-{k}"), lot, (vertices[k], vertices[k+1])))
            continue
        vertices = [complex(*v) for v in lot.exterior.coords]
        for k, (a, b) in enumerate(zip(vertices, vertices[1:])):
            if tags["id"].startswith("3c89fb6e"):
                continue
            key = (tags["id"][:8], k)
            if key == ("040b11d6", 4):
                facing = dict(tags, id=f"{tags['id']}-corner-4", view=(149, 51), road="菜園路")
                corners.append((facing, lot, (a, b)))
                continue
            if key in {("6374798e", 0), ("a275e801", 3)} and front != (a, b):
                corners.append((dict(tags, id=f"{tags['id']}-corner-{k}"), lot, (a, b)))
                continue
            if key in returns and front != (a, b):
                marker = returns[key]
                facing = dict(tags, id=f"{tags['id']}-corner-{k}", view=marker, road=nodes[marker[0]][0])
                corners.append((facing, lot, (a, b)))
                continue
            if front == (a, b) or abs(b - a) < 4.2:
                continue
            mid = (a + b) / 2
            normal = unit(b - a) * 1j
            probe = LineString([plane(mid + normal * d) for d in (.05, 13)])
            exposed = []
            for i in streets.query(probe, predicate="intersects"):
                road = roads[i]
                if not road.name or road.width < 5:
                    continue
                sight = geo.shortest_line(Point(*plane(mid)), road.line)
                toward = complex(*sight.coords[1]) - mid
                if (unit(toward) / normal).real < .76:
                    continue
                ray = LineString([plane(mid + .06 * normal), plane(mid + toward)])
                if len(parcels.query(ray, predicate="crosses")):
                    continue
                for node, heading, camera, direction in views[road.name]:
                    delta = mid - camera
                    if abs(delta) < 42 and (normal / direction).real < -.67 and (delta / normal).real < 0:
                        exposed.append((abs(delta) + abs(toward), node, heading, road.name))
            if exposed:
                _, node, heading, road = min(exposed)
                facing = dict(tags, id=f"{tags['id']}-corner-{k}", view=(node, heading), road=road)
                corners.append((facing, lot, (a, b)))
    with Path(__file__).with_name("zhushan_front_details.tsv").open() as file:
        sides = Counter(row["building"] for row in csv.DictReader(file, delimiter="\t") if "-side-" in row["building"])
    parcels_by_id = {tags["id"]: (tags, lot) for tags, lot, _ in blocks}
    fronts = {front for _, _, front in primary + corners}
    for identifier, count in sides.items():
        owner, edge = identifier.rsplit("-side-", 1)
        tags, lot = parcels_by_id[owner]
        k = int(edge)
        a, b = [complex(*p) for p in lot.exterior.coords[k:k+2]]
        if (a, b) in fronts:
            raise ValueError(f"Already modelled street wall {identifier}")
        road = roads[streets.nearest(Point(*plane((a + b) / 2)))]
        facing = dict(id=identifier, side_count=count, road=road.name, levels=tags["levels"],
                      estimated_height_m=tags["estimated_height_m"])
        facing["class"] = tags["class"]
        corners.append((facing, lot, (a, b)))
    print(f"Secondary street walls: {len(corners)}")
    bays = []
    for tags, lot, front in primary + corners:
        identifier = tags["id"]
        a, b = front
        retail = tags["class"] == "retail" if tags["class"] else tags["road"] in FRONTS
        count = max(1, round(abs(b - a) / 8))
        if "side_count" in tags:
            count = tags["side_count"]
        elif identifier.startswith("ca7b9341"):
            count = 4
        elif identifier == "jishan-fork-gable":
            count = 2
        step = (b - a) / count
        normal = unit(step) * 1j
        for i in range(count):
            profile = tags
            if "side_count" in tags:
                profile = tags
            elif identifier.startswith("a275e801"):
                profile = dict(tags, context="zushi-stall")
            elif identifier.startswith(("e5c298a0", "2b9d6cd7")):
                profile = dict(tags, context="arcade")
            elif identifier.startswith(("be8b0f8e", "7f53afc5", "8cf59e66")):
                profile = dict(tags, context="workshop")
            elif identifier.startswith(("a4e6c178", "da4e9492", "3b816d8c", "193-310-(-629.59")):
                profile = dict(tags, context="apartment")
            elif identifier.startswith(("c50b9dbb", "cd0e8917", "a6953056")):
                profile = dict(tags, context="workshop")
            elif identifier.startswith(("8a7b405d", "78c70880", "6374798e")):
                profile = dict(tags, context="tile-shop")
            elif identifier.startswith(("cf895b9c", "1001cc43", "21dcb175", "b044c077")):
                profile = dict(tags, context="workshop")
            elif identifier.startswith(("b5cc3838", "6c63b4b2")):
                profile = dict(tags, context="tile-shop")
            elif identifier.startswith("380faa83") and "-corner-" not in identifier:
                profile = dict(tags, context="tiled-house")
            elif identifier.startswith("439b15cc") and identifier.endswith("-corner-0"):
                profile = dict(tags, context="corrugated")
            elif identifier.startswith("0f5c4ae0"):
                profile = dict(tags, context="heng-tile")
            elif identifier.startswith("3f3495de"):
                profile = dict(tags, context="showroom")
            elif identifier.startswith("79e02680") and ("-part-" in identifier or "-corner-" in identifier):
                profile = dict(tags, context="caiyuan-grille")
            elif identifier.startswith("b48581b7"):
                profile = dict(tags, context="caiyuan-brick")
            elif identifier.startswith("2039230f") and ("-corner-" in identifier or i >= 2):
                profile = dict(tags, context="yunlin-pink")
            elif identifier.startswith(("ca7b9341", "35214081", "45afdbe2")) and "-corner-" not in identifier:
                profile = dict(tags, context="zhushan-east")
            elif identifier.startswith(("3e98531e", "9230a2e2", "d99c4f77")):
                profile = dict(tags, context="xiaheng-counter")
            elif identifier.startswith("cdc4e11e") and i >= 4:
                profile = dict(tags, context="jishan-fork")
            elif identifier.startswith("f177025c") and "-corner-" in identifier and i == 0:
                profile = dict(tags, context="yanhe-lane")
            elif identifier.startswith(("07a3f05f", "02854113")):
                profile = dict(tags, context="yunlin-arcade")
            elif identifier.startswith(("cefdd37d", "8ece92e1", "5579417c")):
                profile = dict(tags, context="dahe-balconies")
            elif identifier.startswith(("e1853371", "539309f4", "97cf367b")):
                profile = dict(tags, context="daren-workshops")
            mid = a + (i + .5) * step
            segment = LineString([plane(mid - step * .5), plane(mid + step * .5)])
            clearance = segment.distance(strips[streets.nearest(segment)])
            depth = 25
            for offset in (-.4, 0, .4):
                p = mid + step * offset - normal * .005
                ray = LineString([plane(p), plane(p - normal * depth)])
                edge = ray.intersection(lot.boundary)
                if not edge.is_empty:
                    depth = min(depth, Point(*plane(p)).distance(edge))
            bays.append(dict(tags=profile, index=i, count=count, center=mid, normal=normal, front=front, lot=lot,
                             width=abs(step), retail=retail, clearance=clearance, depth=depth,
                             secondary="-corner-" in tags["id"] or "side_count" in tags))
            if tags["id"].startswith("3831513f") and bays[-1]["secondary"]:
                edge = int(tags["id"].rsplit("-", 1)[1])
                if 1 <= edge <= 5:
                    bays[-1]["curve"] = edge - 1
    return bays


def land(world, pavement, blocks, paths, bays, exclusions, extensions):
    rng = np.random.default_rng(82)
    for name, base, texture, veins in (("grain", 218, 16, 6), ("plain", 242, 6, 7), ("leaves", 207, 22, 14)):
        size = 192
        noise = rng.normal(base, texture, (size, size))
        for n in (5, 17, 56):
            tile = Image.fromarray(rng.normal(127, veins, (n, n)).astype(np.float32))
            tiled = Image.fromarray(np.pad(np.asarray(tile), 2, mode="wrap"))
            layer = tiled.resize((size, size), Image.Resampling.BICUBIC, (2, 2, n + 2, n + 2))
            noise += np.asarray(layer) - 127
        world.materials[name] = webp(Image.fromarray(noise.clip(0, 255).astype(np.uint8)).convert("RGB"), 81)
    pads = [p.buffer(1.6, quad_segs=1) for _, p, _ in blocks]
    pads.extend(p.buffer(1.6, quad_segs=1) for p in exclusions)
    pads.append(Polygon([(589.2, -251.7), (600.3, -254.7), (607.3, -242.7), (613.9, -241.1),
                         (611.5, -237.4), (605.1, -236.5), (597.4, -230.1)]))
    for bay in bays:
        if bay["index"] or bay["clearance"] > 12:
            continue
        a, b = bay["front"]
        toward = bay["normal"] * (bay["clearance"] + 2.3)
        pads.append(Polygon([plane(v) for v in (a, b, b + toward, a + toward)]))
    walks = [line.buffer(1.3, quad_segs=1) for _, line in paths]
    stone = geo.union_all([pavement.buffer(1.9, quad_segs=1), *pads, *walks]).simplify(.45)
    lanes = geo.union_all([r.line.buffer(r.width / 2, quad_segs=3) for r in extensions])
    shoulders = lanes.buffer(.78, quad_segs=2)
    for x in range(-1280, 1280, 256):
        for z in range(-1280, 1280, 256):
            tile = box(x, z, x + 256, z + 256)
            asphalt = pavement.intersection(tile)
            paving = stone.intersection(tile)
            if tile.intersects(shoulders):
                asphalt = asphalt.union(lanes.intersection(tile))
                paving = paving.union(shoulders.intersection(tile))
            paving = paving.difference(asphalt)
            grass = tile.difference(paving).difference(asphalt)
            world.flat(asphalt, 0, "71716f", "grain", 3.89)
            world.flat(paving, 0, "999791", "grain", 4.4)
            world.flat(grass, 0, "71824e", "leaves", 7.2)
    return stone


def survey(roads, nodes):
    nearby = defaultdict(list)
    for i, road in enumerate(roads):
        nearby[road.name].append(i)
    profiles = defaultdict(list)
    with Path(__file__).with_name("zhushan_survey.tsv").open() as file:
        for row in csv.DictReader(file, delimiter="\t"):
            station = int(row["node"])
            name, point = nodes[station]
            camera = Point(*plane(point))
            if not LIMIT.contains(camera):
                continue
            i = min(nearby[name], key=lambda i: roads[i].line.distance(camera))
            line = roads[i].line
            angle = math.radians(float(row["bearing"]))
            direction = complex(math.sin(angle), -math.cos(angle))
            profiles[i].append((line.project(camera), row, direction))
    sections = []
    for i, road in enumerate(roads):
        shape = road.line
        if not profiles[i]:
            primary = road.tags["highway"] == "primary"
            center = "double" if road.width >= 8 else "single"
            if primary or road.tags["oneway"] == "yes":
                center = "median" if primary else "oneway"
            if road.tags["osm_id"] == 471844880:
                center = "double"
            if road.tags["osm_id"] == 660067892:
                center = "plain"
            row = dict(center=center, edges="white", left="-", right="-", mark="-", light="-")
            sections.append((i, shape, row, None))
            continue
        observations = sorted(profiles[i], key=lambda record: record[0])
        for k, (at, row, direction) in enumerate(observations):
            start = (observations[k-1][0] + at) / 2 if k else 0
            end = (observations[k+1][0] + at) / 2 if k+1 < len(observations) else shape.length
            lane = substring(shape, start, end)
            a, b = [complex(*shape.interpolate(t).coords[0]) for t in (max(0, at - 2), at + 2)]
            reverse = ((b - a) / direction).real < 0
            if reverse:
                lane = lane.reverse()
            sections.append((i, lane, row, end - at if reverse else at - start))
    return sections


def glyph(world, p, direction, slot):
    d = direction
    width = d * .56j
    x = slot * 64
    uv = uv_rect(((x + 1) / 1024, 97 / 256, (x + 63) / 1024, 159 / 256))
    corners = [p - d - width, p + d - width, p + d + width, p - d + width]
    world.face([vertex(q, .023) for q in corners], "ffffff", kind="sign", uvs=uv, detail=True)


def market_signals(world, nodes):
    for h in (56, 146, 236):
        f = view(world, nodes, 34, h)
        side = -1 if h in (56, 146) else 1
        x = side*(3.58 if h == 146 else 4.76)
        z = 7.34 if h == 146 else 6.73
        column(world, f.point(x, z), .075, 0, 5.5, "858780", True)
        f.box(x*.56, z, abs(x)*.94, .127, 5.27, 5.38, "646862", detail=True)
        f.box(x*.18, z, 1.39, .34, 4.89, 5.44, "28423c", detail=True)
        lamps = ("73332f","735632","70c485") if h==146 else ("e45540","684c34","345947")
        for j,color in enumerate(lamps):
            u = x*.18 + (j-1)*.423
            for k in range(8):
                frame = [(u+math.cos(t*math.pi/4)*.156,z-.184,5.16+math.sin(t*math.pi/4)*.156)
                         for t in (k,k+1)]
                f.face([*frame,(u,z-.184,5.16)], color, True)
            f.box(u, z-.19, .32, .36, 5.3, 5.36, "33493d", detail=True)
        index = FRONTS.index("集山路三段" if h==146 else "下橫街")
        u,v = index%5*202, 160+index//5*48
        banner(world, f.point(x*.65-.91,z-.093), f.point(x*.65+.91,z-.093),5.11,.52,(u,v,u+202,v+48))
        if h == 146:
            continue
        f = f.turn(-2.11,9.45)
        for dx in (-1.61,1.61):
            world.slab(f.point(dx,-1.73),f.point(dx,1.73),.113,.023,WHITE,kind="paint")
        for dz in (-1.73,1.73):
            world.slab(f.point(-1.66,dz),f.point(1.66,dz),.113,.023,WHITE,kind="paint")
        for dx in (-.46,.46):
            for i in range(10):
                ring=[f.point(dx+r*math.cos(j*math.tau/10),r*math.sin(j*math.tau/10))
                      for r,j in ((.28,i),(.28,i+1),(.18,i+1),(.18,i))]
                world.face([vertex(q,.021) for q in ring], WHITE, kind="paint",detail=True)
        world.slab(f.point(-.48,.32), f.point(.51,.32), .206,.021, WHITE,kind="paint")
        world.slab(f.point(-.24,.39), f.point(-.43,.78), .103,.021, WHITE,kind="paint")
        world.slab(f.point(.41,.29), f.point(.6,.72), .128,.021, WHITE,kind="paint")
    for h in (56,236):
        f = view(world,nodes,34,h)
        for i in range(8):
            world.slab(f.point(i-3.5,4.76), f.point(i-3.5,6.91), .49,.019,WHITE,kind="paint")
    for h in (149,329):
        f = view(world,nodes,19,h)
        for side in (-1,1):
            world.slab(f.point(side*1.8,4.1),f.point(side*1.8,28.6),.115,.021,WHITE,kind="paint")
            world.slab(f.point(side*2.22,4.64),f.point(side*2.22,10.5),.11,.023,"c85843",kind="paint")
        if h==149:
            glyph(world,f.point(0,5.47),f.inward,2)
            glyph(world,f.point(0,7.64),f.inward,1)
            world.slab(f.point(0,9.15),f.point(0,11.33),.227,.021,WHITE,kind="paint")
            f.face([(-.63,11.33,.021),(.63,11.33,.021),(0,12.39,.021)],WHITE,True)


def drain_channel(world, channel):
    for part in geo.get_parts(channel):
        if part.length < 2.6:
            continue
        world.flat(part.buffer(.13, cap_style="flat", join_style="mitre"), .007, "77746e", "paint")
        for step in range(3, int(part.length), 22):
            a, b = [complex(*part.interpolate(step + v).coords[0]) for v in (-.41, .41)]
            side = unit(b - a) * .158j
            world.face([vertex(v, .019) for v in (a-side, b-side, b+side, a+side)], WHITE,
                       kind="sign", uvs=uv_rect((.827, .41, .986, .593)), detail=True)


def frontage_drains(world, roads, strips, sections, blocks, courtyards):
    parcels = geo.STRtree([p for tags, p, _ in blocks if not bespoke(tags)])
    junctions = geo.STRtree(strips)
    open_space = geo.STRtree(courtyards)
    for i, line, _, at in sections:
        if at is not None or roads[i].tags["osm_id"] == 1127141403:
            continue
        lots = parcels.query(strips[i], predicate="dwithin", distance=3.46)
        if not len(lots):
            continue
        facades = geo.union_all(parcels.geometries.take(lots)).buffer(3.5, quad_segs=1)
        gaps = [strips[j] for j in junctions.query(strips[i], predicate="intersects") if i != j]
        yards = open_space.geometries.take(open_space.query(strips[i], predicate="intersects"))
        margin = facades.difference(geo.union_all([*gaps, *yards]).buffer(.63, quad_segs=1))
        for sign in (-1, 1):
            edge = line.offset_curve(sign * (roads[i].width/2 - .14), quad_segs=1)
            drain_channel(world, edge.intersection(margin))


def paint_streets(world, roads, strips, sections):
    nearby = geo.STRtree(strips)
    nodes = Counter(v for r in roads for v in [*r.line.coords, *r.line.coords[1:-1]])
    paint = "efe9d6"
    boxes = {
        "3": (0, -.34, 7.42, 6.57), "67": (0, -.73, 5.86, 6.82),
        "12": (-1.22, -29.41, 5.72, 6.03), "192": (0, -7.9, 4.56, 5.04),
        "115": (1.35, -.65, 2.93, 5.41), "120": (0, 19.89, 6.9, 6.83),
        "126": (-.09, 18.15, 7.34, 8.1),
        "137": (0, -2.24, 7.93, 10.36), "173": (0, 2.1, 8.1, 8.94),
        "198": (.24, .22, 5.42, 6.5), "246": (0, .95, 5.78, 7.35),
        "253": (0, 8.83, 7.47, 5.88), "257": (0, 2.16, 6.62, 5.31),
    }
    market_turn = Frame(world, 77.15-28.43j, .88365-.46814j)
    hatching(market_turn, 0, -2.73, 4.84, 5.54)
    fork = Frame(world, 257.6-398.84j, .81915-.57358j)
    apex = fork.point(.84, 4.5)
    for x in (-1.42, 2.09):
        world.slab(apex, fork.point(x, 22.7), .159, .021, paint, kind="paint")
    for i in range(1, 11):
        z = 4.5+i*1.64
        a = .84-(z-4.5)*.124
        b = .84+(z-4.5)*.0687
        world.slab(fork.point(a, z), fork.point(b, z+.18*(b-a)), .267, .021, paint, kind="paint")
    for x in (2.09, 2.35):
        world.slab(fork.point(x, 22.7), fork.point(x+5.04, 52.07), .139, .021, paint, kind="paint")
    for i in range(7):
        plant(fork, "Hedge", .78, 25.13+i*1.67, .83+.08*math.sin(i))
    for i, lane, row, at in sections:
        r = roads[i]
        if r.tags["osm_id"] == 665332054:
            for t in (43, 163):
                p, q = [complex(*lane.interpolate(d).coords[0]) for d in (t, t+1)]
                glyph(world, p, unit(q-p), 0)
        if r.tags["osm_id"] in (1135597688, 665309554, 448090487, 627812426, 448090486, 665309553):
            continue
        if r.width < 5 and at is None and r.tags["osm_id"] != 471844880:
            continue
        cuts = [strips[k] for k in nearby.query(strips[i], predicate="intersects")
                if k != i and r.name != roads[k].name]
        junctions = geo.union_all(cuts).buffer(.65, quad_segs=1)
        center = row["center"]
        bands = []
        if r.tags["osm_id"] in (258071769, 334956570):
            approach = Frame(world, 203.847-169.530j, .704-.710j)
            if r.tags["osm_id"] == 258071769:
                hatching(approach, 0, -2.82, 5.92, 9.57)
            bands.append(bounds(approach, -3.46, 3.46, -3.14, 7.09))
        school = r.tags["osm_id"] == 151020254
        if school:
            gate = Frame(world, -375.933+324.655j, .73135-.682j)
            bands.append(bounds(gate, -5.79, 5.79, -.67, 3.52))
            for j in range(19):
                x = .52*(j-9)
                world.slab(gate.point(x, -.53), gate.point(x, 3.38), .51, .019,
                           paint if j%2==0 else "539c98", kind="paint")
        if row.get("node") == "237":
            bands.append(heyu_crossing(world))
        if row.get("node") in ("115", "117", "137"):
            bands.append(dazhi_crossing(world, int(row["node"])))
        if row.get("node") == "11":
            bands.append(dali_crossing(world))
        if row.get("node") == "124":
            bands.append(bounds(Frame(world, 897.81-386.74j, .96+.28j), -5.77, 5.77, -4.08, 4.06))
        if row.get("node") == "162":
            hatching(Frame(world, 516.6-720.48j, .939-.345j), 0, -2.55, 4.56, 5.1)
        if row.get("node") == "192":
            d = unit(complex(*lane.coords[-1]) - complex(*lane.coords[-2]))
            glyph(world, complex(*lane.interpolate(at+14).coords[0]) - 1.24j*d, -d, 0)
        if row.get("node") == "148":
            bands.append(yunlin_crossing(world))
        if r.tags["osm_id"] == 258071770:
            continue
        if row["mark"] == "box":
            x, start, width, distance = boxes[row["node"]]
            heading = math.radians(float(row["bearing"]))
            f = Frame(world, complex(*lane.interpolate(at).coords[0]), complex(math.sin(heading), -math.cos(heading)))
            hatching(f, x, start, width, distance)
            bands.append(bounds(f, x-width/2, x+width/2, start, start+distance).buffer(.22, quad_segs=1))
        if r.tags["osm_id"] == 258099664:
            bands.append(Point(-33.22, -201.8).buffer(8.17, quad_segs=8))
        if r.tags["osm_id"] == 627425392:
            bands.append(zushi_crossing(world, hatching))
        if r.tags["osm_id"] in (150909508, 258099665):
            corner = Point(-156.25, -122.8)
            extent = 7.33 if r.tags["osm_id"] == 150909508 else 9.62
            if lane.distance(corner) < extent:
                bands.append(corner.buffer(extent, quad_segs=6))
        if ((r.tags["oneway"] != "yes" or center == "median") and not r.name.endswith("橋")
                and r.width >= 5.6 and (r.name in FRONTS or r.width >= 8)):
            for v in lane.coords:
                if abs(complex(*v) - (140.51+236.74j)) < .1 or abs(complex(*v) - (631.9-501.48j)) < .1:
                    continue
                if r.tags["osm_id"] == 150909508 and abs(complex(*v)-complex(-156.25,-122.8)) < .1:
                    continue
                if r.tags["osm_id"] == 1246283186 and abs(complex(*v) - complex(-179.33, 281.84)) < .1:
                    continue
                if nodes[v] < 3 or not any(roads[k].width >= 5 and roads[k].name != r.name
                                           for k in nearby.query(Point(v), predicate="intersects")):
                    continue
                crossing = lane.project(Point(v)) + 8
                if crossing > lane.length - 5:
                    continue
                a, b = [complex(*lane.interpolate(crossing + e).coords[0]) for e in (-1.35, 1.35)]
                if junctions.distance(Point(*plane(a))) < .2:
                    continue
                crossing = LineString([plane(a), plane(b)]).buffer(r.width * .5, cap_style="flat")
                if any(crossing.intersects(p) for p in bands):
                    continue
                bands.append(crossing.buffer(.4, quad_segs=1))
                d = unit(b - a)
                count = int(r.width - 1)
                for k in range(count):
                    shift = 1j * d * (k - (count - 1) / 2)
                    world.slab(a + shift, b + shift, .51, .019, paint, kind="paint")
        if bands:
            junctions = geo.union_all([junctions, *bands])
        marks = []
        if row["edges"] != "none":
            offset = r.width / 2 - (.58 if r.width >= 6 else .43)
            if row.get("node") in {"19", "20", "21", "136"}:
                offset = 1.73
            marks = [(-offset, paint), (offset, paint)]
            if row.get("node") == "174":
                marks[1] = (offset, YELLOW)
            if row["edges"] == "red":
                marks = [(-offset, "c95446"), (offset, "c95446")]
            elif row["edges"] == "cycle":
                marks.append((-r.width / 2 + .1, "ce4837"))
                bike = lane.offset_curve(-r.width / 2 - .66, quad_segs=2)
                world.flat(bike.buffer(.72, cap_style="flat").difference(junctions), .008, "489989", "paint")
        if row.get("node") == "108":
            p = complex(*lane.interpolate(lane.length-19).coords[0])
            d = unit(complex(*lane.coords[-1]) - p)
            world.slab(p, p+d*2.84, .25, .02, paint, kind="paint")
            world.face([vertex(p+d*v, .02) for v in (2.83-.67j, 4.31, 2.83+.67j)], paint, kind="paint")
        if row.get("node") == "51":
            d = unit(complex(*lane.coords[1]) - complex(*lane.coords[0]))
            for sign in (-1, 1):
                p = complex(*lane.interpolate(22).coords[0]) + d*sign*1.93j
                world.slab(p-1.4*d, p+1.61*d, .23, .019, paint, kind="paint")
                world.face([vertex(p+d*v, .019) for v in (1.6-.54j, 2.83, 1.6+.54j)], paint, kind="paint")
                end = p + sign*1.16j*d
                world.slab(p-.66*d, end, .23, .019, paint, kind="paint")
                world.face([vertex(end+d*v, .019) for v in (-.37, .59j*sign, .37)], paint, kind="paint")
        if row.get("node") == "123":
            shoulder = substring(lane, 0, 43)
            cycle = shoulder.offset_curve(-r.width / 2 - .66, quad_segs=2)
            world.flat(cycle.buffer(.72, cap_style="flat").difference(junctions), .008, "489989", "paint")
            border = shoulder.offset_curve(-r.width / 2 + .1, quad_segs=2)
            world.flat(border.buffer(.068, cap_style="flat").difference(junctions), .012, "ce4837", "paint")
        if center == "double":
            marks += [(-.145, YELLOW), (.145, YELLOW)]
        if center == "single":
            marks.append((0, YELLOW))
        if center == "median" and marks:
            marks[0] = (marks[0][0], YELLOW)
        for offset, color in marks:
            line = lane.offset_curve(offset, quad_segs=1, join_style="mitre", mitre_limit=2) if offset else lane
            if r.tags["osm_id"] == 665480032 and offset < 0:
                line = substring(line, 23, line.length)
            if r.tags["osm_id"] == 258122174 and offset > 1:
                line = line.difference(Point(257.6, -398.84).buffer(22.67))
            if row.get("node") == "149" and abs(offset) > 1:
                line = line.difference(Point(-16.36, 92.32).buffer(33.94))
            if row.get("node") == "210" and abs(offset) > 1:
                window = Point(652.35, -589.64).buffer(29)
                for red in geo.get_parts(line.intersection(window).difference(junctions)):
                    world.flat(red.buffer(.068, cap_style="flat"), .012, "c95446", "paint")
                line = line.difference(window)
            for segment in geo.get_parts(line.difference(junctions)):
                if segment.length > .5:
                    world.flat(segment.buffer(.068, cap_style="flat", join_style="mitre"), .012, color, "paint")
        if at is not None and (row["edges"] != "none" or row["node"] in {"102", "206", "207"}) and center != "median":
            for side in (-1, 1):
                curb = lane.offset_curve(side * (r.width / 2 - .14), quad_segs=1)
                drain_channel(world, curb.difference(junctions))
        if not school and (center in ("dash", "median") or r.width > 10):
            dashed = lane
            if row.get("node") in {"102", "234"}:
                split = at + (2.8 if row["node"] == "102" else 13.8)
                approach, exit_lane = substring(lane, 0, split), substring(lane, split, lane.length)
                double, dashed = (approach, exit_lane) if row["node"] == "102" else (exit_lane, approach)
                for offset in (-.145, .145):
                    line = double.offset_curve(offset, join_style="mitre").difference(junctions)
                    world.flat(line.buffer(.068, cap_style="flat"), .012, YELLOW, "paint")
            for distance in range(4, int(dashed.length-2), 10):
                a, b = [complex(*dashed.interpolate(distance + j).coords[0]) for j in (-1.6, 1.6)]
                if not junctions.is_empty and junctions.distance(Point(*plane(a))) < 3:
                    continue
                if r.width > 10:
                    for sign in (-1, 1):
                        offset = unit(b-a) * sign * .23j * r.width
                        world.slab(a+offset, b+offset, .14, .012, paint, kind="paint")
                else:
                    world.slab(a, b, .14, .012, YELLOW if center == "dash" else paint, kind="paint")
        if row["mark"] not in ("-", "box"):
            extent = 11 if row["mark"] in ("arrow", "lanes") else 5
            offsets = {"20": (8, 13), "92": (8, 25), "234": (10, 17)}
            for move in offsets.get(row["node"], (13, 8, 2, 20, 26, -3)):
                t = at + move
                if not extent / 2 < t < lane.length - extent / 2:
                    continue
                q = lane.interpolate(t)
                if not junctions.is_empty and junctions.distance(q) < extent / 2:
                    continue
                p = complex(*q.coords[0])
                d = unit(complex(*lane.interpolate(t+1).coords[0]) - p)
                if row["mark"] == "arrow":
                    if row["node"] in ("19", "20", "108"):
                        glyph(world, p-d*3, d, 2)
                        glyph(world, p-d*.75, d, 1)
                    world.slab(p+d, p+d*3.2, .26, .019, paint, kind="paint")
                    if row["node"] == "20":
                        rim = d * 1.78j
                        world.slab(p+d*5.1-rim, p+d*5.1+rim, .26, .026, paint, kind="paint")
                    world.face([vertex(p+d*v, .019) for v in (3.2-.7j,4.45,3.2+.7j)], paint, kind="paint")
                elif row["mark"] == "slow":
                    if row["node"] == "92" and move == 8:
                        d = -d
                    glyph(world, p + .23j * d * r.width, d, 0)
                    if row["node"] in {"92", "234"}:
                        continue
                elif row["mark"] in ("lanes", "limit"):
                    for sign in (1,-1):
                        pos = p + .23j * d * sign * r.width
                        if row["mark"] == "limit":
                            glyph(world, pos, d, 3)
                        else:
                            world.slab(pos-2*d, pos+d, .23, .019, paint, kind="paint")
                            if row["node"] in ("47", "53", "158"):
                                elbow = pos + d * sign * 1.14j
                                world.slab(pos - d * .68, elbow, .23, .019, paint, kind="paint")
                                world.face([vertex(elbow + d * v, .019) for v in (-.5, .61j*sign, .5)], paint, kind="paint")
                            world.face([vertex(pos+d*v, .019) for v in (1-.6j,2.1,1+.6j)], paint, kind="paint")
                elif row["mark"] == "stop":
                    step = d * .44j * r.width
                    world.slab(p-step, p+step, .27, .016, paint, kind="paint")
                break


def make_art(world):
    art = Image.new("RGBA", (1024, 256), "#344442")
    draw = ImageDraw.Draw(art)
    fonts = Path(__file__).resolve().parents[1] / "assets" / "type"

    def text(x, y, word, size, color, latin=False):
        font = ImageFont.truetype(str(fonts / ("Barlow-SemiBold.ttf" if latin else "NotoSansTC-Variable.ttf")), size)
        if not latin:
            font.set_variation_by_axes([780])
        draw.text((x, y), word, font=font, anchor="mm", fill="#" + color)

    draw.rectangle((0, 0, 319, 95), fill="#e1ddd2")
    draw.rectangle((6, 7, 313, 88), fill="#232759")
    text(250, 47, "PX MART", 30, "eeebdf", True)
    draw.rectangle((320, 0, 639, 95), fill="#2a3031")
    for x in range(323, 640, 6):
        draw.line((x, 2, x, 93), fill="#333b39")
    for i, char in enumerate("成功牛排"):
        text(385 + i * 61, 31, char, 49, "c77a69" if i == 2 else "ede6d8")
    text(480, 73, "SUCCESS STEAKHOUSE", 18, "f0e9dd", True)
    draw.rectangle((640, 0, 959, 95), fill="#e3dccd")
    draw.polygon([(651, 6), (812, 6), (794, 59), (641, 59)], fill="#243a68")
    text(725, 30, "世界品質", 32, "f2eee3")
    text(875, 31, "YAMAHA", 31, "b39170", True)
    text(800, 73, "各種機車・中古   修理", 20, "303643")
    for i, char in enumerate(["慢", "汽", "車", "60"]):
        draw.rectangle((i * 64, 96, i * 64 + 63, 159), fill=(0, 0, 0, 0))
        text(i * 64 + 32, 127, char, 46, WHITE, i == 3)
    draw.rectangle((256,96,831,159), fill=(0,0,0,0))
    for i, char in enumerate("親子公園"):
        text(300 + i * 77, 126, char, 52, ["e7b02d","2d976c","eb7125","c23b39"][i])
    text(704, 126, "ZhuShan", 52, "d65b2b", True)
    for i, name in enumerate(FRONTS):
        x, y = i % 5 * 202, 160 + i // 5 * 48
        draw.rectangle((x, y, x + 201, y + 47), fill="#08614b")
        draw.rectangle((x + 3, y + 3, x + 198, y + 44), outline="#fffdf0", width=2)
        text(x + 101, y + 23, name, 35, WHITE)
    draw.rectangle((964, 0, 1023, 95), fill="#71374f")
    for i, letter in enumerate("正易堂"):
        text(991, 10 + i*18, letter, 18, "f1ebd9")
    for i, letter in enumerate("命擇相日"):
        text(985 + (i%2)*12, 60 + i//2*11, letter, 11, "f1ebd9")
    text(991,84,"館",18,"f1ebd9")
    draw.rectangle((844, 101, 1011, 155), fill="#65635d")
    draw.rectangle((849, 106, 1006, 150), outline="#474642", width=2)
    for x in range(854, 1004, 10):
        draw.rectangle((x, 110, x + 5, 126), fill="#343739")
        draw.rectangle((x, 130, x + 5, 147), fill="#343739")
    world.materials["sign"] = webp(art, 91)
    board = Image.new("RGB", (48, 128), "#e0bc68")
    draw = ImageDraw.Draw(board)
    draw.rectangle((2, 2, 45, 125), outline="#9f6652")
    text(24, 15, "竹山", 18, "8e3040")
    for i, letter in enumerate("靈德廟"):
        text(24, 40 + i*31, letter, 30, "812736")
    world.materials["lingde"] = webp(board, 95)


def banner(world, a, b, y, height, box_px):
    x, t, r, bottom = box_px
    uv = uv_rect(((x + 2) / 1024, (t + 2) / 256, (r - 2) / 1024, (bottom - 2) / 256))
    world.wall(a, b, y, y + height, "ffffff", kind="sign", uvs=uv, detail=True)


def store_sign(world, bay):
    node, _ = bay["identity"]
    a, b, low, high = bay["sign"]
    if node in (1, 188):
        world.wall(a, b, low, high, WHITE, detail=True)
        d = bay["normal"] * .025
        stripes = [(0.83, .96, "e26730"), (.45, .62, "146544"), (.1, .25, "b63432")] if node == 1 else [
            (.39, .76, "289caa"), (.12, .25, "de8b9d")]
        for start, end, color in stripes:
            left = a + (b - a) * .48 if node == 1 else a
            world.wall(left + d, b + d, low + (high - low) * start, low + (high - low) * end, color, detail=True)
    else:
        slot = {135: 0, 159: 1, 163: 2}[node]
        span = min(1, 6.2 * (high - low) / abs(b - a))
        mid = (a + b) * .5
        half = (b - a) * (.5 * span)
        banner(world, mid - half, mid + half, low, high - low, (320 * slot, 0, 320 * (slot + 1), 96))


def rooftops(world, footprint, height, tags, front, rng):
    color = front["roof_color"] if front else "817e72"
    world.flat(footprint, height, color, solid=True)
    zhongshan_shed = tags["id"].startswith("102-") and tags["levels"] == 1
    if not front or (footprint.area < 19 and not zhongshan_shed):
        return
    a, b = front["front"]
    axis = unit(b - a)
    inward = -axis * 1j
    if tags["id"].startswith("7f6affbf"):
        return
    if tags["id"] == "225-265-(-437.556+609.912j)":
        row = Frame(world, a, inward)
        quarter = abs(b - a) / 4
        depth = front["depth"] - .2
        for start, span, color, seams in ((0, 1, "b96056", "93433e"), (1, 2, "756f61", "5d5649"), (3, 1, "c77162", "98443c")):
            pitched_sheets(row.turn(start * quarter + .34, 0), span * quarter - .68, depth, height, 1.18, color, seams)
        for i in range(1, 13):
            z = -.32 + (depth * .5 + .32) * i / 13
            y = height + 1.18 * i / 13
            row.wall(quarter, 3 * quarter, z, y, y + .038, "514d44", detail=True)
        return
    if tags["id"].startswith("a635ffdc"):
        walls = [complex(*p) for p in footprint.exterior.coords]
        for index, fraction, depth in ((2, 1, 9.28), (4, 2/3, 8.38)):
            start, end = walls[index:index+2]
            row = Frame(world, start, (end - start) * -1j)
            pitched_sheets(row.turn(.35, 0), abs(end - start) * fraction - .7, depth, height, 2.61, "ab5139", "8c3e33")
        return
    if tags["id"].startswith("a69e70ec"):
        frame = Frame(world, a, inward)
        span = abs(b - a)
        for x in (.16, span - .89):
            for z in (.19, 3.91, 7.63):
                frame.box(x, z, .12, .12, height, height + 1.37, "625e58")
        pitched_sheets(frame, span, 7.82, height + 1.37, 1.28, "837569", "70514a")
        return
    key = tags["id"][:8]
    if key in SOUTHERN_ROOFS:
        rise, sheets, seams = SOUTHERN_ROOFS[key]
        pitched_sheets(Frame(world, a, inward), abs(b-a), min(front["depth"], 11.6), height, rise, sheets, seams)
        return
    if tags["id"].startswith("f210fba0"):
        pitched_sheets(Frame(world, a, inward), abs(b - a), front["depth"], height, .84, "a14e46", "813a36")
        return
    if tags["id"].startswith("2bcd75ff"):
        span = abs(b - a)
        shed = Frame(world, a, inward)
        pitched_sheets(shed.turn(span, 0, -1j), front["depth"], span, height, 1.28, "a45243", "d4c09f")
        for x in (0, span):
            rod(shed, x, height, span / 2, height + 1.28, -.35, .15, "a45243")
        return
    if tags["id"].startswith("b6d752f2"):
        shed = Frame(world, a, inward)
        arch = [((abs(b - a) + .44) * i / 12 - .22, height + .12 + .8 * math.sin(math.pi * i / 12))
                for i in range(13)]
        for x, y in (arch[0], arch[-1]):
            shed.face([(x, 0, height), (x, 0, y), (x, 26.84, y), (x, 26.84, height)], "776e60")
        for (x, y), (u, v) in zip(arch, arch[1:]):
            shed.face([(x, -.35, y), (u, -.35, v), (u, 26.97, v), (x, 26.97, y)], "a9a38f")
            for z in (0, 26.84):
                shed.face([(x, z, height), (x, z, y), (u, z, v), (u, z, height)], "d5cbb2")
            shed.face([(x, -.35, y-.11), (x, -.35, y), (u, -.35, v), (u, -.35, v-.11)], "776e60")
        return
    if tags["id"].startswith("4135a3cc"):
        depth = front["depth"]
        tiled = Frame(world, (a + b) / 2 + inward * depth / 2, inward)
        tiled.roof(abs(b - a) * .5 + .47, depth * .5 + .63, height, 1.97, "7d4338")
        return
    if tags["id"].startswith("52c695d3"):
        shop = Frame(world, a, inward)
        width = abs(b - a) * .5
        depth = front["depth"]
        pitched_sheets(shop, width - .42, depth - .62, height, .89, "979781", "944839")
        upstairs = shop.turn(width, .69)
        upstairs.box(width / 2, 5.21, width, 10.42, height, 9.92, "dbc8ac")
        upstairs.box(width / 2, 5.21, width + .2, 10.68, 9.92, 10.21, "b8a890")
        for y in (height, 6.62):
            upstairs.box(width / 2, -.18, width, 1.59, y, y + .26, "af9c84")
            glazing(upstairs, .64, width - .69, -.05, y + .44, y + 2.71, 5, "5a6460")
            for i in range(33):
                u = i * width / 32
                upstairs.wall(u, u + .041, -.95, y + .25, y + 1.26, "68665e", detail=True)
            upstairs.wall(0, width, -.95, y + 1.23, y + 1.31, "69685e")
        return
    if tags["id"].startswith("62b4c341"):
        shop = Frame(world, a, inward)
        width = abs(b - a)
        depth = front["depth"]
        pitched_sheets(shop, width, depth, height, 1.31, "a34c3d", "883e34")
        for side, span in ((shop, width), (shop.turn(width, 0, -1j), depth)):
            side.wall(0, span, -.15, height + 1.84, height + 1.93, "643c30")
            for i in range(9):
                x = span * i / 8
                side.box(x, -.15, .095, .09, height, height + 1.91, "7f4134")
                if i < 8:
                    low, high = height + .05, height + 1.84
                    start, end = (high, low) if i % 2 else (low, high)
                    rod(side, x, start, x + span / 8, end, -.15, .10, "6b392e")
        return
    if tags["id"].startswith(("c50b9dbb", "a6953056")):
        frame = Frame(world, (a+b)/2, inward)
        market = tags["id"].startswith("c50b9dbb")
        setback = 5.11 if market else 5.73
        width = abs(a-b)-3.01
        depth = 2.24 if market else 11.18
        top = 10.12 if market else 9.4
        frame.box(0, setback+depth*.5, width, depth, height, top, "bcb8a8" if market else "969690")
        frame.box(0, setback+depth*.5, width+.19, depth+.21, top, top+.21, "d1cdc3")
    if tags["id"].startswith("a4e6c178"):
        loft = Frame(world, (a+b)*.5, inward)
        span = abs(a-b)
        for i in range(6):
            for v in (.19, 5.24):
                loft.box((i-2.5)*span*.195, v, .12, .12, height, height+1.87, "77786e", detail=True)
        loft.box(0, 2.83, span+.95, 6.35, height+1.83, height+2.07, "85827a")
        loft.box(0, -.36, span+1, .1, height+1.77, height+2.08, "ccc9b6")
        return
    if tags["id"] == "dayong-lane-house":
        shelter = Frame(world, (a+b)*.5, inward)
        for x in (-8.22, -4, 0, 4, 8.22):
            for z in (.34, 7.6):
                shelter.box(x, z, .09, .09, height-.04, height+1.17, "595c5a", detail=True)
        shelter.box(0, 4, 17.12, 8.41, height+1.14, height+1.36, "b2b3a8")
        return
    if tags["id"].startswith("yimin-hall"):
        peak = (a+b)/2 + inward*5.39
        points = [complex(*q) for q in footprint.exterior.coords]
        for u,v in zip(points,points[1:]):
            world.face([vertex(u,height),vertex(v,height),vertex(peak,height+2.22)], "d8d1bf")
        return
    if tags["id"] == "zhaode-showroom":
        frame = Frame(world, (a+b)/2, inward)
        frame.box(-.77, 4.32, 3.4, 1.66, height, height+1.68, "838783", detail=True)
        for x in (-1.58, .03):
            tank(frame, x, 4.32, height+1.68)
    if tags["id"] == "jianguo-corner-garage":
        tank(Frame(world, (a+b)/2, inward), -2.53, 2.74, height)
        return
    if tags["id"] == "zushi-stall-1":
        stand = Frame(world, (a+b)*.5 + inward*1.43, inward)
        for side in (1, 1j, -1, -1j):
            face = stand.turn(0, 0, side)
            face.box(-.67, -.67, .09, .09, height, height+1.87, "545557")
            for y in (height+.08, height+1.0, height+1.83):
                face.wall(-.67, .67, -.67, y, y+.067, "797871", detail=True)
            for y in (height+.08, height+1):
                for sign in (-1, 1):
                    face.face([(-.67*sign, -.67, y), (-.67*sign, -.67, y+.067),
                               (.67*sign, -.67, y+.9), (.67*sign, -.67, y+.833)], "53575c", True)
        tank(stand, 0, 0, height+1.87)
    if tags["id"].startswith(("1146ea47", "d99c4f77")):
        return
    if tags.get("context") in CURVED_CORNERS or tags.get("context") == "xinglong-frame":
        return
    if (zhongshan_shed or tags.get("view") == (21, 330)
            or tags["id"].startswith(("a8a14836", "jishan-fork-eave-", "zushi-stall-", "zushi-scallop"))):
        depth = front["depth"]
        if tags["id"].startswith("102-35-(367.47"):
            a, b, depth = a + inward * depth, a, abs(b - a)
            axis, inward = -inward, axis
        c, d = b+depth*inward, a+depth*inward
        back = height+(.72 if zhongshan_shed else .37)
        eave = height+.03
        tin = color if zhongshan_shed else rng.choice(("827f74", "86857c", "727875", "697477"))
        world.face([vertex(a, eave), vertex(b, eave), vertex(c, back), vertex(d, back)], tin)
        world.wall(d, c, height, back, tin)
        world.wall(a, b, height-.12, eave, "756b5e", detail=True)
        for x, y in ((a, d), (b, c)):
            world.face([vertex(x, eave), vertex(y, back), vertex(y, height), vertex(x, height)], "988e78")
        for i in range(1, round(abs(b-a)/.29)):
            x = a+.29*i*axis
            y = x+depth*inward
            world.face([vertex(x, eave+.013), vertex(x+axis*.031, eave+.013), vertex(y+axis*.031, back+.013),
                        vertex(y, back+.013)], "a39f93", detail=True)
        return
    if tags["id"].startswith("2039230f"):
        f = Frame(world, 83.695-161.558j, .83867-.54464j)
        f.box(10.77, 25.91, 8.54, 11.16, height, height+2.84, "b98578")
        f.box(10.77, 25.91, 8.74, 11.29, height+2.81, height+3.02, "bcb4a3")
        f.box(10.04, 27.16, 5.91, 7.57, height+2.99, height+4.47, "d0b29b")
        for h in (height+.21, height+2.49):
            f.wall(6.59, 14.93, 20.31, h, h+.097, "d7c0b0", detail=True)
        for u in (7.63, 10.57, 13.15):
            f.wall(u-.49, u+.49, 20.27, height+.9, height+2.01, "5b6268")
        return
    if tags["id"] in {"yunlin-brick", "dazhi-factory-hall", "qianshan-row-gable"}:
        color, end, rise = {
            "yunlin-brick": ("86a68c", "9cb89c", 2.18),
            "dazhi-factory-hall": ("4b535c", "535c65", 1.48),
            "qianshan-row-gable": ("b4b0a4", "dfded4", 1.44),
        }[tags["id"]]
        points = [complex(*v) for v in footprint.exterior.coords[:-1]]
        e, f, g, h = points
        i, j = (e+f)/2, (g+h)/2
        for u,v in ((e,h), (f,g)):
            world.face([vertex(u, height), vertex(v, height), vertex(j, height+rise), vertex(i, height+rise)], color)
        for u,v,tip in ((e,f,i), (g,h,j)):
            world.face([vertex(u, height), vertex(v, height), vertex(tip, height+rise)], end)
        return
    span = min(abs(b - a) - .6, 9.6)
    depth = min(front["depth"] - .5, 8)
    if span < 3 or depth < 3:
        return
    if tags["id"].startswith(("0ab38dc7", "46d126a4")):
        color = "334d75" if tags["id"].startswith("0ab38dc7") else "a84a33"
    if tags["id"].startswith(("11f6485b", "e1853371", "jishan-fork-gable")):
        color = "686957"
    if (front["metal_roof"] or front.get("identity") == (1, 138)
            or tags["id"].startswith(("0ab38dc7", "46d126a4", "11f6485b", "e1853371", "jishan-fork-gable"))):
        v = list(footprint.exterior.coords[:-1])
        if len(v) == 4 and footprint.equals(footprint.convex_hull):
            p = [complex(*pair) for pair in v]
            a, b, c, d = p
            ridge = (a + d) / 2, (b + c) / 2
            rise = min(abs(a - d) * .16, 2.1)
            for u, t in [(a, b), (d, c)]:
                world.face([vertex(u, height), vertex(t, height), vertex(ridge[1], height + rise),
                            vertex(ridge[0], height + rise)], color)
            for u, t, tip in [(a, d, ridge[0]), (b, c, ridge[1])]:
                world.face([vertex(u, height), vertex(tip, height + rise), vertex(t, height)], front["wall_color"])
            return
    if tags["id"] in IDENTITIES or tags["id"].startswith(("c50b9dbb", "a6953056")):
        return
    prominent = tags["id"].startswith("3831513f")
    if not prominent and rng.random() > (.43 if front["retail"] else .28):
        if tags["levels"] < 2 or "context" in tags or "elevation" in front:
            return
        frame = Frame(world, (a + b) / 2, inward)
        curb = rng.uniform(.26, .61)
        finish = front["wall_color"]
        frame.box(0, .10, abs(b - a), .21, height, height + curb, finish)
        frame.box(0, .10, abs(b - a) + .07, .29, height + curb, height + curb + .11, tint(finish, 1.12))
        half = span * rng.uniform(.31, .48)
        start = rng.uniform(.58, 1.39)
        rear = depth * .89
        site = Polygon([plane(frame.point(x, z)) for x, z in
                        ((-half, start), (half, start), (half, rear), (-half, rear))])
        if not footprint.contains(site):
            return
        if rng.random() < .29 and rear - start > 2.4:
            paint = rng.choice(["78827e", "758693", "934d42", "758172", "6e8082"])
            steel = tint(paint, .71)
            eave = height + rng.uniform(1.73, 2.31)
            for z, y in ((start, eave), (rear, eave + .38)):
                frame.wall(-half, half, z, y - .17, y, steel)
                for x in (-half + .12, half - .12):
                    frame.box(x, z, .082, .082, height, y, steel)
            frame.face([(-half, start, eave), (half, start, eave), (half, rear, eave + .38),
                        (-half, rear, eave + .38)], paint)
            if tags["road"] in ("大智路", "前山路一段", "育英路", "中正巷", "頂林路", "過坑巷"):
                frame.wall(-half, half, rear, height, eave + .37, paint)
                for sign in (-1, 1):
                    x = sign * half
                    frame.face([(x, start, height), (x, start, eave), (x, rear, eave + .37), (x, rear, height)], paint)
        elif rear - start > 1.67 and rng.random() < .26:
            x = rng.choice([-1, 1]) * (half - .81)
            frame.box(x, rear - .8, 1.47, 1.47, height, height + .37, "8e8980", detail=True)
            tank(frame, x, rear - .8, height + .37)
        return
    width = span * (.88 if prominent else rng.uniform(.31, .62))
    center = (a + b) * .5 + inward * depth * .53
    wall = "75625b" if prominent else rng.choice(["828484", "b9b7ad", "a3725d", "777c76"])
    u = axis * width * .5
    v = inward * min(1.75, depth * .31)
    rim = [center - u - v, center + u - v, center + u + v, center - u + v]
    if not footprint.contains(Polygon([plane(p) for p in rim])):
        return
    top = height + (2.75 if prominent else rng.uniform(1.25, 2.3))
    for i in range(4):
        if prominent and i == 0:
            world.wall(rim[0], rim[1], height, top, "383e42")
            for j in range(6):
                p = rim[0] + u * j * .395 - inward * .04
                world.wall(p, p + axis * .09, height, top, wall, detail=True)
        else:
            world.wall(rim[i - 1], rim[i], height, top, wall)
    roof = [p + (p - center) * .13 for p in rim]
    world.face([vertex(p, top + (.23 if i in (2, 3) else .02)) for i, p in enumerate(roof)], "77858a")
    world.wall(roof[0], roof[1], top - .12, top + .02, "d2cfc1", detail=True)
    if width > 3.8 and rng.random() < .28:
        point = center - u * .49
        ring = [point + complex(math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)) * .57 for i in range(8)]
        for i in range(8):
            world.wall(ring[i - 1], ring[i], top + .16, top + 1.66, "bfc0b9", detail=True)
            world.wall(ring[i - 1], ring[i], top + 1.66, top + 1.77, "8e9390", detail=True)
            world.face([vertex(ring[i - 1], top + 1.77), vertex(point, top + 1.89),
                        vertex(ring[i], top + 1.77)], "b6b7af", detail=True)


def bamboo_corner(world, lot, height):
    points = [complex(*p) for p in lot.exterior.coords]
    world.flat(lot, height, "91877c", solid=True)
    for i, (a, b) in enumerate(zip(points, points[1:])):
        along = unit(b - a)
        normal = along * 1j
        world.wall(a, b, 0, height, "cab999", solid=True)
        if i in (7, 8):
            continue
        world.wall(a + normal * .03, b + normal * .03, .36, 2.91, "3a4545", detail=True)
        for y in (3.42, 6.44):
            world.wall(a + normal * .05, b + normal * .05, y + .56, y + 2.16, "617982")
            world.wall(a + normal * .14, b + normal * .14, y + .43, y + .57, "9e907a", detail=True)
            world.wall(a + normal * .22, b + normal * .22, y + 2.16, y + 2.31, "786854", detail=True)
        count = max(1, round(abs(a - b) / 1.55))
        for j in range(count):
            p = a + (b - a) * j / count
            world.wall(p + normal * .08, p + normal * .08 + along * .11, .25, height, "c8b191", detail=True)
            for y in (4, 7):
                world.wall(p + normal * .12, p + normal * .12 + along * .045, y, y + 1.65, "574f47", detail=True)
        na = normal if i == 9 else unit(normal + unit(a - points[(i-1) % (len(points)-1)]) * 1j)
        nb = normal if i == 6 else unit(normal + unit(points[(i+2) % (len(points)-1)] - b) * 1j)
        q, r = a + na * .9, b + nb * .9
        world.face([vertex(a, 3.35), vertex(b, 3.35), vertex(r, 3), vertex(q, 3)], "538db6")
        world.wall(q, r, 2.86, 3, "396ba1", detail=True)
    a, b = points[6:8]
    for i in range(4):
        step = unit(b - a)
        mid = a + step * (i * 1.32 + .69)
        for low, high, color in [(0, .38, "353b43"), (.38, 1.43, "637e97"), (1.43, 1.87, "a7b6b9")]:
            world.wall(mid + step * (-.34 + .44j), mid + step * (.34 + .44j), low, high, color, detail=True)


def carports(world, front):
    a, b = front
    axis = unit(b - a)
    normal = axis * 1j
    for k in range(5):
        mid = a + (b - a) * (.36 + k * .138)
        offset = 6.3 if k < 2 else 4.6
        for t in (-2.76, 2.76):
            start = mid + t * axis + normal * offset
            column(world, start, .077, 0, 3.24, "c4c2b4")
            world.wall(mid + t * axis, start, 3.03, 3.16, "676760", detail=True)
        for j in range(6):
            x0, x1 = j/6, (j+1)/6
            height = 3.16 + math.sin(x0 * math.pi) * .71
            h1 = 3.16 + math.sin(x1 * math.pi) * .71
            v0 = mid + axis * ((x0-.5) * 5.6)
            v1 = mid + axis * ((x1-.5) * 5.6)
            u0, u1 = v0 + normal * offset, v1 + normal * offset
            world.face([vertex(v0, height), vertex(v1, h1), vertex(u1, h1), vertex(u0, height)], "b1afa4", detail=True)
            world.face([vertex(u0, height), vertex(u1, h1), vertex(u1, h1-.11), vertex(u0, height-.11)], "797a70", detail=True)


def tiled_side(world, a, b):
    right = unit(b - a)
    normal = right * 1j
    for i in range(3):
        base = 1 + i * 3.2
        start, end = a + right * 2.6, a + right * 4.4
        world.wall(start + normal * .06, end + normal * .06, base, base + 1.6, "424345", detail=True)
        for j in range(10):
            p = start + right * .195 * j + normal * .155
            world.wall(p, p + right * .05, base, base + 1.6, "c5bda8", detail=True)
        for j in range(3):
            p = start + normal * .175
            height = base + j * .76
            world.wall(p, end + normal * .175, height, height + .075, "e5ddcb", detail=True)
        for j in (1, 6):
            mid = a + right * j
            delta = right * .43
            p = mid + normal * .36
            world.wall(p - delta, p + delta, base + .27, base + .86, "d8d2bf", detail=True)
            world.slab(p - delta - normal * .18, p + delta - normal * .18, .36, base + .86, "e0d6c6", detail=True)
            world.wall(p - delta + normal * .03, p + right * .14 + normal * .03, base + .34, base + .79, "494e50", detail=True)


def buildings(world, blocks, bays, roads):
    def solid_wall(a, b, height):
        wall = [vertex(a, 0), vertex(a, height), vertex(b, height), vertex(b, 0)]
        world.batch(a, "plain").solids.extend(wall[i] for i in (0, 1, 2, 0, 2, 3))

    fronts = {}
    arcades = {bay["front"] for bay in bays if "arcade" in bay}
    for bay in bays:
        if bay["front"] in arcades and "arcade" not in bay:
            half = bay["normal"] * .5j * bay["width"]
            solid_wall(bay["center"] + half, bay["center"] - half, bay["tags"]["estimated_height_m"])
        if "identity" in bay:
            store_sign(world, bay)
        if "garage_apron" in bay:
            center, normal = bay["center"], bay["normal"]
            half = normal * .5j * bay["width"]
            offset = normal * bay["garage_apron"]
            edge = (center + half, center + half + offset, center - half + offset, center - half)
            for a, b in zip(edge, edge[1:]):
                solid_wall(a, b, 3.1)
        fronts.setdefault(bay["front"], bay)
    lots_index = geo.STRtree([p for _, p, _ in blocks])
    streets = geo.STRtree([r.line for r in roads])
    for tags, footprint, front in blocks:
        if bespoke(tags):
            continue
        if tags["class"] == "corner":
            bamboo_corner(world, footprint, tags["estimated_height_m"])
            continue
        rng = random.Random(tags["id"])
        profile = fronts.get(front)
        height = tags["estimated_height_m"]
        accent = profile["wall_color"] if profile else "b5afa1"
        rooftops(world, footprint, height, tags, profile, rng)
        if tags["id"].startswith("a37dd203"):
            carports(world, front)
        if tags["id"] == "225-265-(-437.556+609.912j)":
            row = Frame(world, front[0], (front[1] - front[0]) * -1j)
            scooter(row.turn(3.54, -1.37, 1 + .31j), "3d4556")
            scooter(row.turn(10.88, -1.26, -.41 + 1j), "754332")
        for ring in [footprint.exterior, *footprint.interiors]:
            vertices = [complex(*v) for v in ring.coords]
            for a, b in zip(vertices, vertices[1:]):
                width = abs(b - a)
                if (a, b) in fronts:
                    if (a, b) not in arcades:
                        solid_wall(a, b, height)
                    if width >= 4:
                        rim = unit(b - a) * .18j
                        world.slab(a + rim / 2, b + rim / 2, .22, height + .1, "b4b2a2", detail=True)
                        world.wall(a + rim, b + rim, height - .07, height + .1, accent, detail=True)
                    continue
                wall = tint(accent, rng.uniform(.79, .97))
                if tags["id"].startswith(("2eb4165f", "a18dc1dc")):
                    wall = "e1ded5"
                elif tags["id"].startswith("2039230f"):
                    wall = "c9998b"
                elif tags["id"] == "heng-market-ochre-1":
                    wall = "b9a37d"
                elif tags["id"] in ("xiaheng-shops-new", "yunlin-tiled-1"):
                    wall = "d3d4ca"
                if tags["id"].startswith("d99c4f77") and width > 16 and a.imag < 100:
                    market_flank(world, a, b, height)
                    world.wall(a, b, 0, height, "ded9c9", solid=True)
                    continue
                if tags["id"] == "jishan-fork-gable":
                    world.wall(a, b, 0, height, "dad1bc", solid=True)
                    continue
                world.wall(a, b, 0, height, wall, solid=True)
                if profile and b == front[0] and "front_detail" in profile and profile["front_detail"]["upper"] == "wrap":
                    continue
                if tags["id"].startswith("11d4a6e8") and width > 8 and a.imag < -644 and b.imag < -644:
                    tiled_side(world, a, b)
                    continue
                if tags["id"] in ("xiaheng-shops-new", "yunlin-tiled-1", "heng-market-ochre-1"):
                    continue
                if width < 2:
                    continue
                axis = unit(b - a)
                normal = axis * 1j
                mid = (a + b) / 2
                if tags["id"].startswith("2bf41d1e") and b == front[0]:
                    side = Frame(world, a, -normal)
                    side.wall(0, width, -.02, .08, height, "a69787")
                    for i in range(1, 38):
                        u = width * i / 38
                        side.wall(u, u + .033, -.044, .09, height, "897a6d", detail=True)
                    for y in (3.17, 6.34, height - .18):
                        side.wall(0, width, -.065, y, y + .12, "71685b")
                    continue
                if tags["id"] == "177-121-(-455.33+439.19j)" and b == front[0]:
                    end = Frame(world, a, -normal)
                    end.wall(0, width, -.02, 0, height, "d5d5c9")
                    end.box(width/2, -.11, width-.72, .18, 5.24, 8.43, "748375")
                    end.wall(.44, width-.44, -.22, 5.33, 8.34, "adc995")
                    continue
                if tags["id"].startswith("a69e70ec") and a == front[1]:
                    side = Frame(world, a, -normal)
                    side.wall(0, width, -.017, 0, height, "dfd7bd")
                    for y in (1.04, 4.16, 7.24):
                        for x in (3.51, 8.42, 15.96):
                            glazing(side, x - .67, x + .67, -.041, y, y + 1.18, 2, "58574f", "bcb9a7")
                        side.wall(0, width, -.034, y - .91, y - .84, "bfb6a0", detail=True)
                    continue
                if tags["id"].startswith("f1df87e3") and normal.real > .8:
                    world.wall(a + normal * .024, b + normal * .024, 0, height, "ded6c8")
                    continue
                if tags["id"] == "143-155-(566.65-431.19j)" and normal.real < -.8:
                    flank = Frame(world, a, -normal)
                    flank.wall(0, width, -.02, 0, height, "9a5340")
                    for j in range(1, 89):
                        y = j * height / 89
                        flank.wall(0, width, -.04, y, y + .018, "b67b67", detail=True)
                    for level in range(1, 4):
                        y = level * 3.2
                        flank.wall(0, width, -.06, y - .21, y + .1, "93786b")
                    for x in (.16, width * .49, width - .16):
                        flank.box(x, -.08, .28, .19, 0, height, "846f62")
                    continue
                if tags["id"].startswith("aa558456") and tags["levels"] == 4 and normal.imag > .8:
                    f = Frame(world, mid, -normal)
                    f.wall(-width / 2, width / 2, -.02, 3.21, height, "a25b47")
                    for level in range(1, 4):
                        floor = 3.2 * level
                        f.wall(-width / 2, width / 2, -.04, floor, floor + .28, "786959")
                        for x in (-.32 * width, .04 * width, .33 * width):
                            f.wall(x - .63, x + .63, -.08, floor + 1.1, floor + 2.35, "4e4b46")
                            f.wall(x - .03, x + .03, -.11, floor + 1.1, floor + 2.35, "9a8c7b")
                    tank(f, -width * .31, 1.17, height)
                    continue
                if len(lots_index.query(Point(*plane(mid + normal * .92)), predicate="within")):
                    continue
                if width >= 3.5 and ring == footprint.exterior and not tags["id"].startswith("04c687fd"):
                    point = Point(*plane(mid))
                    sightlines = []
                    for index in streets.query(point, predicate="dwithin", distance=20):
                        street = roads[index]
                        target = complex(*geo.shortest_line(point, street.line).coords[-1])
                        distance = abs(target - mid) - street.width * .5
                        facing = (unit(target - mid) / normal).real
                        if distance > 14 or facing < .66:
                            continue
                        ray = LineString([plane(mid + normal * .07), plane(target)])
                        if not len(lots_index.query(ray, predicate="intersects")):
                            sightlines.append((distance / facing, index, distance))
                    if sightlines:
                        _, index, distance = min(sightlines)
                        draw_flank(world, tags, a, b, roads[index].name, distance, wall)
                        continue
                world.wall(a + normal * .028, b + normal * .028, 0, .58, tint(wall, .61), detail=True)
                if width > 5.5:
                    world.wall(a + normal * .12, b + normal * .12, height - .27, height + .01, tint(wall, .84))
                if width < 3 or rng.random() < .31:
                    continue
                count = min(4, max(1, round(width / 5.8)))
                w = min(width / count * .24, 1.16)
                color = rng.choice(["485e62", "3e4e50", "566263", "515758"])
                for k in range(count):
                    pos = a + (b - a) * ((k + .5) / count)
                    left, right = pos - axis * w, pos + axis * w
                    for level in range(tags["levels"]):
                        y = 1.28 + 3.2 * level
                        world.wall(left + normal * .04, right + normal * .04, y, y + 1.14, color, detail=True)
                        world.wall(left + normal * .12, right + normal * .12, y - .11, y, accent, detail=True)
                        if tags["id"].startswith("04c687fd") and width < 11:
                            world.slab(left + normal*.31, right + normal*.31, .62, y+1.14, "ab9d80", detail=True)
                            for j in range(1, 8):
                                p = left + (right-left)*j/8 + normal*.16
                                world.wall(p, p + axis*.038, y-.04, y+1.14, "958e81", detail=True)
                        if width < 10 or rng.random() < .28:
                            world.wall(pos + normal * .065, pos + normal * .065 + axis * .08, y, y + 1.14, accent, detail=True)
                if width > 6 and rng.random() < .35:
                    at = a + axis * .48 + normal * .13
                    world.wall(at, at + axis * .14, .14, height, "73716b", detail=True)
                    for y in range(2, int(height), 3):
                        world.wall(at - axis * .04 + normal * .02, at + axis * .18 + normal * .02, y, y + .13, "5c5b50", detail=True)


def column(world, point, radius, y0, y1, color, solid=False):
    for axis in (1, 1j, -1, -1j):
        a = point + radius * axis * (-1 + 1j)
        b = point + radius * axis * (1 + 1j)
        world.wall(a, b, y0, y1, color, solid=solid, detail=True)


def canopy(world, rng, p, bottom, crown, radius, color):
    lower, upper = [], []
    for i in range(7):
        angle = i * math.tau / 7
        edge = complex(math.cos(angle), math.sin(angle)) * radius * rng.uniform(.83, 1.14)
        lower.append(vertex(p + edge, bottom + (crown - bottom) * rng.uniform(.13, .41)))
        upper.append(vertex(p + edge * .85, bottom + (crown - bottom) * rng.uniform(.58, .87)))
    for i in range(7):
        a, b = lower[i-1], lower[i]
        c, d = upper[i], upper[i-1]
        world.face([vertex(p, bottom), a, b], tint(color, .73), detail=True)
        world.face([a, d, c, b], tint(color, rng.uniform(.84, 1)), detail=True)
        world.face([d, vertex(p + radius * .21j, crown), c], tint(color, rng.uniform(1, 1.13)), detail=True)
        if radius > 2:
            edge = complex(b[0], b[2]) - p
            leaf = vertex(p + edge * (1.27 + .31j), b[1] - radius*.08)
            world.face([a, d, leaf], tint(color, .86), detail=True)


def tree(world, rng, p, height, palm=False, solid=True):
    name = "Palm" if palm else rng.choice(("Camphor", "Banyan"))
    world.groves[name][int(p.real // 192), int(p.imag // 192)].append([*plane(p), height / 6, rng.uniform(0, 6.28)])
    if solid:
        corners = [p + height * .022 * c for c in (1+1j,1-1j,-1-1j,-1+1j)]
        for j in range(4):
            a, b = corners[j - 1], corners[j]
            world.trunks.extend([vertex(a, 0), vertex(a, 3), vertex(b, 3), vertex(a, 0), vertex(b, 3), vertex(b, 0)])


def tree_model(world, rng, name):
    world.prototype = name
    p, height, palm = 0j, 6, name == "Palm"
    trunk = height * (.82 if palm else .54)
    column(world, p, .022 * height, 0, trunk, "796450")
    if palm:
        for i in range(8):
            angle = math.tau * i / 8
            axis = complex(math.cos(angle), math.sin(angle))
            bend = p + axis * height * .11
            tip = vertex(p + axis * height * .25, trunk - height * (.083 if i % 2 else .17))
            l = vertex(bend + axis * .3j, height * .92)
            r = vertex(bend - axis * .3j, height * .92)
            world.face([vertex(p, trunk), l, r], "648347", detail=True)
            world.face([tip, r, l], "477047", detail=True)
        return
    color = "385834" if name == "Banyan" else "496b36"
    canopy(world, rng, p, height * .43, height, height * .35, color)
    for sign in (-1, 1):
        center = p + height * sign * (.19 + .09j)
        world.face([vertex(p - .087, 1.78), vertex(p + .10, 2.39), vertex(center, 3.85)], "695746")
        canopy(world, rng, center, height * .46, height * (.83 if sign == -1 else .92),
               height * .255, tint(color, 1.07 + sign*.1))


def rail(world, a, b, kind):
    d = unit(b - a)
    if kind == "rail":
        world.wall(a, b, 0, .19, "98968a", solid=True)
        for y in (.55, .99):
            world.wall(a, b, y, y + .082, "bdbeb7", detail=True)
        for i in range(math.ceil(abs(b-a)/2)):
            p = a + d * i * 2
            world.wall(p, p + .1 * d, .14, 1.07, "a0a69d", detail=True)
        return
    if kind == "circle":
        for i in range(2):
            mid = a + (i + .5) * (b - a) / 2
            left = mid - (b - a) / 4
            right = mid + (b - a) / 4
            world.wall(left, right, 0, .22, "8d8274", solid=True)
            world.wall(left, mid - .43 * d, .22, 1.09, "aa9080", solid=True, detail=True)
            world.wall(mid + .43 * d, right, .22, 1.09, "aa9080", solid=True, detail=True)
            for j in range(12):
                points = []
                for k in (j, j+1):
                    t = math.tau * k / 12
                    x, y = math.cos(t), math.sin(t)
                    radius = .43 / max(abs(x), abs(y))
                    points.append([vertex(mid + d * (x * r), .655 + y * r) for r in (radius, .41, .34)])
                edge, next_edge = points
                world.face([edge[0], next_edge[0], next_edge[1], edge[1]], "aa9080", detail=True)
                world.face([edge[1], next_edge[1], next_edge[2], edge[2]], "d5cdb1", detail=True)
            column(world, right, .11, 0, 1.27, "8c8172", solid=True)
    else:
        world.wall(a, b, 0, .94, "ad674d", solid=True)
        world.wall(a, b, .06, .24, "b7ac9a", detail=True)
        for i in range(10):
            p = a + (b - a) * i / 10
            world.wall(p, p + .063 * d, .94, 1.89, "437462", detail=True)
        world.wall(a, b, 1.84, 1.94, "5d8570", detail=True)
    world.slab(a, b, .31, 1.1 if kind == "circle" else .97, "c4c2b6", detail=True)


def play_park(world, camera):
    frame = Frame(world, camera, complex(math.sin(math.radians(161)), -math.cos(math.radians(161))))

    def tube(path, radius, color, sides=6, solid=False):
        rings = []
        for i, center in enumerate(path):
            along = np.subtract(path[min(i + 1, len(path) - 1)], path[max(i - 1, 0)])
            along = along / np.linalg.norm(along)
            right = np.cross(along, (0, 1, 0) if abs(along[2]) > .95 else (0, 0, 1))
            right /= np.linalg.norm(right)
            up = np.cross(along, right)
            rings.append([center + radius * (right * math.cos(t) + up * math.sin(t))
                          for t in np.linspace(0, math.tau, sides, endpoint=False)])
        for a, b in zip(rings, rings[1:]):
            for j in range(sides):
                frame.face([a[j-1], a[j], b[j], b[j-1]], color, detail=True, solid=solid)
        return rings[-1]

    def fence(a, b, level, height, color):
        p, q = frame.point(*a), frame.point(*b)
        step = unit(q-p)
        for low in (level + .08, level + height):
            world.wall(p, q, low, low + .073, color, detail=True)
        for j in range(math.ceil(abs(q-p) / .58)):
            start = p + step * .58 * j
            world.wall(start, start + step * .045, level, level + height, color, detail=True)

    frame.box(0, 25.4, 25, 14, .01, .035, "78776f", detail=True)
    frame.box(-11.8, 23, 4.6, 9, .015, .044, "60838c", detail=True)
    frame.box(0, 32, 36, 4.6, 0, 3.65, "d0c4a8", True)
    fence((-18, 29.65), (18, 29.65), 3.65, 1.14, "9cabaa")
    for x in (-17.2, 17.2):
        frame.box(x, 22.5, .36, 14.5, 0, 1.07, "c7bea9", True)
        fence((x, 15.2), (x, 29.7), 1.07, .94, "b0b9af")
    for s in range(16):
        y = (s + 1) * .225
        frame.box(-9.7, 23.36 + s*.41, 1.75, .415, 0, y, "68665c", True, True)
    for x in (-10.58, -8.82):
        for y in (.55, 1.01):
            tube([(x, 23.15, y), (x, 29.91, y + 3.61)], .048, "4d4840")
        for i in range(9):
            frame.box(x, 23.25 + i*.8, .062, .062, i*.44, i*.44+1.18, "373934", detail=True)
    for side, x, height, shade in [(-1, -2.9, 6.83, "ba4330"), (1, 2.75, 5.09, "d2a345")]:
        frame.box(x, 26, 2.66, 3.1, height-1.33, height-1.07, "62514b", True)
        for z in (24, 27.3):
            for sign in (-1, 1):
                tube([(x + sign*2.43, z, 0), (x + sign*.19, z, height)], .097, shade, solid=True)
            tube([(x-1.72, z, height*.33), (x+1.72, z, height*.33)], .064, shade)
            tube([(x-.19, z, height), (x+.19, z, height)], .108, shade)
        for sign in (-1, 1):
            for fraction in (.22, .53, .83):
                xx = x + sign * (2.43 - 2.24 * fraction)
                tube([(xx, 24, fraction*height), (xx, 27.3, fraction*height)], .079, shade)
            tube([(x + sign*.19, 24, height), (x + sign*.19, 27.3, height)], .104, shade)
        chute = []
        for i in range(12):
            t = i / 11
            y = .78 + (height - 2.05) * (1 - t*t*(3 - 2*t))
            drift = side * (1.52*t + .39*math.sin(t * math.tau))
            chute.append((x + drift, 24.35 - t * 6.8, y))
        lip = tube(chute, .57, "b8ae97", 12, solid=True)
        for i in (1, 3, 5, 7, 9, 10):
            shift = np.subtract(chute[i+1], chute[i-1])
            tube([chute[i] - .04*shift, chute[i] + .04*shift], .595, "716859", 12)
        rim = [chute[-1] + .83 * (v - chute[-1]) for v in lip]
        inside = [v + (0, .68, .09) for v in rim]
        for i in range(len(lip)):
            frame.face([lip[i-1], lip[i], rim[i], rim[i-1]], "d6cdb9", detail=True)
            frame.face([rim[i-1], rim[i], inside[i], inside[i-1]], "685d4b", detail=True)
        for i in range(1, len(lip)-1):
            frame.face([inside[0], inside[i], inside[i+1]], "342d25", detail=True)
    steps = []
    for i in range(16):
        t = i/15
        steps.append((-2.9 + 5.65*t, 26, 5.5 - 1.74*t - .68*math.sin(t*math.pi)))
    for i,(x,z,y) in enumerate(steps):
        frame.box(x, z, .365, 1.07, y-.1, y, "856951", detail=True)
        if i%2==0:
            for s in (-1,1):
                frame.box(x,z + s*.52,.052,.064,y,y+1.04,"805c3a",detail=True)
    for s in (-1,1):
        for h in (.46, 1.03):
            tube([(x, z + s*.52, y+h) for x,z,y in steps], .042, "845f37")
    for x in (-14, 7.3):
        frame.box(x, 15.15, .13, .13, 0, 5.1, "3a403e", True)
        frame.box(x, 15.15, .55, .55, 4.85, 5.05, "d9ccab")
        frame.box(x, 15.15, .74, .7, 5.05, 5.21, "3b4648")
    sign = frame.turn(1.65, 2.35)
    sign.box(-10.5, 13.1, 6.32, .15, .17, .37, "327165", True)
    for x in (-13.5,-7.45):
        sign.box(x,13.1,.14,.15,.25,1.25,"427d65",True)
    tube([(-11.85,15.45,1.25),(-9.95,15.45,1.49),(-8.35,15.45,2.2),(-6.55,15.45,2.1),(-5.8,15.45,1.25)],
         .062, "3f884e")
    banner(world, sign.point(-13.58,13.04), sign.point(-7.4,13.04), .34, 1.1, (256,96,576,160))
    banner(world, sign.point(-10.15,13.04), sign.point(-7.75,13.04), 2.12, .6, (576,96,832,160))
    frame.box(-3.8, 8.6, 12.7, 1.24, 0, .17, "959981", True)
    frame.box(-3.8, 8.6, 12.59, 1.13, .17, .21, "788655")
    for i in range(11):
        frame.tree(-9.41+i*1.1, 8.5 + .18 * math.sin(i), .4, .63+.12*math.cos(i))
    for x,z,r,h in [(-16,18,3.2,8.4),(-14,25,3.6,8.1),(-18,25,3.9,6.6),(-13,31,3.1,9.2)]:
        frame.tree(x,z,r,h)
    frame.box(13, 11.5, 11, 4.8, 0, .64, "989469", True)
    fence((7.5,9.16), (18.4,9.16), .64,.85,"b1b6aa")
    for x,z,r,h in [(-16,15,2.7,6.3),(-12,32,2.1,5.9),(-14,36,3.3,9.4),(5.8,14.1,1.27,4.4),(16,29,1.9,4.1)]:
        frame.tree(x,z,r,h)
    return Polygon([plane(frame.point(x,z)) for x,z in ((-19,4.3),(19,4.3),(19,37),(-19,37))])


def roadsides(world, roads, blocks, pavement, exclusions, sections, bays, nodes, utility_poles):
    circle = view(world, nodes, 39, 59)
    for x in (-8, -4, 0, 4):
        rail(world, circle.point(x, 5.12), circle.point(x+4, 5.12), "circle")
        plant(circle, "Canopy", x+1.46, 9.75, 1.12)
        plant(circle, "Brush", x+1.64, 6.06, 1.37)
    exclusions.append(bounds(circle, -8, 8, 4.82, 6))
    for n, heading, width in ((91, 126, 4.83), (103, 130, 4.9)):
        side = view(world, nodes, n, heading).turn(0, 0, 1+.047j)
        for j in range(0, 37, 4):
            a = side.point(-width, j)
            b = side.point(-width, j+4)
            rail(world, a, b, "rail")
            plant(side, "Brush", -width-1.71, j+.8, 1.28)
            plant(side, "Weeds", -width-.62, j+.96, 1.09)
            plant(side, "Weeds", -width-.73, j+2.96, 1.21)
        exclusions.append(bounds(side, -width-.64, -width+.61, 0, 40))
    corridors = []
    for bay in bays:
        if "identity" in bay or "elevation" in bay:
            marker = bay["identity"] if "identity" in bay else bay["elevation"]
            if marker[0] == 0:
                camera = bay["center"] + bay["normal"] * (bay["clearance"] + 2)
            else:
                camera = nodes[marker[0]][1]
            half = .5j * bay["normal"] * bay["width"]
            corridors.append(Polygon([plane(camera), plane(bay["center"] - half), plane(bay["center"] + half)]).buffer(.45))
    built = geo.STRtree([p for _, p, _ in blocks] + exclusions + corridors)
    geo.prepare(pavement)
    clear = pavement.buffer(.27, quad_segs=1)
    geo.prepare(clear)

    def empty(site, distance):
        return not clear.intersects(site) and not len(built.query(site, predicate="dwithin", distance=distance))

    roadside_offsets = {129: 642, 130: 836, 103: 14360, 234: 14525, 246: 14993, 258: 18921, 260: 20081}
    rng = planting_stream(0)
    for i, line, row, at in sections:
        if at is None:
            continue
        road = roads[i]
        radius = road.width / 2
        station = int(row["node"])
        if station in roadside_offsets:
            rng = planting_stream(roadside_offsets[station])
        for side, style in [(-1, row["left"]), (1, row["right"])]:
            if style == "-":
                continue
            border = line.offset_curve((radius + 1.06) * side, quad_segs=2)
            if border.is_empty:
                continue
            for j in range(1, int(border.length - 3), 4):
                a, b = [complex(*border.interpolate(d).coords[0]) for d in (j-1, j+3)]
                if abs(b - a) < 2.9:
                    continue
                strip = LineString([plane(a), plane(b)])
                if not empty(strip, .87):
                    continue
                normal = unit(b - a) * side * 1j
                if style == "mural":
                    edge = normal * .84
                    front_a, front_b = a + edge, b + edge
                    world.wall(front_a, front_b, 0, 1.88, "bfba9a", solid=True)
                    world.slab(front_a, front_b, .36, 1.89, "c8c3ac", detail=True)
                    world.wall(front_a, front_b, 2.52, 2.61, "848b8b", detail=True)
                    for t in (0, .25, .5, .75):
                        point = front_a + (front_b - front_a) * t
                        world.wall(point, point + (front_b - front_a) * .02, 1.88, 2.61, "898f90", detail=True)
                    peak = (front_a + front_b) / 2 - normal * .04
                    world.face([vertex(front_a - normal * .04, .06), vertex(peak, rng.uniform(.56, 1.69)),
                                vertex(front_b - normal * .04, .06)], "45868c", detail=True)
                elif style in ("brick", "rail"):
                    rail(world, a, b, style)
                elif station in (38,39,40,150):
                    rail(world, a, b, "circle")
                if style in ("grove", "palms") or style == "brick" and j % 12 == 1:
                    p = (a + b) * .5 + normal * rng.uniform(1.25, 2.25)
                    if empty(Point(*plane(p)).buffer(1.17), .52):
                        tree(world, rng, p, rng.uniform(4.6, 8.8), palm=style == "palms")
                        if style in ("grove", "palms"):
                            shrub = p + normal * rng.uniform(2.4, 4.7)
                            if empty(Point(*plane(shrub)).buffer(.8), .32):
                                tree(world, rng, shrub, rng.uniform(2.7, 4.6), solid=False)
        if station == 33:
            axis = unit(1 + 1.27j)
            anchor = nodes[33][1] + axis * (1.6 + 3.1j)
            world.wall(anchor, anchor + axis*29, 4.55, 4.59, "494543", detail=True)
            for j in range(11):
                center = anchor + axis * (j*2.8)
                for k in range(6):
                    a = center + .18 * complex(math.sin(k*math.pi/3), math.cos(k*math.pi/3))
                    b = center + .18 * complex(math.sin((k+1)*math.pi/3), math.cos((k+1)*math.pi/3))
                    world.face([vertex(a,4.27), vertex(b,4.27), vertex(center,4.55)], "d4472f", detail=True)
                    world.face([vertex(a,4.27), vertex(center,4.02), vertex(b,4.27)], "a82719", detail=True)
                world.wall(center - axis*.05, center + axis*.05, 3.89, 4.07, "d7a236", detail=True)
        if station == 245:
            axis = unit(1.02 + 1j)
            counter = nodes[245][1] + axis * (7.4 + 3.43j)
            post = counter + axis * .82
            column(world, post, .039, 0, 2.96, "65717b")
            for k in range(10):
                a, b = [post + complex(math.cos(j*math.tau/10), math.sin(j*math.tau/10)) * 1.16 for j in (k,k+1)]
                world.face([vertex(a,2.56), vertex(b,2.56), vertex(post,2.97)], "4151a8" if k % 2 else "415cb5", detail=True)
                world.wall(a, b, 2.45, 2.56, "24458d", detail=True)
            a, b = counter - axis * .78, counter + axis * .78
            world.slab(a, b, .67, .95, "d4c3a7", detail=True)
            world.wall(a - .33j * axis, b - .33j * axis, .1, .95, "a78751", detail=True)
            for j in range(5):
                low = a + axis * (.1 + j * .28)
                world.slab(low, low + axis * .22, .53, 1.02, "6c5941", detail=True)
        if station == 3:
            lane = unit(29.27 + 46.49j)
            center = nodes[3][1]
            for j in range(7):
                pos = center + lane * (5.85 + (j - 3) * .84j)
                world.slab(pos - lane, pos + lane, .42, .021, WHITE, kind="paint")
            origin = center + lane * 13
            side = lane * 1j
            mast = origin - side * 3.6
            if empty(Point(*plane(mast)), .35):
                column(world, mast, .1, 0, 6.4, "72726e", solid=True)
                world.wall(mast, origin + side, 6.2, 6.3, "51565a", detail=True)
                world.wall(origin - side * .8, origin + side * .8, 5.66, 6.24, "273739", detail=True)
                for j, tint_color in enumerate(["7e3229", "ad8744", "62ed97"]):
                    p = origin + side * ((j-1)*.49) - lane * .04
                    world.wall(p - side * .15, p + side * .15, 5.81, 6.08, tint_color, detail=True)
        if row["light"] != "signal":
            continue
        for advance in (13, 17, 9, 22):
            d = at + advance
            if d > line.length:
                continue
            a, b = [complex(*line.interpolate(t).coords[0]) for t in (d-1, d)]
            tangent = unit(b - a)
            pole = b + tangent * 1j * (radius + .57)
            if not empty(Point(*plane(pole)), .5):
                continue
            column(world, pole, .119, 0, 6.4, "5f6863", solid=True)
            world.wall(pole, b - tangent * .3j, 6.01, 6.14, "63716a", detail=True)
            head = b + tangent * min(1.7, radius * .3) * 1j
            world.wall(head - tangent * .8j, head + tangent * .8j, 5.33, 5.93, "233633", detail=True)
            for k, color in enumerate(("692e28", "91733a", "6fef9a")):
                hub = head + tangent * ((k - 1) * .49j - .026)
                points = [vertex(hub + tangent * .194j * math.cos(q * math.pi/4), 5.63+.194*math.sin(q*math.pi/4)) for q in range(8)]
                for t in range(1, 7):
                    world.face([points[0], points[t], points[t+1]], color, detail=True)
                world.wall(hub - tangent * .21j, hub + tangent * .21j, 5.86, 6.10, "34433d", detail=True)
            break

    rng = planting_stream(21094)
    carriageways = [r.line for r in roads if r.tags["highway"] == "primary"]
    for line in carriageways:
        others = geo.STRtree([other for other in carriageways if other is not line])
        for distance in range(3, int(line.length-2), 4):
            a, b = [complex(*line.interpolate(t).coords[0]) for t in (distance-2,distance+2)]
            tangent = unit(b-a)
            pos = (a + b) / 2
            p = Point(*plane(pos))
            other = others.geometries[others.nearest(p)]
            delta = complex(*geo.shortest_line(p, other).coords[-1]) - pos
            if (delta / tangent).imag > -8.9 or abs(delta) > 15 or delta.imag > 0:
                continue
            middle = pos + delta * .5
            left, right = middle - tangent * 2, middle + tangent * 2
            if not empty(LineString([plane(left), plane(right)]), .6):
                continue
            width = min(1.25, abs(delta) - 8.8)
            world.slab(left, right, width, .28, "5a6445", detail=True)
            for edge in (1, -1):
                rim = tangent * width * edge * .5j
                world.wall(left + rim, right + rim, 0, .28, "938b75", solid=True, detail=True)
                world.wall(left + rim*.85, right + rim*.85, .28, .79, "507638", detail=True)
            world.slab(left, right, .88 * width, .79, rng.choice(["759448","87a14f","637d36"]), detail=True)
            median_details(world, middle, tangent, width, distance)
            if abs(middle - (-633.2-81.1j)) < 45:
                hedge = Frame(world, middle, tangent)
                for j in range(5):
                    plant(hedge, "Hedge", 0, j*.78-1.56, .86 + .08*math.sin(j+distance))
            if distance % 16 == 3:
                tree(world, rng, middle, rng.uniform(4.1, 6.3))

    supports = geo.STRtree(utility_poles)
    for r in roads:
        if r.width < 5:
            continue
        if r.tags["osm_id"] == 258071770:
            continue
        if r.name.endswith("橋"):
            for side in (-1, 1):
                beam = r.line.offset_curve((r.width / 2 + .36) * side, quad_segs=1)
                tone = "c5412e" if r.name.startswith("大智") else "8dada7"
                for interval in geo.get_parts(beam.difference(pavement)):
                    posts = [complex(*v) for v in interval.coords]
                    for a, b in zip(posts, posts[1:]):
                        if r.name == "桂林一號橋":
                            bridge = Frame(world, a, (b-a)*-1j)
                            width = abs(b-a)
                            for y in (.32, .91):
                                bridge.box(width/2, 0, width, .26, y, y+.19, "665f55", True)
                            for j in range(6):
                                bridge.box(j*width/5, 0, .31, .32, 0, 1.15, "777167", True)
                            continue
                        if (r.name == "桂林橋" and side < 0 or r.name == "仁美大橋" and side > 0) and abs(b-a) > 1.9:
                            blue_rail(world, a, b)
                            continue
                        world.wall(a, b, 0, .42, "bab4a1", solid=True)
                        world.slab(a, b, .4, .42, "f0e2cc")
                        world.wall(a, b, .94, 1.1, tone, solid=True)
                        world.slab(a, b, .19, 1.1, tone)
                        for i in range(math.ceil(abs(b - a) / 2)):
                            p = a + unit(b - a) * (i * 2)
                            world.wall(p, p + unit(b - a) * .2, .42, .94, tone)
            continue
        previous = None
        primary = r.tags["highway"] == "primary"
        interval = 34 if primary else 29 if r.name in FRONTS else 41
        for j, distance in enumerate(range(10, int(r.line.length), interval)):
            a, b = [complex(*r.line.interpolate(distance + i).coords[0]) for i in (-2, 0)]
            tangent = unit(b - a)
            normal = tangent * 1j
            pole = b + normal * (r.width / 2 + .62)
            site = Point(*plane(pole))
            if not empty(site, .38) or len(supports.query(site, predicate="dwithin", distance=4.7)):
                previous = None
                continue
            column(world, pole, .105, 0, 8.37, "858782", solid=True)
            for y in (.18, .62, 1.06):
                column(world, pole, .116, y, y + .23, "efb23f")
            world.wall(pole, pole - 1.57 * normal, 7.24, 7.35, "677275", detail=True)
            world.slab(pole - 1.27 * normal, pole - 2.18 * normal, .42, 7.23, "efeada", detail=True)
            if not primary:
                world.wall(pole - normal * .83, pole + normal * .68, 8.08, 8.2, "645e51", detail=True)
                if previous is not None:
                    for k, y in [(-.71, 8.25), (-.06, 8.25), (.55, 8.25), (-.1, 6.65)]:
                        point = previous + k * normal
                        mid = (previous + pole) * .5 + k * normal
                        for v in (point, pole + k * normal):
                            world.face([vertex(v, y), vertex(mid, y-.47), vertex(mid, y-.435),
                                        vertex(v,y+.035)], "383c3e", detail=True)
                previous = pole
            if r.name in FRONTS and j % 3 == 0:
                sign = FRONTS.index(r.name)
                x, y = sign % 5 * 202, 160 + sign // 5 * 48
                left = pole - normal * 1.2
                right = pole + normal * 1.2
                banner(world, left - .13 * tangent, right - .13 * tangent, 5.15, .66, (x, y, x + 202, y + 48))
                banner(world, right + .13 * tangent, left + .13 * tangent, 5.15, .66, (x, y, x + 202, y + 48))


def xiaping_channel(world, roads):
    line = next(r.line for r in roads if r.tags["osm_id"] == 371627231)
    reach = substring(line, 4, 306)
    bank = reach.offset_curve(4.86, join_style="mitre")
    margin = reach.offset_curve(15.8, join_style="mitre")
    channel = Polygon([*bank.coords, *margin.coords[::-1]])
    rng = random.Random(89)
    world.flat(channel, .035, "536256", "grain", 9.6)
    for k in range(0, int(bank.length), 3):
        a, b = [complex(*bank.interpolate(n).coords[0]) for n in (k, k+3)]
        span = abs(b-a)
        near = Frame(world, a, unit(b-a)*1j)
        frame = near.turn(-span/2, 0)
        low, high = -span / 2, span / 2
        if k < 173:
            frame.wall(low, high, 0, .05, .16, "6c6156", True)
            frame.box(0, 0, span, .069, .86, .953, "858075", True, True)
            for j in range(10):
                x = low + span * j / 10
                frame.wall(x, x+.034, -.017, .14, .91, "999987", detail=True)
        else:
            frame.box(0, 0, span-.28, .36, .02, .52, "78746a", True)
            for y in (.69, 1.04):
                frame.box(0, 0, span, .074, y, y+.074, "eee2b7", True, True)
            frame.box(0, 0, .095, .106, .48, 1.09, "d9ac61", detail=True)
        frame.box(low, 0, .074, .074, .08, .97, "8a8678", True)
        frame.face([(low-.26, 6.7, .05), (high+.26, 6.7, .05), (high+.32, 8.3, 2.12),
                    (low-.32, 8.3, 2.12)], "857a64")
        frame.box(0, 9, span+.15, 1.46, .05, 2.15, "657044", detail=True)
        frame.face([(low-.17, 6, .043), (high+.17, 6, .043), (high+.17, 6.97, .044),
                    (low-.17, 6.97, .044)], "998e73", True)
        for _ in range(5):
            x = rng.uniform(low, high)
            z = rng.choice((rng.uniform(.16, 1.2), rng.uniform(4.0, 6.24)))
            r = rng.uniform(.08, .27)
            tip = (x, z, r*.64+.05)
            tone = rng.choice(["867964","a59a83","746f61"])
            frame.face([(x-r, z, .04), (x+r, z, .04), tip], tone, True)
            frame.face([(x, z-r, .04), (x+r, z, .04), tip], tone, True)
        plant(frame, "Brush", rng.uniform(-1, 1), 8.82, rng.uniform(1.64, 2.55))
        if k % 9 == 0 and not 112 <= k <= 133:
            plant(frame, "Canopy", 0, 10.47, rng.uniform(1.03, 1.49))
        if k == 123:
            frame.box(0, 7.66, .81, .45, .27, 1.56, "36372f", detail=True)
            frame.face([(-.36, 7.41, 1.12), (.36, 7.41, 1.12),
                        (.36, 6.34, .08), (-.36, 6.34, .08)], "a4ad9d", True)
            for i in range(5):
                frame.box(0, 6.11 - i*.47, .96, .414, .04, .17, "928a73", detail=True)
        else:
            for _ in range(3):
                x = rng.uniform(low, high)
                frame.face([(x, 8.25, 2.24), (x+.26, 8.19, 2.16),
                            (x+.03, 7.09, rng.uniform(.36, 1.1))], "435935", True)
    return channel


def dali_parking(world, nodes):
    west = view(world, nodes, 16, 265)
    yard = plot(west, -25.5, 6.7, 5.2, 26.2, "a9a89d")
    west.box(-9.4, 5.48, 32.2, .23, 0, 1.59, "928e7f", True)
    west.box(-9.4, 5.48, 32.3, .28, 1.59, 1.68, "b3ad9d")
    parking_canopy(west.turn(-25.21, 5.9), 31.6, 6, 5.54, 2.72)
    for i in range(13):
        x = -25 + 2.6 * i
        for z in (6.3, 17.4):
            world.slab(west.point(x, z), west.point(x, z + 4.91), .081, .028, "f2ebd5")
        plant(west, "Hedge", x, 23, 1.46)
        if i % 3 == 1:
            plant(west, "Camphor", x, 25, 1.66)
    for x, z, color in ((-18.5, 8.82, "76787a"), (-8.1, 8.76, "dedfdf"), (-2.9, 8.94, "434544"),
                        (2.3, 8.73, "202121"), (4.85, 19.9, "dbd8ce")):
        hatchback(west.turn(x, z), color)
    east = view(world, nodes, 16, 85)
    drive = plot(east, -9, 8.9, 4.95, 19.4, "aaa89b")
    parking_canopy(east.turn(-8.68, 8.12), 8.85, 2, 5.66, 2.94)
    for x, tint_car in ((-6.55, "e0dfd9"), (-2.11, "4771a3")):
        hatchback(east.turn(x, 9.48, -1), tint_car, True)
    east.box(3.66, 10.37, 6.18, 5.62, 0, 3.46, "d5ac98", True)
    east.box(3.66, 10.37, 6.54, 6.02, 3.46, 4.12, "ddb69e")
    for x in (.86, 3.66, 6.46):
        east.box(x, 7.83, .086, .083, 4.12, 4.78, "564b40")
    east.box(3.66, 10.37, 6.44, 6.07, 4.74, 4.88, "9a5744")
    east.face([(.35, 7.36, 4.83), (6.97, 7.36, 4.83), (6.97, 6.74, 4.51), (.35, 6.74, 4.51)], "c2c1af")
    glazing(east, 4.1, 5.59, 7.53, 1.15, 3.25, 3, "515453", "ddd7c6")
    for i in range(11):
        x = 4.11 + .147 * i
        east.wall(x, x + .033, 7.45, 1.13, 3.26, "d4d0c0")
    plant(east, "Brush", 2.84, 6.55, 1.18)
    return [yard, drive]


def zhongshan_sheds(world, nodes):
    yard = view(world, nodes, 104, 40)
    gravel = bounds(yard, -8, 35, 6.9, 38.3)
    world.flat(gravel, .021, "a49c88", "grain", 3.1)
    for x, z, height in ((1.72, 29.58, 3.61), (19.61, 28.49, 3.56)):
        shed = yard.turn(x, z, 1 + .054j)
        parking_canopy(shed, 14.79, 3, 8.84, height)
        for i in range(4):
            plant(shed, "Brush", 2 + 3.5 * i, 8.46, 1.23)
            plant(shed, "Camphor", .44 + 4.12 * i, 9.49, 1.09 + .32 * math.cos(i + x))
    yard.wall(21.98, 28.72, 30.16, 1.27, 2.9, "495c75")
    hatchback(yard.turn(8.93, 32.32), "353934")
    hatchback(yard.turn(1.63, 25.81), "315881", True, True)
    hatchback(yard.turn(-5.47, 21.76, .46 + 1j), "77786a", True)
    for x, z in ((-6, 15), (-4.5, 16), (-7, 28), (3.7, 26), (25, 19), (24, 19.7), (32, 26)):
        plant(yard, "Weeds", x, z, 1.05)
    return gravel


def linan_fork(world, nodes):
    shop = view(world, nodes, 68, 195).turn(-.86, 22.31)
    shop.box(0, 2.77, 4.92, 5.54, 0, 3.04, "845f47", True)
    pitched_sheets(shop.turn(2.46, 0, -1j), 5.54, 4.92, 3.04, 1.03, "765344", "593e34")
    shop.box(0, -.52, 4.52, 1.1, 0, .18, "a39a89")
    shop.wall(-2.32, 2.32, -.04, .18, 2.64, "3e332b")
    for x in (-2.34, -.81, .81, 2.34):
        shop.box(x, -.09, .11, .18, .18, 2.83, "735140")
    glazing(shop, -2.22, -.91, -.12, .94, 2.22, 3, "454741", "967560")
    glazing(shop, .96, 2.21, -.12, .8, 2.12, 2, "514e41", "765643")
    for z, width in ((1.69, 1.51), (4.18, 1.25)):
        glazing(shop.turn(2.46, z, -1j), -width/2, width/2, -.04, 1.16, 2.21, 3, "574f45", "a58b71")
    for start, drop, color in ((-2.46, .22, "3a69a3"), (-.82, .13, "406eb1"), (.82, .29, "315c96")):
        edge = [(start + 1.64*i/8, -1.31, 2.47 - drop * math.sin(math.pi*i/8)) for i in range(9)]
        for a, b in zip(edge, edge[1:]):
            shop.face([(a[0], -.05, 2.88), a, b, (b[0], -.05, 2.88)], color)
            shop.face([a, b, (b[0], -1.33, b[2]-.17), (a[0], -1.33, a[2]-.17)], "2a5281")
    for x, z, size in ((-1.74, -1.37, .53), (-1.18, -1.32, .38), (1.71, -1.42, .61)):
        planter(shop, x, z, size)
        shop.tree(x, z, size*.86, size*3.41)
    corners = [(-2.47, 5.56), (-2.47, -1.67), (-.36, -7.52), (2.47, -1.67), (2.47, 5.56)]
    apron = Polygon([plane(shop.point(x, z)) for x, z in corners])
    world.flat(apron, .015, "a29b8f")
    return apron


def xinhe_workshop(world):
    shed = Frame(world, -601.81+469.97j, 1-.113j)
    width, depth = 10.14, 4.54
    shed.box(width/2, depth/2, width, depth, 0, 3.71, "9fa8a7", True)
    pitched_sheets(shed, width, depth, 3.71, .55, "a8aeaf", "788588")
    for face, span in ((shed, width), (shed.turn(0, depth, 1j), depth), (shed.turn(width, 0, -1j), depth)):
        for j in range(math.ceil(span/.17)):
            x = j*.17
            face.wall(x, x+.037, -.029, .04, 3.67, "778387", detail=True)
    shutters = [(.17, 2.83, 2.89, "b1b7b5"), (4.15, 7.03, 3.08, "c4c6c2"), (7.29, 9.98, 3.08, "b9bdbb")]
    for left, right, high, steel in shutters:
        shed.wall(left, right, -.065, .05, high, "4f5b5e")
        shed.wall(left+.08, right-.08, -.083, .09, high-.08, steel)
        for j in range(1, math.ceil((high-.08)/.112)):
            y = j*.112
            shed.wall(left+.08, right-.08, -.101, y, y+.023, "848d90", detail=True)
        shed.box((left+right)/2, -.12, right-left+.1, .24, high, high+.22, "8e999d")
    shed.wall(3.02, 3.96, -.059, .08, 2.25, "47555a")
    shed.wall(3.09, 3.89, -.082, .1, 2.18, "849093")
    shed.box(3.74, -.139, .074, .1, .89, 1.16, "d3d6cf")
    for x, z, size in ((.25, -.61, .8), (.84, -.64, .31), (2.38, -.52, .41), (2.83, -.74, .49), (4.12, -.69, .66)):
        planter(shed, x, z, size)
        if size > .6:
            shed.tree(x, z, size*.84, size*3.52)
    corner_mirror(shed, 9.96, -.69)
    for y in (.02, .24):
        turned(shed, 9.36, -.76, [(y, .32, "30302e"), (y+.21, .33, "242626"),
                                   (y+.22, .19, "1c1f1e"), (y, .19, "232524")], 12)
    return plot(shed, -.25, 10.47, -4.32, 4.74, "a9a8a2")


def dinglin_court(world, nodes):
    court = view(world, nodes, 9, 263)
    lawn = plot(court, -16.6, 23.4, 11, 46, "879954")
    world.flat(bounds(court, -15.4, 15.4, 24.3, 41.7), .028, "b9725d")
    world.flat(bounds(court, -12, 12, 27.5, 38.5), .036, "6d9781")
    for z in (27.5, 28.9, 37.1, 38.5):
        world.slab(court.point(-12, z), court.point(12, z), .082, .045, "eae7ca")
    for x in (-12, -6.4, 6.4, 12):
        world.slab(court.point(x, 27.5), court.point(x, 38.5), .08, .046, "eae7ca")
    for z in (26.6, 39.4):
        court.box(0, z, .094, .095, 0, 1.16, "465355")
    for h in (.16, .41, .66, .91, 1.13):
        world.slab(court.point(0, 26.6), court.point(0, 39.4), .042, h, "e9e4d9" if h == 1.13 else "536159")
    for i in range(11):
        x = -15.5 + 3.1 * i
        court.box(x, 42.5, .095, .095, 0, 2.67, "bdbeb2")
    for y in (.27, 1.18, 2.61):
        court.wall(-15.5, 15.5, 42.5, y, y + .062, "c9c8b8")
    return lawn


def landscape(world, stone):
    geo.prepare(stone)
    for variety in ("Brush", "Bamboo", "Hedge"):
        for cell, row in world.groves[variety].items():
            rng = random.Random(f"{variety}:{cell}")
            for x, z, scale, yaw in row[::3]:
                axis = complex(math.cos(yaw), math.sin(yaw))
                center = complex(x, z) + axis * rng.uniform(6.6, 14.7)
                if stone.intersects(Point(*plane(center)).buffer(3.85, quad_segs=2)):
                    continue
                for offset in (-3.2, 0, 3.2):
                    tree(world, rng, center + offset * axis, rng.uniform(4.1, 8.2), solid=False)
    forest = ["4c864d", "689341", "447859", "53834b", "6f963c"]
    for count, offset in ((171, 34020), (196, 35356), (160, 36846), (51, 38130), (442, 38527)):
        rng = planting_stream(offset)
        for _ in range(count):
            p = complex(rng.uniform(-1140, 1140), rng.uniform(-1140, 1140))
            if not stone.intersects(Point(*plane(p)).buffer(1.25, quad_segs=2)):
                tree(world, rng, p, rng.uniform(3.4, 7.8), solid=abs(p) < 1050)
    rng = planting_stream(41984)
    ridge = []
    for i in range(96):
        angle = math.tau * i / 96
        height = rng.uniform(68, 179) * (1 + .4 * math.cos(angle))
        p = complex(math.cos(angle), math.sin(angle))
        setback = 1260 / p.real - 1100 if 87 <= i <= 94 else 0
        ridge.append((p * (1100 + setback), p * (rng.uniform(1280, 1480) + setback), height))
    for (a, peak, h), (b, other, k) in zip(ridge, ridge[1:] + ridge[:1]):
        color = rng.choice(["527a6d", "456957", "57735e"])
        world.face([vertex(a, -.5), vertex(peak, h), vertex(other, k)], color)
        world.face([vertex(a, -.5), vertex(other, k), vertex(b, -.5)], rng.choice(forest))
    rim = [complex(*v) for v in BOUNDARY.exterior.coords]
    stripe = Image.new("RGB", (128, 64), "#323237")
    draw = ImageDraw.Draw(stripe)
    for x in range(-64, 129, 64):
        draw.polygon([(x, 64), (x + 32, 64), (x + 64, 0), (x + 32, 0)], fill="#f3af28")
    draw.rectangle((0, 0, 127, 6), fill="#b6b7ad")
    world.materials["edge"] = webp(stripe)
    for a, b in zip(rim, rim[1:]):
        world.wall(a, b, 0, 1.1, WHITE, kind="edge", uvs=uv_rect((0, 0, round(abs(b - a) / 2.2), 1)), solid=True)


def build(source, output):
    street_data = local_extract(source, "roads")
    building_data = local_extract(source, "buildings")
    origin = street_data["origin"]
    if building_data["origin"] != origin:
        raise ValueError("Roads and buildings must use the same origin")
    world = District()
    roads, paths, spawn, extensions = network(street_data["roads"])
    strips = [r.line.buffer(r.width / 2, quad_segs=2) for r in roads]
    pavement = geo.union_all(strips)
    blocks = lots(list(footprints(source, building_data["buildings"])), roads, pavement)
    nodes = cameras(source, origin)
    add_frontages(nodes, blocks, pavement, paths)
    bays = frontages(blocks, strips, roads, nodes)
    make_art(world)
    world.architecture = True
    draw_frontages(world, source, bays, nodes, blocks)
    draw_shop_signs(world, bays, nodes)
    buildings(world, blocks, bays, roads)
    world.architecture = False
    exclusions = draw_landmarks(world, source, blocks, roads, paths, pavement)
    exclusions.extend(river_sites(world, nodes, roads, paths, pavement, blocks))
    exclusions.append(play_park(world, nodes[257][1]))
    exclusions.extend(draw_neighborhoods(world, source, blocks, roads, paths, pavement, nodes))
    exclusions.extend(dali_parking(world, nodes))
    exclusions.append(zhongshan_sheds(world, nodes))
    exclusions.append(linan_fork(world, nodes))
    exclusions.append(xinhe_workshop(world))
    exclusions.append(dinglin_court(world, nodes))
    sections = survey(roads, nodes)
    frontage_drains(world, roads, strips, sections, blocks, exclusions)
    market_signals(world, nodes)
    exclusions.extend(curb_details(world,nodes))
    exclusions.extend(inner_corridors(world, nodes))
    exclusions.extend(lane_details(world))
    utility_poles = overhead(world, nodes)
    exclusions.extend(utility_poles)
    stone = land(world, pavement, blocks, paths, bays, exclusions, extensions)
    paint_streets(world, roads, strips, sections)
    exclusions.extend(planted_sites(world,nodes))
    exclusions.append(xiaping_channel(world, roads))
    exclusions.extend(verges(world,nodes))
    exclusions.extend(draw_fields(world, roads, paths, pavement, blocks, nodes, exclusions))
    gravel = view(world, nodes, 72, 315)
    world.flat(bounds(gravel, -3.18, 2.91, 5.32, 95.6), .022, "9e917c", "grain", 2.9)
    for z, paint in ((14, "52758e"), (22, "a1a395"), (28, "35393a"), (31, "c1beb2"), (47, "797572"),
                     (58, "b3b4b7"), (72, "d8d7cc"), (75, "434c5d"), (79, "d5d5d0"), (86, "b7b7b5")):
        hatchback(gravel.turn(6.41, z, .23 + 1j), paint, z == 58, z == 14)
    street_margins(world, roads, strips, sections, blocks, bays, exclusions, nodes)
    roadsides(world, roads, blocks, pavement, exclusions, sections, bays, nodes, utility_poles)
    landscape(world, geo.union_all([stone, *exclusions]))
    walkways = geo.STRtree([bay["walkway"] for bay in bays if "arcade" in bay])
    for species in ("Banyan", "Camphor"):
        for group in world.groves[species].values():
            for tree_data in group:
                if tree_data[2] < .78 and len(walkways.query(Point(*tree_data[:2]), predicate="dwithin", distance=2)):
                    tree_data[2] = .78
    for cell, shrubs in list(world.groves["Brush"].items()):
        shrubs[:] = [p for p in shrubs if not len(walkways.query(Point(*p[:2]), predicate="dwithin", distance=.88*p[2]))]
        if not shrubs:
            del world.groves["Brush"][cell]
    draw_yanhe(world, extensions)
    roads.extend(extensions)
    trees = ("Palm", "Banyan", "Camphor")
    for name in world.groves:
        if name not in trees:
            foliage(world, name)
    rng = planting_stream(42664)
    for name in trees:
        tree_model(world, rng, name)
    world.save(output, roads, spawn)


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]))
