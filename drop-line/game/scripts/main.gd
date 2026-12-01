extends Node3D

const Stage := preload("res://scripts/world/stage.gd")
const Course := preload("res://scripts/world/course.gd")
const Rider := preload("res://scripts/rider/rider.gd")
const FollowCamera := preload("res://scripts/camera_fx/follow_camera.gd")
const RideAudio := preload("res://scripts/audio/ride_audio.gd")
const RideHUD := preload("res://scripts/hud/ride_hud.gd")
const TouchControls := preload("res://scripts/hud/touch_controls.gd")
const GATE_ROLL_S := 0.22

@onready var _world: Stage = $World
@onready var rider: Rider = $Rider
@onready var follow_camera: FollowCamera = $FollowCamera
@onready var _audio: RideAudio = $RideAudio
@onready var _hud: RideHUD = $HUD/Telemetry

var course: Course:
	get:
		return _world.course

var _stages: Dictionary[int, Stage] = {}
var _stage_elapsed_s := 0.0
var _last_respawn_stage := 0
var _gate_roll_s := 0.0
var _gate_speed_kmh := 0.0

func _ready() -> void:
	_world.build(1, false)
	_stages[1] = _world
	rider.setup(course, _world.landscape)
	follow_camera.setup(rider)
	_hud.setup(rider)
	_hud.set_stage(1, Course.STAGE_COUNT)
	rider.repositioned.connect(_on_repositioned)
	rider.respawned.connect(_on_respawned)
	rider.course_finished.connect(_on_course_finished)
	rider.rock_launched.connect(follow_camera.rock_punch)
	rider.rock_launched.connect(_audio.play_rock_impact)
	if OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		var controls := TouchControls.new()
		controls.name = "TouchControls"
		controls.recenter_requested.connect(rider.recenter_tilt)
		controls.restart_requested.connect(_restart_stage)
		controls.camera_requested.connect(_cycle_camera)
		$HUD.add_child(controls)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_on_close_requested)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _exit_tree() -> void:
	for stage: Stage in _stages.values():
		if stage != _world:
			stage.free()
	_stages.clear()

func set_input_override(steer: float = 0.0, tuck: float = 0.0, slide: float = 0.0) -> void:
	rider.set_input_override(steer, tuck, slide)

func clear_input_override() -> void:
	rider.clear_input_override()

func reset_run(distance_m: float = 0.0, speed_kmh: float = 60.0) -> void:
	_last_respawn_stage = 0
	rider.reset_run(distance_m, speed_kmh)
	_hud.set_stage(course.stage, Course.STAGE_COUNT, is_zero_approx(distance_m))

func load_stage(stage_num: int, distance_m: float = 0.0, speed_kmh: float = 65.0) -> void:
	_last_respawn_stage = 0
	_enter_stage(clampi(stage_num, 1, Course.STAGE_COUNT), distance_m, speed_kmh, true)

func _enter_stage(target: int, distance_m: float, speed_kmh: float, new_run: bool) -> void:
	var announce := target != course.stage or is_zero_approx(distance_m)
	if target != course.stage:
		if not _stages.has(target):
			_stages[target] = Stage.new()
			_stages[target].build(target, false)
		var next := _stages[target]
		if not next.built:
			next.finish_build()
		remove_child(_world)
		_world = next
		add_child(_world)
		for number: int in _stages.keys():
			if absi(number - target) > 1:
				_stages[number].free()
				_stages.erase(number)
	rider.place_on_stage(course, _world.landscape, distance_m, speed_kmh, new_run)
	_hud.set_stage(target, Course.STAGE_COUNT, announce)

func get_stage_info() -> Dictionary:
	return course.get_stage_info()

func set_camera_mode(mode: int) -> void:
	follow_camera.set_mode(mode)
	_hud.cue(follow_camera.get_mode_name(), 1.05)

func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN

func get_run_state() -> Dictionary:
	var state := rider.get_run_state()
	state["stage"] = course.stage
	state["stage_count"] = Course.STAGE_COUNT
	state["stage_elapsed_s"] = _stage_elapsed_s
	state["last_respawn_stage"] = _last_respawn_stage
	state["camera_mode"] = follow_camera.mode
	state["camera_fov_deg"] = follow_camera.fov
	state["fov_deg"] = follow_camera.fov
	state["paused"] = get_tree().paused
	return state

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if rider.phase != Rider.Phase.FINISH:
		_stage_elapsed_s += delta
	elif course.stage < Course.STAGE_COUNT:
		_gate_roll_s += delta
		if _gate_roll_s >= GATE_ROLL_S:
			_enter_stage(course.stage + 1, 0.0, _gate_speed_kmh, false)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var on_road := rider.phase == Rider.Phase.ROAD or rider.phase == Rider.Phase.FINISH
	_audio.set_motion(rider.speed_mps, rider.steer, rider.tuck, rider.slide, on_road, rider.fall_time_s)
	for target: int in [course.stage + 1, course.stage - 1]:
		if target < 1 or target > Course.STAGE_COUNT:
			continue
		if not _stages.has(target):
			var neighbor := Stage.new()
			_stages[target] = neighbor
			neighbor.build(target, true)
			break
		if not _stages[target].built:
			_stages[target].advance_build(delta)
			break

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		set_paused(not get_tree().paused)
	elif event.is_action_pressed(&"restart_campaign", false, true):
		set_paused(false)
		load_stage(1)
	elif event.is_action_pressed(&"restart"):
		_restart_stage()
	elif event.is_action_pressed(&"camera"):
		_cycle_camera()

func _restart_stage() -> void:
	set_paused(false)
	reset_run(0.0, Rider.START_SPEED * 3.6)

func _cycle_camera() -> void:
	set_camera_mode(follow_camera.mode + 1)

func _on_repositioned() -> void:
	_stage_elapsed_s = 0.0
	_gate_roll_s = 0.0
	follow_camera.snap_to_rider()

func _on_respawned(_distance: float) -> void:
	_last_respawn_stage = maxi(1, course.stage - 1)
	_enter_stage(_last_respawn_stage, 0.0, Rider.START_SPEED * 3.6, false)

func _on_course_finished() -> void:
	_gate_speed_kmh = rider.speed_mps * 3.6
	_audio.play_stage_chime()

func _on_close_requested() -> void:
	await _audio.shutdown()
	get_tree().quit()
