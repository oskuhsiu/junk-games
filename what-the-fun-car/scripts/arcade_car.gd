class_name ArcadeCar
extends RigidBody3D

signal impact_sound(impact_speed: float, cue: StringName)
signal collision_event(impact: float, direction: Vector3)
signal free_drive_impact(target: PhysicsBody3D, strength: float, normal: Vector3)
signal road_contact(target: PhysicsBody3D, player_velocity: Vector3, other_velocity: Vector3, normal: Vector3, point: Vector3)

const BODYWORK = preload("res://assets/cars/rally_bodywork.gd")
const EMERGENCY_BODYWORK = preload("res://assets/cars/emergency_bodywork.gd")
const FLEET_BODYWORK = preload("res://assets/cars/fleet_bodywork.gd")
const VEHICLE_BODYWORK = preload("res://assets/cars/vehicle_bodywork.gd")
const SCOOTER_BODYWORK = preload("res://assets/cars/delivery_scooter.gd")
const OFFROAD_BODYWORK = preload("res://assets/cars/offroad_bodywork.gd")
const OFFROAD_PICKUP := 31
const RAIL_STOCK = preload("res://scripts/alder_rail_stock.gd")
const AIRPLANE = preload("res://scripts/airplane_visual.gd")
const WRECK_BODYWORK = preload("res://assets/cars/wreck_bodywork.gd")
const EXTERIOR = preload("res://assets/cars/exterior.gd")
const DEFAULT_PAINT: Array[Color] = [
	Color("ffbf40"), Color("34bfb4"), Color("25b5ac"), Color("f8bb39"), Color("e45035"),
	Color("ce6644"), Color("eeb53e"), Color("43a89e"), Color("597b78"), RAIL_STOCK.PETROL, AIRPLANE.PAINT,
	Color("e45035"), Color("25b5ac"), Color("fff0cd"),
	Color("fff0cd"), Color("25b5ac"), Color("f8bb39"), Color("e45035"),
	Color("f8bb39"), Color("fff0cd"), Color("f8bb39"), Color("25b5ac"),
	Color("25b5ac"), Color("e45035"), Color("fff0cd"), Color("f8bb39"),
	Color("e45035"), Color("f8bb39"), Color("f8bb39"), Color("25b5ac"),
	Color("fff0cd"), Color("4f6050"),
	Color("f8bb39"), Color("25b5ac"), Color("ef2677"),
]
const AIRCRAFT_KINDS := {
	10: AIRPLANE.Kind.SINGLE, 11: AIRPLANE.Kind.BIPLANE,
	12: AIRPLANE.Kind.TWIN_TURBOPROP, 13: AIRPLANE.Kind.JET,
}
const RAIL_SCALE := 0.72
const PLANE_LIFT := Vector3(0.0, 0.425, 0.0)
const SKID_CAPACITY: int = 384
const SMOKE_TEXTURE: Texture2D = preload("res://assets/cars/smoke.png")
const SMOKE_PARTICLES := 20
const MIN_IMPACT_SPEED := 1.8
const PROP_IMPACT_RELEASE := 0.6
const IMPACT_COOLDOWN := 0.15
const CRUSH_SPEED_RANGE := 20.0
const ROLLING_RESISTANCE := 0.3
const AIR_DRAG := 0.0063
const THREE_SPEED: Array[float] = [0.6, 0.8, 1.0]
const FIVE_SPEED: Array[float] = [0.2, 0.4, 0.6, 0.8, 1.0]
const FIVE_SPEED_THRESHOLD_KPH := 80.0
const FLIGHT_SPEEDS: Array[Vector2] = [
	Vector2(16, 18), Vector2(19, 23), Vector2(17, 20), Vector2(14, 16),
	Vector2(16, 18), Vector2(14, 16), Vector2(11, 13), Vector2(14, 16),
	Vector2(13, 15), Vector2(12, 14), Vector2(23, 22), Vector2(21, 21),
	Vector2(24, 24), Vector2(26, 26), Vector2(16, 18), Vector2(17, 19),
	Vector2(17, 19), Vector2(17, 19), Vector2(14, 16), Vector2(16, 18),
	Vector2(7.5, 6), Vector2(13, 15), Vector2(7, 5.5), Vector2(14, 16),
	Vector2(14, 16), Vector2(10.5, 9), Vector2(13, 15), Vector2(4.2, 3),
	Vector2(5.5, 4), Vector2(10.5, 9), Vector2(13, 15), Vector2(16, 18),
	Vector2(17, 19), Vector2(13, 15),
]
const BOOST_VEHICLES := [
	VEHICLE_BODYWORK.Kind.BAGGAGE_TUG, VEHICLE_BODYWORK.Kind.STREET_SWEEPER,
	VEHICLE_BODYWORK.Kind.MOBILE_CRANE, VEHICLE_BODYWORK.Kind.EXCAVATOR,
	VEHICLE_BODYWORK.Kind.FORKLIFT, VEHICLE_BODYWORK.Kind.FARM_TRACTOR,
]
const AIRCRAFT_LANDING_LIMITS := {
	AIRPLANE.Kind.SINGLE: Vector4(3.4, 10, 8, 4),
	AIRPLANE.Kind.BIPLANE: Vector4(3.1, 9, 7, 4),
	AIRPLANE.Kind.TWIN_TURBOPROP: Vector4(3.0, 8, 6, 3),
	AIRPLANE.Kind.JET: Vector4(2.8, 7, 6, 3),
}


class FlightProfile:
	var landing_speed: float
	var takeoff_speed: float
	var boost: bool
	var max_sink: float
	var max_pitch: float
	var max_bank: float
	var max_slope: float

	func _init(index: int, length: float) -> void:
		landing_speed = FLIGHT_SPEEDS[index].x
		takeoff_speed = FLIGHT_SPEEDS[index].y
		boost = index in BOOST_VEHICLES
		if AIRCRAFT_KINDS.has(index):
			var limits: Vector4 = AIRCRAFT_LANDING_LIMITS[AIRCRAFT_KINDS[index]]
			max_sink = limits.x
			max_pitch = deg_to_rad(limits.y)
			max_bank = deg_to_rad(limits.z)
			max_slope = deg_to_rad(limits.w)
		else:
			max_sink = 2.8 if boost else 3.3
			max_pitch = deg_to_rad(clampf(32.0 / length, 4.0, 10.0))
			max_bank = deg_to_rad(10.0)
			max_slope = deg_to_rad(7.0)

var vehicle_index: int = 0
var block_taxi := false
var is_aircraft: bool:
	get:
		return AIRCRAFT_KINDS.has(vehicle_index)
var is_scooter: bool:
	get:
		return vehicle_index == VEHICLE_BODYWORK.Kind.DELIVERY_SCOOTER
