extends SceneTree

const Works = preload("res://scripts/works_duty.gd")
const Driver = preload("res://tools/circuit_driver.gd")
const GAME = preload("res://scenes/main.tscn")
const IDS := ["excavator", "forklift", "farm_tractor", "broadcast_truck", "parade_tank"]

var game: RacingGame
var job: Works
var failed := false
var bus := AudioEffectCapture.new()
var selected_ids := OS.get_cmdline_user_args()
var save_path := OS.get_temp_dir().path_join("works-duty-%d.cfg" % OS.get_process_id())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.add_bus()
	var bus_index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus_index, "Work smoke capture")
	bus.buffer_length = 24.0
	AudioServer.add_bus_effect(bus_index, bus)
	var prior := ConfigFile.new()
	prior.set_value("dispatch/breakwater_bay_v1/box_truck/dock_manifest_v1", "quality", 3)
	prior.set_value("dispatch/breakwater_bay_v1/box_truck/dock_manifest_v1", "elapsed_seconds", 76.2)
	prior.save(save_path)
	game = GAME.instantiate()
	game.record_path = save_path
	root.add_child(game)
	await process_frame
	for id: String in (IDS if selected_ids.is_empty() else selected_ids):
		await _select(id)
		if not _check(game.duty is Works, "Garage must offer " + id):
			break
		game.hud.paint_requested.emit()
		game.hud.free_drive_requested.emit()
		var initial_view := game.camera_mode
		game.hud.view_requested.emit()
		_check(game.free_drive and game.running and game.camera_mode != initial_view, id + " free drive and cockpit switch")
		Input.action_press("accelerate", 0.85)
		Input.action_press("steer_right", 0.3)
		await _frames(55)
		var speed := game.car.speed_kph
		_check(speed > 2.0, id + " moves with both tracks or wheels on the road")
		Driver.release()
		Input.action_press("brake")
		await _frames(48)
		_check(game.car.speed_kph < speed, id + " brake slows the vehicle")
		print("ROAD %s %.1f km/h -> %.1f km/h, %d hull shapes" % [id, speed, game.car.speed_kph, game.car.find_children("*","CollisionShape3D",false,false).size()])
		Driver.release()
		game.hud.pause_requested.emit()
		game.hud.events_requested.emit()
		game.hud.start_requested.emit()
		job = game.duty as Works
		if not _check(job != null and game.running, "Dispatch from " + id):
			break
		bus.clear_buffer()
		job._tool_player.bus = "Work smoke capture"
		match id:
			"excavator":
				await _excavate()
			"forklift":
				await _stack()
			"farm_tractor":
				await _sow()
			"broadcast_truck":
				await _transmit()
			"parade_tank":
				await _exhibit()
		if not _check(game.finished and job.completed, id + " completed from dispatch"):
			break
		var samples := bus.get_buffer(bus.get_frames_available())
		var peak := 0.0
		for sample in samples:
			peak = maxf(peak,absf(sample.x))
		_check(peak > 0.001, id + " work audio reaches the mixer")
		print("MIXED %s %.3f peak" % [id,peak])
		var section := game._record_section()
		var expected := roundi(job.quality * job.quality_scale())
		_check(game.hud._result_splits[0].text == job.work_label and game.hud._result_splits[1].text == job.quality_label and not game.hud._result_time.text.is_empty(), id + " result amount, quality and time")
		print("PASS %s | %s | %s | %s | tool cues %s" % [id,job.work_label,job.quality_label,game.hud._result_time.text,job._tool_samples.keys()])
		var saved := ConfigFile.new()
		_check(saved.load(save_path) == OK and saved.get_value(section, "quality", -1) == expected, id + " saved quality")
		game.hud.restart_requested.emit()
		job = game.duty as Works
		_check(job.stage == 0 and job.work_done == 0 and job.quality == 0 and not job.park_lock and not job._tool_player.playing, id + " retry resets progress and tool audio")
		match id:
			"excavator":
				_check(job._pieces[0].visible and not job._bins[0].visible and not job._load.visible, "Ditch and hopper reset")
			"forklift":
				_check(job._load == null and job._pieces[0].get_parent() == job.bays[0], "Both pallets return to the depot")
			"farm_tractor":
				_check(job._seeds.is_empty() and job._outside_seeds.is_empty() and not job._drill_down, "Furrows, spills and raised seeder reset")
			"broadcast_truck":
				_check(job._link_seconds == 0 and not job.park_lock, "Fresh relay has no recording and the dish is stowed")
			"parade_tank":
				_check(job._fallen.is_empty() and not job._pieces[0].visible and job._display_cones[0].global_basis.y.y > 0.99, "Cones stand and photos are cleared")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		_check(game._record.get_value(section, "quality", -1) == expected, id + " cancelling retry leaves record intact")
		if id == "excavator":
			await _relay()
	game.queue_free()
	await process_frame
	if not failed:
		game = GAME.instantiate()
		game.record_path = save_path
		root.add_child(game)
		for id: String in (IDS if selected_ids.is_empty() else selected_ids):
			await _select(id)
			var quality: float = float(game._record.get_value(game._record_section(), "quality")) / game.duty.quality_scale()
			_check(game.hud._menu_best.text.contains(game.duty.describe_quality(quality)) and game._record.has_section_key("paint", id), id + " garage restores personal paint and best quality after restart")
		if selected_ids.is_empty() or selected_ids.has("excavator"):
			await _select("box_truck")
			_check(game.hud._menu_best.text.contains("3 cargo faults"), "Legacy box truck record restored")
			await _select("excavator")
			game.hud.event_requested.emit()
			var legs: Array = game._record.get_value(game._record_section(), "leg_seconds", [])
			_check(legs.size() == 2 and game.hud._menu_best.text.contains("operation errors"), "Relay and both independent duties restored on restart")
		game.queue_free()
		await process_frame
	OS.delay_msec(150)
	await process_frame
	DirAccess.remove_absolute(save_path)
	quit(1 if failed else 0)


