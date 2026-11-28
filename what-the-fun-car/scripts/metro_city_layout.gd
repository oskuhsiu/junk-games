extends RefCounted

const AVENUE_COORDS: Array[float] = [-180.0, -60.0, 60.0, 180.0]
const BOULEVARD_HALF := 11.0
const OUTER_HALF := 9.0
const BOULEVARD_WALK := 5.0
const OUTER_WALK := 4.5
const ALLEY_HALF := 3.8
const ALLEY_MARGIN := 1.2
const ALLEY_CLEAR := 5.0
const HALF_EXTENT := 246.0
const BARRIER_LIMIT := 238.0
const WRECK_OBSTACLE_MASK := 4
const VIADUCT_Z := -204.0
const VIADUCT_Y := 10.6

const SPAWN := Vector3(62.4, 0.76, 112.0)
const AIRFIELD_SPAWN := Vector3(-60.0, 0.76, 152.0)
const PLAZA_LOOKOUT := Vector3(-24.0, 0.0, 24.0)
const BOUNDS := Rect2(-HALF_EXTENT, -HALF_EXTENT, HALF_EXTENT * 2.0, HALF_EXTENT * 2.0)

const BLOCK_MIDS: Array[float] = [-121.25, 0.0, 121.25]

const STORE_SIGNS := [
	"METRO CAFE", "RAMEN BAR", "CITY BOOKS", "ARCADE 24H", "BAKERY",
	"GRAND HOTEL", "CINEMA", "FRESH MART", "TECH HUB", "NOODLE HOUSE",
	"ROASTERY", "VINYL SHOP", "DELI & SUBS", "TAILOR", "PIZZA CO.",
	"FLOWER BAR", "ESPRESSO", "BISTRO", "PHARMACY", "STATIONERY"
]

const ALLEY_SIGNS := [
	"RAMEN", "24H", "BAR", "ARCADE", "CAFE", "JAZZ", "GYOZA", "BOOKS", "STUDIO", "NOODLES"
]

static var _cached_blocks: Array[Dictionary] = []
static var _cached_alleys: Array[Dictionary] = []
static var _cached_buildings: Array[Dictionary] = []
static var _cached_parking: Array[Dictionary] = []
static var _cached_traffic_loops: Array[Dictionary] = []
static var _cached_ped_loops: Array[Dictionary] = []


static func avenue_half(coord: float) -> float:
	return BOULEVARD_HALF if absf(coord) < 100.0 else OUTER_HALF


static func walk_width(coord: float) -> float:
	return BOULEVARD_WALK if absf(coord) < 100.0 else OUTER_WALK


static func outer_walk_edge(coord: float) -> float:
	return avenue_half(coord) + walk_width(coord)


static func lane_offset(coord: float) -> float:
	return 5.6 if absf(coord) < 100.0 else 3.6


static func parking_offset(coord: float) -> float:
	return 9.3 if absf(coord) < 100.0 else 7.3


static func district_at(point: Vector2) -> String:
	if point.y < -150.0 or (point.x > 140.0 and point.y < -40.0):
		return "Transit Quarter"
	if absf(point.x) < 76.0 and absf(point.y) < 76.0:
		return "Financial Core"
	if point.x < -50.0 and point.y < 10.0:
		return "Uptown Park"
	if point.x < 10.0 and point.y >= 10.0:
		return "Old Town Alleys"
	return "Midtown Strip"


static func inner_blocks() -> Array[Dictionary]:
	if not _cached_blocks.is_empty():
		return _cached_blocks
	for bx in range(3):
		var ax0 := AVENUE_COORDS[bx]
		var ax1 := AVENUE_COORDS[bx + 1]
		var x0 := ax0 + outer_walk_edge(ax0)
		var x1 := ax1 - outer_walk_edge(ax1)
		for bz in range(3):
			var az0 := AVENUE_COORDS[bz]
			var az1 := AVENUE_COORDS[bz + 1]
			var z0 := az0 + outer_walk_edge(az0)
			var z1 := az1 - outer_walk_edge(az1)
			var mx := (x0 + x1) * 0.5
			var mz := (z0 + z1) * 0.5
			_cached_blocks.append({
				"bx": bx - 1,
				"bz": bz - 1,
				"rect": Rect2(x0, z0, x1 - x0, z1 - z0),
				"walk_rect": Rect2(
					ax0 + avenue_half(ax0),
					az0 + avenue_half(az0),
					(ax1 - avenue_half(ax1)) - (ax0 + avenue_half(ax0)),
					(az1 - avenue_half(az1)) - (az0 + avenue_half(az0))
				),
				"mx": mx,
				"mz": mz,
				"ax0": ax0,
				"ax1": ax1,
				"az0": az0,
				"az1": az1,
			})
	return _cached_blocks


