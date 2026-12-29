extends Node3D

signal ground_impact
signal attack_impact(strength: float, cue: StringName)
signal cannon_fired
signal bomb_dropped

enum Phase { AIRBORNE, LANDING, DRIVING, TAKEOFF }

const Crash = preload("res://scripts/flight_crash.gd")
const Landmarks = preload("res://scripts/flight_landmarks.gd")
const Layout = preload("res://scripts/port_alder_layout.gd")
const PortAlder = preload("res://scripts/port_alder.gd")
const BirdVisual = preload("res://assets/birds/bird_visual.gd")
const Weapons = preload("res://scripts/flight_weapons.gd")
const AIR_START := Vector3(-32.0, 54.0, 194.0)
const AIRSPEED := PortAlder.FLIGHT_VEHICLE_AIRSPEED
const BIRD_AIRSPEED := PortAlder.FLIGHT_BIRD_AIRSPEED
const FULL_BANK := deg_to_rad(42.0)
const FULL_PITCH := deg_to_rad(34.0)
const TURN_RATE := deg_to_rad(42.0)
const CRASH_DURATION := 1.15
const TABLETOP_Z := -cos(deg_to_rad(35.0))
const APPROACH_HEIGHT := 24.0
const LANDING_DECELERATION := 13.0
const LANDING_SINK_ACCELERATION := 13.0
const LANDING_SPEED_MARGIN := 3.0
const THROTTLE_ACTIONS: Array[StringName] = [&"accelerate", &"accelerate_fast", &"accelerate_max"]
const SWEEP_MARGIN := 0.02
const OBSTACLE_RELEASE := 0.15
const HEAVY_VEHICLE_MASS := 2500.0

var controls: MotionControls
var world: PortAlder
var vehicle: ArcadeCar
var bird: BirdVisual
var phase := Phase.AIRBORNE
var airspeed: float
var camera: Camera3D
var plane: CharacterBody3D
var landmarks: Landmarks
var paused := false
var crashed := false
var motion_scale := 1.0:
	set(value):
		motion_scale = value
		if is_zero_approx(value):
			_reset_camera_kick()
var effect_intensity := 1.0:
	set(value):
		effect_intensity = value
		if _weapons != null:
			_weapons.effect_intensity = value
		if crashed:
			_update_crash_visual()
var opposite_bottom: bool:
	get:
		return _tabletop_edge if _tabletop and not _driving else controls.opposite_bottom

var _burst: Crash
var _visual: Node3D
var _chase_scale: float
var _neutral_grip := Vector2.ZERO
var _has_neutral := false
var _tabletop := false
var _tabletop_edge := false
var _down := Vector3.ZERO
var _road_tabletop := false
var _road_tabletop_trim := 0.0
var _heading := 0.0
var _pitch := 0.0
var _bank := 0.0
var _crash_time := 0.0
var _camera_target := Vector3.ZERO
var _garage_pose: Transform3D
var _flight_mask: int
var _flight_exclusions: Array[RID] = []
var _velocity := Vector3.ZERO
var _altitude: float
var _recovering := false
var _landing_ready := false
var _landing_touchdown_pending := false
var _dive_time := 0.0
var _driving := false
var _road_staged := false
var _support_time := 0.0
var _road_takeoff_ready := false
var _takeoff_time := 0.0
var _climb_time := 0.0
var _lift_failed := false
var _blocked_throttle: Array[StringName] = []
var _obstacle_contacts: Dictionary = {}
var _weapons: Weapons
var _attack_held := false
var _attack_queued := false
var _camera_kick_dir := Vector3.ZERO
var _camera_kick_amp := 0.0
var _camera_kick_age := 0.0
var _camera_kick_duration := 0.08


func _build_airframe() -> void:
	plane = CharacterBody3D.new()
	plane.name = "Bird" if bird != null else "Airplane"
	plane.collision_layer = 0
	add_child(plane)
	_flight_mask = plane.collision_mask
	_flight_exclusions.append(plane.get_rid())
	if bird != null:
		plane.add_child(bird)
		_visual = bird
		_chase_scale = bird.wingspan / 7.5
		var body := CapsuleShape3D.new()
		body.radius = bird.wingspan * 0.08
		body.height = bird.wingspan * 0.43
		var hull := CollisionShape3D.new()
		hull.shape = body
		hull.rotation.x = PI * 0.5
		plane.add_child(hull)
	else:
		_garage_pose = vehicle.global_transform
		_flight_exclusions.append(vehicle.get_rid())
		vehicle.end_flight_drive()
		for hull in vehicle.make_flight_hulls():
			plane.add_child(hull)
		vehicle.model.reparent(plane, false)
		_visual = vehicle.model
		_chase_scale = vehicle.chase_scale


