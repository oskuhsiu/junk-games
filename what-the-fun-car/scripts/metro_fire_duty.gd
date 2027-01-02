extends "res://scripts/fleet_duty.gd"

enum Spot { WAIT = -1, CRATES, LEFT, RIGHT }

const City = preload("res://scripts/metro_city.gd")
const TITLE := "Alley Fires"
const START := Vector3(-242.0, 0.76, 172.0)
const BAY_A := Vector3(-243.2, 0.09, 200.0)
const BAY_B := Vector3(-236.8, 0.09, 280.0)
const REFILL := Vector3(-234.0, 0.09, 240.0)
const BAY_NAMES := ["Fire Bay A", "Fire Bay B"]
const REFILL_NAME := "Passage Refill"
const BAY_SIZE := Vector2(5.4, 9.4)
const PARK_SPEED := 1.8 / 3.6
const HOSE_ASSIST_ANGLE := PI / 3.0
const SWEEP_SECONDS := 0.48
const TANK_CAPACITY := 100.0
const WATER_PER_FIRE := 36.0
const PUMP_RATE := 16.0
const VARIANTS := [[WATER_PER_FIRE, 0.0], [0.0, WATER_PER_FIRE], [44.0, 28.0], [58.0, 42.0], [WATER_PER_FIRE, WATER_PER_FIRE]]
const FIRE_STREETS := {
	"West End": ["warehouse", "repair", "warehouse", 60.0],
	"East Shore": ["police", "warehouse", "warehouse", -70.0],
	"Northgate": ["police", "warehouse", "warehouse", -70.0],
	"Southbank": ["transfer", "er", "er", -58.0],
	"North Heights": ["er", "transit", "er", 264.0],
	"Foundry Row": ["transit", "warehouse", "transit", 50.0],
	"Quayside": ["er", "transit", "er", 146.0],
	"South Gardens": ["warehouse", "repair", "repair", -64.0],
}
const STREET_INSET := 4.6

var _bays: Array[Node3D] = []
var _fire_directions: Array[Node3D] = []
var _refill_bay: Node3D
var _refill_name := REFILL_NAME
var _destination: Node3D
var _remaining: Array[float] = []
var _required: Array
var _fire_total := 2
var _water := TANK_CAPACITY
var _refills := 0
var _active_fire := 0
var _last_cleared := 0
var _spot := Spot.CRATES
var _sweep := 0.5
var _pedals_held := false
var _wait_for_release := false


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), START)


func order_spawn() -> Transform3D:
	if district.is_empty():
		if VARIANTS[shift_seed % VARIANTS.size()][0] == 0.0:
			return Transform3D(Basis.IDENTITY, Vector3(BAY_B.x, START.y, BAY_B.z + 16.0))
		return spawn_transform()
	return district_street_pose(FIRE_STREETS[district][0], -16.0, STREET_INSET, START.y)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var poses: Array[Transform3D]
	var refill_pose: Transform3D
	_required = VARIANTS[shift_seed % VARIANTS.size()]
	if district.is_empty():
		poses = [Transform3D(Basis(Vector3.UP, PI), BAY_A), Transform3D(Basis.IDENTITY, BAY_B)]
		refill_pose = Transform3D(Basis.IDENTITY, REFILL)
	else:
		var streets: Array = FIRE_STREETS[district]
		for index in 2:
			poses.append(district_street_pose(streets[index], 0.0, STREET_INSET, BAY_A.y))
		refill_pose = district_street_pose(streets[2], streets[3], STREET_INSET, REFILL.y)
		_refill_name = "Hydrant"
		if _required.has(0.0):
			_required = [maxf(_required[0], WATER_PER_FIRE * 0.5), maxf(_required[1], WATER_PER_FIRE * 0.5)]
	for index in poses.size():
		var bay := make_bay_at(poses[index], AppLocale.t(BAY_NAMES[index]), BAY_SIZE)
		bay.get_node("BaySign").position.x = 1.8
		_bays.append(bay)
		_fire_directions.append(City.Guidance.add_work_direction(bay, [2.6, 0.0, -2.6], Color("8ff5ff")))
	_refill_bay = make_bay_at(refill_pose, AppLocale.t(_refill_name), BAY_SIZE)
	if not district.is_empty():
		_build_hydrant()
	_world = SCENERY.new()
	add_child(_world)
	_world.setup_fire_sites(poses)
	_remaining = [_required[0], _required[1] * 0.5, _required[1] * 0.5]
	for index in _required.size():
		if _required[index] == 0.0:
			_fire_total -= 1
			_fire_directions[index].hide()
	for spot in _remaining.size():
		if _remaining[spot] == 0.0:
			_world.set_fire(spot, 0.0)
	_show_work(order_spawn().origin)


