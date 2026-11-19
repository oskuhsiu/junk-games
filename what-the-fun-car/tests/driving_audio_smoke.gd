extends "res://tests/crashable_smoke.gd"

var played: Array[String] = []


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("driving-audio-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await _frames(2)
	game.hud.free_drive_requested.emit()
	await _frames(40)
	_watch_car()
	for scenario in [_prop_audio, _building_audio]:
		if await scenario.call() != true:
			_check(false, "%s did not complete" % scenario.get_method())
	Input.action_release("accelerate")
	var record := game.record_path
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	if FileAccess.file_exists(record):
		DirAccess.remove_absolute(record)
	print("Driving audio: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _watch_car() -> void:
	super()
	if not game.car.is_connected(&"impact_sound", _track_playback):
		game.car.connect(&"impact_sound", _track_playback)


func _track_playback(_speed: float, cue: StringName) -> void:
	var filename := (str(cue) + ".wav") if cue != &"" else "impact.ogg"
	var player := game.audio._impacts[game.audio._next_impact - 1]
	played.append(player.stream.resource_path.get_file() if player.playing else "missing playback: " + filename)


func _prop_audio() -> bool:
	for kind: String in PROPS:
		var prop := _prop(kind)
		await _contact(prop, prop.rotation.y, 2.45, 8.0, kind + "_hit.wav")
		_check(not prop.broken and absf(incoming * 3.6 - 10.0) < 1.25, "%s stays intact at %.1f km/h" % [kind, incoming * 3.6])
	for kind: String in PROPS:
		var threshold: float = PROPS[kind][1]
		for margin: float in [-0.5, 0.5]:
			await _restart()
			var prop := _prop(kind)
			var speed := threshold / game.car.mass + margin
			var should_break := margin > 0.0
			await _contact(prop, prop.rotation.y, speed, 9.0 + speed * speed * 0.095, kind + ("_break.wav" if should_break else "_hit.wav"))
			_check(prop.broken == should_break and not hits.is_empty() and (hits[0] >= threshold) == should_break, "%s break state and sound agree at %.0f kg m/s" % [kind, hits[0] if hits else 0.0])
	return true


func _building_audio() -> bool:
	await _select("family_sedan")
	var tree := game.track.find_child("OrchardTree00", false, false) as PhysicsBody3D
	await _contact(tree, PI, 5.0, 9.0, "trunk_hit.wav")
	var post := game.track.get_node("MarketDirectionPost") as PhysicsBody3D
	await _contact(post, 0.0, 5.0, 9.0, "impact.ogg")
	var cannery := _house(Vector2(195, -148))
	await _contact(cannery, 0.0, 5.0, 18.0, "wall_hit.wav")
	var house := _house(FARM) as Building
	await _contact(house, FARM_HEADING, 18.0, 94.0, "wall_hit.wav")
	_check(absf(incoming * 3.6 - 65.0) < 2.0 and game.car.damage > 0.0 and house.damage_stage == 1, "65 km/h sedan impact damages the car and leaves the farmhouse standing")
	await _contact(house, FARM_HEADING, 2.78, 12.0, "wall_hit.wav")
	Input.action_press("accelerate")
	await _frames(125)
	game.hud.pause_requested.emit()
	await _frames(12)
	game.hud.start_requested.emit()
	await _frames(125)
	Input.action_release("accelerate")
	_check(played == ["wall_hit.wav"], "Sustained pressure through pause plays one wall contact, got %s" % [played])
	await _select("concrete_mixer")
	house = _house(FARM) as Building
	var heavy_tree := game.track.find_child("OrchardTree00", false, false) as PhysicsBody3D
	await _contact(heavy_tree, PI, 7.0, 16.0, "trunk_break.wav")
	_check(heavy_tree.get("stage") > 0, "The tree starts falling with its break sound")
	for attempt in 2:
		await _contact(house, FARM_HEADING, 18.0, 104.0, "wall_collapse.wav")
		_check(absf(incoming * 3.6 - 65.0) < 2.0 and house.damage_stage == 3, "65 km/h mixer impact collapses the farmhouse")
		game.hud.pause_requested.emit()
		await _frames(12)
		game.hud.start_requested.emit()
		Input.action_press("accelerate")
		for frame in 280:
			await physics_frame
			if game.car.global_position.x > -274.5:
				break
		Input.action_release("accelerate")
		_check(game.car.global_position.x > -274.5 and played.count("wall_collapse.wav") == 1, "Resume and driving through rubble preserve a single collapse")
		if attempt == 0:
			await _restart()
	return true


func _contact(body: PhysicsBody3D, yaw: float, pace: float, runup: float, expected: String) -> void:
	played.clear()
	var previous_slot := game.audio._next_impact
	await _drive_into(body, yaw, pace, runup)
	await _frames(2)
	var voices_started := posmod(game.audio._next_impact - previous_slot, game.audio._impacts.size())
	_check(hits.size() > 0 and played == [expected] and voices_started == 1, "%s at %.1f km/h should play %s once, got %s via %d voices" % [body.name, incoming * 3.6, expected, played, voices_started])


func _place(point: Vector3, yaw: float) -> void:
	point.y += game.track.ground_height(Vector2(point.x, point.z))
	await super(point, yaw)
