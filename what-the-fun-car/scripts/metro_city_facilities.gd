extends RefCounted

const Roads = preload("res://scripts/metro_city_roads.gd")
const REPAIR_BAY := Rect2(-8.0, 12.0, 16.0, 22.0)
const REPAIR_CLEARANCE := 7.0
const REPAIR_STATIONS := [
	{"id": "Midtown", "name": "Midtown Repair", "entrance": Vector2(0.0, 439.0)},
	{"id": "WestEnd", "name": "West End Repair", "entrance": Vector2(-814.0, -226.0)},
]

const SIZES := {
	"police": Vector2(40, 40), "er": Vector2(32, 30), "repair": Vector2(24, 36),
	"transit": Vector2(48, 38), "warehouse": Vector2(44, 40), "transfer": Vector2(18, 22),
}
const NAMES := {
	"police": "Police", "er": "ER", "repair": "Repair",
	"transit": "Terminal", "warehouse": "Freight", "transfer": "Transfer",
}
const FINISHES := {
	"West End": [Color("dfd0b4"), Color("755344")],
	"East Shore": [Color("c4c1b7"), Color("335a69")],
	"Northgate": [Color("6c98a8"), Color("293740")],
	"Southbank": [Color("d8b06a"), Color("863d30")],
	"North Heights": [Color("425866"), Color("c6b391")],
	"Foundry Row": [Color("9f4e37"), Color("2b353b")],
	"Quayside": [Color("2f827c"), Color("233b46")],
	"South Gardens": [Color("ead8ae"), Color("43816a")],
}
const LEFT := -1
const RIGHT := 1
const DISTRICTS := {
	"West End": {
		"police": ["west_market_outer__west_south_outer", 76, LEFT],
		"er": ["west_market_inner__ring_w_old", 104, LEFT],
		"repair": ["west_park_outer__west_park_inner", 56, RIGHT],
		"transit": ["west_market_outer__west_south_outer", 76, RIGHT],
		"warehouse": ["west_park_outer__west_civic_outer", 96, LEFT],
		"transfer": ["west_market_inner__ring_w_old", 104, RIGHT],
		"bus": ["west_market_inner__west_south_inner", 76, LEFT],
		"taxi_a": ["west_park_inner__ring_w_park", 104, RIGHT],
		"taxi_b": ["west_south_inner__ring_w_s", 104, LEFT],
	},
	"East Shore": {
		"police": ["east_north_outer__quay_north", 76, LEFT],
		"er": ["ring_e_arts__east_shore_inner", 96, RIGHT],
		"repair": ["east_north_inner__east_mid_inner", 100, LEFT],
		"transit": ["east_north_outer__east_mid_outer", 104, LEFT],
		"warehouse": ["east_north_outer__east_mid_outer", 112, RIGHT],
		"transfer": ["east_shore_inner__east_shore_outer", 108, LEFT],
		"bus": ["ring_e_arts__east_shore_inner", 120, LEFT],
		"taxi_a": ["east_mid_inner__east_mid_outer", 108, RIGHT],
		"taxi_b": ["east_north_inner__east_north_outer", 116, LEFT],
	},
	"Northgate": {
		"police": ["north_park_outer__north_park_inner", 108, LEFT],
		"er": ["north_park_outer__north_park_inner", 108, RIGHT],
		"repair": ["north_park_inner__ring_n_park", 104, LEFT],
		"transit": ["north_terminal_outer__north_arts_outer", 160, RIGHT],
		"warehouse": ["north_park_outer__north_terminal_outer", 128, RIGHT],
		"transfer": ["north_park_inner__ring_n_park", 104, RIGHT],
		"bus": ["north_terminal_outer__north_arts_outer", 160, LEFT],
		"taxi_a": ["north_terminal_inner__north_arts_inner", 160, LEFT],
		"taxi_b": ["north_park_outer__north_terminal_outer", 128, LEFT],
	},
	"Southbank": {
		"police": ["south_west_outer__south_market_outer", 96, RIGHT],
		"er": ["south_market_outer__south_financial_outer", 92, LEFT],
		"repair": ["south_financial_outer__south_marina_outer", 60, LEFT],
		"transit": ["south_financial_outer__south_marina_outer", 60, RIGHT],
		"warehouse": ["south_west_outer__south_market_outer", 96, LEFT],
		"transfer": ["south_financial_inner__south_marina_inner", 60, LEFT],
		"bus": ["south_market_outer__south_financial_outer", 92, RIGHT],
		"taxi_a": ["south_market_inner__south_financial_inner", 92, RIGHT],
		"taxi_b": ["south_west_outer__south_west_inner", 112, LEFT],
	},
	"North Heights": {
		"police": ["heights_east__north_arts_outer", 24, LEFT],
		"er": ["heights_west__heights_east", 556, LEFT],
		"repair": ["heights_east__north_arts_outer", 68, LEFT],
		"transit": ["north_park_outer__heights_west", 128, LEFT],
		"warehouse": ["north_park_outer__heights_west", 180, LEFT],
		"transfer": ["heights_west__heights_east", 552, RIGHT],
		"bus": ["north_park_outer__heights_west", 112, RIGHT],
		"taxi_a": ["heights_east__north_arts_outer", 84, RIGHT],
		"taxi_b": ["north_park_outer__heights_west", 152, LEFT],
	},
	"Foundry Row": {
		"police": ["west_park_outer__foundry_north", 124, RIGHT],
		"er": ["foundry_south__west_south_outer", 64, RIGHT],
		"repair": ["west_civic_outer__foundry_center", 168, RIGHT],
		"transit": ["foundry_north__foundry_center", 92, LEFT],
		"warehouse": ["west_park_outer__foundry_north", 124, LEFT],
		"transfer": ["west_civic_outer__foundry_center", 116, LEFT],
		"bus": ["foundry_center__foundry_south", 164, LEFT],
		"taxi_a": ["foundry_south__west_south_outer", 88, LEFT],
		"taxi_b": ["foundry_center__foundry_south", 160, RIGHT],
	},
	"Quayside": {
		"police": ["east_north_outer__quay_north", 180, LEFT],
		"er": ["quay_north__quay_south", 288, LEFT],
		"repair": ["quay_south__east_shore_outer", 28, RIGHT],
		"transit": ["east_north_outer__quay_north", 128, LEFT],
		"warehouse": ["east_north_outer__quay_north", 124, RIGHT],
		"transfer": ["east_north_outer__quay_north", 160, RIGHT],
		"bus": ["quay_north__quay_south", 164, RIGHT],
		"taxi_a": ["quay_north__quay_south", 192, LEFT],
		"taxi_b": ["quay_south__east_shore_outer", 84, LEFT],
	},
	"South Gardens": {
		"police": ["south_west_outer__gardens_west", 176, RIGHT],
		"er": ["south_marina_outer__gardens_east", 120, RIGHT],
		"repair": ["gardens_west__gardens_east", 400, LEFT],
		"transit": ["south_west_outer__gardens_west", 128, RIGHT],
		"warehouse": ["south_marina_outer__gardens_east", 160, RIGHT],
		"transfer": ["south_west_outer__gardens_west", 112, LEFT],
		"bus": ["south_marina_outer__gardens_east", 112, LEFT],
		"taxi_a": ["gardens_west__gardens_east", 240, LEFT],
		"taxi_b": ["south_west_outer__gardens_west", 136, LEFT],
	},
}