func _build_hydrant() -> void:
	var hydrant := Node3D.new()
	hydrant.name = "Hydrant"
	_refill_bay.add_child(hydrant)
	hydrant.position.x = STREET_INSET - 0.75 if district == "North Heights" else STREET_INSET + 0.75
	BAY_PARTS.cylinder(hydrant, Vector3.UP * 0.07, 0.37, 0.14, SCENERY.INK, 12)
	BAY_PARTS.cylinder(hydrant, Vector3.UP * 0.63, 0.26, 1.12, SCENERY.RED, 12)
	BAY_PARTS.cylinder(hydrant, Vector3.UP * 1.13, 0.32, 0.16, SCENERY.GOLD, 12)
	BAY_PARTS.cylinder(hydrant, Vector3.UP * 1.28, 0.16, 0.15, SCENERY.RED, 6)
	BAY_PARTS.cylinder(hydrant, Vector3.UP * 0.74, 0.16, 0.88, SCENERY.RED, 12).rotation.z = PI * 0.5
	for side: float in [-1.0, 1.0]:
		BAY_PARTS.cylinder(hydrant, Vector3(side * 0.42, 0.74, 0), 0.19, 0.13, SCENERY.IVORY, 8).rotation.z = PI * 0.5


func describe_work() -> String:
	if completed:
		return "Fires out  ·  %d/%d   /   Refills  ·  %d" % [work_done, _fire_total, _refills]
	var states := PackedStringArray()
	for index in _required.size():
		var remaining := _site_water(index)
		states.append("Out" if remaining == 0.0 else "%d%%" % floori((1.0 - remaining / _required[index]) * 100.0))
	return "A  ·  %s   /   B  ·  %s" % [states[0], states[1]]


func describe_quality(value: float) -> String:
	return "Wasted  ·  %.1f%%" % value


func quality_scale() -> float:
	return 10.0


func hose_focus() -> Vector3:
	return _bays[_active_fire].to_global(SCENERY.TARGET_OFFSET)


func _site_water(index: int) -> float:
	return _remaining[Spot.CRATES] if index == 0 else _remaining[Spot.LEFT] + _remaining[Spot.RIGHT]


func _facing_fire(car: ArcadeCar, fire: int) -> bool:
	return car.global_basis.z.dot(_bays[fire].global_basis.z) >= cos(HOSE_ASSIST_ANGLE)


func _parked_for_work(car: ArcadeCar) -> bool:
	if work_done == _fire_total:
		return _parked_at(_bays[_last_cleared], car)
	if _water < TANK_CAPACITY and _parked_at(_refill_bay, car):
		return true
	var fire := _nearest_fire(car.global_position)
	return _water > 0.0 and _parked_at(_bays[fire], car) and _facing_fire(car, fire)


func vr_tool_active() -> bool:
	return pump_on


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	_pedals_held = throttle_input > 0.0 or brake_input > 0.0
	if not _pedals_held:
		_wait_for_release = false
		park_lock = false
	if park_lock:
		return
	if not pump_on:
		_show_work(car.global_position)
		return
	var aligned := _facing_fire(car, _active_fire)
	var side := _sweep
	if _active_fire == 1:
		if _wait_for_release:
			detail = "Release pedals"
			return
		if brake_input > throttle_input and _remaining[Spot.LEFT] > 0.0:
			_spot = Spot.LEFT
		elif throttle_input > brake_input and _remaining[Spot.RIGHT] > 0.0:
			_spot = Spot.RIGHT
		if _spot == Spot.WAIT:
			detail = _sweep_hint()
			return
		side = 0.0 if _spot == Spot.LEFT else 1.0
		_sweep = move_toward(_sweep, side, delta / SWEEP_SECONDS)
	_world.spray_from(car, _active_fire, _sweep, aligned)
	if _sweep != side:
		return
	var used := minf(_water, PUMP_RATE * delta)
	if aligned:
		used = minf(used, _remaining[_spot])
		_remaining[_spot] -= used
		if is_zero_approx(_remaining[_spot]):
			_remaining[_spot] = 0.0
		var required: float = _required[0] if _active_fire == 0 else _required[1] * 0.5
		_world.set_fire(_spot, _remaining[_spot] / required)
		detail = "Water on target"
	else:
		quality += used
		detail = "Stop the pump and aim at the fire"
	_water -= used
	if is_zero_approx(_water):
		_water = 0.0
	objective = _water_status()
	var cleared := _site_water(_active_fire) == 0.0
	if cleared:
		_fire_directions[_active_fire].hide()
		work_done += 1
		stage = work_done
		_last_cleared = _active_fire
	if _water == 0.0 or cleared:
		_stop_pump()
		_show_work(car.global_position)
	elif _remaining[_spot] == 0.0:
		_world.stop_stream()
		_spot = Spot.WAIT
		detail = _sweep_hint()


