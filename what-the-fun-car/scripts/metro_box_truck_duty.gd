extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Yard = preload("res://scripts/haul_yard.gd")
const TITLE := "Exhibition Deliveries"
const VARIANTS := [
	{"edge": "mid_e__harbor_gate", "distance": 44.0, "side": 1.0, "district": "Harborfront", "name": "Harbor Freight Yard", "cargo": "Exhibition cargo"},
	{"edge": "arts_hub__liberty_e", "distance": 52.0, "side": -1.0, "district": "Arts District", "name": "Gallery Receiving", "cargo": "Fragile artifacts"},
	{"edge": "fin_w_n__core_w_n", "distance": 42.0, "side": -1.0, "district": "Financial Core", "name": "Exhibition Service Dock", "cargo": "Display stands"},
	{"edge": "transit_w__fin_w_n", "distance": 36.0, "side": -1.0, "district": "Transit Quarter", "name": "Terminal Freight Yard", "cargo": "Packing material"},
]
const BAY_SIZE := Vector2(4.6, 9.0)
const APRON := Rect2(-7.0, -8.05, 14.0, 19.0)
const APRON_HEIGHT := 0.11
const WORK_REACH := 6.0
const PARK_SPEED := 1.8 / 3.6
const APPROACH_DISTANCE := 18.0
const FEEDBACK_SECONDS := 2.2
const LOADING_SECONDS := 2.1
const DELIVERY_SECONDS := 1.35
const CARGO_SLOTS := [Vector3(-0.53, 0.25, 1.04), Vector3(0.53, 0.25, 1.04), Vector3(0.0, 0.25, 2.05)]

var _bays: Array[Node3D] = []
var _sites: Array[Dictionary] = []
var _cargo: Array[Node3D] = []
var _signs: Array[Label3D] = []
var _pending: Array[int] = []
var _active := 0
var _feedback_remaining := 0.0
var _transfer_elapsed := 0.0
var _cargo_space := Node3D.new()


static func spawn_transform() -> Transform3D:
	return _bay_pose(VARIANTS[0]).translated_local(Vector3(0.0, 0.64, 6.5))


