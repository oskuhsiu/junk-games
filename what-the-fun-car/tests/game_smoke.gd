extends SceneTree

const CircuitDriver = preload("res://tools/circuit_driver.gd")

const COURSE_KEYS := ["breakwater_bay_v1", "red_mesa_v1"]
const VEHICLE_KEYS := RacingGame.VEHICLE_IDS
const SLOW_APPROACH_VEHICLES := ["fire_engine", "city_bus", "alder_locomotive", "twin_turboprop", "jet_airliner"]
const SLOW_STAMP_VEHICLES := ["refuse_truck", "mobile_crane", "concrete_mixer", "broadcast_truck"]
const EVENT_KEYS := ["time_trial_1lap_v1", "stamp_run_1lap_v1"]
const LEGACY_SECONDS := 61.75

var game: RacingGame
var record_path := "res://build/game-smoke-%d.cfg" % OS.get_process_id()
var _max_speed: float = 0.0
var _max_error: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	if "--cup-only" in OS.get_cmdline_user_args():
		var passed := await _verify_cup()
		OS.delay_msec(100)
		await process_frame
		quit(0 if passed else 1)
		return
	var smoke_path := record_path
	if not await _verify_cup():
		quit(1)
		return
	record_path = smoke_path
	var legacy := ConfigFile.new()
	legacy.set_value("circuit_01", "best_lap_seconds", LEGACY_SECONDS)
	legacy.set_value("circuit_01", "vehicle_id", "pickup")
	assert(legacy.save(record_path) == OK)
	_open_game()

	await process_frame
	assert(game.course_index == 0 and game.vehicle_index == 0 and game.event_index == 0)
	assert(not game.running and not game.finished and is_zero_approx(game.best_lap))
	assert(game.gates == null)
	await _verify_pause_and_restart()
	await _verify_early_finish()
	for course in range(COURSE_KEYS.size()):
		await _verify_skipped_checkpoint_and_respawn(course)

	var runs: Dictionary = {}
	for course in range(COURSE_KEYS.size()):
		for vehicle in range(VEHICLE_KEYS.size()):
			for event in range(EVENT_KEYS.size()):
				_select(course, vehicle, event)
				await physics_frame
				assert(not game.running and not game.finished)
				assert(game.completed_laps == 0 and game.splits.is_empty() and game.stamps == 0)
				assert(is_zero_approx(game.lap_time) and is_zero_approx(game.best_lap))
				assert((game.gates == null) == (event == 0))
				assert(game.duty == null and not game.siren_on and not game.audio._siren.playing)

				var collect_stamps := event == 1 and (course == 0 or SLOW_APPROACH_VEHICLES.has(VEHICLE_KEYS[vehicle]))
				var section := _section(course, vehicle, event)
				var result := await _race(section, collect_stamps)
				if result.is_empty():
					quit(1)
					return
				runs[section] = result
				game.hud.selection_requested.emit()

	_select(0, 0, RacingGame.REVERSE_TRIAL)
	var reverse_section := "breakwater_bay_v1/rally_pickup_v1/time_trial_reverse_1lap_v1"
	runs[reverse_section] = await _race(reverse_section, false)
	var saved := ConfigFile.new()
	assert(saved.load(record_path) == OK)
	assert(saved.get_section_keys("circuit_01").size() == 2)
	assert(saved.get_value("circuit_01", "best_lap_seconds") == LEGACY_SECONDS)
	assert(saved.get_value("circuit_01", "vehicle_id") == "pickup")
	assert(saved.get_sections().size() == runs.size() + 1)
	for section in runs:
		assert(is_equal_approx(saved.get_value(section, "best_lap_seconds"), runs[section].score_seconds))
		assert(is_equal_approx(saved.get_value(section, "raw_seconds"), runs[section].lap_seconds))
		var sectors: Array = saved.get_value(section, "sector_seconds")
		assert(sectors.size() == runs[section].splits.size())
		for sector in range(sectors.size()):
			assert(is_equal_approx(sectors[sector], runs[section].splits[sector]))
		assert(saved.get_value(section, "stamps") == runs[section].stamps)

	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	for course in range(COURSE_KEYS.size()):
		for vehicle in range(VEHICLE_KEYS.size()):
			for event in range(EVENT_KEYS.size()):
				_select(course, vehicle, event)
				var section := _section(course, vehicle, event)
				assert(is_equal_approx(game.best_lap, runs[section].score_seconds), "Incorrect reloaded record for " + section)

	_select(0, 0, RacingGame.REVERSE_TRIAL)
	assert(is_equal_approx(game.best_lap, runs[reverse_section].score_seconds))

	var file := FileAccess.open("res://build/game-smoke.json", FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(runs, "\t"))
	file.close()
	print("PASS game: pause, restart, ordered progression, physical finishes, stamp scoring and %d isolated reloaded records" % runs.size())
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	quit(0)


