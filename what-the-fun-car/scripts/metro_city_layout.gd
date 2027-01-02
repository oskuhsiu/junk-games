extends RefCounted

const Roads = preload("res://scripts/metro_city_roads.gd")
const Facilities = preload("res://scripts/metro_city_facilities.gd")

const HALF_EXTENT := Roads.HALF_EXTENT
const BARRIER_LIMIT := Roads.BARRIER_LIMIT
const BOUNDS := Roads.BOUNDS
const WRECK_OBSTACLE_MASK := 4
const VIADUCT_Z := Roads.VIADUCT_Z
const VIADUCT_Y := 10.6
const VIADUCT_WEST := -744.0
const VIADUCT_EAST := 920.0
const TRACK_Y := VIADUCT_Y + 0.84
const PLATFORM_LENGTH := 76.0
const PLATFORM_EDGE := 1.58
const PLATFORM_WIDTH := 4.0
const PLATFORM_HEIGHT := 0.98
const TRAIN_STOP_OFFSET := 18.0
const RAIL_ENTRY := Rect2(-22.0, -375.6, 44.0, 10.0)
const RAIL_STATIONS := [
	["west_end", "West End", -654.0],
	["uptown_park", "Uptown Park", -260.0],
	["central_terminal", "Central Terminal", 0.0],
	["museum_avenue", "Museum Avenue", 312.0],
	["east_shore", "East Shore", 820.0],
]
const LANDING_RUN := Rect2(50.0, 40.0, 20.0, 180.0)
const AIRFIELD_RUN := Rect2(-70.0, 55.0, 20.0, 170.0)
const SPAWN := Vector3(62.4, 0.76, 112.0)
const AIRFIELD_SPAWN := Vector3(-60.0, 0.76, 220.0)
const PLAZA_LOOKOUT := Vector3(-24.0, 0.0, 24.0)
const PARK_WALK_RADII := Roads.PARK_RADII - Vector2(31, 29)
const PLAZA := Rect2(-43.0, 5.0, 38.0, 38.0)
const MUSEUM_PLAZA := Rect2(Roads.MUSEUM_CENTER - Vector2(39, 32), Vector2(78, 64))
const POLICE_STATION := Rect2(176, -131, 56, 52)
const CRASH_SITES := [
	[Vector2(-180.4, 416.0), Vector2.LEFT, "Old Town Alleys"],
	[Vector2(106.3447, 431.4509), Vector2(0.962309, -0.271957), "Midtown Strip"],
	[Vector2(-454.0, -89.4), Vector2.DOWN, "Civic Circle"],
	[Vector2(203.5841, 219.1949), Vector2(-0.990697, 0.136085), "Harborfront"],
]
const FOUNDRY := Rect2(-1050, 4, 67, 240)
const GARDENS := Rect2(-398, 936, 406, 70)
const QUAY_YARD := Rect2(994, -567, 56, 198)
const TERMINAL_HALL := Rect2(-30, -403, 60, 27)
const REPAIR_BAY := Facilities.REPAIR_BAY
const REPAIR_CLEARANCE := Facilities.REPAIR_CLEARANCE
const REPAIR_STATIONS := Facilities.REPAIR_STATIONS
const REPLACEMENT_LOTS := {
	"north_heights_police": Vector2(338, -1047),
	"north_heights_repair": Vector2(338, -1009),
	"north_heights_transit": Vector2(-400, -1007),
	"north_heights_warehouse": Vector2(-400, -1045),
	"foundry_row_police": Vector2(-1040, -196),
	"foundry_row_warehouse": Vector2(-1099, -77),
	"foundry_row_transit": Vector2(-1101, 260),
}
const PARKING_CLEARANCE := 5.0
const WORK_STREETS := {
	"West End": {"edge": "west_civic_outer__west_civic_inner", "side": 1, "bays": [56, 94], "surface": 75, "parade": 36},
	"East Shore": {"edge": "east_mid_inner__east_mid_outer", "side": 1, "bays": [56, 158], "surface": 158, "parade": 130},
	"Northgate": {"edge": "north_terminal_outer__north_terminal_inner", "side": 1, "bays": [130, 158], "surface": 144, "parade": 60},
	"Southbank": {"edge": "south_financial_outer__south_financial_inner", "side": 1, "bays": [65, 111], "surface": 88, "parade": 65},
	"North Heights": {"edge": "heights_west__heights_east", "side": -1, "bays": [309, 269], "surface": 289, "parade": 251},
	"Foundry Row": {"edge": "foundry_center__foundry_south", "side": -1, "bays": [94, 58], "surface": 76, "parade": 190},
	"Quayside": {"edge": "quay_north__quay_south", "side": -1, "bays": [94, 56], "surface": 75, "parade": 40},
	"South Gardens": {"edge": "gardens_west__gardens_east", "side": -1, "bays": [342, 300], "surface": 321, "parade": 280},
}

