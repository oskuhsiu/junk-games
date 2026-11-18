class_name RacingGame
extends Node3D

var track: RacingTrack
var car: ArcadeCar
var camera: Camera3D
var controls := MotionControls.new()
var hud: DrivingHud
var audio: RaceAudio
var running: bool = false
var lap: int = 1
var lap_time: float = 0.0
var best_lap: float = 0.0
var completed_laps: int = 0
var camera_mode: int = 0
var record_path: String = "user://circuit_record.cfg"

var _started: bool = false
var _next_checkpoint: int = 0
var _last_progress: float = 0.0
var _last_speed: float = 0.0
var _acceleration: float = 0.0
var _impact_offset := Vector3.ZERO
var _impact_strength: float = 0.0
var _phase: float = 0.0
var _camera_initialized: bool = false
var _paint_index: int = 0
var _motion_scale: float = 1.0
var _record := ConfigFile.new()
var _paused_velocity := Vector3.ZERO
var _paused_angular_velocity := Vector3.ZERO

const PAINTS: Array[Color] = [Color("efb447"), Color("3d91a0"), Color("d95b45"), Color("e7e1d4")]


func _ready() -> void:
	_register_actions()
	_build_environment()
	track = RacingTrack.new()
	track.name = "Circuit"
	add_child(track)
	car = ArcadeCar.new()
	car.name = "PlayerCar"
	add_child(car)
	car.collision_event.connect(_on_collision)
	car.reset_to(track.get_spawn_transform())
	car.freeze = true
	car.set_physics_process(false)
	_last_progress = track.progress_at(car.global_position)
	camera = Camera3D.new()
	camera.name = "RaceCamera"
	camera.near = 0.08
	camera.far = 1400.0
	camera.fov = 74.0
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = DrivingHud.new()
	layer.add_child(hud)
	hud.setup_course(track.curve)
	hud.start_requested.connect(start_run)
	hud.pause_requested.connect(toggle_pause)
	hud.restart_requested.connect(restart_run)
	hud.view_requested.connect(switch_view)
	hud.calibrate_requested.connect(_calibrate)
	hud.paint_requested.connect(_cycle_paint)
	hud.set_driving_enabled(false)
	hud.show_overlay("start")
	hud.set_view_label("FIRST PERSON")
	audio = RaceAudio.new()
	add_child(audio)
	var error := _record.load(record_path)
	assert(error == OK or error == ERR_FILE_NOT_FOUND, "Could not load circuit record: %s" % error_string(error))
	if error == OK and _record.has_section_key("circuit_01", "best_lap_seconds"):
		best_lap = float(_record.get_value("circuit_01", "best_lap_seconds"))
	controls.sample(0.0)
	_update_camera(1.0)
	hud.update_state(0.0, lap, lap_time, best_lap, 0.0, car.global_position)


func _register_actions() -> void:
	var bindings := {
		"accelerate": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN, KEY_SPACE],
		"steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT],
		"roll_left": [KEY_Q],
		"roll_right": [KEY_E]
	}
	for action: String in bindings:
		InputMap.add_action(action)
		for key: int in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("5896c2")
	sky_material.sky_horizon_color = Color("b4d4e5")
	sky_material.ground_bottom_color = Color("6b8e4d")
	sky_material.ground_horizon_color = Color("d2e1dc")
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dce8ed")
	environment.ambient_light_energy = 0.28
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("c9d8ca")
	environment.fog_density = 0.00075
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_color = Color("fff0d4")
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


func _physics_process(delta: float) -> void:
	if not running:
		return
	car.set_controls(controls.steering, controls.throttle, controls.brake)
	lap_time += delta
	var progress := track.progress_at(car.global_position)
	var step := fposmod(progress - _last_progress, track.track_length)
	var nearest := track.curve.sample_baked(progress, true)
	var lateral := Vector2(car.position.x - nearest.x, car.position.z - nearest.z).length()
	if step > 0.0 and step < 25.0 and lateral < track.road_width * 0.5 + 2.0:
		var target := 0.0
		if _next_checkpoint < track.checkpoint_offsets.size():
			target = track.checkpoint_offsets[_next_checkpoint]
		if fposmod(target - _last_progress, track.track_length) <= step:
			if _next_checkpoint < track.checkpoint_offsets.size():
				_next_checkpoint += 1
			else:
				_complete_lap()
	_last_progress = progress
	var speed := car.speed_kph / 3.6
	_acceleration = lerpf(_acceleration, (speed - _last_speed) / delta, 1.0 - exp(-8.0 * delta))
	_last_speed = speed
	if car.global_position.y < -8.0:
		restart_run()


func _process(delta: float) -> void:
	controls.sample(delta)
	_phase += delta
	_update_camera(delta)
	audio.update_car(car.speed_kph, car.engine_load, car.drift_strength, running, delta)
	hud.update_state(car.speed_kph, lap, lap_time, best_lap, car.drift_strength, car.global_position)