func _sweep_hint() -> String:
	if _remaining[Spot.LEFT] == 0.0:
		return "GO to sweep right"
	if _remaining[Spot.RIGHT] == 0.0:
		return "Brake to sweep left"
	return "Brake left  ·  GO right"


func operate(car: ArcadeCar) -> void:
	if park_lock:
		return
	var position := car.global_position
	if pump_on:
		_stop_pump()
	elif work_done == _fire_total:
		if _parked_at(_bays[_last_cleared], car):
			completed = true
			objective = "Shift complete"
			action_label = ""
		return
	elif _water < TANK_CAPACITY and _parked_at(_refill_bay, car):
		_water = TANK_CAPACITY
		_refills += 1
	elif _water > 0.0:
		var fire := _nearest_fire(position)
		if _parked_at(_bays[fire], car):
			_active_fire = fire
			_spot = Spot.CRATES if fire == 0 else Spot.WAIT
			_sweep = 0.5
			_wait_for_release = _pedals_held
			if fire == 1:
				detail = "Release pedals" if _wait_for_release else _sweep_hint()
			_bays[fire].get_node("BaySign").hide()
			pump_on = true
			action_label = "PUMP OFF"
			return
	_show_work(position)


func _stop_pump() -> void:
	_bays[_active_fire].get_node("BaySign").show()
	pump_on = false
	park_lock = _pedals_held
	_world.stop_stream()


func _show_work(position: Vector3) -> void:
	if park_lock:
		detail = "Release pedals"
		action_label = ""
		return
	if work_done == _fire_total:
		_guide_to(_bays[_last_cleared], BAY_NAMES[_last_cleared])
		objective = "Hand over at the marked bay"
		detail = "Both fires out" if _fire_total == 2 else "Fires out"
		action_label = "HAND OVER"
		return
	objective = _water_status()
	var refill_nearby := _refill_bay.global_position.distance_squared_to(position) < 36.0
	if _water == 0.0 or (_water < TANK_CAPACITY and refill_nearby):
		_guide_to(_refill_bay, _refill_name)
		detail = "Stop in the refill bay"
		action_label = "REFILL"
	else:
		var fire := _nearest_fire(position)
		_guide_to(_bays[fire], BAY_NAMES[fire])
		detail = "Stop in either bay and face its fire" if work_done == 0 and _fire_total == 2 else "Stop in the marked bay and face the fire"
		action_label = "PUMP ON"


func _water_status() -> String:
	return "Water  ·  %d%%   /   %s" % [ceili(_water), _refill_name]


func _nearest_fire(position: Vector3) -> int:
	if _site_water(0) == 0.0:
		return 1
	if _site_water(1) == 0.0:
		return 0
	return 0 if position.distance_squared_to(_bays[0].global_position) < position.distance_squared_to(_bays[1].global_position) else 1


func _parked_at(bay: Node3D, car: ArcadeCar) -> bool:
	return car.grounded and car.linear_velocity.length() < PARK_SPEED and inside_bay(car, bay, BAY_SIZE)


func _guide_to(bay: Node3D, caption: String) -> void:
	if bay == _destination:
		return
	_destination = bay
	target_position = bay.global_position
	var markers: Array[Dictionary] = []
	if not district.is_empty() and bay != _refill_bay and work_done < _fire_total:
		var refill := _refill_bay.global_position
		markers.append({"pos": Vector2(refill.x, refill.z), "color": Color("8ff5ff"), "kind": "duty_stop"})
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, LINE_COLOR, markers, Rect2(), target_position.y)
