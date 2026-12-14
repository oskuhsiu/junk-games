extends SceneTree

const CircuitDriver = preload("res://tools/circuit_driver.gd")
const MISSIONS := ["patrol_car/parade_escort", "fire_engine/dock_fire", "ambulance/smooth_transfer"]
const MISSION_STAGES := [3, 2, 4]
const SEED_RECORDS := {0: {"quality": 0, "elapsed": 120.0}, 2: {"quality": 2, "elapsed": 15.0}}
const RACE_SECTION := "breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1"
const STAMP_SECTION := "breakwater_bay_v1/rally_pickup_v1/stamp_run_1lap_v1"
const OLD_DUTY_SECTION := "dispatch/breakwater_bay_v1/ambulance/smooth_transfer_v0"
const RACE_SECONDS := 72.25
const STAGE_FRAME_LIMIT := 3000

var game: RacingGame
var record_path := "res://build/dispatch-smoke-%d.cfg" % OS.get_process_id()
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var timeout := Timer.new()
	timeout.one_shot = true
	root.add_child(timeout)
	timeout.timeout.connect(_timed_out)
	timeout.start(300.0)
	var seed := ConfigFile.new()
	seed.set_value(RACE_SECTION, "best_lap_seconds", RACE_SECONDS)
	seed.set_value(STAMP_SECTION, "best_lap_seconds", 83.5)
	seed.set_value(OLD_DUTY_SECTION, "quality", 4)
	seed.set_value(OLD_DUTY_SECTION, "elapsed_seconds", 44.5)
	for mission: int in SEED_RECORDS:
		var section := _section(mission)
		seed.set_value(section, "quality", SEED_RECORDS[mission].quality)
		seed.set_value(section, "elapsed_seconds", SEED_RECORDS[mission].elapsed)
	_expect(DirAccess.make_dir_recursive_absolute("res://build") == OK and seed.save(record_path) == OK, "Could not initialize isolated records")
	if not _open_game():
		_end(1)
		return
	await process_frame
	_expect(game.course_index == 0 and game.vehicle_index == 0 and game.event_index == 0, "Original grid is the default")
	_expect(is_equal_approx(game.best_lap, RACE_SECONDS), "Original time trial record is present")

	game.hud.vehicle_previous_requested.emit()
	_expect(game.vehicle_index == RacingGame.VEHICLE_IDS.size() - 1, "Reverse vehicle selection wraps to the last vehicle")
	for step in range(game.vehicle_index - RacingGame.VEHICLE_IDS.find("ambulance")):
		game.hud.vehicle_previous_requested.emit()
	_expect(game.vehicle_index == 4 and game.event_index == 2, "Selecting the ambulance defaults to Duty")
	game.hud.event_previous_requested.emit()
	game.hud.course_requested.emit()
	_expect(game.course_index == 1 and game.event_index != 2, "Responders can test drive on Red Mesa")
	for attempt in range(3):
		game.hud.event_requested.emit()
		_expect(game.event_index != 2, "Red Mesa must skip Duty")
	game.hud.course_previous_requested.emit()
	_expect(game.course_index == 0, "Reverse course selection returns to Breakwater Bay")
	for step in range(RacingGame.VEHICLE_IDS.size() - game.vehicle_index):
		_tap(game.hud._vehicle, 0.9)
	_expect(game.vehicle_index == 0 and game.duty == null, "Original cars cannot select Duty")
	for attempt in range(3):
		game.hud.event_previous_requested.emit()
		_expect(game.duty == null, "Original cars must skip Duty in reverse event selection")
	_tap(game.hud._vehicle, 0.9)
	_tap(game.hud._vehicle, 0.9)

	var records: Array[Dictionary] = []
	var paints: Array[int] = []
	for mission in range(MISSIONS.size()):
		if not _expect(game.vehicle_index == mission + 2 and game.event_index == 2 and game.duty != null, "Dispatch vehicle defaults to the corresponding Duty"):
			_end(1)
			return
		_tap(game.hud._garage_paint)
		paints.append(game._paint_indices[game.vehicle_index])
		var record := await _run_mission(mission)
		if record.is_empty():
			_end(1)
			return
		if mission == 0:
			_expect(record.quality == SEED_RECORDS[mission].quality and record.elapsed < SEED_RECORDS[mission].elapsed, "Equal parade quality beats the slower record")
		elif mission == 2:
			_expect(record.quality < SEED_RECORDS[mission].quality and record.elapsed > SEED_RECORDS[mission].elapsed, "Smoother transport beats the faster record")
		if mission == 2:
			_tap(game.hud._retry_button)
			var smooth := await _run_mission(mission, false, 300)
			if smooth.is_empty():
				_end(1)
				return
			_expect(smooth.quality < record.quality and smooth.elapsed > record.elapsed and game.hud._result_best.text.begins_with("NEW BEST"), "A slower completed smooth transfer beats the quicker completed rough transfer")
			_tap(game.hud._retry_button)
			record = await _run_mission(mission, false)
			if record.is_empty():
				_end(1)
				return
			_expect(record.quality == smooth.quality and record.elapsed < smooth.elapsed and game.hud._result_best.text.begins_with("NEW BEST"), "With equal completed quality the quicker transfer wins")
			_tap(game.hud._retry_button)
			var slower := await _run_mission(mission, false, 300)
			if slower.is_empty():
				_end(1)
				return
			_expect(slower.quality == record.quality and slower.elapsed > record.elapsed and game.hud._result_best.text.begins_with("BEST") and game.hud._result_best.text.ends_with(game.hud.format_time(record.elapsed)), "A slower equal-quality retry shows the preserved best")
		records.append(record)
		_tap(game.hud._retry_button)
		_expect(game.running and not game.finished and game.duty.stage == 0 and is_zero_approx(game.duty.quality) and is_zero_approx(game.lap_time), "Retry must reset elapsed time, work and quality")
		if mission == 1:
			_expect(game.duty._world._flames[0].visible and game.duty._world._flames[1].visible and not game.audio._pump.playing, "Retry restores both fires and stops the pump")
		elif mission == 2:
			_expect(game.duty._world._patient.visible and not game.duty._world._handoff.visible and not game.duty._medical_loaded, "Retry returns the patient to the pickup point and clears the clinic")
		var completed_save := FileAccess.get_file_as_bytes(record_path)
		match mission:
			0: await _verify_escort_wait(2)
			1: await _verify_bad_pump_aim()
			2: await _verify_medical_errors()
		_expect(FileAccess.get_file_as_bytes(record_path) == completed_save, "An invalid attempt after a completed duty preserves all records")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		_expect(not game.running and not game.finished and not game.siren_on and game.duty.stage == 0, "Returning to the garage must clear the attempt and stop the siren")
		game.hud.event_previous_requested.emit()
		_expect(game.event_index == 1 and game.duty == null and game.gates != null, "Dispatch vehicle can enter Stamp Run without a duty")
		game.hud.event_previous_requested.emit()
		_expect(game.event_index == 0 and game.duty == null and game.gates == null, "Dispatch vehicle can enter Time Trial without a duty")
		_tap(game.hud._drive_button)
		var view := game.camera_mode
		game.hud.view_requested.emit()
		_expect(game.running and game.camera_mode != view, "Garage test drive starts and switches view")
		_tap(game.hud._siren_button)
		_expect(game.audio._siren.playing and game.audio._siren.stream == RaceAudio.SIRENS[RacingGame.VEHICLE_IDS[game.vehicle_index]], "Test drive uses this responder's siren")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		_expect(not game.audio._siren.playing and not game.audio._pump.playing, "Garage silences the previous vehicle")
		_tap(game.hud._vehicle, 0.9)
		await process_frame

	game.queue_free()
	await process_frame
	if not _open_game():
		_end(1)
		return
	await process_frame
	var saved := ConfigFile.new()
	_expect(saved.load(record_path) == OK, "Records reload")
	_expect(is_equal_approx(saved.get_value(RACE_SECTION, "best_lap_seconds", 0.0), RACE_SECONDS), "Duty must preserve original race records")
	_expect(saved.get_value(OLD_DUTY_SECTION, "quality") == 4 and saved.get_value(OLD_DUTY_SECTION, "elapsed_seconds") == 44.5, "Earlier duty rules keep their own record")
	game.hud.event_requested.emit()
	_expect(is_equal_approx(game.best_lap, 83.5), "Garage reloads the earlier Stamp Run result")
	var duty_sections := 0
	for section in saved.get_sections():
		if section.begins_with("dispatch/") and section != OLD_DUTY_SECTION:
			duty_sections += 1
	_expect(duty_sections == MISSIONS.size(), "Each duty has one isolated record section")
	_tap(game.hud._vehicle, 0.9)
	for mission in range(MISSIONS.size()):
		_tap(game.hud._vehicle, 0.9)
		var section := _section(mission)
		var id: String = RacingGame.VEHICLE_IDS[game.vehicle_index]
		_expect(saved.get_value("paint", id) == paints[mission] and game.car._emergency_bodywork.accent.albedo_color == RacingGame.PAINTS[paints[mission]], "Reload restores the selected responder's paint by vehicle ID")
		_expect(saved.get_value(section, "quality", -1) == records[mission].quality, "Saved quality must match " + section)
		_expect(is_equal_approx(saved.get_value(section, "elapsed_seconds", 0.0), records[mission].elapsed), "Saved elapsed time must match " + section)
		_expect(game.hud._menu_best.text.begins_with("BEST") and game.hud._menu_best.text.ends_with(game.hud.format_time(records[mission].elapsed)), "Reloaded Duty record appears on the grid")
	if not failed:
		print("PASS dispatch: selector restrictions, physical completion for each duty, siren and mission controls, retry and isolated records")
	_end(1 if failed else 0)


