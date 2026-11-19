extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")
const IDS := ["passenger_van", "family_suv", "city_hatch", "family_sedan"]

var game: RacingGame
var path := "res://build/road-trials-%d.cfg" % OS.get_process_id()
var failures := 0
var checks := 0
var records := {}
var paint := {}


func _initialize() -> void:
	_run.call_deferred()


func _open() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = path
	root.add_child(game)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _select(id: String) -> void:
	var index := RacingGame.VEHICLE_IDS.find(id)
	var count := RacingGame.VEHICLE_IDS.size()
	var backwards := posmod(game.vehicle_index - index, count) < posmod(index - game.vehicle_index, count)
	while game.vehicle_index != index:
		if backwards:
			game.hud.vehicle_previous_requested.emit()
		else:
			game.hud.vehicle_requested.emit()
		await process_frame
	_check(game.event_index < 2, id + " starts on a race")
	game.hud.event_previous_requested.emit()
	_check(game.event_index == RacingGame.ROAD_TRIAL and game.trial != null, id + " optional road trial")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	_open()
	await process_frame
	for id: String in IDS:
		await _select(id)
		game.hud.paint_requested.emit()
		paint[id] = game._paint_indices[game.vehicle_index]
		game.hud.start_requested.emit()
		var first_view := game.camera_mode
		game.hud.view_requested.emit()
		_check(game.camera_mode != first_view, id + " second view")
		game.hud.pause_requested.emit()
		var frozen := game.car.position
		var time := game.lap_time
		for tick in 6:
			await physics_frame
		_check(game.car.position.distance_to(frozen) < 0.001 and time == game.lap_time, id + " pause")
		game.hud.start_requested.emit()
		await _drive(id, true)
		var expected_stage: int = {"passenger_van": 3, "family_suv": 0, "city_hatch": 2, "family_sedan": 0}[id]
		_check(game.trial.stage == expected_stage and not game.trial.completed and game.completed_laps == 0 and not game._record.has_section(game.trial.record_section), id + " invalid attempt")
		print("INVALID ", id, " stage=", game.trial.stage, " reason=", game.trial.failure, " detail=", game.trial.detail, " measurements=", game.trial.measurements)
		if id == "city_hatch":
			_check(game.trial.measurements.cone_contacts > 0, "contact with a gate cone")
		if id == "family_sedan":
			game.hud.restart_requested.emit()
			await _drive(id, false, true)
			_check(game.finished and not game.trial.completed and game.trial.stage == 2 and not game._record.has_section(game.trial.record_section), "braked outside box")
			print("INVALID outside box ", game.trial.failure)
		game.hud.restart_requested.emit()
		_check(game.running and game.trial.stage == 0 and game.trial.failure.is_empty() and game.lap_time == 0, id + " retry")
		await _drive(id, false)
		_check(game.finished and game.trial.completed and game.completed_laps == 0 and game.splits.is_empty(), id + " trial pass")
		print("DRIVE ", id, " stage=", game.trial.stage, " elapsed=", game.lap_time, " reason=", game.trial.failure, " measurements=", game.trial.measurements, " position=", game.car.position, " detail=", game.trial.detail)
		if id == "family_suv":
			var result := game.trial.measurements
			_check(result.peak_compression_m > 0.01 and result.peak_rebound_m > 0.01 and result.exit_slip_deg < 18.0, "crest compression, rebound and exit slip")
		elif id == "family_sedan":
			_check(game.trial.measurements.get("braking_distance_m", 0.0) > 1.0, "physical braking distance")
		records[id] = game.trial.summary
		game.hud.selection_requested.emit()
	game.queue_free()
	await process_frame
	_open()
	await process_frame
	for id: String in IDS:
		await _select(id)
		_check(game._paint_indices[game.vehicle_index] == paint[id], id + " reload paint")
		_check(game._record.get_value(game.trial.record_section, "summary", "") == records[id], id + " reload trial")
		game.hud.selection_requested.emit()
	_check(game._record.get_sections().size() == 5, "Only paint and four trials persisted")
	game.queue_free()
	await process_frame
	print("Road trials: ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)


func _drive(id: String, invalid: bool, stop_short := false) -> void:
	var car := game.car
	var stop_at := Vector3.ZERO
	var turn_started := false
	for tick in 3200:
		if game.finished:
			break
		var trial := game.trial
		var stage := trial.stage
		var marker := trial._markers[stage]
		var target := marker.position
		var offset := game.track.progress_at(car.position)
		var speed := car.speed_kph / 3.6
		var aim_frame := game.track.sample_transform(offset + 3.5 + 0.30 * speed)
		target = aim_frame.origin + aim_frame.basis.x * (marker.position - game.track.sample_transform(game.track.progress_at(marker.position)).origin).dot(marker.basis.x)
		var pace := 4.7
		var force_steer := false
		var coast := false
		match id:
			"passenger_van":
				if stage == 3:
					stop_at = marker.position + marker.basis.z * (4.7 if invalid else 0.0)
			"family_suv":
				pace = 14.1 if stage == 0 else 7.0
				target = game.track.sample_transform(offset + 6.0 + 0.3 * speed).origin
				if invalid and stage == 0:
					target += game.track.sample_transform(offset).basis.x * 6.35
				coast = stage == 1
			"city_hatch":
				pace = 3.7
				if stage == 2 and invalid:
					target += marker.basis.x * 1.55
				if stage == 3:
					target = marker.position - marker.basis.x * 3.7
					turn_started = turn_started or marker.to_local(car.position).z < 3.4
					force_steer = turn_started
					pace = 2.9
			"family_sedan":
				pace = (8.0 if invalid else 17.0) if stage == 0 else 15.6
				if stage == 2:
					stop_at = marker.position + marker.basis.z * (8.0 if stop_short else 0.0)
		if stop_at != Vector3.ZERO:
			var remaining := (stop_at - car.position).dot(-marker.basis.z)
			pace = minf(pace, sqrt(maxf(0.0, remaining - 0.1) * (19.0 if id == "family_sedan" else 7.0)))
			if remaining < 0.7:
				pace = 0.0
		var displacement := (target - car.position).slide(Vector3.UP)
		var curvature := 2.0 * displacement.dot(car.basis.x) / maxf(displacement.length_squared(), 1.0)
		var gain := lerpf(car._parking_steering_gain, car._steering_gain, smoothstep(3.5, 10.0, speed))
		var yaw := minf(maxf(speed, 0.8) * gain, car._maximum_yaw)
		var steering := 1.0 if force_steer else clampf(curvature * maxf(speed, 1.0) / yaw, -1, 1)
		var throttle := 0.0 if coast else clampf((pace - speed) * 0.8 + (0.14 if pace > 8.0 else 0.045), 0, 1)
		var brake := 1.0 if pace == 0 else clampf((speed - pace) * 0.5, 0, 1)
		Input.action_press("steer_right", maxf(steering, 0))
		Input.action_press("steer_left", maxf(-steering, 0))
		Input.action_press("accelerate", throttle)
		Input.action_press("brake", brake)
		await physics_frame
		if id == "passenger_van" and invalid and stage == 3 and pace == 0 and car.speed_kph < 0.4:
			_check(trial.detail.contains("tail"), "nose-only parking feedback")
			break
	Driver.release()
