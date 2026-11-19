class_name DispatchDuty
extends Node3D

const SCENERY = preload("res://scripts/dispatch_scenery.gd")
const PARADE_OFFSETS := [48.0, 100.0, 154.0]
const FIRE_OFFSETS := [55.0, 103.0]
const MEDIC_OFFSETS := [45.0, 85.0, 127.0, 178.0]
const CONVOY_SPEED := 8.0
const CONVOY_HEADWAY := 14.0
const CONVOY_WARNING_LEAD := 27.0
const JUNCTION_RADIUS := 7.0
const JUNCTION_SPEED_KPH := 18.0
const PUMP_BAY_RADIUS := 2.5
const PARK_SPEED_KPH := 2.5
const FIRE_SPRAY_TIME := 2.6
const FIRE_AIM_TOLERANCE := 1.25
const MEDICAL_STOP_RADIUS := 3.0
const MEDICAL_GUIDE_RADIUS := 7.0
const SCENE_RADIUS := 12.0

var stage := 0
var completed := false
var work_done := 0
var quality := 0.0
var pump_on := false
var wants_siren := true
var objective := ""
var detail := ""
var action_label := ""
var target_position := Vector3.ZERO
var park_lock := false
var drive_factor := 1.0
var throttle_input := 0.0
var locked: bool:
	get:
		return pump_on or park_lock

var work_label: String:
	get:
		return describe_work()

var quality_label: String:
	get:
		return describe_quality(quality)

var _vehicle_id: String
var _track: RacingTrack
var _world: SCENERY
var _stations: PackedFloat32Array
var _convoy_distance := -CONVOY_HEADWAY
var _fire_remaining := 1.0
var _medical_loaded := false
var _hard_brake_held := false


func describe_work() -> String:
	match _vehicle_id:
		"patrol_car":
			return "%d / 3 junctions" % work_done
		"fire_engine":
			return "%d / 2 fires" % work_done
	return ["Awaiting patient", "0 / 2 guides", "1 / 2 guides", "2 / 2 guides", "1 patient delivered"][work_done]


func quality_scale() -> float:
	return 1.0 if _vehicle_id == "ambulance" else 10.0


func describe_quality(value: float) -> String:
	match _vehicle_id:
		"patrol_car":
			return "%.1f s convoy delay" % value
		"fire_engine":
			return "%.1f s off-target spray" % value
	return "%d rough event%s" % [int(value), "" if int(value) == 1 else "s"]


func setup(vehicle_id: String, track: RacingTrack) -> void:
	_vehicle_id = vehicle_id
	_track = track
	match vehicle_id:
		"patrol_car":
			_stations = PackedFloat32Array(PARADE_OFFSETS)
		"fire_engine":
			_stations = PackedFloat32Array(FIRE_OFFSETS)
		"ambulance":
			_stations = PackedFloat32Array(MEDIC_OFFSETS)
		_:
			assert(false, "Unsupported dispatch vehicle: %s" % vehicle_id)

	_world = SCENERY.new()
	add_child(_world)
	_world.setup(vehicle_id, track, _stations)
	if vehicle_id == "patrol_car":
		_world.set_convoy(_convoy_distance)
	_show_stage()
	detail = "%d m to marker" % roundi(_stations[stage])


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if completed:
		return
	var offset := car.global_position - target_position
	var distance := Vector2(offset.x, offset.z).length()
	match _vehicle_id:
		"patrol_car":
			_advance_parade(delta, car, distance)
		"fire_engine":
			_advance_fire(delta, car, distance)
		"ambulance":
			_advance_medical(car, distance, brake_input)


func operate(car: ArcadeCar) -> void:
	if completed or _vehicle_id == "patrol_car":
		return
	var offset := car.global_position - target_position
	var distance := Vector2(offset.x, offset.z).length()
	if _vehicle_id == "fire_engine":
		if pump_on:
			_stop_pump()
		elif distance <= PUMP_BAY_RADIUS and car.speed_kph <= PARK_SPEED_KPH:
			pump_on = true
			action_label = "PUMP OFF"
		return

	if stage == 1 or stage == 2 or distance > MEDICAL_STOP_RADIUS or car.speed_kph > PARK_SPEED_KPH:
		return
	_medical_loaded = stage == 0
	_hard_brake_held = false
	_world.set_medical_loaded(_medical_loaded)
	_finish_stage()
	if _medical_loaded:
		wants_siren = true


func register_impact(impact: float) -> void:
	if _medical_loaded and impact > 2.5:
		quality += 1.0