func _open_game() -> bool:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	if not _expect(game != null, "Could not instantiate the racing game"):
		return false
	game.record_path = record_path
	root.add_child(game)
	return true


func _section(mission: int) -> String:
	return "dispatch/breakwater_bay_v1/%s_v1" % MISSIONS[mission]


func _run_mission(mission: int, rough_brake := true, wait_frames := 0) -> Dictionary:
	if not game.running:
		_tap(game.hud._drive_button)
		await _verify_siren()
	for frame in range(wait_frames):
		await physics_frame
	_expect(game.running and not game.finished and game.duty.stage == 0, "Starting Duty runs the first objective")
	if game.hud._work_button.is_visible_in_tree():
		_tap(game.hud._work_button)
	_expect(game.duty.stage == 0 and not game.duty.pump_on, "Work at the starting grid does not advance Duty")
	if mission == 0:
		await _verify_escort_wait()
		await _verify_reverse()
	elif mission == 1:
		await _verify_bad_pump_aim()
	for stage in range(MISSION_STAGES[mission]):
		var needs_stop := mission == 1 or (mission == 2 and (stage == 0 or stage == 3))
		var reached := await _drive_stage(stage, needs_stop, rough_brake)
		if not reached:
			return {}
		if needs_stop:
			if mission == 2:
				_expect(not game.audio._siren.playing and not game.siren_on, "The ambulance silences its siren at the pickup and clinic")
			_tap(game.hud._work_button)
			if mission == 2 and stage == 0:
				_expect(game.duty._medical_loaded and game.audio._siren.playing, "Loading the patient restarts the ambulance siren")
			if mission == 1:
				await physics_frame
				_expect(game.duty.pump_on and game.duty.locked and not game.siren_on, "Pump locks a parked fire engine and silences the siren")
				_expect(game.audio._pump.playing and not game.audio._siren.playing, "Pump playback replaces the siren")
				if stage == 0:
					game.hud.pause_requested.emit()
					await physics_frame
					_expect(game.duty.pump_on and not game.audio._pump.playing, "Pausing retains pump state and stops its playback")
					game.hud.start_requested.emit()
					await physics_frame
					_expect(game.duty.locked and game.audio._pump.playing, "Resuming restores pump playback and the truck stays locked")
				var parked_at := game.car.global_position
				Input.action_press("reverse")
				await physics_frame
				await physics_frame
				Input.action_release("reverse")
				_expect(not game.car.reverse_gear, "Reverse input is ignored while pumping")
				Input.action_press("accelerate")
				for frame in range(15):
					await physics_frame
				Input.action_release("accelerate")
				_expect(game.car.global_position.distance_to(parked_at) < 0.25, "The accelerator cannot move the truck while pumping")
				for frame in range(300):
					if game.duty.stage > stage:
						break
					await physics_frame
			_expect(game.duty.stage > stage, "Work advances %s stage %d (%s)" % [MISSIONS[mission], stage, game.duty.detail])
		if game.duty.stage <= stage:
			return {}
	await physics_frame
	_expect(game.duty.completed and game.finished and not game.running, "Completing Duty opens the result")
	_expect(game.hud._overlay_kind == "result" and game.hud._result_title.text == "DUTY LOG", "Duty log displays on the result overlay")
	_expect(not game.siren_on and not game.duty.pump_on, "The result clears siren and pump")
	_expect(game.completed_laps == 0 and game.splits.is_empty() and game.stamps == 0, "Duty does not complete or score a race lap")
	_expect(game.hud._result_splits[0].text == game.duty.work_label and game.hud._result_splits[1].text == game.duty.quality_label and game.hud._result_time.text == game.hud.format_time(game.lap_time), "Duty log shows the work, quality and time of this attempt")
	var elapsed := game.lap_time
	await physics_frame
	_expect(elapsed > 0.0 and is_equal_approx(game.lap_time, elapsed), "Result freezes the duty timer")
	var quality := roundi(game.duty.quality if mission == 2 else game.duty.quality * 10.0)
	print("Completed %s in %.2f s with quality metric %d" % [MISSIONS[mission], elapsed, quality])
	return {"elapsed": elapsed, "quality": quality}


