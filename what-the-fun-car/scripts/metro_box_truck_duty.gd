extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Yard = preload("res://scripts/haul_yard.gd")
const TITLE := "Exhibition Deliveries"
const VARIANTS := [
	{"district": "Harborfront", "name": "Harbor Freight Yard", "cargo": "Exhibition cargo"},
	{"district": "Arts District", "name": "Gallery Receiving", "cargo": "Fragile artifacts"},
	{"district": "Financial Core", "name": "Exhibition Service Dock", "cargo": "Display stands"},
	{"district": "Transit Quarter", "name": "Terminal Freight Yard", "cargo": "Packing material"},
]
const BAY_SIZE := Vector2(4.6, 9.0)
const APRON := Rect2(-7.0, -8.05, 14.0, 19.0)
const APRON_HEIGHT := 0.11
const WORK_REACH := 6.0
const PARK_SPEED := 1.8 / 3.6
const APPROACH_DISTANCE := 18.0
const EXIT_GAP := 30.0
const FEEDBACK_SECONDS := 2.2
const LOADING_SECONDS := 2.1
const DELIVERY_SECONDS := 1.35
const CARGO_SLOTS := [Vector3(-0.53, 0.25, 1.04), Vector3(0.53, 0.25, 1.04), Vector3(0.0, 0.25, 2.05)]

var _bays: Array[Node3D] = []
var _sites: Array[Dictionary] = []
var _cargo: Array[Node3D] = []
var _signs: Array[Label3D] = []
var _pending: Dictionary[String, int] = {}
var _departure: Dictionary
var _active := 0
var _feedback_remaining := 0.0
var _transfer_elapsed := 0.0
var _cargo_space := Node3D.new()


static func spawn_transform() -> Transform3D:
	return City.Facilities.by_id("harbor_freight_yard").bay_pose.translated_local(Vector3(0, 0.64, 6.5))


func _pickup() -> Dictionary:
	if not district.is_empty():
		return facility("warehouse")
	return City.Facilities.by_id(VARIANTS[shift_seed % VARIANTS.size()].name.to_snake_case())


func order_spawn() -> Transform3D:
	var pickup := _pickup()
	return pickup.bay_pose.translated_local(Vector3(0, 0.76 if pickup.outer else 0.64, 6.5))