const STORE_SIGNS := [
	"METRO CAFE", "RAMEN BAR", "CITY BOOKS", "ARCADE 24H", "BAKERY",
	"GRAND HOTEL", "CINEMA", "FRESH MART", "TECH HUB", "NOODLE HOUSE",
	"ROASTERY", "VINYL SHOP", "DELI & SUBS", "TAILOR", "PIZZA CO.",
	"FLOWER BAR", "ESPRESSO", "BISTRO", "PHARMACY", "STATIONERY",
]
const ALLEY_SIGNS := ["RAMEN", "24H", "BAR", "ARCADE", "CAFE", "JAZZ", "GYOZA", "BOOKS", "STUDIO", "NOODLES"]
const FOOD_SIGNS := [
	"METRO CAFE", "RAMEN BAR", "BAKERY", "NOODLE HOUSE", "ROASTERY", "DELI & SUBS", "PIZZA CO.",
	"ESPRESSO", "BISTRO", "RAMEN", "CAFE", "GYOZA", "NOODLES",
]
const PUBLIC_ENTRANCES := {
	&"CentralTerminal": {"kind": "station", "name": "Central Terminal", "point": Vector2(36, -372.5), "normal": Vector2.DOWN},
	&"UptownBotanicalPark": {"kind": "park", "name": "Uptown Park", "point": Vector2(-216, -219.5), "normal": Vector2.UP},
}
const DELIVERY_CURB_INSET := 1.25
const LOT_PROFILES := {
	"Financial Core": {"limit": 24, "width": Vector2(24, 37), "depth": Vector2(20, 35), "height": Vector2(43, 88), "styles": [0, 1, 5]},
	"Midtown Strip": {"limit": 27, "width": Vector2(19, 36), "depth": Vector2(19, 33), "height": Vector2(22, 64), "styles": [0, 1, 3, 5]},
	"Civic Circle": {"limit": 23, "width": Vector2(21, 36), "depth": Vector2(16, 30), "height": Vector2(20, 55), "styles": [1, 3, 4, 5]},
	"Uptown Park": {"limit": 18, "width": Vector2(20, 34), "depth": Vector2(17, 29), "height": Vector2(18, 44), "styles": [1, 2, 3, 4]},
	"Old Town Alleys": {"limit": 26, "width": Vector2(15, 32), "depth": Vector2(15, 28), "height": Vector2(13, 30), "styles": [2, 4, 1, 2]},
	"Transit Quarter": {"limit": 23, "width": Vector2(22, 40), "depth": Vector2(17, 31), "height": Vector2(20, 53), "styles": [1, 3, 5]},
	"Arts District": {"limit": 23, "width": Vector2(20, 37), "depth": Vector2(19, 33), "height": Vector2(20, 55), "styles": [0, 3, 1, 5]},
	"Harborfront": {"limit": 17, "width": Vector2(20, 34), "depth": Vector2(17, 29), "height": Vector2(16, 45), "styles": [3, 4, 5, 1]},
	"West End": {"limit": 36, "width": Vector2(28, 48), "depth": Vector2(22, 39), "height": Vector2(16, 37), "styles": [1, 2, 4]},
	"East Shore": {"limit": 30, "width": Vector2(32, 52), "depth": Vector2(25, 42), "height": Vector2(20, 45), "styles": [3, 5, 1]},
	"Northgate": {"limit": 34, "width": Vector2(28, 48), "depth": Vector2(24, 40), "height": Vector2(32, 65), "styles": [0, 1, 5]},
	"Southbank": {"limit": 34, "width": Vector2(27, 45), "depth": Vector2(22, 39), "height": Vector2(18, 42), "styles": [2, 3, 4]},
	"North Heights": {"limit": 14, "width": Vector2(25, 44), "depth": Vector2(21, 34), "height": Vector2(29, 56), "styles": [1, 5]},
	"Foundry Row": {"limit": 15, "width": Vector2(30, 48), "depth": Vector2(22, 35), "height": Vector2(10, 19), "styles": [2, 3]},
	"Quayside": {"limit": 13, "width": Vector2(27, 41), "depth": Vector2(20, 33), "height": Vector2(12, 26), "styles": [0, 4]},
	"South Gardens": {"limit": 14, "width": Vector2(18, 27), "depth": Vector2(16, 24), "height": Vector2(9, 15), "styles": [1, 4]},
}
const ROADWORK := [
	{"kind": "cone", "point": Vector2(431.0, -148.0), "yaw": 0.0},
	{"kind": "cone", "point": Vector2(431.0, -152.0), "yaw": 0.2},
	{"kind": "sign", "point": Vector2(431.8, -156.0), "yaw": 0.0},
	{"kind": "drum", "point": Vector2(-446.0, 89.0), "yaw": 0.4},
	{"kind": "crate", "point": Vector2(-446.0, 94.0), "yaw": -0.2},
	{"kind": "tire", "point": Vector2(163.0, 294.0), "yaw": 0.5},
	{"kind": "cone", "point": Vector2(-310.0, 424.0), "yaw": 0.1},
	{"kind": "drum", "point": Vector2(390.0, -445.0), "yaw": 0.0},
]

