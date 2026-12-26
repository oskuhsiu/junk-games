import cmath
import csv
import math
from collections import Counter, defaultdict
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image
from shapely import LineString, Polygon, STRtree

from zhushan_elevations import draw_elevation, measured_view


IDENTITIES = {
    "4d6c43cf-0fbf-49b0-849e-1069337b5293": (1, 138),
    "541277c4-d8cc-4926-96f0-b83d41c9c5a8": (135, 220),
    "25cf7d37-c891-4389-8556-821346acf731": (159, 162),
    "b921983f-e617-4246-8e9d-3f268a5c4dc4": (163, 93),
    "638fbcfa-2824-4f5b-be62-57a750985ca1": (188, 123),
}
COMMERCIAL = {"store", "display", "market", "clothing", "workshop", "food"}
GLASS = ["466572", "4a6567", "4b565c", "566c77", "51736b", "615f59"]
WOOD = ["634138", "82533d", "79533a", "58433c", "56342b"]
METAL = ["adb1b0", "949088", "5c7a81", "9e978a", "717b7f", "667267"]
PROJECTING_SIGNS = {
    (107, 330): "b07868",
    (108, 316): "35725b",
    (127, 316): "176f5a",
    (147, 238): "485e97",
    (148, 238): "34587d",
    (245, 44): "346897",
}

XIAHENG_AWNINGS = {
    "35-53-(-62.17+15.13j)": ("a27e68", .39),
    "35-53-(-58.6+19.95j)": ("92745f", .36),
    "35-53-(-55.02+24.77j)": ("668a8f", .42),
    "35-53-(-51.84+29.88j)": ("447d97", .34),
}


def draw_flank(world, tags, a, b, road, distance, wall):
    width = abs(b - a)
    normal = 1j * (b - a) / width
    rng = Random(f"{tags['id']}/{a}")
    bay = dict(center=(a + b) / 2, normal=normal)
    _, _, panel, shelf, block, polygon, post, disc = frontage_surfaces(world, bay)
    height = tags["estimated_height_m"]
    levels = tags["levels"]
    low, high = -width / 2, width / 2
    edge = tint(wall, .67)
    trim = tint(wall, 1.14)
    metal = rng.choice(METAL)
    glass = rng.choice(GLASS)
    school = tags["class"] in ("school", "kindergarten", "library")
    garage = tags["class"] in ("industrial", "carport", "shed") or not school and rng.random() < .4
    commercial = road in ("大明路", "集山路三段", "大禮路", "竹山路", "雲林路", "下橫街", "頂橫街")
    count = max(1, round(width / rng.uniform(4.1, 6.2)))
    span = width / count
    access = rng.randrange(count)
    tile = rng.choice(["8c6253", "787b78", "82695c", edge])
    panel(low, high, .03, .66, .023, tile)
    panel(low, high, .66, .734, .038, trim)
    block(low, high, height - .23, height + .07, -.02, .14, trim, False)
    pipe = low + .21 if rng.random() < .5 else high - .21
    block(pipe - .06, pipe + .06, .18, height, .04, .16, metal)
    for level in range(levels):
        y = level * height / levels
        panel(pipe - .09, pipe + .09, y + .43, y + .51, .19, edge)
        if level and (school or commercial):
            panel(low, high, y, y + .16, .03, edge)
            shelf(low, high, 0, .24, y + .16, trim)
        for index in range(count):
            x = low + span * (index + .5)
            if level == 0 and (index == access or commercial and distance < 4 and rng.random() < .52):
                radius = min(span * .4, 2.21 if garage or commercial else 1.13)
                left, right = x - radius, x + radius
                lintel = min(height - .34, 2.91 if garage else 2.48)
                panel(left, right, .08, lintel, .055, "363b39", False)
                for p in (left, right):
                    post(p, .04, lintel, .11, trim, .126)
                if garage:
                    roller = rng.choice(["849694", "968978", "798699", "676d6c", "425e6f"])
                    panel(left + .06, right - .06, .17, lintel, .086, roller, False)
                    for k in range(1, 15):
                        v = .17 + k * (lintel - .17) / 15
                        panel(left + .06, right - .06, v, v + .036, .105, tint(roller, .7))
                else:
                    for k in range(4):
                        u = left + k * radius * .5
                        panel(u + .05, u + radius * .5 - .04, .6, lintel - .24, .08, glass)
                        post(u, .11, lintel, .103, metal, .071)
                    panel(left, right, .96, 1.04, .12, metal)
                    panel(left, right, 2.01, 2.12, .12, trim)
                    for dx in (-.1, .1):
                        post(x + dx, .93, 1.41, .15, trim)
                reach = min(max(.21, distance - .13), 1.28)
                shade = rng.choice(["4e8075", "9c5647", "877961", metal]) if commercial else metal
                shelf(left - .16, right + .16, 0, reach, lintel + .23, shade, False, -.11)
                panel(left - .16, right + .16, lintel, lintel + .12, reach, shade, False)
                for u in (left + .12, right - .12):
                    polygon([(u, lintel - .36, .1), (u, lintel - .27, .1),
                             (u, lintel + .09, reach), (u, lintel + .01, reach)], edge)
                continue
            radius = min(span * .39, 1.77 if school else rng.uniform(.65, 1.36))
            left, right = x - radius, x + radius
            sill = y + (1.03 if school else rng.uniform(1.08, 1.49))
            cap = min(height - .39, sill + 1.25)
            panel(left, right, sill, cap, .052, glass, False)
            panel(left, right, cap - .19, cap - .14, .09, metal)
            post(x, sill, cap, .083, trim, .069)
            shelf(left - .08, right + .08, 0, .23, sill, trim)
            panel(left - .08, right + .08, sill - .08, sill, .23, edge)
            if school or rng.random() < .48:
                panel(left, right, sill + .17, sill + .21, .164, metal)
                for k in range(7):
                    post(left + radius * k / 3, sill, cap, .157, metal, .036)
            elif span > 4 and rng.random() < .52:
                u = right + .47
                block(u - .36, u + .36, sill - .22, sill + .26, 0, .33, "b6b1a6")
                disc(u - .06, sill + .02, .35, .18, "4d5857")


def cameras(source, origin):
    nodes = {}
    for name in ("streetview_nodes.csv", "streetview_nodes_ext.csv"):
        with (source / name).open() as file:
            for index, row in enumerate(csv.DictReader(file), 1):
                node = int(row.get("node_id", index))
                x = (float(row["lon"]) - origin["lon"]) * 101942.447
                z = (origin["lat"] - float(row["lat"])) * 110754.714
                nodes[node] = row["road"], complex(x, z)
    return nodes


def tint(color, amount):
    return bytes(min(255, round(k * amount)) for k in bytes.fromhex(color)).hex()


def sample_color(pixels, reference):
    desired = np.array(tuple(bytes.fromhex(reference)))
    patch = pixels.reshape(-1, 3)
    difference = np.linalg.norm(patch - desired, axis=1)
    nearest = patch[difference <= max(30, np.percentile(difference, 10))]
    weight = .55 if difference.min() < 42 else .2
    return ((1 - weight) * desired + weight * np.median(nearest, axis=0)).astype(np.uint8).tobytes().hex()


def sightline(bay, camera, axis, parcels):
    normal = bay["normal"]
    for fraction in (0, -.38, .38):
        delta = bay["center"] + normal * 1j * fraction * bay["width"] - camera
        projected = delta / axis
        if projected.real < abs(projected.imag) or (delta / normal).real >= 0:
            continue
        end = camera + .998 * delta
        ray = LineString([(camera.real, camera.imag), (end.real, end.imag)])
        if not len(parcels.query(ray, predicate="intersects")):
            return "center" if fraction == 0 else "edge"
    return "hidden"


CANOPIES = {
    "blue": "3c6999", "green": "4a8d64", "teal": "318c91", "red": "994333",
    "canvas": "c9ad76", "pink": "bd7478", "stripe": "b95741",
}