var scooter: SCOOTER_BODYWORK
var _road_hull: CollisionShape3D
var model: Node3D
var cockpit_eye := Vector3(0.0, 0.85, -0.45)
var chase_scale := 1.0
var reverse_gear: bool = false
var forward_gears: int:
	get: return _gear_ratios.size()
var speed_kph: float = 0.0
var suspension_compression := 0.0
var _suspension_velocity := 0.0
var _previous_vertical_speed := 0.0
var drift_strength: float = 0.0
var slip_angle: float = 0.0
var engine_load: float = 0.0
var grounded: bool = false
var obstacle_contact := false
var damage := 0.0
var wreck_corner_direction := Vector3.ZERO

var _steering: float = 0.0
var _tilt_steering := false
var _throttle: float = 0.0
var _brake: float = 0.0
var _gear_ratios := THREE_SPEED
var _drive_tier := 1
var _brake_hold_time := 0.0
var _previous_throttle: float = 0.0
var _drift_grip_loss: float = 0.0
var _wheel_spin: float = 0.0
var _contact_ids: Dictionary = {}
var free_drive_impacts := false
var damage_enabled := true
var flight_profile: FlightProfile
var flight_support_points := PackedVector3Array()
var flight_terrain_support := Vector3.ZERO
var flight_obstacle_contacts: Dictionary = {}
var flight_touched_water := false
var _flight_driving := false
var _flight_pause_velocity := Vector3.ZERO
var _flight_pause_spin := Vector3.ZERO
var _impact_cooldown: float = 0.0
var _pending_reset: bool = false
var _reset_transform: Transform3D = Transform3D.IDENTITY
var _body: MeshInstance3D
var _wheels: Array[Node3D] = []
var _wheels_per_axle := 2
var _smoke: Array[CPUParticles3D] = []
var _engine_smoke: CPUParticles3D
var _wreck_bodywork: WRECK_BODYWORK
var _impact_contact := Vector3.INF
var _impact_cue: StringName
var _impact_sound_contacts: Dictionary[int, float] = {}
var _damage_body: Node3D
var _undamaged_scale := Vector3.ONE
var _brake_material: StandardMaterial3D
var _paint_color: Color
var _paint_selected: bool = false
var _emergency_bodywork: EMERGENCY_BODYWORK
var _fleet_bodywork: FLEET_BODYWORK
var _offroad_bodywork: OFFROAD_BODYWORK
var _rail_stock: RAIL_STOCK
var _airplane: AIRPLANE
var _exterior: Node3D
var _exterior_fitted := false
var _road_grip := 9.0
var _sliding_grip := 1.15
var forward_drive_scale := 1.0
var braking: bool:
	get: return _brake > 0.0
var _drive_acceleration: float = 10.5
var _brake_deceleration: float = 22.0
var _steering_response: float = 6.0
var _steering_gain: float = 0.16
var _parking_steering_gain: float = 0.29
var _maximum_yaw: float = 1.05
var _drift_yaw: float = 1.35
var _grip_axle_z := 0.0
var _speed_limit := INF
var _wheel_radius: float = 0.375
var _body_lean: float = 0.12
var _skid_marks: MultiMesh
var _skid_cursor: int = 0
var _last_skid_points: PackedVector3Array
var _ground_height: float = 0.0
var _effect_intensity := 1.0