static func _bay_pose(site: Dictionary) -> Transform3D:
	var edge := Roads.edge_by_id(site.edge)
	var sample := Roads.sample_edge(edge, site.distance)
	var forward: Vector2 = sample.right * site.side
	var center: Vector2 = sample.pos + forward * (edge.width * 0.5 + 10.0)
	return Transform3D(Basis.looking_at(Vector3(forward.x, 0.0, forward.y)), Vector3(center.x, APRON_HEIGHT, center.y))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	add_child(_cargo_space)
	var rng := RandomNumberGenerator.new()
	rng.seed = shift_seed
	var available := VARIANTS.duplicate()
	var pickup: Dictionary = available.pop_at(shift_seed % available.size()).duplicate()
	pickup.cargo = VARIANTS[0].cargo
	_sites.append(pickup)
	for stop in rng.randi_range(1, available.size()):
		_sites.append(available.pop_at(rng.randi_range(0, available.size() - 1)))
	for index in _sites.size():
		var bay := make_bay_at(_bay_pose(_sites[index]), "", BAY_SIZE)
		_bays.append(bay)
		BAY_PARTS.block(bay, Vector3(0.0, -0.025, APRON.get_center().y), Vector3(APRON.size.x, 0.05, APRON.size.y), Color("4e585d"))
		Yard.dock(bay, index - 1)
		var sign := Label3D.new()
		sign.text = AppLocale.t(_sites[index].cargo)
		sign.font = AppLocale.body_font()
		sign.font_size = 48
		sign.pixel_size = 0.009
		sign.modulate = LINE_COLOR if index == 0 else Yard.COLORS[index - 1]
		sign.outline_modulate = Yard.INK
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = Vector3(3.7, 3.3, 0.95)
		bay.add_child(sign)
		_signs.append(sign)
	for index in range(_sites.size() - 1):
		_pending.append(index + 1)
		_cargo.append(Yard.parcel(_bays[0], Vector3(3.6, 0.8, (index - 1) * 1.55), index))
	_show_stop(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _signs.size():
			_signs[index].text = AppLocale.t(_sites[index].cargo if index == 0 or index in _pending else "Cargo received")


func can_cycle_stop() -> bool:
	return stage > 0 and not locked and _pending.size() > 1


func cycle_stop() -> void:
	if can_cycle_stop():
		_show_stop(_pending[(_pending.find(_active) + 1) % _pending.size()])


func describe_work() -> String:
	return "Delivered  ·  %d/%d" % [work_done, _cargo.size()]


func describe_quality(value: float) -> String:
	return "No cargo damage" if value == 0.0 else "Cargo damage  ·  %d" % roundi(value)


func sync_cargo(car: ArcadeCar) -> void:
	_cargo_space.global_transform = car.global_transform


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	sync_cargo(car)
	if park_lock:
		_advance_transfer(delta, car)
		return
	_feedback_remaining = maxf(0.0, _feedback_remaining - delta)
	if completed or _feedback_remaining > 0.0:
		return
	var index := _approach(car)
	if index < 0 or (stage > 0 and index not in _pending):
		objective = _sites[_active].cargo
		detail = _sites[_active].district
		return
	objective = _sites[index].cargo
	detail = _parking_instruction(_bays[index], car)
	if detail.is_empty():
		detail = "Ready to load" if stage == 0 else "Ready to unload"


func _approach(car: ArcadeCar) -> int:
	var docks := range(1) if stage == 0 else range(1, _bays.size())
	for index: int in docks:
		if car.global_position.distance_squared_to(_bays[index].global_position) <= APPROACH_DISTANCE * APPROACH_DISTANCE:
			return index
	return -1


func _parked_for_work(car: ArcadeCar) -> bool:
	var index := _approach(car)
	return index >= 0 and (stage == 0 or index in _pending) and _parking_instruction(_bays[index], car).is_empty()


func operate(car: ArcadeCar) -> void:
	if completed or park_lock:
		return
	var index := _approach(car)
	if index < 0:
		detail = "Pull up beside the freight dock"
		return
	if stage > 0 and index not in _pending:
		_feedback("Cargo received")
		return
	detail = _parking_instruction(_bays[index], car)
	if not detail.is_empty():
		return
	if index != _active:
		_show_stop(index)
	park_lock = true
	_transfer_elapsed = 0.0
	_feedback_remaining = 0.0
	detail = "Loading cargo" if stage == 0 else "Unloading cargo"
	action_label = ""
	play_tool("cargo_latch")


func _advance_transfer(delta: float, car: ArcadeCar) -> void:
	var loading := stage == 0
	var duration := LOADING_SECONDS if loading else DELIVERY_SECONDS
	_transfer_elapsed = minf(duration, _transfer_elapsed + delta)
	var t := _transfer_elapsed / duration
	var door := minf(t, 1.0 - t) * 6.0
	car.set_work_pose(door)
	var bay := _bays[_active]
	for index in range(0 if loading else _active - 1, _cargo.size() if loading else _active):
		var delay := index * 0.09 if loading else 0.0
		var progress := smoothstep(0.16 + delay, 0.64 + delay, t)
		var move := progress if loading else 1.0 - progress
		var dock := bay.to_global(Vector3(3.6, 0.8, (index - 1) * 1.55 if loading else 0.0))
		_cargo[index].global_position = _parcel_position(car, dock, CARGO_SLOTS[index], move)
	if t < 1.0:
		return
	park_lock = false
	if stage == 0:
		for index in _cargo.size():
			var parcel := _cargo[index]
			parcel.reparent(_cargo_space, false)
			parcel.position = CARGO_SLOTS[index]
	else:
		var parcel := _cargo[_active - 1]
		parcel.reparent(bay, false)
		parcel.position = Vector3(3.6, 0.8, 0.0)
		_pending.erase(_active)
		_signs[_active].text = AppLocale.t("Cargo received")
		_signs[_active].modulate = Color("66e1d3")
		work_done += 1
	play_tool("dock_plate")
	stage += 1
	drive_factor = 1.0 - 0.08 * _pending.size()
	completed = _pending.is_empty()
	if completed:
		action_label = ""
		(_track as City).clear_activity_destination(false)
	else:
		_show_stop(_pending[0])


func _parcel_position(car: ArcadeCar, dock: Vector3, slot: Vector3, progress: float) -> Vector3:
	var start := car.to_local(dock)
	var side := 1.8 if start.x >= 0.0 else -1.8
	var points: Array[Vector3] = [
		start, Vector3(side, start.y, start.z), Vector3(side, 0.28, 3.35),
		Vector3(0.0, 0.28, 3.35), slot,
	]
	var segment := mini(floori(progress * 4.0), 3)
	return car.to_global(points[segment].lerp(points[segment + 1], progress * 4.0 - segment))


func _parking_instruction(bay: Node3D, car: ArcadeCar) -> String:
	var pose := bay.global_transform.affine_inverse() * car.global_transform
	var offset := Vector2(pose.origin.x, pose.origin.z)
	var footprint := ArcadeCar.footprint_bounds(car.hull_footprint(), pose)
	if offset.length_squared() > WORK_REACH * WORK_REACH or not APRON.encloses(footprint) or footprint.intersects(Yard.DOCK_FOOTPRINT):
		return "Pull up beside the freight dock"
	if not car.grounded or car.linear_velocity.length_squared() > PARK_SPEED * PARK_SPEED:
		return "Stop to transfer cargo"
	return ""


func register_impact(_impact: float) -> void:
	if stage > 0 and not completed:
		quality += 1.0
		_feedback("%s · Cargo damaged" % _sites[_active].district)


func _feedback(message: String) -> void:
	detail = message
	_feedback_remaining = FEEDBACK_SECONDS


func _show_stop(index: int) -> void:
	_active = index
	var site := _sites[index]
	var bay := _bays[index]
	set_target(bay, site.cargo, "LOAD CARGO" if stage == 0 else "DELIVER CARGO")
	var point := Vector2(target_position.x, target_position.z)
	var basis := bay.global_basis
	var apron_area := Transform2D(Vector2(basis.x.x, basis.x.z), Vector2(basis.z.x, basis.z.z), point) * APRON
	var remaining: Array[Dictionary] = []
	for stop in _pending:
		if stop != index:
			var pos := _bays[stop].global_position
			remaining.append({"pos": Vector2(pos.x, pos.z), "color": Yard.COLORS[stop - 1], "kind": "duty_stop"})
	(_track as City).set_activity_destination(point, site.name, LINE_COLOR if index == 0 else Yard.COLORS[index - 1], remaining, apron_area, APRON_HEIGHT)
	detail = site.district
	_feedback_remaining = 0.0