func _ready() -> void:
	_build_airframe()
	if vehicle != null:
		_weapons = Weapons.new()
		_weapons.name = "FlightWeapons"
		_weapons.world = world
		_weapons.muzzle_anchor = plane
		_weapons.effect_intensity = effect_intensity
		_weapons.collision_mask = _flight_mask
		_weapons.exclusions = _flight_exclusions
		_weapons.impact.connect(attack_impact.emit)
		_weapons.cannon_fired.connect(cannon_fired.emit)
		_weapons.bomb_dropped.connect(bomb_dropped.emit)
		_weapons.weapon_feedback.connect(_on_weapon_feedback)
		add_child(_weapons)
		vehicle.collision_event.connect(_on_vehicle_collision)
	_burst = Crash.new()
	_burst.name = "CrashBurst"
	if bird != null:
		_burst.scale = Vector3.ONE * _chase_scale
	plane.add_child(_burst)
	if world.flight_show_landmarks():
		landmarks = Landmarks.new()
		landmarks.name = "FlightLandmarks"
		landmarks.configure(world.flight_bounds(), world.flight_landmark_altitude())
		add_child(landmarks)
	camera = Camera3D.new()
	camera.name = "FlightCamera"
	camera.fov = 66.0
	camera.near = 0.12
	camera.far = 2200.0
	add_child(camera)
	camera.make_current()
	calibrate()
	restart()


func release_vehicle() -> void:
	if vehicle != null:
		if vehicle.collision_event.is_connected(_on_vehicle_collision):
			vehicle.collision_event.disconnect(_on_vehicle_collision)
		vehicle.end_flight_drive()
		if vehicle.model.get_parent() == plane:
			vehicle.model.reparent(vehicle, false)
		vehicle.model.show()
		vehicle.reset_to(_garage_pose)


func uses_road_controls() -> bool:
	return _driving


func altitude() -> float:
	return plane.position.y if bird != null else _altitude


func can_land() -> bool:
	return phase == Phase.AIRBORNE and not paused and not crashed and _landing_ready


func attack_label() -> String:
	if not _can_attack():
		return ""
	return "DROP BOMB" if vehicle.mass >= HEAVY_VEHICLE_MASS else "CANNON"


func _can_attack() -> bool:
	return vehicle != null and phase == Phase.AIRBORNE and not paused and not crashed


func set_attack_held(held: bool) -> void:
	_attack_held = held and _can_attack()
	_attack_queued = _attack_queued or _attack_held


func request_landing() -> void:
	if can_land():
		phase = Phase.LANDING
		_landing_ready = false
		_dive_time = 0.0


func takeoff_label() -> String:
	if phase != Phase.DRIVING or crashed:
		return ""
	return "BOOST TAKE OFF" if vehicle.flight_profile.boost else "TAKE OFF"


func can_takeoff() -> bool:
	return phase == Phase.DRIVING and not paused and not crashed and _road_takeoff_ready and not Input.is_action_pressed(&"brake") and not Input.is_action_pressed(&"reverse")


func request_takeoff() -> void:
	if can_takeoff():
		phase = Phase.TAKEOFF
		_takeoff_time = 0.0


func _pilot_input(delta: float) -> Vector2:
	var previous_edge := opposite_bottom
	var gravity := controls.sample(delta)
	if not controls.device_active:
		if OS.has_feature("mobile"):
			return Vector2.ZERO
		for index in range(_blocked_throttle.size() - 1, -1, -1):
			if not Input.is_action_pressed(_blocked_throttle[index]):
				_blocked_throttle.remove_at(index)
		var pitch_input := controls.throttle
		if pitch_input > 0.0 and not _blocked_throttle.is_empty():
			pitch_input = 0.0
			for action in THROTTLE_ACTIONS:
				if not _blocked_throttle.has(action):
					pitch_input = maxf(pitch_input, Input.get_action_strength(action))
		return Vector2(controls.steering, clampf(pitch_input - controls.brake, -1.0, 1.0))
	_down = gravity.normalized()
	if not _has_neutral:
		_tabletop = _down.z <= TABLETOP_Z
		_tabletop_edge = previous_edge
	var grip: Vector2
	if _tabletop:
		var direction := -1.0 if _tabletop_edge else 1.0
		grip = Vector2(_tabletop_tilt(), atan2(-direction * _down.y, -_down.z))
	else:
		var bottom_angle := PI if controls.opposite_bottom else 0.0
		grip = Vector2(angle_difference(bottom_angle, -controls.visual_roll), asin(clampf(_down.z, -1.0, 1.0)))
	if not _has_neutral:
		_neutral_grip = grip
		_has_neutral = true
	return Vector2(
		_tilt_input(angle_difference(_neutral_grip.x, grip.x), deg_to_rad(27.0)),
		_tilt_input(grip.y - _neutral_grip.y, deg_to_rad(21.0))
	)


