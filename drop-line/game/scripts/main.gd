extends Node3D

const Stage := preload("res://scripts/world/stage.gd")
const Course := preload("res://scripts/world/course.gd")
const Landscape := preload("res://scripts/world/landscape.gd")
const Rider := preload("res://scripts/rider/rider.gd")
const FollowCamera := preload("res://scripts/camera_fx/follow_camera.gd")
const RideAudio := preload("res://scripts/audio/ride_audio.gd")
const RideHUD := preload("res://scripts/hud/ride_hud.gd")
const TouchControls := preload("res://scripts/hud/touch_controls.gd")
const Roadside := preload("res://scripts/world/roadside.gd")
const STREAM_LOOKAHEAD_M := 220.0

@onready var course: Course = $Course
@onready var _world: Node3D = $World
@onready var _landscape: Landscape = $Landscape
@onready var rider: Rider = $Rider
@onready var follow_camera: FollowCamera = $FollowCamera
@onready var _audio: RideAudio = $RideAudio
@onready var _hud: RideHUD = $HUD/Telemetry

var _stages: Dictionary[int, Stage] = {}
var _stage := 1
var _stage_elapsed_s := 0.0
var _last_respawn_stage := 0
var _pass_station := 0.0
var _near_wall_side := 0.0

func _ready() -> void:
	course.build()
	_landscape.build(course)
	_build_stage(1, false)
	rider.setup(course, _landscape)
	follow_camera.setup(rider)
	_hud.setup(rider)
	_hud.set_stage(1, Course.STAGE_COUNT)
	rider.repositioned.connect(_on_repositioned)
	rider.respawned.connect(_on_respawned)
	rider.phase_changed.connect(_on_rider_phase_changed)
	rider.course_finished.connect(_audio.play_finish)
	rider.rock_launched.connect(follow_camera.rock_punch)
	rider.rock_struck.connect(_audio.play_rock_impact)
	rider.landed.connect(_audio.play_landing)
	rider.wall_struck.connect(_audio.play_cliff_hit)
	rider.wall_struck.connect(follow_camera.wall_punch)
	if OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		_add_touch_controls()
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_on_close_requested)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _add_touch_controls() -> void:
	var controls := TouchControls.new()
	controls.name = "TouchControls"
	controls.recenter_requested.connect(rider.recenter_tilt)
	controls.restart_requested.connect(_restart_campaign)
	controls.camera_requested.connect(_cycle_camera)
	$HUD.add_child(controls)

func _exit_tree() -> void:
	for stage: Stage in _stages.values():
		if stage.get_parent() == null:
			stage.free()
	_stages.clear()

func set_input_override(steer: float = 0.0, tuck: float = 0.0, slide: float = 0.0) -> void:
	rider.set_input_override(steer, tuck, slide)

func clear_input_override() -> void:
	rider.clear_input_override()

func reset_run(distance_m: float = 0.0, speed_kmh: float = 60.0) -> void:
	_last_respawn_stage = 0
	var length := course.stage_end(_stage) - course.stage_start(_stage)
	_enter_stage(_stage, minf(distance_m, length - 5.0), speed_kmh, true)

func load_stage(stage_num: int, distance_m: float = 0.0, speed_kmh: float = 65.0) -> void:
	_last_respawn_stage = 0
	_enter_stage(clampi(stage_num, 1, Course.STAGE_COUNT), distance_m, speed_kmh, true)

func _enter_stage(target: int, distance_m: float, speed_kmh: float, new_run: bool) -> void:
	var announce := target != _stage or is_zero_approx(distance_m)
	_stage = target
	_trim_stages()
	for section: int in range(maxi(1, target - 1), mini(Course.STAGE_COUNT, target + 1) + 1):
		_build_stage(section, false)
	var start := course.stage_start(target)
	var end := course.stage_end(target)
	rider.place_on_stage(course, _landscape, clampf(start + distance_m, start, end), speed_kmh, new_run)
	_hud.set_stage(target, Course.STAGE_COUNT, announce)

func _build_stage(section: int, incremental: bool) -> Stage:
	var segment: Stage = _stages.get(section)
	if segment == null:
		segment = Stage.new()
		_stages[section] = segment
		segment.build(section, course, _landscape, incremental)
	elif not incremental and not segment.built:
		segment.finish_build()
	_mount_stage(segment)
	return segment

func _mount_stage(segment: Stage) -> void:
	if segment.built and segment.get_parent() == null:
		_world.add_child(segment)

func _trim_stages(deferred: bool = false) -> void:
	for section: int in _stages.keys():
		if absi(section - _stage) > 1:
			var segment := _stages[section]
			_stages.erase(section)
			if segment.get_parent() == null:
				_landscape.release_section(section)
			if deferred:
				segment.queue_free()
			else:
				segment.free()

func get_stage_info() -> Dictionary:
	return course.get_stage_info(_stage)

func set_camera_mode(mode: int) -> void:
	follow_camera.set_mode(mode)
	_hud.cue(follow_camera.get_mode_name(), 1.05)