static var _outer: Array[Dictionary] = []
static var _curbs: Array[Dictionary] = []
static var _all: Array[Dictionary] = []
static var _by_id: Dictionary[String, Dictionary] = {}


static func outer_sites() -> Array[Dictionary]:
	_build()
	return _outer


static func planned_curbs() -> Array[Dictionary]:
	_build()
	return _curbs


static func sites() -> Array[Dictionary]:
	_build()
	return _all


static func by_id(id: String) -> Dictionary:
	_build()
	return _by_id.get(id, {})


static func closest(candidates: Array[Dictionary], kind: String, point: Vector2, forward := Vector2.ZERO, bus_only := false, can_serve := Callable()) -> Dictionary:
	var nearest: Dictionary
	var distance := INF
	for site in candidates:
		if site.kind != kind or not site.serviceable or (can_serve.is_valid() and not can_serve.call(site)):
			continue
		var route := Roads.route_to_curb(point, forward, site, bus_only)
		if not route.is_empty() and route.distance_m < distance:
			distance = route.distance_m
			nearest = {"site": site, "path": route.polyline, "distance": distance, "route": route}
	return nearest


static func _build() -> void:
	if not _all.is_empty():
		return
	for district: String in DISTRICTS:
		var rows: Dictionary = DISTRICTS[district]
		for kind: String in rows:
			var row: Array = rows[kind]
			var site := _access(row[0], row[1], row[2])
			site.district = district
			site.id = district.to_snake_case() + "_" + kind
			site.outer = true
			if kind == "bus" or kind.begins_with("taxi"):
				site.kind = "bus" if kind == "bus" else "taxi"
				var length := 36.0 if kind == "bus" else 24.0
				var walk: float = Roads.edge_by_id(row[0]).walk_width
				site.footprint = polygon(site.pose, Rect2(-length * 0.5, -walk, length, walk + 4.5))
				site.make_read_only()
				_curbs.append(site)
				continue
			site.kind = kind
			site.name = district + " " + NAMES[kind]
			site.size = SIZES[kind]
			site.facade = FINISHES[district][0]
			site.roof = FINISHES[district][1]
			if district == "West End" and kind == "repair":
				site.id = REPAIR_STATIONS[1].id
			else:
				var setback: float = Roads.edge_by_id(row[0]).walk_width + 3.0
				site.pose = site.pose.translated_local(Vector3.FORWARD * setback)
			_work_positions(site)
			_register(site)
			_outer.append(site)
	_inner_sites()
	_outer.make_read_only()
	_curbs.make_read_only()
	_all.make_read_only()


