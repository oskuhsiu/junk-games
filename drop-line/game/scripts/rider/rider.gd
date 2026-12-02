extends Node3D

signal repositioned
signal phase_changed(phase: StringName)
signal respawned(distance_m: float)
signal course_finished
signal rock_launched
signal rock_struck(strength: float)
signal landed(drop_m: float, downward_speed_mps: float, strength: float)
signal wall_struck(strength: float)

const Course := preload("res://scripts/world/course.gd")
const Landscape := preload("res://scripts/world/landscape.gd")
const RiderModel := preload("res://scripts/rider/rider_model.gd")

enum Phase { ROAD, CREST, FREEFALL, FINISH }

const PHASE_NAMES: Array[StringName] = [&"riding", &"airtime", &"freefall", &"finish"]
const GRAVITY := 9.81
const FALL_DURATION := 3.2
const START_SPEED := 65.0 / 3.6
const MAX_SPEED := 51.0
const WHEEL_CLEARANCE := 0.024
const TILT_DEADZONE := deg_to_rad(1.5)
const MAX_TILT := deg_to_rad(32.0)

@onready var model: RiderModel = $Model

var course: Course
var landscape: Landscape
var phase := Phase.ROAD
var distance_m := 0.0
var lateral_m := 0.0
var velocity := Vector3.ZERO
var speed_mps := START_SPEED
var steer := 0.0
var tuck := 0.0
var slide := 0.0
var edge_danger := 0.0
var shoulder_grit := 0.0
var fall_time_s := -1.0
var airtime_s := 0.0
var airborne_s := 0.0
var launch_rock_hits := 0
var rock_airborne := false
var takeoff_impact := 0.0
var landing_impact := 0.0
var last_landing_drop_m := 0.0
var last_landing_speed_mps := 0.0
var last_landing_lateral_impulse_mps := 0.0
var landing_wobble := 0.0
var fall_side := 0
var laps := 0
var respawns := 0
var road_frame := Transform3D.IDENTITY

var _lateral_speed := 0.0
var _ground_speed := START_SPEED
var _finish_time := 0.0
var _landing_cooldown := 0.0
var _air_apex_y := 0.0
var _landing_side := 1.0
var _landing_drift_mps := 0.0
var _landing_age_s := 0.0
var _landing_wobble_strength := 0.0
var _air_speed := START_SPEED
var _use_override := false
var _override := Vector3.ZERO
var _hit_rocks: Dictionary[int, bool] = {}
var _respawn_pending := false
var _uses_tilt := OS.has_feature("mobile")
var _tilt_centered := false
var _neutral_tilt := 0.0

func setup(route: Course, terrain: Landscape) -> void:
	course = route
	landscape = terrain
	_place(0.0, START_SPEED)
	for instance in model.find_children("*", "GeometryInstance3D", true, false):
		instance.layers = 2

func set_input_override(steer_axis: float = 0.0, tuck_amount: float = 0.0, slide_amount: float = 0.0) -> void:
	_override = Vector3(clampf(steer_axis, -1.0, 1.0), clampf(tuck_amount, 0.0, 1.0), clampf(slide_amount, 0.0, 1.0))
	_use_override = true

func clear_input_override() -> void:
	_use_override = false

func recenter_tilt() -> void:
	_tilt_centered = false

func place_on_stage(route: Course, terrain: Landscape, at_distance_m: float, at_speed_kmh: float, new_run: bool = false) -> void:
	course = route
	landscape = terrain
	if new_run:
		laps = 0
		respawns = 0
	_place(clampf(at_distance_m, 0.0, course.length), clampf(at_speed_kmh / 3.6, 0.0, MAX_SPEED))

