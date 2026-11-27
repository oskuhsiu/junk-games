extends SceneTree

const MOTION_TRACE := preload("res://tests/motion_trace.gd")
const FLIP_TRACE := "res://tests/fixtures/motion_flip_calibration.jsonl"

var _failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_run.call_deferred()
	elif args.size() == 2 and args[0] == "--replay-motion":
		quit(0 if MOTION_TRACE.replay(args[1]) else 1)
	elif args.size() == 2 and args[0] == "--record-motion":
		_record_motion.call_deferred(args[1])
	else:
		printerr("Usage: motion_smoke.gd [-- --replay-motion PATH | --record-motion PATH]")
		quit(1)


func _run() -> void:
	if not MOTION_TRACE.replay(FLIP_TRACE):
		quit(1)
		return
	await _check_camera()
	_check_bottom_edges()
	_check_ipad_sensor_basis()
	await _check_race_input()
	await _check_road_gamepad()
	await _check_face_up_flight()
	if _failures == 0:
		print("PASS motion: gravity, bottom-edge hysteresis, calibration, inverted pedals, road gamepad and face-up flight")
	quit(0 if _failures == 0 else 1)


func _record_motion(path: String) -> void:
	var recorded: bool = await MOTION_TRACE.record(self, path)
	quit(0 if recorded else 1)


func _check_camera() -> void:
	var motion := MotionControls.new()
	motion.update_from_gravity(_gravity(0.0))
	_check(is_zero_approx(motion.visual_roll), "World should start upright")
	_check(is_zero_approx(motion.steering), "Steering should start centered")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await process_frame
	for degrees: float in [15.0, 45.0, 90.0, 135.0, 179.0, 181.0, 225.0, 270.0, 315.0, 360.0]:
		var angle := deg_to_rad(degrees)
		var gravity := _gravity(degrees)
		motion.update_from_gravity(gravity)
		_check(absf(motion.visual_roll + angle) < 0.0001, "Roll discontinuity at %s degrees" % degrees)
		camera.basis = Basis.IDENTITY
		camera.rotate_object_local(Vector3.BACK, motion.visual_roll)
		var rendered_down := (camera.unproject_position(Vector3(0.0, -1.0, -10.0)) - camera.unproject_position(Vector3(0.0, 0.0, -10.0))).normalized()
		var earth_down := Vector2(gravity.x, -gravity.y).normalized()
		_check(rendered_down.dot(earth_down) > 0.9999, "Rendered bottom diverges from gravity at %s degrees" % degrees)
	camera.free()


func _check_bottom_edges() -> void:
	for direction: float in [1.0, -1.0]:
		var motion := MotionControls.new()
		motion.update_from_gravity(_gravity(0.0))
		var edge_samples := [
			[119.0, false], [120.0, false], [121.0, true], [119.0, true],
			[90.0, true], [60.0, true], [59.0, false], [121.0, true],
			[165.0, true], [180.0, true], [195.0, true], [240.0, true],
			[299.0, true], [300.0, true], [301.0, false], [360.0, false],
			[420.0, false], [480.0, false], [481.0, true], [540.0, true],
			[600.0, true], [660.0, true], [661.0, false], [720.0, false],
		]
		for sample: Array in edge_samples:
			var degrees: float = sample[0]
			var opposite: bool = sample[1]
			var angle := direction * degrees
			motion.update_from_gravity(_gravity(angle))
			_check(motion.opposite_bottom == opposite, "Unexpected bottom edge at %s degrees" % angle)
			_check(absf(motion.visual_roll + deg_to_rad(angle)) < 0.0001, "Repeated turn lost roll at %s degrees" % angle)
			if degrees in [180.0, 360.0, 540.0, 720.0]:
				_check(is_zero_approx(motion.steering), "Steering should center at %s degrees" % angle)
			if degrees == 165.0:
				_check(motion.steering * direction < 0.0, "Steering before the opposite bottom should retain direction")
			if degrees == 195.0:
				_check(motion.steering * direction > 0.0, "Steering after the opposite bottom should retain direction")
	var motion := MotionControls.new()
	for invalid_gravity: Vector3 in [Vector3.ZERO, Vector3(0.0, 0.0, -9.81)]:
		motion.update_from_gravity(invalid_gravity)
		_check(not motion.opposite_bottom and is_zero_approx(motion.visual_roll), "Invalid gravity should preserve the initial state")
	motion.update_from_gravity(_gravity(180.0))
	_check(motion.opposite_bottom and is_zero_approx(motion.steering), "First valid sample can start upside down")
	motion.update_from_gravity(_gravity(155.0))
	_check(not is_zero_approx(motion.steering), "Steering should respond before calibration")
	var roll_before := motion.visual_roll
	motion.calibrate()
	_check(is_zero_approx(motion.steering), "Calibration should center steering")
	motion.update_from_gravity(_gravity(155.0))
	_check(is_zero_approx(motion.steering), "Calibration should hold when the sample repeats")
	_check(motion.opposite_bottom and is_equal_approx(motion.visual_roll, roll_before), "Calibration should preserve the selected edge and world roll")
	for invalid_gravity: Vector3 in [Vector3.ZERO, Vector3(0.0, 0.0, -9.81)]:
		motion.update_from_gravity(invalid_gravity)
		_check(motion.opposite_bottom and is_equal_approx(motion.visual_roll, roll_before), "Invalid gravity should preserve the last valid orientation")
	motion.update_from_gravity(_gravity(59.0))
	_check(not motion.opposite_bottom, "Calibrating steering should preserve the bottom-edge switching threshold")


