extends Node3D

const Airplane = preload("res://scripts/airplane_visual.gd")
const Bird = preload("res://assets/birds/bird_visual.gd")
const Island = preload("res://scripts/port_alder.gd")
const BleHost = preload("res://scripts/vr_ble_host.gd")
const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const TOUR_HEIGHT := 84.0
const BIPLANE_SPEED := 23.0
const BIRD_SPEED := 15.0
const BOOST := 0.25
const SPEED_CHANGE := 0.5
const BIRD_WINGSPAN := 3.6
const COCKPIT := Vector3(0.0, 1.45, 0.48)
const COCKPIT_WING_LIFT := 0.84
const BIRD_SEATS := [Vector3(0.0, 0.49, 0.62), Vector3(0.0, 0.80, 0.90), Vector3(0.0, 0.60, 0.82)]
const TOUR_POINTS := [
	Vector2(-32.0, -185.0), Vector2(-253.0, -282.0), Vector2(-351.0, -10.0),
	Vector2(-204.0, 218.0), Vector2(176.0, 202.0), Vector2(327.0, -80.0),
	Vector2(143.0, -266.0),
]
const MAX_TURN := deg_to_rad(13.0)
const TURN_ACCELERATION := deg_to_rad(8.0)
const HEAD_DEAD_ZONE := deg_to_rad(7.0)
const HEAD_FULL_INPUT := deg_to_rad(34.0)
const MAX_CLIMB := 5.0
const MAX_DESCENT := 3.0
const VERTICAL_ACCELERATION := 2.8
const CEILING := 172.0
const EDGE_NOTICE_DISTANCE := 225.0
const EDGE_TURN_DISTANCE := 160.0
const EDGE_SLOW_DISTANCE := 90.0
const AIRFRAME_MARGIN := 6.0
const CLEARANCE_LOOKAHEAD := 6.25
const CLEARANCE_UPDATE_INTERVAL := 0.16
const LIFT_CLEARANCE := 26.0
const CLEARANCE_PROBE_START := 200.0
const CLEARANCE_PROBE_DROP := 205.0

var head_angles := Vector3.ZERO
var bird_species := -1
var mode := Protocol.FlightMode.SIGHTSEEING
var ble_host: BleHost
var paused := false
var airspace_protection_active := false

var _subject: Node3D
var _seat := COCKPIT
var _cruise_speed := BIPLANE_SPEED
var _speed_factor := 1.0
var _location: Vector3
var _previous_location: Vector3
var _heading := 0.0
var _previous_heading := 0.0
var _render_location: Vector3
var _render_heading := 0.0
var _turn_rate := 0.0
var _vertical_speed := 0.0
var _waypoint := 0
var _airspace: Rect2
var _clearance_query := PhysicsShapeQueryParameters3D.new()
var _clearance_update_remaining := 0.0
var _surface_ahead := 0.0


func _ready() -> void:
	process_priority = -1
	var island := Island.new()
	island.name = "PortAlder"
	island.for_flight = true
	add_child(island)
	_airspace = island.flight_bounds().grow(-AIRFRAME_MARGIN)
	_location = island.flight_start_position()
	_location.y = TOUR_HEIGHT
	_previous_location = _location
	_render_location = _location
	var clearance := CylinderShape3D.new()
	clearance.height = 0.5
	_clearance_query.shape = clearance
	_build_subject()


func change_subject(species: int) -> void:
	if bird_species == species:
		return
	bird_species = species
	remove_child(_subject)
	_subject.queue_free()
	_build_subject()


func _build_subject() -> void:
	if bird_species >= 0:
		var bird := Bird.new()
		bird.species = bird_species as Bird.Species
		bird.name = Bird.NAMES[bird.species]
		add_child(bird)
		bird.scale = Vector3.ONE * (BIRD_WINGSPAN / bird.wingspan)
		_subject = bird
		_seat = BIRD_SEATS[bird.species]
		_cruise_speed = BIRD_SPEED
	else:
		var airplane := Airplane.new()
		airplane.kind = Airplane.Kind.BIPLANE
		airplane.biplane_upper_wing_lift = COCKPIT_WING_LIFT
		airplane.name = "Biplane"
		add_child(airplane)
		_subject = airplane
		_seat = COCKPIT
		_cruise_speed = BIPLANE_SPEED
	_subject.position = _render_location
	_subject.rotation = _subject_rotation()

	(_clearance_query.shape as CylinderShape3D).radius = _cruise_speed * (1.0 + BOOST) * CLEARANCE_LOOKAHEAD + AIRFRAME_MARGIN
	_clearance_update_remaining = 0.0


func eye_pose() -> Transform3D:
	var body_heading := Basis(Vector3.UP, _render_heading)
	return Transform3D(body_heading * Basis.from_euler(head_angles), _render_location + body_heading * _seat)


func follow_pose() -> Transform3D:
	var scale_factor := 1.0 if bird_species == -1 else 0.58
	var forward := -Basis(Vector3.UP, _render_heading).z
	var eye := _render_location + (Vector3.UP * 3.1 - forward * 9.5) * scale_factor
	var target := _render_location + (forward * 3.2 + Vector3.UP * 0.8) * scale_factor
	return Transform3D(Basis.looking_at(target - eye), eye)


