extends SceneTree

const Lesson = preload("res://scripts/driving_lesson.gd")
const Steering = preload("res://scripts/circuit_opponent.gd")
const CircuitDriver = preload("res://tools/circuit_driver.gd")
const GO_FINGER := 3
const BRAKE_FINGER := 8

var game: RacingGame
var record_path := OS.get_temp_dir().path_join("driving-lesson-%d.cfg" % OS.get_process_id())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var timeout := create_timer(270.0)
	timeout.timeout.connect(func() -> void:
		printerr("Driving lesson verification timed out")
		quit(1)
	)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)
	root.size = Vector2i(1024, 768)
	await process_frame
	_tap(game.hud._course)
	assert(game.course_index == 1)
	_tap(game.hud._event, 0.1)
	assert(game.event_index == RacingGame.ROAD_TRIAL and game._race_course == 1)
	for attempt in 16:
		if game.event_index == RacingGame.DRIVING_LESSON:
			break
		_tap(game.hud._event, 0.1)
	assert(game.event_index == RacingGame.DRIVING_LESSON and game.course_index == 0 and game._race_course == 1)
	_tap(game.hud._drive_button)
	await _ticks(60)
	assert(game.running and game.lesson.step == Lesson.Step.CALIBRATE)
	assert(game.hud._lesson_calibrate.is_visible_in_tree())
	assert(not game.hud._timing.is_visible_in_tree() and not game.lesson._gate.visible)
	assert(not game.hud._lesson_panel.get_global_rect().intersects(game.hud._top_actions.get_global_rect()))
	assert(game.hud._lesson_panel.get_global_rect().encloses(game.hud._lesson_instruction.get_global_rect()))

	Input.set_gravity(Vector3(3.5, -9.16, 0.0))
	await _ticks(12)
	var roll := game.controls.visual_roll
	var camera_up := game.camera.global_basis.y
	assert(absf(game.controls.steering) > 0.1)
	_tap(game.hud._lesson_calibrate)
	await _ticks(6)
	assert(game.lesson.step == Lesson.Step.ACCELERATE and absf(game.controls.steering) < 0.001)
	assert(is_equal_approx(game.controls.visual_roll, roll) and camera_up.distance_to(game.camera.global_basis.y) < 0.001)
	assert(not game.hud._lesson_calibrate.is_visible_in_tree() and not game.lesson._gate.visible)
	print("PASS lesson calibration leaves the rendered horizon roll unchanged, at 4:3")

	var spawn := game.lesson.spawn
	var finish_approach := game.track.sample_transform(-0.8).translated_local(Vector3.UP * 0.75)
	game.car.reset_to(finish_approach)
	await _ticks(45)
	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	for frame in 100:
		await _ticks(1)
		if game._last_progress < 10.0:
			break
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	assert(game._last_progress < 10.0 and game.lesson.step == Lesson.Step.ACCELERATE, "Unexpected finish crossing state: progress %.2f, speed %.2f, step %d" % [game._last_progress, game.car.speed_kph, game.lesson.step])
	_key(KEY_R, true)
	_key(KEY_R, false)
	await _ticks(45)
	assert(game.car.global_position.slide(Vector3.UP).distance_to(spawn.origin.slide(Vector3.UP)) < 0.5)
	print("PASS driving through the early finish at less than 20 km/h stays on acceleration")

	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	await _wait_for_step(Lesson.Step.BRAKE, 250)
	assert(game.car.speed_kph >= Lesson.TARGET_SPEED)
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	await _ticks(1500)
	assert(game.car.speed_kph < Lesson.STOP_SPEED and game.lesson.step == Lesson.Step.BRAKE)
	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, true)
	await _ticks(10)
	assert(game.lesson.step == Lesson.Step.BRAKE)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, false)
	await _ticks(50)
	assert(game.controls.throttle > 0.0 and is_zero_approx(game.controls.brake))
	_touch_pedal(BRAKE_FINGER, game.hud._brake, true)
	await _ticks(3)
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	await _ticks(50)
	assert(game.car.speed_kph < Lesson.STOP_SPEED and game.lesson.step == Lesson.Step.BRAKE)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, false)
	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	await _ticks(45)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, true)
	await _wait_for_step(Lesson.Step.RELEASE, 260)
	assert(game.car.speed_kph < Lesson.STOP_SPEED and game.controls.throttle > 0.0 and game.controls.brake > 0.0)
	print("PASS coasting, starting from a stop and releasing GO early stay on braking. Held GO and BRAKE stopped at %.3f km/h" % game.car.speed_kph)
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	await _ticks(10)
	assert(game.lesson.step == Lesson.Step.RELEASE and is_zero_approx(game.controls.throttle) and game.controls.brake > 0.0)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, false)
	await _wait_for_step(Lesson.Step.TURN, 30)
	assert(game.lesson._gate.is_visible_in_tree() and not game.finished)
	assert(not game.hud._lesson_calibrate.is_visible_in_tree())
	print("PASS independent pedal releases and turn gate reveal")

	var turn_spawn := game.lesson.spawn
	await _approach_gate(-5.5)
	assert(game.lesson.failure == "MISSED THE GATE" and game.hud._lesson_retry.text == "RETRY STEP")
	_tap(game.hud._lesson_retry)
	await _ticks(45)
	assert(game.running and game.lesson.step == Lesson.Step.TURN and game.lesson.failure.is_empty())
	assert(game.car.global_position.slide(Vector3.UP).distance_to(turn_spawn.origin.slide(Vector3.UP)) < 0.5)

	Input.set_gravity(Vector3(9.65, -1.43, 0.0))
	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	for frame in 500:
		if game.finished:
			break
		await _ticks(1)
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	assert(game.lesson.failure == "COLLISION" and game.lesson.step == Lesson.Step.TURN)
	_tap(game.hud._lesson_retry)
	await _ticks(45)
	assert(game.running and game.lesson.step == Lesson.Step.TURN and game.lesson.failure.is_empty())
	assert(game.car.global_position.slide(Vector3.UP).distance_to(turn_spawn.origin.slide(Vector3.UP)) < 0.5)
	print("PASS a missed gate and an actual barrier collision both retry from the turn start")

	await _approach_gate(0.0)
	assert(game.finished and game.lesson.step == Lesson.Step.COMPLETE and game.lesson.failure.is_empty())
	assert(game.hud._lesson_outcome.text == "LESSON COMPLETE" and game.hud._lesson_retry.text == "PRACTISE AGAIN")
	assert(game.completed_laps == 0 and game.splits.is_empty() and is_zero_approx(game.lap_time))
	assert(not FileAccess.file_exists(record_path))
	_tap(game.hud._lesson_retry)
	await _ticks(45)
	assert(game.running and game.lesson.step == Lesson.Step.CALIBRATE)
	assert(game.car.global_position.slide(Vector3.UP).distance_to(spawn.origin.slide(Vector3.UP)) < 0.5)
	_tap(game.hud._lesson_calibrate)
	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	await _wait_for_step(Lesson.Step.BRAKE, 250)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, true)
	await _wait_for_step(Lesson.Step.RELEASE, 260)
	_touch_pedal(BRAKE_FINGER, game.hud._brake, false)
	await _ticks(10)
	assert(game.lesson.step == Lesson.Step.RELEASE and game.controls.throttle > 0.0 and is_zero_approx(game.controls.brake))
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	await _wait_for_step(Lesson.Step.TURN, 30)
	await _approach_gate(0.0)
	assert(game.finished and game.lesson.step == Lesson.Step.COMPLETE and not FileAccess.file_exists(record_path))
	print("PASS gate completion and Practise Again from calibration, with no formal lap data")

	_tap(game.hud._pages["lesson_outcome"].get_node("Garage"))
	await process_frame
	assert(game.lesson == null and game.course_index == 1 and game.event_index == 0)
	var trace_path := game._best_trace_path()
	assert(not FileAccess.file_exists(trace_path))
	_tap(game.hud._drive_button)
	Input.set_gravity(Vector3.ZERO)
	for frame in 12000:
		if game.finished:
			break
		CircuitDriver.drive(game, false)
		await _ticks(1)
	CircuitDriver.release()
	assert(game.finished and game.completed_laps == 1 and game.splits.size() == 3)
	var records := ConfigFile.new()
	assert(records.load(record_path) == OK)
	assert(records.get_sections() == PackedStringArray(["red_mesa_v1/rally_pickup_v1/time_trial_1lap_v1"]))
	print("PASS Garage restores Red Mesa Time Trial and records the regular %.2f-second lap" % game.lap_time)

	DirAccess.remove_absolute(record_path)
	DirAccess.remove_absolute(trace_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	quit()


func _approach_gate(lane: float) -> void:
	_touch_pedal(GO_FINGER, game.hud._accelerator, true)
	for frame in 1300:
		if game.finished:
			break
		var speed := game.car.speed_kph / 3.6
		var offset := game.track.progress_at(game.car.global_position)
		var aim := game.track.sample_transform(offset + 9.0 + speed * 0.4)
		var target := aim.origin + aim.basis.x * lane * smoothstep(190.0, 224.0, offset)
		var steering := Steering.pursuit_steering(game.car, target, speed)
		var tilt := deg_to_rad(steering * 36.0 + 21.0)
		Input.set_gravity(Vector3(sin(tilt), -cos(tilt), 0.0) * 9.81)
		if speed > 10.0:
			_touch_pedal(GO_FINGER, game.hud._accelerator, false)
		elif speed < 8.0:
			_touch_pedal(GO_FINGER, game.hud._accelerator, true)
		await _ticks(1)
	_touch_pedal(GO_FINGER, game.hud._accelerator, false)
	Input.set_gravity(Vector3(3.5, -9.16, 0.0))
	assert(game.finished, "Did not reach the turn gate at %s, %.1f km/h" % [game.car.global_position, game.car.speed_kph])


func _wait_for_step(step: Lesson.Step, limit: int) -> void:
	for frame in limit:
		if game.lesson.step == step:
			assert(game.hud._lesson_instruction.text == game.lesson.instruction())
			return
		await _ticks(1)
	assert(false, "No progress from step %d to %d at %.2f km/h" % [game.lesson.step, step, game.car.speed_kph])


func _ticks(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _tap(button: Button, x_fraction := 0.5) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * Vector2(x_fraction, 0.5))
	_touch(2, point, true)
	_touch(2, point, false)


func _touch_pedal(index: int, pedal: TouchScreenButton, pressed: bool) -> void:
	_touch(index, pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5), pressed)


func _touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event, true)