func get_run_state() -> Dictionary:
	return {
		"phase": PHASE_NAMES[phase],
		"distance_m": distance_m,
		"course_length_m": course.length,
		"progress": clampf(distance_m / course.length, 0.0, 1.0),
		"lateral_m": lateral_m,
		"half_width_m": course.half_width_at(distance_m),
		"left_edge_m": course.edge_at(distance_m, -1.0),
		"right_edge_m": course.edge_at(distance_m, 1.0),
		"speed_kmh": speed_mps * 3.6,
		"altitude_m": position.y,
		"drop_m": maxf(0.0, course.frame_at(0.0).origin.y - position.y),
		"fall_time_s": fall_time_s,
		"airtime_s": airtime_s,
		"airborne_s": airborne_s,
		"launch_rock_hits": launch_rock_hits,
		"rock_airborne": rock_airborne,
		"takeoff_impact": takeoff_impact,
		"landing_impact": landing_impact,
		"last_landing_drop_m": last_landing_drop_m,
		"last_landing_speed_mps": last_landing_speed_mps,
		"landing_compression_m": model.landing_compression_m,
		"landing_rebound_m": model.landing_rebound_m,
		"last_landing_lateral_impulse_mps": last_landing_lateral_impulse_mps,
		"landing_wobble": landing_wobble,
		"fall_side": fall_side,
		"position": global_position,
		"velocity": velocity,
		"steer": steer,
		"tuck": tuck,
		"slide": slide,
		"shoulder_grit": shoulder_grit,
		"laps": laps,
		"respawns": respawns
	}

func _steering_input() -> float:
	var keyboard := Input.get_axis(&"carve_left", &"carve_right")
	if not _uses_tilt or not is_zero_approx(keyboard):
		return keyboard
	var gravity := Input.get_gravity()
	if gravity.length_squared() <= 1.0:
		gravity = Input.get_accelerometer()
	var down := Vector2(gravity.x, -gravity.y)
	if down.length_squared() <= maxf(1.0, gravity.length_squared() * 0.18 * 0.18):
		return 0.0
	var angle := atan2(down.x, down.y)
	if not _tilt_centered:
		_neutral_tilt = angle
		_tilt_centered = true
	var offset := angle_difference(_neutral_tilt, angle)
	var strength := clampf((absf(offset) - TILT_DEADZONE) / (MAX_TILT - TILT_DEADZONE), 0.0, 1.0)
	return signf(offset) * strength

func _physics_process(delta: float) -> void:
	var input := _override if _use_override else Vector3(
		_steering_input(),
		maxf(Input.get_action_strength(&"tuck"), Input.get_action_strength(&"touch_tuck")),
		maxf(Input.get_action_strength(&"slide"), Input.get_action_strength(&"touch_slide"))
	)
	steer = lerpf(steer, input.x, 1.0 - exp(-delta * 16.0))
	tuck = lerpf(tuck, input.y * (1.0 - input.z), 1.0 - exp(-delta * 8.5))
	slide = lerpf(slide, input.z, 1.0 - exp(-delta * 10.0))
	_landing_cooldown = maxf(0.0, _landing_cooldown - delta)
	takeoff_impact = maxf(0.0, takeoff_impact - delta * 5.0)
	landing_impact = maxf(0.0, landing_impact - delta * 3.0)
	_landing_age_s += delta
	_landing_drift_mps *= exp(-delta * 4.0)
	_landing_wobble_strength *= exp(-delta * 4.6)
	landing_wobble = _landing_side * _landing_wobble_strength * cos(_landing_age_s * 19.0)
	shoulder_grit = 0.0

	match phase:
		Phase.ROAD:
			_step_road(delta)
		Phase.CREST:
			_step_crest(delta)
		Phase.FREEFALL:
			_step_fall(delta)
		Phase.FINISH:
			_step_finish(delta)

	var apex := course.frame_at(distance_m + 5.0 + speed_mps * 0.39).origin
	var apex_yaw := global_basis.x.dot(global_position.direction_to(apex))
	var crest_load := 0.0
	if phase == Phase.ROAD:
		var approach := maxf(4.0, speed_mps * 0.21)
		var grade_change := course.frame_at(distance_m + approach).basis.z.y - road_frame.basis.z.y
		var unloading := grade_change * speed_mps * speed_mps / approach
		crest_load = smoothstep(GRAVITY * 0.70, GRAVITY * 2.25, unloading)
	model.update_pose(delta, speed_mps, steer, tuck, slide, phase == Phase.CREST,
		fall_time_s, edge_danger, fall_side, apex_yaw, crest_load)
	model.rotation.z = landing_wobble * 0.12
	model.rotation.y = landing_wobble * 0.07
	_update_contact_shadow()