func _check_ipad_sensor_basis() -> void:
	var motion := MotionControls.new()
	motion.update_from_ipad_gravity(Vector3(-8.153633, -1.095665, -5.337431))
	_check(absf(rad_to_deg(motion.visual_roll) + 7.6534) < 0.002, "Recorded Pp iPad pose should give a small counterclockwise camera roll")
	_check(not motion.opposite_bottom, "Recorded Pp iPad pose should keep the Home-right edge")
	for sign_of_turn: float in [-1.0, 1.0]:
		motion = MotionControls.new()
		for sample: Array in [[0.0, false], [30.0, false], [31.0, false], [90.0, false], [120.0, false], [121.0, true], [119.0, true], [60.0, true], [59.0, false]]:
			var degrees: float = sign_of_turn * sample[0]
			var angle := deg_to_rad(degrees)
			var device_gravity := Vector3(-cos(angle), -sin(angle), 0.0) * 9.81
			motion.update_from_ipad_gravity(device_gravity)
			_check(motion.opposite_bottom == sample[1], "Wrong iPad HUD bottom at physical %s degrees" % degrees)
			_check(absf(degrees + rad_to_deg(motion.visual_roll)) < 0.001, "Wrong camera roll at physical %s degrees" % degrees)
			if degrees == 0.0:
				_check(is_zero_approx(motion.steering), "Home-right level on iPad should steer straight")


func _check_race_input() -> void:
	Input.set_gravity(Vector3.ZERO)
	var game := RacingGame.new()
	game.record_path = "res://build/motion-input-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game._process(0.0)
	_check(is_zero_approx(game.hud.rotation), "HUD should start upright")
	_key(KEY_E, true)
	game._process(deg_to_rad(121.0) / 1.2)
	_key(KEY_E, false)
	_check(is_equal_approx(game.hud.rotation, PI), "E should flip the real race HUD through sampled input")
	game.start_run()
	await process_frame
	var pedal: TouchScreenButton = game.hud._accelerator
	var pedal_center := pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.position = pedal_center
	touch.pressed = true
	root.push_input(touch, true)
	game._process(0.0)
	_check(is_equal_approx(game.controls.throttle, 1.0), "Inverted accelerator should hit and drive throttle")
	_key(KEY_Q, true)
	game._process(deg_to_rad(70.0) / 1.2)
	_key(KEY_Q, false)
	game._process(0.0)
	_check(is_zero_approx(game.hud.rotation) and is_equal_approx(game.controls.throttle, 1.0), "A held accelerator stays engaged when the HUD turns upright")
	touch.pressed = false
	root.push_input(touch, true)
	game._process(0.0)
	_check(is_zero_approx(game.controls.throttle), "Releasing the inverted accelerator should clear throttle")
	game.toggle_pause()
	_key(KEY_Q, true)
	game._process(deg_to_rad(62.0) / 1.2)
	_key(KEY_Q, false)
	_check(is_zero_approx(game.hud.rotation), "Q should return the race HUD to its initial edge")
	Input.set_gravity(_gravity(180.0))
	game._process(0.0)
	_check(game.controls.device_active and is_equal_approx(game.hud.rotation, PI), "Sampled gravity should reach the real race HUD")
	Input.set_gravity(Vector3.ZERO)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame


