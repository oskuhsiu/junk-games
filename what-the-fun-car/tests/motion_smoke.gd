extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var motion := MotionControls.new()
	motion.update_from_gravity(Vector3(0.0, -9.81, 0.0))
	assert(is_zero_approx(motion.visual_roll))
	assert(is_zero_approx(motion.steering))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await process_frame
	for degrees: float in [15.0, 45.0, 90.0, 135.0, 179.0, 181.0, 225.0, 270.0, 315.0, 360.0]:
		var angle := deg_to_rad(degrees)
		var gravity := Vector3(sin(angle), -cos(angle), 0.0) * 9.81
		motion.update_from_gravity(gravity)
		assert(absf(motion.visual_roll + angle) < 0.0001, "Roll discontinuity at %s degrees" % degrees)
		camera.basis = Basis.IDENTITY
		camera.rotate_object_local(Vector3.BACK, motion.visual_roll)
		var rendered_down := (camera.unproject_position(Vector3(0.0, -1.0, -10.0)) - camera.unproject_position(Vector3(0.0, 0.0, -10.0))).normalized()
		var earth_down := Vector2(gravity.x, -gravity.y).normalized()
		assert(rendered_down.dot(earth_down) > 0.9999, "Rendered bottom diverges from gravity")
	var roll_before := motion.visual_roll
	motion.calibrate()
	assert(is_zero_approx(motion.steering))
	assert(is_equal_approx(motion.visual_roll, roll_before), "Calibration rotated world")
	motion.update_from_gravity(Vector3(0.0, 0.0, -9.81))
	assert(is_equal_approx(motion.visual_roll, roll_before), "Flat posture lost last valid direction")
	print("PASS motion: projected gravity, full rotation, 180-degree continuity, calibration, flat posture")
	quit(0)