static var _buildings: Array[Dictionary] = []
static var _delivery_sites: Array[Dictionary] = []
static var _viaduct_piers := PackedVector2Array()
static var _street_furniture: Array[Dictionary] = []
static var _parking: Array[Dictionary] = []
static var _traffic: Array[Dictionary] = []
static var _pedestrians: Array[Dictionary] = []
static var _district_reservations: Array[Rect2] = []


static func parade_pose(district: String, along: float) -> Transform3D:
	var street: Dictionary = WORK_STREETS[district]
	var sample := Roads.sample_edge(Roads.edge_by_id(street.edge), street.parade + along)
	return Roads.road_pose(sample.pos, sample.dir, 1.5)


static func lamp_index(district: String, index: int) -> int:
	return (WORK_STREETS.keys().find(district) + 1) * 2 + index


static func curb_reserved(point: Vector2, padding := 0.0) -> bool:
	return _base_curb_reserved(point, padding) or district_reserved(point, padding)


static func district_reserved(point: Vector2, padding := 0.0) -> bool:
	if _district_reservations.is_empty():
		for site in Facilities.outer_sites():
			_district_reservations.append(Roads.point_bounds(site.footprint))
			if site.apron.has_area():
				_district_reservations.append(Roads.point_bounds(site.driveway))
		for curb in Facilities.planned_curbs():
			_district_reservations.append(Roads.point_bounds(curb.footprint))
	for area in _district_reservations:
		if area.grow(padding + 0.001).has_point(point):
			return true
	return false


static func _base_curb_reserved(point: Vector2, padding: float) -> bool:
	if POLICE_STATION.grow(padding).has_point(point) or Roads.SKYLINE_DECK.grow(7.0 + padding).has_point(point):
		return true
	if RAIL_ENTRY.grow(padding).has_point(point):
		return true
	if LANDING_RUN.grow(padding + 0.01).has_point(point) or AIRFIELD_RUN.grow(padding + 0.01).has_point(point):
		return true
	if point.distance_to(Vector2(SPAWN.x, SPAWN.z)) < 18.0 + padding or point.distance_to(Vector2(AIRFIELD_SPAWN.x, AIRFIELD_SPAWN.z)) < 22.0 + padding:
		return true
	for anchor in Roads.bus_stop_anchors():
		if anchor.outer:
			continue
		if point.distance_to(anchor.pos) < 18.0 + padding or point.distance_to(anchor.curb_pos) < 18.0 + padding:
			return true
	for anchor in Roads.taxi_poi_anchors():
		if anchor.outer:
			continue
		if point.distance_to(anchor.pos) < 12.0 + padding or point.distance_to(anchor.curb_pos) < 12.0 + padding:
			return true
	return false


static func landmark_reserved(point: Vector2, padding := 0.0) -> bool:
	if FOUNDRY.grow(padding).has_point(point) or GARDENS.grow(padding).has_point(point) or QUAY_YARD.grow(padding).has_point(point):
		return true
	if PLAZA.grow(padding).has_point(point) or MUSEUM_PLAZA.grow(padding).has_point(point) or TERMINAL_HALL.grow(padding).has_point(point):
		return true
	for station: Array in RAIL_STATIONS:
		var platform := Rect2(float(station[2]) - PLATFORM_LENGTH * 0.5, VIADUCT_Z - 6.0, PLATFORM_LENGTH, 12.0)
		if platform.grow(padding).has_point(point):
			return true
	if point.distance_to(Roads.CIVIC_CENTER) < 34.0 + padding:
		return true
	if ((point - Roads.PARK_CENTER) / (Roads.PARK_RADII + Vector2.ONE * padding)).length_squared() < 0.96:
		return true
	if point.x > 105.0 - padding and point.y > -125.0 - padding:
		var shore := Roads.coastline()
		for i in range(1, shore.size()):
			var closest := Geometry2D.get_closest_point_to_segment(point, shore[i - 1], shore[i])
			if point.distance_to(closest) < 10.0 + padding:
				return true
	return false


static func roadwork_props() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	for prop: Dictionary in ROADWORK:
		props.append(prop)
	return props


