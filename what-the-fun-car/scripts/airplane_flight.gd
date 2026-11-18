extends Node3D

signal ground_impact

const Aircraft = preload("res://scripts/airplane_visual.gd")
const Layout = preload("res://scripts/port_alder_layout.gd")
const AIR_START := Vector3(-32.0, 54.0, 194.0)
const AIRSPEED := 37.0
const FULL_BANK := deg_to_rad(42.0)
const FULL_PITCH := deg_to_rad(34.0)
const TURN_RATE := deg_to_rad(42.0)
const CRASH_DURATION := 1.15
const TABLETOP_Z := -cos(deg_to_rad(35.0))

var controls: MotionControls
var camera: Camera3D
var plane: CharacterBody3D
var paused := false
var crashed := false
var opposite_bottom: bool:
	get:
		return _tabletop_edge if _tabletop else controls.opposite_bottom

var _aircraft: Aircraft
var _neutral_grip := Vector2.ZERO
var _has_neutral := false
var _tabletop := false
var _tabletop_edge := false
var _heading := 0.0
var _pitch := 0.0
var _bank := 0.0
var _crash_time := 0.0
var _camera_target := Vector3.ZERO


func _ready() -> void:
	plane = CharacterBody3D.new()
	plane.name = "Airplane"
	plane.collision_layer = 0
	add_child(plane)
	_add_hull(Vector3(1.12, 1.37, 5.75), Vector3(0.0, 0.13, 0.16))
	_add_hull(Vector3(8.1, 0.23, 1.42), Vector3(0.0, -0.16, -0.16))
	_add_hull(Vector3(1.58, 0.63, 0.66), Vector3(0.0, -0.785, -0.50))
	_aircraft = Aircraft.new()
	plane.add_child(_aircraft)
	camera = Camera3D.new()
	camera.name = "FlightCamera"
	camera.fov = 66.0
	camera.near = 0.12
	camera.far = 2200.0
	add_child(camera)
	camera.make_current()
	calibrate()
	restart()


func _add_hull(size: Vector3, centre: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = centre
	plane.add_child(collider)


func _pilot_input(delta: float) -> Vector2:
	var previous_edge := opposite_bottom
	var gravity := controls.sample(delta)
	if not controls.device_active:
		if OS.has_feature("mobile"):
			return Vector2.ZERO
		return Vector2(controls.steering, controls.throttle - controls.brake)
	var down := gravity.normalized()
	if not _has_neutral:
		_tabletop = down.z <= TABLETOP_Z
		_tabletop_edge = previous_edge
	var grip: Vector2
	if _tabletop:
		var direction := -1.0 if _tabletop_edge else 1.0
		grip = Vector2(atan2(direction * down.x, -down.z), atan2(-direction * down.y, -down.z))
	else:
		var bottom_angle := PI if controls.opposite_bottom else 0.0
		grip = Vector2(angle_difference(bottom_angle, -controls.visual_roll), asin(clampf(down.z, -1.0, 1.0)))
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


func _physics_process(delta: float) -> void:
	var stick := _pilot_input(delta)
	if paused:
		_aim_camera()
		return
	if crashed:
		_crash_time += delta
		if _crash_time >= CRASH_DURATION:
			restart()
		else:
			_aircraft.set_crash_progress(_crash_time / CRASH_DURATION)
			_aim_camera()
		return
	var blend := 1.0 - exp(-4.6 * delta)
	_bank = lerpf(_bank, -stick.x * FULL_BANK, blend)
	_pitch = lerpf(_pitch, stick.y * FULL_PITCH, blend)
	_heading = wrapf(_heading + TURN_RATE * _bank / FULL_BANK * delta, -PI, PI)
	plane.rotation = Vector3(_pitch, _heading, _bank)
	var collision := plane.move_and_collide(-plane.basis.z * AIRSPEED * delta, false, 0.02, true)
	if collision != null:
		crashed = true
		plane.rotation = Vector3.ZERO
		_aircraft.set_crash_progress(0.0)
		_camera_target = plane.global_position + Vector3.UP * 1.1
		_aim_camera()
		ground_impact.emit()
		return
	var bounds := Layout.BOUNDS.grow(64.0)
	if not bounds.has_point(Vector2(plane.position.x, plane.position.z)):
		plane.position = Vector3(
			wrapf(plane.position.x, bounds.position.x, bounds.end.x),
			plane.position.y,
			wrapf(plane.position.z, bounds.position.y, bounds.end.y)
		)
	_aircraft.advance_propeller(delta)
	_chase_camera(true)


func _chase_camera(check_sight: bool) -> void:
	var forward := -plane.global_basis.z
	var heading := Vector3(forward.x, 0.0, forward.z).normalized()
	var centre := plane.global_position
	var eye := centre - heading * 15.0 + Vector3.UP * (6.1 - 3.8 * forward.y)
	if check_sight:
		var sight := PhysicsRayQueryParameters3D.create(centre, eye, plane.collision_mask, [plane.get_rid()])
		var obstruction := get_world_3d().direct_space_state.intersect_ray(sight)
		if not obstruction.is_empty():
			eye = obstruction.position + obstruction.normal * 0.25
	camera.global_position = eye
	_camera_target = centre + forward * 3.5 + Vector3.UP * 0.65
	_aim_camera()


func _aim_camera() -> void:
	camera.look_at(_camera_target, Vector3.UP)
	var display_roll := controls.visual_roll
	if _tabletop:
		display_roll = PI if _tabletop_edge else 0.0
	camera.rotate_object_local(Vector3.BACK, display_roll)


func set_paused(value: bool) -> void:
	paused = value


func calibrate() -> void:
	_has_neutral = false
	_pilot_input(0.0)


func restart() -> void:
	paused = false
	crashed = false
	_crash_time = 0.0
	_pitch = 0.0
	_bank = 0.0
	_heading = 0.0
	plane.transform = Transform3D(Basis.IDENTITY, AIR_START)
	_aircraft.set_crash_progress(-1.0)
	_chase_camera(false)
