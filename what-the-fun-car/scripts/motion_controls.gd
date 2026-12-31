class_name MotionControls
extends RefCounted

const FULL_LOCK_ANGLE := deg_to_rad(60.0)
const BOTTOM_SWITCH_ANGLE := deg_to_rad(120.0)
const GRAVITY_ANGLE_PRECISION := 0.0000001
const GAMEPAD_STICK_DEADZONE := 0.16
const GAMEPAD_TRIGGER_DEADZONE := 0.05
const THROTTLE_ACTIONS: Array[StringName] = [
	&"accelerate", &"accelerate_fast", &"accelerate_third", &"accelerate_fourth", &"accelerate_max",
]

var steering: float = 0.0
var throttle: float = 0.0
var drive_tier := 1
var forward_gears := 3
var brake: float = 0.0
var visual_roll: float = 0.0
var opposite_bottom := false
var device_active: bool = false
var steering_deadzone := 0.0
var steering_sensitivity := 1.0

var _steering_trim := 0.0
var _gamepad_device := -1
var _gamepad_steering := 0.0
var _gamepad_throttle := 0.0
var _gamepad_brake := 0.0


func sample(delta: float, use_gamepad := false) -> Vector3:
	var gravity := sample_gravity(Input.get_gravity(), OS.has_feature("ios"))
	if not device_active and not OS.has_feature("mobile"):
		_set_device_angle(-visual_roll + Input.get_axis("roll_left", "roll_right") * delta * 1.2)
		steering = Input.get_axis("steer_left", "steer_right")
	throttle = -Input.get_action_strength("reverse")
	drive_tier = 1
	if throttle == 0.0:
		for index in range(THROTTLE_ACTIONS.size() - 1, -1, -1):
			throttle = Input.get_action_strength(THROTTLE_ACTIONS[index])
			if throttle > 0.0:
				drive_tier = mini(index + 1, forward_gears)
				break
	brake = Input.get_action_strength("brake")
	if use_gamepad:
		if not device_active and is_zero_approx(steering):
			steering = _gamepad_steering
		if is_zero_approx(throttle):
			throttle = _gamepad_throttle
			if forward_gears == 5 and throttle > 0.0:
				drive_tier = ceili(throttle * forward_gears)
		brake = maxf(brake, _gamepad_brake)
	return gravity


func set_gamepad_axis(event: InputEventJoypadMotion) -> void:
	if _gamepad_device != -1 and _gamepad_device != event.device:
		return
	match event.axis:
		JOY_AXIS_LEFT_X:
			var magnitude := maxf(absf(event.axis_value) - GAMEPAD_STICK_DEADZONE, 0.0)
			_gamepad_steering = signf(event.axis_value) * magnitude / (1.0 - GAMEPAD_STICK_DEADZONE)
		JOY_AXIS_TRIGGER_RIGHT:
			_gamepad_throttle = event.axis_value if event.axis_value > GAMEPAD_TRIGGER_DEADZONE else 0.0
		JOY_AXIS_TRIGGER_LEFT:
			_gamepad_brake = event.axis_value if event.axis_value > GAMEPAD_TRIGGER_DEADZONE else 0.0
		_:
			return
	_gamepad_device = -1 if Vector3(_gamepad_steering, _gamepad_throttle, _gamepad_brake).is_zero_approx() else event.device


func clear_gamepad() -> void:
	_gamepad_device = -1
	_gamepad_steering = 0.0
	_gamepad_throttle = 0.0
	_gamepad_brake = 0.0


func gamepad_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == _gamepad_device:
		clear_gamepad()


static func ipad_screen_vector(device_vector: Vector3) -> Vector3:
	return Vector3(-device_vector.y, device_vector.x, device_vector.z)


func sample_gravity(gravity: Vector3, ipad_basis: bool) -> Vector3:
	device_active = gravity.length_squared() > 1.0
	if device_active:
		if ipad_basis:
			gravity = ipad_screen_vector(gravity)
		update_from_gravity(gravity)
	return gravity


func update_from_ipad_gravity(device_gravity: Vector3) -> void:
	update_from_gravity(ipad_screen_vector(device_gravity))


func update_from_gravity(gravity: Vector3) -> void:
	var down := Vector2(gravity.x, -gravity.y)
	if down.length_squared() <= 0.18 * 0.18 * gravity.length_squared():
		return
	var angle := atan2(down.x, down.y)
	_set_device_angle(-visual_roll + angle_difference(-visual_roll, angle))
	steering = steering_for_tilt(steering_sensitivity, steering_deadzone)


func steering_for_tilt(sensitivity: float, deadzone: float) -> float:
	return steering_for_angle(angle_difference(_steering_trim, _tilt_from_bottom()), sensitivity, deadzone)


func steering_for_angle(relative: float, sensitivity: float, deadzone: float) -> float:
	var magnitude := maxf(absf(relative) - deadzone, 0.0)
	var travel := minf(magnitude / (FULL_LOCK_ANGLE - deadzone), 1.0)
	return signf(relative) * minf(travel * lerpf(1.6 * sensitivity, 1.0, travel), 1.0)


func _set_device_angle(angle: float) -> void:
	visual_roll = -angle
	if absf(_tilt_from_bottom()) > BOTTOM_SWITCH_ANGLE + GRAVITY_ANGLE_PRECISION:
		opposite_bottom = not opposite_bottom


func _tilt_from_bottom() -> float:
	return angle_difference(PI if opposite_bottom else 0.0, -visual_roll)


func calibrate() -> void:
	_steering_trim = _tilt_from_bottom()
	steering = 0.0