def measure_sections(photos, nodes):
    views = defaultdict(dict)
    with Path(__file__).with_name("zhushan_sections.tsv").open() as file:
        for row in csv.DictReader(file, delimiter="\t"):
            node, heading = int(row["node"]), int(row["heading"])
            road, camera = nodes[node]
            key = node, heading
            if key not in views[road]:
                views[road][key] = camera, cmath.rect(1, math.radians(heading - 90)), []
            left, right = int(row["left"]), int(row["right"])
            lintel, pavement = int(row["lintel"]), int(row["pavement"])
            strip = photos[key][:, left // 2:(right + 1) // 2]
            band = strip[max(0, lintel // 2 - 9):lintel // 2]
            canopy = row["canopy"]
            if canopy == "-":
                cover, accent = "-", "-"
            elif canopy == "fascia":
                cover = "fascia"
                accent = np.median(band.reshape(-1, 3), axis=0).astype(np.uint8).tobytes().hex()
            else:
                cover = "stripe" if canopy == "stripe" else "awning"
                accent = sample_color(band, CANOPIES[canopy])
            inside = strip[(lintel + 6) // 2:(pavement - 6) // 2]
            paint = np.percentile(inside.reshape(-1, 3), 74, axis=0).clip(55, 205).astype(np.uint8).tobytes().hex()
            light = inside.mean(axis=(0, 2))
            span = max(1, round(.24 * len(light)))
            slot = (np.convolve(light, np.ones(span), "valid").argmin() + span / 2) / len(light)
            ceiling = min(3.75, max(2.34, 2.4 * (pavement - lintel) / (pavement - 72)))
            views[road][key][2].append((left, right, 307.2 / (pavement - 72), ceiling, row["front"], cover, accent, paint, slot))
    return views


def visible_sections(bay, cameras, parcels):
    normal = bay["normal"]
    half = bay["width"] / 2
    best = []
    best_view = None
    best_score = 0
    for view, (camera, axis, strips) in cameras.items():
        delta = bay["center"] - camera
        local = delta / axis
        depth = -(delta / normal).real
        if not (.5 < depth < 30 and local.real > 1 and (normal / axis).real < -.45):
            continue
        if abs(local.imag) > local.real + 1.4 * half:
            continue
        parts = []
        for left, right, distance, *details in strips:
            if local.real > distance * 2.4 + 3:
                continue
            borders = []
            for column in (left, right):
                ray = axis * complex(1, (column - 128) / 128)
                cosine = -(ray / normal).real
                if cosine > .25:
                    borders.append(-((ray * (depth / cosine) - delta) / normal).imag)
                else:
                    borders.append(-half if column == left else half)
            a, b = max(-half, borders[0]), min(half, borders[1])
            if b - a < min(1.4, half * .6):
                continue
            for t in (.50, .26, .74):
                p = camera + .998 * (delta - 1j * normal * (a + t * (b - a)))
                ray = LineString([(camera.real, camera.imag), (p.real, p.imag)])
                if not len(parcels.query(ray, predicate="intersects")):
                    mid = (left + right - 256) / 256
                    projected = [(delta - normal * x * 1j) / axis for x in (a, b)]
                    low, high = [p.imag / p.real for p in projected]
                    fit = (high - low) * (2 if low <= mid < high else 1) / (1 + abs(distance - local.real) * .08)
                    parts.append((a, b, left, fit, *details))
                    break
        score = sum(b - a for a, b, *_ in parts) / (1 + abs(delta) * .02)
        if score > best_score:
            best_score = score
            best = parts
            best_view = view
    while len(best) > 1 and len(best) * 2.15 > bay["width"]:
        best.remove(min(best, key=lambda piece: piece[1] - piece[0]))
    return best_view, best


def assign_sections(bays, sections, nodes, parcels):
    owners = {}
    for index, bay in enumerate(bays):
        tags = bay["tags"]
        if "side_count" in tags:
            continue
        marker = tuple(tags["view"]) if "view" in tags else (tags["texture_node"], tags["texture_heading_deg"])
        measured_view(bay, marker, nodes)
        if "elevation" in bay or tags["id"] in IDENTITIES or tags["id"].startswith(("9add285a", "73bf80cc", "11d4a6e8", "c6edced0")):
            continue
        view, parts = visible_sections(bay, sections[tags["road"]], parcels)
        for a, b, left, fit, *details in parts:
            key = view, left
            if key not in owners or fit > owners[key][0]:
                owners[key] = fit, index, (a, b, *details)
    layouts = defaultdict(list)
    for (view, _), (_, index, piece) in owners.items():
        layouts[index, view].append(piece)
    for (index, view), pieces in layouts.items():
        bay = bays[index]
        half = bay["width"] / 2
        a = -half
        layout = []
        pieces.sort()
        for i, (_, end, *details) in enumerate(pieces):
            b = half
            if i + 1 < len(pieces):
                limit = half - 2.15 * (len(pieces) - i - 1)
                b = min(limit, max(a + 2.15, (end + pieces[i + 1][0]) / 2))
            layout.append((a, b, *details))
            a = b
        bay["section_view"] = view
        bay["sections"] = layout


def fit_front_details(bays, nodes, parcels):
    slots = {(bay["tags"]["id"], bay["index"]): bay for bay in bays}
    matched = Counter()
    with Path(__file__).with_name("zhushan_front_details.tsv").open() as file:
        for row in csv.DictReader(file, delimiter="\t"):
            identifier = row["building"]
            bay = slots[identifier, int(row["bay"])]
            if "elevation" in bay or identifier in IDENTITIES or identifier.startswith(("9add285a", "73bf80cc", "11d4a6e8", "c6edced0")):
                raise ValueError(f"Duplicate or protected front {identifier}/{row['bay']}")
            n, h = int(row["node"]), int(row["heading"])
            if n == 0:
                matched["street"] += 1
            else:
                camera = nodes[n][1]
                axis = cmath.rect(1, math.radians(h - 90))
                matched[sightline(bay, camera, axis, parcels)] += 1
                bay["relative"] = (bay["center"] - camera) / axis
            if "sections" in bay:
                bay["section_limits"] = [part[1] for part in bay["sections"][:-1]]
                del bay["sections"], bay["section_view"]
            bay["elevation"] = n, h
            bay["front_detail"] = row
    print(f"Local facade designs: {sum(matched.values())} {dict(matched)}")


def draw_frontages(world, source, bays, nodes, blocks):
    parcels = STRtree([polygon for _, polygon, _ in blocks])
    along = defaultdict(list)
    choices = defaultdict(list)
    adjacent = defaultdict(list)
    photos = {}
    with Path(__file__).with_suffix(".tsv").open() as file:
        for row in csv.DictReader(file, delimiter="\t"):
            node, heading = int(row["node"]), int(row["heading"])
            road, camera = nodes[node]
            view = node, heading
            if view not in photos:
                with Image.open(source / "streetview" / f"node_{node:03}_{road}_h{heading}.jpg") as image:
                    image.draft("RGB", (128, 72))
                    photos[view] = np.asarray(image.resize((128, 72)))
            x = int(row["column"]) // 2
            strip = photos[view][:, max(0, x - 18):x + 18]
            row["wall"] = sample_color(strip[4:30], row["wall"])
            if row["cover"] != "-":
                row["accent"] = sample_color(strip[12:43], row["accent"])
            axis = cmath.rect(1, math.radians(heading - 90))
            offset = (int(row["column"]) - 128) / 128
            observation = (view, camera, axis, offset, row)
            along[road].append(observation)
            if row["front"] not in {"depot", "shrine"} and view not in IDENTITIES.values():
                if row["front"] == "shutter":
                    choices[True].append(observation)
                    choices[False].append(observation)
                else:
                    choices[row["front"] in COMMERCIAL].append(observation)
                if row["front"] not in {"shutter", "court"}:
                    adjacent[camera.real // 44, camera.imag // 44].append(observation)
    photographed = [b for b in bays if "context" not in b["tags"]]
    assign_sections(photographed, measure_sections(photos, nodes), nodes, parcels)
    counts = Counter()
    seen = set()
    boards = {}
    surveyed_shutters = {b["section_view"] for b in bays if "sections" in b and any(p[3] == "shutter" for p in b["sections"])}
    fit_front_details(photographed, nodes, parcels)
    shutters = set()
    families = {}
    modelled = defaultdict(list)
    fronts = defaultdict(dict)
    for bay in bays:
        walls = fronts[bay["lot"]]
        if bay["front"] not in walls:
            walls[bay["front"]] = LineString([(p.real, p.imag) for p in bay["front"]])
    for bay in bays:
        tags = bay["tags"]
        if "side_count" in tags or ("front_detail" in bay and bay["elevation"][0] == 0):
            counts["street"] += 1
            bay["roof_color"] = "89857c"
            _, _, panel, shelf, block, polygon, post, disc = frontage_surfaces(world, bay)
            draw_elevation(bay, panel, shelf, block, polygon, post, disc)
            continue
        if "context" in tags:
            counts[tags["context"]] += 1
            _, _, panel, shelf, block, polygon, post, disc = frontage_surfaces(world, bay)
            draw_elevation(bay, panel, shelf, block, polygon, post, disc)
            continue
        if ("elevation" not in bay and "sections" not in bay
                and tags["class"] in {"school", "kindergarten", "church", "library", "post_office", "office"}):
            counts[tags["class"]] += 1
            civic_front(world, bay)
            continue
        point = bay["center"]
        normal = bay["normal"]
        inferred = "view" in tags
        marker = tuple(tags["view"]) if inferred else (tags["texture_node"], tags["texture_heading_deg"])
        identifier = tags["id"]
        name = IDENTITIES.get(identifier) if bay["index"] == 0 else None
        if name:
            assert name == marker and tags["texture_grade"] == "A" and tags["texture_same_road"]
            bay["identity"] = name
        candidates = []
        for ref in along[tags["road"]]:
            view, camera, axis, offset, row = ref
            relative = (point - camera) / axis
            error = abs(relative.imag - relative.real * offset)
            facing = -(normal / axis).real
            match = view[0] == marker[0] and abs((view[1] - marker[1] + 180) % 360 - 180) <= 1
            if name and not match:
                continue
            if not match and (view in IDENTITIES.values() or row["front"] == "shrine"):
                continue
            if match and (name or (inferred and error < bay["width"])):
                priority = 0
            elif 1 < relative.real < 29 and facing > .62 and error <= bay["width"] * .62 + 1.5:
                priority = 1 if match else 2
            elif (1 < relative.real and abs(relative) <= 42 and error <= bay["width"] * .64 + 1.25
                  and ((point - camera) / normal).real < -.25 * abs(relative)):
                priority = 3
            elif (abs(offset) > .7 and 3 < relative.real < 45 and 1.6 < abs(relative.imag) < 14
                  and relative.imag * offset > 0 and (normal / axis).imag * offset < -.47):
                priority = 3
            elif match and (inferred or (abs(relative) < 48 and facing > .5 and relative.real > 0)):
                priority = 4
            else:
                continue
            visibility = sightline(bay, camera, axis, parcels)
            if visibility == "hidden":
                if not match:
                    continue
                priority = 4
            candidates.append(((visibility != "center", priority, error + abs(relative) * .24), ref))
        rng = Random(f"{identifier}/{bay['index']}")
        if not name and not any(rank[1] < 4 for rank, _ in candidates):
            for one in (-1, 0, 1):
                for two in (-1, 0, 1):
                    for ref in adjacent[point.real // 44 + one, point.imag // 44 + two]:
                        view, camera, axis, offset, row = ref
                        delta = point - camera
                        if abs(delta) > 44 or (delta / normal).real >= -.29 * abs(delta):
                            continue
                        relative = delta / axis
                        error = abs(relative.imag - relative.real * offset)
                        if relative.real < 1 or error > bay["width"] * .64 + 1.25:
                            continue
                        if sightline(bay, camera, axis, parcels) == "center":
                            candidates.append(((False, 3, error + abs(delta) * .24), ref))
        if candidates:
            (_, priority, _), ref = min(candidates, key=lambda item: item[0])
        else:
            priority = 5
            pool = choices[bay["retail"]]
            def fit(observation):
                source_view, position, axis, column, example = observation
                separation = abs(position + axis * complex(7, 7 * column) - point)
                same_street = nodes[source_view[0]][0] == tags["road"]
                reused = modelled.get((source_view, column), ())
                return (separation + 22 * (axis / normal).real + 54 * (not same_street)
                        + 42 * (tags["levels"] >= 3 and example["upper"] == "shed")
                        + 30 * any(abs(previous - point) < 14 for previous in reused))

            ref = min(pool, key=fit)
        view, camera, axis, offset, row = ref
        modelled[view, offset].append(point)
        direct = priority < 3
        counts[("supplemental" if inferred else "verified" if name else "projected") if direct else
               "corridor" if priority == 3 else "same view" if priority == 4 else "neighbourhood"] += 1
        seen.add((view, offset))
        front = row["front"]
        if not direct and priority != 5 and front in {"shutter", "court", "depot", "shrine"}:
            front = rng.choice(["store", "workshop", "display"] if bay["retail"] else ["gate", "house", "carport"])
        upper = row["upper"]
        wall = row["wall"]
        cover = row["cover"]
        accent = row["accent"]
        fixture = row["fixture"]
        if not direct:
            if priority == 3:
                local = (point - camera) / axis
                col = round(64 + 64 * local.imag / local.real)
                high = max(0, round(36 - 156 / local.real))
                patch = photos[view][high:high+6, max(0, min(117, col - 5)):min(128, max(11, col + 6))]
                wall = sample_color(patch, wall)
            else:
                wall = tint(wall, rng.uniform(.9, 1.08))
            if row["front"] == "shrine":
                cover, fixture = "-", "plants"
            elif priority == 5 and cover == "fascia":
                cover = "-"
        if marker == (33, 50) and inferred:
            distance = abs(point - nodes[33][1])
            wall, upper, accent = "c6a485", "grille", "ede1b1"
            if distance < 10:
                front, cover, fixture = "counter", "fascia", "cooler"
            elif distance < 17:
                front, cover, fixture = "display", "awning", "scooter"
            else:
                front, cover, fixture = "store", "-", "plants"
        elif marker == (40, 294):
            front, upper, wall, fixture, cover = "carport", "balcony", "746b64", "plants", "-"
        elif marker[0] == 107 and cover == "stripe":
            accent = "5989ab" if marker[1] == 150 else "bd9456"
            if bay["index"] % 3:
                front, cover = "display", "awning"
        elif tags["road"] == "雲林路" and abs(point - nodes[108][1]) < 46:
            front, cover, accent, fixture = "market", "awning", "499774", "stock"
            if marker[1] in {136, 137}:
                front, fixture = "carport", "scooter" if point.real > -332 else "plants"
            elif bay["index"] % 3 == 1:
                front, fixture = "display", "plants"
        elif marker == (147, 238) and direct:
            front, cover, accent, fixture = "store", "fascia", "a8c4d3", "scooter"
        elif marker == (148, 58) and front == "food":
            fixture = "lantern" if offset < 0 else "scooter"
        elif marker == (157, 159) and inferred and direct:
            if front == "shutter":
                front, upper, wall = "garage", "rail", "d5d0c6"
                cover, accent, fixture = "fascia", "ced1d2", "-"
            elif front == "shrine":
                wall, accent = "7c302f", "783240"
        elif marker in {(129, 264), (258, 331)} and (inferred or direct):
            front, upper, wall = "garage", "rail", "ebe8dd"
            cover, fixture = "-", "cooler" if marker[0] == 129 else "-"
        elif tags["road"] == "大仁路" and abs(point - nodes[183][1]) < 90:
            front, upper, wall, fixture = "carport", "grille", "e6e3da", rng.choice(["lantern", "scooter", "plants"])
        elif marker[0] == 235:
            wall = "e4d2ad"
            if marker[1] == 189:
                front, fixture, cover = "garage", "lamps", "-"
            else:
                front, upper, cover, accent = "carport", "grille", "awning", "c2c8c1"
        if identifier == "c6edced0-b12a-4ef3-89dd-d0e2980a46c2-corner-1":
            front, upper, cover, accent, fixture = "shrine", "tile", "awning", "34588a", "lantern"
        if identifier.startswith("36-225-"):
            front, upper, cover, fixture = "store", "tile", "awning", "plants"
            accent = "b9b4a2" if point.real < 59 else "9f463f"
        if identifier.startswith("9add285a"):
            front, upper, wall = "store", "bank", "ce8b83"
            cover, accent, fixture = "fascia", "bc413b", "scooter"
        if identifier.startswith("73bf80cc"):
            front, upper, wall = "display", "bakery", "c4a674"
            cover, accent, fixture = "awning", "ead1b4", "plants"
        if identifier.startswith("11d4a6e8"):
            front, upper, wall = "house", "masonry", "d2c6ac"
            cover, fixture = "-", "cooler"
        if identifier in IDENTITIES:
            site, _ = IDENTITIES[identifier]
            front = "workshop" if site == 163 else "store"
            if site == 159:
                wall, accent = "4a403b", "303435"
            if site in {1, 188}:
                wall = "dedfd2"
        if front == "shutter" and priority != 5:
            if view in surveyed_shutters or (view, offset) in shutters:
                front = "carport"
            shutters.add((view, offset))
        if marker in PROJECTING_SIGNS and front in COMMERCIAL and tags["levels"] > 1:
            distance = abs(point - nodes[marker[0]][1])
            if distance < 18 and (marker not in boards or distance < boards[marker][0]):
                boards[marker] = distance, bay
        family = bay["lot"], 0 if tags["class"] == "terrace" else bay["index"] // 4
        if priority == 5 and family in families:
            upper, wall = families[family]
        elif not bay["secondary"]:
            families[family] = upper, wall
        if front in {"depot", "shrine"} and "sections" in bay:
            del bay["sections"], bay["section_view"]
        if "elevation" not in bay and "sections" not in bay and not name and upper not in {"bank", "bakery", "masonry"}:
            if tags["class"] in {"industrial", "shed", "carport"}:
                front = "workshop" if tags["class"] == "industrial" else "carport"
                upper, fixture = "shed", "stock"
            if (bay["retail"] and bay["width"] >= 7.45 and bay["depth"] > 3.8
                    and cover != "fascia" and front not in {"shrine", "depot", "garage", "counter"}):
                neighbours = [ref for ref in along[tags["road"]] if ref[4]["front"] not in {front, "depot", "shrine", "court"}
                              and ref[0] not in IDENTITIES.values()]
                if neighbours:
                    bay["neighbour"] = min(neighbours, key=lambda r: abs(r[1] - point) + 14 * (r[2] / normal).real)[4]
                    counts["divided"] += 1
            if (bay["retail"] and tags["levels"] > 1 and bay["depth"] >= 4.2
                    and bay["width"] >= 3.25 and front not in {"shrine", "depot", "garage"}):
                depth = min(bay["depth"] * .46, rng.uniform(1.72, 2.58))
                half = normal * 1j * (bay["width"] * .5 - .21)
                base = point - .01 * normal
                back = point - depth * normal
                recess = Polygon([(p.real, p.imag) for p in (base + half, base - half, back - half, back + half)])
                walls = fronts[bay["lot"]]
                if (bay["lot"].covers(recess)
                        and all(recess.distance(line) > 2.6 for edge, line in walls.items() if edge != bay["front"])):
                    bay["arcade"] = depth
                    bay["walkway"] = recess
        bay["wall_color"] = wall
        bay["metal_roof"] = upper == "shed" and tags["levels"] <= 2 and not name
        bay["roof_color"] = rng.choice(["8a5147", "566e79", "697a71"] if upper == "shed" else ["8d8b82", "787975", "85898b"])
        rich = direct or abs(point) < 180 or bay["width"] >= 2.85
        facade(world, bay, rng, front, upper, wall, cover, accent, fixture, rich)
    detailed = [b["sections"] for b in bays if "sections" in b]
    print(f"Surveyed openings: {sum(map(len, detailed))} on {len(detailed)} bays, {sum(len(parts) > 1 for parts in detailed)} subdivided")
    print(f"Drawn fronts: {len(bays)} {dict(counts)}, {len(seen)} references, {len(photos)} views")
    for marker, (_, bay) in boards.items():
        normal = bay["normal"]
        base = bay["center"] + normal * (bay["width"] * .35j)
        start, end = base + .19 * normal, base + 1.11 * normal
        height = min(6.78, bay["tags"]["estimated_height_m"] - .17)
        for y in (4.69, height - .14):
            world.wall(base, end, y, y + .055, "524d42", detail=True)
        for side in (-.055j, .055j):
            world.wall(start + side * normal, end + side * normal, 4.44, height, "dfd5ba", detail=True)
            world.wall(start + (.045 + side * 1.4) * normal, end + (-.045 + side * 1.4) * normal,
                       4.53, height - .08, PROJECTING_SIGNS[marker], detail=True)
            world.wall(start + (.09 + side * 1.7) * normal, end + (-.09 + side * 1.7) * normal,
                       4.63, 4.79, "edcf8b", detail=True)
        world.wall(end + .055j * normal, end - .055j * normal, 4.44, height, "65666c", detail=True)


def facade(world, bay, rng, front, upper, wall, cover, accent, fixture, rich):
    if "neighbour" in bay:
        other = bay["neighbour"]
        left = bay["width"] * rng.uniform(.42, .58)
        right = bay["width"] - left
        axis = -1j * bay["normal"]
        part = dict(bay, width=left, center=bay["center"] - axis * right / 2, through="right")
        draw_front(world, part, rng, front, upper, wall, cover, accent, fixture, True)
        part = dict(bay, width=right, center=bay["center"] + axis * left / 2, through="left")
        draw_front(world, part, rng, other["front"], upper, wall, other["cover"], other["accent"], other["fixture"], True)
        return
    if "sections" not in bay:
        draw_front(world, bay, rng, front, upper, wall, cover, accent, fixture, rich)
        return
    for i, (a, b, ceiling, kind, shade, color, paint, slot) in enumerate(bay["sections"]):
        center = bay["center"] - .5j * bay["normal"] * (a + b)
        part = dict(bay, center=center, width=b - a, lintel=ceiling, paint=paint, slot=slot)
        decoration = fixture if i == 0 else "plants" if kind == "house" else "-"
        if kind == "porch":
            decoration = "lantern" if bay["section_view"] in {(242, 328), (197, 238), (198, 231), (215, 188), (206, 91)} else "-"
            if bay["section_view"] in {(133, 249), (164, 82), (209, 278), (237, 223), (262, 77)} and b - a > 4:
                decoration = "scooter"
        draw_front(world, part, rng, kind, upper, wall, shade, color, decoration, True)


def frontage_surfaces(world, bay):
    origin = bay["center"]
    normal = bay["normal"]
    right = -1j * normal

    def point(x, z):
        return origin + x * right + z * normal

    def panel(a, b, y0, y1, z, color, detail=True, solid=False):
        world.wall(point(a, z), point(b, z), y0, y1, color, detail=detail, solid=solid)

    def side(x, a, b, y0, y1, color, detail=True, solid=False):
        world.wall(point(x, a), point(x, b), y0, y1, color, detail=detail, solid=solid)

    def shelf(a, b, z0, z1, y, color, detail=True, tilt=0):
        v = [point(a, z0), point(b, z0), point(b, z1), point(a, z1)]
        world.face([(p.real, y + (tilt if i > 1 else 0), p.imag) for i, p in enumerate(v)], color, detail=detail)

    def block(a, b, y0, y1, z0, z1, color, detail=True):
        panel(a, b, y0, y1, z1, color, detail)
        dark = tint(color, .76)
        side(a, z0, z1, y0, y1, dark)
        side(b, z1, z0, y0, y1, dark)
        shelf(a, b, z0, z1, y1, tint(color, 1.12))

    def polygon(vertices, color):
        face = []
        for x, y, z in vertices:
            p = point(x, z)
            face.append((p.real, y, p.imag))
        world.face(face, color, detail=True)

    def disc(x, y, z, radius, color):
        for k in range(8):
            a, b = k * math.pi / 4, (k + 1) * math.pi / 4
            polygon([(x, y, z), (x + radius * math.cos(a), y + radius * math.sin(a), z),
                     (x + radius * math.cos(b), y + radius * math.sin(b), z)], color)

    def post(x, y0, y1, z, color, size=.055):
        panel(x - size / 2, x + size / 2, y0, y1, z, color)

    return point, side, panel, shelf, block, polygon, post, disc


def civic_front(world, bay):
    tags = bay["tags"]
    use = tags["class"]
    identifier = tags["id"].split("-corner-")[0]
    rng = Random(identifier)
    _, _, panel, shelf, block, polygon, post, _ = frontage_surfaces(world, bay)
    school = use in {"school", "kindergarten"}
    church = use == "church"
    wall, accent = {
        "school": rng.choice([("dec6a5", "a96953"), ("e6d7be", "ba7e68"), ("c5b7a8", "698281")]),
        "kindergarten": ("f4d8a2", "b87848"),
        "church": ("e4d6c6", "995447"),
        "post_office": ("d6d5bd", "19614d"),
        "office": ("c7bdb1", "796f65"),
        "library": ("cfbda8", "945349")
    }[use]
    bay.update(wall_color=wall, metal_roof=False, roof_color="95958a")
    height = tags["estimated_height_m"]
    levels = tags["levels"]
    half = bay["width"] * .5
    left, right = -half + .18, half - .18
    entrance = bay["index"] == bay["count"] // 2
    glass = rng.choice(GLASS)
    reach = min(max(.24, bay["clearance"] * .7), 1.41 if school else .86)
    panel(-half, half, 0, height, 0, wall, False)
    for j in range(levels):
        y = j * height / levels
        top = (j + 1) * height / levels
        doorstep = j == 0 and (entrance or school)
        bottom = y + (.16 if doorstep else .87)
        lintel = top - .52
        count = max(2, round(bay["width"] / (1.37 if church else 1.06)))
        step = (right - left) / count
        for i in range(count):
            a = left + i * step
            b = a + step
            sill = bottom + (.72 if doorstep and school and i >= 2 else 0)
            opening = tint(glass, .66) if doorstep and i < 2 else glass
            panel(a + .046, b - .046, sill, lintel, .046, opening, False)
            if church and not doorstep:
                polygon([(a + .036, lintel, .058), ((a+b)*.5, lintel+.35, .058), (b-.036, lintel, .058)], opening)
            else:
                panel(a, b, lintel - .39, lintel - .33, .082, "cfcec5")
                post(a, sill, lintel, .077, "d5d2c3")
        block(-half, half, top - .32, top - .13, 0, reach, accent, False)
        shelf(-half, half, .01, reach, top - .32, "8c857a")
        if school or j == 0 and entrance:
            for x in (left, right):
                block(x - .132, x + .132, y, top - .13, reach - .2, reach + .02, wall, False)
                panel(x - .132, x + .132, y + .07, y + .47, reach + .04, accent)
        if school and j:
            block(left, right, y - .16, y + .68, reach - .13, reach, wall, False)
            panel(left, right, y + .84, y + .91, reach, accent)
            for k in range(count):
                post(left + step * k, y + .68, y + .91, reach, accent)
        if use == "kindergarten":
            for i in range(count):
                x = left + i * step
                panel(x, x + step, top - .31, top - .13, reach + .02, ("b85a4d", "ddb457", "659d81", "578ca3")[i % 4])
    if church and entrance and not bay["secondary"]:
        block(-.19, .19, height - .1, height + 2.14, -.12, .21, accent, False)
        block(-.87, .87, height + 1.18, height + 1.46, -.1, .23, accent, False)
    if use == "post_office" and entrance:
        panel(left, right, 2.58, 3.25, reach + .05, accent, False)
        panel(left, right, 2.58, 2.66, reach + .07, "e7cf71")


def draw_front(world, bay, rng, front, upper, wall, cover, accent, fixture, rich):
    tags = bay["tags"]
    node, view = tags["view"] if "view" in tags else (tags["texture_node"], tags["texture_heading_deg"])
    width = bay["width"]
    height = tags["estimated_height_m"]
    levels = tags["levels"]
    half = width / 2
    point, side, panel, shelf, block, polygon, post, disc = frontage_surfaces(world, bay)
    clearance = min(.56, bay["clearance"] * .43)
    identity = bay.get("identity")
    survey = bay.get("section_view")
    top = height if levels == 1 else min(height - 1.8, 3.7 if levels == 2 else 4.1)
    if "lintel" in bay and levels > 1:
        top = min(height - 1.82, bay["lintel"] + (.74 if cover == "fascia" else .37))
    paint = tint(wall, .78)
    light = tint(wall, 1.13)
    trim = tint(wall, .53)
    metal = rng.choice(METAL)
    wood = rng.choice(WOOD)
    glass = rng.choice(GLASS)
    mullion = rng.choice(["d8d5c9", "b1b1a6", "5b5550", wood])
    retail = front in COMMERCIAL or front == "counter"
    pier = min(width * .105, rng.uniform(.22, .38)) if width >= 3 else .12
    if front == "gate":
        pier *= 1.6
    if front == "garage" or node == 40:
        pier = min(.49, width * .15)
    left, edge = -half + pier, half - pier
    recess = min(bay["depth"] * .42, rng.uniform(.68, 1.2) if retail or front in {"carport", "shrine"} else rng.uniform(.26, .85))
    if survey and front in {"carport", "hall", "workshop", "shutter", "display", "food"}:
        recess = min(bay["depth"] * .42, 1.25, .63 + bay["slot"] * .86)
    if front == "porch":
        pier = min(.33, width * .066)
        left, edge = -half + pier, half - pier
        recess = min(bay["depth"] * .49, 2.12 if survey == (242, 328) else 1.51 + bay["slot"] * .52)
    back = -max(.035, recess)

    def reflection(a, b, bottom, cap, z, color):
        depth = (cap - bottom) * .18
        shade = tint(color, 1.2)
        polygon([(a, bottom + depth, z), (a, bottom + 2 * depth, z), (b, cap - depth, z), (b, cap - 2 * depth, z)], shade)

    def arch(a, b, y, rise, z, color):
        curve = [point(a + (b - a) * u, z) for u in (0, .14, .32, .5, .68, .86, 1)]
        for i, (v, w) in enumerate(zip(curve, curve[1:])):
            low = y - rise * (1 - math.sin(i * math.pi / 6))
            high = y - rise * (1 - math.sin((i + 1) * math.pi / 6))
            world.face([(v.real, low, v.imag), (v.real, y + .06, v.imag),
                        (w.real, y + .06, w.imag), (w.real, high, w.imag)], color, detail=True)

    if "elevation" in bay:
        draw_elevation(bay, panel, shelf, block, polygon, post, disc)
        return

    arcade = "arcade" in bay
    residential = (node != 0 and not survey and not identity and not arcade and width >= 3.45
                   and front in {"house", "court", "gate", "carport", "hall"})
    if arcade:
        back = -bay["arcade"]
    elif residential and front in {"carport", "hall", "gate"}:
        back = -min(bay["depth"] * .38, rng.uniform(1.05, 1.92))
    panel(-half, left, 0, top, 0, wall, False, arcade)
    panel(edge, half, 0, top, 0, wall, False, arcade)
    passage = bay.get("through") if arcade else None
    side(left, 0, -.42 if passage == "left" else back, 0, top, paint, False, arcade)
    side(edge, -.42 if passage == "right" else back, 0, 0, top, paint, False, arcade)
    floor = rng.choice(["ae8f76", "a19e8d", "939f94", "a88478"]) if arcade else paint
    shelf(left, edge, back, .03, .09, floor, False)
    panel(left, edge, 0, .09, .03, trim)
    band_height = 1.16 if node == 159 and tags["id"] in IDENTITIES else .74
    lintel = top - (band_height if identity or cover == "fascia" else .37)
    panel(left, edge, lintel, top, 0, wall, False, arcade)
    shelf(left, edge, 0, back, lintel, trim, False)
    panel(left, edge, .09, lintel, back, rng.choice(["3e3432", "3f3932", "343439", "313b3e"]), False, arcade)
    if passage:
        a, b = (-half, left) if passage == "left" else (edge, half)
        panel(a, b, 0, lintel, -.42, paint, False, True)
        panel(a, b, .09, lintel, back, paint, False, True)
        shelf(a, b, back, -.42, .09, floor, False)
        shelf(a, b, back, -.42, lintel, trim, False)
        if passage == "left":
            side(-half, back, -1.45, .09, top, paint, False, True)
    if arcade:
        grout = tint(floor, .74)
        tiles = max(3, round((edge - left) / .68))
        for i in range(1, tiles):
            x = left + (edge - left) * i / tiles
            shelf(x, x + .019, back, .03, .102, grout)
        for i in range(1, 4):
            shelf(left, edge, back * i / 4, back * i / 4 + .021, .103, grout)
        for x in (left, edge):
            post(x, .12, lintel, .057, light, .082)
        if tags["road"] in {"橫街", "竹山路"} and -222 < bay["center"].real < -130:
            for x in (-half + pier / 2, half - pier / 2):
                block(x - pier * .48, x + pier * .48, .28, lintel, -.05, .11, "ca9a5a")
                panel(x - pier * .35, x + pier * .35, 1.24, 2.15, .13, "7b4934")
        else:
            x = rng.choice([-half + pier / 2, half - pier / 2])
            case = rng.choice(["8a948b", "b7a894", "777e79"])
            block(x - .115, x + .115, 1.25, 1.62, .02, .15, case)
            panel(x - .069, x + .069, 1.42, 1.56, .172, "3a4744")
            post(x, 1.62, lintel, .089, metal, .043)
        if front in {"store", "display", "workshop", "market", "food", "clothing"}:
            z = back * .71
            bar = rng.uniform(.16, .46)
            panel(left, edge, lintel - bar, lintel, z, metal)
            for i in range(4):
                y = lintel - bar * (i + 1) * .25
                panel(left, edge, y, y + .019, z + .023, trim)
            for x in (left + .069, edge - .069):
                post(x, .12, lintel, z + .033, metal, .092)
    if upper == "bank":
        for x in (-half + .18, half - .18):
            for k in range(5):
                a, b = math.pi * k / 5, math.pi * (k + 1) / 5
                p = point(x + .21 * math.cos(a), .19 * math.sin(a))
                q = point(x + .21 * math.cos(b), .19 * math.sin(b))
                world.wall(p, q, .09, lintel, "a53352", detail=True)
        if width > 4:
            block(left + .3, left + 1.15, .10, 1.89, back * .77, -.04, "8e8183")
            panel(left + .39, left + 1.06, 1.13, 1.72, -.01, "213946")
            panel(left + .46, left + .99, .78, .88, -.01, "413e39")
    elif upper == "bakery":
        for j in range(5):
            x0, x1 = -half + width * j / 5, -half + width * (j + 1) / 5
            a = point(x0, .16 + .1 * math.cos(x0 / half))
            b = point(x1, .16 + .1 * math.cos(x1 / half))
            world.wall(a, b, 3.68, 4.61, "ce535b")
            world.wall(a, b, 4.61, 4.70, "ecd9b9")
            world.wall(a, b, 3.58, 3.68, "ecd9b9")
    if rich:
        panel(-half, left, .08, .59, .018, trim)
        panel(edge, half, .08, .59, .018, trim)
        panel(left, edge, lintel, lintel + .11, .018, paint)
        if front in {"garage", "carport"} or upper in {"tile", "grille"}:
            for k in range(1, 10):
                y = k * lintel / 10
                panel(-half, left, y, y + .023, .038, paint)
                panel(edge, half, y, y + .023, .038, paint)
            for x in (left, edge):
                post(x, .09, lintel, .032, light, .063)
        if retail or front == "carport":
            shelf(left + .25, edge - .25, back * .76, back * .59, lintel - .064, "fff2bb")
            panel(left, edge, lintel - .13, lintel, back * .95, "2e2827")
        if survey:
            panel(left, edge, .091, .33, back + .015, "49423d")
            panel(left, edge, .106, .143, -.03, "b2ab9e")
            if front in {"carport", "house", "hall", "workshop", "porch"}:
                for i in range(1, max(2, round(width / .59))):
                    x = left + (edge - left) * i / max(2, round(width / .59))
                    shelf(x, x + .015, back, .03, .116, "736c67")
                shelf(left, edge, back * .52, back * .52 + .023, .102, "736c67")
                block(half - .29, half - .06, 1.33, 1.61, .05, .142, "908e87")
                panel(half - .25, half - .10, 1.46, 1.55, .16, "4c4d4c")
            if levels > 1 and upper == "tile":
                for j in range(4):
                    y = top + .15 + j * .16
                    panel(-half, half, y, y + .017, .02, paint)
                for j in range(1, round(width / .22)):
                    x = -half + j * .22
                    post(x, top, top + .65, .021, paint, .014)
        if levels > 1 and rng.random() < .54:
            pipe = half - .11
            post(pipe, .15, height - .12, .105, "918b7d", .093)
            side(pipe - .046, .024, .105, .15, height - .12, "756e62")
            for at in (.34, top - .3, height - .48):
                panel(pipe - .08, pipe + .08, at, at + .057, .13, "5e5b55")
    if front == "porch":
        shop = survey == (242, 328)
        frame = "d3ccad" if shop or upper in {"grille", "tile"} else "a48b71"
        tile = "b88c7b" if survey in {(209, 278), (184, 217)} else "c2bdb1"
        panel(left, edge, .13, lintel, back + .034, paint)
        shelf(left, edge, back, -.028, .098, tile)
        for step in range(1, 5):
            z = back * step / 5
            shelf(left, edge, z, z + .023, .117, "827d75")
        shelf(left + .29, edge - .29, back * .67, back * .61, lintel - .084, "ede8c8")
        center = (bay["slot"] - .5) * width * .24
        span = min(1.79, .38 * width)
        a, b = max(left + .08, center - span), min(edge - .08, center + span)
        front_z = back + .1
        panel(a, b, .13, 2.36, front_z, tint(bay["paint"], .64), False)
        panes = 5 if b - a > 3.31 else 4 if b - a > 2.1 else 3
        for j in range(panes + 1):
            x = a + (b - a) * j / panes
            post(x, .13, 2.36, front_z + .05, frame, .056)
        for y in (.14, 1.01, 1.98, 2.31):
            panel(a, b, y, y + .056, front_z + .06, frame)
        panel(a + .34 * (b - a), a + .66 * (b - a), 2.39, 2.54, front_z, "982e26")
        for x in (left, edge):
            post(x, .35, lintel, .025, light, .067)
            if shop or survey in {(139, 19), (164, 82), (197, 238), (237, 223)}:
                post(x, .80, 2.11, .067, "ac3930", .089)
        if shop or survey in {(41, 41), (88, 149), (184, 217), (215, 188), (262, 77)}:
            panel(center - span * .28, center + span * .28, .14, 1.976, front_z + .1, "292726")
            for j in range(3):
                y = .41 + .33 * j
                panel(center + .06, center + span * .265, y, y + .054, front_z + .123, "9c8356")
        if survey in {(133, 249), (225, 85), (237, 223), (139, 19)}:
            for j in range(9):
                x = center + (b - a) * (.048 * j - .192)
                post(x, 1.05, 1.93, front_z + .083, frame, .027)
            panel(a + .24 * (b - a), b - .24 * (b - a), .13, .82, front_z + .04, "776b55")
        if survey == (237, 223):
            for x in (-half + .11, half - .10):
                block(x - .09, x + .09, .14, lintel, -.09, .12, "9c7462")
                for k in range(15):
                    y = .24 + .18 * k
                    panel(x - .09, x + .09, y, y + .019, .136, "754d47")
            if width < 3 or bay["index"] == 2:
                bottom = .29 if width > 4 else 2.29
                panel(left, edge, bottom, lintel - .16, -.73, "9e9284")
                for k in range(19):
                    y = bottom + (lintel - bottom - .23) * k / 19
                    panel(left, edge, y, y + .025, -.71, "645e53")
        if survey == (125, 317):
            panel(left, edge, 1.39, 1.43, .08, "948b78")
            for k, tone in enumerate(("d9cf8a", "8ba39b", "b0b67c", "929fb6", "d6d4c6", "8ba7b4")):
                x = left + .58 + k * .66
                panel(x, x + .43, .83 - .09 * (k % 3), 1.42, .12, tone)
        if survey == (262, 77):
            block(left, edge, lintel - .52, lintel - .18, -.1, .15, "276882")
        if shop:
            block(edge - .76, edge - .08, .14, 2.03, back + .25, -.35, "8e8c7d")
            panel(edge - .71, edge - .11, .2, 1.94, -.32, "b3ac92")
            panel(edge - .70, edge - .11, 1.35, 1.41, -.292, "595448")
            post(edge - .66, .81, 1.21, -.274, "454345", .044)
            start, end = -.62, .32
            block(start, end, .22, .37, -.91, -.17, "454345")
            for x in (start + .11, end - .11):
                disc(x, .19, -.2, .093, "38343a")
            for k in range(3):
                y = .37 + .25 * k
                block(start, end, y, y + .23, -.84, -.18, "7e6248" if k == 0 else "354878")
                panel(start + .06, end - .19, y + .08, y + .13, -.14, "e3dfd5")
            for x in (-half + .12, half - .15):
                block(x - .11, x + .11, 1.37, 1.98, .04, .14, "b0b4b0")
                for y in (1.54, 1.81):
                    disc(x, y, .16, .087, "444d4d")
            panel(-half, half, lintel + .32, lintel + .38, .038, "827b6a")
        elif survey == (133, 249):
            shelf(-half, half, .01, 1.38, 3.91, "629587", False, .12)
            for x in (left, 0, edge):
                shelf(x - .033, x + .034, .02, 1.41, 3.83, "304a40", tilt=.13)
                polygon([(x, 2.91, .03), (x, 2.96, .03), (x, 3.98, 1.37), (x, 3.91, 1.37)], "524d40")
            panel(-half, half, 3.91, 4.04, 1.39, "305446")
        if survey in {(41, 41), (96, 314), (184, 217), (215, 188), (225, 85), (237, 223)}:
            side_wall = left + .14 if bay["slot"] > .5 else edge - .74
            for j in range(2):
                low = .14 + j * .36
                block(side_wall, side_wall + .57, low, low + .35, back + .33, -.27, "685a48" if j else "496376")
    elif front in {"house", "gate", "court"}:
        span = min(width * .25, rng.uniform(.64, .86) if survey else rng.uniform(.8, 1.27))
        if "slot" in bay:
            door = max(left + span, min(edge - span, (bay["slot"] - .5) * width))
        else:
            door = rng.uniform(-.61, .61) * (edge - span)
        door_tone = rng.choice([wood, metal, "566b63"])
        if survey:
            door_tone = "b4aea0" if survey == (233, 37) else tint(bay["paint"], 1.43)
            mullion = "d1cbb9" if upper in {"grille", "tile", "balcony"} else "9b8c77"
            glass = tint(bay["paint"], .86)
            paint = tint(wall, .90)
        panel(left, edge, .1, lintel, back + .02, paint)
        panel(door - span, door + span, .1, lintel - .17, back + .045, door_tone, False)
        panel(door - span * .88, door + span * .88, .64, lintel - .3, back + .07, "343c3d")
        post(door, .1, lintel - .17, back + .10, mullion)
        panel(door - span, door + span, 2.08, 2.17, back + .12, mullion)
        if survey:
            for step in range(1, 8):
                post(door - span * .88 + span * .22 * step, .64, lintel - .30, back + .098, mullion, .029)
            panel(door - span, door + span, 1.27, 1.328, back + .11, mullion)
            panel(door + .08, door + .15, 1.0, 1.31, back + .14, "cba76b")
        for a, b in [(left + .25, door - span - .19), (door + span + .19, edge - .25)]:
            if b - a > .54:
                panel(a, b, .8, lintel - .32, back + .08, glass)
                for j in range(1, 4 if rich else 2):
                    post(a + (b - a) * j / (4 if rich else 2), .8, lintel - .32, back + .11, mullion)
                if survey:
                    count = max(3, round((b - a) * 4.3))
                    for k in range(1, count):
                        post(a + (b - a) * k / count, .76, lintel - .29, back + .19, mullion, .03)
                    for y in (.76, 1.36, 2.08, lintel - .29):
                        panel(a, b, y, y + .058, back + .21, mullion)
                    shelf(a - .06, b + .06, back + .01, back + .25, .75, "beb7a6")
                elif residential and b - a >= .82 and rng.random() < .61:
                    rails = max(4, round((b - a) / .24))
                    projection = min(-.02, back + .41)
                    shelf(a - .065, b + .065, back + .05, projection, .8, metal)
                    shelf(a - .065, b + .065, back + .05, projection, lintel - .28, metal, tilt=-.08)
                    for y in (.82, 1.35, lintel - .44):
                        panel(a, b, y, y + .043, projection, metal)
                    for j in range(rails + 1):
                        post(a + (b - a) * j / rails, .8, lintel - .36, projection, metal, .033)
        if residential:
            hand = door + (.13 if door > 0 else -.13)
            post(hand, .96, 1.39, back + .16, "c1b69e", .054)
            if width >= 4.3 and rng.random() < .52:
                u = left - pier * .5 if door > 0 else edge + pier * .5
                block(u - .115, u + .115, 1.01, 1.34, .01, .13, metal)
                panel(u - .087, u + .087, 1.24, 1.28, .146, "3f4543")
                panel(u - .08, u + .08, 1.07, 1.12, .146, "d6c0a5")
        if rich and (survey in {(206, 91), (225, 85)} if survey else rng.random() < .35) and lintel > 2.63:
            for x in (door - span, door + span):
                post(x, .8, 2.1, back + .14, "ac3027", .15)
            panel(door - .35, door + .35, 2.38, 2.56, back + .14, "a82b25")
            polygon([(door - .16, 1.57, back + .145), (door, 1.75, back + .145),
                     (door + .16, 1.57, back + .145), (door, 1.39, back + .145)], "bb382b")
        if front == "gate":
            if residential and rng.random() < .61:
                top_rail = rng.uniform(1.55, 2.06)
                stop = edge - rng.choice((.06, .96, 1.31))
                leaves = max(2, round((stop - left) / 1.19))
                for j in range(leaves):
                    a, b = [left + (stop - left) * i / leaves for i in (j, j + 1)]
                    panel(a, b, .14, .69, .011, wood)
                    for x in (a + .034, b - .034):
                        post(x, .09, top_rail, .06, metal, .062)
                    for i in range(1, 5):
                        post(a + i * (b - a) / 5, .66, top_rail, .056, metal, .04)
                    for y in (.13, .65, top_rail - .07):
                        panel(a, b, y, y + .07, .078, metal)
            else:
                block(left, edge, .12, .61, back * .5, .04, trim)
                for i in range(1, 10):
                    post(left + (edge - left) * i / 10, .58, 1.68, .06, metal, .065)
                panel(left, edge, 1.61, 1.69, .07, metal)
    elif front in {"shutter", "garage"}:
        shutter = rng.choice(["5790ac", "8d948d", "779791", "879cac", "9d9486"])
        if "paint" in bay:
            shutter = tint(bay["paint"], 1.25)
            if survey == (124, 289):
                shutter = "949795" if bay["index"] == 0 else "394e60"
            if survey == (106, 329):
                shutter = "656b6b"
                post(0, .1, lintel, back + .15, "3c4242", .09)
                for i in range(5):
                    post(-half + width * i / 4, height - .27, height + 1.18, .06, "514638", .063)
                panel(-half, half, height + 1.13, height + 1.20, .08, "514638")
                shelf(-half, half, .02, .44, lintel + .08, "7e8754", tilt=-.12)
                panel(-half, half, lintel - .19, lintel - .04, .44, "8c9663")
            for x in (left + .046, edge - .046):
                post(x, .13, lintel, back + .12, "948f83", .09)
        if front == "garage":
            shutter = "bbb9ab" if node == 157 else "dfcda5"
            block(-half, half, top - .34, top - .11, 0, .41, wall)
            block(-half, half, top - .11, top + .09, 0, .58, light)
            for x in (-half + pier / 2, half - pier / 2):
                block(x - .12, x + .12, 1.91, 2.27, 0, .22, "564939")
                block(x - .09, x + .09, 1.96, 2.16, .19, .28, "f5d693")
                panel(x - .17, x + .17, .52, .81, .07, "554733")
            if node in {129, 258}:
                block(-half, half, top + .09, top + .19, 0, .56, "493f38")
                post(half - .21, .90, 1.78, .11, "777368", .21)
                disc(half - .21, 1.52, .14, .063, "36373b")
        if node == 20:
            shutter = "176071"
        bottom = .68 if front == "garage" and node == 129 and not bay["secondary"] and "view" not in tags else .16
        panel(left, edge, bottom, lintel, back + .05, shutter, False)
        two_tone = front == "garage" and node in {129, 258}
        join = bottom + (lintel - bottom) * .29
        if two_tone:
            panel(left, edge, bottom, join, back + .068, "654737", False)
        if front == "garage" and node == 157:
            block(-.12, .12, .1, lintel, back + .1, .04, "83493e")
            post(0, .99, 1.68, .06, "b4302d", .15)
        ribs = 24 if front == "garage" or survey else 13 if rich else 7
        for k in range(1, ribs):
            y = bottom + (lintel - bottom) * k / ribs
            panel(left, edge, y, y + .022, back + .09, "493326" if two_tone and y < join else tint(shutter, .67))
        panel(left, edge, bottom - .055, bottom + .04, back + .11, trim)
    elif survey and front in {"carport", "hall", "workshop"}:
        shade = tint(bay["paint"], .62)
        panel(left, edge, .12, lintel - .16, back + .026, shade)
        door = edge - .84 if bay["slot"] > .5 else left + .84
        panel(door - .55, door + .55, .11, 2.22, back + .06, "7c6e60")
        panel(door - .49, door + .49, .55, 2.14, back + .08, "32383c")
        for step in range(1, 6):
            post(door - .49 + .16 * step, .55, 2.13, back + .105, metal, .035)
        for y in (.56, 1.47, 1.89, 2.17):
            panel(door - .49, door + .49, y, y + .038, back + .14, "bab4a9")
        if width > 3:
            a, b = (left + .14, door - .73) if door > 0 else (door + .73, edge - .14)
            panel(a, b, .23, 2.34, back + .05, "414449")
            for j in range(3):
                y = .31 + j * .51
                panel(a, b, y, y + .045, back + .093, metal)
                if j <= 1 and front != "hall":
                    block(a + .03, a + (b - a) * (.41 + .24 * j), y + .05, y + .44, back + .069, back + .35,
                          "88725a" if j % 2 else "637579")
        trim = "2a6f69" if survey in {(128, 147), (262, 77)} else metal
        bottom = lintel - min(.53, .12 + .40 * bay["slot"])
        panel(left, edge, bottom, lintel, -.07, trim)
        for j in range(4):
            y = bottom + j * .25 * (lintel - bottom)
            panel(left, edge, y, y + .022, -.04, tint(trim, .63))
        if survey == (128, 147) and "view" in tags:
            post(.08, bottom - .22, bottom, -.20, "c79867")
            disc(.08, bottom - .34, -.14, .19, "bb4031")
            for x in (left, edge):
                post(x, .06, lintel, .063, "9c6751", .152)
    elif front in {"carport", "hall", "workshop", "depot"}:
        panel(left, edge, .1, 1.0, back + .03, "655e54")
        panel(left + .25, left + 1.25, .1, 2.35, back + .06, wood)
        panel(left, edge, lintel - rng.uniform(.13, .68), lintel, -.05, metal)
        panel(left, edge, lintel - .12, lintel, -.015, trim)
        if rich:
            panel(left + .35, left + 1.13, .86, 2.07, back + .08, glass)
            panel(.07, edge - .22, .84, 2.13, back + .028, "536369")
            for j in range(1, 4):
                post(.07 + (edge - .29) * j / 4, .84, 2.13, back + .07, metal)
            panel(.07, edge - .22, 1.86, 1.91, back + .08, metal)
        if width > 7:
            block(-.12, .12, .1, lintel, back, -.16, paint)
        if residential and front in {"carport", "hall"}:
            west = rng.random() < .5
            fraction = rng.uniform(.21, .46)
            extent = (edge - left) * fraction
            a, b = (left + .06, left + extent) if west else (edge - extent, edge - .06)
            if rng.random() < .54:
                panel(a, b, .15, 2.15, -.24, metal)
                tinting = tint(metal, .63)
                for i in range(1, 12):
                    panel(a, b, .15 + i * .16, .19 + i * .16, -.21, tinting)
                block(a, b, 2.11, 2.24, -.36, -.11, trim)
            else:
                for i in range(6):
                    x1, x2 = a + i * (b - a) / 6, a + (i + 1) * (b - a) / 6
                    for u, v in ((x1, x2), (x2, x1)):
                        polygon([(u, .19, -.18), (u + .04, .19, -.18),
                                 (v + .04, 1.93, -.18), (v, 1.93, -.18)], metal)
                for y in (.14, .97, 1.91):
                    panel(a, b, y, y + .083, -.145, metal)
            for x in (a, b):
                post(x, .09, 2.21, -.132, trim, .083)
            step = min(.36, -back * .21)
            shelf(left + .09, edge - .09, back, back + step, .17, paint)
            panel(left + .09, edge - .09, .09, .17, back + step, trim)
        if identity and node == 163:
            for row in range(2):
                for column in range(3):
                    x = left + .49 + column * .57
                    y = 2.03 + row * .58
                    disc(x, y, back + .16, .28, "201f20")
                    disc(x, y, back + .18, .145, paint)
            panel(left + .04, left + .11, .09, lintel, .07, "ae3730")
            panel(edge - .11, edge - .04, .09, lintel, .07, "ae3730")
            block(left + .15, left + .66, .09, .86, back * .6, .02, "98362d")
            for j in range(4):
                panel(left + .21, left + .60, .22 + j * .16, .25 + j * .16, .04, light)
    else:
        frame = -recess * .75
        if survey == (147, 238):
            block(-half, half, 3.02, 4.26, -.03, .33, "b4d2dd", False)
            panel(-half, half, 3.03, 3.12, .36, "c47950")
            panel(-half, half, 4.17, 4.25, .36, "dbe4e5")
            if width < 3:
                disc(0, 3.65, .37, .43, "4592b3")
                disc(0, 3.65, .39, .29, "e3e6da")
                panel(-.46, .44, 3.53, 3.60, .41, "397c9d")
            shelf(left, edge, back, .055, .12, "b8785c")
            for j in range(1, 4):
                z = back * j / 4
                shelf(left, edge, z, z + .018, .143, "915847")
            for j in range(4):
                x = left + (edge - left) * j / 4
                shelf(x, x + .017, back, .05, .145, "915847")
            panel(left, edge, .16, 2.73, back + .07, "8c7a6a")
            panel(left, edge, 2.28, 2.80, back + .09, "464649")
            for k in range(3):
                y = .72 + .41 * k
                panel(left, edge, y, y + .08, back + .11, "dbccc1")
                for j in range(6):
                    a = left + (edge - left) * (j + .13) / 6
                    panel(a, a + (edge - left) * .09, y + .082, y + .16, back + .15, "353139")
            for x in (left, edge):
                post(x, .12, 3.0, .06, "d8bc84", .175)
                panel(x - .076, x + .076, 1.66, 2.45, .089, "52679c")
                panel(x - .081, x + .081, .39, 1.18, .089, "8a7d99")
            if width > 3:
                block(left + .09, left + 1.28, .18, 2.61, back + .24, back + .30, "312c28")
                panel(left + .15, left + 1.16, .13, 2.1, back + .33, "4a3f3c")
                block(edge - 1.19, edge - .17, .15, 1.09, back + .17, -.22, "d0bfaa")
                panel(edge - 1.15, edge - .22, .58, 1.03, -.19, "839caa")
                fixture = "scooter"
        elif front == "store":
            if identity:
                glass = {1:"686d62", 135:"565f57", 159:"393c39", 188:"587b84"}[node]
                mullion = "726e62" if node == 159 else "a8abaa"
            frame = back * .94
            door = min(1.03, edge * .43)
            panel(left, edge, .13, lintel - .10, frame, glass, False)
            panel(left, edge, 2.17, 2.29, frame + .045, mullion)
            panel(-door, door, .13, 2.17, frame + .05, tint(glass, .69))
            for a, b in [(left, -door), (door, edge)]:
                panel(a, b, .09, .57, frame + .057, trim)
                if rich:
                    reflection(a, b, .59, 2.16, frame + .06, glass)
                    panel(a, b, 1.06, 1.13, frame + .10, "dee3da")
                    if node != 159 and rng.random() < .67:
                        panel(a + .07, a + (b - a) * .43, 1.31, 1.81, frame + .11, rng.choice(["b26839", "b8b7a0", "8e4439", "ccc584"]))
            for x in (-door, 0, door):
                post(x, .13, lintel, frame + .12, mullion, .064)
            if rich:
                for x in (-.12, .12):
                    post(x, .76, 1.4, frame + .17, "c6bfb4", .048)
            if identity:
                panel(-door, door, 1.85, 2.16, frame + .15, "c97545" if node == 159 else "cdcdc1")
                if node == 159:
                    for x in (left, edge):
                        block(x - .125, x + .125, .09, lintel, back, .08, "332f2e")
                    for j in range(1, 11):
                        post(left + (edge - left) * j / 11, .14, lintel - .11, frame + .062, "817362", .044)
                    for y in (lintel - .53, lintel - .25):
                        block(left, edge, y, y + .082, back + .11, .26, "c5b190")
                    block(left + .19, -door - .24, .38, .49, back * .64, -.12, "352f2b")
                    for x in (left + .27, -door - .32):
                        post(x, .09, .38, -.19, "332f2b", .08)
                    for i in range(3):
                        for j in range(6):
                            x = door + .16 + j * .19
                            panel(x, x + .123, 1.16 + i * .16, 1.26 + i * .16, frame + .15, "cf765e")
                elif node == 1:
                    for x in (left + .05, -door - .065):
                        post(x, .09, 1.77, -.09, metal, .07)
                    for j in range(3):
                        shelf(left + .07, -door - .06, back * .92, -.08, .47 + j * .39, light)
                        panel(left + .07, -door - .06, .43 + j * .39, .5 + j * .39, -.08, metal)
                        for k in range(6):
                            a = left + .1 + k * (-door - left - .24) / 6
                            block(a, a + .12, .50 + j * .39, rng.uniform(.67, .85) + j * .39, -.36, -.17,
                                  rng.choice(["cb4842", "eee1bf", "8fa557", "b1a365", "527ea3"]))
                elif node == 188:
                    panel(left, edge, .12, .49, frame + .14, "569bbb")
                    for x in (-door - .52, door + .52):
                        post(x, .13, 2.18, frame + .155, "a7aaa0", .07)
                    block(edge - .7, edge - .13, .09, .82, back * .5, -.07, "477960")
                    for j in range(3):
                        panel(edge - .66, edge - .17, .18 + j * .24, .24 + j * .24, -.04, "c3c8a1")
                else:
                    for i in range(3):
                        a = left + .15 + (i / 3) * (-door - left - .32)
                        b = a + (-door - left - .32) / 3 - .052
                        panel(a, b, .59, 2.1, frame + .15, ("548a41", "ab655b", "3a7655")[i])
                        disc((a + b) / 2, 1.54, frame + .18, .21, "dfc1a0")
                        panel(a + .068, b - .068, .82, .88, frame + .187, "e7e8db")
                if node != 159:
                    panel(left, edge, lintel - .57, lintel - .31, frame + .13, light)
                for k in range(6):
                    x = left + (edge - left) * k / 6
                    post(x, 2.25, lintel, frame + .17, metal, .061)
                if node == 135:
                    for x in (left + .07, edge - .08):
                        post(x, .09, 1.02, .15, "73767b", .052)
                    for a, b in ((left + .07, -door), (door, edge - .08)):
                        for y in (.62, .95):
                            panel(a, b, y, y + .053, .15, "73767b")
                        for x in (a, b):
                            post(x, .09, 1.02, .17, "74797c")
                    block(-door, door, .045, .15, back, .21, "aaa392")
        elif rich and front != "shrine":
            panel(left, edge, .10, .43, back + .024, wood)
            for x in (left + .04, edge - .04):
                post(x, .1, lintel, -.12, mullion, .095)
            rack = edge - (edge - left) * (.26 + .24 * bay["slot"]) if survey else .07
            panel(rack, edge - .16, .81, 2.12, back + .06, "595450")
            for j in range(3):
                y = .91 + j * .40
                panel(rack, edge - .16, y, y + .045, back + .093, metal)
                for k in range(3):
                    a = rack + .05 + k * (edge - rack - .23) / 3
                    panel(a, a + (edge - rack - .20) * .27, y + .055, y + rng.uniform(.16, .34), back + .11,
                          rng.choice(["d8bc72", "c4634d", "a5be9b", "946053", "b1a185", "e3dbc3"]))
        if front == "counter":
            block(left, edge - .55, .1, 1.19, back, .04, "94918a")
            shelf(left, edge - .55, back, .18, 1.23, "c2b698")
            for k in range(5):
                a = left + .12 + k * (width - 1.36) / 5
                block(a, a + .51, 1.23, 1.6, -.22, .04, "c9c4b5" if k % 2 else "59849b")
            block(left, edge - .55, 2.28, 2.43, back, .02, "694731")
            for x in (left + .07, edge - .62):
                post(x, 1.18, 2.43, .061, "848679", .08)
            block(-half, half, top - .96, top - .85, 0, .46, "d9ad62")
        if front in {"display", "market", "food"}:
            bench = rng.choice([wood, metal, "967555", "52696b"])
            block(left + .08, left + .56 * (edge - left), .12, .97, frame, min(clearance, .10), bench)
            if rich:
                panel(left + .12, left + .55 * (edge - left), .43, .86, min(clearance, .10) + .018, "324a53")
                if front == "food":
                    panel(left + .16, left + .51 * (edge - left), .54, .61, min(clearance, .10) + .04, metal)
                    for j in range(5):
                        x = left + .21 + j * (edge - left) * .095
                        panel(x, x + .083, .61, .79, min(clearance, .10) + .06, rng.choice(["f1e2a1", "bc7151", "af473a"]))
        if front == "shrine":
            deep = back * .55
            panel(left, edge, .10, lintel, back + .018, "451f1f")
            shelf(left, edge, back, .024, .109, "8b392b")
            for x in (left + .16, edge - .16):
                block(x - .12, x + .12, .10, lintel, -.13, .11, "b38947")
                post(x, .64, lintel - .53, .139, "852328", .143)
                panel(x - .13, x + .13, .32, .40, .15, "f5bb56")
                panel(x - .13, x + .13, lintel - .42, lintel - .32, .15, "f5bb56")
            for x in (-.89, .89):
                block(x - .1, x + .1, .09, .97, deep, .04, "864028")
                post(x, 1.24, 1.92, deep, "ffd15d", .082)
                disc(x, 1.98, deep + .06, .1, "f7bd3a")
            block(-1.13, 1.13, .84, 1.02, back * .84, .14, "8e3220")
            panel(-1.13, 1.13, .97, 1.04, .16, "e4bb62")
            block(-.68, .68, 1.04, 1.30, back * .9, deep, "a43d27")
            panel(-.72, .72, 1.28, 1.35, deep + .04, "d4a04c")
            panel(-.24, .24, 1.37, 2.41, back + .21, "dca640")
            for sign in (-1, 1):
                x = sign * .77
                panel(x - .32, x + .32, 1.32, 2.54, back + .057, "77322a")
                panel(x - .29, x + .29, 1.37, 2.49, back + .086, "bc9449")
                panel(x - .25, x + .25, 1.41, 2.45, back + .11, "633124")
                for k in range(5):
                    post(x - .2 + .10 * k, 1.41, 2.46, back + .133, "aa733b", .028)
            for i in (-1, 0, 1):
                block(i * .45 - .12, i * .45 + .12, 1.3, 1.52, deep - .14, deep + .08, "b18241")
            block(-half, half, lintel - .15, top - .05, 0, .18, "672421")
            panel(-half, half, top - .14, top - .07, .20, "e3b953")
            if node == 36 and width > 5:
                x = edge - .94

                def rim(angle, radius, y):
                    return (x + radius * math.cos(angle), y, deep + radius * math.sin(angle))

                for i in range(8):
                    a, b = i * math.pi / 4, (i + 1) * math.pi / 4
                    polygon([rim(a, .46, .11), rim(b, .46, .11), rim(b, .46, 1.17), rim(a, .46, 1.17)], "9c7747")
                    polygon([rim(a, .65, 1.17), rim(b, .65, 1.17), rim(b, .14, 1.53), rim(a, .14, 1.53)], "a8a197")
                block(x - .11, x + .11, 1.5, 2.63, deep - .11, deep + .11, "817b6c")
                polygon([(x - .11, 2.62, deep + .1), (x + .11, 2.62, deep + .1), (edge, 3.18, deep + .1), (edge, 3.41, deep + .1)], "a1998d")
                block(-half, half, 3.64, 4.59, .04, .235, "6a3831")
                for y in (3.79, 4.48):
                    panel(-half, half, y, y + .05, .264, "a87c52")
                for x in (left + .14, edge - .13):
                    block(x - .13, x + .13, .18, 3.54, .04, .277, "bf8d42")
                    post(x - .068, .24, 3.37, .29, "ddaa50", .067)
                    panel(x - .18, x + .18, 2.91, 3.07, .303, "c49855")
                panel(left + .64, edge - .66, 2.58, 2.98, .12, "312c31")
                for y in (2.6, 2.93):
                    panel(left + .65, edge - .67, y, y + .026, .14, "986f55")
                for k in range(3):
                    x = left + .79 + k * 1.14
                    shelf(x - .27, x + .27, .03, .55, 3.03, "c9c7ae")
            elif node == 157:
                for i in range(1, 10):
                    y = top - .74 + i * .08
                    panel(-half, half, y, y + .021, .25, "8f4b50")
                block(-half * .58, half * .58, top - .96, top - .77, -.03, .19, "35282e")
                for k in range(16):
                    post(left + k * (edge - left) / 15, .09, .91, .22, "afb6b7", .036)
                panel(left, edge, .86, .925, .235, "c4c4b9")
                shelf(-1.54, 1.54, deep - .17, .15, 2.24, "a34235", tilt=-.17)
                panel(-1.54, 1.54, 2.02, 2.1, .17, "cfa44d")
                for x in (-1.34, 1.34):
                    post(x, .10, 2.1, .10, "ba8759", .08)
    if levels > 1:
        panel(-half, half, top, height, 0, wall, False, arcade)
        story = (height - top) / (levels - 1)
        count = 1 if width < 4.5 or upper in {"ribbon", "glass", "balcony", "rail", "grille"} else rng.choice([2, 2, 3])
        if upper == "bank":
            count = max(1, round(width / 1.55))
        elif upper == "masonry":
            count = max(1, round(width / 4))
        color = tint(glass, rng.uniform(.85, 1.23))
        for floor in range(levels - 1):
            y = top + floor * story
            bottom = y + story * (.15 if upper == "glass" else .29)
            cap = y + story * (.94 if upper == "glass" else .86)
            if upper in {"plain", "shed", "small"}:
                bottom += .34
                cap -= .14
            for k in range(count):
                center = (k + .5) * width / count - half
                radius = width / count * (.24 if upper in {"plain", "small", "shed"} else .42)
                a, b = center - radius, center + radius
                if upper == "bank":
                    a, b = center - .41, center + .41
                    panel(a, b, y + .21, cap + .14, .04, "34313d")
                    block(a - .27, a - .061, y, y + story, .01, .23, "a3334e")
                    for x in (a, center, b):
                        post(x, y + .21, cap + .14, .08, "c4b4a4")
                    for step in range(4):
                        bar = y + .21 + (cap - y - .07) * step / 3
                        panel(a, b, bar, bar + .044, .10, "c4b4a4")
                    continue
                if upper == "masonry":
                    bottom, cap = y + story * .38, y + story * .70
                    a, b = center - .79, center + .79
                    for t in range(1, 8):
                        post(a + (b - a) * t / 8, bottom, cap, .11, "d8d1c1", .048)
                    panel(a, b, bottom + .38, bottom + .43, .117, "e1d8c7")
                if upper == "bakery":
                    block(a - .09, b + .09, cap, cap + .12, 0, .34, "a2523d")
                    for x in (a, b):
                        post(x, y, y + story, .026, paint, .045)
                panel(a, b, bottom, cap, .034, color, False)
                panel(a, b, cap - .13, cap, .06, "303e43")
                n = 4 if count == 1 and width > 5 else 2
                for i in range(1, n):
                    post(a + (b - a) * i / n, bottom, cap, .082, mullion)
                if rich:
                    panel(a, b, bottom, bottom + .07, .087, light)
                    panel(a, b, cap - .44, cap - .39, .085, mullion)
                    post(a, bottom, cap, .08, mullion, .08)
                    post(b, bottom, cap, .08, mullion, .08)
                    if rng.random() < .72:
                        reflection(a, b, bottom + .08, cap - .15, .052, color)
                    elif upper not in {"balcony", "rail", "grille"}:
                        panel(a + .04, a + (b - a) * .38, bottom + .06, cap - .15, .052, tint(wall, .72))
                    if floor == 0 and k == 0 and upper not in {"glass", "ribbon"}:
                        for j in range(3):
                            x = rng.uniform(a, b)
                            depth = rng.uniform(.08, .39)
                            polygon([(x, bottom - .01, .022), (x + .055, bottom - .01, .022),
                                     (x + .021, bottom - depth, .022)], tint(wall, .81))
                if node == 40 and view == 294:
                    block(-half, left, y, y + story, 0, .41, "dcd8c9")
                    block(edge, half, y, y + story, 0, .41, "dcd8c9")
                if upper == "arch":
                    arch(a, b, cap, .53, .13, light)
            if upper in {"balcony", "rail", "grille"}:
                z = .28 if upper == "grille" else min(.87, clearance + .34)
                base = bottom - .29
                block(left, edge, base - .15, base + (.48 if upper == "balcony" else .04), 0, z, light)
                rail = cap if upper == "grille" else base + .94
                if residential and upper == "balcony" and rng.random() < .54:
                    color_band = tint(wall, .76)
                    panel(left, edge, base + .12, base + .33, z + .026, color_band)
                    for x in (left + .12, edge - .12):
                        block(x - .13, x + .13, base, y + story, z - .28, z + .057, wall)
                    shelf(left, edge, 0, z + .14, y + story - .097, trim)
                    panel(left, edge, y + story - .097, y + story + .033, z + .14, light)
                if front == "garage" and node in {129, 258}:
                    trim, mullion = "423c36", "484543"
                    for x in (-half, edge):
                        block(x, x + pier, y + .17, y + story, 0, z, "8d8076")
                        for k in range(1, 8):
                            line = y + k * story / 8
                            panel(x, x + pier, line, line + .022, z + .02, "6d665e")
                    panel(left, edge, base + .36, base + .42, z + .06, trim)
                panel(left, edge, rail - .085, rail, z, trim)
                gaps = rng.choice([5, 6, 8]) if rich else 3
                if residential and upper == "grille":
                    gaps = round((edge - left) / rng.uniform(.25, .37))
                    for h in (base + .34, rail - .48):
                        panel(left, edge, h, h + .046, z + .04, metal)
                for k in range(gaps + 1):
                    post(left + (edge - left) * k / gaps, base, rail, z + .025, mullion, .06)
                if rich:
                    side(left, .02, z, rail - .09, rail, trim)
                    side(edge, z, .02, rail - .09, rail, trim)
                if tags["road"] == "大仁路":
                    panel(left, edge, y + .14, y + .36, .083, "914537")
                    panel(left, edge, base + .47, base + .53, z + .06, light)
                    for k in range(gaps):
                        post(left + (edge - left) * (k + .5) / gaps, base, rail, z + .025, light, .053)
            elif rich or upper in {"glass", "ribbon"}:
                block(-half, half, y + .04, y + .20, 0, .15, paint)
        if rich:
            block(-half, half, height - .12, height + .05, -.07, .19, light)
    if identity or cover == "fascia":
        y0 = top - band_height + .03
        z = .22
        band = accent if accent != "-" else "e8e3dc"
        block(-half, half, y0, top + .05, -.02, z, band, False)
        if rich:
            panel(-half, half, y0, y0 + .065, z + .018, trim)
            panel(-half, half, top - .03, top + .05, z + .018, light)
        if identity:
            bay["sign"] = point(-half, z + .035), point(half, z + .035), y0, top + .05
    elif cover in {"awning", "stripe"}:
        reach = min(rng.uniform(.9, 1.55), clearance + .94)
        start = min(top, 3.62)
        drop = rng.uniform(.28, .54)
        scallop = node in {20, 108, 148, 179, 245} or survey in {(127, 136), (241, 137), (241, 317), (250, 181)}
        if scallop:
            reach, drop = 1.58, .58
            if survey:
                accent = tint(accent, 1.23)
        if node == 36 and front == "shrine":
            start, reach, drop, scallop = 3.71, 1.04, .36, True
        elif tags["id"].startswith("36-225-"):
            start, reach, drop = 3.58, .92, .35
        if tags["id"] in XIAHENG_AWNINGS:
            accent, drop = XIAHENG_AWNINGS[tags["id"]]
            start, reach = 3.35, 1.66
            for u in (left, edge):
                block(u - .042, u + .042, .08, start - drop, reach - .21, reach - .132, "675f55")
                polygon([(u, 2.22, reach - .16), (u, 2.31, reach - .16),
                         (u, start - .18, .32), (u, start - .26, .32)], "837c6d")
            for depth in (.22, reach - .19):
                y = start - .10 - drop * depth / reach
                panel(-half, half, y, y + .07, depth, "62594e")
            for i in range(6):
                u = -half + (i + .5) * width / 6
                shelf(u - .033, u + .033, 0, reach, start + .014, "958d81", tilt=-drop)
            shelf(left, edge, .4, 1.15, .76, "8f7860")
            panel(left, edge, .62, .75, 1.15, "67553e")
            for u in (left + .12, edge - .12):
                post(u, .09, .74, 1.07, "58493a", .08)
            for k in range(3):
                a = left + .29 + k * .96
                block(a, a + .87, .761, 1.05 - .046 * k, .53, 1.08, ("91734f", "627260", "ad956f")[k])
        stripes = 10 if cover == "stripe" else 1
        for k in range(stripes):
            tone = accent if k % 2 == 0 else "f1e1bc"
            a = -half + width * k / stripes
            b = -half + width * (k + 1) / stripes
            shelf(a, b, -.02, reach, start, tone, False, -drop)
            panel(a, b, start - drop - .19, start - drop, reach, tone, False)
        if rich:
            skirt = start - drop - .19
            if node == 36 and front == "shrine":
                for k in range(10):
                    a = -half + k * width / 10
                    b = a + width / 10
                    polygon([(a, skirt, reach - .013), (a + .08, skirt - .134, reach - .013),
                             (b - .08, skirt - .134, reach - .013), (b, skirt, reach - .013)], "d4cfb6")
                for i in range(7):
                    x = left + .31 + (edge - left - .62) * i / 6
                    post(x, 4.23, 4.86, .22, "976438", .029)
                    disc(x, 4.52, .34, .14, "c33c2b")
                    panel(x - .064, x + .064, 4.335, 4.39, .36, "c59949")
            for x in (-half + .16, half - .16):
                polygon([(x, start - .67, 0), (x, start - .61, 0), (x, start - drop, reach), (x, start - drop - .06, reach)], "77756a")
            if scallop or upper == "bakery":
                for k in range(10):
                    a = -half + width * k / 10
                    b = a + width / 10
                    color = accent if stripes == 1 or k % 2 == 0 else "f1e1bc"
                    polygon([(a, skirt, reach), (a + .08, skirt - .09, reach), (b - .08, skirt - .09, reach), (b, skirt, reach)], color)
            else:
                panel(-half, half, skirt, skirt + .033, reach + .017, light)
            if node == 20 and front == "clothing":
                block(-half, half, start + .15, start + .94, 0, .23, "304e84")
    if rich or retail:
        if front in {"display", "market", "food", "workshop", "clothing"} and not identity:
            start = left + .16
            end = left + (edge - left) * .55
            depth = min(clearance, .10)
            if upper == "bakery":
                for j in range(4):
                    y = .93 + .27 * j
                    block(start, end, y, y + .052, back * .75, .08, "876242")
                    for k in range(4):
                        x = start + (k + .5) * (end - start) / 4
                        r = min(.16, (end - start) / 10)
                        polygon([(x - r, y + .054, .05), (x - r * .63, y + .17, -.01),
                                 (x + r * .63, y + .17, -.01), (x + r, y + .054, .05)], "dfac55")
                for x in (start, end):
                    post(x, .86, 1.88, .12, "473224", .064)
            elif front == "clothing" or fixture == "rack":
                rail = 1.93
                panel(start, end, rail, rail + .06, depth, metal)
                for x in (start, end):
                    post(x, .09, rail + .06, depth, metal)
                    shelf(x - .04, x + .04, back * .45, depth + .09, .12, metal)
                for k in range(5):
                    x = start + (end - start) * (.1 + k / 5)
                    s = min(.2, (end - start) / 13)
                    cloth = rng.choice(["dca955", "983e3e", "606597", "ceb4ad", "bedcdb", "d9d2bf"])
                    post(x, 1.71, rail, depth, "ac9e88", .025)
                    hem = rng.uniform(.79, 1.17)
                    polygon([(x - s, hem, depth), (x - s * .64, 1.73, depth), (x + s * .64, 1.73, depth), (x + s, hem, depth)], cloth)
                    polygon([(x - s * 1.22, 1.55, depth + .07), (x, 1.79, depth + .04), (x + s * 1.22, 1.55, depth + .07)], tint(cloth, .92))
                    panel(x - s * .75, x + s * .75, 1.28, 1.32, depth + .066, tint(cloth, .72))
            elif front == "market":
                for k in range(3):
                    a, b = start + (end - start) * k / 3, start + (end - start) * (k + 1) / 3
                    block(a, b - .045, .95, 1.18, back * .48, depth + .04, rng.choice(["779e5e", "d28a35", "356788"]))
                    produce = rng.choice(["659a37", "89ab48", "cc542b", "eeaa36"])
                    for j in range(3):
                        x = a + .04 + j * (b - a - .1) / 3
                        z = depth - .04
                        point_y = rng.uniform(1.29, 1.47)
                        peak = (x + (b - a) / 7, point_y, z - .12)
                        polygon([(x, 1.18, z), peak, (x + (b - a) / 3, 1.18, z)], produce)
                        polygon([(x, 1.18, z), (x, 1.18, z - .22), peak], tint(produce, .75))
                        polygon([peak, (x, 1.18, z - .22), (x + (b - a) / 3, 1.18, z - .22), (x + (b - a) / 3, 1.18, z)], tint(produce, 1.07))
            else:
                if front == "workshop":
                    block(start, end, .1, 1.08, back * .64, back * .21, wood)
                if survey:
                    end = start + (end - start) * (.53 + .14 * bay["slot"])
                panel(start, end, 1.08, 1.88, back * .57, "474645")
                for j in range(2):
                    y = 1.1 + j * .39
                    panel(start, end, y, y + .06, back * .38, metal)
                    for k in range(4):
                        x = start + (end - start) * (.04 + k * .25)
                        panel(x, x + .17 * (end - start), y + .06, y + rng.uniform(.19, .34),
                              back * .41, rng.choice(["bd6a4e", "e0cd74", "5e8585", "bc6a6b", "ddd9bc"]))
        if fixture == "cooler" and levels > 1:
            x = edge - .55
            y = top + .32
            block(x - .43, x + .43, y, y + .52, 0, .33, "c4c1b5")
            disc(x - .14, y + .26, .35, .205, "505859")
            for j in range(3):
                panel(x - .33, x + .05, y + .15 + .10 * j, y + .175 + .10 * j, .375, "999993")
        if fixture == "plants" or front in {"house", "court"} and rich:
            x = edge - min(.36, (edge - left) * .22)
            deep = back * .32
            block(x - .2, x + .2, .09, .49, deep - .17, min(deep + .18, clearance), rng.choice(["885744", "ae7051", "6f7e7c"]))
            for j, (u, v) in enumerate([(.41, .88), (-.33, .78), (.04, 1.23)]):
                p = point(x, deep)
                q = point(x + u, deep + .11 * j)
                r = point(x + .22, deep - .06)
                world.face([(p.real, .44, p.imag), (q.real, v, q.imag), (r.real, .47, r.imag)], ["598141", "73904a", "426638"][j], detail=True)
            if rich:
                shelf(x - .23, x + .23, deep - .22, deep + .22, .5, "79583b")
                for j in range(4):
                    theta = 1.5 * j
                    a, z = math.sin(theta) * .34, math.cos(theta) * .27
                    polygon([(x, .5, deep), (x + a, .71, deep + z), (x + z * .25, .84, deep - a * .4)],
                            rng.choice(["4e7c47", "788e48", "548049"]))
        if fixture == "stand":
            x = left + .54
            block(x - .35, x + .35, .18, 1.19, -.26, .05, "b3bcd0")
            panel(x - .28, x + .28, .38, 1.1, .08, "588db2")
            block(x - .4, x + .4, .1, .22, -.28, .11, "555759")
        if fixture in {"table", "stool"} and width > 4:
            x = edge - .68
            block(x - .43, x + .43, .71, .79, back * .57, .13, "926340")
            for leg in (x - .33, x + .33):
                post(leg, .09, .74, .02, "503e36", .07)
            if fixture == "stool":
                block(x - .98, x - .62, .08, .48, back * .32, .13, "b3372f")
        if (fixture == "scooter" or identity and node in {1, 163, 188}) and width > 3.6:
            x = edge - 1.06
            z = min(.11, clearance)
            for hub in (x - .55, x + .55):
                disc(hub, .33, z, .24, "24272c")
                disc(hub, .33, z + .022, .134, "8d9293")
                disc(hub, .33, z + .045, .048, "333337")
            body = rng.choice(["a23933", "3e637d", "725d71", "cbc5b7", "363d48"])
            polygon([(x - .77, .62, z + .04), (x - .73, .80, z + .05), (x - .05, .74, z + .04), (x + .10, .43, z + .06)], body)
            polygon([(x - .77, .62, z + .04), (x + .10, .43, z + .06), (x - .35, .42, z + .05)], tint(body, .65))
            block(x - .7, x - .05, .73, .84, z - .32, z + .06, "39353b")
            panel(x - .73, x - .62, .62, .73, z + .07, "d83828")
            panel(x - .21, x + .46, .37, .46, z + .07, body)
            polygon([(x + .27, .42, z + .08), (x + .35, 1.05, z + .02), (x + .56, .91, z + .05), (x + .50, .47, z + .09)], body)
            polygon([(x + .35, 1.05, z + .02), (x + .35, 1.05, z - .29), (x + .56, .91, z - .27), (x + .56, .91, z + .05)], tint(body, 1.15))
            panel(x + .23, x + .52, 1.02, 1.11, z + .12, "303337")
            disc(x + .46, 1.071, z + .135, .073, "fff0be")
            post(x + .27, 1.10, 1.29, z + .13, "565450", .026)
            disc(x + .27, 1.29, z + .15, .052, "666667")
        if fixture == "lantern" or front == "shrine":
            lanterns = (left + .55, edge - .55)
            if front == "porch":
                lanterns = (0,)
            if survey == (148, 58):
                lanterns = [.52 + .72 * k for k in range(4)]
            for x in lanterns:
                y = lintel - (.83 if survey == (148, 58) else .43)
                post(x, y - .43, lintel, .075, "d5ac5d", .044)
                for k in range(6):
                    a, b = math.pi * k / 3, math.pi * (k + 1) / 3
                    top_edge = (x + .14 * math.cos(a), y + .24, .14 * math.sin(a))
                    bottom_edge = (x + .14 * math.cos(b), y - .24, .14 * math.sin(b))
                    mid = (x + .23 * math.cos(a), y, .23 * math.sin(a))
                    next_mid = (x + .23 * math.cos(b), y, .23 * math.sin(b))
                    polygon([top_edge, (x + .14 * math.cos(b), y + .24, .14 * math.sin(b)), next_mid, mid], "c04129")
                    polygon([mid, next_mid, bottom_edge, (x + .14 * math.cos(a), y - .24, .14 * math.sin(a))], "9e2419")
                panel(x - .13, x + .13, y - .30, y - .23, .10, "ddad48")
        if front == "depot":
            for x in (-width * .29, width * .29):
                block(x - .87, x + .87, .23, 2.15, back * .78, .12, "b1432a")
                panel(x - .78, x + .78, 1.31, 2.02, .15, "425363")
                panel(x - .8, x + .8, .65, .89, .15, "eddbc1")