func _physics_process(delta: float) -> void:
	if paused:
		return
	_previous_location = _location
	_previous_heading = _heading
	var point := Vector2(_location.x, _location.z)
	var turn: float
	var climb: float
	if mode == Protocol.FlightMode.SIGHTSEEING:
		if point.distance_to(TOUR_POINTS[_waypoint]) < 95.0:
			_waypoint = (_waypoint + 1) % TOUR_POINTS.size()
		var target: Vector2 = TOUR_POINTS[_waypoint] - point
		turn = clampf(angle_difference(_heading, atan2(-target.x, -target.y)) * 0.5, -MAX_TURN, MAX_TURN)
		climb = clampf((TOUR_HEIGHT - _location.y) * 0.18, -MAX_DESCENT, MAX_CLIMB)
	else:
		var axes := ble_host.axes() if mode == Protocol.FlightMode.REMOTE else Vector2(-_head_axis(head_angles.y), _head_axis(head_angles.x))
		turn = -axes.x * MAX_TURN
		climb = axes.y * (MAX_CLIMB if axes.y > 0.0 else MAX_DESCENT)
	var requested_turn := turn
	var requested_climb := climb
	var near_edges := point - _airspace.position
	var far_edges := _airspace.end - point
	var edge_distance := minf(minf(near_edges.x, near_edges.y), minf(far_edges.x, far_edges.y))
	if edge_distance < EDGE_NOTICE_DISTANCE:
		var toward_center := point - _airspace.get_center()
		var inward := angle_difference(_heading, atan2(toward_center.x, toward_center.y))
		if absf(inward) > deg_to_rad(165.0):
			inward = -PI if _turn_rate < 0.0 else PI
		var boundary_turn := clampf(inward * 0.5, -MAX_TURN, MAX_TURN)
		turn = lerpf(boundary_turn, turn, smoothstep(EDGE_TURN_DISTANCE, EDGE_NOTICE_DISTANCE, edge_distance))
	_turn_rate = move_toward(_turn_rate, turn, TURN_ACCELERATION * delta)
	_heading = wrapf(_heading + _turn_rate * delta, -PI, PI)
	var ceiling_climb := maxf(0.0, (CEILING - _location.y) * 0.25)
	var lift := 1.0 - smoothstep(9.0, LIFT_CLEARANCE, _location.y - _surface_height(delta))
	climb = minf(ceiling_climb, lerpf(climb, MAX_CLIMB, lift))
	_vertical_speed = move_toward(_vertical_speed, climb, VERTICAL_ACCELERATION * delta)
	var forward := -Basis(Vector3.UP, _heading).z
	var boosting := mode == Protocol.FlightMode.REMOTE and ble_host.accelerator_held()
	var target_speed := 1.0 + BOOST if boosting else 1.0
	_speed_factor = move_toward(_speed_factor, target_speed, SPEED_CHANGE * delta)
	var cruise := _cruise_speed * _speed_factor
	var speed := cruise
	if edge_distance < EDGE_SLOW_DISTANCE:
		var ahead_x := far_edges.x if forward.x >= 0.0 else near_edges.x
		var ahead_z := far_edges.y if forward.z >= 0.0 else near_edges.y
		var distance_x := INF if is_zero_approx(forward.x) else ahead_x / absf(forward.x)
		var distance_z := INF if is_zero_approx(forward.z) else ahead_z / absf(forward.z)
		speed *= smoothstep(0.0, EDGE_SLOW_DISTANCE, minf(distance_x, distance_z))
	airspace_protection_active = not is_equal_approx(turn, requested_turn) or not is_equal_approx(climb, requested_climb) or speed < cruise
	_location += (forward * speed + Vector3.UP * _vertical_speed) * delta


func _head_axis(angle: float) -> float:
	return signf(angle) * smoothstep(HEAD_DEAD_ZONE, HEAD_FULL_INPUT, absf(angle))


func _surface_height(delta: float) -> float:
	_clearance_update_remaining -= delta
	if _clearance_update_remaining <= 0.0:
		_clearance_update_remaining = CLEARANCE_UPDATE_INTERVAL
		var origin := Vector3(_location.x, CLEARANCE_PROBE_START, _location.z)
		var max_descent := MAX_DESCENT * (CLEARANCE_UPDATE_INTERVAL + delta)
		var depth := minf(CLEARANCE_PROBE_DROP, origin.y - _location.y + LIFT_CLEARANCE + max_descent)
		_clearance_query.transform = Transform3D(Basis.IDENTITY, origin)
		_clearance_query.motion = Vector3.DOWN * depth
		var sweep := get_world_3d().direct_space_state.cast_motion(_clearance_query)
		_surface_ahead = maxf(0.0, origin.y - depth * sweep[0] - 0.25) if sweep[0] < 1.0 else 0.0
	return _surface_ahead


func _process(delta: float) -> void:
	if paused:
		return
	var fraction := Engine.get_physics_interpolation_fraction()
	_render_location = _previous_location.lerp(_location, fraction)
	_render_heading = lerp_angle(_previous_heading, _heading, fraction)
	_subject.position = _render_location
	_subject.rotation = _subject_rotation()
	if _subject is Bird:
		(_subject as Bird).advance_flight(delta, 0.34 + maxf(0.0, _vertical_speed / MAX_CLIMB) * 0.14)
	else:
		(_subject as Airplane).advance_propeller(delta)


func _subject_rotation() -> Vector3:
	return Vector3(_vertical_speed * 0.015, _render_heading, _turn_rate / MAX_TURN * deg_to_rad(8.0))
