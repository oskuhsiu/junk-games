extends "res://scripts/haul_duty.gd"

const TITLE := "Terminal Baggage Train"
const VARIANTS := [
	[Vector3(-56, 0.01, -394), Vector3.FORWARD],
	[Vector3(0, 0.01, -438), Vector3.RIGHT],
	[Vector3(56, 0.01, -397), Vector3.BACK],
	[Vector3(0, 0.01, -359), Vector3.LEFT],
]
const STOPS := ["Gold luggage", "Blue luggage", "Baggage claim"]
const BAY_SIZE := Vector2(14, 20)
const DRAWBAR := 1.82
const REAR_PIN := 1.14

var _starts: Array[Transform3D] = []


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-56, 0.76, -368))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	for index in STOPS.size():
		var site: Array = VARIANTS[(shift_seed + index) % VARIANTS.size()]
		var pose := Transform3D(Basis.looking_at(site[1]), site[0])
		var bay := make_bay_at(pose, AppLocale.t(STOPS[index]), BAY_SIZE)
		_bays.append(bay)
		if index < STOPS.size() - 1:
			_items.append(_cart(bay, index))
		else:
			for z: float in [-5.0, 5.0]:
				BAY_PARTS.block(bay, Vector3(7.3, 1.6, z), Vector3(0.18, 3.2, 0.18), Yard.INK)
			BAY_PARTS.block(bay, Vector3(7.3, 3.25, 0), Vector3(3.5, 0.3, 10.4), Yard.TEAL)
	_guide_to_stop()


func _cart(bay: Node3D, index: int) -> Node3D:
	var cart := Yard.group(self, Vector3.ZERO)
	cart.global_transform = bay.global_transform.translated_local(Vector3(5.9, 0, 3.2))
	BAY_PARTS.block(cart, Vector3(0, 0.38, 0), Vector3(1.55, 0.22, 2.25), Yard.STEEL)
	BAY_PARTS.block(cart, Vector3(0, 0.42, -1.46), Vector3(0.15, 0.14, 0.72), Yard.INK)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.73, 0.73]:
			BAY_PARTS.cylinder(cart, Vector3(x, 0.24, z), 0.24, 0.18, Yard.INK, 12).rotation.z = PI / 2
	for z: float in [-0.56, 0.48]:
		BAY_PARTS.block(cart, Vector3(0, 0.86, z), Vector3(1.24, 0.74, 0.81), Yard.COLORS[index])
		BAY_PARTS.block(cart, Vector3(0, 1.27, z), Vector3(0.4, 0.09, 0.13), Yard.INK)
		for x: float in [-0.42, 0.42]:
			BAY_PARTS.block(cart, Vector3(x, 0.86, z), Vector3(0.07, 0.76, 0.83), Yard.IVORY)
	return cart


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _bays.size():
			_bays[index].get_node("BaySign").text = AppLocale.t(STOPS[index])


func _guide_to_stop() -> void:
	guide_to(_bays[stage], STOPS[stage], "COUPLE" if stage < _items.size() else "UNCOUPLE")
	detail = "Slow to 15 km/h in the bay"


func describe_work() -> String:
	return "Carts  ·  %d/%d" % [work_done, _items.size()]


func describe_quality(value: float) -> String:
	return "Rough events  ·  %d" % roundi(value)


func register_impact(impact: float) -> void:
	if work_done > 0 and not locked and impact > 4.0:
		quality += 1


func _hitch(car: ArcadeCar, index: int) -> Transform3D:
	if index > 0:
		return _items[index - 1].global_transform.translated_local(Vector3.BACK * REAR_PIN)
	var pin := car.work_tip_world()
	pin.y = 0.01
	return Transform3D(Basis.looking_at(-car.global_basis.z.slide(Vector3.UP)), pin)


func sync_cargo(car: ArcadeCar) -> void:
	for index in work_done:
		var wagon := _items[index]
		var hitch := _hitch(car, index)
		var pull := wagon.global_position - hitch.origin
		var angle := clampf(hitch.basis.z.signed_angle_to(pull, Vector3.UP), -1.15, 1.15)
		wagon.global_transform = hitch.rotated_local(Vector3.UP, angle).translated_local(Vector3.BACK * DRAWBAR)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if completed:
		return
	if park_lock:
		super.advance(delta, car, brake_input)
		return
	sync_cargo(car)
	if _parked_for_work(car):
		detail = "Ready to couple" if stage < _items.size() else "Ready to uncouple"
	else:
		detail = "Slow to 15 km/h in the bay"


func _parked_for_work(car: ArcadeCar) -> bool:
	return ready_in_bay(car, _bays[stage], BAY_SIZE)


func operate(car: ArcadeCar) -> void:
	if completed or locked or not _parked_for_work(car):
		return
	_starts.clear()
	for wagon in _items:
		_starts.append(wagon.global_transform)
	if stage < _items.size():
		_begin("couple", 0.85, "Coupling cart")
		play_tool("hitch_lock")
	else:
		_begin("release train", 1.1, "Unloading luggage")
		play_tool("hitch_release")


func _move_equipment(car: ArcadeCar, t: float, stroke: float) -> void:
	car.set_work_pose(stroke)
	var progress := smoothstep(0, 1, t)
	if stage < _items.size():
		var coupled := _hitch(car, stage).translated_local(Vector3.BACK * DRAWBAR)
		_items[stage].global_transform = _starts[stage].interpolate_with(coupled, progress)
	else:
		for index in _items.size():
			var parking := _bays[stage].global_transform.translated_local(Vector3(6.1, 0, index * 3.0 - 1.5))
			_items[index].global_transform = _starts[index].interpolate_with(parking, progress)


func _finish_operation(_car: ArcadeCar) -> void:
	if stage < _items.size():
		_bays[stage].hide()
		work_done += 1
		drive_factor = 1.0 - 0.12 * work_done
	stage += 1
	completed = stage == STOPS.size()
	if not completed:
		_guide_to_stop()