static func buildings() -> Array[Dictionary]:
	if not _buildings.is_empty():
		return _buildings
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	for side: float in [-1.0, 1.0]:
		var tower := _lot(Vector2(side * 24.5, -24.5), Vector3(35.8, 92.0 if side < 0.0 else 78.0, 34.0), 0.0, 0 if side < 0.0 else 5)
		tower.hero = true
		tower.sign = "METRO TOWER" if side < 0.0 else "APEX PLAZA"
		tower.sign_face = 2
		tower.spire = side < 0.0
		tower.helipad = side > 0.0
		tower.awning = true
		_buildings.append(tower)

	var shore := PackedVector2Array(Roads.shore_outline())
	var counts := {"Financial Core": 2}
	var streets := Roads.edges().filter(func(edge: Dictionary) -> bool: return not edge.one_way and edge.id != "alley_n__alley_s")
	streets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _building_street_rank(a) < _building_street_rank(b))
	for pass_index in range(2):
		for edge in streets:
			var curb_gap := 7.0 if edge.cobble else 12.0
			var min_end := 15.0 if edge.cobble else 23.0
			var first := maxf(min_end, Roads.junction_clearance(edge, true, false) + curb_gap)
			var end := minf(edge.length - min_end, edge.length - Roads.junction_clearance(edge, false, false) - curb_gap)
			var distance := first + pass_index * 18.0
			while distance <= end:
				var sample := Roads.sample_edge(edge, distance)
				var tangent: Vector2 = sample.dir
				var right: Vector2 = sample.right
				var yaw := -tangent.angle()
				for side: float in [-1.0, 1.0]:
					var curb_offset := float(edge.width) * 0.5 + float(edge.walk_width)
					var curb: Vector2 = sample.pos + right * side * curb_offset
					var district := Roads.district_at(curb + right * side * 12.0)
					var profile: Dictionary = LOT_PROFILES[district]
					if counts.get(district, 0) >= profile.limit:
						continue
					var wide: Vector2 = profile.width
					var deep: Vector2 = profile.depth
					var tall: Vector2 = profile.height
					var shrink := 1.0 if pass_index == 0 else 0.79
					var half := Vector2(rng.randf_range(wide.x, wide.y), rng.randf_range(deep.x, deep.y)) * (0.5 * shrink)
					var center := curb + right * side * (half.y + rng.randf_range(1.65, 3.8))
					if not _lot_fits(center, half, yaw, shore):
						continue
					var style: int = profile.styles[rng.randi_range(0, profile.styles.size() - 1)]
					var height := rng.randf_range(tall.x, tall.y)
					var lot := _lot(center, Vector3(half.x * 2.0, height, half.y * 2.0), yaw, style)
					lot.sign_face = 0 if side > 0.0 else 2
					lot.sign = STORE_SIGNS[_buildings.size() % STORE_SIGNS.size()] if rng.randf() < 0.49 else ""
					lot.awning = style in [1, 2, 4] or height < 30.0
					lot.spire = height > 67.0 and rng.randf() < 0.35
					lot.helipad = height > 52.0 and not lot.spire and rng.randf() < 0.17
					lot.water_tank = height < 36.0 and rng.randf() < 0.31
					if edge.cobble:
						lot.alley_sign = ALLEY_SIGNS[_buildings.size() % ALLEY_SIGNS.size()]
						lot.alley_face = lot.sign_face
					_buildings.append(lot)
					counts[district] = counts.get(district, 0) + 1
				distance += 25.0 if edge.cobble else 38.0

	for id: String in REPLACEMENT_LOTS:
		var site := Facilities.by_id(id)
		for lot in _buildings:
			if Geometry2D.is_point_in_polygon(lot.center, site.footprint):
				lot.center = REPLACEMENT_LOTS[id]
				if site.district == "Foundry Row":
					lot.yaw = PI * 0.5
				break
	_append_skyline(rng)
	return _buildings


static func _building_street_rank(edge: Dictionary) -> float:
	if edge.cobble:
		return -1.0
	var center: Vector2 = Roads.sample_edge(edge, edge.length * 0.5).pos
	return center.length() - (115.0 if edge.road_class == "diagonal" or edge.points.size() > 2 else 0.0)


static func _lot(center: Vector2, size: Vector3, yaw: float, style: int) -> Dictionary:
	return {
		"center": center, "size": size, "yaw": yaw, "style": style,
		"setback": size.y >= 44.0, "spire": false, "helipad": false, "water_tank": false, "awning": false,
		"sign": "", "sign_face": 2, "alley_sign": "", "alley_face": -1, "hero": false, "backdrop": false,
	}


static func _lot_fits(center: Vector2, half: Vector2, yaw: float, shore: PackedVector2Array) -> bool:
	var radius := half.length()
	if landmark_reserved(center, radius) or _base_curb_reserved(center, radius):
		return false
	if absf(center.y - VIADUCT_Z) < 5.0 + radius:
		return false
	var corners := lot_corners(center, half, yaw)
	for point in corners:
		if absf(point.x) > BARRIER_LIMIT - 3.0 or absf(point.y) > BARRIER_LIMIT - 3.0 or not Geometry2D.is_point_in_polygon(point, shore):
			return false
	if not Roads.footprint_clear_of_roads(center, half, yaw, 1.5):
		return false
	for other in _buildings:
		var size: Vector3 = other.size
		var other_half := Vector2(size.x, size.z) * 0.5
		if center.distance_squared_to(other.center) > pow(radius + other_half.length() + 2.0, 2):
			continue
		if not Geometry2D.intersect_polygons(corners, lot_corners(other.center, other_half + Vector2.ONE * 1.5, other.yaw)).is_empty():
			return false
	return true


