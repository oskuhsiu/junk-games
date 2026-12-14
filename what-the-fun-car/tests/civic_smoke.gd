extends SceneTree

const Civic = preload("res://scripts/civic_duty.gd")
const Driver = preload("res://tools/circuit_driver.gd")
const WORK_SOUNDS := {
	"street_sweeper": ["curb_brush"],
	"snowplow": ["blade_lower", "blade_scrape", "blade_lift"],
	"bucket_truck": ["basket_motor", "lamp_chime"],
	"road_roller": ["asphalt_drum"],
	"mobile_crane": ["crane_hydraulics", "hook_latch", "crate_landing"],
	"concrete_mixer": ["mixer_drum", "concrete_flow"]
}

var game: RacingGame
var duty: Civic
var failed := false
var record_path := "res://build/civic-%d.cfg" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		failed = true
		push_error(message)
	return condition


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = Civic.CALLS.keys()
	var records := {}
	var paints := {}
	_open_game()
	for id: String in ids:
		await _select(id)
		if not _expect(duty != null, "Missing garage duty for " + id):
			break
		game.hud.paint_requested.emit()
		paints[id] = game.car._paint_color
		if id == "bucket_truck":
			_expect(game.camera.environment != null, "Lamp job previews its evening environment")
		game.hud.free_drive_requested.emit()
		_expect(game.camera.environment == null, id + " trial drive restores the course lighting")
		game.hud.start_requested.emit()
		var camera_mode := game.camera_mode
		game.hud.view_requested.emit()
		_expect(game.camera_mode != camera_mode, id + " test drive camera")
		Input.action_press("accelerate")
		Input.action_press("steer_left", 0.35)
		for frame in 63:
			await physics_frame
		var peak := game.car.speed_kph
		Input.action_release("accelerate")
		Input.action_release("steer_left")
		Input.action_press("brake")
		for frame in 40:
			await physics_frame
		Driver.release()
		_expect(peak > 3 and game.car.speed_kph < peak, id + " accelerates and brakes on the shared town road")
		var hull := game.car.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if hull == null:
			for node in game.car.get_children():
				if node is CollisionShape3D:
					hull = node
					break
		_expect(hull != null and hull.shape is BoxShape3D, id + " road hull")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		game.hud.events_requested.emit()
		duty = game.duty as Civic
		game.hud.start_requested.emit()
		await _invalid(id)
		await _retry(id)
		if failed:
			break
		await _complete(id)
		if not _expect(game.finished and duty.completed and game.hud._overlay_kind == "result", "%s result, work=%d quality=%.1f objective=%s detail=%s" % [id, duty.work_done, duty.quality, duty.objective, duty.detail]):
			break
		_expect(game.hud._result_splits[0].text == duty.work_label and game.hud._result_splits[1].text == duty.quality_label and game.hud._result_time.text == game.hud.format_time(game.lap_time), id + " results show work, quality and elapsed time")
		var sound_hashes := []
		for key: String in WORK_SOUNDS[id]:
			if _expect(duty._tool_samples.has(key), id + " played " + key):
				var waveform: PackedByteArray = duty._tool_samples[key].data
				var peak_sample := 0
				for byte in range(0, waveform.size(), 32):
					peak_sample = maxi(peak_sample, absi(waveform.decode_s16(byte)))
				_expect(peak_sample > 1000 and not sound_hashes.has(hash(waveform)), key + " produced a distinct audible waveform")
				sound_hashes.append(hash(waveform))
		var section := game._record_section()
		var saved := ConfigFile.new()
		_expect(saved.load(record_path) == OK, id + " saved")
		records[id] = [section, saved.get_value(section, "quality"), saved.get_value(section, "elapsed_seconds")]
		_expect(is_equal_approx(records[id][2], game.lap_time) and records[id][1] == roundi(duty.quality * duty.quality_scale()), id + " record matches")
		print("%s | %.1f km/h town launch | %s | %s | %.2f s | %s" % [id, peak, duty.work_label, duty.quality_label, game.lap_time, duty._tool_samples.keys()])
		await _retry(id)
		await _invalid(id)
		await _retry(id)
		_expect(saved.load(record_path) == OK and saved.get_value(section, "quality") == records[id][1] and saved.get_value(section, "elapsed_seconds") == records[id][2], id + " incomplete retry preserves best")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		if failed:
			break
	game.queue_free()
	await process_frame
	_open_game()
	for id: String in records:
		await _select(id)
		_expect(game.hud._menu_best.text.begins_with("BEST") and game.hud._menu_best.text.contains(game.hud.format_time(records[id][2])), id + " garage reloads the saved best")
		_expect(game.car._paint_color == paints[id], id + " garage reloads paint")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	Driver.release()
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	if not failed:
		print("PASS civic duties: garage, trial drive, equipment, rejection, result, retry and reload")
	quit(int(failed))