func _verify_cup() -> bool:
	record_path = "res://build/game-smoke-cup-%d.cfg" % OS.get_process_id()
	var lap_records := ConfigFile.new()
	for course in range(COURSE_KEYS.size()):
		lap_records.set_value(_section(course, 1, 0), "best_lap_seconds", LEGACY_SECONDS + course)
	assert(lap_records.save(record_path) == OK)
	_open_game()
	await process_frame
	_tap(game.hud._vehicle, 0.83)
	assert(game.vehicle_index == 1 and game.best_lap == LEGACY_SECONDS)
	_choose_event(RacingGame.CUP)
	assert(game.course_index == 0 and game.gates == null and game.opponents.is_empty())
	assert(game.hud._course.disabled and not game.hud._vehicle.disabled)
	_tap(game.hud._drive_button)
	for offset: float in [game.track.checkpoint_offsets[0], game.track.track_length]:
		await _drive_through(offset)
	assert(game.running and not game.finished and not game.hud._cup_confirm_button.is_visible_in_tree())
	assert(game.completed_laps == 0)
	game.hud.restart_requested.emit()
	var discarded := await _finish_session_lap(0.95)
	var saved := ConfigFile.new()
	assert(saved.load(record_path) == OK and saved.get_sections() == lap_records.get_sections())
	_tap(game.hud._retry_button)
	var first := await _finish_session_lap()
	assert(first < discarded)
	assert(game.hud._result_splits[0].text.ends_with(game.hud.format_time(first)))
	_tap(game.hud._cup_confirm_button)
	assert(game.course_index == 1 and game.hud._vehicle.disabled and not game.running)
	saved.clear()
	assert(saved.load(record_path) == OK)
	assert(saved.get_value(RacingGame.CUP_PROGRESS, "first_seconds") == first)
	assert(saved.get_value(RacingGame.CUP_PROGRESS, "vehicle") == VEHICLE_KEYS[1])
	var cup_section := RacingGame.CUP_RECORD % VEHICLE_KEYS[1]
	assert(not saved.has_section(cup_section))
	await _reopen_game()
	assert(game.event_index == RacingGame.CUP and game.course_index == 1 and game.vehicle_index == 1)
	assert(game.car.global_transform.is_equal_approx(game.track.get_spawn_transform()))
	_tap(game.hud._drive_button)
	Input.action_press("accelerate_max")
	for frame in range(60):
		await physics_frame
	CircuitDriver.release()
	assert(game.lap_time > 0.0 and game.car.speed_kph > 20.0)
	await _reopen_game()
	assert(game.event_index == RacingGame.CUP and game.course_index == 1 and game.vehicle_index == 1)
	assert(game.lap_time == 0.0 and game.car.global_transform.is_equal_approx(game.track.get_spawn_transform()))
	_tap(game.hud._drive_button)
	var second := await _finish_session_lap()
	var best_total := first + second
	_assert_cup_result(first, second)
	saved.clear()
	assert(saved.load(record_path) == OK and not saved.has_section(RacingGame.CUP_PROGRESS))
	assert(saved.get_value(cup_section, "best_total_seconds") == best_total)
	assert(saved.get_value(cup_section, "stage_seconds") == [first, second])
	print("PASS Cup resume: first %.4f s, second %.4f s, total %.4f s" % [first, second, best_total])

	await _reopen_game()
	assert(game.event_index == 0 and game.course_index == 0)
	_tap(game.hud._vehicle, 0.83)
	_choose_event(RacingGame.CUP)
	_tap(game.hud._drive_button)
	await _finish_session_lap()
	_tap(game.hud._cup_confirm_button)
	_tap(game.hud._cup_restart_button)
	assert(game.course_index == 0 and game.vehicle_index == 1 and game.lap_time == 0.0)
	saved.clear()
	assert(saved.load(record_path) == OK and not saved.has_section(RacingGame.CUP_PROGRESS))
	assert(saved.get_value(cup_section, "best_total_seconds") == best_total)
	_tap(game.hud._drive_button)
	var reset_first := await _finish_session_lap(0.90)
	_tap(game.hud._cup_confirm_button)
	_tap(game.hud._drive_button)
	var reset_second := await _finish_session_lap(0.90)
	_assert_cup_result(reset_first, reset_second)
	assert(reset_first + reset_second > best_total)
	saved.clear()
	assert(saved.load(record_path) == OK and not saved.has_section(RacingGame.CUP_PROGRESS))
	assert(saved.get_value(cup_section, "best_total_seconds") == best_total)
	assert(saved.get_value(cup_section, "stage_seconds") == [first, second])
	await _reopen_game()
	_tap(game.hud._vehicle, 0.83)
	assert(game.best_lap == LEGACY_SECONDS)
	_tap(game.hud._course, 0.83)
	assert(game.best_lap == LEGACY_SECONDS + 1)
	game.queue_free()
	await process_frame
	print("PASS Cup start over: %.4f s + %.4f s, lower cup best and both existing solo bests preserved" % [reset_first, reset_second])
	return true