static func alleys() -> Array[Dictionary]:
	if not _cached_alleys.is_empty():
		return _cached_alleys
	for block in inner_blocks():
		var bx: int = block.bx
		var bz: int = block.bz
		var mx: float = block.mx
		var mz: float = block.mz
		var z_start: float = block.az0 + avenue_half(block.az0)
		var z_end: float = block.az1 - avenue_half(block.az1)
		var x_start: float = block.ax0 + avenue_half(block.ax0)
		var x_end: float = block.ax1 - avenue_half(block.ax1)
		var old_town := bx <= 0 and bz >= 1
		_cached_alleys.append({
			"axis": "z",
			"coord": mx,
			"start": z_start,
			"end": z_end,
			"bx": bx,
			"bz": bz,
			"cobble": old_town,
			"lanterns": old_town or (bx == 1 and bz == 0),
		})
		_cached_alleys.append({
			"axis": "x",
			"coord": mz,
			"start": x_start,
			"end": x_end,
			"bx": bx,
			"bz": bz,
			"cobble": old_town,
			"lanterns": old_town or (bx == 1 and bz == 1),
		})
	return _cached_alleys


static func buildings() -> Array[Dictionary]:
	if not _cached_buildings.is_empty():
		return _cached_buildings
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	var sign_cursor := 0

	for block in inner_blocks():
		var bx: int = block.bx
		var bz: int = block.bz
		var rect: Rect2 = block.rect
		var mx: float = block.mx
		var mz: float = block.mz
		var quadrants := [
			{"qx": 0, "qz": 0, "r": Rect2(rect.position.x, rect.position.y, (mx - ALLEY_CLEAR) - rect.position.x, (mz - ALLEY_CLEAR) - rect.position.y)},
			{"qx": 1, "qz": 0, "r": Rect2(mx + ALLEY_CLEAR, rect.position.y, rect.end.x - (mx + ALLEY_CLEAR), (mz - ALLEY_CLEAR) - rect.position.y)},
			{"qx": 0, "qz": 1, "r": Rect2(rect.position.x, mz + ALLEY_CLEAR, (mx - ALLEY_CLEAR) - rect.position.x, rect.end.y - (mz + ALLEY_CLEAR))},
			{"qx": 1, "qz": 1, "r": Rect2(mx + ALLEY_CLEAR, mz + ALLEY_CLEAR, rect.end.x - (mx + ALLEY_CLEAR), rect.end.y - (mz + ALLEY_CLEAR))},
		]
		for q in quadrants:
			var qx: int = q.qx
			var qz: int = q.qz
			var qr: Rect2 = q.r
			if bx == 0 and bz == 0 and qx == 0 and qz == 1:
				continue
			if bx == -1 and bz == -1 and qx == 1 and qz == 1:
				continue
			if bx == 0 and bz == 0 and qz == 0:
				var hero_h := 92.0 if qx == 0 else 78.0
				_cached_buildings.append({
					"center": qr.get_center(),
					"size": Vector3(qr.size.x - 1.6, hero_h, qr.size.y - 1.6),
					"style": 0 if qx == 0 else 5,
					"setback": true,
					"spire": qx == 0,
					"helipad": qx == 1,
					"water_tank": false,
					"awning": true,
					"sign": "METRO TOWER" if qx == 0 else "APEX PLAZA",
					"sign_face": 2,
					"alley_sign": ALLEY_SIGNS[sign_cursor % ALLEY_SIGNS.size()],
					"alley_face": 1 if qx == 0 else 3,
					"hero": true,
					"bx": bx,
					"bz": bz,
				})
				sign_cursor += 1
				continue
			var split_x := (bx + bz + qx + qz) % 2 == 0
			var sub_rects: Array[Rect2] = []
			if split_x:
				var ratio := rng.randf_range(0.45, 0.56)
				var cut := qr.position.x + qr.size.x * ratio
				sub_rects.append(Rect2(qr.position.x + 0.5, qr.position.y + 0.5, cut - qr.position.x - 1.2, qr.size.y - 1.0))
				sub_rects.append(Rect2(cut + 0.7, qr.position.y + 0.5, qr.end.x - cut - 1.2, qr.size.y - 1.0))
			else:
				var ratio := rng.randf_range(0.45, 0.56)
				var cut := qr.position.y + qr.size.y * ratio
				sub_rects.append(Rect2(qr.position.x + 0.5, qr.position.y + 0.5, qr.size.x - 1.0, cut - qr.position.y - 1.2))
				sub_rects.append(Rect2(qr.position.x + 0.5, cut + 0.7, qr.size.x - 1.0, qr.end.y - cut - 1.2))
			for idx in range(sub_rects.size()):
				var sr := sub_rects[idx]
				var style := _pick_style(bx, bz, rng)
				var h := _pick_height(bx, bz, style, rng)
				var street_face := _facing_avenue(bx, bz, qx, qz, split_x, idx)
				var alley_face := _facing_alley(qx, qz, split_x, idx)
				_cached_buildings.append({
					"center": sr.get_center(),
					"size": Vector3(sr.size.x, h, sr.size.y),
					"style": style,
					"setback": h >= 44.0,
					"spire": h >= 66.0 and rng.randf() < 0.45,
					"helipad": h >= 52.0 and h < 66.0 and rng.randf() < 0.28,
					"water_tank": h < 42.0 and style in [1, 2, 4] and rng.randf() < 0.55,
					"awning": h < 54.0 or style in [1, 2, 4],
					"sign": STORE_SIGNS[sign_cursor % STORE_SIGNS.size()] if rng.randf() < 0.72 else "",
					"sign_face": street_face,
					"alley_sign": ALLEY_SIGNS[(sign_cursor + idx) % ALLEY_SIGNS.size()] if alley_face >= 0 and rng.randf() < 0.62 else "",
					"alley_face": alley_face,
					"hero": false,
					"bx": bx,
					"bz": bz,
				})
				sign_cursor += 1

	_append_perimeter_buildings(rng, sign_cursor)
	_append_skyline_ring(rng)
	return _cached_buildings