func _tilt_input(angle: float, full_angle: float) -> float:
	var dead_zone := deg_to_rad(2.0)
	return signf(angle) * clampf((absf(angle) - dead_zone) / (full_angle - dead_zone), 0.0, 1.0)


func _tabletop_tilt() -> float:
	return atan2(-_down.x if _tabletop_edge else _down.x, -_down.z)


func _apply_tabletop_steering() -> void:
	controls.opposite_bottom = _tabletop_edge
	controls.visual_roll = PI if _tabletop_edge else 0.0
	var relative := angle_difference(_road_tabletop_trim, _tabletop_tilt())
	controls.steering = controls.steering_for_angle(relative, controls.steering_sensitivity, controls.steering_deadzone)


func _physics_process(delta: float) -> void:
	var stick := Vector2.ZERO
	if _driving:
		var gravity := controls.sample(delta)
		if controls.device_active:
			_down = gravity.normalized()
			_road_tabletop = _road_tabletop and _down.z <= TABLETOP_Z
			if _road_tabletop:
				_apply_tabletop_steering()
	else:
		stick = _pilot_input(delta)
	if paused:
		_aim_camera()
		return
	_step_camera_kick(delta)
	var attack_pressed := _attack_queued
	_attack_queued = false
	if _weapons != null:
		_weapons.advance(delta)
	if crashed:
		_crash_time += delta
		if _crash_time >= CRASH_DURATION:
			restart()
		else:
			if _burst.visible:
				_burst.set_progress(_crash_time / CRASH_DURATION)
			_aim_camera()
		return
	if bird != null:
		_steer(stick.y * FULL_PITCH, -stick.x * FULL_BANK, delta)
		if plane.move_and_collide(-plane.basis.z * airspeed * delta, false, SWEEP_MARGIN, true) != null:
			_crash()
			return
		bird.advance_flight(delta, _pitch / FULL_PITCH)
	elif _driving:
		_drive(delta)
	else:
		_fly(stick, delta)
		if not _driving and not crashed:
			vehicle.advance_flight_visual(delta)
	if crashed:
		return
	_wrap_airspace()
	if _can_attack():
		var bomb := vehicle.mass >= HEAVY_VEHICLE_MASS
		var tapped := attack_pressed or Input.is_action_just_pressed(&"flight_attack")
		if tapped or (not bomb and (_attack_held or Input.is_action_pressed(&"flight_attack"))):
			_weapons.fire(plane.global_transform, _velocity, bomb)
	if landmarks != null:
		landmarks.update_near(vehicle.position if _driving else plane.position)
	_chase_camera(true)


func _wrap_airspace() -> void:
	if not _driving and world.flight_wrap_bounds():
		var bounds := world.flight_bounds()
		if not bounds.has_point(Vector2(plane.position.x, plane.position.z)):
			plane.position = Vector3(
				wrapf(plane.position.x, bounds.position.x, bounds.end.x),
				plane.position.y,
				wrapf(plane.position.z, bounds.position.y, bounds.end.y)
			)


func _steer(pitch: float, bank: float, delta: float) -> void:
	var blend := 1.0 - exp(-4.6 * delta)
	_bank = lerpf(_bank, bank, blend)
	_pitch = lerpf(_pitch, pitch, blend)
	_heading = wrapf(_heading + TURN_RATE * _bank / FULL_BANK * delta, -PI, PI)
	plane.rotation = Vector3(_pitch, _heading, _bank)