func _check_road_gamepad() -> void:
	var game := preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = "res://build/gamepad-motion-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.hud._free_drive_button.pressed.emit()
	game.hud._destination_buttons[DrivingHud.Destination.PORT_ALDER].pressed.emit()
	await _ticks(45)
	_check(game.free_drive and game.running and game.track.name == "PortAlder" and game.car.grounded, "Garage opens a grounded Port Alder drive")
	var spawn := game.car.global_position
	_joy_axis(JOY_AXIS_LEFT_X, 0.12)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _ticks(3)
	_check(is_zero_approx(game.controls.steering) and is_zero_approx(game.controls.throttle), "A centered stick and released trigger produce neutral input")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await _ticks(65)
	var half_speed := game.car.speed_kph
	_check(is_equal_approx(game.controls.throttle, 0.5) and half_speed > 5.0, "Half trigger drives through the standard analog throttle")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(55)
	var full_speed := game.car.speed_kph
	_check(is_equal_approx(game.controls.throttle, 1.0) and full_speed > half_speed + 10.0 and game.car.position.distance_to(spawn) > 7.0, "Full trigger accelerates and leaves the Garage spawn")
	var facing := -game.car.basis.z
	_joy_axis(JOY_AXIS_LEFT_X, 0.5)
	await _ticks(18)
	var right_turn := -game.car.basis.z
	_check(game.controls.steering > 0.0 and game.controls.steering < 1.0 and right_turn.x > facing.x + 0.04, "Half stick steers the moving car right")
	_joy_axis(JOY_AXIS_LEFT_X, -1.0)
	await _ticks(20)
	_check(is_equal_approx(game.controls.steering, -1.0) and -game.car.basis.z.x < right_turn.x - 0.04, "Full left stick steers the moving car left")
	_joy_axis(JOY_AXIS_LEFT_X, 0.0)
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.5)
	var before_brake := game.car.speed_kph
	await _ticks(14)
	_check(is_equal_approx(game.controls.brake, 0.5) and game.car.speed_kph < before_brake, "Half brake trigger slows the car with full throttle held")
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _ticks(100)
	_check(game.car.speed_kph < 1.0 and is_equal_approx(game.controls.brake, 1.0), "Full brake takes priority and stops the car")
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _ticks(3)
	_check(is_zero_approx(game.controls.throttle) and is_zero_approx(game.controls.brake), "Released triggers clear independently")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(3)
	Input.joy_connection_changed.emit(7, false)
	await _ticks(3)
	_check(is_zero_approx(game.controls.throttle), "Disconnect clears a held gamepad trigger")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(3)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _ticks(3)
	if not game.running:
		game.hud._resume_button.pressed.emit()
	await _ticks(3)
	_check(is_zero_approx(game.controls.throttle), "Focus loss clears a held gamepad trigger")
	_key(KEY_W, true)
	await _ticks(30)
	_check(is_equal_approx(game.controls.throttle, 1.0) and game.car.speed_kph > 5.0, "Keyboard drives after the controller releases")
	_key(KEY_W, false)
	print("GAMEPAD right trigger 0.50 → %.2f km/h; 1.00 → %.2f km/h; left stick ±; both triggers → stopped; physical devices=%s" % [half_speed, full_speed, Input.get_connected_joypads()])
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame


func _joy_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 7
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func _check_face_up_flight() -> void:
	Input.set_gravity(Vector3.FORWARD * 9.81)
	var game := preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = "res://build/flight-motion-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.hud.flight_requested.emit()
	var flight := game.flight
	var tilt := deg_to_rad(18.0)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		flight.restart()
		var start := flight.plane.position
		Input.set_gravity(Vector3(direction.x * sin(tilt), direction.y * sin(tilt), -cos(tilt)) * 9.81)
		for tick in 48:
			await physics_frame
		var travel := flight.plane.position - start
		if is_zero_approx(direction.x):
			_check(-direction.y * travel.y > 5.0, "Pitch from a face-up grip should climb or descend with the tilt: %s" % direction)
		else:
			_check(direction.x * travel.x > 1.0 and absf(travel.y) < 0.3, "A sideways tilt from face-up should turn without climbing: %s" % direction)
		_check(is_zero_approx(game.hud.rotation) and flight.camera.global_basis.y.y > 0.5, "A small tilt from face-up should keep the flight view upright")
	Input.set_gravity(Vector3.ZERO)
	game.queue_free()
	await process_frame
	OS.delay_msec(200)
	await process_frame


func _gravity(degrees: float) -> Vector3:
	var angle := deg_to_rad(degrees)
	return Vector3(sin(angle), -cos(angle), 0.0) * 9.81


func _key(physical_keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical_keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