func _open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = record_path
	root.add_child(game)


func _select(id: String) -> void:
	var index := RacingGame.VEHICLE_IDS.find(id)
	for step in posmod(index - game.vehicle_index, RacingGame.VEHICLE_IDS.size()):
		game.hud.vehicle_requested.emit()
		await process_frame
	duty = game.duty as Civic


func _retry(id: String) -> void:
	Driver.release()
	game.hud.restart_requested.emit()
	duty = game.duty as Civic
	_expect(duty.work_done == 0 and duty.stage == 0 and not duty.locked and is_zero_approx(duty.quality), id + " retry resets the rig and counters")
	_expect(not duty._tool_player.playing, id + " retry stops prior equipment playback")
	match id:
		"street_sweeper", "road_roller":
			_expect(duty._cell_state.count(0) == duty.site.cells.size() and duty.site.cells[0].visible, id + " retry restores the pavement")
		"snowplow":
			_expect(is_zero_approx(duty.site.snow[0].position.x) and duty.site.shuttle.position.z == 14, "Retry restores snow and shuttle")
		"bucket_truck":
			_expect(not duty.site.glows[0].visible, "Retry restores broken lights")
		"mobile_crane":
			_expect(duty._carried == -1 and not duty._delivered[0], "Retry restores unloaded crane")
		"concrete_mixer":
			_expect(not duty.site.concrete_stream.visible and is_zero_approx(duty._fill), "Retry restores empty molds")
	await physics_frame


func _drive_line(bay: Node3D, x: float, stop_z: float, pace := 7.0) -> void:
	var car := game.car
	var start_z := bay.to_local(car.global_position).z
	var reverse := start_z < stop_z
	var pedal := "reverse" if reverse else "accelerate"
	var direction := -1.0 if reverse else 1.0
	for frame in 2600:
		var pos := bay.to_local(car.global_position)
		var remaining := (pos.z - stop_z) * direction
		var speed := car.speed_kph / 3.6
		if game.finished or remaining < 0.23 and speed < 0.40:
			break
		var aim := bay.to_global(Vector3(x, 0, pos.z - direction * clampf(3.5 + speed * 0.42, 3.5, 7.0))) - car.global_position
		aim.y = 0
		var curvature := 2.0 * aim.dot(car.global_basis.x) / maxf(1.0, aim.length_squared())
		var steer := clampf(curvature / maxf(car._parking_steering_gain, 0.12) * 1.65, -1, 1)
		var target := minf(pace, sqrt(maxf(0, remaining - 0.06) * 4.2))
		Input.action_press("steer_right", maxf(steer, 0))
		Input.action_press("steer_left", maxf(-steer, 0))
		Input.action_press(pedal, clampf((target - speed) * 0.66, 0, 1))
		Input.action_press("brake", clampf((speed - target) * 0.65, 0, 1))
		await physics_frame
	Input.action_release(pedal)
	Driver.release()
	Input.action_press("brake")
	for frame in 8:
		await physics_frame
	Driver.release()
	if not game.finished:
		_expect(absf(bay.to_local(car.global_position).z - stop_z) < 1.0, "Reach %s: actual %s target (%.2f, %.2f)" % [duty._vehicle_id, bay.to_local(car.global_position), x, stop_z])