func _fly(stick: Vector2, delta: float) -> void:
	var previous_basis := plane.global_basis
	var centre := plane.global_position
	var below := Vector3(centre.x, -12.0, centre.z)
	var surface := _ground_ray(centre + Vector3.UP, below, _flight_mask)
	var altitude_surface := surface
	if not surface.is_empty() and not surface.collider.is_in_group(&"driving_terrain") and not surface.collider.is_in_group(&"flight_water"):
		altitude_surface = _ground_ray(centre + Vector3.UP, below, Layout.FLIGHT_SURFACE_MASK)
	_altitude = maxf(0.0, centre.y - float(altitude_surface.position.y)) if not altitude_surface.is_empty() else maxf(0.0, centre.y)
	for id in _obstacle_contacts.keys():
		_obstacle_contacts[id] -= delta
		if _obstacle_contacts[id] <= 0.0:
			_obstacle_contacts.erase(id)
	_landing_ready = false
	if phase == Phase.TAKEOFF:
		_lift(stick, delta)
	elif phase == Phase.LANDING:
		_dive_time = _dive_time + delta if stick.y < -0.62 else 0.0
		if stick.y > 0.22 or _dive_time >= 0.25 or not _approach_supported(surface):
			phase = Phase.AIRBORNE
			_landing_touchdown_pending = true
			_recovering = true
			_cruise(stick, delta)
		else:
			_descend(stick, surface, delta)
	else:
		_cruise(stick, delta)
	_sweep(previous_basis, delta)
	airspeed = _velocity.length()
	if phase == Phase.AIRBORNE and not crashed:
		if _landing_touchdown_pending:
			var over_terrain: bool = not altitude_surface.is_empty() and altitude_surface.collider.is_in_group(&"driving_terrain")
			_landing_touchdown_pending = over_terrain and (
				_gear_clearance(altitude_surface) <= SWEEP_MARGIN
				or (_recovering and _velocity.dot(altitude_surface.normal) < 0.0)
			)
		_landing_ready = (
			stick.y <= 0.22
			and _velocity.y > -8.8 and _velocity.y <= 0.45
			and _velocity.dot(-plane.global_basis.z) > 0.0 and airspeed <= world.flight_airspeed(false) + 3.0
			and absf(_pitch) < deg_to_rad(14.0) and absf(_bank) < 1.65 * vehicle.flight_profile.max_bank
			and _approach_supported(surface)
			and _gear_clearance(surface) > _descent_stopping_distance(surface.normal) + SWEEP_MARGIN
		)
	if phase == Phase.TAKEOFF and not crashed:
		var climbing := not _lift_failed and _altitude >= 1.55 and _velocity.y > 1.5 and plane.global_position.y > centre.y
		_climb_time = _climb_time + delta if climbing else 0.0
		if _climb_time >= 0.22:
			phase = Phase.AIRBORNE
			_recovering = true


func _cruise(stick: Vector2, delta: float) -> void:
	_steer(stick.y * FULL_PITCH, -stick.x * FULL_BANK, delta)
	var target := -plane.global_basis.z * world.flight_airspeed(false)
	_velocity = _velocity.move_toward(target, 13.0 * delta) if _recovering else target
	_recovering = _velocity != target


func _ground_ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, _flight_exclusions)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _ground_at_gear(pose: Transform3D, cast_depth: float) -> Vector3:
	var normal := Vector3.ZERO
	var anchor := Vector3.ZERO
	var mean := Vector3.ZERO
	var minimum_normal_y := cos(vehicle.flight_profile.max_slope)
	for wheel in vehicle.flight_support_points:
		var point := pose * wheel
		var hit := _ground_ray(point + Vector3.UP * 1.8, point + Vector3.DOWN * cast_depth, _flight_mask)
		if hit.is_empty() or not hit.collider.is_in_group(&"driving_terrain") or hit.normal.y < minimum_normal_y:
			return Vector3.INF
		var contact: Vector3 = hit.position
		if normal.is_zero_approx():
			anchor = contact
		elif absf((contact - anchor).dot(normal.normalized())) > 0.26:
			return Vector3.INF
		normal += hit.normal
		mean += contact
	return mean / vehicle.flight_support_points.size()


func _approach_supported(surface: Dictionary) -> bool:
	if _altitude > APPROACH_HEIGHT or surface.is_empty() or not surface.collider.is_in_group(&"driving_terrain") or surface.normal.y < cos(vehicle.flight_profile.max_slope):
		return false
	var pose := Transform3D(Basis(Vector3.UP, _heading), plane.global_position)
	var current := _ground_at_gear(pose, APPROACH_HEIGHT + 3.0)
	if not current.is_finite():
		return false
	var ground_motion := _velocity.slide(Vector3.UP)
	var distance := clampf(ground_motion.length() * _altitude / maxf(3.0, -_velocity.y), 7.0, 76.0)
	for offset: Vector3 in [-pose.basis.z * distance * 0.5, ground_motion.normalized() * distance]:
		var ahead := _ground_at_gear(pose.translated(offset), APPROACH_HEIGHT + 3.0)
		if not ahead.is_finite() or absf(ahead.y - current.y) > 0.35 + tan(vehicle.flight_profile.max_slope) * offset.length():
			return false
	return true


