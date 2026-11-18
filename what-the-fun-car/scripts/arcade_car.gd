class_name ArcadeCar
extends RigidBody3D

signal collision_event(impact: float, direction: Vector3)

const CAR_MODEL: PackedScene = preload("res://assets/cars/vehicle-truck-yellow.glb")
const SMOKE_TEXTURE: Texture2D = preload("res://assets/cars/smoke.png")
const PAINT_SHADER: Shader = preload("res://assets/cars/paint.gdshader")
const COLORMAP: Texture2D = preload("res://assets/cars/Textures/colormap.png")

var speed_kph: float = 0.0
var drift_strength: float = 0.0
var slip_angle: float = 0.0
var engine_load: float = 0.0
var grounded: bool = false

var _steering: float = 0.0
var _throttle: float = 0.0
var _brake: float = 0.0
var _previous_throttle: float = 0.0
var _drift_grip_loss: float = 0.0
var _wheel_spin: float = 0.0
var _contact_ids: Dictionary = {}
var _impact_cooldown: float = 0.0
var _pending_reset: bool = false
var _reset_transform: Transform3D = Transform3D.IDENTITY
var _body: MeshInstance3D
var _wheels: Array[Node3D] = []
var _smoke: Array[CPUParticles3D] = []
var _brake_material: StandardMaterial3D
var _paint_material: ShaderMaterial
var _paint_color := Color("ffbf40")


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
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.35, 3.6)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
	var model := CAR_MODEL.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * 1.25
	model.position.y = -0.675
	model.rotation.y = PI
	add_child(model)
	_body = model.get_node("body") as MeshInstance3D
	_paint_material = ShaderMaterial.new()
	_paint_material.shader = PAINT_SHADER
	_paint_material.set_shader_parameter("colormap", COLORMAP)
	_paint_material.set_shader_parameter("paint_color", _paint_color)
	_body.material_override = _paint_material
	for wheel_name: String in ["wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right"]:
		_wheels.append(model.get_node(wheel_name) as Node3D)
	_brake_material = StandardMaterial3D.new()
	_brake_material.albedo_color = Color(0.45, 0.025, 0.035)
	_brake_material.emission_enabled = true
	_brake_material.emission = Color(1.0, 0.035, 0.01)
	for side: float in [-1.0, 1.0]:
		var light := MeshInstance3D.new()
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.2, 0.14, 0.05)
		light.mesh = lamp
		light.material_override = _brake_material
		light.position = Vector3(side * 0.57, 0.28, -1.415)
		_body.add_child(light)
		var smoke := CPUParticles3D.new()
		smoke.emitting = false
		smoke.amount = 20
		smoke.lifetime = 0.75
		smoke.local_coords = false
		smoke.position = Vector3(side * 0.7, -0.48, 1.05)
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


func set_controls(steering: float, throttle: float, brake: float) -> void:
	_steering = clampf(steering, -1.0, 1.0)
	_throttle = clampf(throttle, 0.0, 1.0)
	_brake = clampf(brake, 0.0, 1.0)


func set_paint(color: Color) -> void:
	_paint_color = color
	if _paint_material != null:
		_paint_material.set_shader_parameter("paint_color", color)


