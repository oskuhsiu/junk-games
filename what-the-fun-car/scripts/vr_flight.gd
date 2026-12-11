extends Node3D

const Airplane = preload("res://scripts/airplane_visual.gd")
const Island = preload("res://scripts/port_alder.gd")
const SkyShader = preload("res://assets/tour_sky.gdshader")
const TOUR_HEIGHT := 84.0
const TOUR_SPEED := 23.0
const COCKPIT := Vector3(0.0, 0.93, -0.42)
const TOUR_POINTS := [
	Vector2(-32.0, -185.0), Vector2(-253.0, -282.0), Vector2(-351.0, -10.0),
	Vector2(-204.0, 218.0), Vector2(176.0, 202.0), Vector2(327.0, -80.0),
	Vector2(143.0, -266.0),
]
const MAX_TURN := deg_to_rad(13.0)
const TURN_ACCELERATION := deg_to_rad(8.0)

var head_angles := Vector3.ZERO
var paused := false

var _airplane: Airplane
var _location: Vector3
var _previous_location: Vector3
var _heading := 0.0
var _previous_heading := 0.0
var _render_location: Vector3
var _render_heading := 0.0
var _turn_rate := 0.0
var _waypoint := 0


func _ready() -> void:
	process_priority = -1
	_build_lighting()
	var island := Island.new()
	island.name = "PortAlder"
	island.for_flight = true
	add_child(island)
	_location = island.flight_start_position()
	_location.y = TOUR_HEIGHT
	_previous_location = _location
	_render_location = _location

	_airplane = Airplane.new()
	_airplane.kind = Airplane.Kind.BIPLANE
	_airplane.name = "Biplane"
	_airplane.position = _location
	add_child(_airplane)


func eye_pose() -> Transform3D:
	var body_heading := Basis(Vector3.UP, _render_heading)
	var view_angles := head_angles
	view_angles.x = clampf(view_angles.x - deg_to_rad(1.0), deg_to_rad(-85.0), deg_to_rad(85.0))
	return Transform3D(body_heading * Basis.from_euler(view_angles), _render_location + body_heading * COCKPIT)


func _physics_process(delta: float) -> void:
	if paused:
		return
	_previous_location = _location
	_previous_heading = _heading
	var point := Vector2(_location.x, _location.z)
	if point.distance_to(TOUR_POINTS[_waypoint]) < 95.0:
		_waypoint = (_waypoint + 1) % TOUR_POINTS.size()
	var target: Vector2 = TOUR_POINTS[_waypoint] - point
	var turn := clampf(angle_difference(_heading, atan2(-target.x, -target.y)) * 0.5, -MAX_TURN, MAX_TURN)
	_turn_rate = move_toward(_turn_rate, turn, TURN_ACCELERATION * delta)
	_heading = wrapf(_heading + _turn_rate * delta, -PI, PI)
	_location -= Basis(Vector3.UP, _heading).z * TOUR_SPEED * delta


func _process(delta: float) -> void:
	if paused:
		return
	var fraction := Engine.get_physics_interpolation_fraction()
	_render_location = _previous_location.lerp(_location, fraction)
	_render_heading = lerp_angle(_previous_heading, _heading, fraction)
	_airplane.position = _render_location
	_airplane.rotation = Vector3(0.0, _render_heading, _turn_rate / MAX_TURN * deg_to_rad(8.0))
	_airplane.advance_propeller(delta)


func _build_lighting() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SkyShader
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c9e4f4")
	environment.ambient_light_energy = 0.55
	environment.ambient_light_sky_contribution = 0.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	environment.fog_light_color = Color("bfdcda")
	environment.fog_density = 0.0009
	var lighting := WorldEnvironment.new()
	lighting.environment = environment
	add_child(lighting)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39.0, -85.0, 0.0)
	sun.light_color = Color("fff2d9")
	sun.light_energy = 0.75
	add_child(sun)