func _assert_cup_result(first: float, second: float) -> void:
	assert(game.hud._result_splits[0].text == "BREAKWATER BAY    " + game.hud.format_time(first))
	assert(game.hud._result_splits[1].text == "RED MESA    " + game.hud.format_time(second))
	assert(game.hud._result_time.text == game.hud.format_time(first + second))


func _choose_event(event: int) -> void:
	for step in range(20):
		if game.event_index == event:
			return
		_tap(game.hud._event, 0.83)
	assert(game.event_index == event, "Event is missing from the picker")


func _tap(button: Button, horizontal := 0.5) -> void:
	assert(button.is_visible_in_tree() and not button.disabled)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 5
		event.pressed = pressed
		event.position = button.get_global_transform_with_canvas() * (button.size * Vector2(horizontal, 0.5))
		root.push_input(event, true)


func _reopen_game() -> void:
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame


func _finish_session_lap(pace := 1.0) -> float:
	assert(game.running)
	var distance := 0.0
	var previous := game.track.progress_at(game.car.global_position)
	for frame in range(12000):
		if game.finished:
			break
		CircuitDriver.drive(game, false, pace)
		await physics_frame
		var progress := game.track.progress_at(game.car.global_position)
		var travelled := fposmod(progress - previous, game.track.track_length)
		if travelled < 25.0:
			distance += travelled
		previous = progress
	CircuitDriver.release()
	assert(game.finished and not game.running and game.completed_laps == 1)
	assert(distance > game.track.track_length - 2.0 and game.splits.size() == 3)
	return game.lap_time


func _open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = record_path
	root.add_child(game)


func _select(course: int, vehicle: int, event: int) -> void:
	var forward := posmod(vehicle - game.vehicle_index, VEHICLE_KEYS.size())
	var backward := posmod(game.vehicle_index - vehicle, VEHICLE_KEYS.size())
	if forward <= backward:
		for step in range(forward):
			game.hud.vehicle_requested.emit()
	else:
		for step in range(backward):
			game.hud.vehicle_previous_requested.emit()
	if game.course_index != course:
		while game.event_index != 0:
			game.hud.event_requested.emit()
		game.hud.course_requested.emit()
	while game.event_index != event:
		game.hud.event_requested.emit()
	assert(game.course_index == course and game.vehicle_index == vehicle and game.event_index == event)


func _section(course: int, vehicle: int, event: int) -> String:
	return "%s/%s/%s" % [COURSE_KEYS[course], VEHICLE_KEYS[vehicle], EVENT_KEYS[event]]


