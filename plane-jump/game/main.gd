extends Node3D

const Course := preload("res://course.gd")
const Airfield := preload("res://airfield.gd")
const Runner := preload("res://runner.gd")
const Hud := preload("res://hud.gd")
const JUMP_SOUND := preload("res://art/sound/jump.ogg")
const LAND_SOUND := preload("res://art/sound/land.ogg")
const FALL_SOUND := preload("res://art/sound/fall.ogg")
const POST_SOUND := preload("res://art/sound/coin.ogg")
const SKY_FALL_TIME := 2.68
const MAGMA_FALL_TIME := 1.20
const HAZARD_FALL_TIME := 0.47

static var _fall_streams: Array[AudioStreamWAV] = []

var course: Course
var airfield: Airfield
var runner := Runner.new()
var hud := Hud.new()
var state: StringName = &"menu":
	set(value):
		state = value
		process_mode = Node.PROCESS_MODE_PAUSABLE if state == &"run" else Node.PROCESS_MODE_ALWAYS
var route: StringName = &"sky"
var checkpoint := 0
var save_path := "user://airmail.cfg"
var last_pad := 0
var _last_deck_height := 0.0
var _fall_elapsed := 0.0
var _fall_duration := 0.0
var _fall_reason: StringName = &""
var _step_sound := AudioStreamPlayer.new()
var _signal_sound := AudioStreamPlayer.new()
var _wind_roar := AudioStreamPlayer.new()
var _slipstream := AudioStreamPlayer.new()
var _heat_roar := AudioStreamPlayer.new()

func _ready() -> void:
	process_physics_priority = -2
	runner.name = "Runner"
	add_child(runner)
	runner.on_surface.connect(_touch_down)
	runner.jumped.connect(_sound.bind(_step_sound, JUMP_SOUND, -13.0))
	runner.landed.connect(_sound.bind(_step_sound, LAND_SOUND, -12.0))
	_step_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_step_sound)
	add_child(_signal_sound)
	if _fall_streams.is_empty():
		for layer in 3:
			_fall_streams.append(_make_rush_stream(layer))
	var layers := [_wind_roar, _slipstream, _heat_roar]
	var names := ["WindRoar", "Slipstream", "HeatRoar"]
	for i in layers.size():
		var player: AudioStreamPlayer = layers[i]
		player.name = names[i]
		player.stream = _fall_streams[i]
		add_child(player)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(hud)
	hud.play_requested.connect(begin_run)
	hud.resume_requested.connect(_resume)
	hud.replay_requested.connect(replay)
	hud.pause_requested.connect(_pause)
	hud.route_requested.connect(_select_route)
	hud.center_requested.connect(_center)
	hud.jump_requested.connect(runner.press_jump)
	hud.drive_changed.connect(func(value: float) -> void: runner.drive = value)
	_open_route()

func _select_route(next_route: StringName) -> void:
	if state == &"run" or route == next_route:
		return
	route = next_route
	_open_route()

func _open_route() -> void:
	get_tree().paused = true
	runner.active = false
	runner.clear_input()
	_stop_fall_audio()
	_step_sound.stop()
	_signal_sound.stop()
	hud.set_route(route)
	hud.set_fall(0.0, 0.0, 0.0)
	_fall_elapsed = 0.0
	_fall_duration = 0.0
	_fall_reason = &""
	if course != null:
		remove_child(airfield)
		remove_child(course)
		airfield.queue_free()
		course.queue_free()
	course = Course.new()
	course.name = "Course"
	course.route = route
	course.rider = runner
	course.process_mode = Node.PROCESS_MODE_PAUSABLE
	course.process_physics_priority = -1
	course.hazard_triggered.connect(_start_fall)
	add_child(course)
	var saved := _read_post()
	checkpoint = mini(saved, course.checkpoints.size() - 1)
	course.focus_sector(checkpoint)
	airfield = Airfield.new()
	airfield.name = "Airfield"
	airfield.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(airfield)
	airfield.dress(course, checkpoint)
	if saved == course.checkpoints.size():
		last_pad = course.pads.size() - 1
		var finish := course.pads[last_pad]
		_last_deck_height = finish.position.y
		runner.relocate(finish.position + Vector3.UP * 0.08, finish.get_meta(&"heading"))
		state = &"finish"
		hud.show_finish(course.checkpoints.size())
	else:
		state = &"menu"
		_to_checkpoint()
		if checkpoint == 0:
			if route == &"sky":
				runner.position += Vector3(13.0, 3.5, -7.0)
				runner.center(0.38)
				runner.camera.rotation.x = -0.22
			else:
				runner.position += Vector3(10.5, 5.0, 8.0)
				runner.center(0.59)
				runner.camera.rotation.x = -0.20
		hud.show_title(checkpoint, course.checkpoints.size(), course.sector_titles[checkpoint])
	airfield.follow_view(runner.position, _last_deck_height, 0.0, 0.0)