func _step_road(delta: float) -> void:
	var width := course.half_width_at(distance_m)
	var side := signf(lateral_m)
	var edge := course.edge_at(distance_m, side)
	var grit := smoothstep(width - 0.08, edge + 0.8, absf(lateral_m))
	var drive := road_frame.basis.z.y * GRAVITY * 1.55
	var drag := lerpf(0.0024, 0.00066, tuck) * _ground_speed * _ground_speed
	var brake := slide * (9.3 + _ground_speed * 0.12)
	_ground_speed = clampf(_ground_speed + (drive - drag - brake - 0.21 - grit * 2.2 - absf(steer) * 0.44) * delta, 2.0, MAX_SPEED)

	var pace := smoothstep(10.0, 47.0, _ground_speed)
	var steer_authority := lerpf(3.5, 5.8, pace) * minf(1.0, width / 1.6) * smoothstep(0.0, 12.0, _ground_speed)
	var balance := -lateral_m * (2.4 - 2.1 * absf(steer))
	var bend := course.frame_at(distance_m - 7.0).basis.z - course.frame_at(distance_m + 7.0).basis.z
	var turn_load := bend.dot(road_frame.basis.x) * _ground_speed * _ground_speed / 14.0
	var bank_pull := -road_frame.basis.x.y * GRAVITY
	var slip := 2.0 * tanh((bank_pull - turn_load) / 32.0) * (0.76 + 0.24 * tuck) * (1.0 - absf(steer) * 0.78) * (1.0 - slide * 0.4)
	var target_lateral := steer * steer_authority * (1.0 + slide * 0.17) + balance + slip + _landing_drift_mps
	if absf(lateral_m) > edge and course.wall_at(distance_m, side) > 0.88:
		target_lateral = lerpf(target_lateral, -side * 4.6, smoothstep(0.0, 1.22, absf(lateral_m) - edge))
	_lateral_speed = lerpf(_lateral_speed, target_lateral, 1.0 - exp(-delta * lerpf(15.0, 8.8, slide)))

	var advance := sqrt(maxf(0.0, _ground_speed * _ground_speed - _lateral_speed * _lateral_speed))
	var next_distance := distance_m + advance * delta
	var next_lateral := lateral_m + _lateral_speed * delta
	var next_frame := course.frame_at(next_distance)
	var next_point := _surface_at(next_frame, next_distance, next_lateral)
	var contact_velocity := (next_point - global_position) / delta
	if not _supported(next_distance, next_frame, next_lateral):
		velocity = -road_frame.basis.z * advance + road_frame.basis.x * _lateral_speed
		distance_m = next_distance
		lateral_m = next_lateral
		road_frame = next_frame
		_begin_fall(next_lateral)
		_step_fall(delta)
		return

	var segment := Vector2(next_distance - distance_m, next_lateral - lateral_m)
	for index in course.rocks.size():
		var rock: Dictionary = course.rocks[index]
		if _hit_rocks.has(index) or float(rock.distance_m) + float(rock.half_length_m) + 0.42 < distance_m:
			continue
		if float(rock.distance_m) - float(rock.half_length_m) - 0.42 > next_distance:
			break
		var radii := Vector2(float(rock.half_length_m) + 0.42, float(rock.half_width_m) + 0.17)
		var offset := Vector2(distance_m - float(rock.distance_m), lateral_m - float(rock.lateral_m)) / radii
		var sweep := segment / radii
		var quadratic := sweep.length_squared()
		var projection := offset.dot(sweep)
		var outside := offset.length_squared() - 1.0
		var discriminant := projection * projection - quadratic * outside
		if discriminant < 0.0 or is_zero_approx(quadratic):
			continue
		var contact := 0.0 if outside <= 0.0 else (-projection - sqrt(discriminant)) / quadratic
		if contact < 0.0 or contact > 1.0:
			continue
		var impact_lateral := lerpf(lateral_m, next_lateral, contact)
		var impact := clampf((impact_lateral - float(rock.lateral_m)) / radii.y, -1.0, 1.0)
		_hit_rocks[index] = true
		launch_rock_hits += 1
		rock_airborne = true
		takeoff_impact = clampf(0.56 + float(rock.height_m) * 0.42 + absf(impact) * 0.12, 0.0, 1.0)
		_air_apex_y = global_position.y
		_landing_side = signf(impact) if absf(impact) > 0.08 else (-1.0 if index % 2 == 0 else 1.0)
		_air_speed = advance
		airtime_s = 0.0
		airborne_s = 0.0
		_lateral_speed += impact * 1.65
		velocity = -road_frame.basis.z * advance + road_frame.basis.x * _lateral_speed
		velocity.y = maxf(velocity.y + 13.0 + float(rock.height_m) * 7.0, 3.4 + float(rock.height_m) * 2.8)
		_change_phase(Phase.CREST)
		model.rock_kick(impact)
		rock_launched.emit()
		rock_struck.emit(lerpf(1.0, 0.28, smoothstep(0.25, 0.88, absf(impact))))
		_step_crest(delta)
		return

	var pitch_change := course.frame_at(next_distance + 1.5).basis.z.y - course.frame_at(distance_m - 1.5).basis.z.y
	var pull_away := pitch_change * _ground_speed * _ground_speed / (next_distance - distance_m + 3.0)
	if _landing_cooldown <= 0.0 and pull_away > GRAVITY * next_frame.basis.y.y * 1.12 and course.is_crest_vista(next_distance):
		velocity = -road_frame.basis.z * advance + road_frame.basis.x * _lateral_speed
		airtime_s = 0.0
		airborne_s = 0.0
		rock_airborne = false
		_air_apex_y = global_position.y
		var lean := _lateral_speed - road_frame.basis.x.y * 3.0
		_landing_side = signf(lean) if absf(lean) > 0.08 else (-1.0 if int(distance_m / 17.0) % 2 == 0 else 1.0)
		_air_speed = advance
		_change_phase(Phase.CREST)
		_step_crest(delta)
		return

	distance_m = next_distance
	lateral_m = next_lateral
	road_frame = next_frame
	velocity = contact_velocity
	speed_mps = lerpf(speed_mps, _ground_speed, 1.0 - exp(-delta * 15.0))
	edge_danger = smoothstep(edge * 0.66, edge, absf(lateral_m))
	var next_width := course.half_width_at(next_distance)
	shoulder_grit = smoothstep(next_width - 0.26, next_width + 0.15, absf(next_lateral))
	_set_board_transform(next_point, contact_velocity, next_frame.basis.y)
	if distance_m >= course.gate_at(Course.STAGE_COUNT):
		_finish_course()