static func lot_corners(center: Vector2, half: Vector2, yaw: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + (-half).rotated(-yaw),
		center + Vector2(half.x, -half.y).rotated(-yaw),
		center + half.rotated(-yaw),
		center + Vector2(-half.x, half.y).rotated(-yaw),
	])


static func _append_skyline(rng: RandomNumberGenerator) -> void:
	var centers := PackedVector2Array()
	var backdrop_distance := HALF_EXTENT + 50.0
	for meters in range(-900, 901, 150):
		centers.append(Vector2(meters, -backdrop_distance))
		centers.append(Vector2(-backdrop_distance, meters))
		if meters <= 0:
			centers.append(Vector2(meters, backdrop_distance))
		if meters < -200:
			centers.append(Vector2(backdrop_distance, meters))
	for center in centers:
		var size := Vector3(rng.randf_range(35.0, 54.0), rng.randf_range(34.0, 93.0), rng.randf_range(30.0, 52.0))
		var lot := _lot(center, size, 0.0, rng.randi_range(0, 5))
		lot.backdrop = true
		lot.spire = size.y > 76.0
		_buildings.append(lot)


static func _work_zone_reserved(point: Vector2) -> bool:
	for site: Array in CRASH_SITES:
		if point.distance_to(site[0]) < 16.0:
			return true
	return Roads.point_bounds(Facilities.by_id("Midtown").footprint).grow(2.5).has_point(point)


static func street_furniture() -> Array[Dictionary]:
	if not _street_furniture.is_empty():
		return _street_furniture
	for edge: Dictionary in Roads.edges():
		if edge.road_class == "alley":
			continue
		var distance := maxf(25.0, Roads.junction_clearance(edge, true) + 10.0)
		var end := float(edge.length) - maxf(25.0, Roads.junction_clearance(edge, false) + 10.0)
		var index := 0
		while distance < end:
			var sample := Roads.sample_edge(edge, distance)
			for side: float in [-1.0, 1.0]:
				var point: Vector2 = sample.pos + sample.right * side * (float(edge.width) * 0.5 + 3.1)
				if _work_zone_reserved(point) or curb_reserved(point, 3.0) or landmark_reserved(point, 3.0):
					continue
				if float(Roads.distance_to_roads(point).dist_asphalt) < 2.8:
					continue
				_street_furniture.append({"point": point, "edge_id": edge.id, "index": index, "side": side, "inward": -sample.right * side})
			index += 1
			distance += 32.0
	_street_furniture.make_read_only()
	return _street_furniture


static func viaduct_piers() -> PackedVector2Array:
	if _viaduct_piers.is_empty():
		for x in range(int(VIADUCT_WEST) + 20, int(VIADUCT_EAST) - 10, 42):
			for side: float in [-1.0, 1.0]:
				var point := Vector2(x, VIADUCT_Z + side * 15.0)
				if float(Roads.distance_to_roads(point).dist_asphalt) >= 2.2 and not curb_reserved(point, 2.0):
					_viaduct_piers.append(point)
	return _viaduct_piers


static func building_id(index: int) -> StringName:
	return StringName("CityBuilding_%03d" % index)


static func delivery_sites() -> Array[Dictionary]:
	if not _delivery_sites.is_empty():
		return _delivery_sites
	var lots := buildings()
	for index in lots.size():
		var lot := lots[index]
		if lot.backdrop:
			continue
		var alley_food: bool = lot.alley_sign in FOOD_SIGNS
		var sign: String = lot.alley_sign if alley_food else lot.sign
		var face: int = lot.alley_face if alley_food else lot.sign_face
		var normal := Vector2.UP.rotated(face * PI * 0.5 - lot.yaw)
		var depth: float = lot.size.z if face % 2 == 0 else lot.size.x
		var facade: Vector2 = lot.center + normal * depth * 0.5
		var kind := "residential" if sign.is_empty() and lot.size.y < 44.0 else "office"
		_add_delivery_site(building_id(index), kind, sign, facade, normal)
	for id: StringName in PUBLIC_ENTRANCES:
		var gate: Dictionary = PUBLIC_ENTRANCES[id]
		_add_delivery_site(id, gate.kind, gate.name, gate.point, gate.normal)
	_delivery_sites.make_read_only()
	return _delivery_sites


