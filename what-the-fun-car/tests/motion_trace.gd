extends RefCounted

const VERSION := 1
const SAMPLE_TOLERANCE := 0.0001
const RECORD_DURATION_USEC := 5_000_000


static func replay(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fail("Could not open %s: %s" % [path, error_string(FileAccess.get_open_error())])
	var header: Variant = JSON.parse_string(file.get_line())
	if not header is Dictionary or header.get("version") != VERSION:
		return _fail("%s has an invalid trace header" % path)

	var motion := MotionControls.new()
	var sample_number := 0
	var previous_time := -1.0
	var flips: Array[int] = []
	var calibrated_steering: Array[float] = []
	var max_roll_error := 0.0
	var json := JSON.new()
	while file.get_position() < file.get_length():
		sample_number += 1
		var location := "%s sample %d (line %d)" % [path, sample_number, sample_number + 1]
		if json.parse(file.get_line()) != OK:
			return _fail("%s: invalid JSON (%s)" % [location, json.get_error_message()])
		var row: Variant = json.data
		if not row is Dictionary:
			return _fail("%s: expected a sample object" % location)
		var time: Variant = row.get("time_usec")
		if not _is_number(time) or time < 0.0 or time != floorf(time):
			return _fail("%s: time_usec must be a non-negative integer" % location)
		if time <= previous_time:
			return _fail("%s: time_usec must increase (%s after %s)" % [location, time, previous_time])
		previous_time = time
		var basis: Variant = row.get("basis")
		if basis not in ["screen", "ipad_device"]:
			return _fail("%s: basis must be screen or ipad_device" % location)
		var components: Variant = row.get("gravity")
		if not components is Array or components.size() != 3 or not components.all(_is_number):
			return _fail("%s: gravity must contain three finite numbers" % location)
		var gravity := Vector3(components[0], components[1], components[2])
		if not gravity.is_finite():
			return _fail("%s: gravity is outside the supported range" % location)
		var calibrate: Variant = row.get("calibrate")
		if not calibrate is bool:
			return _fail("%s: calibrate must be a boolean" % location)
		var expected: Variant = row.get("expected")
		if not expected is Dictionary or not _is_number(expected.get("roll_rad")) or not _is_number(expected.get("steering")) or not expected.get("opposite_bottom") is bool:
			return _fail("%s: expected must contain roll_rad, steering and opposite_bottom" % location)

		var previous_bottom := motion.opposite_bottom
		_apply(motion, gravity, basis, calibrate)
		if motion.opposite_bottom != expected["opposite_bottom"]:
			return _fail("%s: opposite_bottom expected %s, got %s" % [location, expected["opposite_bottom"], motion.opposite_bottom])
		var roll_error := absf(motion.visual_roll - expected["roll_rad"])
		if roll_error > SAMPLE_TOLERANCE:
			return _fail("%s: roll_rad expected %s, got %s" % [location, expected["roll_rad"], motion.visual_roll])
		if absf(motion.steering - expected["steering"]) > SAMPLE_TOLERANCE:
			return _fail("%s: steering expected %s, got %s" % [location, expected["steering"], motion.steering])
		max_roll_error = maxf(max_roll_error, roll_error)
		if previous_bottom != motion.opposite_bottom:
			flips.append(sample_number)
		if calibrate:
			calibrated_steering.append(motion.steering)
	if sample_number == 0:
		return _fail("%s contains no motion samples" % path)

	print("PASS motion trace: %d samples, flip samples %s, calibrated steering %s, max roll error %.8f rad" % [sample_number, flips, calibrated_steering, max_roll_error])
	return true


static func record(tree: SceneTree, path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _fail("Could not open %s: %s" % [path, error_string(FileAccess.get_open_error())])
	if not file.store_line(JSON.stringify({"version": VERSION})):
		return _fail("Could not write %s header: %s" % [path, error_string(file.get_error())])
	Engine.max_fps = 60
	print("Recording gravity for five seconds. Press Space or Enter to calibrate.")
	var started := Time.get_ticks_usec()
	var time_usec := 0
	var basis := "ipad_device" if OS.has_feature("ios") else "screen"
	var motion := MotionControls.new()
	var sample_number := 0
	while time_usec < RECORD_DURATION_USEC:
		var gravity := Input.get_gravity()
		var calibrate := Input.is_action_just_pressed(&"ui_accept")
		_apply(motion, gravity, basis, calibrate)
		var row := {
			"time_usec": time_usec,
			"basis": basis,
			"gravity": [gravity.x, gravity.y, gravity.z],
			"calibrate": calibrate,
			"expected": {
				"roll_rad": motion.visual_roll,
				"steering": motion.steering,
				"opposite_bottom": motion.opposite_bottom,
			},
		}
		if not file.store_line(JSON.stringify(row, "", true, true)):
			return _fail("Could not write %s sample %d: %s" % [path, sample_number + 1, error_string(file.get_error())])
		sample_number += 1
		await tree.process_frame
		time_usec = Time.get_ticks_usec() - started
	print("Recorded %d motion samples to %s" % [sample_number, path])
	return true


static func _apply(motion: MotionControls, gravity: Vector3, basis: String, calibrate: bool) -> void:
	motion.sample_gravity(gravity, basis == "ipad_device")
	if calibrate:
		motion.calibrate()


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _fail(message: String) -> bool:
	printerr("Motion trace: ", message)
	return false