static func _access(edge_id: String, dist_m: float, side: int) -> Dictionary:
	var edge := Roads.edge_by_id(edge_id)
	var sample := Roads.sample_edge(edge, dist_m)
	var inward: Vector2 = sample.right * side
	var curb: Vector2 = sample.pos + inward * (edge.width * 0.5)
	var basis := Basis.looking_at(Vector3(inward.x, 0, inward.y))
	var origin := Vector3(curb.x, Roads.ground_height(curb), curb.y)
	return {
		"edge_id": edge_id, "dist_m": dist_m, "side": side, "dir": sample.dir * side,
		"entrance": curb, "curb_pos": curb, "pos": curb - inward * 2.15,
		"pose": Transform3D(basis, origin), "outer": false, "serviceable": true,
		"district": Roads.district_at(curb), "anchors": {},
	}


static func _work_positions(site: Dictionary) -> void:
	match site.kind:
		"police":
			site.bay = Rect2(-5.5, -18.5, 11, 17)
			site.door = Vector3(0.35, 0.1, -21.35)
			site.anchors = {"escort": Vector3(2.5, 0.1, -10), "camera": Vector3(4, 4.2, -5.2), "look": Vector3(0, 3.4, -19.8)}
		"er":
			site.bay = Rect2(-4.5, -17, 9, 14)
			site.door = Vector3(0, 0, -19)
			site.anchors = {"stretcher": Vector3(0, 0, -14)}
		"repair":
			site.bay = Rect2(-REPAIR_BAY.end, REPAIR_BAY.size)
			site.door = Vector3(0, 0, -REPAIR_BAY.position.y)
			site.anchors = {"unload": Vector3(0, 0, -REPAIR_BAY.get_center().y)}
		"transit":
			site.bay = Rect2(-7, -23, 14, 20)
			site.door = Vector3(0, 0, -25)
			site.anchors = {
				"claim": site.door, "side_door": Vector3(12.6, 0, -31), "crane": Vector3(16, 0, -17),
				"equipment": Vector3(18.8, 0, -18.84), "staging": Vector3(19.49, 0, -17), "recycle": Vector3(18.8, 0, -15.16),
				"pickup_a": Vector3(-16, 0, -7), "pickup_b": Vector3(-16, 0, -19),
			}
		"warehouse":
			site.bay = Rect2(-2.3, -25, 4.6, 12)
			site.door = Vector3(3.6, 0, -30)
			site.anchors = {
				"dock": Vector3(3.6, 0, -19), "rack_a": Vector3(-16, 0, -26), "rack_b": Vector3(-6, 0, -26),
				"pallet_a": Vector3(-16, 0, -9), "pallet_b": Vector3(-6, 0, -9),
				"recovery": Vector3(-11, 0, -26), "handover": Vector3(-11, 0, -17),
			}
		"transfer":
			site.bay = Rect2(-1.45, -15.6, 2.9, 7.2)
			site.door = Vector3(0, 0, -17.5)
			site.anchors = {"hopper": Vector3(3.4, 0, -9.8)}