func _ready() -> void:
	mass = 1100.0
	gravity_scale = 1.5
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.6
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 12
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.0
	physics_material_override.bounce = 0.12
	var pickup := vehicle_index == 0
	var size := Vector3(1.8, 1.35, 3.6)
	var collision_center_z := 0.0
	match vehicle_index:
		1:
			_drive_acceleration = 13.45
			_parking_steering_gain = 0.315
			_maximum_yaw = 1.22
			_drift_yaw = 1.52
			_wheel_radius = 0.3175
			_body_lean = 0.087
		2:
			size = Vector3(2.01, 1.61, 3.73)
			mass = 1220.0
			_drive_acceleration = 14.35
			_brake_deceleration = 24.0
			_steering_response = 8.8
			_steering_gain = 0.19
			_parking_steering_gain = 0.34
			_maximum_yaw = 1.38
			_drift_yaw = 1.60
			_wheel_radius = 0.364
			_body_lean = 0.105
		3:
			cockpit_eye = Vector3(0, 1.25, -1.35)
			size = Vector3(2.28, 2.77, 5.02)
			collision_center_z = 0.13
			mass = 2850.0
			_drive_acceleration = 7.25
			_brake_deceleration = 18.5
			_steering_response = 5.9
			_steering_gain = 0.105
			_parking_steering_gain = 0.22
			_maximum_yaw = 0.79
			_drift_yaw = 0.88
			_wheel_radius = 0.48
			_body_lean = 0.122
		4:
			cockpit_eye = Vector3(0, 0.89, -1.15)
			size = Vector3(2.10, 2.42, 4.38)
			collision_center_z = 0.045
			mass = 1860.0
			_drive_acceleration = 10.15
			_brake_deceleration = 13.0
			_steering_response = 7.1
			_steering_gain = 0.14
			_parking_steering_gain = 0.26
			_maximum_yaw = 1.06
			_drift_yaw = 1.21
			_wheel_radius = 0.393
			_body_lean = 0.19
		5:
			size = Vector3(2.40, 2.62, 5.24)
			mass = 3100.0
			_drive_acceleration = 7.9
			_brake_deceleration = 17.0
			_steering_response = 8.0
			_steering_gain = 0.12
			_parking_steering_gain = 0.24
			_maximum_yaw = 0.94
			_drift_yaw = 1.05
			_road_grip = 8.3
			_sliding_grip = 1.65
			_wheel_radius = 0.47
			_body_lean = 0.15
			cockpit_eye = Vector3(-0.38, 1.095, -2.44)
			chase_scale = 1.25
		6:
			size = Vector3(2.30, 2.66, 4.30)
			collision_center_z = -0.07
			mass = 4400.0
			_drive_acceleration = 4.8
			_brake_deceleration = 15.5
			_steering_response = 7.4
			_steering_gain = 0.115
			_parking_steering_gain = 0.30
			_maximum_yaw = 0.88
			_drift_yaw = 0.91
			_road_grip = 10.5
			_sliding_grip = 3.8
			_wheel_radius = 0.52
			_body_lean = 0.045
			cockpit_eye = Vector3(0.0, 1.225, -0.38)
			chase_scale = 1.19
		7:
			size = Vector3(2.40, 2.64, 6.50)
			mass = 5100.0
			_drive_acceleration = 6.8
			_brake_deceleration = 16.0
			_steering_response = 10.7
			_steering_gain = 0.10
			_parking_steering_gain = 0.205
			_maximum_yaw = 0.80
			_drift_yaw = 0.93
			_road_grip = 8.6
			_sliding_grip = 2.3
			_wheel_radius = 0.44
			_body_lean = 0.16
			cockpit_eye = Vector3(-0.54, 1.085, -3.10)
			chase_scale = 1.46
		8:
			size = Vector3(2.48, 2.14, 4.64)
			mass = 6400.0
			_drive_acceleration = 6.1
			_brake_deceleration = 22.5
			_steering_response = 11.0
			_steering_gain = 0.17
			_parking_steering_gain = 0.39
			_maximum_yaw = 1.14
			_drift_yaw = 1.18
			_road_grip = 13.0
			_sliding_grip = 5.8
			_wheel_radius = 0.40
			_body_lean = 0.032
			cockpit_eye = Vector3(0.0, 1.225, -0.60)
			chase_scale = 1.18
		9:
			size = Vector3(3.12, 3.82, 11.68) * RAIL_SCALE
			collision_center_z = -0.06 * RAIL_SCALE
			mass = 8200.0
			_drive_acceleration = 5.7
			_brake_deceleration = 13.6
			_steering_response = 14.0
			_steering_gain = 0.095
			_parking_steering_gain = 0.20
			_maximum_yaw = 0.77
			_drift_yaw = 0.85
			_road_grip = 11.7
			_sliding_grip = 3.2
			_wheel_radius = RAIL_STOCK.WHEEL_RADIUS * RAIL_SCALE
			cockpit_eye = RAIL_STOCK.CAB_EYE * RAIL_SCALE - Vector3.UP * 0.675
			chase_scale = 1.65
		OFFROAD_PICKUP:
			size = Vector3(1.35, 1.40, 3.60)
			_wheel_radius = 0.312
			cockpit_eye = Vector3(-0.255, 0.43, 0.055)
	if VEHICLE_BODYWORK.CHASSIS.has(vehicle_index):
		var spec: Dictionary = VEHICLE_BODYWORK.CHASSIS[vehicle_index]
		size = spec.size
		collision_center_z = spec.get("center_z", 0.0)
		mass = spec.mass
		_drive_acceleration = spec.acceleration
		_brake_deceleration = spec.braking
		_parking_steering_gain = spec.parking_steer
		_steering_gain = spec.road_steer
		_maximum_yaw = spec.yaw
		_drift_yaw = spec.yaw * 1.12
		_steering_response = maxf(6.0, size.z * 1.7)
		_wheel_radius = spec.radius
		_body_lean = spec.lean
		match vehicle_index:
			VEHICLE_BODYWORK.Kind.FAMILY_SEDAN:
				_road_grip = 11.5
			VEHICLE_BODYWORK.Kind.PASSENGER_VAN:
				_grip_axle_z = -float(spec.rear_axle)
			VEHICLE_BODYWORK.Kind.FORKLIFT:
				_grip_axle_z = -float(spec.front_axle)
			VEHICLE_BODYWORK.Kind.METRO_TAXI:
				_road_grip = 11.2
			VEHICLE_BODYWORK.Kind.METRO_BUS:
				_road_grip = 8.6
				_sliding_grip = 2.2
			VEHICLE_BODYWORK.Kind.DELIVERY_SCOOTER:
				_road_grip = 12.0
				_sliding_grip = 3.4
				_wheels_per_axle = 1
		_speed_limit = spec.get("speed_limit", INF)
		chase_scale = spec.get("chase_scale", clampf(size.z / 4.35, 0.96, 1.52))
		cockpit_eye = spec.get("cockpit_eye", Vector3(-size.x * 0.19, size.y * 0.73 - 0.675, -spec.front_axle * 0.92))
	if not is_aircraft and (is_scooter or _top_speed(_drive_acceleration) * THREE_SPEED[0] * 3.6 >= FIVE_SPEED_THRESHOLD_KPH):
		_gear_ratios = FIVE_SPEED
	if not is_scooter:
		flight_profile = FlightProfile.new(vehicle_index, size.z)
	if not _paint_selected:
		_paint_color = DEFAULT_PAINT[vehicle_index]
	var main_wheel := Vector3(0.91, -1.0, -0.72)
	if is_aircraft:
		_airplane = AIRPLANE.new()
		_airplane.kind = AIRCRAFT_KINDS[vehicle_index]
		mass = 840.0
		_drive_acceleration = 9.6
		_brake_deceleration = 14.4
		_steering_response = 11.0
		_steering_gain = 0.11
		_parking_steering_gain = 0.255
		_maximum_yaw = 0.96
		_drift_yaw = 1.19
		_road_grip = 6.5
		_sliding_grip = 1.38
		match _airplane.kind:
			AIRPLANE.Kind.SINGLE:
				cockpit_eye = PLANE_LIFT + Vector3(0, 0.77, -0.6)
				chase_scale = 1.55
			AIRPLANE.Kind.BIPLANE:
				cockpit_eye = PLANE_LIFT + Vector3(0, 0.65, 0.48)
				chase_scale = 1.55
				main_wheel = Vector3(0.88, -1.0, -1.03)
			AIRPLANE.Kind.TWIN_TURBOPROP:
				cockpit_eye = PLANE_LIFT + Vector3(0, 0.72, -2.75)
				chase_scale = 1.85
				main_wheel = Vector3(0.99, -1.0, 0.47)
			AIRPLANE.Kind.JET:
				cockpit_eye = PLANE_LIFT + Vector3(0, 0.78, -3.35)
				chase_scale = 1.95
				main_wheel = Vector3(1.36, -1.0, 0.75)
		_airplane.set_paint(_paint_color)
		model = _airplane
		model.position = PLANE_LIFT
	elif vehicle_index == 9:
		_rail_stock = RAIL_STOCK.new()
		_rail_stock.build_locomotive()
		_rail_stock.locomotive_paint.albedo_color = _paint_color
		model = _rail_stock
		model.scale = Vector3.ONE * RAIL_SCALE
	elif vehicle_index == OFFROAD_PICKUP:
		_offroad_bodywork = OFFROAD_BODYWORK.new(_paint_color)
		model = _offroad_bodywork.model
		model.scale = Vector3.ONE * 1.25
		_brake_material = _offroad_bodywork.brake
	elif is_scooter:
		scooter = SCOOTER_BODYWORK.new(vehicle_index, _wheel_radius, _paint_color)
		model = scooter.model
		_brake_material = scooter.brake
	elif VEHICLE_BODYWORK.CHASSIS.has(vehicle_index):
		_fleet_bodywork = VEHICLE_BODYWORK.new(vehicle_index, _wheel_radius, _paint_color, block_taxi)
		model = _fleet_bodywork.model
		_brake_material = _fleet_bodywork.brake
	elif vehicle_index >= 5:
		_fleet_bodywork = FLEET_BODYWORK.new(vehicle_index, _wheel_radius, _paint_color)
		model = _fleet_bodywork.model
		_brake_material = _fleet_bodywork.brake
	elif vehicle_index >= 2:
		_emergency_bodywork = EMERGENCY_BODYWORK.new(vehicle_index, _wheel_radius, _paint_color)
		model = _emergency_bodywork.model
		_brake_material = _emergency_bodywork.brake
	else:
		model = BODYWORK.pickup(_paint_color) if pickup else BODYWORK.comet(_paint_color)
		model.scale = Vector3.ONE * 1.25
		_brake_material = BODYWORK.material(Color("9d2325"))
		_brake_material.emission_enabled = true
		_brake_material.emission = Color(1.0, 0.035, 0.01)
	model.name = "Model"
	if _airplane == null:
		model.position.y = -0.675
	if _rail_stock == null and _airplane == null:
		model.rotation.y = PI
		_body = model.get_node("body") as MeshInstance3D
		for wheel_name: String in (SCOOTER_BODYWORK.WHEEL_NAMES if is_scooter else BODYWORK.WHEEL_NAMES):
			_wheels.append(model.get_node(wheel_name) as Node3D)
	_damage_body = _body if _body != null else model
	if is_scooter:
		_damage_body = scooter.shell
	_undamaged_scale = _damage_body.scale
	add_child(model)
	if is_aircraft:
		_build_aircraft_hulls()
	else:
		_road_hull = _add_hull(size, Vector3(0.0, size.y * 0.5 - 0.675, collision_center_z))
	set_exterior(_exterior_fitted)
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.2, 0.14, 0.05) if pickup else Vector3(0.29, 0.071, 0.029)
	for wheel_index in _wheels_per_axle:
		var side := -1.0 if wheel_index == 0 else 1.0
		if vehicle_index <= 1:
			var lamp_pos := Vector3(side * 0.57, 0.28, -1.415) if pickup else Vector3(side * 0.366, 0.358, -1.555)
			BODYWORK.part(_body, lamp_pos, lamp, _brake_material)
			if not pickup:
				BODYWORK.block(_body, Vector3(side * 0.142, 0.358, -1.553), Vector3(0.078, 0.048, 0.022), Color("e5ad65"))
		var smoke := CPUParticles3D.new()
		smoke.emitting = false
		smoke.amount = SMOKE_PARTICLES
		smoke.lifetime = 0.75
		smoke.local_coords = false
		smoke.position = Vector3(side * (0.6875 if pickup else 0.805), -0.49, 0.821 if pickup else 1.1925)
		if _airplane != null:
			smoke.position = PLANE_LIFT + Vector3(side * main_wheel.x, main_wheel.y, main_wheel.z)
		elif _rail_stock != null:
			smoke.position = model.transform * Vector3(side * 0.72, 0.12, 4.2)
		elif vehicle_index >= 2:
			var rear_wheel := _wheels[_wheels_per_axle + wheel_index]
			smoke.position = model.transform * rear_wheel.position - Vector3.UP * _wheel_radius * 0.6
		smoke.direction = Vector3.UP
		smoke.spread = 65.0
		smoke.gravity = Vector3(0.0, 0.6, 0.0)
		smoke.initial_velocity_min = 0.25
		smoke.initial_velocity_max = 0.8
		smoke.scale_amount_min = 0.3
		smoke.scale_amount_max = 0.75
		var smoke_gradient := Gradient.new()
		smoke_gradient.set_color(0, Color(0.66, 0.72, 0.8, 0.4))
		smoke_gradient.set_color(1, Color(0.66, 0.72, 0.8, 0.0))
		smoke.color_ramp = smoke_gradient
		var smoke_material := StandardMaterial3D.new()
		smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smoke_material.vertex_color_use_as_albedo = true
		smoke_material.albedo_texture = SMOKE_TEXTURE
		var smoke_quad := QuadMesh.new()
		smoke_quad.material = smoke_material
		smoke.mesh = smoke_quad
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smoke)
		_smoke.append(smoke)

	var skid_mesh := PlaneMesh.new()
	skid_mesh.size = Vector2.ONE
	var skid_material := BODYWORK.material(Color("1d1511"))
	skid_material.roughness = 1.0
	skid_mesh.material = skid_material
	_skid_marks = MultiMesh.new()
	_skid_marks.transform_format = MultiMesh.TRANSFORM_3D
	_skid_marks.mesh = skid_mesh
	_skid_marks.instance_count = SKID_CAPACITY
	_skid_marks.visible_instance_count = 0
	var trail := MultiMeshInstance3D.new()
	trail.name = "SkidMarks"
	trail.multimesh = _skid_marks
	trail.top_level = true
	trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	trail.global_transform = Transform3D.IDENTITY