func _verify_siren() -> void:
	await physics_frame
	var view := game.camera_mode
	game.hud.view_requested.emit()
	_expect(game.camera_mode != view, "Duty supports switching camera")
	var id: String = RacingGame.VEHICLE_IDS[game.vehicle_index]
	_expect(game.siren_on and game.hud._siren_button.text.begins_with("SIREN ON") and game.audio._siren.stream == RaceAudio.SIRENS[id], "Duty starts with the selected vehicle's siren and indicator")
	var gas := game.hud._accelerator.get_global_transform_with_canvas() * Vector2(54, 48)
	var brake := game.hud._brake.get_global_transform_with_canvas() * Vector2(54, 48)
	var siren := game.hud._siren_button.get_global_rect().get_center()
	_touch(0, gas, true)
	_touch(1, brake, true)
	_touch(2, siren, true)
	_touch(2, siren, false)
	await physics_frame
	_expect(not game.siren_on and not game.audio._siren.playing and game.hud._siren_button.text.begins_with("SIREN OFF"), "Siren tap stops playback while both pedals are held")
	_expect(Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"), "Siren release preserves both pedal contacts")
	_touch(1, brake, false)
	_expect(Input.is_action_pressed("accelerate") and not Input.is_action_pressed("brake"), "Pedals release independently")
	_touch(2, siren, true)
	_touch(2, siren, false)
	_touch(0, gas, false)
	await physics_frame
	_expect(game.siren_on and game.audio._siren.playing and not Input.is_action_pressed("accelerate"), "Second tap restores playback and the accelerator releases")
	game.hud.pause_requested.emit()
	var volume: float = game.siren_volume
	game.hud.siren_volume_requested.emit()
	_expect(not is_equal_approx(game.siren_volume, volume), "Siren volume setting changes")
	if is_zero_approx(game.siren_volume):
		game.hud.siren_volume_requested.emit()
	var bus := AudioServer.get_bus_index("Siren")
	game.hud.siren_mute_requested.emit()
	_expect(game.siren_muted and AudioServer.is_bus_mute(bus), "Siren mute setting applies to its audio bus")
	game.hud.siren_mute_requested.emit()
	_expect(not game.siren_muted and not AudioServer.is_bus_mute(bus), "Siren audio bus can be unmuted")
	var elapsed := game.lap_time
	for frame in range(5):
		await physics_frame
	_expect(not game.running and is_equal_approx(game.lap_time, elapsed), "Paused Duty freezes the timer")
	_expect(not game.audio._siren.playing, "Paused Duty stops the siren")
	game.hud.start_requested.emit()
	await physics_frame
	_expect(game.running and game.siren_on, "Resuming restores the Duty and enabled siren")


func _tap(button: Button, x := 0.5) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * Vector2(x, 0.5))
	_touch(2, point, true)
	_touch(2, point, false)


