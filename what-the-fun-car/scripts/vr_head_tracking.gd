extends RefCounted

const PITCH_LIMIT := deg_to_rad(85.0)
const KEY_SPEED := deg_to_rad(80.0)
const MOUSE_SENSITIVITY := 0.0035
const GRAVITY_CORRECTION_RATE := 2.0

var angles := Vector3.ZERO

var _orientation := Quaternion.IDENTITY
var _gravity_aligned := false
var _center := Vector2.ZERO


func update(delta: float) -> void:
	if OS.has_feature("mobile"):
		update_motion(Input.get_gyroscope(), Input.get_gravity(), delta)
		return
	var direction := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	_turn(direction * KEY_SPEED * delta)


func update_motion(gyroscope: Vector3, gravity: Vector3, delta: float) -> void:
	var speed := gyroscope.length()
	if not is_zero_approx(speed):
		_orientation = (_orientation * Quaternion(gyroscope / speed, speed * delta)).normalized()
	if gravity.length_squared() > 1.0:
		var measured_down := _orientation * gravity.normalized()
		var correction := Quaternion(measured_down, Vector3.DOWN)
		var weight := 1.0 - exp(-GRAVITY_CORRECTION_RATE * delta) if _gravity_aligned else 1.0
		_orientation = (Quaternion.IDENTITY.slerp(correction, weight) * _orientation).normalized()
		_gravity_aligned = true
	var pose := _orientation.get_euler()
	angles = Vector3(
		clampf(pose.x - _center.x, -PITCH_LIMIT, PITCH_LIMIT),
		wrapf(pose.y - _center.y, -PI, PI),
		pose.z
	)


func look_delta(relative: Vector2) -> void:
	_turn(relative * MOUSE_SENSITIVITY)


func recenter() -> void:
	var pose := _orientation.get_euler()
	_center = Vector2(pose.x, pose.y)
	angles.x = 0.0
	angles.y = 0.0


func _turn(motion: Vector2) -> void:
	angles.x = clampf(angles.x - motion.y, -PITCH_LIMIT, PITCH_LIMIT)
	angles.y = wrapf(angles.y - motion.x, -PI, PI)