func _build_aircraft_hulls() -> void:
	if _airplane.kind == AIRPLANE.Kind.SINGLE:
		_add_hull(Vector3(1.12, 1.37, 6.24), PLANE_LIFT + Vector3(0.0, 0.13, 0.12))
		_add_hull(Vector3(8.1, 0.30, 2.04), PLANE_LIFT + Vector3(0.0, -0.12, -0.14))
		_add_hull(Vector3(2.92, 0.16, 1.34), PLANE_LIFT + Vector3(0.0, 0.30, 2.58))
		_add_hull(Vector3(0.16, 1.08, 1.1), PLANE_LIFT + Vector3(0.0, 0.80, 2.68))
		var wheelset := _add_hull(Vector3(2.02, 0.63, 0.66), PLANE_LIFT + Vector3(0.0, -0.785, -0.72))
		wheelset.set_meta(&"road_wheelset", true)
		return
	var world_to_body := global_transform.affine_inverse()
	for part in _airplane.collision_meshes:
		var collision := CollisionShape3D.new()
		collision.shape = part.mesh.create_convex_shape()
		collision.transform = world_to_body * part.global_transform
		if part.mesh is CylinderMesh:
			collision.set_meta(&"gear_radius", (part.mesh as CylinderMesh).bottom_radius)
		add_child(collision)


func hull_footprint() -> PackedVector3Array:
	var corners := PackedVector3Array()
	for collider in get_children():
		if collider is CollisionShape3D and collider.shape is BoxShape3D:
			var half: Vector3 = collider.shape.size * 0.5
			for x: float in [-half.x, half.x]:
				for z: float in [-half.z, half.z]:
					corners.append(collider.transform * Vector3(x, 0, z))
	return corners


static func footprint_bounds(corners: PackedVector3Array, pose: Transform3D) -> Rect2:
	var first := pose * corners[0]
	var bounds := Rect2(Vector2(first.x, first.z), Vector2.ZERO)
	for corner in corners:
		var point := pose * corner
		bounds = bounds.expand(Vector2(point.x, point.z))
	return bounds