func _verify_pause_and_restart() -> void:
	game.hud.start_requested.emit()
	assert(game.running)
	Input.action_press("accelerate_max")
	for frame in range(150):
		await physics_frame
	assert(game.car.speed_kph > 60.0, "Full game input did not accelerate car")
	assert(game.completed_laps == 0 and not game.finished)
	Input.action_release("accelerate_max")

	game.hud.pause_requested.emit()
	assert(not game.running and not game.finished)
	var paused_at := game.car.global_position
	var paused_time := game.lap_time
	for frame in range(30):
		await physics_frame
	assert(game.car.global_position.distance_to(paused_at) < 0.001)
	assert(is_equal_approx(game.lap_time, paused_time))
	game.hud.start_requested.emit()
	assert(game.running)
	for frame in range(30):
		await physics_frame
	assert(game.car.speed_kph > 45.0, "Pause/resume discarded momentum")
	assert(game.car.global_position.distance_to(paused_at) > 3.0, "Resume failed to continue movement")

	var camera_mode := game.camera_mode
	game.hud.view_requested.emit()
	assert(game.camera_mode != camera_mode)
	game.hud.restart_requested.emit()
	assert(game.running and not game.finished and game.completed_laps == 0)
	assert(is_zero_approx(game.lap_time) and game.splits.is_empty() and game.stamps == 0)
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	assert(not game.running and not game.finished and game.completed_laps == 0)
	assert(is_zero_approx(game.lap_time) and game.splits.is_empty() and game.stamps == 0)


func _verify_early_finish() -> void:
	game.hud.start_requested.emit()
	var spawn := game.track.sample_transform(-18.0)
	spawn.origin.y += 0.75
	game.car.reset_to(spawn)
	await physics_frame
	var initial_progress := game.track.progress_at(game.car.global_position)
	assert(initial_progress > game.track.track_length - 20.0)
	for frame in range(210):
		_drive(false)
		await physics_frame
	CircuitDriver.release()
	assert(game.track.progress_at(game.car.global_position) < 75.0, "Driver did not cross the finish line")
	assert(game.running and not game.finished and game.completed_laps == 0 and game.splits.is_empty())
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()


func _verify_skipped_checkpoint_and_respawn(course: int) -> void:
	_select(course, 0, 0)
	await physics_frame
	var track := game.track
	var grid := track.get_spawn_transform()
	assert(track.course_index == course and game.hud._course.text == RacingGame.COURSE_NAMES[course])
	assert(game.car.global_transform.is_equal_approx(grid))
	game.hud.start_requested.emit()
	var checkpoints := track.checkpoint_offsets
	for offset: float in [checkpoints[0], track.track_length / 3.0, checkpoints[2], track.track_length * 2.0 / 3.0, checkpoints[3]]:
		await _drive_through(offset)
	assert(game.splits.size() == 2)
	await _drive_through(track.track_length)
	assert(game.running and not game.finished and game.completed_laps == 0, "Finished despite skipping checkpoint 2")
	assert(game._next_checkpoint == 1 and game.splits.size() == 2 and game.lap_time > 0.0)
	assert(is_zero_approx(game.score_time) and is_zero_approx(game.best_lap))
	var saved := ConfigFile.new()
	assert(saved.load(record_path) == OK and saved.get_sections() == PackedStringArray(["circuit_01"]))

	var off_road := grid
	off_road.origin = Vector3(350.0, 2.0, grid.origin.z)
	game.car.reset_to(off_road)
	var lowest_y := off_road.origin.y
	for frame in range(180):
		await physics_frame
		lowest_y = minf(lowest_y, game.car.global_position.y)
		if is_zero_approx(game.lap_time):
			break
	assert(lowest_y < -6.0, "Car did not fall off " + RacingGame.COURSE_NAMES[course])
	assert(game.car.global_transform.is_equal_approx(grid), "Did not respawn at the selected grid")
	assert(game.running and not game.finished and game.completed_laps == 0)
	assert(is_zero_approx(game.lap_time) and is_zero_approx(game.score_time))
	assert(game._next_checkpoint == 0 and game.splits.is_empty() and game.stamps == 0)
	assert(Vector2(game.car.linear_velocity.x, game.car.linear_velocity.z).is_zero_approx())
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	print("PASS %s: grid, skipped checkpoint 2 rejected at finish, off-road fall to %.2f m and clean respawn" % [RacingGame.COURSE_NAMES[course], lowest_y])


