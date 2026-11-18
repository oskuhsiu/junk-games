class_name MotionControls
extends RefCounted

var steering: float = 0.0
var throttle: float = 0.0
var brake: float = 0.0
var visual_roll: float = 0.0
var device_active: bool = false
var max_steering_angle: float = deg_to_rad(38.0)
var steering_deadzone: float = deg_to_rad(2.0)

var _device_angle: float = 0.0
var _previous_angle: float = 0.0
var _neutral_angle: float = 0.0
var _received_angle: bool = false
var _desktop_roll: float = 0.0


func sample(delta: float) -> void:
	var gravity := Input.get_gravity()
	device_active = gravity.length_squared() > 1.0
	if device_active:
		update_from_gravity(gravity)
	else:
		_desktop_roll += Input.get_axis("roll_left", "roll_right") * delta * 1.2
		visual_roll = -_desktop_roll
		steering = Input.get_axis("steer_left", "steer_right")
	throttle = Input.get_action_strength("accelerate")
	brake = Input.get_action_strength("brake")


func update_from_gravity(gravity: Vector3) -> void:
	var down := Vector2(gravity.x, -gravity.y)
	if down.length() < 0.18 * gravity.length():
		return
	var angle := atan2(down.x, down.y)
	if not _received_angle:
		_device_angle = angle
		_neutral_angle = angle
		_received_angle = true
	else:
		_device_angle += wrapf(angle - _previous_angle, -PI, PI)
	_previous_angle = angle
	visual_roll = -_device_angle
	var relative := _device_angle - _neutral_angle
	var magnitude := maxf(absf(relative) - steering_deadzone, 0.0)
	steering = clampf(signf(relative) * magnitude / (max_steering_angle - steering_deadzone), -1.0, 1.0)


func calibrate() -> void:
	_neutral_angle = _device_angle
	steering = 0.0