func _gear_clearance(surface: Dictionary) -> float:
	var clearance := INF
	var pose := plane.global_transform
	var point: Vector3 = surface.position
	var normal: Vector3 = surface.normal
	for wheel in vehicle.flight_support_points:
		clearance = minf(clearance, (pose * wheel - point).dot(normal))
	return clearance


func _descent_stopping_distance(normal: Vector3) -> float:
	var sink := maxf(0.0, -_velocity.dot(normal))
	return sink * sink / (2.0 * LANDING_SINK_ACCELERATION)


func _descend(stick: Vector2, surface: Dictionary, delta: float) -> void:
	var profile := vehicle.flight_profile
	var normal: Vector3 = surface.normal
	var course := Basis(Vector3.UP, _heading)
	var pitch := asin(clampf(course.z.dot(normal), -1.0, 1.0))
	var bank := -asin(clampf(course.x.dot(normal), -1.0, 1.0))
	bank -= stick.x * profile.max_bank * lerpf(0.2, 0.78, smoothstep(0.8, 6.0, _altitude))
	_steer(pitch, bank, delta)
	var forward := -plane.global_basis.z.slide(Vector3.UP).normalized()
	var horizontal := _velocity.slide(Vector3.UP)
	var speed := move_toward(horizontal.length(), profile.landing_speed, LANDING_DECELERATION * delta)
	horizontal = (horizontal.normalized() * speed).move_toward(forward * speed, 8.0 * delta)
	var slowdown := maxf(0.0, speed - profile.landing_speed) / LANDING_DECELERATION
	var sink := clampf((_altitude - 0.65) / (1.0 + slowdown), 0.85, minf(2.7, profile.max_sink * 0.8))
	if speed > profile.landing_speed + LANDING_SPEED_MARGIN:
		var clearance := _gear_clearance(surface) - _descent_stopping_distance(normal) - SWEEP_MARGIN
		sink = minf(sink, maxf(0.0, clearance) / (1.0 + slowdown))
	_velocity = horizontal.slide(normal) + normal * move_toward(_velocity.dot(normal), -sink, LANDING_SINK_ACCELERATION * delta)


func _sweep(previous_basis: Basis, delta: float) -> void:
	var remaining := delta
	var landing_normal := Vector3.ZERO
	var terrain: PhysicsBody3D
	for iteration in 3:
		var motion := _velocity * remaining
		if motion.length_squared() <= 0.000001:
			break
		var collision := plane.move_and_collide(motion, false, SWEEP_MARGIN, true, 16)
		if collision == null:
			break
		_sweep_obstacles(collision, previous_basis, delta)
		if vehicle.damage >= 1.0:
			_crash()
			return
		var support_normal := Vector3.ZERO
		for index in collision.get_collision_count():
			var target := collision.get_collider(index) as PhysicsBody3D
			if target.is_in_group(&"flight_water"):
				_crash()
				return
			if not target.is_in_group(&"driving_terrain"):
				continue
			var normal := collision.get_normal(index)
			var gear := collision.get_local_shape(index).has_meta(&"landing_gear")
			var closing := _contact_speed(collision, index, previous_basis, delta)
			if gear and closing <= 0.0 and normal.y >= cos(vehicle.flight_profile.max_slope) and landing_normal.is_zero_approx() and support_normal.is_zero_approx():
				continue
			if (phase == Phase.AIRBORNE and not _landing_touchdown_pending) or not gear or not _safe_touchdown(normal, closing):
				_crash()
				return
			terrain = target
			support_normal = normal
		if not support_normal.is_zero_approx():
			landing_normal = support_normal
			_velocity = _velocity.slide(landing_normal)
		var used := clampf(collision.get_travel().dot(motion) / motion.length_squared(), 0.0, 1.0)
		remaining *= 1.0 - used
	if not landing_normal.is_zero_approx() and _safe_touchdown(landing_normal, maxf(0.0, -_velocity.dot(landing_normal))):
		var pose := Transform3D(Basis(Vector3.UP, _heading), plane.global_position)
		if not _ground_at_gear(pose, 1.8).is_finite():
			_crash()
		elif _road_hulls_clear(terrain, landing_normal):
			_land(landing_normal)