func _add_stop(site: Dictionary, cargo: String) -> void:
	var pose: Transform3D = site.bay_pose
	var fixed: bool = site.outer and site.kind == "warehouse"
	match site.kind:
		"transit":
			pose = site.pose.translated_local(site.anchors.pickup_b + Vector3.UP * APRON_HEIGHT)
		"er":
			pose = site.pose.translated_local(Vector3(10.5, APRON_HEIGHT, -11))
		"police":
			pose = site.pose.translated_local(Vector3(-12, APRON_HEIGHT, -10)).rotated_local(Vector3.UP, PI * 0.5)
	var bay := make_bay_at(pose, "", site.bay.size if fixed else BAY_SIZE)
	if not site.outer:
		BAY_PARTS.block(bay, Vector3(0.0, -0.025, APRON.get_center().y), Vector3(APRON.size.x, 0.05, APRON.size.y), Color("4e585d"))
	Yard.dock(bay, _sites.size() - 1, fixed)
	_bays.append(bay)
	_sites.append({"id": site.id, "name": site.name, "district": site.district, "cargo": cargo})


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	add_child(_cargo_space)
	var rng := RandomNumberGenerator.new()
	rng.seed = shift_seed
	_add_stop(_pickup(), VARIANTS[0].cargo)
	if district.is_empty():
		var available := VARIANTS.duplicate()
		available.remove_at(shift_seed % available.size())
		for stop in rng.randi_range(1, available.size()):
			var receiver: Dictionary = available.pop_at(rng.randi_range(0, available.size() - 1))
			_add_stop(City.Facilities.by_id(receiver.name.to_snake_case()), receiver.cargo)
	else:
		var receivers := ["transit", "er", "police"]
		var count := 1 + shift_seed % receivers.size()
		for stop in count:
			var receiver := facility(receivers[stop])
			if stop == count - 1 and shift_seed & 8:
				var warehouses := City.Facilities.outer_sites().filter(func(site: Dictionary) -> bool:
					return site.kind == "warehouse" and site.district != district)
				receiver = warehouses[rng.randi_range(0, warehouses.size() - 1)]
			_add_stop(receiver, VARIANTS[stop + 1].cargo)
	for index in _sites.size():
		var bay := _bays[index]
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
		_pending[_sites[index + 1].id] = index + 1
		_cargo.append(Yard.parcel(_bays[0], Vector3(3.6, 0.8, (index - 1) * 1.55), index))
	_show_stop(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _signs.size():
			_signs[index].text = AppLocale.t(_sites[index].cargo if index == 0 or _sites[index].id in _pending else "Cargo received")


func can_cycle_stop() -> bool:
	return stage > 0 and not locked and _pending.size() > 1


func cycle_stop() -> void:
	if can_cycle_stop():
		var stops := _pending.values()
		_show_stop(stops[(stops.find(_active) + 1) % stops.size()])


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
	if car.reverse_gear and car.speed_kph > 0.25 and not _departure.is_empty():
		_signal_dock_exit(car)
	_feedback_remaining = maxf(0.0, _feedback_remaining - delta)
	if completed or _feedback_remaining > 0.0:
		return
	var index := _approach(car)
	if index < 0 or (stage > 0 and _sites[index].id not in _pending):
		objective = _sites[_active].cargo
		detail = _sites[_active].district
		return
	objective = _sites[index].cargo
	detail = _parking_instruction(_bays[index], car)
	if detail.is_empty():
		detail = "Ready to load" if stage == 0 else "Ready to unload"


func _signal_dock_exit(car: ArcadeCar) -> void:
	var curb := Vector3(_departure.entrance.x, _departure.pose.origin.y, _departure.entrance.y)
	if car.global_position.distance_squared_to(curb) > APPROACH_DISTANCE * APPROACH_DISTANCE:
		return
	var along := Vector3(_departure.dir.x, 0, _departure.dir.y)
	for driver in (_track as City).actors.traffic_cars:
		var offset: Vector3 = curb - driver.pos
		if absf(offset.y) > City.CityActors.LAYER_CLEARANCE or along.dot(driver.forward) < 0.9:
			continue
		var gap: float = along.dot(offset) - driver.half_len
		if gap > 0 and gap < EXIT_GAP and absf(offset.dot(_departure.pose.basis.z)) < 7.0:
			driver.hold = maxf(driver.hold, City.CityActors.TRAFFIC_INTERVAL)


func _approach(car: ArcadeCar) -> int:
	var docks := range(1) if stage == 0 else range(1, _bays.size())
	for index: int in docks:
		if car.global_position.distance_squared_to(_bays[index].global_position) <= APPROACH_DISTANCE * APPROACH_DISTANCE:
			return index
	return -1


func _parked_for_work(car: ArcadeCar) -> bool:
	var index := _approach(car)
	return index >= 0 and (stage == 0 or _sites[index].id in _pending) and _parking_instruction(_bays[index], car).is_empty()


func operate(car: ArcadeCar) -> void:
	if completed or park_lock:
		return
	var index := _approach(car)
	if index < 0:
		detail = "Pull up beside the freight dock"
		return
	if stage > 0 and _sites[index].id not in _pending:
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
	_departure = City.Facilities.by_id(_sites[_active].id)
	if stage == 0:
		for index in _cargo.size():
			var parcel := _cargo[index]
			parcel.reparent(_cargo_space, false)
			parcel.position = CARGO_SLOTS[index]
	else:
		var parcel := _cargo[_active - 1]
		parcel.reparent(bay, false)
		parcel.position = Vector3(3.6, 0.8, 0.0)
		_pending.erase(_sites[_active].id)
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
		_show_stop(_pending.values()[0])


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
	if not district.is_empty() and absf(offset.x) > BAY_SIZE.x * 0.5:
		return "Pull up beside the freight dock"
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
	for stop in _pending.values():
		if stop != index:
			var pos := _bays[stop].global_position
			remaining.append({"pos": Vector2(pos.x, pos.z), "color": Yard.COLORS[stop - 1], "kind": "duty_stop"})
	var receiver := City.Facilities.by_id(site.id)
	var approach := PackedVector2Array()
	if receiver.outer and receiver.kind != "warehouse":
		var inward: Vector3 = -receiver.pose.basis.z
		var handle := point.distance_to(receiver.entrance) * 0.45
		var turn := Curve2D.new()
		turn.add_point(receiver.entrance, Vector2.ZERO, Vector2(inward.x, inward.z) * handle)
		turn.add_point(point, Vector2(basis.z.x, basis.z.z) * handle)
		approach = turn.tessellate_even_length(5, 1.5)
		apron_area = apron_area.merge(City.Roads.point_bounds(approach))
	var surface: float = receiver.pose.origin.y + APRON_HEIGHT
	(_track as City).set_activity_destination(point, site.name, LINE_COLOR if index == 0 else Yard.COLORS[index - 1],
		remaining, apron_area, surface, approach)
	detail = site.district
	_feedback_remaining = 0.0
