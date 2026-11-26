class_name MotionControls
extends RefCounted

const BOTTOM_SWITCH_ANGLE := deg_to_rad(120.0)
const GRAVITY_ANGLE_PRECISION := 0.0000001

var steering: float = 0.0
var throttle: float = 0.0
var drive_tier := 1
var brake: float = 0.0
var visual_roll: float = 0.0
var opposite_bottom := false
var device_active: bool = false
var max_steering_angle: float = deg_to_rad(38.0)
var steering_deadzone: float = deg_to_rad(2.0)
var steering_sensitivity := 1.0

var _steering_trim := 0.0


func sample(delta: float) -> Vector3:
	var gravity := Input.get_gravity()
	device_active = gravity.length_squared() > 1.0
	if device_active:
		if OS.has_feature("ios"):
			gravity = ipad_screen_vector(gravity)
		update_from_gravity(gravity)
	elif not OS.has_feature("mobile"):
		_set_device_angle(-visual_roll + Input.get_axis("roll_left", "roll_right") * delta * 1.2)
		steering = Input.get_axis("steer_left", "steer_right")
	var reverse := Input.get_action_strength("reverse")
	var maximum := Input.get_action_strength("accelerate_max")
	var fast := Input.get_action_strength("accelerate_fast")
	drive_tier = 1
	if reverse > 0.0:
		throttle = -reverse
	elif maximum > 0.0:
		throttle = maximum
		drive_tier = 3
	elif fast > 0.0:
		throttle = fast
		drive_tier = 2
	else:
		throttle = Input.get_action_strength("accelerate")
	brake = Input.get_action_strength("brake")
	return gravity


static func ipad_screen_vector(device_vector: Vector3) -> Vector3:
	return Vector3(-device_vector.y, device_vector.x, device_vector.z)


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
	return clampf(signf(relative) * magnitude * sensitivity / (max_steering_angle - deadzone), -1.0, 1.0)


func _set_device_angle(angle: float) -> void:
	visual_roll = -angle
	if absf(_tilt_from_bottom()) > BOTTOM_SWITCH_ANGLE + GRAVITY_ANGLE_PRECISION:
		opposite_bottom = not opposite_bottom


func _tilt_from_bottom() -> float:
	return angle_difference(PI if opposite_bottom else 0.0, -visual_roll)


func calibrate() -> void:
	_steering_trim = _tilt_from_bottom()
	steering = 0.0