func reset_to(spawn: Transform3D) -> void:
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
	_previous_throttle = 0.0
	_contact_ids.clear()
	_drift_grip_loss = 0.0
	_impact_cooldown = 0.2
	speed_kph = 0.0
	drift_strength = 0.0
	slip_angle = 0.0
	engine_load = 0.0
	grounded = false
	for smoke: CPUParticles3D in _smoke:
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
	grounded = false
	var current_contacts: Dictionary = {}
	var impact_speed: float = 0.0
	var impact_direction := Vector3.ZERO
	for index: int in state.get_contact_count():
		var normal := state.get_contact_local_normal(index).normalized()
		if normal.y > 0.6:
			grounded = true
		var collider_id := state.get_contact_collider_id(index)
		current_contacts[collider_id] = true
		if not _contact_ids.has(collider_id):
			var relative_velocity := state.get_contact_local_velocity_at_position(index) - state.get_contact_collider_velocity_at_position(index)
			var closing_speed := maxf(0.0, -relative_velocity.dot(normal))
			if closing_speed > impact_speed:
				impact_speed = closing_speed
				impact_direction = normal
	_contact_ids = current_contacts
	if impact_speed > 1.8 and _impact_cooldown <= 0.0:
		collision_event.emit(impact_speed, impact_direction)
		_impact_cooldown = 0.15
	var forward := -state.transform.basis.z
	var right := state.transform.basis.x
	var horizontal_velocity := Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
	var speed := horizontal_velocity.length()
	var forward_speed := horizontal_velocity.dot(forward)
	var lateral_speed := horizontal_velocity.dot(right)
	speed_kph = speed * 3.6
	slip_angle = atan2(lateral_speed, maxf(absf(forward_speed), 0.1)) if speed > 0.5 else 0.0
	var counter_steering := _steering * lateral_speed > 0.5
	if grounded:
		var lifting := _previous_throttle > 0.35 and _throttle < 0.1
		if speed > 8.0 and absf(_steering) > 0.18 and (_brake > 0.08 or lifting):
			_drift_grip_loss = 1.0
		else:
			var recovery := 0.4 + (1.4 if counter_steering else 0.0) + (0.8 if absf(_steering) < 0.12 else 0.0)
			_drift_grip_loss = move_toward(_drift_grip_loss, 0.0, recovery * delta)
		if speed < 5.0:
			_drift_grip_loss = move_toward(_drift_grip_loss, 0.0, 3.0 * delta)
		var grip := lerpf(9.0, 1.15, _drift_grip_loss)
		var lateral_acceleration := clampf(-lateral_speed * grip, -22.0, 22.0)
		state.apply_central_force(right * lateral_acceleration * mass)
		var drive := _throttle * (1.0 - clampf(_brake * 3.0, 0.0, 1.0)) * 10.5
		state.apply_central_force(forward * drive * mass)
		if speed > 0.01:
			var resistance := 0.3 + speed * speed * 0.0063 + _brake * 22.0
			state.apply_central_force(-horizontal_velocity.normalized() * minf(resistance, speed / delta) * mass)
		if _brake > 0.1 and speed < 0.1:
			state.linear_velocity = Vector3(0.0, state.linear_velocity.y, 0.0)
		var yaw_limit := lerpf(1.05, 1.35, _drift_grip_loss)
		var target_yaw := -_steering * minf(absf(forward_speed) * 0.16, yaw_limit) * signf(forward_speed)
		state.apply_torque(Vector3.UP * (target_yaw - state.angular_velocity.y) * mass * 6.0)
	_previous_throttle = _throttle
	drift_strength = clampf(absf(slip_angle) / 0.65, 0.0, 1.0) * clampf((speed - 4.0) / 8.0, 0.0, 1.0) if grounded else 0.0
	engine_load = clampf(_throttle * (1.0 - _brake) * 0.7 + speed / 40.0 * 0.3, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	var forward_speed := linear_velocity.dot(-global_basis.z)
	_wheel_spin = fmod(_wheel_spin + forward_speed * delta / 0.375, TAU)
	for index: int in _wheels.size():
		_wheels[index].rotation = Vector3(_wheel_spin, -_steering * 0.5 if index < 2 else 0.0, 0.0)
	var lean := -_steering * clampf(speed_kph / 100.0, 0.0, 1.0) * 0.12
	_body.rotation.z = lerp_angle(_body.rotation.z, lean, delta * 7.0)
	_body.rotation.x = lerp_angle(_body.rotation.x, (_brake * 0.08 - _throttle * 0.035) if grounded else 0.0, delta * 5.0)
	_brake_material.emission_energy_multiplier = 3.0 if _brake > 0.05 else 0.15
	for smoke: CPUParticles3D in _smoke:
		smoke.emitting = grounded and drift_strength > 0.2 and speed_kph > 25.0