static func _pick_style(bx: int, bz: int, rng: RandomNumberGenerator) -> int:
	if bx == 0 and bz == 0:
		return [0, 1, 5][rng.randi() % 3]
	if bx == -1 and bz <= 0:
		return [0, 3, 1, 5][rng.randi() % 4]
	if bx <= 0 and bz == 1:
		return [2, 4, 1, 2, 4][rng.randi() % 5]
	if bz == -1:
		return [0, 3, 5, 1][rng.randi() % 4]
	return rng.randi() % 6


static func _pick_height(bx: int, bz: int, style: int, rng: RandomNumberGenerator) -> float:
	if bx == 0 and bz == 0:
		return rng.randf_range(46.0, 74.0)
	if bx <= 0 and bz == 1:
		return rng.randf_range(16.0, 34.0)
	if style == 0 or style == 5:
		return rng.randf_range(38.0, 68.0)
	if style == 1:
		return rng.randf_range(28.0, 56.0)
	return rng.randf_range(20.0, 44.0)


static func _facing_avenue(_bx: int, _bz: int, qx: int, qz: int, split_x: bool, idx: int) -> int:
	if split_x:
		if qx == 0 and idx == 0:
			return 3
		if qx == 1 and idx == 1:
			return 1
		return 0 if qz == 0 else 2
	if qz == 0 and idx == 0:
		return 0
	if qz == 1 and idx == 1:
		return 2
	return 3 if qx == 0 else 1


static func _facing_alley(qx: int, qz: int, split_x: bool, idx: int) -> int:
	if split_x:
		if qx == 0 and idx == 1:
			return 1
		if qx == 1 and idx == 0:
			return 3
		return 2 if qz == 0 else 0
	if qz == 0 and idx == 1:
		return 2
	if qz == 1 and idx == 0:
		return 0
	return 1 if qx == 0 else 3