func _step_crest(delta: float) -> void:
	var support := course.edge_at(distance_m, signf(lateral_m))
	var lane_pull := -lateral_m * 1.25 * (1.0 - smoothstep(support * 0.65, support, absf(lateral_m)))
	_lateral_speed = lerpf(_lateral_speed, steer * 4.2 + lane_pull, 1.0 - exp(-delta * 3.2))
	var next_distance := distance_m + _air_speed * delta
	var next_frame := course.frame_at(next_distance)
	var next_lateral := lateral_m + _lateral_speed * delta
	var gravity := 35.0 if rock_airborne else GRAVITY
	var location := next_frame * Vector3(next_lateral, WHEEL_CLEARANCE, 0.0)
	location.y = global_position.y + (velocity.y - gravity * delta * 0.5) * delta
	_air_apex_y = maxf(_air_apex_y, maxf(global_position.y, location.y))
	velocity = Vector3((location.x - global_position.x) / delta, velocity.y - gravity * delta, (location.z - global_position.z) / delta)
	var point := _surface_at(next_frame, next_distance, next_lateral)
	distance_m = next_distance
	lateral_m = next_lateral
	road_frame = next_frame
	airtime_s += delta
	airborne_s += delta
	speed_mps = velocity.length()
	edge_danger = smoothstep(support * 0.65, support, absf(lateral_m))

	if not _supported(next_distance, next_frame, next_lateral) and (location.y <= point.y or absf(next_lateral) > support + 0.47):
		_begin_fall(next_lateral)
		_set_board_transform(location, Vector3(velocity.x, 0.0, velocity.z), Vector3.UP)
	elif location.y <= point.y and airtime_s > 0.10:
		last_landing_drop_m = maxf(0.0, _air_apex_y - point.y)
		last_landing_speed_mps = maxf(0.0, -velocity.y)
		landing_impact = lerpf(0.035, 1.0, smoothstep(0.18, 16.0, last_landing_drop_m))
		var deflection := smoothstep(0.65, 12.0, last_landing_drop_m)
		last_landing_lateral_impulse_mps = _landing_side * deflection * 3.0
		_landing_drift_mps = last_landing_lateral_impulse_mps * 0.55
		_landing_age_s = 0.0
		_landing_wobble_strength = deflection
		landing_wobble = _landing_side * deflection
		_ground_speed = clampf(speed_mps, 2.0, MAX_SPEED)
		_lateral_speed = velocity.dot(next_frame.basis.x) * 0.65 + last_landing_lateral_impulse_mps
		velocity = -next_frame.basis.z * _ground_speed
		_landing_cooldown = 0.32
		rock_airborne = false
		airborne_s = 0.0
		_change_phase(Phase.ROAD)
		_set_board_transform(point, velocity, next_frame.basis.y)
		model.land(landing_impact)
		landed.emit(last_landing_drop_m, last_landing_speed_mps, landing_impact)
	else:
		var board_heading := (-next_frame.basis.z * speed_mps).lerp(velocity, 0.40)
		_set_board_transform(location, board_heading, next_frame.basis.y)
	if phase != Phase.FREEFALL and distance_m >= course.gate_at(Course.STAGE_COUNT):
		_finish_course()