func begin_run() -> void:
	_to_checkpoint()
	_resume()

func _resume() -> void:
	state = &"run"
	hud.show_run(checkpoint, course.checkpoints.size(), course.sector_titles[checkpoint])
	runner.active = true
	get_tree().paused = false
	if runner.falling:
		_play_fall_layers()

func _pause() -> void:
	if state != &"run" or get_tree().paused:
		return
	state = &"pause"
	runner.active = false
	runner.clear_input()
	if runner.falling:
		_stop_fall_audio()
		_signal_sound.stop()
	get_tree().paused = true
	hud.show_pause()

func replay() -> void:
	checkpoint = 0
	begin_run()
	_store_post(checkpoint)

func _to_checkpoint() -> void:
	_stop_fall_audio()
	_fall_elapsed = 0.0
	_fall_duration = 0.0
	_fall_reason = &""
	course.focus_sector(checkpoint)
	airfield.show_near(checkpoint)
	course.reset_obstacles()
	last_pad = course.checkpoints[checkpoint]
	_last_deck_height = course.pads[last_pad].position.y
	hud.clear_touches()
	runner.relocate(course.spawn_position(checkpoint), course.spawn_yaw(checkpoint))
	airfield.follow_view(runner.position, _last_deck_height, 0.0, 0.0)

func _center() -> void:
	if runner.falling:
		return
	var next := mini(last_pad + 1, course.pads.size() - 1)
	var direction := course.pads[next].global_position - runner.global_position
	runner.center(atan2(-direction.x, -direction.z))

func _touch_down(index: int) -> void:
	if state != &"run":
		return
	last_pad = index
	var pad := course.pads[index]
	var sector: int = pad.get_meta(&"sector")
	course.focus_sector(sector)
	airfield.show_near(sector)
	_last_deck_height = pad.position.y
	runner.crosswind = pad.get_meta(&"crosswind", Vector3.ZERO)
	runner.surface_kind = pad.get_meta(&"kind")
	runner.tilt_drift = Vector3.ZERO
	runner.takeoff_speed = Runner.SPRING_SPEED if runner.surface_kind == &"spring" else Runner.JUMP_SPEED
	match runner.surface_kind:
		&"bounce":
			runner.launch(Runner.BOUNCE_SPEED, Vector3.ZERO, 0.65)
		&"catapult":
			var heading := Vector3.FORWARD.rotated(Vector3.UP, float(pad.get_meta(&"heading")))
			runner.launch(Runner.CATAPULT_UP_SPEED, heading)
	course.footfall(index)
	if index == course.pads.size() - 1:
		state = &"finish"
		runner.active = false
		runner.clear_input()
		_stop_fall_audio()
		get_tree().paused = true
		hud.show_finish(course.checkpoints.size())
		_sound(_signal_sound, POST_SOUND, -6.0)
		_store_post(course.checkpoints.size())
		return
	var next_post := course.checkpoints.find(index)
	if next_post >= 0:
		runner.smooth_center_towards(course.pads[index + 1])
	if next_post > checkpoint:
		checkpoint = next_post
		hud.show_run(checkpoint, course.checkpoints.size(), course.sector_titles[checkpoint])
		_sound(_signal_sound, POST_SOUND, -9.0)
		hud.flash("POST %02d  ·  SAVED" % (checkpoint + 1))
		_store_post(checkpoint)

func _physics_process(delta: float) -> void:
	if state != &"run":
		return
	airfield.follow_view(runner.position, _last_deck_height, runner.fall_intensity, delta)
	if not runner.falling:
		var next := mini(last_pad + 1, course.pads.size() - 1)
		var fall_height := minf(_last_deck_height, course.pads[next].position.y) - 5.2
		if not runner.is_on_floor() and runner.position.y < fall_height:
			_start_fall()
		return
	_fall_elapsed += delta
	var veil_time := 0.35 if route == &"sky" else 0.27
	var veil := smoothstep(_fall_duration - veil_time, _fall_duration, _fall_elapsed)
	hud.set_fall(runner.fall_intensity, _fall_elapsed, veil)
	_update_fall_audio()
	if _fall_elapsed >= _fall_duration:
		_to_checkpoint()
		hud.reveal_post()
		hud.flash("BACK AT POST %02d" % (checkpoint + 1))

func _start_fall(hazard: StringName = &"") -> void:
	if state != &"run" or runner.falling:
		return
	_fall_reason = hazard
	_fall_elapsed = 0.0
	_fall_duration = SKY_FALL_TIME if route == &"sky" else MAGMA_FALL_TIME
	if hazard != &"":
		_fall_duration = HAZARD_FALL_TIME
	runner.begin_fall(route, hazard != &"")
	_sound(_signal_sound, FALL_SOUND, -13.0)
	_play_fall_layers()

