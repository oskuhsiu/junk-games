extends SceneTree

const Tracking = preload("res://scripts/vr_head_tracking.gd")
const DT := 1.0 / 60.0
const SPEED := deg_to_rad(24.0)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_android_landscape(90, Vector3.LEFT, [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK])
	_android_landscape(270, Vector3.RIGHT, [Vector3.UP, Vector3.LEFT, Vector3.BACK])
	_ipad_landscape()
	_inverted_mount()
	_desktop()
	_motion_availability()
	print("VR sensor frames: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _android_landscape(rotation: int, raw_down: Vector3, raw_axes: Array) -> void:
	var gravity := _android_display_sample(raw_down * 9.81, rotation)
	var upright := Tracking.new()
	upright.update_motion(Vector3.ZERO, gravity, DT)
	_check(upright.angles.is_zero_approx(), "Android %d° upright display gravity leaves the horizon level" % rotation)
	for axis in range(raw_axes.size()):
		for sign_of_turn: float in [-1.0, 1.0]:
			var tracking := Tracking.new()
			tracking.update_motion(Vector3.ZERO, gravity, DT)
			var device_gyro: Vector3 = raw_axes[axis] * SPEED * sign_of_turn
			var display_gyro := _android_display_sample(device_gyro, rotation)
			for frame in 60:
				tracking.update_motion(display_gyro, Vector3.ZERO, DT)
			var expected := Vector3.ZERO
			expected[axis] = SPEED * sign_of_turn
			_check(tracking.angles.distance_to(expected) < 0.0001,
				"Android %d° display gyro yields axis %d, sign %.0f" % [rotation, axis, sign_of_turn])
	var angle := deg_to_rad(14.0)
	var display_down := Quaternion(Vector3.BACK, -angle) * Vector3.DOWN * 9.81
	var raw_rolled := _android_display_sample(display_down, 360 - rotation)
	var rolled := Tracking.new()
	rolled.update_motion(Vector3.ZERO, _android_display_sample(raw_rolled, rotation), DT)
	rolled.recenter()
	rolled.update_motion(Vector3.ZERO, Vector3.ZERO, DT)
	_check(absf(rolled.angles.z - angle) < 0.0001 and is_zero_approx(rolled.angles.x) and is_zero_approx(rolled.angles.y),
		"Android %d° recenter retains measured roll even if the next sample is missing" % rotation)


func _android_display_sample(raw: Vector3, rotation: int) -> Vector3:
	if rotation == 90:
		return Vector3(-raw.y, raw.x, raw.z)
	return Vector3(raw.y, -raw.x, raw.z)


func _ipad_landscape() -> void:
	var device_down := Vector3.LEFT * 9.81
	var axes := [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]
	for axis in range(axes.size()):
		var tracking := Tracking.new()
		tracking.update_motion(Vector3.ZERO, device_down, DT, true)
		_check(tracking.angles.is_zero_approx(), "iPad landscape raw gravity must still be remapped")
		tracking.update_motion(axes[axis] * SPEED, Vector3.ZERO, 1.0, true)
		var expected := Vector3.ZERO
		expected[axis] = SPEED
		_check(tracking.angles.distance_to(expected) < 0.0001, "iPad raw gyro maps axis %d independently" % axis)


func _inverted_mount() -> void:
	for ipad in [false, true]:
		var down := Vector3.RIGHT if ipad else Vector3.UP
		var axes := [Vector3.UP, Vector3.LEFT, Vector3.BACK] if ipad else [Vector3.LEFT, Vector3.DOWN, Vector3.BACK]
		for axis in axes.size():
			var tracking := Tracking.new(true)
			tracking.update_motion(Vector3.ZERO, down * 9.81, DT, ipad)
			tracking.recenter()
			_check(tracking.angles.is_zero_approx(), "Inverted mount centres level on %s" % ("iPad" if ipad else "Android"))
			tracking.update_motion(axes[axis] * SPEED, Vector3.ZERO, 1.0, ipad)
			var expected := Vector3.ZERO
			expected[axis] = SPEED
			_check(tracking.angles.distance_to(expected) < 0.0001, "Inverted mount preserves head motion on axis %d" % axis)


func _desktop() -> void:
	var tracking := Tracking.new()
	tracking.look_delta(Vector2(100.0, -50.0))
	_check(tracking.angles.x > 0.0 and tracking.angles.y < 0.0 and is_zero_approx(tracking.angles.z),
		"Desktop drag looks up and right without roll")
	tracking.recenter()
	_check(tracking.angles.is_zero_approx(), "Desktop recenter clears the simulated look")


func _motion_availability() -> void:
	var tracking := Tracking.new()
	var gravity := Vector3.DOWN * 9.81
	tracking.update_motion(Vector3.ZERO, gravity, DT)
	_check(not tracking.has_motion, "Gravity alone does not report working head motion")
	tracking.update_motion(Vector3.UP * SPEED, gravity, DT)
	_check(tracking.has_motion, "Observed gyroscope and available gravity report head motion")
	tracking.update_motion(Vector3.ZERO, gravity, DT)
	_check(tracking.has_motion, "Working head motion remains reported while the gyroscope is stationary")
	tracking.update_motion(Vector3.UP * SPEED, Vector3.ZERO, DT)
	_check(not tracking.has_motion, "Missing gravity clears the head motion report")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	_failures += int(not condition)
	print("%s %s" % ["PASS" if condition else "FAIL", label])