func _touch(finger: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func _verify_escort_wait(junction := 0) -> void:
	var station := game.track.sample_transform(DispatchDuty.PARADE_OFFSETS[junction])
	station.origin.y += 0.75
	game.car.reset_to(station)
	for frame in range(20):
		await physics_frame
	_expect(game.duty.stage == 0 and game.duty.quality > 0.0 and game.duty.detail.contains("Wait for the float"), "Reaching a junction before the convoy shows a warning and cannot clear it")
	game.hud.restart_requested.emit()


func _verify_reverse() -> void:
	await physics_frame
	var spawn := game.car.global_position
	var forward := -game.car.global_basis.z
	Input.action_press("reverse")
	for frame in range(180):
		await physics_frame
		if game.car.speed_kph > 6.0 and (game.car.global_position - spawn).dot(forward) < -0.75:
			break
	_expect(game.car.reverse_gear and game.car.speed_kph > 6.0 and (game.car.global_position - spawn).dot(forward) < -0.75, "The reverse pedal drives backward")
	Input.action_release("reverse")
	Input.action_press("accelerate")
	await physics_frame
	await physics_frame
	_expect(game.car.reverse_gear and game.car.linear_velocity.dot(forward) < 0.0, "The forward pedal cannot reverse the driving direction while moving")
	Input.action_release("accelerate")
	Input.action_press("brake")
	for frame in range(45):
		await physics_frame
	Input.action_release("brake")
	_expect(game.car.speed_kph < 1.0, "The brake stops reverse motion")
	var stopped := game.car.global_position
	Input.action_press("accelerate")
	for frame in range(35):
		await physics_frame
	Input.action_release("accelerate")
	_expect(not game.car.reverse_gear and (game.car.global_position - stopped).dot(forward) > 0.3, "The forward pedal drives forward after braking")
	Input.action_press("brake")
	for frame in range(45):
		await physics_frame
	Input.action_release("brake")
	Input.action_press("reverse")
	await physics_frame
	await physics_frame
	Input.action_release("reverse")
	_expect(game.car.reverse_gear, "The reverse pedal selects backward drive before Retry")
	game.hud.restart_requested.emit()
	_expect(not game.car.reverse_gear, "Retry restores forward drive")


func _verify_bad_pump_aim() -> void:
	var previous := FileAccess.get_file_as_bytes(record_path)
	var bay := game.track.sample_transform(game.track.progress_at(game.duty.target_position))
	bay.origin.y += 0.75
	bay.basis = bay.basis.rotated(Vector3.UP, PI)
	game.car.reset_to(bay)
	await physics_frame
	var gas := game.hud._accelerator.get_global_transform_with_canvas() * Vector2(54, 48)
	var brake := game.hud._brake.get_global_transform_with_canvas() * Vector2(54, 48)
	_touch(0, gas, true)
	_touch(1, brake, true)
	_tap(game.hud._work_button)
	_expect(game.duty.pump_on and Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"), "Short work tap operates the pump between frames while both pedals stay down")
	_touch(0, gas, false)
	_expect(not Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"), "Releasing the accelerator preserves the brake")
	_touch(1, brake, false)
	_expect(not Input.is_action_pressed("brake") and game.hud._touch_contacts.is_empty(), "Releasing all three contacts clears their input")
	for frame in range(25):
		await physics_frame
	_expect(game.duty.pump_on and game.duty.stage == 0 and game.duty.quality > 0.0, "Off-target spray adds waste without advancing the duty")
	_expect(game.duty._fire_remaining == 1.0 and game.duty._world._flames[0].visible, "Incorrect aim leaves the fire intact")
	_tap(game.hud._work_button)
	_expect(not game.duty.locked and not game.car.freeze, "Stowing the pump releases the truck")
	Input.action_press("accelerate")
	var parked_at := game.car.global_position
	for frame in range(100):
		await physics_frame
	Input.action_release("accelerate")
	_expect(parked_at.distance_to(game.car.global_position) > 1.0, "Truck drives away after manually stowing the pump")
	_expect(FileAccess.get_file_as_bytes(record_path) == previous, "Invalid fire operation leaves records unchanged")
	game.hud.restart_requested.emit()
	await physics_frame
	_expect(not game.duty.pump_on and not game.audio._pump.playing and is_zero_approx(game.duty.quality), "Retry clears the active pump and its accumulated waste")


func _verify_medical_errors() -> void:
	var clinic := game.track.sample_transform(DispatchDuty.MEDIC_OFFSETS.back())
	clinic.origin.y += 0.75
	game.car.reset_to(clinic)
	await physics_frame
	_tap(game.hud._work_button)
	_expect(game.duty.stage == 0 and not game.finished, "Early arrival at the clinic cannot deliver an absent patient")
	var pickup := game.track.sample_transform(DispatchDuty.MEDIC_OFFSETS.front())
	pickup.origin.y += 0.75
	pickup.basis = pickup.basis.rotated(Vector3.UP, PI / 2.0)
	game.car.reset_to(pickup)
	await physics_frame
	_tap(game.hud._work_button)
	_expect(game.duty._medical_loaded and game.duty.stage == 1, "A stopped patient pickup enables transport")
	Input.action_press("accelerate")
	for frame in range(180):
		await physics_frame
		if game.duty.quality > 0.0:
			break
	Input.action_release("accelerate")
	for frame in range(15):
		await physics_frame
	_expect(game.duty.quality == 1.0, "One collision with the circuit barrier counts as one rough event")
	game.hud.restart_requested.emit()
	_expect(not game.duty._medical_loaded and game.duty._world._patient.visible and game.audio._siren.playing, "Retry after a loaded collision restores patient and siren")


func _drive_stage(stage: int, needs_stop: bool, rough_brake: bool) -> bool:
	var verified_brake := false
	for frame in range(STAGE_FRAME_LIMIT):
		if game.duty.stage > stage:
			CircuitDriver.release()
			if rough_brake and game.vehicle_index == 4 and stage == 1:
				_expect(verified_brake, "Ambulance reached enough speed to verify a rough brake")
			return true
		var remaining: Vector3 = (game.duty.target_position - game.car.global_position).slide(Vector3.UP)
		if needs_stop and remaining.length() < 1.8 and game.car.speed_kph < 1.0:
			CircuitDriver.release()
			return true
		_drive_toward_station(remaining, needs_stop)
		if rough_brake and game.vehicle_index == 4 and stage == 1 and not verified_brake and game.car.speed_kph > 33.0:
			var previous_quality: float = game.duty.quality
			Input.action_release("accelerate")
			Input.action_press("brake")
			for brake_frame in range(5):
				await physics_frame
			_expect(game.duty.quality == previous_quality + 1.0, "A held brake counts as one rough event with a patient")
			verified_brake = true
		await physics_frame
	CircuitDriver.release()
	_expect(false, "Could not reach %s stage %d: %s, car=%s, target=%s, speed=%.2f" % [MISSIONS[game.vehicle_index - 2], stage, game.duty.detail, game.car.global_position, game.duty.target_position, game.car.speed_kph])
	return false


func _drive_toward_station(remaining: Vector3, needs_stop: bool) -> void:
	var speed := game.car.speed_kph / 3.6
	var distance := remaining.length()
	var progress := game.track.progress_at(game.car.global_position)
	var lookahead := clampf(5.0 + speed * 0.5, 5.0, 10.0)
	var aim := (game.track.sample_transform(progress + lookahead).origin - game.car.global_position).slide(Vector3.UP)
	if distance < 15.0:
		aim = aim.lerp(remaining, 1.0 - smoothstep(5.0, 15.0, distance))
	var lateral := aim.dot(game.car.global_basis.x)
	var steering := clampf(2.0 * lateral / maxf(aim.length_squared(), 1.0) * maxf(speed, 4.0) / 0.8, -1.0, 1.0)
	var target_speed := 11.0
	if needs_stop or game.vehicle_index == 2:
		target_speed = clampf((distance - (1.1 if needs_stop else 5.5)) * 0.48, 0.0, 11.0)
	var throttle := clampf((target_speed - speed) * 0.72, 0.0, 1.0)
	var brake := clampf((speed - target_speed) * 0.45, 0.0, 0.65)
	Input.action_press("accelerate", throttle)
	Input.action_press("brake", brake)
	Input.action_press("steer_right", maxf(steering, 0.0))
	Input.action_press("steer_left", maxf(-steering, 0.0))


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		failed = true
	return condition


func _timed_out() -> void:
	push_error("Dispatch smoke test timed out")
	_end(1)


func _end(code: int) -> void:
	DirAccess.remove_absolute(record_path)
	if is_instance_valid(game):
		CircuitDriver.release()
		game.queue_free()
		await process_frame
		OS.delay_msec(120)
		await process_frame
	quit(code)