static func _inner_sites() -> void:
	var repair := _access("ring_s_e__ring_s_w", 60, LEFT)
	repair.facade = Color("6d7a82")
	repair.roof = Color("1d2d35")
	repair.merge({"id": REPAIR_STATIONS[0].id, "kind": "repair", "name": REPAIR_STATIONS[0].name, "size": SIZES.repair})
	_work_positions(repair)
	_register(repair)
	var police := _access("arts_hub__liberty_e", 52, LEFT)
	police.merge({"id": "metro_police", "kind": "police", "name": "Metro Police Station", "size": SIZES.police})
	_work_positions(police)
	_register(police)
	var terminal := _access("transit_w__transit_e", 60, LEFT)
	terminal.merge({"id": "central_terminal", "kind": "transit", "name": "Central Terminal", "size": Vector2(60, 37),
		"bay": Rect2(-22, -9.6, 44, 10), "door": Vector3(0, 0, -12.85)})
	terminal.anchors = {"claim": Vector3(0, 0, 7), "crane": Vector3(-39, 0, -2.35), "equipment": Vector3(-37.46, 0, -4.32),
		"staging": Vector3(-39.3, 0, -5.04), "recycle": Vector3(-41.14, 0, -4.32)}
	_register(terminal)
	var hospital := _access("old_shortcut_s__old_offset_e", 28.4554, RIGHT)
	hospital.merge({"id": "metro_hospital", "kind": "er", "name": "Metro Hospital", "size": Vector2(5.4, 13.2),
		"bay": Rect2(-2.7, -6.6, 5.4, 13.2), "door": Transform3D(Basis(Vector3.UP, -0.53), Vector3(13, 0, -7.25)) * Vector3(0.7, 0, 3.35)})
	hospital.pose = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-212, 0.045, 317))
	hospital.serviceable = false
	_register(hospital, hospital.bay)
	var transfer := _access("old_offset_e__old_south_e", 27, RIGHT)
	transfer.merge({"id": "market_transfer", "kind": "transfer", "name": "Transfer Station", "size": Vector2(2.9, 7.2),
		"bay": Rect2(-1.45, -3.6, 2.9, 7.2), "door": Vector3(3.4, 0.34, 2.2)})
	transfer.anchors = {"hopper": transfer.door}
	transfer.pose = transfer.pose.translated_local(Vector3(0, 0.01, 3)).rotated_local(Vector3.UP, PI * 0.5)
	transfer.serviceable = false
	_register(transfer, transfer.bay)
	for row: Array in [
		["mid_e__harbor_gate", 44, RIGHT, "Harbor Freight Yard"],
		["arts_hub__liberty_e", 52, LEFT, "Gallery Receiving"],
		["fin_w_n__core_w_n", 42, LEFT, "Exhibition Service Dock"],
		["transit_w__fin_w_n", 36, LEFT, "Terminal Freight Yard"],
	]:
		var dock := _access(row[0], row[1], row[2])
		dock.merge({"id": row[3].to_snake_case(), "kind": "warehouse", "name": row[3], "size": Vector2(14, 19),
			"bay": Rect2(-2.3, -14.5, 4.6, 9), "door": Vector3(3.6, 0.11, -10)})
		dock.anchors = {"dock": dock.door}
		dock.serviceable = false
		_register(dock, Rect2(-7, -18.05, 14, 19))
	var storage := _access("south_e__harbor_pier", 106.96, RIGHT)
	storage.merge({"id": "harbor_pallet_storage", "kind": "warehouse", "name": "Harbor Pallet Storage", "size": Vector2(23, 36),
		"bay": Rect2(-2.35, -19.45, 3.7, 4.9), "door": Vector3(-11.5, 0, -16)})
	storage.pose = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(246, 0.10, 252.5))
	storage.anchors = {
		"pallet_a": Vector3(-6, 0, -7.5), "pallet_b": Vector3(5, 0, -7.5),
		"rack_a": Vector3(-6, 0, -26.3), "rack_b": Vector3(5, 0, -26.3),
		"handover": Vector3(-0.5, 0, -17), "recovery": Vector3(-0.5, 0, -26.3),
	}
	storage.serviceable = false
	_register(storage)


