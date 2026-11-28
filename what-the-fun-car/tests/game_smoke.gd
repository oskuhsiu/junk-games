extends SceneTree

const CircuitDriver = preload("res://tools/circuit_driver.gd")

const COURSE_KEYS := ["breakwater_bay_v1", "red_mesa_v1"]
const VEHICLE_KEYS := RacingGame.VEHICLE_IDS
const SLOW_APPROACH_VEHICLES := ["fire_engine", "city_bus", "alder_locomotive", "twin_turboprop", "jet_airliner", "metro_bus"]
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
	var arguments := OS.get_cmdline_user_args()
	var cup_only := "--cup-only" in arguments
	var hot_seat_only := "--hot-seat-only" in arguments
	var large_hud := "--large-hud" in arguments
	var paint_pack := "--paint-pack" in arguments
	if not large_hud and not paint_pack:
		var smoke_path := record_path
		var passed := true
		if not hot_seat_only:
			passed = await _verify_cup()
		if passed and not cup_only:
			passed = await _verify_hot_seat()
		if cup_only or hot_seat_only or not passed:
			OS.delay_msec(100)
			await process_frame
			quit(0 if passed else 1)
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
	if large_hud:
		await _verify_large_hud()
		return
	if paint_pack:
		await _verify_paint_pack()
		return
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
	assert(game.running and not game.finished and not game.hud._session_continue_button.is_visible_in_tree())
	assert(game.completed_laps == 0)
	game.hud.restart_requested.emit()
	var discarded := await _finish_session_lap(0.95)
	var saved := ConfigFile.new()
	assert(saved.load(record_path) == OK and saved.get_sections() == lap_records.get_sections())
	_tap(game.hud._retry_button)
	var first := await _finish_session_lap()
	assert(first < discarded)
	assert(game.hud._result_splits[0].text.ends_with(game.hud.format_time(first)))
	_tap(game.hud._session_continue_button)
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
	_tap(game.hud._session_continue_button)
	_tap(game.hud._cup_restart_button)
	assert(game.course_index == 0 and game.vehicle_index == 1 and game.lap_time == 0.0)
	saved.clear()
	assert(saved.load(record_path) == OK and not saved.has_section(RacingGame.CUP_PROGRESS))
	assert(saved.get_value(cup_section, "best_total_seconds") == best_total)
	_tap(game.hud._drive_button)
	var reset_first := await _finish_session_lap(0.90)
	_tap(game.hud._session_continue_button)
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


func _verify_hot_seat() -> bool:
	record_path = "res://build/game-smoke-hot-seat-%d.cfg" % OS.get_process_id()
	var solo_records := ConfigFile.new()
	for course in range(COURSE_KEYS.size()):
		for vehicle in range(3):
			for event in range(EVENT_KEYS.size()):
				solo_records.set_value(_section(course, vehicle, event), "best_lap_seconds", _solo_fixture_time(course, vehicle, event))
	assert(solo_records.save(record_path) == OK)
	_open_game()
	await process_frame
	_tap(game.hud._vehicle, 0.83)
	_tap(game.hud._course, 0.83)
	_tap(game.hud._opponent_button)
	_tap(game.hud._garage_items)
	assert(game.opponent_count == 1 and game.items_enabled)
	_choose_event(RacingGame.HOT_SEAT)
	assert(game.course_index == 1 and game.vehicle_index == 1)
	var grid := game.track.get_spawn_transform()
	assert(game.car.global_transform.is_equal_approx(grid))
	_tap(game.hud._drive_button)
	assert(game.opponents.is_empty() and game.tailwind == null and game.gates == null)
	var first := await _finish_session_lap(1.0, true)
	assert(game.hud._session_continue_button.text == "START PLAYER B" and game.hud._session_continue_button.is_visible_in_tree())
	for split_label in game.hud._result_splits:
		assert(split_label.text.is_empty())
	var finish_position := game.car.global_position
	for frame in range(30):
		await physics_frame
	assert(game.car.freeze and game.car.global_position.is_equal_approx(finish_position) and game.lap_time == first)

	_tap(game.hud._session_continue_button)
	assert(game.running and game._hot_seat_player_b and game.lap_time == 0.0)
	assert(game.car.global_transform.is_equal_approx(grid))
	_session_key(KEY_3, true, true)
	for frame in range(20):
		await physics_frame
	assert(not Input.is_action_pressed("accelerate_max") and game.car.speed_kph < 2.0)
	_session_key(KEY_3, false)
	_press_pedal(false, 6)
	_press_pedal(true, 7)
	for frame in range(45):
		await physics_frame
	assert(Input.is_action_pressed("accelerate") and game.car.speed_kph > 5.0)
	_press_pedal(false, 7)
	for offset: float in [game.track.checkpoint_offsets[0], game.track.track_length]:
		await _drive_through(offset)
	assert(game.running and not game.finished and game.completed_laps == 0)
	_session_key(KEY_R, true)
	_session_key(KEY_R, false)
	assert(game.running and game._hot_seat_player_b and game._hot_seat_first_seconds == first and game.lap_time == 0.0)
	assert(game.car.global_transform.is_equal_approx(grid))
	var second := await _finish_session_lap(0.92)
	_assert_hot_seat_result(first, second, "A WINS")
	print("PASS Hot Seat handoff: %.4f s vs %.4f s, held touch and key cleared, skipped gate rejected and B-only retry" % [first, second])

	_tap(game.hud._retry_button)
	assert(game.running and not game._hot_seat_player_b and game._hot_seat_first_seconds == 0.0 and game.lap_time == 0.0)
	var rematch_first := await _finish_session_lap()
	_tap(game.hud._session_continue_button)
	var rematch_second := await _finish_session_lap()
	_assert_hot_seat_result(rematch_first, rematch_second, "TIE")
	await _reopen_game()
	assert(game.event_index == 0)
	for course in range(COURSE_KEYS.size()):
		for vehicle in range(3):
			for event in range(EVENT_KEYS.size()):
				_select(course, vehicle, event)
				assert(game.best_lap == _solo_fixture_time(course, vehicle, event))
	var saved := ConfigFile.new()
	assert(saved.load(record_path) == OK and saved.encode_to_text() == solo_records.encode_to_text())
	game.queue_free()
	await process_frame
	print("PASS Hot Seat rematch: %.4f s vs %.4f s, tie and twelve untouched solo bests after reopen" % [rematch_first, rematch_second])
	return true