static func _add_delivery_site(id: StringName, kind: String, sign: String, facade: Vector2, normal: Vector2) -> void:
	var road := Roads.distance_to_roads(facade)
	var edge: Dictionary = road.edge
	if edge.one_way or edge.width < 14.0 or normal.dot(facade.direction_to(road.closest_point)) < 0.999:
		return
	if road.dist_m < Roads.junction_clearance(edge, true) + 3.0 or edge.length - road.dist_m < Roads.junction_clearance(edge, false) + 3.0:
		return
	var side := -1 if Roads.right_of(road.tangent).dot(normal) > 0.0 else 1
	var heading: Vector2 = road.tangent * side
	var inward := Roads.right_of(heading)
	var curb: Vector2 = road.closest_point + inward * (edge.width * 0.5)
	var bay := curb - inward * DELIVERY_CURB_INSET
	var entrance := facade + normal * 1.6
	var district := Roads.district_at(bay)
	if bay.distance_to(entrance) > 10.0 or district != Roads.district_at(facade) or not _delivery_walk_clear(bay, curb, facade):
		return
	var pose := Roads.road_pose(curb, heading, 0.72)
	var site := {
		"id": id, "kind": kind, "name": sign, "food": sign in FOOD_SIGNS, "district": district,
		"edge_id": edge.id, "dist_m": road.dist_m, "side": side, "pos": bay, "dir": heading,
		"bay": Vector3(bay.x, pose.origin.y, bay.y), "forward": -pose.basis.z, "curb": pose,
		"facade": Vector3(facade.x, 0.09, facade.y), "entrance": Vector3(entrance.x, 0.09, entrance.y),
	}
	site.make_read_only()
	_delivery_sites.append(site)


static func _distance_to_walk(point: Vector2, bay: Vector2, facade: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, bay, facade))


static func _delivery_walk_clear(bay: Vector2, curb: Vector2, facade: Vector2) -> bool:
	if curb_reserved(bay, 2.5) or curb_reserved(curb, 2.5):
		return false
	for i in 9:
		var point := curb.lerp(facade, i / 8.0)
		if curb_reserved(point, 1.0) or landmark_reserved(point, 1.0):
			return false
		if Roads.distance_to_roads(point).dist_asphalt < -0.05:
			return false
	for spot in parked_spots():
		if bay.distance_to(Vector2(spot.pos.x, spot.pos.z)) < PARKING_CLEARANCE:
			return false
	for prop: Dictionary in ROADWORK:
		if _distance_to_walk(prop.point, bay, facade) < 5.0:
			return false
	for pier in viaduct_piers():
		if _distance_to_walk(pier, bay, facade) < 3.0:
			return false
	for item in street_furniture():
		var point: Vector2 = item.point
		if point.distance_squared_to(bay) < 144.0 and _distance_to_walk(point, bay, facade) < 1.8:
			return false
	var walk := PackedVector2Array([bay, facade.move_toward(curb, 0.75)])
	for lot in buildings():
		if lot.backdrop or bay.distance_squared_to(lot.center) > 2500.0:
			continue
		var half := Vector2(lot.size.x, lot.size.z) * 0.5 + Vector2.ONE * 0.5
		if not Geometry2D.intersect_polyline_with_polygon(walk, lot_corners(lot.center, half, lot.yaw)).is_empty():
			return false
	return true


static func parked_spots() -> Array[Dictionary]:
	if not _parking.is_empty():
		return _parking
	var rng := RandomNumberGenerator.new()
	rng.seed = 88421
	for edge_index in range(Roads.edges().size()):
		var edge := Roads.edges()[edge_index]
		if edge.width < 18.0 or edge.name == "Harborfront Promenade":
			continue
		var first := maxf(25.0, Roads.junction_clearance(edge, true) + 8.0)
		var end := float(edge.length) - maxf(25.0, Roads.junction_clearance(edge, false) + 8.0)
		for side: float in [-1.0, 1.0]:
			var distance := first + fmod(edge_index * 3.0 + (0.0 if side > 0.0 else 12.0), 16.0)
			while distance < end:
				var sample := Roads.sample_edge(edge, distance)
				var point: Vector2 = sample.pos + sample.right * side * (edge.width * 0.5 - 1.45)
				var clear := not _base_curb_reserved(point, 3.0)
				for prop: Dictionary in ROADWORK:
					if point.distance_to(prop.point) < 7.0:
						clear = false
						break
				if clear and Roads.distance_to_roads(point).edge.id == edge.id and rng.randf() < 0.62:
					if district_reserved(point, PARKING_CLEARANCE):
						var district := Roads.district_at(point)
						for offset: float in [24.0, -24.0]:
							if distance + offset < first or distance + offset > end:
								continue
							var shifted := Roads.sample_edge(edge, distance + offset)
							var candidate: Vector2 = shifted.pos + shifted.right * side * (edge.width * 0.5 - 1.45)
							if Roads.district_at(candidate) == district and not curb_reserved(candidate, PARKING_CLEARANCE):
								point = candidate
								sample = shifted
								break
						assert(not district_reserved(point, PARKING_CLEARANCE), "No clear parking along " + edge.id)
					var tangent: Vector2 = sample.dir * side
					_parking.append({
						"pos": Vector3(point.x, 0.0, point.y), "yaw": atan2(-tangent.x, -tangent.y),
						"edge_id": edge.id, "kind": rng.randi_range(0, 4), "color_idx": rng.randi_range(0, 7),
					})
				distance += rng.randf_range(68.0, 86.0)
	return _parking


