extends RefCounted

const PITCH_LIMIT := deg_to_rad(85.0)
const KEY_SPEED := deg_to_rad(80.0)
const MOUSE_SENSITIVITY := 0.0035
const GRAVITY_CORRECTION_RATE := 2.0
const VERTICAL_TOLERANCE := deg_to_rad(0.5)

var angles := Vector3.ZERO
var has_motion := false

var _orientation := Quaternion.IDENTITY
var _motion_pose := Vector3.ZERO
var _gravity_aligned := false
var _gyroscope_observed := false
var _center := Vector2.ZERO
var _mount_axes := Vector3.ONE


func _init(opposite_bottom := false) -> void:
	if opposite_bottom:
		_mount_axes = Vector3(-1, -1, 1)


func update(delta: float) -> void:
	if OS.has_feature("mobile"):
		update_motion(Input.get_gyroscope(), Input.get_gravity(), delta, OS.has_feature("ios"))
		return
	var direction := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	_turn(direction * KEY_SPEED * delta)


func update_motion(gyroscope: Vector3, gravity: Vector3, delta: float, ipad_basis := false) -> void:
	if ipad_basis:
		gyroscope = MotionControls.ipad_screen_vector(gyroscope)
		gravity = MotionControls.ipad_screen_vector(gravity)
	gyroscope *= _mount_axes
	gravity *= _mount_axes
	var speed := gyroscope.length()
	if not is_zero_approx(speed):
		_gyroscope_observed = true
		_orientation = (_orientation * Quaternion(gyroscope / speed, speed * delta)).normalized()
	var gravity_available := gravity.length_squared() > 1.0
	has_motion = _gyroscope_observed and gravity_available
	if gravity_available:
		var measured_down := _orientation * gravity.normalized()
		var correction := Quaternion(measured_down, Vector3.DOWN)
		var weight := 1.0 - exp(-GRAVITY_CORRECTION_RATE * delta) if _gravity_aligned else 1.0
		_orientation = (Quaternion.IDENTITY.slerp(correction, weight) * _orientation).normalized()
		_gravity_aligned = true
	var pose := _orientation.get_euler()
	var yaw_change := absf(angle_difference(_motion_pose.y, pose.y))
	var roll_change := absf(angle_difference(_motion_pose.z, pose.z))
	if yaw_change + roll_change > PI:
		pose = Vector3(wrapf(PI - pose.x, -PI, PI), wrapf(pose.y + PI, -PI, PI), wrapf(pose.z + PI, -PI, PI))
	if absf(absf(pose.x) - PI * 0.5) < VERTICAL_TOLERANCE:
		pose.y = _motion_pose.y
		pose.z = _motion_pose.z
	_motion_pose = pose
	angles = Vector3(
		clampf(angle_difference(_center.x, pose.x), -PITCH_LIMIT, PITCH_LIMIT),
		angle_difference(_center.y, pose.y),
		pose.z
	)


func look_delta(relative: Vector2) -> void:
	_turn(relative * MOUSE_SENSITIVITY)


func recenter() -> void:
	_center = Vector2(_motion_pose.x, _motion_pose.y)
	angles.x = 0.0
	angles.y = 0.0


func _turn(motion: Vector2) -> void:
	angles.x = clampf(angles.x - motion.y, -PITCH_LIMIT, PITCH_LIMIT)
	angles.y = wrapf(angles.y - motion.x, -PI, PI)