func _select(id: String) -> void:
	var index := RacingGame.VEHICLE_IDS.find(id)
	for i in absi(index - game.vehicle_index):
		if index > game.vehicle_index:
			game.hud.vehicle_requested.emit()
		else:
			game.hud.vehicle_previous_requested.emit()
		await process_frame


func _excavate() -> void:
	game.hud.work_requested.emit()
	_check(not job.park_lock and job.quality == 0 and job.work_done == 0, "An empty bucket cannot claim soil")
	for i in 2:
		await _drive_to(job.bays[i].global_position, 0.7)
		game.hud.work_requested.emit()
		if not _check(job.park_lock and job._load.visible, "Stopped against drain %d, bucket carries the mound; local %s" % [i,job.bays[i].to_local(game.car.global_position)]):
			return
		if i == 0:
			game.hud.work_requested.emit()
			_check(job.work_done == 0 and job.quality == 1 and job._pieces[0].visible, "Tipping before the swing leaves a spill to dig again")
			game.hud.work_requested.emit()
			await _frames(35)
			game.hud.pause_requested.emit()
			var before := job._phase_time
			await _frames(15)
			_check(job._phase_time == before and job._tool_player.stream_paused, "Pause stops arm rotation and sound")
			game.hud.start_requested.emit()
		for f in 240:
			if job._over_bin(game.car):
				break
			await physics_frame
		var tip := job.bays[i].to_local(game.car.work_tip_world())
		if not _check(job._over_bin(game.car), "Bucket reaches hopper at drain %d, tip %s" % [i,tip]):
			return
		game.hud.work_requested.emit()
		_check(job.work_done == i + 1 and job._bins[i].visible, "Hopper stores dumped soil")
	_check(job._tool_samples.size() >= 3, "Dig, swing and spill voices")


