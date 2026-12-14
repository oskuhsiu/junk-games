extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const CALL := ["market_passage_fires_v1", "Alley Fires", "Put out both Old Town fires. Refill midway along Market Passage."]
const START := Vector3(-242.0, 0.76, 172.0)
const BAY_A := Vector3(-243.2, 0.09, 200.0)
const BAY_B := Vector3(-236.8, 0.09, 280.0)
const REFILL := Vector3(-234.0, 0.09, 240.0)
const BAY_NAMES := ["Fire Bay A", "Fire Bay B"]
const REFILL_NAME := "Passage Refill"
const BAY_SIZE := Vector2(5.4, 9.4)
const PARK_SPEED := 1.8 / 3.6
const HOSE_ASSIST_ANGLE := PI / 6.0
const HOSE_REACH := 11.0
const TANK_CAPACITY := 100.0
const WATER_PER_FIRE := 36.0
const PUMP_RATE := 16.0
const FIRE_ASSIGNMENTS := [[WATER_PER_FIRE, 0.0], [0.0, WATER_PER_FIRE], [44.0, 28.0], [58.0, 42.0]]

var _bays: Array[Node3D] = []
var _fire_directions: Array[Node3D] = []
var _refill_bay: Node3D
var _destination: Node3D
var _remaining := [WATER_PER_FIRE, WATER_PER_FIRE]
var _required := [WATER_PER_FIRE, WATER_PER_FIRE]
var _fire_total := 2
var _water := TANK_CAPACITY
var _refills := 0
var _active_fire := 0
var _last_cleared := 0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), START)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var poses: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, PI - deg_to_rad(14.0)), BAY_A),
		Transform3D(Basis(Vector3.UP, -deg_to_rad(14.0)), BAY_B),
	]
	for index in poses.size():
		var bay := make_bay_at(poses[index], AppLocale.t(BAY_NAMES[index]), BAY_SIZE)
		_bays.append(bay)
		_fire_directions.append(City.Guidance.add_work_direction(bay, [2.6, 0.0, -2.6], Color("8ff5ff")))
	_refill_bay = make_bay_at(Transform3D(Basis.IDENTITY, REFILL), AppLocale.t(REFILL_NAME), BAY_SIZE)
	_world = SCENERY.new()
	add_child(_world)
	_world.setup_fire_sites(poses)
	if shift_seed >= 0:
		_required = FIRE_ASSIGNMENTS[shift_seed % FIRE_ASSIGNMENTS.size()]
		_remaining = _required.duplicate()
		_fire_total = 0
		for index in _remaining.size():
			if _remaining[index] > 0.0:
				_fire_total += 1
			else:
				_world.set_fire(index, 0.0)
				_fire_directions[index].hide()
	_show_work(START)


func describe_work() -> String:
	if completed:
		return "Fires out  ·  %d/%d   /   Refills  ·  %d" % [work_done, _fire_total, _refills]
	var states := PackedStringArray()
	for index in _remaining.size():
		var remaining: float = _remaining[index]
		states.append("Out" if remaining == 0.0 else "%d%%" % floori((1.0 - remaining / _required[index]) * 100.0))
	return "A  ·  %s   /   B  ·  %s" % [states[0], states[1]]


func describe_quality(value: float) -> String:
	return "Wasted  ·  %.1f%%" % value


func quality_scale() -> float:
	return 10.0


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if pump_on:
		var aligned := _world.spray_from(car, _active_fire, HOSE_ASSIST_ANGLE, HOSE_REACH)
		var used := minf(_water, PUMP_RATE * delta)
		if aligned:
			used = minf(used, _remaining[_active_fire])
			_remaining[_active_fire] -= used
			_world.set_fire(_active_fire, _remaining[_active_fire] / _required[_active_fire])
			if _remaining[_active_fire] == 0.0:
				_fire_directions[_active_fire].hide()
				work_done += 1
				stage = work_done
				_last_cleared = _active_fire
		else:
			quality += used
		_water -= used
		if _water == 0.0 or _remaining[_active_fire] == 0.0:
			_stop_pump()
		else:
			objective = _water_status()
			detail = "Water on target" if aligned else "Stop the pump and aim at the fire"
			return
	_show_work(car.global_position)


func operate(car: ArcadeCar) -> void:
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
			pump_on = true
			action_label = "PUMP OFF"
			return
	_show_work(position)


func _stop_pump() -> void:
	pump_on = false
	action_label = "PUMP ON"
	_world.stop_stream()


func _show_work(position: Vector3) -> void:
	if work_done == _fire_total:
		_guide_to(_bays[_last_cleared], BAY_NAMES[_last_cleared])
		objective = "Hand over at the marked bay"
		detail = "Both fires out" if _fire_total == 2 else "Fires out"
		action_label = "HAND OVER"
		return
	objective = _water_status()
	var refill_nearby := _refill_bay.global_position.distance_squared_to(position) < 36.0
	if _water == 0.0 or (_water < TANK_CAPACITY and refill_nearby):
		_guide_to(_refill_bay, REFILL_NAME)
		detail = "Stop in the refill bay"
		action_label = "REFILL"
	else:
		var fire := _nearest_fire(position)
		_guide_to(_bays[fire], BAY_NAMES[fire])
		detail = "Stop in either bay and face its fire" if work_done == 0 and _fire_total == 2 else "Stop in the marked bay and face the fire"
		action_label = "PUMP ON"


func _water_status() -> String:
	return "Water  ·  %d%%   /   %s" % [ceili(_water), REFILL_NAME]


func _nearest_fire(position: Vector3) -> int:
	if _remaining[0] == 0.0:
		return 1
	if _remaining[1] == 0.0:
		return 0
	return 0 if position.distance_squared_to(_bays[0].global_position) < position.distance_squared_to(_bays[1].global_position) else 1


func _parked_at(bay: Node3D, car: ArcadeCar) -> bool:
	var center := bay.to_local(car.global_position)
	var half_size := BAY_SIZE * 0.5
	return car.grounded and car.linear_velocity.length() < PARK_SPEED and absf(center.x) <= half_size.x and absf(center.z) <= half_size.y


func _guide_to(bay: Node3D, caption: String) -> void:
	if bay == _destination:
		return
	_destination = bay
	target_position = bay.global_position
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, LINE_COLOR)