func _sweep_obstacles(collision: KinematicCollision3D, previous_basis: Basis, delta: float) -> void:
	var impacts: Dictionary[int, Dictionary] = {}
	for index in collision.get_collision_count():
		var target := collision.get_collider(index) as PhysicsBody3D
		if target.is_in_group(&"driving_terrain") or target.is_in_group(&"flight_water"):
			continue
		var id := target.get_instance_id()
		var speed := _contact_speed(collision, index, previous_basis, delta)
		if speed > 0.0 and (not impacts.has(id) or speed > impacts[id].speed):
			impacts[id] = {"index": index, "speed": speed}
	for id in impacts:
		if not _obstacle_contacts.has(id):
			var hit := impacts[id]
			var index: int = hit.index
			var hit_target := collision.get_collider(index) as PhysicsBody3D
			var hit_normal := collision.get_normal(index)
			var hit_point := collision.get_position(index)
			vehicle.apply_flight_impact(hit.speed, hit_target, hit_normal, hit_point)
			if hit_target != null and not hit_target.has_method(&"apply_crash_impact") and hit.speed >= 2.6:
				world.spawn_impact_feedback(hit_point, hit_normal, vehicle.damage >= 1.0)
			if hit.speed >= 2.0:
				_apply_camera_kick(hit_normal, clampf(hit.speed * 0.015, 0.08, 0.34) * _chase_scale, 0.11)
			if vehicle.damage >= 1.0:
				return
	for index in collision.get_collision_count():
		var target := collision.get_collider(index) as PhysicsBody3D
		if target.is_in_group(&"driving_terrain") or target.is_in_group(&"flight_water"):
			continue
		_obstacle_contacts[target.get_instance_id()] = OBSTACLE_RELEASE
		var normal := collision.get_normal(index)
		var inward := -(_velocity - collision.get_collider_velocity(index)).dot(normal)
		if inward > 0.0:
			_velocity += normal * inward * 1.08
			_recovering = true


func _contact_speed(collision: KinematicCollision3D, index: int, previous_basis: Basis, delta: float) -> float:
	var local := plane.to_local(collision.get_position(index))
	var rotation_velocity := (plane.global_basis * local - previous_basis * local) / delta
	return maxf(0.0, -(_velocity + rotation_velocity - collision.get_collider_velocity(index)).dot(collision.get_normal(index)))


func _safe_touchdown(normal: Vector3, sink: float) -> bool:
	var profile := vehicle.flight_profile
	if normal.y < cos(profile.max_slope) or sink > profile.max_sink:
		return false
	var forward := -plane.global_basis.z
	if absf(forward.dot(normal)) > sin(profile.max_pitch) or absf(plane.global_basis.x.dot(normal)) > sin(profile.max_bank):
		return false
	var motion := _velocity.slide(normal)
	return motion.dot(forward) >= -0.25 and motion.length() <= profile.landing_speed + LANDING_SPEED_MARGIN