func _add_hull(size: Vector3, centre: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = centre
	add_child(collision)
	return collision


func make_flight_hulls() -> Array[CollisionShape3D]:
	var hulls: Array[CollisionShape3D] = []
	flight_support_points.clear()
	for child in get_children():
		if not child is CollisionShape3D or child.has_meta(&"road_wheelset"):
			continue
		var hull := CollisionShape3D.new()
		hull.transform = child.transform
		hull.shape = child.shape
		if child.has_meta(&"gear_radius"):
			hull.set_meta(&"landing_gear", true)
			flight_support_points.append(hull.position - Vector3.UP * float(child.get_meta(&"gear_radius")))
		elif not is_aircraft:
			var chassis := child.shape.duplicate() as BoxShape3D
			var clearance := minf(0.26, _wheel_radius * 0.66)
			chassis.size.y -= clearance
			hull.position.y += clearance * 0.5
			hull.shape = chassis
		hulls.append(hull)
	if is_aircraft and _airplane.kind == AIRPLANE.Kind.SINGLE:
		for wheel in _airplane.collision_meshes:
			var tyre := wheel.mesh as CylinderMesh
			hulls.append(_flight_wheel(to_local(wheel.global_position), tyre.bottom_radius, tyre.height))
	elif _rail_stock != null:
		for z: float in [-2.7, 2.7]:
			for side: float in [-1.0, 1.0]:
				hulls.append(_flight_wheel(Vector3(side * 0.7175 * RAIL_SCALE, _wheel_radius - 0.675, z), _wheel_radius, 0.135 * RAIL_SCALE))
	elif not is_aircraft:
		for wheel in _wheels:
			var center := model.transform * wheel.position
			center.y = _wheel_radius - 0.675
			hulls.append(_flight_wheel(center, _wheel_radius, _wheel_radius * 0.55))
	return hulls


func _flight_wheel(center: Vector3, radius: float, width: float) -> CollisionShape3D:
	var tire := CylinderShape3D.new()
	tire.radius = radius
	tire.height = width
	var hull := CollisionShape3D.new()
	hull.shape = tire
	hull.position = center
	hull.rotation.z = PI * 0.5
	hull.set_meta(&"landing_gear", true)
	flight_support_points.append(center - Vector3.UP * radius)
	return hull


func begin_flight_drive(pose: Transform3D, motion: Vector3, contacts: Dictionary) -> void:
	_pending_reset = false
	_flight_driving = true
	_contact_ids = contacts.duplicate()
	flight_obstacle_contacts = contacts.duplicate()
	flight_terrain_support = Vector3.ZERO
	flight_touched_water = false
	global_transform = pose
	reset_physics_interpolation()
	process_mode = Node.PROCESS_MODE_INHERIT
	freeze = false
	linear_velocity = motion
	angular_velocity = Vector3.ZERO
	sleeping = false
	grounded = false
	obstacle_contact = false
	reverse_gear = false
	_brake_hold_time = 0.0
	_previous_throttle = 0.0
	_drift_grip_loss = 0.0
	speed_kph = motion.length() * 3.6
	show()
	set_physics_process(true)


func end_flight_drive() -> void:
	_flight_driving = false
	flight_terrain_support = Vector3.ZERO
	freeze = true
	process_mode = Node.PROCESS_MODE_DISABLED
	set_physics_process(false)
	set_controls(0.0, 0.0, 0.0)
	stop_slip_feedback()
	hide()


func set_flight_drive_paused(value: bool) -> void:
	if value:
		var pose := global_transform
		_flight_pause_velocity = linear_velocity
		_flight_pause_spin = angular_velocity
		set_controls(0.0, 0.0, 0.0)
		stop_slip_feedback()
		freeze = true
		PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, pose)
	else:
		freeze = false
		linear_velocity = _flight_pause_velocity
		angular_velocity = _flight_pause_spin
	set_physics_process(not value)


func set_exterior(fitted: bool) -> void:
	if is_scooter:
		return
	_exterior_fitted = fitted
	if model == null:
		return
	if fitted and _exterior == null:
		_exterior = EXTERIOR.build(vehicle_index, block_taxi)
		var mount: Node3D = _body if _body != null else model
		mount.add_child(_exterior)
	elif _exterior != null:
		_exterior.visible = fitted


func advance_flight_visual(delta: float) -> void:
	if _airplane != null:
		_airplane.advance_propeller(delta)
	if _emergency_bodywork != null:
		_emergency_bodywork.update_beacons(delta)


func set_controls(steering: float, throttle: float, brake: float, drive_tier: int = forward_gears, tilt_steering := false) -> void:
	_tilt_steering = tilt_steering
	_steering = clampf(steering, -1.0, 1.0)
	_throttle = clampf(throttle, -1.0, 1.0)
	_brake = clampf(brake, 0.0, 1.0)
	_drive_tier = clampi(drive_tier, 1, forward_gears)


func set_paint(color: Color) -> void:
	if is_scooter:
		return
	_paint_color = color
	_paint_selected = true
	if model == null:
		return
	if _airplane != null:
		_airplane.set_paint(color)
	elif _rail_stock != null:
		_rail_stock.locomotive_paint.albedo_color = color
	elif _offroad_bodywork != null:
		_offroad_bodywork.set_paint(color)
	elif _fleet_bodywork != null:
		_fleet_bodywork.accent.albedo_color = color
	elif _emergency_bodywork != null:
		_emergency_bodywork.accent.albedo_color = color
	elif vehicle_index == 0:
		(_body.material_override as ShaderMaterial).set_shader_parameter("paint_color", color)
	else:
		(_body.material_override as StandardMaterial3D).albedo_color = color


func set_work_pose(deployment: float, swing: float = 0.0, cycle: float = 0.0) -> void:
	if _fleet_bodywork != null:
		_fleet_bodywork.set_work_pose(clampf(deployment, 0.0, 1.0), swing, cycle)


func crane_pivot_world() -> Vector3:
	return (_fleet_bodywork as VEHICLE_BODYWORK).joint.global_position


func reach_with_crane(target: Vector3, outriggers: float) -> void:
	(_fleet_bodywork as VEHICLE_BODYWORK).reach_with_crane(_fleet_bodywork.body.to_local(target), outriggers)


func reach_with_excavator(target: Vector3, curl: float, deployment := 1.0) -> void:
	(_fleet_bodywork as VEHICLE_BODYWORK).reach_with_excavator(_fleet_bodywork.body.to_local(target), curl, deployment)


func work_tip_world() -> Vector3:
	if _fleet_bodywork != null and _fleet_bodywork.work_tip != null:
		return _fleet_bodywork.work_tip.global_position
	return global_position


func set_beacons(active: bool) -> void:
	if _emergency_bodywork != null:
		_emergency_bodywork.set_beacons(active)


func set_taxi_occupied(occupied: bool) -> void:
	if _fleet_bodywork is VEHICLE_BODYWORK:
		(_fleet_bodywork as VEHICLE_BODYWORK).set_taxi_occupied(occupied)