func _update_camera(delta: float) -> void:
	var forward := -car.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var target_position: Vector3
	var look_target: Vector3
	if camera_mode == 0:
		target_position = car.global_position + Vector3.UP * 0.85 + forward * 0.45
		look_target = target_position + forward * 30.0 + Vector3.DOWN * 0.8
	else:
		target_position = car.global_position - forward * 7.8 + Vector3.UP * 3.9
		look_target = car.global_position + forward * 7.0 + Vector3.UP * 0.8
	var progress := track.progress_at(car.global_position)
	var centre := track.curve.sample_baked(progress, true)
	var lateral := Vector2(car.position.x - centre.x, car.position.z - centre.z).length()
	var roughness := 0.0
	if lateral > 5.9 and running:
		roughness = clampf(car.speed_kph / 100.0, 0.0, 1.0) * 0.018
	var side_motion := right * sin(_phase * 27.0) * car.drift_strength * 0.018
	var road_motion := Vector3.UP * sin(_phase * 65.0) * roughness
	var acceleration_motion := -forward * clampf(_acceleration * 0.009, -0.12, 0.10)
	_impact_offset = _impact_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
	_impact_strength = move_toward(_impact_strength, 0.0, delta * 3.5)
	var impact_motion := _impact_offset + Vector3.UP * sin(_phase * 43.0) * _impact_strength * 0.018
	target_position += (side_motion + road_motion + acceleration_motion + impact_motion) * _motion_scale
	if not _camera_initialized or camera_mode == 0:
		camera.global_position = target_position
		_camera_initialized = true
	else:
		camera.global_position = camera.global_position.lerp(target_position, 1.0 - exp(-12.0 * delta))
	camera.look_at(look_target, Vector3.UP)
	camera.rotate_object_local(Vector3.BACK, controls.visual_roll)
	var target_fov := 74.0 + clampf(car.speed_kph / 145.0, 0.0, 1.0) * 9.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-4.0 * delta))
	car.visible = camera_mode != 0


func start_run() -> void:
	if running:
		return
	car.freeze = false
	if _started:
		car.linear_velocity = _paused_velocity
		car.angular_velocity = _paused_angular_velocity
		_last_speed = _paused_velocity.length()
		_acceleration = 0.0
	_started = true
	running = true
	car.set_physics_process(true)
	hud.show_overlay("hidden")
	hud.set_driving_enabled(true)


func toggle_pause() -> void:
	if not running:
		start_run()
		return
	_paused_velocity = car.linear_velocity
	_paused_angular_velocity = car.angular_velocity
	running = false
	car.freeze = true
	car.set_physics_process(false)
	hud.set_driving_enabled(false)
	hud.show_overlay("pause")
	car.set_controls(0.0, 0.0, 0.0)


func restart_run() -> void:
	_paused_velocity = Vector3.ZERO
	_paused_angular_velocity = Vector3.ZERO
	car.reset_to(track.get_spawn_transform())
	lap_time = 0.0
	lap = 1
	completed_laps = 0
	_next_checkpoint = 0
	_last_progress = track.progress_at(car.global_position)
	_last_speed = 0.0
	_acceleration = 0.0
	_impact_offset = Vector3.ZERO
	_impact_strength = 0.0
	_camera_initialized = false
	start_run()


func switch_view() -> void:
	camera_mode = 1 - camera_mode
	_camera_initialized = false
	hud.set_view_label("FIRST PERSON" if camera_mode == 0 else "CHASE CAM")


func _calibrate() -> void:
	controls.calibrate()
	hud.show_message("WHEEL CENTRED")


func _cycle_paint() -> void:
	_paint_index = (_paint_index + 1) % PAINTS.size()
	car.set_paint(PAINTS[_paint_index])


func _on_collision(impact: float, direction: Vector3) -> void:
	if not running or impact < 0.7:
		return
	_impact_offset += direction * clampf(impact * 0.014, 0.0, 0.28)
	_impact_strength = maxf(_impact_strength, clampf(impact / 12.0, 0.0, 1.0))
	audio.play_impact(impact)
	if impact > 7.0:
		hud.show_message("OUCH", 0.7)


func _complete_lap() -> void:
	completed_laps += 1
	if best_lap <= 0.0 or lap_time < best_lap:
		best_lap = lap_time
		_record.set_value("circuit_01", "best_lap_seconds", best_lap)
		_record.set_value("circuit_01", "vehicle_id", "pickup")
		var error := _record.save(record_path)
		assert(error == OK, "Could not save circuit record: %s" % error_string(error))
		hud.show_message("NEW BEST", 3.0)
	else:
		hud.show_message("LAP COMPLETE", 2.0)
	lap += 1
	lap_time = 0.0
	_next_checkpoint = 0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ENTER:
			if not running:
				start_run()
		KEY_ESCAPE, KEY_P:
			toggle_pause()
		KEY_C:
			switch_view()
		KEY_R:
			restart_run()
		KEY_T:
			_calibrate()
		KEY_M:
			_motion_scale = 1.0 - _motion_scale
