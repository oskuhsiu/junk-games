extends "res://scripts/haul_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const CALL := ["night_market_collection_v2", "Night Market Collection", "Collect the three night market bins in any order. The truck holds two, so unload at the transfer station along the way."]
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

var _waste: Array[Node3D] = []
var _collected: Array[int] = []
var _choices: Array[int] = []
var _active := 0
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


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	if shift_seed >= 0:
		_collection_route = COLLECTION_ROUTES[shift_seed % COLLECTION_ROUTES.size()]
	for index: int in _collection_route:
		var transfer := index == TRANSFER
		var size := TRANSFER_BAY_SIZE if transfer else BIN_BAY_SIZE
		var bay := make_bay_at(_stop_pose(index), AppLocale.t(STOPS[index][3]), size)
		var direction := City.Guidance.add_work_direction(bay, [1.65, -1.65], TRANSFER_COLOR if transfer else LINE_COLOR)
		direction.scale.x = 0.85
		_bays.append(bay)
	for i in TRANSFER:
		_items.append(Yard.refuse_bin(_bays[i], i))
	Yard.hopper(_bays[TRANSFER])
	for i in TRANSFER:
		var bale := BAY_PARTS.block(_bays[TRANSFER], Vector3.ZERO, Vector3(0.79, 0.54, 0.66), Yard.COLORS[i])
		bale.hide()
		_waste.append(bale)
	_show_order()


func _aligned(car: ArcadeCar, bay: Node3D) -> bool:
	var half_size := (TRANSFER_BAY_SIZE if bay == _bays[TRANSFER] else BIN_BAY_SIZE) * 0.5
	var local := bay.to_local(car.global_position)
	return car.grounded and car.speed_kph < 1.0 and absf(local.x) <= half_size.x and absf(local.z) <= half_size.y and car.global_basis.z.dot(bay.global_basis.z) >= PARK_ALIGNMENT


func _parked_stop(car: ArcadeCar) -> int:
	for index in _bays.size():
		if _aligned(car, _bays[index]):
			return index
	return -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _bays.size():
			var sign := _bays[index].get_node("BaySign") as Label3D
			sign.text = AppLocale.t("Bin collected" if index in _collected else STOPS[_collection_route[index]][3])


func can_cycle_stop() -> bool:
	return not locked and _choices.size() > 1


func cycle_stop() -> void:
	if can_cycle_stop():
		_show_stop(_choices[(_choices.find(_active) + 1) % _choices.size()])


func describe_detail() -> String:
	var load := AppLocale.t("%d/2 loaded") % _load
	return load if detail.is_empty() else "%s · %s" % [load, AppLocale.t(detail)]


func describe_work() -> String:
	return AppLocale.t("%d/%d delivered") % [work_done, TRANSFER]


func describe_quality(value: float) -> String:
	return AppLocale.t("%d full-load attempt" if value == 1 else "%d full-load attempts") % int(value)


func _show_order() -> void:
	_choices.clear()
	completed = work_done == TRANSFER
	if completed:
		objective = "Shift complete"
		action_label = ""
		(_track as City).clear_activity_destination(false)
		return
	if _load < 2:
		for index in TRANSFER:
			if index not in _collected:
				_choices.append(index)
	if _load > 0:
		_choices.append(TRANSFER)
	_show_stop(_choices[0])


func _show_stop(active: int) -> void:
	_active = active
	var caption: String = STOPS[_collection_route[active]][3]
	set_target(_bays[active], caption, "UNLOAD WASTE" if active == TRANSFER else "LIFT BIN")
	detail = ""
	_hint_time = 0.0
	var remaining: Array[Dictionary] = []
	for index in STOPS.size():
		if index == active or index in _collected:
			continue
		var point := _bays[index].global_position
		remaining.append({"pos": Vector2(point.x, point.z), "color": TRANSFER_COLOR if index == TRANSFER else LINE_COLOR, "kind": "duty_stop"})
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, TRANSFER_COLOR if active == TRANSFER else LINE_COLOR, remaining)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	super.advance(delta, car, brake_input)
	if completed or locked:
		return
	var parked := _parked_stop(car)
	var index := parked if parked in _choices else _active
	objective = STOPS[_collection_route[index]][3]
	action_label = "UNLOAD WASTE" if index == TRANSFER else "LIFT BIN"
	if parked in _choices and _hint_time == 0.0:
		detail = "Ready to unload" if parked == TRANSFER else "Ready to lift"


func operate(car: ArcadeCar) -> void:
	if completed or locked:
		return
	var parked := _parked_stop(car)
	if parked not in _choices:
		if parked in _collected:
			_feedback("Bin collected")
		elif parked >= 0 and _load == 2:
			quality += 1
			_feedback("Body full · empty at transfer")
		else:
			_feedback("Stop at the marked bin or transfer hopper")
		return
	if parked != _active:
		_show_stop(parked)
	if parked == TRANSFER:
		_begin("tip load", 1.18, "Emptying at transfer")
		play_tool("tip_load", 170, 56, 0.88, 0.62)
	else:
		_begin("lift bin", 1.6, "Lift and compact")
		play_tool("bin_lift", 138, 390, 0.58, 0.22)


func _move_equipment(car: ArcadeCar, t: float, stroke: float) -> void:
	car.set_work_pose(stroke, 0, t)
	if _phase == "lift bin":
		var spot := _bays[_active].to_global(Vector3(1.50, 0, 2.9))
		var up := sin(PI * smoothstep(0.19, 0.87, t))
		_items[_active].global_position = spot.lerp(car.work_tip_world(), stroke) + Vector3.UP * 1.65 * up
		_items[_active].rotation.x = -2.2 * up
	else:
		var throw_progress := smoothstep(0.18, 0.93, t)
		for index in range(work_done, _collected.size()):
			var i := _collected[index]
			var bale := _waste[i]
			bale.visible = t > 0.18
			var landing := _bays[TRANSFER].to_global(Vector3(3.4, 0.96, 1.22 + i * 0.90))
			bale.global_position = car.work_tip_world().lerp(landing, throw_progress) + Vector3.UP * sin(PI * throw_progress) * 1.6


func _finish_operation(_car: ArcadeCar) -> void:
	if _phase == "lift bin":
		_collected.append(_active)
		_items[_active].hide()
		_bays[_active].get_node("WorkDirection").hide()
		var sign := _bays[_active].get_node("BaySign") as Label3D
		sign.text = AppLocale.t("Bin collected")
		sign.modulate = TRANSFER_COLOR
		_load += 1
	else:
		work_done += _load
		_load = 0
	drive_factor = 1.0 - 0.17 * _load
	stage += 1
	_show_order()