static func _register(site: Dictionary, plot := Rect2()) -> void:
	var pose: Transform3D = site.pose
	var size: Vector2 = site.size
	var bay: Rect2 = site.bay
	var center := bay.get_center()
	var local_entry: Vector3 = pose.inverse() * Vector3(site.entrance.x, pose.origin.y, site.entrance.y)
	var width := 12.0 if site.kind == "transfer" else minf(size.x, 16)
	site.apron = Rect2(-width * 0.5, 0, width, maxf(0, local_entry.z) if site.outer else 0.0)
	if not plot.has_area():
		plot = Rect2(-size.x * 0.5, -size.y, size.x, size.y)
	site.footprint = polygon(pose, plot)
	var driveway := PackedVector2Array()
	if site.apron.has_area():
		driveway = polygon(pose, site.apron)
		for asphalt: PackedVector2Array in Roads.pavement_polygons()[site.edge_id]:
			if Geometry2D.intersect_polygons(driveway, asphalt).is_empty():
				continue
			var curb := Geometry2D.offset_polygon(asphalt, 0.001)
			var trimmed := Geometry2D.clip_polygons(driveway, curb[0])
			assert(trimmed.size() == 1, site.id + " needs a continuous driveway")
			driveway = trimmed[0]
	site.driveway = driveway
	var height := 0.1 if site.kind == "police" else 0.0
	if site.kind == "warehouse" and not site.outer and site.anchors.has("dock"):
		height = site.door.y
	site.bay_pose = pose.translated_local(Vector3(center.x, height, center.y))
	if site.kind == "er" and site.outer:
		site.bay_pose = site.bay_pose.rotated_local(Vector3.UP, PI)
	if not site.anchors.has("camera"):
		site.anchors.camera = Vector3(width * 0.4, 5.5, 1.5)
		site.anchors.look = Vector3(center.x, 1.5, center.y)
	site.anchors.make_read_only()
	site.make_read_only()
	_by_id[site.id] = site
	_all.append(site)


static func polygon(pose: Transform3D, rect: Rect2) -> PackedVector2Array:
	var frame := Transform2D(Vector2(pose.basis.x.x, pose.basis.x.z), Vector2(pose.basis.z.x, pose.basis.z.z), Vector2(pose.origin.x, pose.origin.z))
	return frame * PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
