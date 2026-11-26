extends Node3D

const Course := preload("res://course.gd")
const Airfield := preload("res://airfield.gd")
const Runner := preload("res://runner.gd")
const Hud := preload("res://hud.gd")
const JUMP_SOUND := preload("res://art/sound/jump.ogg")
const LAND_SOUND := preload("res://art/sound/land.ogg")
const FALL_SOUND := preload("res://art/sound/fall.ogg")
const POST_SOUND := preload("res://art/sound/coin.ogg")

var course := Course.new()
var airfield := Airfield.new()
var runner := Runner.new()
var hud := Hud.new()
var state: StringName = &"menu"
var checkpoint := 0
var save_path := "user://airmail.cfg"
var last_pad := 0
var _last_deck_height := 0.0
var _step_sound := AudioStreamPlayer.new()
var _signal_sound := AudioStreamPlayer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	course.name = "Course"
	course.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(course)
	var saved := _read_post()
	checkpoint = mini(saved, course.checkpoints.size() - 1)
	course.focus_sector(checkpoint)
	airfield.name = "Airfield"
	airfield.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(airfield)
	airfield.dress(course, checkpoint)
	runner.name = "Runner"
	add_child(runner)
	runner.on_surface.connect(_touch_down)
	runner.jumped.connect(_sound.bind(_step_sound, JUMP_SOUND, -13.0))
	runner.landed.connect(_sound.bind(_step_sound, LAND_SOUND, -12.0))
	_step_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_step_sound)
	add_child(_signal_sound)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(hud)
	hud.play_requested.connect(begin_run)
	hud.resume_requested.connect(_resume)
	hud.replay_requested.connect(replay)
	hud.pause_requested.connect(_pause)
	hud.center_requested.connect(_center)
	hud.jump_requested.connect(runner.press_jump)
	hud.drive_changed.connect(func(value: float) -> void: runner.drive = value)
	if saved == course.checkpoints.size():
		last_pad = course.pads.size() - 1
		var toward: Vector3 = course.pads[last_pad].position - course.pads[last_pad - 1].position
		runner.relocate(course.pads[last_pad].position + Vector3.UP * 0.08, atan2(-toward.x, -toward.z))
		state = &"finish"
		hud.show_finish(course.checkpoints.size())
	else:
		_to_checkpoint()
		if checkpoint == 0:
			runner.position += Vector3(13.0, 3.5, -7.0)
			runner.center(0.38)
			runner.camera.rotation.x = -0.22
		hud.show_title(checkpoint, course.checkpoints.size(), course.sector_titles[checkpoint])
	get_tree().paused = true

func begin_run() -> void:
	_to_checkpoint()
	_resume()

func _resume() -> void:
	state = &"run"
	hud.show_run(checkpoint, course.checkpoints.size(), course.sector_titles[checkpoint])
	runner.active = true
	get_tree().paused = false

func _pause() -> void:
	if state != &"run":
		return
	state = &"pause"
	runner.active = false
	runner.clear_input()
	get_tree().paused = true
	hud.show_pause()

func replay() -> void:
	checkpoint = 0
	begin_run()
	_store_post(checkpoint)

func _to_checkpoint() -> void:
	course.focus_sector(checkpoint)
	airfield.show_near(checkpoint)
	course.reset_obstacles()
	last_pad = course.checkpoints[checkpoint]
	_last_deck_height = course.pads[last_pad].position.y
	hud.clear_touches()
	runner.relocate(course.spawn_position(checkpoint), course.spawn_yaw(checkpoint))

func _center() -> void:
	var next := mini(last_pad + 1, course.pads.size() - 1)
	var direction: Vector3 = course.pads[next].global_position - runner.global_position
	runner.center(atan2(-direction.x, -direction.z))

func _touch_down(index: int) -> void:
	if state != &"run":
		return
	last_pad = index
	var pad: PhysicsBody3D = course.pads[index]
	var sector: int = pad.get_meta(&"sector")
	course.focus_sector(sector)
	airfield.show_near(sector)
	_last_deck_height = pad.position.y
	runner.crosswind = pad.get_meta(&"crosswind", Vector3.ZERO)
	runner.takeoff_speed = Runner.SPRING_SPEED if pad.get_meta(&"kind") == &"spring" else Runner.JUMP_SPEED
	course.footfall(index)
	if index == course.pads.size() - 1:
		state = &"finish"
		runner.active = false
		runner.clear_input()
		get_tree().paused = true
		hud.show_finish(course.checkpoints.size())
		_sound(_signal_sound, POST_SOUND, -6.0)
		_store_post(course.checkpoints.size())
		return
	var next_post := course.checkpoints.find(index)
	if (pad.get_meta(&"kind") == &"checkpoint" or next_post >= 0) and index + 1 < course.pads.size():
		runner.smooth_center_towards(course.pads[index + 1])
	if next_post > checkpoint:
		checkpoint = next_post
		hud.show_run(checkpoint, course.checkpoints.size(), course.sector_titles[checkpoint])
		_sound(_signal_sound, POST_SOUND, -9.0)
		hud.flash("POST %02d  ·  SAVED" % (checkpoint + 1))
		_store_post(checkpoint)

func _physics_process(_delta: float) -> void:
	if state == &"run" and runner.position.y < _last_deck_height - 6.5:
		_to_checkpoint()
		_sound(_signal_sound, FALL_SOUND, -13.0)
		hud.flash("BACK AT POST %02d" % (checkpoint + 1))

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
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()

func _read_post() -> int:
	var file := ConfigFile.new()
	var status := file.load(save_path)
	if status == ERR_FILE_NOT_FOUND:
		return 0
	if status == OK:
		var post: Variant = file.get_value("route", "post", -1)
		if post is int and post >= 0 and post <= course.checkpoints.size():
			return post
	push_warning("Could not read Plane Jump checkpoint at %s" % save_path)
	return 0

func _store_post(post: int) -> void:
	var file := ConfigFile.new()
	file.set_value("route", "post", post)
	var staged := save_path + ".tmp"
	var status := file.save(staged)
	if status == OK:
		status = DirAccess.rename_absolute(staged, save_path)
	if status != OK:
		hud.flash("DEVICE SAVE UNAVAILABLE")
		push_warning("Could not save Plane Jump checkpoint: %s" % error_string(status))

func _sound(player: AudioStreamPlayer, stream: AudioStream, volume: float) -> void:
	player.stream = stream
	player.volume_db = volume
	player.play()