func _play_fall_layers() -> void:
	_update_fall_audio()
	if route == &"sky":
		_wind_roar.play()
		_slipstream.play()
	else:
		_heat_roar.play()

func _update_fall_audio() -> void:
	var intensity := runner.fall_intensity
	if route == &"sky":
		_wind_roar.volume_db = lerpf(-28.0, -5.0, intensity)
		_wind_roar.pitch_scale = lerpf(0.73, 1.37, intensity)
		var slip := smoothstep(0.24, 1.0, intensity)
		_slipstream.volume_db = lerpf(-46.0, -11.0, slip)
		_slipstream.pitch_scale = lerpf(0.86, 1.46, slip)
	else:
		_heat_roar.volume_db = lerpf(-20.0, -6.0, intensity)
		_heat_roar.pitch_scale = lerpf(0.76, 1.25, intensity)

func _stop_fall_audio() -> void:
	_wind_roar.stop()
	_slipstream.stop()
	_heat_roar.stop()

func _exit_tree() -> void:
	_stop_fall_audio()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and state in [&"run", &"pause"]:
		if state == &"run":
			_pause()
		else:
			_resume()
	elif event.is_action_pressed("center_view") and state == &"run":
		_center()
	elif event.is_action_pressed("ui_accept") and state != &"run":
		match state:
			&"menu": begin_run()
			&"pause": _resume()
			&"finish": replay()
	else:
		return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and state == &"run":
		runner.clear_input()
		hud.clear_touches()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()

func _save_section() -> String:
	return "magma" if route == &"magma" else "route"

func _read_post() -> int:
	var file := ConfigFile.new()
	var status := file.load(save_path)
	if status == ERR_FILE_NOT_FOUND:
		return 0
	if status == OK:
		var post: Variant = file.get_value(_save_section(), "post", 0)
		if post is int and post >= 0 and post <= course.checkpoints.size():
			return post
	push_warning("Could not read Plane Jump checkpoint at %s" % save_path)
	return 0

func _store_post(post: int) -> void:
	var file := ConfigFile.new()
	var status := file.load(save_path)
	if status == OK or status == ERR_FILE_NOT_FOUND:
		file.set_value(_save_section(), "post", post)
		var staged := save_path + ".tmp"
		status = file.save(staged)
		if status == OK:
			status = DirAccess.rename_absolute(staged, save_path)
	if status != OK:
		hud.flash("DEVICE SAVE UNAVAILABLE")
		push_warning("Could not save Plane Jump checkpoint: %s" % error_string(status))

func _sound(player: AudioStreamPlayer, stream: AudioStream, volume: float) -> void:
	player.stream = stream
	player.volume_db = volume
	player.play()

func _make_rush_stream(layer: int) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	const LOOP_SECONDS := 2.0
	const LENGTH := int(SAMPLE_RATE * LOOP_SECONDS)
	var noise := PackedFloat32Array()
	noise.resize(LENGTH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 720881 + layer * 101
	for i in LENGTH:
		noise[i] = rng.randf_range(-1.0, 1.0)
	var data := PackedByteArray()
	data.resize(LENGTH * 2)
	var sub := 0.0
	var low := 0.0
	var high := 0.0
	for i in range(-4096, LENGTH):
		var sample := noise[posmod(i, LENGTH)]
		sub = lerpf(sub, sample, 0.018)
		low = lerpf(low, sample, 0.072)
		high = lerpf(high, sample, 0.28)
		if i < 0:
			continue
		var phase := TAU * float(i) / LENGTH
		var swell := 0.77 + 0.14 * sin(3.0 * phase) + 0.09 * cos(7.0 * phase)
		var value: float
		match layer:
			0:
				value = (low * 1.65 + sub * 0.9 + (high - low) * 0.35) * swell
			1:
				var whistle := sin(1064.0 * phase + 22.0 * sin(2.0 * phase) + 6.0 * sin(11.0 * phase))
				var overtone := sin(1616.0 * phase + 16.0 * cos(3.0 * phase))
				value = (0.27 * whistle + 0.10 * overtone + (high - low) * 0.66) * swell
			_:
				var crackle := signf(sample) * pow(absf(sample), 16.0) * (0.19 + 0.13 * sin(13.0 * phase))
				value = (low * 1.28 + 0.11 * sin(110.0 * phase + 5.0 * sin(phase)) + crackle) * swell
		data.encode_s16(i * 2, roundi(clampf(value, -0.97, 0.97) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	stream.loop_begin = 0
	stream.loop_end = LENGTH
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream
