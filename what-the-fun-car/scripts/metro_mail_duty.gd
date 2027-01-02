extends "res://scripts/fleet_duty.gd"

const Yard = preload("res://scripts/haul_yard.gd")
const TITLE := "Postcard Express"
const VARIANTS := [
	["metro_plaza", "apex_lobby", "midtown_cinema"],
	["grand_hotel", "beacon_walk", "harbor_cafe"],
	["railway_hotel", "sculpture_court", "arts_bookshop"],
	["botanical_gate", "pond_walk", "liberty_cafe"],
]
const BOXES := ["Sun mailbox", "Wave mailbox", "Peak mailbox"]
const DISTRICT_ROUTES := [[0, 1, 2], [1, 0, 2], [0, 2, 1], [1, 2, 0]]
const BAY_SIZE := Vector2(12, 22)
const DISTRICT_BAY_SIZE := Vector2(6, 8)
const TERMINAL_BAY_SIZE := Vector2(4, 8)
const SLOT := Vector3(-0.65, 1.49, 0)
const THROW_SECONDS := 0.68

var _bays: Array[Node3D] = []
var _boxes: Array[Node3D] = []
var _pending: Array[int] = []
var _active := 0
var _card: Node3D
var _launch: Vector3
var _elapsed := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-92, 0.76, 65))


func order_spawn() -> Transform3D:
	if district.is_empty():
		return spawn_transform()
	var stops: Array = DISTRICT_ROUTES[shift_seed % DISTRICT_ROUTES.size()]
	return ahead_of(_stop_pose(stops[0]), -17, 0.76)


func _at_terminal(index: int) -> bool:
	return not district.is_empty() and index == 2


func _bay_size(index: int) -> Vector2:
	if district.is_empty():
		return BAY_SIZE
	return TERMINAL_BAY_SIZE if _at_terminal(index) else DISTRICT_BAY_SIZE


func _stop_pose(index: int) -> Transform3D:
	if district.is_empty():
		var route: Array = VARIANTS[shift_seed % VARIANTS.size()]
		var stop := MetroCityRoads.taxi_poi_by_id(route[index])
		return curb_pose(stop.edge_id, stop.dist_m, stop.side, BAY_SIZE.x * 0.5, 0.01)
	if _at_terminal(index):
		var hub := facility("transit")
		return hub.pose.translated_local(hub.anchors.side_door + Vector3(1.65, 0.11, 8.25)).rotated_local(Vector3.UP, PI * 0.5)
	var id := district.to_snake_case() + ("_taxi_a" if index == 0 else "_taxi_b")
	var poi := MetroCityRoads.taxi_poi_by_id(id)
	return curb_pose(poi.edge_id, poi.dist_m + poi.side * 7.0, poi.side, 3.5, 0.01)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	if district.is_empty():
		_pending.assign(range(BOXES.size()))
	else:
		_pending.assign(DISTRICT_ROUTES[shift_seed % DISTRICT_ROUTES.size()])
	for index in BOXES.size():
		var box_offset := 7.0 if district.is_empty() else (6.75 if _at_terminal(index) else 5.5)
		var pose := _stop_pose(index)
		var bay := make_bay_at(pose, AppLocale.t(BOXES[index]), _bay_size(index))
		_bays.append(bay)
		var sign := bay.get_node("BaySign") as Label3D
		sign.position = Vector3(box_offset, 3, 0)
		sign.modulate = Yard.COLORS[index].lightened(0.3)
		var box := Yard.group(self, Vector3.ZERO)
		box.global_transform = pose.translated_local(Vector3(box_offset, 0.0 if _at_terminal(index) else 0.09, 0))
		_boxes.append(box)
		BAY_PARTS.block(box, Vector3(0, 0.54, 0), Vector3(0.22, 1.08, 0.2), Yard.INK)
		BAY_PARTS.block(box, Vector3(0, 1.35, 0), Vector3(1.23, 1.1, 0.92), Yard.COLORS[index])
		BAY_PARTS.block(box, SLOT, Vector3(0.08, 0.18, 0.68), Yard.INK)
		BAY_PARTS.block(box, Vector3(0, 1.95, 0), Vector3(1.35, 0.15, 1.04), Yard.INK)
		Yard.mark(box, index, Vector3(0, 1.35, 0.47), 1.0)
	_show_stop(_pending[0])


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _pending:
			_bays[index].get_node("BaySign").text = AppLocale.t(BOXES[index])