static func traffic_loops() -> Array[Dictionary]:
	if not _traffic.is_empty():
		return _traffic
	_add_traffic_loop("financial", ["fin_e_n", "core_e_n", "alley_n", "core_w_n", "fin_w_n"], [2, 3, 4], true, 0.37)
	_add_traffic_loop("financial_return", ["fin_e_n", "fin_w_n", "core_w_n", "alley_n", "core_e_n"], [3, 5, 6], false, 0.70)
	_add_traffic_loop("civic", ["circle_0", "circle_1", "circle_2", "circle_3", "circle_4", "circle_5"], [4, 6, 8], false, 0.31)
	_add_traffic_loop("harbor", ["mid_e", "harbor_gate", "harbor_pier", "harbor_south", "ring_marina", "south_e", "harbor_inner"], [7, 10, 14], true, 0.53)
	_add_traffic_loop("uptown", ["park_e", "park_n", "park_w", "park_s"], [4, 6, 8], false, 0.69)
	_add_traffic_loop("arts_express", ["core_e_n", "arts_hub", "arts_museum", "transit_arts", "transit_e", "fin_e_n"], [5, 8, 10], true, 0.35)
	_add_traffic_loop("liberty", ["park_s", "circle_2", "circle_3", "circle_4", "circle_5", "circle_0", "core_w_n", "fin_w_n", "uptown_gate", "park_e", "park_n", "park_w"], [5, 7, 10], false, 0.48)
	_add_traffic_loop("outer_ring", [
		"ring_nw", "ring_n_park", "ring_n_w", "ring_n_e", "ring_n_arts", "ring_ne", "transit_outer_e", "ring_e_arts",
		"coast_n", "harbor_gate", "harbor_pier", "harbor_south", "ring_marina", "ring_s_e", "ring_s_w",
		"ring_old_e", "ring_market", "ring_sw", "ring_w_s", "ring_w_old", "ring_w_civic", "ring_w_park", "transit_outer_w",
	], [9, 14, 18], true, 0.60)
	_add_traffic_loop("old_town", [
		"old_market", "old_shortcut_n", "old_north", "old_lane_t", "old_south_e", "old_offset_e",
		"old_shortcut_s", "old_south_w", "market_lane_t",
	], [3, 4, 6], false, 0.61)
	_add_traffic_loop("north", [
		"north_park_outer", "heights_west", "heights_east", "north_arts_outer",
		"north_arts_inner", "north_terminal_inner", "north_park_inner",
	], [9, 14, 18], false, 0.5)
	_add_traffic_loop("east", [
		"east_north_outer", "quay_north", "quay_south", "east_shore_outer",
		"east_shore_inner", "east_mid_inner", "east_north_inner",
	], [8, 12, 16], false, 0.5)
	_add_traffic_loop("south", [
		"south_west_outer", "gardens_west", "gardens_east", "south_marina_outer",
		"south_marina_inner", "south_financial_inner", "south_market_inner", "south_west_inner",
	], [9, 14, 18], false, 0.5)
	_add_traffic_loop("west", [
		"west_park_outer", "foundry_north", "foundry_center", "foundry_south", "west_south_outer",
		"west_south_inner", "west_market_inner", "west_civic_inner", "west_park_inner",
	], [9, 13, 18], false, 0.5)
	return _traffic


static func _add_traffic_loop(id: String, nodes: Array, counts: Array[int], bus: bool, phase: float) -> void:
	var lanes: Array[PackedVector2Array] = []
	for i in range(nodes.size()):
		var edge := Roads.edge_between(nodes[i], nodes[(i + 1) % nodes.size()])
		var points: PackedVector2Array = edge.points
		if edge.from_id != nodes[i]:
			points = points.duplicate()
			points.reverse()
		var offset := 2.15 if edge.one_way else float(edge.width) * (0.22 if edge.road_class == "old_street" else 0.25)
		lanes.append(Roads.offset_points(points, offset))

	var trims := PackedFloat32Array()
	for i in range(lanes.size()):
		var a := lanes[posmod(i - 1, lanes.size())]
		var b := lanes[i]
		var incoming := a[-2].direction_to(a[-1])
		var outgoing := b[0].direction_to(b[1])
		var angle := incoming.angle_to(outgoing)
		var turn_extent := 11.0 if angle > 0.0 else 15.0
		trims.append(0.0 if absf(angle) < 0.16 and a[-1].distance_squared_to(b[0]) < 0.16 else lerpf(4.0, turn_extent, minf(absf(angle) / (PI * 0.5), 1.0)))

	for i in range(lanes.size()):
		var lane := lanes[i]
		var start_trim := minf(trims[i], lane[0].distance_to(lane[-1]) * 0.28)
		var end_trim := minf(trims[(i + 1) % lanes.size()], lane[0].distance_to(lane[-1]) * 0.28)
		lane = _trim_lane(lane, start_trim)
		lane.reverse()
		lane = _trim_lane(lane, end_trim)
		lane.reverse()
		lanes[i] = lane

	var path := PackedVector2Array()
	for i in range(lanes.size()):
		var lane := lanes[i]
		var next := lanes[(i + 1) % lanes.size()]
		for p in lane:
			if path.is_empty() or path[-1].distance_squared_to(p) > 0.0004:
				path.append(p)
		var a := lane[-1]
		var b := next[0]
		var span := a.distance_to(b)
		if span < 0.02:
			continue
		var handle_a := a + lane[-2].direction_to(a) * span * 0.36
		var handle_b := b + next[1].direction_to(b) * span * 0.36
		var steps := maxi(2, ceili(span / 2.5))
		for j in range(1, steps):
			path.append(a.bezier_interpolate(handle_a, handle_b, b, float(j) / steps))
	if path[0].distance_squared_to(path[-1]) < 0.0004:
		path.resize(path.size() - 1)
	_traffic.append({"id": id, "points": path, "counts": counts, "bus": bus, "phase": phase})