func _advance_parade(delta: float, car: ArcadeCar, distance: float) -> void:
	var progress := _track.progress_at(car.global_position)
	if progress > _track.track_length * 0.5:
		progress -= _track.track_length
	var float_line := _stations[stage] - CONVOY_HEADWAY
	var limit := minf(float_line, progress - CONVOY_HEADWAY)
	_convoy_distance = move_toward(_convoy_distance, maxf(_convoy_distance, limit), delta * CONVOY_SPEED)
	_world.set_convoy(_convoy_distance)
	var lead := progress - _convoy_distance
	if lead > CONVOY_WARNING_LEAD:
		quality += delta
		detail = "Wait for the float · %d m back" % roundi(lead)
	elif distance > JUNCTION_RADIUS:
		detail = "%d m to junction · Float %d m back" % [roundi(distance), maxi(0, roundi(lead))]
	elif car.speed_kph > JUNCTION_SPEED_KPH:
		detail = "Slow below %d km/h" % roundi(JUNCTION_SPEED_KPH)
	elif _convoy_distance < float_line - JUNCTION_RADIUS:
		detail = "Wait for the float · %d m to its line" % ceili(float_line - JUNCTION_RADIUS - _convoy_distance)
	else:
		_finish_stage()


func _advance_fire(delta: float, car: ArcadeCar, distance: float) -> void:
	wants_siren = distance > SCENE_RADIUS and not pump_on
	if not pump_on:
		if distance > PUMP_BAY_RADIUS:
			detail = "%d m to pump bay" % roundi(distance)
		elif car.speed_kph > PARK_SPEED_KPH:
			detail = "Stop in the marked bay"
		else:
			detail = "Face the fire and start the pump"
		return

	var forward := -car.global_basis.z
	var origin := car.global_position + forward * 2.35 + Vector3.UP * 1.15
	var fire_offset := _world.fire_position(stage) - origin
	var flat_forward := Vector2(forward.x, forward.z).normalized()
	var flat_offset := Vector2(fire_offset.x, fire_offset.z)
	var forward_distance := flat_forward.dot(flat_offset)
	var direction := Vector3(flat_forward.x, fire_offset.y / maxf(flat_offset.length(), 0.1), flat_forward.y).normalized()
	_world.set_stream(origin, direction, true)
	var aligned := forward_distance > 0.0 and absf(flat_forward.cross(flat_offset)) <= FIRE_AIM_TOLERANCE
	if distance > PUMP_BAY_RADIUS or not aligned or car.speed_kph > PARK_SPEED_KPH:
		quality += delta
		detail = "Turn off pump and line up with the fire"
		return

	_fire_remaining = maxf(0.0, _fire_remaining - delta / FIRE_SPRAY_TIME)
	_world.set_fire(stage, _fire_remaining)
	detail = "%d%% extinguished" % floori((1.0 - _fire_remaining) * 100.0)
	if _fire_remaining == 0.0:
		_stop_pump()
		_fire_remaining = 1.0
		_finish_stage()


func _stop_pump() -> void:
	pump_on = false
	action_label = "PUMP ON"
	_world.set_stream(Vector3.ZERO, Vector3.FORWARD, false)


func _advance_medical(car: ArcadeCar, distance: float, brake_input: float) -> void:
	if _medical_loaded:
		if brake_input >= 0.72 and not _hard_brake_held and car.speed_kph >= 24.0:
			quality += 1.0
			_hard_brake_held = true
		elif brake_input < 0.35:
			_hard_brake_held = false

	if stage == 1 or stage == 2:
		wants_siren = true
		detail = "%d m to guide" % roundi(distance)
		if distance <= MEDICAL_GUIDE_RADIUS:
			_finish_stage()
		return

	wants_siren = distance > SCENE_RADIUS
	if distance > MEDICAL_STOP_RADIUS:
		detail = "%d m to stop" % roundi(distance)
	elif car.speed_kph > PARK_SPEED_KPH:
		detail = "Stop inside the marked area"
	elif stage == 0:
		detail = "Ready to pick up"
	else:
		detail = "Ready to hand off"


func _finish_stage() -> void:
	stage += 1
	work_done = stage
	_world.set_stage(stage)
	if stage == _stations.size():
		completed = true
		wants_siren = false
		action_label = ""
		return
	_show_stage()


func _show_stage() -> void:
	target_position = _world.station_position(stage)
	detail = "Follow the marked route"
	match _vehicle_id:
		"patrol_car":
			objective = "Lead the parade to junction %d" % (stage + 1)
		"fire_engine":
			objective = "Extinguish fire %d" % (stage + 1)
			action_label = "PUMP ON"
		"ambulance":
			action_label = ""
			match stage:
				0:
					objective = "Pick up the patient"
					action_label = "PICK UP"
				3:
					objective = "Hand off at Bayside Clinic"
					action_label = "HAND OFF"
				_:
					objective = "Follow guide %d to the clinic" % stage