func _show_stop(index: int) -> void:
	_active = index
	var markers: Array[Dictionary] = []
	for other in _pending:
		if other != index:
			var point := _bays[other].global_position
			markers.append({"pos": Vector2(point.x, point.z), "color": Yard.COLORS[other], "kind": "duty_stop"})
	if _at_terminal(index):
		var hub := facility("transit")
		var approach := PackedVector2Array([hub.entrance])
		for local: Vector3 in [Vector3(0, 0, -1), Vector3(9, 0, -14)]:
			var at: Vector3 = hub.pose * local
			approach.append(Vector2(at.x, at.z))
		set_target(_bays[index], BOXES[index], "POST CARD")
		var goal := Vector2(target_position.x, target_position.z)
		approach.append(goal)
		(_track as MetroMap).set_activity_destination(goal, objective, LINE_COLOR, markers,
			MetroCityRoads.point_bounds(hub.footprint), target_position.y, approach)
	else:
		guide_to(_bays[index], BOXES[index], "POST CARD", markers)
	detail = "Drive through any marked bay"


func can_cycle_stop() -> bool:
	return _card == null and _pending.size() > 1


func cycle_stop() -> void:
	if can_cycle_stop():
		_pending.append(_pending.pop_front())
		_show_stop(_pending[0])


func describe_work() -> String:
	return "Delivered  ·  %d/%d" % [work_done, BOXES.size()]


func describe_quality(value: float) -> String:
	return "Rough events  ·  %d" % roundi(value)


func register_impact(impact: float) -> void:
	if impact > 4.0:
		quality += 1


func _nearby_box(car: ArcadeCar) -> int:
	for index in _pending:
		if inside_bay(car, _bays[index], _bay_size(index)):
			return index
	return -1


func vr_auto_work(car: ArcadeCar) -> void:
	operate(car)


func operate(car: ArcadeCar) -> void:
	if completed or _card != null:
		return
	var index := _nearby_box(car)
	if index < 0:
		return
	if index != _active:
		_show_stop(index)
	_launch = car.work_tip_world()
	_card = Yard.group(self, to_local(_launch))
	_elapsed = 0.0
	BAY_PARTS.block(_card, Vector3.ZERO, Vector3(0.92, 0.59, 0.05), Yard.IVORY)
	Yard.mark(_card, index, Vector3(0, 0, 0.035), 0.75)
	_card.global_basis = car.global_basis.orthonormalized()
	action_label = ""
	detail = "Postcard in flight"
	play_tool("postal_bell")


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	if _card == null:
		var index := _nearby_box(car)
		objective = BOXES[index if index >= 0 else _active]
		detail = "Throw now · keep moving" if index >= 0 else "Drive through any marked bay"
		return
	_elapsed += delta
	var t := minf(_elapsed / THROW_SECONDS, 1.0)
	var box := _boxes[_active]
	car.set_work_pose(sin(PI * t))
	_card.global_position = _launch.lerp(box.to_global(SLOT), t) + Vector3.UP * (8.8 * t * (1.0 - t))
	_card.rotation.z = TAU * t
	_card.rotation.x = -PI * 0.5 * t
	if t < 1.0:
		return
	_card.queue_free()
	_card = null
	play_tool("postal_slot")
	_bays[_active].hide()
	BAY_PARTS.block(box, Vector3(0.46, 2.35, 0), Vector3(0.07, 0.7, 0.07), Yard.INK)
	BAY_PARTS.block(box, Vector3(0.21, 2.56, 0), Vector3(0.5, 0.3, 0.06), Yard.RED)
	_pending.erase(_active)
	work_done += 1
	stage = work_done
	completed = _pending.is_empty()
	if not completed:
		_show_stop(_pending[0])