func _road_hulls_clear(terrain: PhysicsBody3D, normal: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var obstacle_exclusions := _flight_exclusions.duplicate()
	obstacle_exclusions.append(terrain.get_rid())
	var space := get_world_3d().direct_space_state
	for child in vehicle.get_children():
		if child is CollisionShape3D:
			query.shape = child.shape
			query.transform = plane.global_transform * child.transform
			query.collision_mask = _flight_mask
			query.exclude = obstacle_exclusions
			if not space.intersect_shape(query, 1).is_empty():
				return false
			query.transform = query.transform.translated(normal * 0.04)
			query.collision_mask = Layout.FLIGHT_SURFACE_MASK
			query.exclude = _flight_exclusions
			if not space.intersect_shape(query, 1).is_empty():
				return false
	return true


func _land(normal: Vector3) -> void:
	var pose := plane.global_transform
	plane.collision_mask = 0
	vehicle.model.reparent(vehicle, false)
	vehicle.begin_flight_drive(pose, _velocity.slide(normal), _obstacle_contacts)
	vehicle.set_flight_drive_paused(true)
	_road_staged = true
	_road_tabletop = controls.device_active and _tabletop and _down.z <= TABLETOP_Z
	if _road_tabletop:
		_road_tabletop_trim = _neutral_grip.x
		_apply_tabletop_steering()
	_driving = true
	phase = Phase.DRIVING
	_landing_touchdown_pending = false
	_support_time = 0.0
	_road_takeoff_ready = false
	_altitude = 0.0


func _drive(delta: float) -> void:
	if _road_staged:
		vehicle.set_flight_drive_paused(false)
		_road_staged = false
	if vehicle.damage >= 1.0 or vehicle.flight_touched_water:
		_crash()
		return
	vehicle.set_controls(controls.steering, controls.throttle, controls.brake, controls.drive_tier, controls.device_active)
	var profile := vehicle.flight_profile
	var normal := vehicle.flight_terrain_support
	var supported := normal.y >= cos(profile.max_slope)
	_support_time = _support_time + delta if supported else 0.0
	var forward := -vehicle.global_basis.z
	var speed := vehicle.linear_velocity.dot(forward)
	airspeed = vehicle.linear_velocity.length()
	var rolling := controls.brake <= 0.0 and controls.throttle >= 0.0 and not vehicle.reverse_gear
	var fast_enough := speed >= profile.takeoff_speed * (0.86 if phase == Phase.TAKEOFF else 1.0)
	var clear := false
	if supported and rolling and fast_enough:
		var ahead := vehicle.global_transform.translated(forward * clampf(speed * 0.35, 2.5, 11.0))
		clear = _ground_at_gear(ahead, 1.3).is_finite()
	_road_takeoff_ready = clear and _support_time >= 0.12
	if phase != Phase.TAKEOFF:
		return
	if not clear:
		phase = Phase.DRIVING
		_support_time = 0.0
		return
	_takeoff_time += delta
	if _takeoff_time >= (0.23 if profile.boost else 0.32):
		_leave_ground()
		_takeoff_time = 0.0
		_climb_time = 0.0
		_lift_failed = false
		_blocked_throttle.clear()
		for action in THROTTLE_ACTIONS:
			if Input.is_action_pressed(action):
				_blocked_throttle.append(action)
		_fly(Vector2(controls.steering, 0.0), delta)


func _leave_ground() -> void:
	var pose := vehicle.global_transform
	_velocity = vehicle.linear_velocity
	_obstacle_contacts.clear()
	for id in vehicle.flight_obstacle_contacts:
		_obstacle_contacts[id] = OBSTACLE_RELEASE
	vehicle.end_flight_drive()
	_driving = false
	_road_staged = false
	plane.global_transform = pose
	plane.reset_physics_interpolation()
	vehicle.model.reparent(plane, false)
	plane.collision_mask = _flight_mask
	var angles := plane.rotation
	_pitch = angles.x
	_heading = angles.y
	_bank = angles.z
	if _road_tabletop:
		_neutral_grip.x = _road_tabletop_trim
	elif _tabletop and controls.device_active and _down.z > TABLETOP_Z:
		_has_neutral = false
		_tabletop = false
	_road_tabletop = false
	_tabletop_edge = controls.opposite_bottom


func _lift(stick: Vector2, delta: float) -> void:
	var profile := vehicle.flight_profile
	_takeoff_time += delta
	var forward := -plane.global_basis.z.slide(Vector3.UP).normalized()
	var speed := _velocity.dot(forward)
	_lift_failed = _lift_failed or speed < profile.takeoff_speed * 0.72 or _takeoff_time > 1.25
	if _lift_failed:
		_climb_time = 0.0
		_steer(0.0, -stick.x * profile.max_bank * 0.35, delta)
		_velocity += Vector3.DOWN * 9.8 * delta
		return
	var nose := smoothstep(0.77, 1.6, _altitude) * deg_to_rad(12.0)
	_steer(nose, -stick.x * profile.max_bank * 0.4, delta)
	var acceleration := forward * (10.0 if profile.boost else 2.4) + Vector3.UP * (8.0 if profile.boost else 6.2)
	_velocity += acceleration * delta


func _crash() -> void:
	if _driving:
		_leave_ground()
	crashed = true
	plane.collision_mask = 0
	plane.rotation = Vector3.ZERO
	_update_crash_visual()
	_camera_target = plane.global_position + Vector3.UP * 1.1 * _burst.scale.y
	_aim_camera()
	ground_impact.emit()


func _update_crash_visual() -> void:
	_visual.visible = is_zero_approx(effect_intensity)
	if _visual.visible:
		_burst.hide()
	else:
		_burst.set_progress(_crash_time / CRASH_DURATION)


func _chase_camera(check_sight: bool) -> void:
	var body: Node3D = vehicle if _driving else plane
	var forward := -body.global_basis.z
	var heading := Vector3(forward.x, 0.0, forward.z).normalized()
	var centre := body.global_position
	var eye := centre + (-heading * 10.0 + Vector3.UP * (4.0 - 2.5 * forward.y)) * _chase_scale + _camera_kick_offset()
	if check_sight:
		var obstruction := _ground_ray(centre, eye, _flight_mask)
		if not obstruction.is_empty():
			eye = obstruction.position + obstruction.normal * 0.25
	camera.global_position = eye
	_camera_target = centre + (forward * 2.3 + Vector3.UP * 0.42) * _chase_scale
	_aim_camera()


func _on_weapon_feedback(kind: StringName, direction: Vector3, intensity: float) -> void:
	match kind:
		&"cannon":
			_apply_camera_kick(direction, 0.09 * _chase_scale * intensity, 0.075)
		&"bomb_drop":
			_apply_camera_kick(direction, 0.12 * _chase_scale * intensity, 0.09)
		&"kill":
			_apply_camera_kick(direction, 0.17 * _chase_scale * intensity, 0.09)
		&"blast":
			_apply_camera_kick(direction, 0.38 * _chase_scale * intensity, 0.13)


func _on_vehicle_collision(impact: float, direction: Vector3) -> void:
	if not _driving or paused or impact < 0.7:
		return
	_apply_camera_kick(direction, clampf(impact * 0.018, 0.04, 0.24) * _chase_scale, 0.085)


func _apply_camera_kick(direction: Vector3, amplitude: float, duration: float) -> void:
	if is_zero_approx(motion_scale) or amplitude <= 0.0:
		return
	var scaled := amplitude * motion_scale
	if scaled < _camera_kick_offset().length() * 0.85:
		return
	_camera_kick_dir = direction.normalized() if direction.length_squared() > 0.0001 else plane.global_basis.z
	_camera_kick_amp = scaled
	_camera_kick_age = 0.0
	_camera_kick_duration = duration


func _step_camera_kick(delta: float) -> void:
	if _camera_kick_amp <= 0.0:
		return
	_camera_kick_age += delta
	if _camera_kick_age >= _camera_kick_duration:
		_reset_camera_kick()


func _camera_kick_offset() -> Vector3:
	if _camera_kick_amp <= 0.0 or _camera_kick_age >= _camera_kick_duration:
		return Vector3.ZERO
	var t := _camera_kick_age / _camera_kick_duration
	return _camera_kick_dir * (_camera_kick_amp * (1.0 - t) * (1.0 - t))


func _reset_camera_kick() -> void:
	_camera_kick_dir = Vector3.ZERO
	_camera_kick_amp = 0.0
	_camera_kick_age = 0.0


func _aim_camera() -> void:
	camera.look_at(_camera_target, Vector3.UP)
	var display_roll := controls.visual_roll
	if _tabletop and not _driving:
		display_roll = PI if _tabletop_edge else 0.0
	camera.rotate_object_local(Vector3.BACK, display_roll)


func set_paused(value: bool) -> void:
	if value == paused:
		return
	paused = value
	world.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	_attack_held = false
	_attack_queued = false
	if _driving and not _road_staged:
		vehicle.set_flight_drive_paused(value)


func calibrate() -> void:
	if _driving:
		if _road_tabletop:
			_road_tabletop_trim = _tabletop_tilt()
			_apply_tabletop_steering()
		else:
			controls.calibrate()
		return
	_has_neutral = false
	_pilot_input(0.0)


func restart(reset_scenery := false) -> void:
	if _driving:
		_leave_ground()
	set_paused(false)
	if vehicle != null:
		vehicle.repair_damage()
		if reset_scenery:
			_weapons.clear()
	if reset_scenery:
		world.reset_road_props()
	crashed = false
	phase = Phase.AIRBORNE
	_crash_time = 0.0
	_pitch = 0.0
	_bank = 0.0
	_heading = 0.0
	var start := world.flight_start_position()
	airspeed = world.flight_airspeed(bird != null)
	_velocity = Vector3.FORWARD * airspeed
	_altitude = start.y
	_recovering = false
	_landing_ready = false
	_landing_touchdown_pending = false
	_dive_time = 0.0
	_support_time = 0.0
	_road_takeoff_ready = false
	_takeoff_time = 0.0
	_climb_time = 0.0
	_lift_failed = false
	_blocked_throttle.clear()
	_obstacle_contacts.clear()
	_attack_held = false
	_attack_queued = false
	_reset_camera_kick()
	plane.collision_mask = _flight_mask
	plane.transform = Transform3D(Basis.IDENTITY, start)
	plane.reset_physics_interpolation()
	if bird != null:
		bird.reset_pose()
	_visual.show()
	_burst.hide()
	if landmarks != null:
		landmarks.update_near(plane.position)
	_chase_camera(false)