func _finish_course() -> void:
	_finish_time = 0.0
	rock_airborne = false
	_landing_drift_mps = 0.0
	_landing_wobble_strength = 0.0
	landing_wobble = 0.0
	airborne_s = 0.0
	laps += 1
	_change_phase(Phase.FINISH)
	course_finished.emit()

func _begin_fall(side: float) -> void:
	fall_time_s = 0.0
	fall_side = -1 if side < 0.0 else 1
	rock_airborne = false
	_landing_drift_mps = 0.0
	_landing_wobble_strength = 0.0
	landing_wobble = 0.0
	var outward := (road_frame.basis.x * Vector3(1.0, 0.0, 1.0)).normalized() * fall_side
	var escape_speed := lerpf(13.5, 31.5, smoothstep(9.0, 48.0, speed_mps))
	velocity += outward * maxf(0.0, escape_speed - velocity.dot(outward))
	_change_phase(Phase.FREEFALL)

func _step_fall(delta: float) -> void:
	if _respawn_pending:
		return
	fall_time_s = minf(fall_time_s + delta, FALL_DURATION)
	airborne_s += delta
	var location := global_position + (velocity + Vector3.DOWN * GRAVITY * delta * 0.5) * delta
	velocity.y -= GRAVITY * delta
	var ray := PhysicsRayQueryParameters3D.create(global_position, location, Landscape.RIM_COLLISION_MASK)
	ray.hit_back_faces = false
	var contact := get_world_3d().direct_space_state.intersect_ray(ray)
	if not contact.is_empty():
		var normal: Vector3 = contact["normal"]
		var rock: Vector3 = contact["position"]
		location = rock + normal * 0.46
		var horizontal_normal := Vector3(normal.x, 0.0, normal.z)
		var face_grade := horizontal_normal.length_squared()
		var into_rock := minf(velocity.dot(normal), 0.0)
		var strike := smoothstep(1.5, 19.0, -into_rock)
		if face_grade > 0.25:
			velocity -= horizontal_normal * into_rock * (1.12 / face_grade)
		else:
			velocity = velocity.slide(normal) * 0.82
		if strike > 0.0:
			wall_struck.emit(strike)
	speed_mps = velocity.length()
	edge_danger = 1.0
	var heading := Vector3(velocity.x, 0.0, velocity.z)
	_set_board_transform(location, heading, Vector3.UP)
	if fall_time_s >= FALL_DURATION - 0.000001:
		fall_time_s = FALL_DURATION
		_respawn_pending = true
		respawns += 1
		respawned.emit(0.0)