static func _append_perimeter_buildings(rng: RandomNumberGenerator, sign_cursor: int) -> void:
	var spans := [
		[-166.0, -76.0], [-44.0, 44.0], [76.0, 166.0]
	]
	for span in spans:
		var a: float = span[0]
		var b: float = span[1]
		var mid := (a + b) * 0.5
		var half_w := (b - a) * 0.5 - 1.4
		for seg_i in range(2):
			var c := (a + mid) * 0.5 if seg_i == 0 else (mid + b) * 0.5
			var seg_w := half_w - 0.8
			_add_perim_lot(Vector2(c, -234.0), Vector2(seg_w, 34.0), 2, rng, sign_cursor)
			sign_cursor += 1
			_add_perim_lot(Vector2(c, 222.0), Vector2(seg_w, 48.0), 0, rng, sign_cursor)
			sign_cursor += 1
			_add_perim_lot(Vector2(-222.0, c), Vector2(48.0, seg_w), 1, rng, sign_cursor)
			sign_cursor += 1
			_add_perim_lot(Vector2(222.0, c), Vector2(48.0, seg_w), 3, rng, sign_cursor)
			sign_cursor += 1

	var corners := [
		[Vector2(-222.0, -234.0), Vector2(48.0, 34.0), 2],
		[Vector2(222.0, -234.0), Vector2(48.0, 34.0), 2],
		[Vector2(-222.0, 222.0), Vector2(48.0, 48.0), 0],
		[Vector2(222.0, 222.0), Vector2(48.0, 48.0), 0],
	]
	for corner in corners:
		_add_perim_lot(corner[0], corner[1], corner[2], rng, sign_cursor)
		sign_cursor += 1


static func _add_perim_lot(center: Vector2, footprint: Vector2, face: int, rng: RandomNumberGenerator, cursor: int) -> void:
	var style := rng.randi() % 6
	var h := rng.randf_range(26.0, 62.0)
	_cached_buildings.append({
		"center": center,
		"size": Vector3(footprint.x, h, footprint.y),
		"style": style,
		"setback": h >= 44.0,
		"spire": h >= 56.0 and rng.randf() < 0.35,
		"helipad": false,
		"water_tank": h < 38.0 and rng.randf() < 0.45,
		"awning": style in [1, 2, 4],
		"sign": STORE_SIGNS[cursor % STORE_SIGNS.size()] if rng.randf() < 0.55 else "",
		"sign_face": face,
		"alley_sign": "",
		"alley_face": -1,
		"hero": false,
		"bx": 2,
		"bz": 2,
	})


static func _append_skyline_ring(rng: RandomNumberGenerator) -> void:
	for i in range(-5, 6):
		var offset := float(i) * 56.0
		for side: float in [-1.0, 1.0]:
			var h_ns := rng.randf_range(42.0, 96.0)
			var w_ns := rng.randf_range(34.0, 48.0)
			var d_ns := rng.randf_range(30.0, 44.0)
			_cached_buildings.append({
				"center": Vector2(offset, side * 288.0),
				"size": Vector3(w_ns, h_ns, d_ns),
				"style": rng.randi() % 6,
				"setback": h_ns > 64.0,
				"spire": h_ns > 78.0,
				"helipad": false,
				"water_tank": false,
				"awning": false,
				"sign": "",
				"sign_face": 0,
				"alley_sign": "",
				"alley_face": -1,
				"hero": false,
				"backdrop": true,
				"bx": 3,
				"bz": 3,
			})
			if absf(offset) < 250.0:
				var h_ew := rng.randf_range(40.0, 90.0)
				_cached_buildings.append({
					"center": Vector2(side * 288.0, offset),
					"size": Vector3(d_ns, h_ew, w_ns),
					"style": rng.randi() % 6,
					"setback": h_ew > 62.0,
					"spire": h_ew > 76.0,
					"helipad": false,
					"water_tank": false,
					"awning": false,
					"sign": "",
					"sign_face": 0,
					"alley_sign": "",
					"alley_face": -1,
					"hero": false,
					"backdrop": true,
					"bx": 3,
					"bz": 3,
				})


