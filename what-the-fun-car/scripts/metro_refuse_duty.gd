extends "res://scripts/haul_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const CALL := ["night_market_collection_v1", "Night Market Collection", "Collect the three night market bins. The truck holds two, so unload at the transfer station along the way."]
const STOPS := [
	["old_market", "market_lane_t", 42.0, "Market Bin 1"],
	["market_lane_t", "old_south_w", 39.0, "Market Bin 2"],
	["old_south_w", "old_shortcut_s", 47.0, "Market Bin 3"],
	["old_offset_e", "old_south_e", 27.0, "Transfer Station"],
]
const TRANSFER := 3
const COLLECTION_ROUTES := [[0, 1, 2, TRANSFER], [1, 2, 0, TRANSFER], [2, 0, 1, TRANSFER], [0, 2, 1, TRANSFER]]
const LANE_OFFSET := 4.0
const BIN_BAY_SIZE := Vector2(2.7, 6.9)
const TRANSFER_BAY_SIZE := Vector2(2.9, 7.2)
const PARK_ALIGNMENT := cos(deg_to_rad(40.0))
const TRANSFER_COLOR := Color("66e1d3")

var _collection_route: Array = COLLECTION_ROUTES[0]


static func spawn_transform() -> Transform3D:
	return _stop_pose(0, -20.0, 0.76)


static func _stop_pose(index: int, along := 0.0, height := 0.01) -> Transform3D:
	var stop: Array = STOPS[index]
	var edge := Roads.edge_between(stop[0], stop[1])
	var sample := Roads.sample_edge(edge, stop[2] + along)
	var point: Vector2 = sample.pos + sample.right * LANE_OFFSET
	var direction: Vector2 = sample.dir
	return Transform3D(Basis.looking_at(Vector3(direction.x, 0, direction.y)), Vector3(point.x, height, point.y))


func _refuse_bays() -> Array[Node3D]:
	var bays: Array[Node3D] = []
	if shift_seed >= 0:
		_collection_route = COLLECTION_ROUTES[shift_seed % COLLECTION_ROUTES.size()]
	for index: int in _collection_route:
		var transfer := index == TRANSFER
		var size := TRANSFER_BAY_SIZE if transfer else BIN_BAY_SIZE
		var bay := make_bay_at(_stop_pose(index), AppLocale.t(STOPS[index][3]), size)
		var direction := City.Guidance.add_work_direction(bay, [1.65, -1.65], TRANSFER_COLOR if transfer else LINE_COLOR)
		direction.scale.x = 0.85
		bays.append(bay)
	return bays


func _aligned(car: ArcadeCar, bay: Node3D, _width: float, _length: float, _heading: float = 0.65) -> bool:
	var half_size := (TRANSFER_BAY_SIZE if bay == _bays[TRANSFER] else BIN_BAY_SIZE) * 0.5
	return car.grounded and car.speed_kph < 1.0 and super._aligned(car, bay, half_size.x, half_size.y, PARK_ALIGNMENT)


func _idle_detail(distance: int) -> String:
	return AppLocale.t("%d m to marker") % distance


func describe_detail() -> String:
	var load := AppLocale.t("%d/2 loaded") % _load
	return load if detail.is_empty() else "%s · %s" % [load, AppLocale.t(detail)]


func describe_work() -> String:
	return AppLocale.t("%d/%d delivered") % [work_done, TRANSFER]


func describe_quality(value: float) -> String:
	return AppLocale.t("%d full-load attempt" if value == 1 else "%d full-load attempts") % int(value)


func _show_order() -> void:
	for index in _collected:
		_items[index].hide()
	var city := _track as City
	completed = work_done == TRANSFER
	if completed:
		objective = "Shift complete"
		action_label = ""
		city.clear_activity_destination(false)
		return
	var active := TRANSFER if _load == 2 or _collected == TRANSFER else _collected
	var caption: String = STOPS[_collection_route[active]][3]
	var action := "UNLOAD WASTE" if active == TRANSFER else "LIFT BIN"
	set_target(_bays[active], caption, action)
	var remaining: Array[Dictionary] = []
	for index in range(_collected, STOPS.size()):
		if index == active:
			continue
		var point := _bays[index].global_position
		remaining.append({"pos": Vector2(point.x, point.z), "color": TRANSFER_COLOR if index == TRANSFER else LINE_COLOR, "kind": "duty_stop"})
	city.set_activity_destination(Vector2(target_position.x, target_position.z), caption, TRANSFER_COLOR if active == TRANSFER else LINE_COLOR, remaining)