func _solo_fixture_time(course: int, vehicle: int, event: int) -> float:
	return LEGACY_SECONDS + course * 20.0 + vehicle * 5.0 + event


func _assert_hot_seat_result(first: float, second: float, outcome: String) -> void:
	assert(game.hud._result_title.text == outcome)
	assert(game.hud._result_splits[0].text == "PLAYER A    " + game.hud.format_time(first))
	assert(game.hud._result_splits[1].text == "PLAYER B    " + game.hud.format_time(second))
	assert(game.hud._retry_button.text == "REMATCH")


func _assert_cup_result(first: float, second: float) -> void:
	assert(game.hud._result_splits[0].text == "BREAKWATER BAY    " + game.hud.format_time(first))
	assert(game.hud._result_splits[1].text == "RED MESA    " + game.hud.format_time(second))
	assert(game.hud._result_time.text == game.hud.format_time(first + second))


func _choose_event(event: int, forward := true) -> void:
	for step in range(20):
		if game.event_index == event:
			return
		_tap(game.hud._event, 0.83 if forward else 0.08)
	assert(game.event_index == event, "Event is missing from the picker")


func _tap(button: Button, horizontal := 0.5) -> void:
	assert(button.is_visible_in_tree() and not button.disabled)
	var position := button.get_global_transform_with_canvas() * (button.size * Vector2(horizontal, 0.5))
	_session_touch(5, position, true)
	_session_touch(5, position, false)


func _press_pedal(pressed: bool, finger: int) -> void:
	var pedal := game.hud._accelerator
	var position := pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	_session_touch(finger, position, pressed)