func set_paused(paused: bool) -> void:
	if get_tree().paused != paused:
		_audio.set_paused(paused)
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN

func get_run_state() -> Dictionary:
	var state := rider.get_run_state()
	var start := course.stage_start(_stage)
	var length := course.stage_end(_stage) - start
	var distance := rider.distance_m - start
	state["course_distance_m"] = rider.distance_m
	state["distance_m"] = distance
	state["course_length_m"] = length
	state["progress"] = clampf(distance / length, 0.0, 1.0)
	state["drop_m"] = maxf(0.0, course.frame_at(start).origin.y - rider.position.y)
	state["stage"] = _stage
	state["stage_count"] = Course.STAGE_COUNT
	state["stage_elapsed_s"] = _stage_elapsed_s
	state["last_respawn_stage"] = _last_respawn_stage
	state["camera_mode"] = follow_camera.mode
	state["camera_fov_deg"] = follow_camera.fov
	state["fov_deg"] = follow_camera.fov
	state["paused"] = get_tree().paused
	var loaded: Array[int] = []
	for section: int in _stages:
		if _stages[section].get_parent() == _world:
			loaded.append(section)
	loaded.sort()
	state["loaded_stages"] = loaded
	return state

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	_audio.set_motion(rider.speed_mps, rider.steer, rider.tuck, rider.slide, rider.phase,
		rider.velocity.y, rider.fall_time_s, rider.shoulder_grit)
	if rider.phase == Rider.Phase.FINISH:
		return
	_stage_elapsed_s += delta
	if rider.phase == Rider.Phase.FREEFALL:
		return
	var section := course.stage_at(rider.distance_m)
	if section > _stage:
		_stage = section
		_stage_elapsed_s = 0.0
		rider.laps += 1
		rider.launch_rock_hits = 0
		_trim_stages(true)
		_hud.set_stage(section, Course.STAGE_COUNT)
		_audio.play_gate(rider.speed_mps)
	_update_pass_by()

func _update_pass_by() -> void:
	var first := _pass_station
	_pass_station = rider.distance_m
	if rider.phase != Rider.Phase.ROAD or rider.speed_mps < RideAudio.PASS_MIN_SPEED_MPS:
		_near_wall_side = 0.0
		return
	var lateral := rider.lateral_m
	var side := signf(lateral)
	var near_wall := (absf(lateral) > 0.60 and course.wall_at(_pass_station, side) > 0.78
		and course.edge_at(_pass_station, side) - absf(lateral) < 0.80)
	var wall_side := side if near_wall else 0.0
	var pass_side := wall_side if wall_side != _near_wall_side else 0.0
	_near_wall_side = wall_side
	var segment: Stage = _stages[_stage]
	if is_zero_approx(pass_side) and segment.built:
		var roadside := segment.get_node(^"Roadside") as Roadside
		pass_side = roadside.pass_side_between(first, _pass_station, lateral)
	if not is_zero_approx(pass_side):
		_audio.play_pass_by(rider.speed_mps, pass_side)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	for target: int in [_stage + 1, _stage - 1]:
		if target < 1 or target > Course.STAGE_COUNT:
			continue
		var urgent := target > _stage and course.stage_end(_stage) - rider.distance_m < STREAM_LOOKAHEAD_M
		var neighbor := _build_stage(target, not urgent)
		if not neighbor.built:
			neighbor.advance_build(delta)
			_mount_stage(neighbor)
			break

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		set_paused(not get_tree().paused)
	elif event.is_action_pressed(&"restart_campaign", false, true):
		_restart_campaign()
	elif event.is_action_pressed(&"restart"):
		_restart_stage()
	elif event.is_action_pressed(&"camera"):
		_cycle_camera()

func _restart_campaign() -> void:
	set_paused(false)
	load_stage(1)
	_audio.play_tap()

func _restart_stage() -> void:
	set_paused(false)
	reset_run(0.0, Rider.START_SPEED * 3.6)

func _cycle_camera() -> void:
	set_camera_mode(follow_camera.mode + 1)
	_audio.play_tap()

func _on_rider_phase_changed(phase: StringName) -> void:
	if phase == &"airtime":
		_audio.play_takeoff()
	elif phase == &"freefall":
		_audio.play_edge_slip()

func _on_repositioned() -> void:
	_stage_elapsed_s = 0.0
	_pass_station = rider.distance_m
	_near_wall_side = 0.0
	_audio.reset_feedback()
	follow_camera.snap_to_rider()

func _on_respawned(_distance: float) -> void:
	_respawn.call_deferred()

func _respawn() -> void:
	if rider.phase != Rider.Phase.FREEFALL:
		return
	_last_respawn_stage = maxi(1, _stage - 1)
	_enter_stage(_last_respawn_stage, 0.0, Rider.START_SPEED * 3.6, false)
	_audio.play_respawn()

func _on_close_requested() -> void:
	await _audio.shutdown()
	get_tree().quit()