func resolve_free_drive_impact(strength: float, target: PhysicsBody3D, normal: Vector3) -> void:
	if target.has_method(&"apply_crash_impact"):
		_impact_cue = target.call(&"apply_crash_impact", strength, -normal, _impact_contact)
	if not damage_enabled:
		return
	var absorbed_speed := strength / mass
	if target is RigidBody3D and not target.freeze:
		absorbed_speed *= target.mass / (target.mass + mass)
	var safe_speed := 4.0 + mass * 0.0009
	var added := clampf((absorbed_speed - safe_speed) / CRUSH_SPEED_RANGE, 0.0, 1.0 - damage)
	if added == 0.0:
		return
	damage = minf(1.0, damage + added)
	var hit_side := model.global_basis.orthonormalized().inverse() * -normal
	if damage >= 1.0:
		_damage_body.scale = _undamaged_scale
		var contact := model.to_local(_impact_contact) if _impact_contact.is_finite() else Vector3.ZERO
		_wreck_bodywork = WRECK_BODYWORK.new()
		var corner := _wreck_bodywork.fold(model, _damage_body, _wheels, hit_side, contact)
		wreck_corner_direction = model.global_basis.orthonormalized() * corner
		stop_slip_feedback()
	else:
		var crush := Vector3(0.22 * absf(hit_side.x), 0.18, 0.25 * absf(hit_side.z))
		_damage_body.scale -= _undamaged_scale * crush * added
	if _engine_smoke == null:
		_engine_smoke = _smoke[0].duplicate(0) as CPUParticles3D
		_engine_smoke.name = "EngineSmoke"
		_engine_smoke.spread = 16.0
		_engine_smoke.initial_velocity_min = 1.6
		_engine_smoke.initial_velocity_max = 2.4
		_engine_smoke.gravity = Vector3.UP * 0.9
		_engine_smoke.lifetime = 1.45
		_engine_smoke.color_ramp = Gradient.new()
		add_child(_engine_smoke)
	var engine := Vector3(0.18, cockpit_eye.y, cockpit_eye.z - 0.7)
	if is_scooter:
		engine = model.transform * Vector3(0.14, 0.42, -0.54)
	if _wreck_bodywork != null:
		engine = model.transform * _wreck_bodywork.folded_point(model.transform.affine_inverse() * engine)
	_engine_smoke.position = engine
	_update_engine_smoke()


func apply_flight_impact(relative_normal_speed: float, target: PhysicsBody3D, normal: Vector3, point: Vector3) -> void:
	_impact_contact = point
	_impact_cue = target.get_meta(&"impact_sound_cue", &"")
	resolve_free_drive_impact(mass * relative_normal_speed, target, normal)
	if damage < 1.0 and relative_normal_speed > 0.2:
		impact_sound.emit(relative_normal_speed, _impact_cue)
	_impact_contact = Vector3.INF


func _update_engine_smoke() -> void:
	_engine_smoke.visible = _effect_intensity > 0.0
	_engine_smoke.emitting = damage > 0.0 and _effect_intensity > 0.0
	var soot := Color("aaa69b").lerp(Color("383732"), damage)
	_engine_smoke.color_ramp.set_color(0, Color(soot, (0.44 + 0.42 * damage) * _effect_intensity))
	_engine_smoke.color_ramp.set_color(1, Color(soot, 0.0))
	_engine_smoke.scale_amount_min = 0.44 + damage * 0.42
	_engine_smoke.scale_amount_max = 0.69 + damage * 0.65


func road_footprint() -> Rect2:
	var half_size := (_road_hull.shape as BoxShape3D).size * 0.5
	var bounds := _road_hull.global_transform * AABB(-half_size, half_size * 2.0)
	return Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)


func repair_damage() -> void:
	if damage > 0.0:
		damage = 0.0
		if _wreck_bodywork != null:
			_wreck_bodywork.restore()
			_wreck_bodywork = null
			wreck_corner_direction = Vector3.ZERO
		_damage_body.scale = _undamaged_scale
		_engine_smoke.restart()
		_engine_smoke.emitting = false


func reset_to(spawn: Transform3D) -> void:
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	center_of_mass_mode = CENTER_OF_MASS_MODE_AUTO
	repair_damage()
	if scooter != null:
		model.rotation.z = 0.0
		scooter.cancel_handoff()
	set_work_pose(0.0)
	set_taxi_occupied(false)
	_reset_transform = spawn
	_pending_reset = true
	if is_inside_tree():
		global_transform = spawn
		reset_physics_interpolation()
	else:
		transform = spawn
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	set_controls(0.0, 0.0, 0.0)
	reverse_gear = false
	_brake_hold_time = 0.0
	_previous_throttle = 0.0
	_contact_ids.clear()
	_impact_sound_contacts.clear()
	_drift_grip_loss = 0.0
	_impact_cooldown = 0.2
	speed_kph = 0.0
	drift_strength = 0.0
	slip_angle = 0.0
	engine_load = 0.0
	grounded = false
	obstacle_contact = false
	suspension_compression = 0.0
	_suspension_velocity = 0.0
	_previous_vertical_speed = 0.0
	if _skid_marks != null:
		_skid_marks.visible_instance_count = 0
		_skid_cursor = 0
	stop_slip_feedback()


func set_smoke_density(density: float) -> void:
	var amount := ceili(SMOKE_PARTICLES * density)
	for smoke in _smoke:
		smoke.amount = amount
	if _engine_smoke != null:
		_engine_smoke.amount = amount


func set_effect_intensity(intensity: float) -> void:
	_effect_intensity = intensity
	if _engine_smoke != null:
		_update_engine_smoke()
	for smoke: CPUParticles3D in _smoke:
		smoke.color_ramp.set_color(0, Color(0.66, 0.72, 0.8, 0.4 * intensity))
	$SkidMarks.visible = intensity > 0.0
	if intensity == 0.0:
		stop_slip_feedback()


