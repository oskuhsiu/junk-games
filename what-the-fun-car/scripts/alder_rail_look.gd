extends RefCounted

const PAN_LIMIT := deg_to_rad(84.0)
const LIFT_LIMIT := deg_to_rad(27.0)
const DEAD_ZONE := deg_to_rad(2.0)

var yaw := 0.0
var pitch := 0.0
var _holding := Vector2.ZERO
var _neutral := Vector2.ZERO
var _heading := 0.0
var _calibrated := false


func sample_gravity(screen_gravity: Vector3, screen_gyro: Vector3, opposite: bool, delta: float) -> void:
	if screen_gravity.length_squared() < 1.0:
		return
	var down := screen_gravity.normalized()
	if Vector2(down.x, down.y).length_squared() <= 0.18 * 0.18:
		return
	var upright := Vector2(-down.x, down.y) if opposite else Vector2(down.x, -down.y)
	_holding = Vector2(atan2(upright.x, upright.y), asin(clampf(down.z, -1.0, 1.0)))
	if not _calibrated:
		_calibrated = true
		center()
	var turn_rate := screen_gyro.dot(down)
	if absf(turn_rate) > deg_to_rad(0.9):
		_heading = clampf(_heading + turn_rate * minf(delta, 0.08), -PAN_LIMIT, PAN_LIMIT)
	var roll := angle_difference(_neutral.x, _holding.x)
	var elevation := _holding.y - _neutral.y
	var pan_target := _heading + signf(roll) * maxf(absf(roll) - DEAD_ZONE, 0.0) * 2.0
	var lift_target := signf(elevation) * maxf(absf(elevation) - DEAD_ZONE, 0.0) * 1.12
	_follow(pan_target, lift_target, delta)


func sample_desktop(horizontal: float, vertical: float, delta: float) -> void:
	_follow(horizontal * PAN_LIMIT, vertical * LIFT_LIMIT, delta)


func _follow(pan_target: float, lift_target: float, delta: float) -> void:
	var blend := 1.0 - exp(-8.5 * delta)
	yaw = lerpf(yaw, clampf(pan_target, -PAN_LIMIT, PAN_LIMIT), blend)
	pitch = lerpf(pitch, clampf(lift_target, -LIFT_LIMIT, LIFT_LIMIT), blend)


func center() -> void:
	_neutral = _holding
	_heading = 0.0
	yaw = 0.0
	pitch = 0.0