func _invalid(id: String) -> void:
	var site := duty.site
	match id:
		"street_sweeper":
			await _drive_line(site.bays[0], 0.0, 6.8)
			game.hud.work_requested.emit()
			_expect(duty._tool_player.playing, "The brush loop starts on deployment")
			game.hud.pause_requested.emit()
			var paused_time := game.lap_time
			var paused_pose := game.car.work_tip_world()
			for frame in 12:
				await physics_frame
			_expect(duty._tool_player.stream_paused and game.lap_time == paused_time and paused_pose.is_equal_approx(game.car.work_tip_world()), "Pause freezes brushing, audio and timer")
			game.hud.start_requested.emit()
			_expect(not duty._tool_player.stream_paused, "Resume restores the brush loop")
			await _drive_line(site.bays[0], 0.0, -6.0, 2.4)
			_expect(duty.work_done == 0 and duty.quality > 1.0 and site.cells[3].visible, "Body alone crosses the leaves without sweeping")
		"snowplow":
			game.hud.work_requested.emit()
			await _drive_line(site.bays[0], 0, 7.2)
			var initial := site.snow[0].position
			await _drive_line(site.bays[0], 0, 4.7, 2.0)
			_expect(site.snow[0].position.distance_to(initial) > 0.1 and not duty._banked[0], "Pushed snow still occupies the shuttle lane")
			game.hud.work_requested.emit()
			for frame in 300:
				await physics_frame
			_expect(duty.quality == 1 and not duty.completed, "Shuttle stops at the displaced snow")
		"bucket_truck":
			await _drive_line(site.bays[0], 0, 0)
			game.hud.work_requested.emit()
			game.hud.work_requested.emit()
			_expect(duty.quality == 1 and duty.locked and not site.glows[0].visible, "Wrong-height repair keeps the lamp dark")
		"road_roller":
			game.hud.work_requested.emit()
			await _drive_line(site.bays[0], 0, -8, 6.5)
			_expect(duty._cell_state.has(2) and duty.quality > 0 and not duty.completed, "Fast roller leaves visibly marked rework cells")
		"mobile_crane":
			await _drive_line(site.bays[0], 0, 0)
			game.hud.work_requested.emit()
			await _swing_to(site.cargo[1])
			game.hud.work_requested.emit()
			_expect(duty._carried == 1, "Crane latched long crate")
			game.hud.work_requested.emit()
			_expect(duty.quality == 1 and duty.work_done == 0 and duty.locked, "Wrong drop leaves the crate available for another lift")
			await _swing_to(site.cargo[1])
			game.hud.work_requested.emit()
			await _swing_to(site.pads[1])
			game.hud.work_requested.emit()
			_expect(duty._delivered[1] and duty.work_done == 1 and duty.quality == 1, "A misplaced crate can be lifted and correctly delivered")
		"concrete_mixer":
			game.hud.work_requested.emit()
			for frame in 15:
				await physics_frame
			_expect(duty.quality == 1 and is_zero_approx(duty._fill), "Off-center chute spills without filling")
			game.hud.work_requested.emit()
			await _drive_line(site.bays[0], 0, 0)
			game.hud.work_requested.emit()
			for frame in 310:
				await physics_frame
			_expect(duty.quality == 2 and duty.work_done == 0 and not duty._pouring and is_zero_approx(duty._fill), "Overfill resets just the active mold")


func _complete(id: String) -> void:
	var site := duty.site
	match id:
		"street_sweeper":
			for bay in site.bays:
				await _drive_line(bay, -0.87, 7.8)
				game.hud.work_requested.emit()
				await _drive_line(bay, -0.87, -7.4, 2.6)
				if not game.finished:
					game.hud.work_requested.emit()
		"snowplow":
			game.hud.work_requested.emit()
			await _drive_line(site.bays[0], 0.55, -10.0, 3.4)
			game.hud.work_requested.emit()
			for frame in 330:
				await physics_frame
		"bucket_truck":
			for i in 2:
				await _drive_line(site.bays[i], 0, 0)
				game.hud.work_requested.emit()
				var parked := game.car.global_position
				Input.action_press("accelerate")
				for frame in 330:
					if game.car.work_tip_world().y >= duty.site.LAMP_HEIGHTS[i] - 0.12:
						break
					await physics_frame
				Input.action_release("accelerate")
				game.hud.work_requested.emit()
				_expect(site.glows[i].visible and game.car.global_position.distance_to(parked) < 0.15 and not duty.completed, "Lift locks the truck and repairs the marked lamp before stowing")
				game.hud.work_requested.emit()
		"road_roller":
			game.hud.work_requested.emit()
			for i in 3:
				await _drive_line(site.bays[i], 0, 10.0, 3)
				await _drive_line(site.bays[i], 0, -9.0, 2.55)
				var covered := duty.work_done
				if i < 2:
					await _drive_line(site.bays[i], 0, 13.0, 2.55)
					_expect(duty.work_done == covered, "Repeat pass counts each cell once")
		"mobile_crane":
			await _drive_line(site.bays[0], 0, 0)
			game.hud.work_requested.emit()
			for i in 2:
				await _swing_to(site.cargo[i])
				game.hud.work_requested.emit()
				_expect(duty._carried == i, "Crane hook catches crate %d" % i)
				await _swing_to(site.pads[i])
				game.hud.work_requested.emit()
				_expect(duty._delivered[i] and duty.locked, "Matching outline accepts crate %d while legs hold" % i)
			game.hud.work_requested.emit()
		"concrete_mixer":
			for i in 2:
				await _drive_line(site.bays[i], 0, -8.0)
				await _drive_line(site.bays[i], 0, 0)
				game.hud.work_requested.emit()
				for frame in 360:
					if duty._fill > Civic.FORM_LIMITS[i].x + 0.03:
						break
					await physics_frame
				game.hud.work_requested.emit()
				_expect(duty.work_done == i + 1, "Stop the pour within mold %d range" % i)


func _swing_to(target: Node3D) -> void:
	for frame in 800:
		var offset := target.to_local(game.car.work_tip_world())
		if Vector2(offset.x, offset.z).length() < 0.56:
			return
		await physics_frame
	_expect(false, "Hook never crossed %s at %s" % [target.name, target.position])