func _session_touch(finger: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = pressed
	event.position = position
	root.push_input(event, true)


func _session_key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _reopen_game() -> void:
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame


func _finish_session_lap(pace := 1.0, hold_pedal := false) -> float:
	assert(game.running)
	var pedal_held := false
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
		if hold_pedal and not pedal_held and game.track.track_length - progress < 30.0:
			_press_pedal(true, 6)
			_session_key(KEY_3, true)
			pedal_held = true
			assert(game.hud._gesture.action == &"accelerate" and Input.is_physical_key_pressed(KEY_3))
	if hold_pedal:
		assert(pedal_held and game.hud._gesture.action.is_empty())
		assert(not Input.is_action_pressed("accelerate") and not Input.is_action_pressed("accelerate_max"))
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
	_choose_event(0, false)
	if game.course_index != course:
		game.hud.course_requested.emit()
	_choose_event(event)
	assert(game.course_index == course and game.vehicle_index == vehicle and game.event_index == event)


func _section(course: int, vehicle: int, event: int) -> String:
	return "%s/%s/%s" % [COURSE_KEYS[course], VEHICLE_KEYS[vehicle], EVENT_KEYS[event]]


func _verify_large_hud() -> void:
	var hud := game.hud
	var section := game._record_section()
	hud._garage_preferences.pressed.emit()
	hud._preference_tabs[&"Comfort"].pressed.emit()
	hud.find_child("hud_size_increase", true, false).pressed.emit()
	assert(hud._timing.is_visible_in_tree() and hud._timing.scale.x == 1.25)
	hud.find_child("Cancel", true, false).pressed.emit()
	assert(hud._timing.scale.x == 1.0 and not hud._timing.is_visible_in_tree())
	assert(not game._record.has_section_key("driving", "hud_size"))
	var captures := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--hud-captures="):
			captures = argument.trim_prefix("--hud-captures=")
	for large: bool in [false, true]:
		if large:
			hud._garage_preferences.pressed.emit()
			hud._preference_tabs[&"Comfort"].pressed.emit()
			hud.find_child("hud_size_increase", true, false).pressed.emit()
			hud._preference_apply.pressed.emit()
		var readout_scale := 1.25 if large else 1.0
		assert(game._record_section() == section and hud._timing.scale.x == readout_scale)
		Input.set_gravity(Vector3.DOWN * 9.81)
		hud._drive_button.pressed.emit()
		await process_frame
		for view in 2:
			if hud._view_button.is_visible_in_tree() and game.camera_mode != view:
				var view_centre := hud._view_button.get_global_rect().get_center()
				_hud_touch(1, view_centre, true)
				_hud_touch(1, view_centre, false)
			assert(game.camera_mode == view)
			var sector := game.track.track_length / 3.0
			var crossed := game.track.sample_transform(sector + 1.0)
			crossed.origin.y += 0.85
			game.car.reset_to(crossed)
			await physics_frame
			await physics_frame
			var progress := game.track.progress_at(game.car.global_position)
			game.splits.clear()
			game._sector_start = 0.0
			game.lap_time = 10000.0
			game.best_lap = 9999.0
			game._record.set_value(section, "sector_seconds", [0.01, 5000.0, 4998.99])
			game._last_progress = sector - 1.0
			game._advance_race(0.02, progress)
			assert(hud._message.text.contains("+9999.9") and hud._message.scale.x == readout_scale, "Long sector delta: " + hud._message.text)
			game._last_progress = progress
			game.set_process(false)
			game._process(0.0)
			hud.update_state(188.0, game.lap, 10000.0, 9999.0, 0.0, game.car.global_position)
			await process_frame
			await process_frame
			assert(hud._speed.text == "188" and hud._time.text == "166:40.00", "Readout: %s km/h, %s" % [hud._speed.text, hud._time.text])
			assert(hud._speed_group.scale.x == readout_scale and hud._map.route_line.size() > 2)
			for label: Label in [hud._speed, hud._time, hud._best, hud._message]:
				assert(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x)
			assert(not hud._timing.get_global_rect().intersects(hud._top_actions.get_global_rect()))
			assert(not hud._map.get_global_rect().intersects(hud._top_actions.get_global_rect()))
			if not captures.is_empty():
				RenderingServer.force_draw(true)
				var frame := root.get_texture().get_image()
				assert(frame.get_size() == root.size)
				var shot := "%dx%d-%s-%s.png" % [root.size.x, root.size.y, "large" if large else "standard", "chase" if view else "cockpit"]
				assert(frame.save_png(captures.path_join(shot)) == OK)
			game.set_process(true)
		var gas := hud._accelerator.get_global_transform_with_canvas() * Vector2(54, 48)
		var brake := hud._brake.get_global_transform_with_canvas() * Vector2(54, 48)
		_hud_touch(3, gas, true)
		_hud_touch(8, brake, true)
		assert(Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"))
		Input.set_gravity(Vector3.UP * 9.81)
		await process_frame
		await process_frame
		assert(hud._opposite_bottom and Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"))
		_hud_touch(3, gas, false)
		assert(not Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"))
		_hud_touch(8, brake, false)
		assert(not Input.is_action_pressed("brake"))
		gas = hud._accelerator.get_global_transform_with_canvas() * Vector2(54, 48)
		brake = hud._brake.get_global_transform_with_canvas() * Vector2(54, 48)
		_hud_touch(3, gas, true)
		_hud_touch(8, brake, true)
		_hud_touch(8, brake, false)
		assert(Input.is_action_pressed("accelerate") and not Input.is_action_pressed("brake"))
		_hud_touch(3, gas, false)
		Input.set_gravity(Vector3.DOWN * 9.81)
		await process_frame
		await process_frame
		hud.pause_requested.emit()
		hud.selection_requested.emit()
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	hud = game.hud
	assert(game._record_section() == section and hud._timing.scale.x == 1.25)
	hud._garage_preferences.pressed.emit()
	hud._preference_tabs[&"Comfort"].pressed.emit()
	assert(hud._preference_values[&"hud_size"].text == "Large")
	hud.find_child("Defaults", true, false).pressed.emit()
	assert(hud._preference_values[&"hud_size"].text == "Standard" and hud._timing.scale.x == 1.0)
	hud._preference_apply.pressed.emit()
	assert(game._record.get_value("driving", "hud_size") == 0 and game._record_section() == section)
	print("PASS Large HUD: %s window, %s canvas, both sizes and cameras, live cancel, persistence, defaults, independent pedals across a flip and same race record section %s" % [root.size, hud.size, section])
	Input.set_gravity(Vector3.ZERO)
	DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	quit(0)


func _hud_touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func _verify_paint_pack() -> void:
	var hud := game.hud
	var sample := ProjectSettings.globalize_path("res://tools/examples/paint-pack.json")
	var original_file := FileAccess.get_sha256(sample)
	var bad_path := ProjectSettings.globalize_path("res://build/invalid-paint-pack-%d.json" % OS.get_process_id())
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sample))
	var custom := Color("c74986")
	hud.paint_requested.emit()
	var built_in := game.car._paint_color
	var saved_paint := FileAccess.get_sha256(record_path)
	hud._orbit_entry.pressed.emit()
	hud._paint_pack_entry.pressed.emit()
	assert(hud.orbit.visible and hud._paint_pack_panel.is_visible_in_tree())
	hud._paint_pack_dialog.file_selected.emit(sample)
	assert(hud._paint_pack_enable.is_visible_in_tree() and game.car._paint_color == custom)
	var metadata := hud._paint_pack_metadata.text
	for text: String in ["V1", data.id, "#C74986", data.author, data.source, data.license]:
		assert(metadata.contains(text))
	for invalid: Array in [["version", 2, "version"], ["license", null, "license"], ["vehicle", "comet_gt_v1", "vehicle"], ["color", "#C74986FF", "color"], ["script", "never executed", "Unsupported field"], ["color", "#002277", "Duplicate pack ID"]]:
		var copy := data.duplicate()
		if invalid[1] == null:
			copy.erase(invalid[0])
		else:
			copy[invalid[0]] = invalid[1]
		var file := FileAccess.open(bad_path, FileAccess.WRITE)
		assert(file.store_string(JSON.stringify(copy)))
		file.close()
		var bad_file := FileAccess.get_sha256(bad_path)
		hud._paint_pack_dialog.file_selected.emit(bad_path)
		assert(hud._paint_pack_error.text.contains(invalid[2]), hud._paint_pack_error.text)
		assert(game.car._paint_color == custom and hud._paint_pack_metadata.text == metadata)
		assert(FileAccess.get_sha256(bad_path) == bad_file)
	assert(FileAccess.get_sha256(sample) == original_file and FileAccess.get_sha256(record_path) == saved_paint)
	hud._orbit_back.pressed.emit()
	assert(game.car._paint_color == built_in)
	hud._orbit_entry.pressed.emit()
	hud._paint_pack_entry.pressed.emit()
	hud._paint_pack_dialog.file_selected.emit(sample)
	hud._paint_pack_enable.pressed.emit()
	assert(hud._paint_pack_metadata.text.contains("ENABLED") and not hud._paint_pack_enable.visible)
	hud._orbit_back.pressed.emit()
	hud.vehicle_requested.emit()
	assert(not hud._paint_pack_available and game.car._paint_color != custom)
	hud.vehicle_previous_requested.emit()
	assert(hud._paint_pack_available and game.car._paint_color == custom)
	hud._drive_button.pressed.emit()
	Input.action_press("accelerate_max")
	for tick in 160:
		await physics_frame
	Input.action_release("accelerate_max")
	assert(game.running and game.lap_time > 1.0 and game.car.speed_kph > 60.0)
	var paint_material: ShaderMaterial = game.car._body.material_override
	assert(paint_material.get_shader_parameter("paint_color") == custom and FileAccess.get_sha256(record_path) == saved_paint)
	hud.pause_requested.emit()
	hud.selection_requested.emit()
	hud._orbit_entry.pressed.emit()
	hud._paint_pack_entry.pressed.emit()
	hud._paint_pack_disable.pressed.emit()
	assert(game.car._paint_color == built_in and not hud._paint_pack_disable.visible)
	hud._paint_pack_dialog.file_selected.emit(sample)
	hud._paint_pack_enable.pressed.emit()
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	assert(game._active_paint_pack == null and game.car._paint_color == built_in)
	assert(FileAccess.get_sha256(sample) == original_file and FileAccess.get_sha256(record_path) == saved_paint)
	print("PASS paint pack: metadata, shader preview, invalid and duplicate rejection, physical drive, disable and fresh session with the saved paint")
	DirAccess.remove_absolute(bad_path)
	DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	quit(0)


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