static func _trim_lane(points: PackedVector2Array, distance: float) -> PackedVector2Array:
	for i in range(1, points.size()):
		var length := points[i - 1].distance_to(points[i])
		if distance < length:
			var trimmed := points.slice(i - 1)
			trimmed[0] = points[i - 1].lerp(points[i], distance / length)
			return trimmed
		distance -= length
	return points


static func pedestrian_paths() -> Array[Dictionary]:
	if not _pedestrians.is_empty():
		return _pedestrians
	for intersection in Roads.signal_intersections():
		var phases := {}
		for approach: Dictionary in intersection.approaches:
			if phases.has(approach.axis):
				continue
			phases[approach.axis] = true
			var cross: Vector2 = approach.cross_pos
			var right := Roads.right_of(approach.dir)
			var span := right * (float(approach.half_width) + 2.1)
			_pedestrians.append({
				"kind": "crosswalk", "a": cross - span, "b": cross + span, "count": 1,
				"signal_id": intersection.id, "signal_group": intersection.signal_group, "walk_axis": 1 - approach.axis,
			})

	for i in range(Roads.edges().size()):
		var edge := Roads.edges()[i]
		if edge.length < 60.0 or edge.one_way or edge.road_class == "alley" or i % 4 == 1 or edge.id == "heights_west__heights_east":
			continue
		var start := maxf(18.0, Roads.junction_clearance(edge, true) + 4.0)
		var finish: float = edge.length - maxf(18.0, Roads.junction_clearance(edge, false) + 4.0)
		if finish - start < 17.0:
			continue
		var sign_side := -1.0 if i % 2 == 0 else 1.0
		var points := _side_path(edge, start, finish, (edge.width * 0.5 + 0.85) * sign_side)
		_pedestrians.append({"kind": "sidewalk", "points": points, "count": 1, "ground_y": 0.09})

	_pedestrians.append({
		"kind": "plaza", "count": 5, "ground_y": 0.14,
		"points": PackedVector2Array([Vector2(-37, 12), Vector2(-12, 12), Vector2(-12, 37), Vector2(-37, 37)]),
	})
	_pedestrians.append({"kind": "plaza", "points": _walking_ring(Roads.CIVIC_CENTER, Vector2(19, 19)), "count": 4, "ground_y": 0.13})
	_pedestrians.append({"kind": "plaza", "points": _walking_ring(Roads.PARK_CENTER, PARK_WALK_RADII), "count": 5, "ground_y": 0.09})
	var museum := Roads.MUSEUM_CENTER
	_pedestrians.append({
		"kind": "plaza", "count": 4, "ground_y": 0.15,
		"points": PackedVector2Array([museum + Vector2(-29, 8), museum + Vector2(29, 8), museum + Vector2(29, 15), museum + Vector2(-29, 15)]),
	})
	var promenade := Roads.edge_between("harbor_gate", "harbor_pier")
	var boardwalk := _side_path(promenade, 74.0, 166.0, -22.3)
	var rail_walk := _side_path(promenade, 74.0, 166.0, -24.7)
	rail_walk.reverse()
	boardwalk.append_array(rail_walk)
	_pedestrians.append({"kind": "plaza", "points": boardwalk, "count": 5, "ground_y": 0.21})
	return _pedestrians


static func _side_path(edge: Dictionary, start: float, finish: float, offset: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := maxi(1, ceili((finish - start) / 8.0))
	for i in range(steps + 1):
		var sample := Roads.sample_edge(edge, lerpf(start, finish, float(i) / steps))
		points.append(sample.pos + sample.right * offset)
	return points


static func _walking_ring(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(32):
		points.append(center + Vector2.from_angle(TAU * i / 32.0) * radii)
	return points