func stop_slip_feedback() -> void:
	_last_skid_points.clear()
	for smoke: CPUParticles3D in _smoke:
		smoke.hide()
		smoke.restart()
		smoke.emitting = false


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var delta := state.step
	if _pending_reset:
		state.transform = _reset_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_pending_reset = false
		return
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	for source_id in _impact_sound_contacts.keys():
		_impact_sound_contacts[source_id] -= delta
		if _impact_sound_contacts[source_id] <= 0.0:
			_impact_sound_contacts.erase(source_id)
	grounded = false
	obstacle_contact = false
	var support_normal := Vector3.ZERO
	var current_contacts: Dictionary = {}
	var obstacles: Dictionary = {}
	var new_impacts: Dictionary[PhysicsBody3D, Dictionary] = {}
	var observe_road := not _flight_driving and road_contact.has_connections()
	var impact_speed: float = 0.0
	var impact_direction := Vector3.ZERO
	for index: int in state.get_contact_count():
		var normal := state.get_contact_local_normal(index).normalized()
		var target := state.get_contact_collider_object(index) as PhysicsBody3D
		var terrain := target != null and target.is_in_group(&"driving_terrain")
		if normal.y > 0.6:
			grounded = true
			if (free_drive_impacts or _flight_driving) and terrain:
				support_normal += normal
			_ground_height = state.get_contact_collider_position(index).y
		if normal.y <= 0.6 or target is RigidBody3D:
			obstacle_contact = true
		var collider_id := state.get_contact_collider_id(index)
		current_contacts[collider_id] = true
		var source_id := collider_id
		var flight_obstacle := _flight_driving and target != null and not (terrain and normal.y > 0.6)
		if flight_obstacle:
			if target.is_in_group(&"flight_water"):
				flight_touched_water = true
				flight_obstacle = false
			else:
				obstacles[collider_id] = true
		var road_obstacle := not _flight_driving and free_drive_impacts and target != null
		if road_obstacle:
			source_id = target.get_meta(&"impact_sound_source_id", collider_id)
			if _impact_sound_contacts.has(source_id):
				_impact_sound_contacts[source_id] = PROP_IMPACT_RELEASE if target is RigidBody3D else IMPACT_COOLDOWN
		var previous_contact := flight_obstacle_contacts.has(collider_id) if flight_obstacle else _contact_ids.has(collider_id)
		if not previous_contact:
			var relative_velocity := state.get_contact_local_velocity_at_position(index) - state.get_contact_collider_velocity_at_position(index)
			var closing_speed := maxf(0.0, -relative_velocity.dot(normal))
			if (road_obstacle or flight_obstacle or (observe_road and target != null)) and closing_speed > 0.0:
				if not new_impacts.has(target) or closing_speed > new_impacts[target].speed:
					new_impacts[target] = {"speed": closing_speed, "contact": index, "source_id": source_id}
			if closing_speed > impact_speed:
				impact_speed = closing_speed
				impact_direction = normal
	_contact_ids = current_contacts
	if _flight_driving:
		flight_obstacle_contacts = obstacles
		flight_terrain_support = support_normal.normalized()
	for target in new_impacts:
		var hit := new_impacts[target]
		if _flight_driving:
			if damage < 1.0:
				apply_flight_impact(hit.speed, target, state.get_contact_local_normal(hit.contact).normalized(), state.get_contact_collider_position(hit.contact))
			continue
		var normal := state.get_contact_local_normal(hit.contact).normalized()
		var point := state.get_contact_collider_position(hit.contact)
		if observe_road:
			road_contact.emit(target, state.get_contact_local_velocity_at_position(hit.contact),
				state.get_contact_collider_velocity_at_position(hit.contact), normal, point)
		if not free_drive_impacts:
			continue
		_impact_contact = point
		_impact_cue = target.get_meta(&"impact_sound_cue", &"")
		free_drive_impact.emit(target, mass * hit.speed, normal)
		var destruction := _impact_cue.ends_with("_break") or _impact_cue == &"wall_collapse"
		if destruction or (hit.speed > MIN_IMPACT_SPEED and not _impact_sound_contacts.has(hit.source_id)):
			_impact_sound_contacts[hit.source_id] = PROP_IMPACT_RELEASE if target is RigidBody3D else IMPACT_COOLDOWN
			impact_sound.emit(hit.speed, _impact_cue)
		_impact_contact = Vector3.INF
	if impact_speed > MIN_IMPACT_SPEED and _impact_cooldown <= 0.0:
		collision_event.emit(impact_speed, impact_direction)
		if not free_drive_impacts and not _flight_driving:
			impact_sound.emit(impact_speed, &"")
		_impact_cooldown = IMPACT_COOLDOWN
	var road_up := Vector3.UP
	if not support_normal.is_zero_approx():
		road_up = support_normal.normalized()
		if road_up.y > 0.9999:
			road_up = Vector3.UP
		_align_to_ground(state, road_up)
	var forward := -state.transform.basis.z
	var right := state.transform.basis.x
	var travel_velocity := state.linear_velocity.slide(road_up)
	var speed := travel_velocity.length()
	var forward_speed := travel_velocity.dot(forward)
	var lateral_speed := travel_velocity.dot(right)
	speed_kph = speed * 3.6
	slip_angle = atan2(lateral_speed, maxf(absf(forward_speed), 0.1)) if speed > 0.5 else 0.0
	var counter_steering := _steering * lateral_speed > 0.5
	var drive_power := 0.0 if damage >= 1.0 else 1.0 - damage * 0.72
	var brake_tap := _brake_hold_time > 0.0 and _brake_hold_time <= 0.30 and _brake <= 0.08 and absf(_steering) >= 0.30
	var lifting := _previous_throttle > 0.35 and _throttle < 0.1 and not braking and _brake_hold_time == 0.0
	_brake_hold_time = _brake_hold_time + delta if _brake > 0.08 else 0.0
	if grounded:
		if forward_speed >= 8.0 and not reverse_gear and _throttle >= 0.0 and (brake_tap or (lifting and absf(_steering) > 0.18)):
			_drift_grip_loss = 1.0
			if brake_tap:
				state.apply_torque_impulse(-road_up * _steering * mass * 0.85)
		else:
			var recovery := 0.4 + (1.4 if counter_steering else 0.0) + (0.8 if absf(_steering) < 0.12 else 0.0)
			_drift_grip_loss = move_toward(_drift_grip_loss, 0.0, recovery * delta)
		if speed < 5.0:
			_drift_grip_loss = move_toward(_drift_grip_loss, 0.0, 3.0 * delta)
		var grip := lerpf(_road_grip, _sliding_grip, _drift_grip_loss)
		var axle_slip := lateral_speed + state.angular_velocity.dot(road_up) * _grip_axle_z * (1.0 - _road_steering_blend(speed))
		var lateral_acceleration := clampf(-axle_slip * grip, -22.0, 22.0)
		state.apply_central_force(right * lateral_acceleration * mass)
		var drag := ROLLING_RESISTANCE + speed * speed * AIR_DRAG
		var braking_deceleration := _brake * _brake_deceleration
		if not braking and _throttle != 0.0:
			var request_reverse := _throttle < 0.0
			if request_reverse != reverse_gear and speed > 0.4:
				braking_deceleration = absf(_throttle) * _brake_deceleration * drive_power
			else:
				reverse_gear = request_reverse
				var acceleration := _gear_acceleration(speed, forward_speed, drag)
				state.apply_central_force(forward * _throttle * drive_power * acceleration * mass)
		var parking_speed := 0.1 if road_up == Vector3.UP else 0.35
		if _brake > 0.1 and speed < parking_speed:
			state.linear_velocity = state.linear_velocity.project(road_up)
			state.apply_central_force(-state.total_gravity.slide(road_up) * mass)
		elif speed > 0.01:
			var resistance := drag + braking_deceleration
			state.apply_central_force(-travel_velocity.normalized() * minf(resistance, speed / delta) * mass)
		var yaw_limit := lerpf(_maximum_yaw, _drift_yaw, _drift_grip_loss)
		var road_blend := _road_steering_blend(speed)
		var gain := lerpf(_parking_steering_gain, _steering_gain, road_blend)
		var response := _steering_response * (lerpf(1.0, 2.5, road_blend) if _tilt_steering else 1.0)
		var target_yaw := -_steering * minf(absf(forward_speed) * gain, yaw_limit) * signf(forward_speed)
		state.apply_torque(road_up * (target_yaw - state.angular_velocity.dot(road_up)) * mass * response)
	_previous_throttle = _throttle
	drift_strength = clampf(absf(slip_angle) / 0.65, 0.0, 1.0) * clampf((speed - 4.0) / 8.0, 0.0, 1.0) if grounded else 0.0
	engine_load = clampf(absf(_throttle) * drive_power * (1.0 - _brake) * 0.7 + speed / 40.0 * 0.3, 0.0, 1.0)