func _step_finish(delta: float) -> void:
	_finish_time += delta
	var rate := move_toward(_ground_speed, 0.0, _finish_time * 62.0)
	distance_m = minf(distance_m + rate * delta, course.length + Course.RUNOUT - 0.45)
	lateral_m = move_toward(lateral_m, 0.0, delta * 2.5)
	road_frame = course.frame_at(distance_m)
	velocity = -road_frame.basis.z * rate
	speed_mps = rate
	_set_board_transform(_surface_at(road_frame, distance_m, lateral_m), velocity, road_frame.basis.y)

func _supported(distance: float, sample: Transform3D, offset: float) -> bool:
	var side := signf(offset)
	var lip := course.edge_at(distance, side)
	if absf(offset) <= lip:
		return true
	if course.wall_at(distance, side) < 0.72:
		return false
	var shoulder := landscape.shoulder_point(distance, side, 0.55)
	return shoulder.y >= (sample * Vector3(lip, 0, 0)).y - 0.12

func _surface_at(sample: Transform3D, distance: float, offset: float) -> Vector3:
	var point := sample * Vector3(offset, WHEEL_CLEARANCE, 0)
	var width := course.half_width_at(distance)
	if absf(offset) > width:
		var side := signf(offset)
		var beyond := absf(offset) - course.edge_at(distance, side)
		if beyond <= 0.0 or _supported(distance, sample, offset):
			point = landscape.shoulder_point(distance, side, beyond) + sample.basis.y * WHEEL_CLEARANCE
	return point

func _set_board_transform(location: Vector3, direction: Vector3, normal: Vector3) -> void:
	var forward := direction.slide(normal).normalized()
	if forward.length_squared() < 0.5:
		forward = -road_frame.basis.z
	var right := forward.cross(normal).normalized()
	global_transform = Transform3D(Basis(right, right.cross(forward).normalized(), -forward), location)

func _update_contact_shadow() -> void:
	if phase == Phase.FREEFALL or (phase == Phase.CREST and not _supported(distance_m, road_frame, lateral_m)):
		model.set_contact_shadow(Transform3D.IDENTITY, -1.0)
		return
	var surface := global_transform
	if phase == Phase.CREST:
		surface = Transform3D(road_frame.basis, _surface_at(road_frame, distance_m, lateral_m))
	var height := maxf(0.0, (global_position - surface.origin).dot(surface.basis.y))
	surface.origin -= surface.basis.y * (WHEEL_CLEARANCE - 0.012)
	model.set_contact_shadow(surface, height)

func _place(distance: float, speed: float) -> void:
	distance_m = distance
	road_frame = course.frame_at(distance)
	lateral_m = 0.0
	_lateral_speed = 0.0
	_ground_speed = speed
	speed_mps = speed
	velocity = -road_frame.basis.z * speed
	fall_time_s = -1.0
	airtime_s = 0.0
	airborne_s = 0.0
	launch_rock_hits = 0
	rock_airborne = false
	takeoff_impact = 0.0
	landing_impact = 0.0
	last_landing_drop_m = 0.0
	last_landing_speed_mps = 0.0
	last_landing_lateral_impulse_mps = 0.0
	landing_wobble = 0.0
	_air_apex_y = 0.0
	_landing_side = 1.0
	_landing_drift_mps = 0.0
	_landing_age_s = 0.0
	_landing_wobble_strength = 0.0
	model.rotation = Vector3.ZERO
	_hit_rocks.clear()
	_respawn_pending = false
	fall_side = 0
	edge_danger = 0.0
	shoulder_grit = 0.0
	steer = 0.0
	tuck = 0.0
	slide = 0.0
	_landing_cooldown = 0.32
	_change_phase(Phase.ROAD)
	global_transform = Transform3D(road_frame.basis, road_frame.origin + road_frame.basis.y * WHEEL_CLEARANCE)
	reset_physics_interpolation()
	model.reset_pose()
	_update_contact_shadow()
	repositioned.emit()

func _change_phase(next_phase: Phase) -> void:
	if phase != next_phase:
		phase = next_phase
		phase_changed.emit(PHASE_NAMES[phase])