func _relay() -> void:
	game.hud.event_requested.emit()
	game.hud.start_requested.emit()
	job = game.duty as Works
	var excavator := game.car
	var truck := job.find_children("*", "RigidBody3D", false, false)[0] as ArcadeCar
	var parked := truck.global_transform
	game.hud.work_requested.emit()
	_check(job.relay and job.quality == 1 and game.car == excavator, "Empty scoop rejected in relay")
	await _drive_to(job.bays[0].global_position, 0.7)
	game.hud.work_requested.emit()
	game.hud.work_requested.emit()
	_check(job.quality == 2 and job._pieces[0].visible and game.car == excavator, "Early tip leaves blockage and driver in place")
	game.hud.work_requested.emit()
	for f in 240:
		if job._over_bin(excavator):
			break
		await physics_frame
	game.hud.work_requested.emit()
	_check(job._bins[0].visible and game.car == excavator and not game.finished, "First delivery waits for stowing")
	game.hud.work_requested.emit()
	game.hud.work_requested.emit()
	_check(game.car == excavator and job.quality == 3, "Unstowed handover rejected")
	await _frames(45)
	Input.action_press("accelerate")
	await _frames(15)
	game.hud.work_requested.emit()
	_check(game.car == excavator and job.quality == 4, "Moving handover rejected")
	Driver.release()
	Input.action_press("brake")
	await _frames(45)
	_check(truck.global_transform.is_equal_approx(parked), "Waiting truck stays stationary")
	Input.action_press("accelerate_fast")
	game.hud.work_requested.emit()
	_check(game.car == truck and not Input.is_action_pressed("accelerate_fast") and not Input.is_action_pressed("brake"), "Handover clears held pedals and selects waiting truck")
	var released := excavator.global_transform
	game.hud.work_requested.emit()
	game.hud.work_requested.emit()
	_check(job.quality == 5 and not game.finished and job.relay_step == Works.RelayStep.DELIVER, "Loaded truck cannot unload outside delivery bay")
	await _drive_to(job.bays[2].global_position, 0.5)
	game.hud.work_requested.emit()
	_check(game.finished and job.completed and game.splits.size() == 2 and is_equal_approx(game.splits[0] + game.splits[1], game.lap_time), "Truck delivery ends the one session with both legs")
	_check(excavator.global_transform.is_equal_approx(released), "Parked excavator stayed put while truck drove")
	_check(game.hud._result_splits[0].text.begins_with("Excavator") and game.hud._result_splits[1].text.begins_with("Box Truck") and game.hud._result_splits[2].text == "5 operation errors", "Both times and all errors on results")
	print("RELAY ", game.splits, " total ", game.lap_time, " quality ", job.quality)
	game.hud.restart_requested.emit()
	job = game.duty as Works
	var fresh_truck := job.find_children("*", "RigidBody3D", false, false)[0] as ArcadeCar
	_check(game.car.vehicle_index == RacingGame.VEHICLE_IDS.find("excavator") and fresh_truck.global_transform.is_equal_approx(parked) and fresh_truck.freeze and job.stage == 0 and job.quality == 0 and job._pieces[0].visible and not job._load.visible and not job._bins[0].visible, "Retry restores both vehicles, hopper and blockage")
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	_check(game.hud._overlay_kind == "start" and job != game.duty, "Garage accessible after retry")


func _stack() -> void:
	for i in 2:
		await _drive_to(job.bays[i * 2].global_position, 0.45)
		game.hud.work_requested.emit()
		if not _check(job._load == job._pieces[i], "Forks pick up pallet %d at %s" % [i,job.bays[i * 2].to_local(game.car.global_position)]):
			return
		await _drive_to(job.bays[i * 2 + 1].global_position, 0.45)
		game.hud.work_requested.emit()
		if not _check(job._lifting, "Lift operates while aligned with rack"):
			return
		if i == 0:
			await _frames(100)
			game.hud.work_requested.emit()
			_check(job.quality == 1 and job._bad_rack == 0 and job.work_done == 0, "A high placement for pallet A is recoverable and records one wrong drop")
			game.hud.work_requested.emit()
			game.hud.work_requested.emit()
		for frame in 250:
			if absf(job._fork_height - [0.24,0.87][i]) < 0.045:
				break
			await physics_frame
		game.hud.work_requested.emit()
		_check(job._placed and job.work_done == i, "Forks still inside pallet do not earn a delivery")
		Input.action_press("reverse", 0.75)
		for frame in 240:
			if job.work_done > i:
				break
			await physics_frame
		Input.action_release("reverse")
		_check(job.work_done == i + 1, "Backing out of the rack counts the pallet")
		if i == 0:
			Input.action_press("brake")
			await _frames(55)
			Driver.release()


func _sow() -> void:
	var plot := job.bays[0]
	for row in 3:
		var x := (row - 1) * 4.0
		var reverse_row := row == 1
		if row > 0:
			await _stop()
		var start_z := -19.0 if reverse_row else 5.0
		await _drive_to(plot.to_global(Vector3(x, 0, start_z)), 0.55, reverse_row)
		game.hud.work_requested.emit()
		var target := plot.to_global(Vector3(x, 0, 6.0 if reverse_row else -19.0))
		await _drive_to(target, 0.55, reverse_row)
		if not _check(job.work_done == (row + 1) * 6, "Rear drill traverses all six cells on furrow %d (sown %s)" % [row + 1,job._seeds.keys()]):
			return
		game.hud.work_requested.emit()
		_check(not job._drill_down and not job._tool_player.playing, "Lifting the drill stops the metering beat")
		if row == 0:
			var before := job.work_done
			await _stop()
			game.hud.work_requested.emit()
			await _drive_to(plot.to_global(Vector3(x,0,-10)), 0.55, true)
			game.hud.work_requested.emit()
			await _stop()
			await _drive_to(plot.to_global(Vector3(0,0,-35)), 0.55)
			_check(job.work_done == before and job.quality >= 1 and not job._outside_seeds.is_empty(), "Resowing the row gives no credit and unsown headland marks persist")
		elif row == 1:
			await _drive_to(plot.to_global(Vector3(4.0,0,20)), 0.55, true)