func _top_speed(power: float) -> float:
	return minf(sqrt((power - ROLLING_RESISTANCE) / AIR_DRAG), _speed_limit)


func _gear_acceleration(speed: float, forward_speed: float, drag: float) -> float:
	if reverse_gear:
		var reverse_limit := minf(5.72, _speed_limit * 0.6)
		return clampf((forward_speed + reverse_limit) * 3.0, 0.0, 3.6)
	var power := _drive_acceleration * forward_drive_scale
	var acceleration := power * clampf(_speed_limit - speed, 0.0, 1.0)
	if _drive_tier == forward_gears:
		return acceleration
	var limit := _top_speed(power) * _gear_ratios[_drive_tier - 1]
	return minf(acceleration, maxf(-3.0, drag + (limit - speed) * 2.0))


func _align_to_ground(state: PhysicsDirectBodyState3D, up: Vector3) -> void:
	var chassis := state.transform
	var level := up == Vector3.UP and chassis.basis.y.y > 0.9999
	if axis_lock_angular_x != level:
		axis_lock_angular_x = level
		axis_lock_angular_z = level
	if level and chassis.basis.y.is_equal_approx(Vector3.UP):
		return
	var back := chassis.basis.z
	back.y = -(back.x * up.x + back.z * up.z) / up.y
	back = back.normalized()
	var orientation := Basis(up.cross(back), up, back)
	chassis.basis = orientation if level else chassis.basis.slerp(orientation, 1.0 - exp(-18.0 * state.step))
	state.transform = chassis
	state.angular_velocity = state.angular_velocity.project(up)


func _road_steering_blend(speed_mps: float) -> float:
	return smoothstep(3.5, 10.0, speed_mps)


func _physics_process(delta: float) -> void:
	if _wreck_bodywork != null or (scooter != null and scooter.handoff_active):
		return
	var forward_speed := linear_velocity.dot(-global_basis.z)
	var wheel_lock := lerpf(deg_to_rad(39.0), 0.5, _road_steering_blend(speed_kph / 3.6))
	_wheel_spin = fmod(_wheel_spin + forward_speed * delta / _wheel_radius, TAU)
	var steer_wheels := vehicle_index not in [6, 8, VEHICLE_BODYWORK.Kind.EXCAVATOR]
	for index: int in _wheels.size():
		var yaw := -_steering * wheel_lock if steer_wheels and index < _wheels_per_axle else 0.0
		if vehicle_index == VEHICLE_BODYWORK.Kind.FORKLIFT:
			yaw = _steering * wheel_lock if index >= _wheels_per_axle else 0.0
		_wheels[index].rotation = Vector3(_wheel_spin, yaw, 0.0)
	if _fleet_bodywork != null:
		_fleet_bodywork.update_motion(forward_speed * delta)
	if _rail_stock != null:
		_rail_stock.set_wheel_angle(-_wheel_spin)
	if scooter != null:
		var speed := absf(forward_speed)
		var limit := _body_lean * smoothstep(0.6, 14.0, speed)
		var bank := lerp_angle(model.rotation.z, _steering * limit, 1.0 - exp(-10.0 * delta))
		model.rotation.z = clampf(bank, -limit, limit)
		scooter.set_ride_pose(speed, delta)
	elif _body != null:
		var lean := -_steering * clampf(speed_kph / 100.0, 0.0, 1.0) * _body_lean
		_body.rotation.z = lerp_angle(_body.rotation.z, lean, delta * 7.0)
		_body.rotation.x = lerp_angle(_body.rotation.x, (_brake * 0.08 - _throttle * 0.035) if grounded else 0.0, delta * 5.0)
	if vehicle_index == VEHICLE_BODYWORK.Kind.FAMILY_SUV:
		var vertical_change := linear_velocity.y - _previous_vertical_speed
		_previous_vertical_speed = linear_velocity.y
		if grounded:
			_suspension_velocity += clampf(vertical_change, -4.0, 4.0) * 0.68
		_suspension_velocity -= (suspension_compression * 75.0 + _suspension_velocity * 6.5) * delta
		suspension_compression = clampf(suspension_compression + _suspension_velocity * delta, -0.14, 0.21)
		_body.position.y = -suspension_compression
	advance_flight_visual(delta)
	if _brake_material != null:
		_brake_material.emission_energy_multiplier = 3.0 if _brake > 0.05 else 0.15
	var skidding := _effect_intensity > 0.0 and grounded and drift_strength > 0.2 and speed_kph > 25.0
	for smoke: CPUParticles3D in _smoke:
		if skidding:
			smoke.show()
		smoke.emitting = skidding
	if skidding:
		_update_skid_marks()
	else:
		_last_skid_points.clear()


func _update_skid_marks() -> void:
	var points := PackedVector3Array()
	for smoke: CPUParticles3D in _smoke:
		var point := smoke.global_position
		point.y = _ground_height + 0.018
		points.append(point)
	if not _last_skid_points.is_empty():
		if points[0].distance_to(_last_skid_points[0]) < 0.36:
			return
		for index: int in points.size():
			var movement := points[index] - _last_skid_points[index]
			var tangent := movement.normalized()
			var across := Vector3.UP.cross(tangent) * lerpf(0.105, 0.24, drift_strength)
			var center := points[index].lerp(_last_skid_points[index], 0.5)
			_skid_marks.set_instance_transform(_skid_cursor, Transform3D(Basis(across, Vector3.UP, movement + tangent * 0.13), center))
			_skid_cursor = (_skid_cursor + 1) % SKID_CAPACITY
		_skid_marks.visible_instance_count = maxi(_skid_marks.visible_instance_count, _skid_cursor if _skid_cursor > 0 else SKID_CAPACITY)
	_last_skid_points = points