func _drive_through(offset: float) -> void:
	var track := game.track
	var approach := offset - 15.0
	var spawn := track.sample_transform(approach)
	spawn.origin.y += 0.75
	game.car.reset_to(spawn)
	await physics_frame
	await physics_frame
	var travelled := 0.0
	for frame in range(210):
		_drive(false)
		await physics_frame
		travelled = fposmod(track.progress_at(game.car.global_position) - approach, track.track_length)
		if travelled > 15.0 and travelled < 35.0:
			break
	CircuitDriver.release()
	assert(travelled > 15.0 and travelled < 35.0, "Driver did not cross the track mark at %.1f m" % offset)
	await physics_frame


func _race(section: String, collect_stamps: bool) -> Dictionary:
	_max_speed = 0.0
	_max_error = 0.0
	game.hud.start_requested.emit()
	assert(game.running)
	assert(not game.siren_on and not game.audio._siren.playing, "Test drive starts with siren off")
	var responder := RaceAudio.SIRENS.has(VEHICLE_KEYS[game.vehicle_index])
	if game.event_index == 0 and (not responder or game.course_index == 0):
		game.hud.siren_requested.emit()
		if not responder:
			assert(not game.siren_on and not game.audio._siren.playing, "Civilian vehicles ignore the siren button")
		else:
			assert(game.siren_on and game.audio._siren.playing, "Responder siren is available during a test drive")
			game.hud.siren_requested.emit()
			assert(not game.siren_on and not game.audio._siren.playing, "Responder siren can be switched off during a test drive")
			game.hud.siren_requested.emit()
	var frames := 0
	var distance_travelled := 0.0
	var previous_progress := game.track.progress_at(game.car.global_position)
	while not game.finished and frames < 12000:
		_drive(collect_stamps)
		await physics_frame
		frames += 1
		var progress := game.track.progress_at(game.car.global_position)
		var travelled := fposmod(progress - previous_progress, game.track.track_length)
		if travelled < 25.0:
			distance_travelled += travelled
		previous_progress = progress
		if frames % 1800 == 0:
			print("Driving %s: frame=%s progress=%.1f speed=%.1f" % [section, frames, progress, game.car.speed_kph])
	CircuitDriver.release()
	assert(game.finished and not game.running and game.completed_laps == 1, "Could not finish " + section)
	assert(not game.siren_on and not game.audio._siren.playing, "The result stops the test-drive siren")
	assert(distance_travelled > game.track.track_length - 2.0, "Finished before driving a full circuit in " + section)
	assert(game.splits.size() == 3)

	var expected_score := game.lap_time
	var expected_stamps := 3 if collect_stamps else 0
	assert(game.stamps == expected_stamps, "Expected %d stamps in %s, collected %d" % [expected_stamps, section, game.stamps])
	if game.event_index == 1:
		expected_score += (3 - game.stamps) * 5.0
	assert(is_equal_approx(game.score_time, expected_score))
	assert(is_equal_approx(game.best_lap, game.score_time))
	var split_total := 0.0
	for duration in game.splits:
		assert(duration > 0.0)
		split_total += duration
	assert(is_equal_approx(split_total, game.lap_time))

	var raw_seconds := game.lap_time
	for frame in range(30):
		await physics_frame
	assert(is_equal_approx(game.lap_time, raw_seconds) and game.completed_laps == 1)
	var result := {
		"lap_seconds": raw_seconds,
		"score_seconds": game.score_time,
		"splits": game.splits.duplicate(),
		"stamps": game.stamps,
		"lap_distance_m": distance_travelled,
		"track_length_m": game.track.track_length,
		"max_speed_kph": _max_speed,
		"max_lateral_error_m": _max_error,
		"frames": frames
	}
	print("PASS %s %s" % [section, JSON.stringify(result)])
	return result


func _drive(collect_stamps: bool) -> void:
	var vehicle_id: String = VEHICLE_KEYS[game.vehicle_index]
	var slow_approach := vehicle_id in SLOW_APPROACH_VEHICLES or (
		game.event_index == 1 and vehicle_id in SLOW_STAMP_VEHICLES
	)
	CircuitDriver.drive(game, collect_stamps, 0.8 if slow_approach else 1.0)
	var car := game.car
	var track := game.track
	var offset := track.progress_at(car.global_position)
	_max_speed = maxf(_max_speed, car.speed_kph)
	_max_error = maxf(_max_error, car.global_position.distance_to(track.sample_transform(offset).origin))