func _stop() -> void:
	Input.action_press("brake")
	await _frames(15)
	Driver.release()


func _transmit() -> void:
	var relay := job.bays[0]
	var wrong := relay.global_transform.rotated_local(Vector3.UP, 1.1)
	wrong.origin.y = 0.76
	game.car.reset_to(wrong)
	await _frames(5)
	game.hud.work_requested.emit()
	await _frames(66)
	_check(job.quality >= 1.0 and job._link_seconds == 0, "Weak deployed signal records outage and cannot transmit")
	game.hud.work_requested.emit()
	game.hud.restart_requested.emit()
	job = game.duty as Works
	job._tool_player.bus = "Work smoke capture"
	for i in 2:
		var bay := job.bays[i]
		await _drive_to(bay.to_global(Vector3(0,0,10)), 0.6)
		await _drive_to(bay.global_position, 0.65)
		game.hud.work_requested.emit()
		await _frames(33)
		if i == 0:
			game.hud.work_requested.emit()
			_check(job._link_seconds == 0 and job.stage == 0, "Stowing before a full recording discards the segment")
			game.hud.work_requested.emit()
		await _frames(200)
		game.hud.work_requested.emit()
		_check(job.work_done == i + 1 and not job.park_lock, "Stable segment stows and counts; %s signal %s" % [job.detail,game.car.global_basis.z.dot(bay.global_basis.z)])
	_check(job._tool_samples.has("link_tone_6"), "Clear signal plays the high tone")


func _exhibit() -> void:
	var first := job.bays[0]
	var cone := job._display_cones[0]
	var original := cone.global_position
	await _drive_to(cone.global_position - first.global_basis.z * 4.0, 0.6)
	await _frames(35)
	_check(job.quality >= 1.0, "Exhibition cone physically topples on contact (moved %s, vertical %.2f)" % [cone.global_position - original, cone.global_basis.y.y])
	game.hud.restart_requested.emit()
	job = game.duty as Works
	for index in 2:
		await _drive_to(job.bays[index].to_global(Vector3(0, 0, -1.5)), 0.45)
	var photo := job.bays[2]
	var bad := photo.global_transform.rotated_local(Vector3.UP, PI)
	bad.origin.y = 0.76
	game.car.reset_to(bad)
	await _frames(70)
	_check(job.stage == 2 and job.work_done == 0, "Backward parking cannot earn a photo")
	var across := photo.global_transform.translated_local(Vector3(1.9, 0.76, 0.0))
	game.car.reset_to(across)
	await _frames(65)
	_check(job.stage == 2 and job.work_done == 0, "Part of a track across the outline invalidates the pose")
	game.hud.restart_requested.emit()
	job = game.duty as Works
	job._tool_player.bus = "Work smoke capture"
	for i in 5:
		var bay := job.bays[i]
		if i in Works.PHOTO_STAGE:
			await _drive_to(bay.to_global(Vector3(0, 0, 7.5)), 0.6)
			await _drive_to(bay.global_position, 0.5)
			await _frames(65)
			_check(job.work_done == Works.PHOTO_STAGE.find(i) + 1, "Correctly oriented whole vehicle earns photograph")
		else:
			await _drive_to(bay.to_global(Vector3(0, 0, -1.5)), 0.45)
		if not _check(job.stage > i, "Gate/photo %d registers in order" % i):
			return


func _drive_to(target: Vector3, tolerance: float, reverse := false) -> void:
	var pedal := "reverse" if reverse else "accelerate"
	for frame in 1300:
		var diff := (target - game.car.global_position).slide(Vector3.UP)
		var distance := diff.length()
		var speed := game.car.speed_kph / 3.6
		if (distance < tolerance and speed < 0.32) or game.finished:
			Input.action_release(pedal)
			Driver.release()
			return
		var steering := clampf(2.5 * diff.dot(game.car.global_basis.x) / maxf(distance, 1.0), -1.0, 1.0)
		var pace := clampf((distance - tolerance * 0.46) * 0.7, 0.0, 6.0)
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("steer_left", maxf(-steering, 0.0))
		Input.action_press(pedal, clampf((pace - speed) * 0.8, 0, 1))
		Input.action_press("brake", clampf((speed - pace) * 0.74, 0, 0.83))
		await physics_frame
	Input.action_release(pedal)
	Driver.release()
	_check(false, "Could not park near %s; vehicle %s speed %.1f" % [target,game.car.global_position,game.car.speed_kph])


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		failed = true
	return ok