static func parked_spots() -> Array[Dictionary]:
	if not _cached_parking.is_empty():
		return _cached_parking
	var rng := RandomNumberGenerator.new()
	rng.seed = 88421
	var spots: Array[Dictionary] = []

	for ax in AVENUE_COORDS:
		var poff := parking_offset(ax)
		for seg in range(3):
			var z0 := AVENUE_COORDS[seg] + 28.0
			var z1 := AVENUE_COORDS[seg + 1] - 28.0
			var alley_mid := BLOCK_MIDS[seg]
			for side: float in [-1.0, 1.0]:
				var px := ax + side * poff
				var yaw := 0.0 if side > 0.0 else PI
				var z := z0 + 4.0
				while z <= z1 - 4.0:
					var near_alley := absf(z - alley_mid) < 12.5
					var near_spawn := Vector2(px, z).distance_to(Vector2(SPAWN.x, SPAWN.z)) < 18.0
					var near_air := Vector2(px, z).distance_to(Vector2(AIRFIELD_SPAWN.x, AIRFIELD_SPAWN.z)) < 22.0
					if not near_alley and not near_spawn and not near_air and rng.randf() < 0.62:
						spots.append({
							"pos": Vector3(px + rng.randf_range(-0.14, 0.14), 0.0, z),
							"yaw": yaw + rng.randf_range(-0.035, 0.035),
							"kind": rng.randi() % 5,
							"color_idx": rng.randi() % 8,
						})
					z += 9.5

	for az in AVENUE_COORDS:
		var poff := parking_offset(az)
		for seg in range(3):
			var x0 := AVENUE_COORDS[seg] + 28.0
			var x1 := AVENUE_COORDS[seg + 1] - 28.0
			var alley_mid := BLOCK_MIDS[seg]
			for side: float in [-1.0, 1.0]:
				var pz := az + side * poff
				var yaw := -PI * 0.5 if side > 0.0 else PI * 0.5
				var x := x0 + 4.0
				while x <= x1 - 4.0:
					var near_alley := absf(x - alley_mid) < 12.5
					var near_spawn := Vector2(x, pz).distance_to(Vector2(SPAWN.x, SPAWN.z)) < 18.0
					if not near_alley and not near_spawn and rng.randf() < 0.60:
						spots.append({
							"pos": Vector3(x, 0.0, pz + rng.randf_range(-0.14, 0.14)),
							"yaw": yaw + rng.randf_range(-0.035, 0.035),
							"kind": rng.randi() % 5,
							"color_idx": rng.randi() % 8,
						})
					x += 9.5

	_cached_parking = spots
	return _cached_parking


static func traffic_loops() -> Array[Dictionary]:
	if not _cached_traffic_loops.is_empty():
		return _cached_traffic_loops
	var specs := [
		{"rect": Rect2(-60.0, -60.0, 120.0, 120.0), "cw": true, "count": 4, "bus": true},
		{"rect": Rect2(-60.0, -60.0, 120.0, 120.0), "cw": false, "count": 4, "bus": false},
		{"rect": Rect2(-180.0, -180.0, 360.0, 360.0), "cw": true, "count": 6, "bus": false},
		{"rect": Rect2(-180.0, -180.0, 360.0, 360.0), "cw": false, "count": 5, "bus": false},
		{"rect": Rect2(-180.0, -60.0, 120.0, 240.0), "cw": true, "count": 3, "bus": false},
		{"rect": Rect2(60.0, -180.0, 120.0, 240.0), "cw": false, "count": 3, "bus": false},
		{"rect": Rect2(-60.0, 60.0, 240.0, 120.0), "cw": true, "count": 3, "bus": true},
	]
	for spec in specs:
		var r: Rect2 = spec.rect
		var cw: bool = spec.cw
		var loop_pts := _build_rect_lane_loop(r, cw)
		_cached_traffic_loops.append({
			"points": loop_pts,
			"count": spec.count,
			"bus": spec.bus,
			"cw": cw,
		})
	return _cached_traffic_loops


