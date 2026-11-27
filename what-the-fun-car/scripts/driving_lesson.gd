extends Node3D

const Parts = preload("res://assets/cars/rally_bodywork.gd")

enum Step { CALIBRATE, ACCELERATE, BRAKE, RELEASE, TURN, COMPLETE }

const START_OFFSET := 155.0
const TURN_OFFSET := 209.0
const GATE_OFFSET := 237.0
const GATE_HALF_WIDTH := 3.1
const TARGET_SPEED := 20.0
const STOP_SPEED := 1.0
const GOLD := Color("ffd38a")
const TEAL := Color("226358")

var step := Step.CALIBRATE
var holds_car: bool:
	get: return step == Step.CALIBRATE or step == Step.RELEASE
var spawn: Transform3D
var failure := ""
var _braked_under_power := false
var _gate: Node3D


func setup(track: RacingTrack) -> void:
	spawn = track.sample_transform(START_OFFSET).translated_local(Vector3.UP * 0.75)
	_gate = Node3D.new()
	_gate.name = "LessonGate"
	add_child(_gate)
	_gate.global_transform = track.sample_transform(GATE_OFFSET)
	_gate.hide()
	for side: float in [-1.0, 1.0]:
		var x := side * (GATE_HALF_WIDTH + 0.18)
		Parts.block(_gate, Vector3(x, 1.85, 0), Vector3(0.36, 3.7, 0.42), TEAL)
		for height: float in [0.5, 1.5, 2.5]:
			Parts.block(_gate, Vector3(x, height, 0), Vector3(0.38, 0.34, 0.44), GOLD)
	Parts.block(_gate, Vector3(0, 3.7, 0), Vector3(2.0 * GATE_HALF_WIDTH + 0.72, 0.4, 0.48), TEAL)
	Parts.block(_gate, Vector3(0, 0.045, 0), Vector3(2.0 * GATE_HALF_WIDTH, 0.02, 0.35), GOLD)


func calibrate() -> void:
	if step == Step.CALIBRATE:
		step = Step.ACCELERATE


func instruction() -> String:
	var mobile := OS.has_feature("mobile")
	match step:
		Step.CALIBRATE:
			return "Hold the iPad level with both hands." if mobile else "Centre the steering."
		Step.ACCELERATE:
			return "Hold GO to reach 20 km/h." if mobile else "Hold GO (W) to reach 20 km/h."
		Step.BRAKE:
			return "Hold GO, then add BRAKE to stop." if mobile else "Hold GO (W), then add BRAKE (Space) to stop."
		Step.RELEASE:
			return "Release both pedals."
		Step.TURN:
			return "Press GO again and steer through the gate." if mobile else "Press GO (W) again. Steer through the gate with A/D."
	return ""


func reset_step() -> void:
	failure = ""
	_braked_under_power = false


func advance(car: ArcadeCar, controls: MotionControls, previous_position: Vector3, track: RacingTrack) -> void:
	match step:
		Step.ACCELERATE:
			if controls.throttle > 0.0 and is_zero_approx(controls.brake) and not car.reverse_gear and car.speed_kph >= TARGET_SPEED:
				step = Step.BRAKE
				spawn = track.sample_transform(track.progress_at(car.global_position)).translated_local(Vector3.UP * 0.75)
		Step.BRAKE:
			if controls.throttle <= 0.0 or controls.brake <= 0.0 or car.reverse_gear:
				_braked_under_power = false
			elif car.speed_kph >= STOP_SPEED:
				_braked_under_power = true
			elif _braked_under_power:
				step = Step.RELEASE
				spawn = car.global_transform
		Step.RELEASE:
			if is_zero_approx(controls.throttle) and is_zero_approx(controls.brake):
				step = Step.TURN
				_gate.show()
				spawn = track.sample_transform(TURN_OFFSET).translated_local(Vector3.UP * 0.75)
		Step.TURN:
			var previous := _gate.to_local(previous_position)
			var current := _gate.to_local(car.global_position)
			if previous.z > 0.0 and current.z <= 0.0 and not car.reverse_gear and car.speed_kph > STOP_SPEED:
				var crossing := previous.lerp(current, previous.z / (previous.z - current.z))
				if absf(crossing.x) <= GATE_HALF_WIDTH and 0.0 < crossing.y and crossing.y < 3.5:
					step = Step.COMPLETE
				else:
					failure = "MISSED THE GATE"