static func _build_rect_lane_loop(r: Rect2, cw: bool) -> PackedVector2Array:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var o_x0 := lane_offset(x0)
	var o_x1 := lane_offset(x1)
	var o_z0 := lane_offset(z0)
	var o_z1 := lane_offset(z1)
	var corners: Array[Vector2]
	if cw:
		corners = [
			Vector2(x0 + o_x0, z0 + o_z0),
			Vector2(x1 - o_x1, z0 + o_z0),
			Vector2(x1 - o_x1, z1 - o_z1),
			Vector2(x0 + o_x0, z1 - o_z1),
		]
	else:
		corners = [
			Vector2(x0 - o_x0, z0 - o_z0),
			Vector2(x0 - o_x0, z1 + o_z1),
			Vector2(x1 + o_x1, z1 + o_z1),
			Vector2(x1 + o_x1, z0 - o_z0),
		]
	var pts := PackedVector2Array()
	var fillet := 5.5
	for i in range(4):
		var prev := corners[posmod(i - 1, 4)]
		var curr := corners[i]
		var nxt := corners[(i + 1) % 4]
		var d_in := (curr - prev).normalized()
		var d_out := (nxt - curr).normalized()
		var p_start := curr - d_in * fillet
		var p_end := curr + d_out * fillet
		for step in range(5):
			var t := float(step) / 4.0
			pts.append(p_start.lerp(curr, t).lerp(curr.lerp(p_end, t), t))
	return pts


static func pedestrian_paths() -> Array[Dictionary]:
	if not _cached_ped_loops.is_empty():
		return _cached_ped_loops
	for block in inner_blocks():
		var wr: Rect2 = block.walk_rect
		var inset := 2.4
		var p := PackedVector2Array([
			Vector2(wr.position.x + inset, wr.position.y + inset),
			Vector2(wr.end.x - inset, wr.position.y + inset),
			Vector2(wr.end.x - inset, wr.end.y - inset),
			Vector2(wr.position.x + inset, wr.end.y - inset),
		])
		_cached_ped_loops.append({
			"kind": "sidewalk",
			"points": p,
			"count": 4 if (absi(block.bx) + absi(block.bz) <= 1) else 3,
		})
	for ix in range(4):
		for iz in range(4):
			var cx := AVENUE_COORDS[ix]
			var cz := AVENUE_COORDS[iz]
			var hw := avenue_half(cx)
			var hd := avenue_half(cz)
			var edge_x := hw + 2.4
			var edge_z := hd + 2.4
			if (ix + iz) % 2 == 0 or (ix in [1, 2] and iz in [1, 2]):
				_cached_ped_loops.append({
					"kind": "crosswalk",
					"a": Vector2(cx - edge_x, cz - hd - 2.0),
					"b": Vector2(cx + edge_x, cz - hd - 2.0),
					"ix": ix,
					"iz": iz,
					"walk_axis": "x",
					"count": 1,
				})
				_cached_ped_loops.append({
					"kind": "crosswalk",
					"a": Vector2(cx + hw + 2.0, cz - edge_z),
					"b": Vector2(cx + hw + 2.0, cz + edge_z),
					"ix": ix,
					"iz": iz,
					"walk_axis": "z",
					"count": 1,
				})
	_cached_ped_loops.append({
		"kind": "plaza",
		"points": PackedVector2Array([
			Vector2(-37.0, 12.0), Vector2(-12.0, 12.0),
			Vector2(-12.0, 37.0), Vector2(-37.0, 37.0)
		]),
		"count": 5,
	})
	_cached_ped_loops.append({
		"kind": "plaza",
		"points": PackedVector2Array([
			Vector2(-112.0, -112.0), Vector2(-82.0, -112.0),
			Vector2(-82.0, -82.0), Vector2(-112.0, -82.0)
		]),
		"count": 4,
	})
	return _cached_ped_loops


static func minimap_lines() -> Array:
	var lines: Array = []
	for coord in AVENUE_COORDS:
		lines.append(PackedVector2Array([Vector2(coord, -BARRIER_LIMIT), Vector2(coord, BARRIER_LIMIT)]))
		lines.append(PackedVector2Array([Vector2(-BARRIER_LIMIT, coord), Vector2(BARRIER_LIMIT, coord)]))
	for alley in alleys():
		if alley.axis == "z":
			lines.append(PackedVector2Array([Vector2(alley.coord, alley.start), Vector2(alley.coord, alley.end)]))
		else:
			lines.append(PackedVector2Array([Vector2(alley.start, alley.coord), Vector2(alley.end, alley.coord)]))
	return lines


static func shore_outline() -> Array:
	return [
		Vector2(-HALF_EXTENT, -HALF_EXTENT),
		Vector2(HALF_EXTENT, -HALF_EXTENT),
		Vector2(HALF_EXTENT, HALF_EXTENT),
		Vector2(-HALF_EXTENT, HALF_EXTENT),
	]
