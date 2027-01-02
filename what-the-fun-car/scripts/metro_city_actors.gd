extends Node3D

const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const TrafficBodywork = preload("res://assets/cars/traffic_bodywork.gd")
const PEDESTRIAN_SHADER = preload("res://scripts/metro_pedestrian.gdshader")

enum SignalColor { GREEN, AMBER, RED }

const CYCLE_SECONDS := 22.0
const GREEN_SECONDS := 8.0
const AMBER_SECONDS := 2.0
const CLEAR_SECONDS := 1.0
const HALF_CYCLE := 11.0
const LAYER_CLEARANCE := 4.5
const CRASH_CLEARANCE := Vector3(12.0, LAYER_CLEARANCE, 12.0)
const TRAFFIC_SEED := 51923
const TRAFFIC_INTERVAL := 0.2
const ENTRY_RADIUS := 160.0
const PREFERRED_ENTRY := 100.0
const EXIT_RADIUS := 220.0
const DISTANT_RADIUS := 520.0
const PROXY_HORIZON := 500.0
const ENTRY_GAP := 20.0
const PROXY_LOOKAHEAD := ENTRY_GAP + 10.0
const VIRTUAL_SPEED := 12.0
const SIGNAL_GRID_CELL := 128.0
const CROSSWALK_GRID_CELL := 64.0
const TRAFFIC_PAIR_CELL := 24.0
const STATIC_ACTOR_BATCH_SIZE := 256.0
const PEDESTRIAN_BATCH_SIZE := 96.0
const MAX_OCCLUSION_RAYS := 36
const PED_NEAR_RADIUS_SQ := 160.0 * 160.0
const PED_MID_RADIUS_SQ := 300.0 * 300.0
const PROXY_INITIAL_CAPACITY := 32
const PROXY_BOUNDS := AABB(Vector3(-1200.0, -5.0, -1200.0), Vector3(2400.0, 30.0, 2400.0))
const PED_MAX_SWING := 0.55
const PED_SWING_SCALE := 1 << 16
const RIGHT_ARM := {"mesh": "arm", "joint": "right_arm", "pivot": Vector3(0.30, 1.12, 0.0), "offset": Vector3(0.0, -0.22, 0.0), "color_row": 1, "swing_scale": 0.65}
const PEDESTRIAN_PARTS := [
	{"mesh": "leg", "joint": "left_leg", "pivot": Vector3(-0.12, 0.58, 0.0), "offset": Vector3(0.0, -0.29, 0.0), "color_row": 0, "swing_scale": 1.0},
	{"mesh": "leg", "joint": "right_leg", "pivot": Vector3(0.12, 0.58, 0.0), "offset": Vector3(0.0, -0.29, 0.0), "color_row": 0, "swing_scale": 1.0},
	{"mesh": "torso", "joint": "", "pivot": Vector3.ZERO, "offset": Vector3(0.0, 0.87, 0.0), "color_row": 1, "swing_scale": 0.0},
	{"mesh": "arm", "joint": "left_arm", "pivot": Vector3(-0.30, 1.12, 0.0), "offset": Vector3(0.0, -0.22, 0.0), "color_row": 1, "swing_scale": 0.65},
	RIGHT_ARM,
	{"mesh": "head", "joint": "", "pivot": Vector3.ZERO, "offset": Vector3(0.0, 1.35, 0.0), "color_row": 2, "swing_scale": 0.0},
	{"mesh": "hat", "joint": "", "pivot": Vector3.ZERO, "offset": Vector3(0.0, 1.50, 0.0), "color_row": 3, "swing_scale": 0.0},
]

const CAR_COLORS := [
	TrafficBodywork.TAXI_YELLOW, Color("d9583b"), Color("2f8c86"), Color("f0e5c8"),
	Color("31506b"), Color("6c8e74"), Color("943c3f"), Color("b7c0c4")
]
const COAT_COLORS := [
	Color("d9583b"), Color("2f8c86"), Color("e8b241"), Color("2f4b66"),
	Color("8f3f4a"), Color("638a67"), Color("e8dec6"), Color("c87642")
]
const SKIN_COLORS := [Color("f0c7a4"), Color("d8a47f"), Color("b47c58"), Color("f5d7bc")]

class BreakableSignalPost extends BatchedStaticActor:
	const BREAK_STRENGTH := 7000.0
	const FALL_SECONDS := 0.45
	const KILL_HITSTOP := 0.04

	var track: Node3D
	var actors: Node3D
	var visual: Node3D
	var stump: MeshInstance3D
	var colliders: Array[CollisionShape3D] = []
	var lenses: Array[MeshInstance3D] = []
	var broken := false
	var _live_materials: Array[Material] = []
	var _fall_direction := Vector3.ZERO
	var _fall_angle := 0.0
	var _fall_time := 0.0
	var _hitstop := 0.0
	var _shudder_time := 0.0
	var _shudder_axis := Vector3.RIGHT

	func add_hull(shape: Shape3D, center: Vector3) -> void:
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = center
		add_child(collider)
		colliders.append(collider)

	func add_lens(lens: MeshInstance3D) -> void:
		lens.set_meta(&"skip_hit_flash", true)
		visual.add_child(lens)
		lenses.append(lens)
		_live_materials.append(lens.material_override)

	func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		if broken:
			return &""
		set_batched(false)
		if actors != null:
			actors._track_signal(self)
		var contact := point if point.is_finite() else global_position + Vector3.UP * 0.55
		var local_push := (global_basis.inverse() * direction).slide(Vector3.UP).normalized()
		if local_push.is_zero_approx():
			local_push = Vector3.BACK
		if strength < BREAK_STRENGTH:
			_shudder_axis = Vector3.UP.cross(local_push)
			if _shudder_axis.is_zero_approx():
				_shudder_axis = Vector3.RIGHT
			_shudder_time = 0.14
			if track.has_method(&"spawn_impact_feedback"):
				track.spawn_impact_feedback(contact, -direction, false, visual)
			return &"sign_hit"
		broken = true
		_shudder_time = 0.0
		_hitstop = KILL_HITSTOP
		for collider in colliders:
			collider.set_deferred(&"disabled", true)
		var unlit := StandardMaterial3D.new()
		unlit.albedo_color = Color("20282b")
		unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for lens in lenses:
			lens.material_override = unlit
		stump.show()
		_fall_direction = local_push
		var overhang := maxf(0.0, -5.0 * _fall_direction.x + 0.35 * absf(_fall_direction.z))
		_fall_angle = minf(1.53, atan2(5.17, overhang))
		track.spawn_crash_debris(contact, global_basis * _fall_direction, Color("657278"), 0.24)
		if track.has_method(&"spawn_impact_feedback"):
			track.spawn_impact_feedback(contact, -direction, true, visual)
		return &"sign_break"

	func apply_cannon_hit(direction: Vector3, point: Vector3) -> StringName:
		return apply_crash_impact(BREAK_STRENGTH, direction, point)

	func step_fall(delta: float) -> bool:
		if not broken:
			if _shudder_time <= 0.0:
				return false
			_shudder_time = maxf(0.0, _shudder_time - delta)
			if _shudder_time <= 0.0:
				visual.basis = Basis.IDENTITY
				return false
			var sway := sin(_shudder_time * 58.0) * 0.12 * (_shudder_time / 0.14)
			visual.basis = Basis(_shudder_axis, sway)
			return true
		var fall_span := FALL_SECONDS - KILL_HITSTOP
		if _fall_time >= fall_span:
			return false
		if _hitstop > 0.0:
			_hitstop = maxf(0.0, _hitstop - delta)
			return true
		_fall_time = minf(_fall_time + delta, fall_span)
		var t := _fall_time / fall_span
		var fall := t * t
		visual.basis = Basis(Vector3.UP.cross(_fall_direction), _fall_angle * fall)
		visual.position = Vector3.UP * (0.16 * fall) + _fall_direction * (0.36 * fall)
		return _fall_time < fall_span

	func reset() -> void:
		_hitstop = 0.0
		_shudder_time = 0.0
		visual.transform = Transform3D.IDENTITY
		set_batched(true)
		if not broken:
			return
		broken = false
		_fall_time = 0.0
		stump.hide()
		for collider in colliders:
			collider.set_deferred(&"disabled", false)
		for index in lenses.size():
			lenses[index].material_override = _live_materials[index]


class VehicleDamage extends Node3D:
	enum Recovery { NONE, HELD, TOWED }

	const DENT_STRENGTH := 4500.0
	const CAR_WRECK_STRENGTH := 13500.0
	const BUS_WRECK_STRENGTH := 28000.0
	const KILL_HITSTOP := 0.05

	var track: Node3D
	var body: PhysicsBody3D
	var chassis: Node3D
	var chassis_bounds: AABB
	var collider: CollisionShape3D
	var hull: Vector3
	var wheels: Array[MeshInstance3D] = []
	var paint: StandardMaterial3D
	var paint_meshes: Array[MeshInstance3D] = []
	var lights: Array[MeshInstance3D] = []
	var light_materials: Array[Material] = []
	var brake_lights: Node3D
	var smoke: CPUParticles3D
	var start_transform: Transform3D
	var wreck_strength: float
	var damage_ratio := 0.0
	var wrecked := false
	var recovery := Recovery.NONE
	var _velocity := Vector3.ZERO
	var _spin := Vector3.ZERO
	var _rest_tilt := Vector3.ZERO
	var _settled := false
	var _travel_hull: CylinderShape3D
	var _hitstop := 0.0
	var _shudder_time := 0.0
	var _shudder_offset := Vector3.ZERO
	var _shudder_tilt := Vector3.ZERO
	var _base_chassis_rot := Vector3.ZERO

	func cannon_strength() -> float:
		return wreck_strength / 2.0 if wreck_strength == CAR_WRECK_STRENGTH else wreck_strength * 0.34

	func apply_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		if wrecked:
			return &""
		var contact := point if point.is_finite() else body.to_global(collider.position)
		var push := direction.slide(Vector3.UP).normalized()
		if push.is_zero_approx():
			push = (body.global_position - contact).slide(Vector3.UP).normalized()
		if push.is_zero_approx():
			push = -body.global_basis.z
		var local_push := body.global_basis.inverse() * push
		if strength < DENT_STRENGTH:
			_start_shudder(local_push, 0.55)
			if track.has_method(&"spawn_impact_feedback"):
				track.spawn_impact_feedback(contact, -push, false, chassis)
			return &"drum_hit"
		damage_ratio = minf(1.0, damage_ratio + strength / wreck_strength)
		if damage_ratio >= 1.0:
			wrecked = true
			_shudder_time = 0.0
			_hitstop = KILL_HITSTOP
			collider.set_deferred(&"disabled", true)
			chassis.position = Vector3.ZERO
			chassis.scale = Vector3(0.88, 0.57, 0.80)
			chassis.rotation = Vector3(local_push.z * 0.15, -0.09, -local_push.x * 0.19)
			var charred := StandardMaterial3D.new()
			charred.albedo_color = paint.albedo_color.lerp(Color("272322"), 0.73)
			charred.roughness = 0.92
			for panel in paint_meshes:
				panel.material_override = charred
			for light in lights:
				light.material_override = charred
			brake_lights.hide()
			for wheel in wheels:
				wheel.rotation.z = PI * 0.5 + signf(wheel.position.x) * 0.26
				wheel.rotation.y = signf(wheel.position.z) * 0.24
			var force := clampf(strength / wreck_strength, 0.6, 2.4)
			_velocity = push * (3.8 + force * 2.8) + Vector3.UP * (2.8 + force * 1.65)
			var tumble := Vector3.UP.cross(local_push)
			_spin = tumble * (2.7 + force * 1.8) + Vector3.UP * (1.7 + local_push.x)
			_rest_tilt = tumble * 0.16
		else:
			var crush := Vector3(0.08 + absf(local_push.x) * 0.16, 0.21, 0.08 + absf(local_push.z) * 0.18)
			chassis.scale = Vector3.ONE - crush * damage_ratio
			_base_chassis_rot = Vector3(local_push.z, 0.0, -local_push.x) * (0.11 * damage_ratio)
			chassis.rotation = _base_chassis_rot
			_start_shudder(local_push, 1.0)
		_update_smoke()
		track.spawn_crash_debris(contact, push, paint.albedo_color, 0.38 if wrecked else 0.17)
		if track.has_method(&"spawn_impact_feedback"):
			track.spawn_impact_feedback(contact, -push, wrecked, chassis)
		return &"drum_break" if wrecked else &"drum_hit"

	func _start_shudder(local_push: Vector3, scale_factor: float) -> void:
		_hitstop = 0.025 * scale_factor
		_shudder_time = 0.13
		_shudder_offset = local_push * (0.20 * scale_factor)
		_shudder_tilt = Vector3(local_push.z, 0.0, -local_push.x) * (0.08 * scale_factor)
		chassis.position = _shudder_offset
		chassis.rotation = _base_chassis_rot + _shudder_tilt

	func step_shudder(delta: float) -> void:
		if wrecked or _shudder_time <= 0.0:
			return
		if _hitstop > 0.0:
			_hitstop = maxf(0.0, _hitstop - delta)
			return
		_shudder_time = maxf(0.0, _shudder_time - delta)
		var factor := _shudder_time / 0.13
		var spring := factor * factor
		chassis.position = _shudder_offset * spring
		chassis.rotation = _base_chassis_rot + _shudder_tilt * spring

	func _update_smoke() -> void:
		if damage_ratio == 0.0:
			return
		var intensity: float = track.crash_effect_intensity
		if intensity <= 0.0 or recovery == Recovery.TOWED:
			if smoke != null:
				smoke.emitting = false
				smoke.hide()
			return
		if smoke == null:
			smoke = CPUParticles3D.new()
			smoke.name = "EngineSmoke"
			smoke.position = Vector3(0.0, hull.y * 0.48, -hull.z * 0.31)
			smoke.lifetime = 1.55
			smoke.direction = Vector3.UP
			smoke.spread = 24.0
			smoke.initial_velocity_min = 0.65
			smoke.initial_velocity_max = 1.8
			smoke.gravity = Vector3.UP * 0.8
			smoke.scale_amount_min = 0.45
			smoke.scale_amount_max = 1.25
			smoke.color_ramp = Gradient.new()
			var puff := SphereMesh.new()
			puff.radius = 0.29
			puff.height = 0.58
			puff.radial_segments = 8
			puff.rings = 4
			var material := StandardMaterial3D.new()
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.vertex_color_use_as_albedo = true
			puff.material = material
			smoke.mesh = puff
			smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(smoke)
		var amount := ceili(24 * track.crash_particle_density)
		if smoke.amount != amount:
			smoke.amount = amount
		var soot := Color("3a3735") if wrecked else Color("a4a6a3")
		smoke.color_ramp.set_color(0, Color(soot, (0.76 if wrecked else 0.49) * intensity))
		smoke.color_ramp.set_color(1, Color(soot, 0.0))
		if not smoke.emitting:
			smoke.restart()
			smoke.emitting = true
		smoke.show()

	func step_wreck(delta: float) -> void:
		if not wrecked:
			return
		if _settled:
			_enable_wreck_hull()
			return
		if _hitstop > 0.0:
			_hitstop = maxf(0.0, _hitstop - delta)
			return
		_velocity.y -= 14.0 * delta
		var next := _sweep_wreck(body.global_position, body.global_position + _velocity * delta)
		var ground: float = 0.0 if Roads.below_skyline(body.global_position) else track.ground_height(Vector2(next.x, next.z))
		if next.y <= ground:
			next.y = ground
			_velocity.y = -_velocity.y * 0.32 if _velocity.y < -1.8 else 0.0
			var slide := Vector2(_velocity.x, _velocity.z).move_toward(Vector2.ZERO, 5.9 * delta)
			_velocity.x = slide.x
			_velocity.z = slide.y
		body.global_position = next
		if next.y > ground or _velocity.y > 0.0:
			rotation += _spin * delta
			_spin *= exp(-0.9 * delta)
		else:
			rotation.x = lerp_angle(rotation.x, _rest_tilt.x, 1.0 - exp(-6.0 * delta))
			rotation.y += _spin.y * delta
			rotation.z = lerp_angle(rotation.z, _rest_tilt.z, 1.0 - exp(-6.0 * delta))
			_spin.y = move_toward(_spin.y, 0.0, delta * 2.8)
			var tilt_error := absf(angle_difference(rotation.x, _rest_tilt.x)) + absf(angle_difference(rotation.z, _rest_tilt.z))
			_settled = _velocity.is_zero_approx() and is_zero_approx(_spin.y) and tilt_error < 0.012
		var lowest := ((Transform3D(basis, Vector3.ZERO) * chassis.transform) * chassis_bounds).position.y
		for wheel in wheels:
			var cylinder := wheel.mesh as CylinderMesh
			var axis_y := (basis * wheel.basis.y).y
			var reach := absf(axis_y) * cylinder.height * 0.5 + sqrt(maxf(0.0, 1.0 - axis_y * axis_y)) * cylinder.top_radius
			lowest = minf(lowest, (basis * wheel.position).y - reach)
		position.y = -lowest
		if _settled:
			collider.transform = wreck_hull_pose()
			(collider.shape as BoxShape3D).size = chassis_bounds.size * chassis.scale
			_enable_wreck_hull()

	func _sweep_wreck(from: Vector3, to: Vector3) -> Vector3:
		if _travel_hull == null:
			_travel_hull = CylinderShape3D.new()
			_travel_hull.radius = Vector2(hull.x, hull.z).length() * 0.5
			_travel_hull.height = maxf(0.84, hull.y * 0.5)
		var limit := Layout.BARRIER_LIMIT - _travel_hull.radius
		var bounded := Vector3(clampf(to.x, -limit, limit), to.y, clampf(to.z, -limit, limit))
		var travel := (bounded - from).slide(Vector3.UP)
		if not travel.is_zero_approx():
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = _travel_hull
			query.transform.origin = Vector3(from.x, minf(from.y, to.y) + _travel_hull.height * 0.5 + 0.15, from.z)
			query.collision_mask = Layout.WRECK_OBSTACLE_MASK
			query.exclude = [body.get_rid()]
			query.margin = 0.04
			query.motion = travel
			var space := get_world_3d().direct_space_state
			var fractions := space.cast_motion(query)
			if fractions[0] < 1.0:
				query.transform.origin += travel * fractions[1] + travel.normalized() * 0.03
				query.motion = Vector3.ZERO
				var contact := space.get_rest_info(query)
				var surface_normal: Vector3 = contact.get("normal", -travel)
				var wall_normal := surface_normal.slide(Vector3.UP).normalized()
				if wall_normal.is_zero_approx():
					wall_normal = -travel.normalized()
				var horizontal := _velocity.slide(Vector3.UP)
				var toward_wall := minf(0.0, horizontal.dot(wall_normal))
				_velocity = (horizontal - wall_normal * (toward_wall * 1.28)) * 0.76 + Vector3.UP * _velocity.y
				travel *= fractions[0]
				return Vector3(from.x + travel.x, to.y, from.z + travel.z)
		if bounded.x != to.x:
			_velocity.x *= -0.28
		if bounded.z != to.z:
			_velocity.z *= -0.28
		return bounded

	func wreck_hull_pose() -> Transform3D:
		return transform * Transform3D(chassis.basis.orthonormalized(), chassis.transform * chassis_bounds.get_center())

	func _enable_wreck_hull() -> void:
		if not collider.disabled:
			return
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = collider.shape
		query.transform = body.global_transform * collider.transform
		query.collision_mask = 1
		query.exclude = [body.get_rid()]
		query.margin = 0.04
		for contact in get_world_3d().direct_space_state.intersect_shape(query):
			if contact.collider is ArcadeCar:
				return
		collider.set_deferred(&"disabled", false)

	func reset() -> void:
		_hitstop = 0.0
		_shudder_time = 0.0
		_shudder_offset = Vector3.ZERO
		_shudder_tilt = Vector3.ZERO
		_base_chassis_rot = Vector3.ZERO
		chassis.transform = Transform3D.IDENTITY
		if damage_ratio == 0.0 and recovery == Recovery.NONE:
			return
		recovery = Recovery.NONE
		body.show()
		damage_ratio = 0.0
		wrecked = false
		body.transform = start_transform
		body.reset_physics_interpolation()
		transform = Transform3D.IDENTITY
		for panel in paint_meshes:
			panel.material_override = paint
		for i in lights.size():
			lights[i].material_override = light_materials[i]
		for wheel in wheels:
			wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)
		brake_lights.hide()
		if smoke != null:
			smoke.emitting = false
			smoke.hide()
		(collider.shape as BoxShape3D).size = hull
		collider.transform = Transform3D(Basis.IDENTITY, Vector3.UP * (hull.y * 0.5 + 0.14))
		if body is ParkedCar:
			collider.set_deferred(&"disabled", false)
		_velocity = Vector3.ZERO
		_spin = Vector3.ZERO
		_settled = false


class StaticActorSlot extends RefCounted:
	var actor: BatchedStaticActor
	var batch: StaticActorBatch
	var part: MeshInstance3D
	var pose: Transform3D
	var color := Color.WHITE
	var index: int


class StaticActorBatch extends MultiMeshInstance3D:
	var parts: Array[StaticActorSlot] = []

	func withdraw(slot: StaticActorSlot) -> void:
		var last: StaticActorSlot = parts.pop_back()
		if last != slot:
			parts[slot.index] = last
			last.index = slot.index
			multimesh.set_instance_transform(last.index, last.pose)
			if multimesh.use_colors:
				multimesh.set_instance_color(last.index, last.color)
		multimesh.visible_instance_count = parts.size()

	func restore(slot: StaticActorSlot) -> void:
		slot.index = parts.size()
		parts.append(slot)
		multimesh.set_instance_transform(slot.index, slot.pose)
		if multimesh.use_colors:
			multimesh.set_instance_color(slot.index, slot.color)
		multimesh.visible_instance_count = parts.size()


class BatchedStaticActor extends StaticBody3D:
	var visual_slots: Array[StaticActorSlot] = []
	var _batched := false

	func set_batched(value: bool) -> void:
		if _batched == value:
			return
		_batched = value
		for slot in visual_slots:
			slot.part.visible = not value
			if value:
				slot.batch.restore(slot)
			else:
				slot.batch.withdraw(slot)


class ParkedCar extends BatchedStaticActor:
	var actors: Node3D
	var damage: VehicleDamage

	func reset() -> void:
		damage.reset()
		set_batched(true)

	func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		set_batched(false)
		if actors != null:
			actors._track_parked(self)
		return damage.apply_impact(strength, direction, point)

	func apply_cannon_hit(direction: Vector3, point: Vector3) -> StringName:
		return apply_crash_impact(damage.cannon_strength(), direction, point)


class ProxyBatch extends RefCounted:
	var trim: MultiMeshInstance3D
	var paint: MultiMeshInstance3D
	var paint_pose: Transform3D
	var entries: Array[Dictionary] = []
	var capacity := 0

	func _init(parent: Node3D, model: Dictionary, trim_mat: Material, paint_mat: Material, initial: int) -> void:
		paint_pose = model.paint_pose
		capacity = initial
		trim = _make_layer(parent, model.trim, trim_mat, false, initial)
		paint = _make_layer(parent, model.paint_mesh, paint_mat, true, initial)

	func _make_layer(parent: Node3D, mesh: Mesh, mat: Material, use_colors: bool, initial: int) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = use_colors
		mm.mesh = mesh
		mm.instance_count = initial
		mm.visible_instance_count = 0
		mm.custom_aabb = PROXY_BOUNDS
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visible = false
		parent.add_child(inst)
		return inst

	func _grow() -> void:
		capacity *= 2
		trim.multimesh.instance_count = capacity
		paint.multimesh.instance_count = capacity
		for i in entries.size():
			var entry := entries[i]
			var pose: Transform3D = entry.pose
			trim.multimesh.set_instance_transform(i, pose)
			paint.multimesh.set_instance_transform(i, pose * paint_pose)
			paint.multimesh.set_instance_color(i, (entry.paint as StandardMaterial3D).albedo_color)

	func add(entry: Dictionary) -> void:
		if entries.size() >= capacity:
			_grow()
		var idx := entries.size()
		entry.batch_index = idx
		entries.append(entry)
		var pose: Transform3D = entry.pose
		trim.multimesh.set_instance_transform(idx, pose)
		paint.multimesh.set_instance_transform(idx, pose * paint_pose)
		paint.multimesh.set_instance_color(idx, (entry.paint as StandardMaterial3D).albedo_color)
		var count := entries.size()
		trim.multimesh.visible_instance_count = count
		paint.multimesh.visible_instance_count = count
		trim.visible = true
		paint.visible = true

	func update(entry: Dictionary) -> void:
		var idx: int = entry.batch_index
		var pose: Transform3D = entry.pose
		trim.multimesh.set_instance_transform(idx, pose)
		paint.multimesh.set_instance_transform(idx, pose * paint_pose)

	func remove(entry: Dictionary) -> void:
		var idx: int = entry.batch_index
		var last: Dictionary = entries.pop_back()
		if last != entry:
			entries[idx] = last
			last.batch_index = idx
			var pose: Transform3D = last.pose
			trim.multimesh.set_instance_transform(idx, pose)
			paint.multimesh.set_instance_transform(idx, pose * paint_pose)
			paint.multimesh.set_instance_color(idx, (last.paint as StandardMaterial3D).albedo_color)
		var count := entries.size()
		trim.multimesh.visible_instance_count = count
		paint.multimesh.visible_instance_count = count
		trim.visible = count > 0
		paint.visible = count > 0

	func clear() -> void:
		entries.clear()
		trim.multimesh.visible_instance_count = 0
		paint.multimesh.visible_instance_count = 0
		trim.visible = false
		paint.visible = false


class TrafficCar extends AnimatableBody3D:
	signal wrecked(car: TrafficCar)

	var damage: VehicleDamage
	var drive: Dictionary

	func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		var cue := damage.apply_impact(strength, direction, point)
		if damage.wrecked:
			drive.speed = 0.0
			drive.braking = false
			wrecked.emit(self)
		elif strength >= VehicleDamage.DENT_STRENGTH:
			drive.hold = maxf(drive.hold, 1.4)
		return cue

	func apply_cannon_hit(direction: Vector3, point: Vector3) -> StringName:
		return apply_crash_impact(damage.cannon_strength(), direction, point)


var elapsed := 0.0
var signal_root: Node3D
var parked_root: Node3D
var traffic_root: Node3D
var pedestrians_root: Node3D

var traffic_density := DrivingPreferences.TrafficDensity.LOW
var traffic_cars: Array[Dictionary] = []
var pedestrians: Array[Dictionary] = []
var parked_bodies: Array[ParkedCar] = []

var _signal_grid: Dictionary[Vector2i, Array] = {}
var _crosswalk_grid: Dictionary[Vector2i, Array] = {}
var _traffic_positions := PackedVector3Array()
var traffic_loops: Array[Dictionary] = []
var traffic_center := Vector3.INF
var remote_cameras: Array[Camera3D] = []
var equivalent_count := 0
var active_ai_count: int:
	get:
		return traffic_cars.size()
var proxy_count: int:
	get:
		return _proxies.size()
var pool_size: int:
	get:
		return _pool.size()
var ai_pair_checks := 0
var traffic_steps := 0
var _player_position := Vector3.ZERO
var _traffic_focus: Node3D
var _traffic_timer := 0.0
var _traffic_grid: Dictionary[Vector2i, Array] = {}
var _spawn_exclusions: Dictionary[Vector2i, Array] = {}
var _models: Array[Dictionary] = []
var _horizon_materials: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}
var _occupied: Dictionary[int, bool] = {}
var _waiting_since: Dictionary[int, float] = {}
var _next_arrival: Dictionary[int, float] = {}
var _pool: Array[TrafficCar] = []
var _proxies: Array[Dictionary] = []
var _proxy_root: Node3D
var _proxy_batches: Array[ProxyBatch] = []
var _active_signals: Array[BreakableSignalPost] = []
var _active_parked: Array[ParkedCar] = []
var _active_traffic_grid: Dictionary[Vector2i, Array] = {}
var _ped_tick := 0
var _occlusion_rays_left := 0
var _incidents: Array[TrafficCar] = []
var _wrecks: Array[VehicleDamage] = []
var _crash_areas: Dictionary[bool, AABB] = {}
var _dispatch_crash := AABB()
var _tow_order: DispatchDuty
var _pickup_obstacle: Vector3
var _pending_pickup := {}
var _signal_states := PackedInt32Array([-1, -1, -1, -1])
var _bulb_mats: Array = []
var _ped_walk_mats: Array = []
var _ped_stop_mats: Array = []
var _bodywork := TrafficBodywork.new()
var _wheel_mesh: CylinderMesh
var _wheel_mat: StandardMaterial3D
var _batched_car_paint_mat: StandardMaterial3D
var _car_materials: Array[StandardMaterial3D] = []
var _ped_part_meshes: Dictionary = {}


func _ready() -> void:
	name = "MetroCityActors"
	_init_shared_resources()
	_build_traffic_signals()
	var signal_batches := Node3D.new()
	signal_batches.name = "TrafficSignalBatches"
	add_child(signal_batches)
	_batch_static_actors(signal_batches, signal_root.get_children())
	_build_parked_cars()
	_batch_static_actors(parked_root, parked_bodies)
	_build_traffic_cars()
	_build_pedestrians()
	_batch_pedestrians()
	for group: Node3D in [parked_root, signal_root, signal_batches]:
		_set_actor_visibility(group)
	_update_signal_materials()


func _set_actor_visibility(group: Node3D) -> void:
	var android := OS.has_feature("android")
	for part: GeometryInstance3D in group.find_children("*", "GeometryInstance3D", true, false):
		if not android and not (part is StaticActorBatch):
			continue
		var radius: float = part.multimesh.custom_aabb.size.length() * 0.5 if part is StaticActorBatch else 0.0
		var is_body := _car_materials.has(part.material_override) or part.material_override == _batched_car_paint_mat
		var base_range := (420.0 if is_body else 200.0) if android else (480.0 if is_body else 260.0)
		part.visibility_range_end = base_range + radius
		part.visibility_range_end_margin = 15.0


func _track_signal(post: BreakableSignalPost) -> void:
	if post not in _active_signals:
		_active_signals.append(post)


func _track_parked(body: ParkedCar) -> void:
	if body not in _active_parked:
		_active_parked.append(body)


func _proxy_batch(kind: int, horizon: bool) -> ProxyBatch:
	return _proxy_batches[kind * 2 + int(horizon)]


func configure_traffic(density: DrivingPreferences.TrafficDensity) -> void:
	if density == traffic_density:
		return
	traffic_density = density
	_clear_traffic()
	_build_traffic_loops()


func _clear_traffic() -> void:
	for batch in _proxy_batches:
		batch.clear()
	_proxies.clear()
	_occupied.clear()
	_next_arrival.clear()
	_waiting_since.clear()
	_incidents.clear()
	_pool.clear()
	traffic_cars.clear()
	for body in traffic_root.get_children():
		body.free()
	_wrecks.clear()
	_crash_areas.clear()
	if not _pending_pickup.is_empty():
		_reveal_pickup()
	_tow_order = null
	_traffic_focus = null
	traffic_center = Vector3.INF
	ai_pair_checks = 0
	traffic_steps = 0


func reset_actors() -> void:
	_clear_traffic()
	elapsed = 0.0
	_ped_tick = 0
	_update_signal_materials()
	for post in _active_signals:
		post.reset()
	_active_signals.clear()
	for body in _active_parked:
		body.reset()
	_active_parked.clear()
	for body in parked_bodies:
		body.reset()
	for ped in pedestrians:
		ped.dist = ped.start_dist
		ped.forward_dir = ped.start_dir
		ped.dodge = Vector2.ZERO
		ped.hop = 0.0
		ped.stride = 0.0
		ped.pending_delta = 0.0
		_place_pedestrian(ped, 0.0, Vector3(9999.0, 0.0, 9999.0))


func signal_phase(group: int, axis: int, at_time := elapsed) -> float:
	return fposmod(at_time + (HALF_CYCLE if group != axis else 0.0), CYCLE_SECONDS)


func signal_state(group: int, axis: int) -> SignalColor:
	var phase := signal_phase(group, axis)
	if phase < GREEN_SECONDS:
		return SignalColor.GREEN
	if phase < GREEN_SECONDS + AMBER_SECONDS:
		return SignalColor.AMBER
	return SignalColor.RED


func hold_for_crash(body: PhysicsBody3D) -> void:
	body.damage.recovery = VehicleDamage.Recovery.HELD
	var zone := AABB(body.position - CRASH_CLEARANCE, CRASH_CLEARANCE * 2.0)
	var below := Roads.below_skyline(body.position)
	_crash_areas[below] = _crash_areas[below].merge(zone) if _crash_areas.has(below) else zone
	if body is ParkedCar:
		body.set_batched(false)
		_track_parked(body)
	else:
		_detach_incident(body)
		body.drive.speed = 0.0
		body.drive.braking = true
		body.damage.brake_lights.show()


func _detach_incident(body: TrafficCar) -> void:
	if body in _incidents:
		return
	traffic_cars.erase(body.drive)
	body.remove_from_group(&"metro_city_traffic")
	_incidents.append(body)
	if body.damage.recovery == VehicleDamage.Recovery.NONE:
		_occupied.erase(body.drive.slot)


func take_for_towing(body: PhysicsBody3D) -> void:
	body.damage.recovery = VehicleDamage.Recovery.TOWED
	if body is TrafficCar:
		_detach_incident(body)
	body.damage.collider.disabled = true
	body.damage._update_smoke()


func release_crash(involved: Array[PhysicsBody3D], response: Node3D = null) -> void:
	_crash_areas.clear()
	for body in involved:
		if body is ParkedCar or body.damage.wrecked or body.damage.recovery == VehicleDamage.Recovery.TOWED:
			take_for_towing(body)
			body.hide()
			if body is TrafficCar:
				_incidents.erase(body)
				_occupied.erase(body.drive.slot)
				_next_arrival[body.drive.slot] = elapsed + EXIT_RADIUS / VIRTUAL_SPEED
				if response != null:
					body.reparent(response)
				else:
					body.free()
		else:
			body.damage.recovery = VehicleDamage.Recovery.NONE
			body.drive.hold = 0.0
			_incidents.erase(body)
			body.add_to_group(&"metro_city_traffic")
			traffic_cars.append(body.drive)


func step_city(delta: float, player_pos: Vector3) -> void:
	elapsed += delta
	_update_signal_materials()
	for i in range(_active_signals.size() - 1, -1, -1):
		var post := _active_signals[i]
		if not post.step_fall(delta) and not post.broken:
			_active_signals.remove_at(i)
	_wrecks.clear()
	for i in range(_active_parked.size() - 1, -1, -1):
		var body := _active_parked[i]
		if body.damage.recovery != VehicleDamage.Recovery.NONE:
			continue
		if body.damage.wrecked:
			body.damage.step_wreck(delta)
			_wrecks.append(body.damage)
		else:
			body.damage.step_shudder(delta)
			if body.damage._shudder_time <= 0.0:
				_active_parked.remove_at(i)
	for driver in traffic_cars:
		driver.body.damage.step_shudder(delta)
	for body in _incidents:
		if body.damage.recovery == VehicleDamage.Recovery.NONE:
			body.damage.step_wreck(delta)
			body.drive.pos = body.position
			_wrecks.append(body.damage)
	_player_position = player_pos
	if is_instance_valid(_traffic_focus):
		player_pos = _traffic_focus.global_position
	_traffic_timer += delta
	if player_pos.distance_to(traffic_center) > EXIT_RADIUS - ENTRY_RADIUS:
		refresh_traffic(_player_position)
	elif _traffic_timer >= TRAFFIC_INTERVAL - 0.000001:
		_traffic_timer = maxf(0.0, _traffic_timer - TRAFFIC_INTERVAL)
		_schedule_traffic(player_pos, false)
	_move_proxies(delta, player_pos)
	_update_pedestrians(delta, player_pos)
	_update_traffic(delta, player_pos)
	if not _pending_pickup.is_empty():
		_reveal_pickup()


func _init_shared_resources() -> void:
	_wheel_mesh = CylinderMesh.new()
	_wheel_mesh.top_radius = 0.36
	_wheel_mesh.bottom_radius = 0.36
	_wheel_mesh.height = 0.28
	_wheel_mesh.radial_segments = 12
	_wheel_mesh.rings = 0

	_wheel_mat = TrafficBodywork.material(Color("22272a"), 0.90)
	_batched_car_paint_mat = StandardMaterial3D.new()
	_batched_car_paint_mat.roughness = 0.42
	_batched_car_paint_mat.metallic = 0.08
	_batched_car_paint_mat.vertex_color_use_as_albedo = true
	_batched_car_paint_mat.vertex_color_is_srgb = true

	for col in CAR_COLORS:
		_car_materials.append(TrafficBodywork.material(col, 0.42, 0.08))

	for g in range(2):
		var group_arr := []
		var walk_arr := []
		var stop_arr := []
		for axis_i in range(2):
			var bulbs := [
				TrafficBodywork.material(Color("283439"), 0.45),
				TrafficBodywork.material(Color("283439"), 0.45),
				TrafficBodywork.material(Color("283439"), 0.45),
			]
			group_arr.append(bulbs)
			walk_arr.append(TrafficBodywork.material(Color("223035"), 0.45))
			stop_arr.append(TrafficBodywork.material(Color("223035"), 0.45))
		_bulb_mats.append(group_arr)
		_ped_walk_mats.append(walk_arr)
		_ped_stop_mats.append(stop_arr)

	var leg := BoxMesh.new()
	leg.size = Vector3(0.15, 0.58, 0.17)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.13, 0.48, 0.14)
	var torso := BoxMesh.new()
	torso.size = Vector3(0.46, 0.58, 0.26)
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	head.radial_segments = 10
	head.rings = 6
	var hat := CylinderMesh.new()
	hat.top_radius = 0.18
	hat.bottom_radius = 0.19
	hat.height = 0.09
	hat.radial_segments = 10
	_ped_part_meshes = {"leg": leg, "arm": arm, "torso": torso, "head": head, "hat": hat}


func _index_area(grid: Dictionary[Vector2i, Array], bounds: Rect2, cell_size: float, item: Variant) -> void:
	var first := Vector2i((bounds.position / cell_size).floor())
	var last := Vector2i((bounds.end / cell_size).floor())
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			grid.get_or_add(Vector2i(x, y), []).append(item)


func _build_traffic_signals() -> void:
	signal_root = Node3D.new()
	signal_root.name = "TrafficSignals"
	add_child(signal_root)

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.13
	pole_mesh.bottom_radius = 0.16
	pole_mesh.height = 7.0
	pole_mesh.radial_segments = 8
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(5.0, 0.20, 0.20)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.68, 1.88, 0.38)
	var bulb_mesh := CylinderMesh.new()
	bulb_mesh.top_radius = 0.20
	bulb_mesh.bottom_radius = 0.20
	bulb_mesh.height = 0.10
	bulb_mesh.radial_segments = 12
	var ped_box := BoxMesh.new()
	ped_box.size = Vector3(0.42, 0.68, 0.26)
	var ped_lens := BoxMesh.new()
	ped_lens.size = Vector3(0.28, 0.24, 0.06)
	var stump_mesh := CylinderMesh.new()
	stump_mesh.top_radius = 0.18
	stump_mesh.bottom_radius = 0.20
	stump_mesh.height = 0.33
	stump_mesh.radial_segments = 8
	var pole_shape := CylinderShape3D.new()
	pole_shape.radius = 0.20
	pole_shape.height = pole_mesh.height
	var arm_shape := BoxShape3D.new()
	arm_shape.size = arm_mesh.size
	var head_shape := BoxShape3D.new()
	head_shape.size = head_mesh.size
	var pedestrian_head_shape := BoxShape3D.new()
	pedestrian_head_shape.size = ped_box.size

	var housing_mat := TrafficBodywork.material(Color("192329"), 0.65)
	var pole_mat := TrafficBodywork.material(Color("34434a"), 0.65, 0.2)
	var pole_position := Vector3(0.0, 3.5, 0.0)
	var arm_position := Vector3(-2.5, 6.85, 0.0)
	var head_position := Vector3(-4.35, 6.15, 0.0)
	var pedestrian_position := Vector3(-0.32, 2.95, 0.0)
	var pole_surface := SurfaceTool.new()
	pole_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	pole_surface.append_from(pole_mesh, 0, Transform3D(Basis.IDENTITY, pole_position))
	pole_surface.append_from(arm_mesh, 0, Transform3D(Basis.IDENTITY, arm_position))
	var pole_assembly := pole_surface.commit()
	var housing_surface := SurfaceTool.new()
	housing_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	housing_surface.append_from(head_mesh, 0, Transform3D(Basis.IDENTITY, head_position))
	housing_surface.append_from(ped_box, 0, Transform3D(Basis.IDENTITY, pedestrian_position))
	var housing_assembly := housing_surface.commit()

	for intersection in Roads.signal_intersections():
		_index_area(_signal_grid, Rect2(intersection.pos, Vector2.ZERO).grow(80.0), SIGNAL_GRID_CELL, intersection)
		var group: int = intersection.signal_group
		var approaches: Array = intersection.approaches
		for c_idx in range(approaches.size()):
			var approach: Dictionary = approaches[c_idx]
			var post_pos: Vector2 = approach.post_pos
			var outward: Vector2 = approach.dir
			var post := BreakableSignalPost.new()
			post.name = "Signal_%s_%d" % [intersection.id, c_idx]
			post.add_to_group(&"metro_city_signals")
			post.track = get_parent()
			post.actors = self
			post.position = Vector3(post_pos.x, 0.09, post_pos.y)
			post.rotation.y = atan2(outward.x, outward.y)
			signal_root.add_child(post)

			var visual := Node3D.new()
			visual.name = "SignalAssembly"
			post.visual = visual
			post.add_child(visual)
			var stump := MeshInstance3D.new()
			stump.name = "ShearedBase"
			stump.mesh = stump_mesh
			stump.material_override = pole_mat
			stump.position.y = stump_mesh.height * 0.5
			stump.hide()
			post.add_child(stump)
			post.stump = stump

			Parts.part(visual, Vector3.ZERO, pole_assembly, pole_mat)
			Parts.part(visual, Vector3.ZERO, housing_assembly, housing_mat)
			post.add_hull(pole_shape, pole_position)
			post.add_hull(arm_shape, arm_position)
			post.add_hull(head_shape, head_position)
			post.add_hull(pedestrian_head_shape, pedestrian_position)

			var axis_i: int = approach.axis
			var bulbs: Array = _bulb_mats[group][axis_i]
			for b_i in range(3):
				var lens := MeshInstance3D.new()
				lens.mesh = bulb_mesh
				lens.material_override = bulbs[b_i]
				lens.rotation.x = PI * 0.5
				lens.position = Vector3(-4.35, 6.72 - float(b_i) * 0.57, 0.20)
				lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				post.add_lens(lens)

			var p_stop := MeshInstance3D.new()
			p_stop.mesh = ped_lens
			p_stop.material_override = _ped_stop_mats[group][1 - axis_i]
			p_stop.position = Vector3(-0.32, 3.12, 0.14)
			p_stop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.add_lens(p_stop)

			var p_walk := MeshInstance3D.new()
			p_walk.mesh = ped_lens
			p_walk.material_override = _ped_walk_mats[group][1 - axis_i]
			p_walk.position = Vector3(-0.32, 2.78, 0.14)
			p_walk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.add_lens(p_walk)


func _update_signal_materials() -> void:
	var dark := Color("1f2a2f")
	var lit_colors := [Color("ff2f24"), Color("ffab12"), Color("22e66b")]
	for g in range(2):
		for axis_i in range(2):
			var st := signal_state(g, axis_i)
			var state_index := g * 2 + axis_i
			if _signal_states[state_index] == st:
				continue
			_signal_states[state_index] = st
			var active_idx := 2 if st == SignalColor.GREEN else (1 if st == SignalColor.AMBER else 0)
			var bulbs: Array = _bulb_mats[g][axis_i]
			for b_i in range(3):
				var m: StandardMaterial3D = bulbs[b_i]
				if b_i == active_idx:
					m.albedo_color = lit_colors[b_i]
					m.emission_enabled = true
					m.emission = lit_colors[b_i]
					m.emission_energy_multiplier = 1.35
				else:
					m.albedo_color = dark
					m.emission_enabled = false
			var walk_m: StandardMaterial3D = _ped_walk_mats[g][axis_i]
			var stop_m: StandardMaterial3D = _ped_stop_mats[g][axis_i]
			var walk_on := st == SignalColor.GREEN
			walk_m.albedo_color = Color("2ae87b") if walk_on else dark
			walk_m.emission_enabled = walk_on
			walk_m.emission = Color("2ae87b")
			walk_m.emission_energy_multiplier = 1.25
			stop_m.albedo_color = Color("ff3d2e") if not walk_on else dark
			stop_m.emission_enabled = not walk_on
			stop_m.emission = Color("ff3d2e")
			stop_m.emission_energy_multiplier = 1.25


func _build_parked_cars() -> void:
	parked_root = Node3D.new()
	parked_root.name = "ParkedCars"
	add_child(parked_root)
	var spots := Layout.parked_spots()
	for i in range(spots.size()):
		var spot := spots[i]
		var body := ParkedCar.new()
		body.name = "ParkedCar_%02d" % i
		body.actors = self
		body.add_to_group(&"metro_city_parked_cars")
		body.position = spot.pos
		body.rotation.y = spot.yaw
		parked_root.add_child(body)
		var kind: int = spot.kind
		var col_idx: int = 0 if kind == TrafficBodywork.TAXI else spot.color_idx
		body.damage = _populate_vehicle(body, kind, _car_materials[col_idx], false)
		body.damage.start_transform = body.transform
		parked_bodies.append(body)


func _batch_static_actors(batches: Node3D, bodies: Array) -> void:
	var groups: Dictionary[Array, Array] = {}
	var from_world := batches.global_transform.affine_inverse()
	for body: BatchedStaticActor in bodies:
		var cell := Vector2i((Vector2(body.position.x, body.position.z) / STATIC_ACTOR_BATCH_SIZE).floor())
		for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			var ancestor: Node3D = part
			while ancestor != body and ancestor.visible:
				ancestor = ancestor.get_parent_node_3d()
			if not ancestor.visible:
				continue
			var is_paint := _car_materials.has(part.material_override)
			var batch_mat: Material = _batched_car_paint_mat if is_paint else part.material_override
			var key := [cell, part.mesh, batch_mat, part.cast_shadow]
			if not groups.has(key):
				groups[key] = []
			var slot := StaticActorSlot.new()
			slot.actor = body
			slot.part = part
			slot.pose = from_world * part.global_transform
			if is_paint:
				slot.color = (part.material_override as StandardMaterial3D).albedo_color
			groups[key].append(slot)
	for key: Array in groups:
		var slots: Array = groups[key]
		if slots.size() < 2:
			continue
		var first: StaticActorSlot = slots[0]
		var part := first.part
		var batch_mat: Material = key[2]
		var batch := StaticActorBatch.new()
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		if batch_mat == _batched_car_paint_mat:
			instances.use_colors = true
		instances.mesh = part.mesh
		instances.instance_count = slots.size()
		instances.visible_instance_count = 0
		batch.multimesh = instances
		batch.material_override = batch_mat
		batch.cast_shadow = part.cast_shadow
		batches.add_child(batch)
		var mesh_bounds := instances.mesh.get_aabb()
		var bounds := first.pose * mesh_bounds
		for slot: StaticActorSlot in slots:
			slot.batch = batch
			slot.actor.visual_slots.append(slot)
			bounds = bounds.merge(slot.pose * mesh_bounds)
		instances.custom_aabb = bounds
	for body: BatchedStaticActor in bodies:
		body.set_batched(true)


func _build_traffic_cars() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "CityTraffic"
	add_child(traffic_root)
	for kind in 6:
		var chassis := _bodywork.build(kind, _car_materials[0], false)
		var panel := chassis.paint_panel
		var trim := SurfaceTool.new()
		trim.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var center := Vector3(sx * chassis.wheel_x, 0.36, sz * chassis.wheel_z)
				trim.append_from(_wheel_mesh, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), center))
		var bounds := AABB(Vector3(-chassis.hull.x / 2.0, 0.0, -chassis.hull.z / 2.0), chassis.hull)
		for part: MeshInstance3D in chassis.find_children("*", "MeshInstance3D", true, false):
			bounds = bounds.merge(part.transform * part.get_aabb())
			for surface in part.mesh.get_surface_count():
				var material := part.material_override if part.material_override != null else part.mesh.surface_get_material(surface)
				if material is StandardMaterial3D and material.albedo_color == TrafficBodywork.GLASS:
					trim.append_from(part.mesh, surface, part.transform)
		_models.append({"bounds": bounds.grow(0.15), "wheelbase": chassis.wheel_z, "trim": trim.commit(),
			"paint_mesh": panel.mesh, "paint_pose": panel.transform})
		chassis.free()
	_proxy_root = Node3D.new()
	_proxy_root.name = "DistantTrafficBatches"
	add_child(_proxy_root)
	var horizon_trim := _horizon_material(_wheel_mat)
	var horizon_paint := _horizon_material(_batched_car_paint_mat)
	for kind in 6:
		var model: Dictionary = _models[kind]
		_proxy_batches.append(ProxyBatch.new(_proxy_root, model, _wheel_mat, _batched_car_paint_mat, PROXY_INITIAL_CAPACITY))
		_proxy_batches.append(ProxyBatch.new(_proxy_root, model, horizon_trim, horizon_paint, PROXY_INITIAL_CAPACITY))
	for junction in Roads.nodes():
		if junction.kind in ["intersection", "t_junction", "roundabout"]:
			var zone := Rect2(junction.pos, Vector2.ZERO).grow(14.0)
			_index_area(_spawn_exclusions, zone.grow(6.0), CROSSWALK_GRID_CELL, zone)
	for path in Layout.pedestrian_paths():
		if path.kind == "crosswalk":
			var zone := Rect2(path.a, Vector2.ZERO).expand(path.b).grow(2.5)
			_index_area(_spawn_exclusions, zone.grow(6.0), CROSSWALK_GRID_CELL, zone)
	_build_traffic_loops()


func _build_traffic_loops() -> void:
	traffic_loops.clear()
	_traffic_grid.clear()
	equivalent_count = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = TRAFFIC_SEED
	for spec in Layout.traffic_loops():
		var pts: PackedVector2Array = spec.points
		var segs := PackedFloat32Array()
		var total := 0.0
		for i in pts.size():
			total += pts[i].distance_to(pts[(i + 1) % pts.size()])
			segs.append(total)
		var count: int = spec.counts[traffic_density]
		var styles: Array[Dictionary] = []
		for j in count:
			var bus: bool = spec.bus and j == 0
			var kind := 5 if bus else (TrafficBodywork.TAXI if rng.randf() < 0.28 else rng.randi() % 5)
			var color := 2 if bus else (0 if kind == TrafficBodywork.TAXI else rng.randi() % CAR_COLORS.size())
			var cruise := 9.2 if bus else rng.randf_range(11.0, 13.8)
			styles.append({"kind": kind, "paint": _car_materials[color], "cruise_speed": cruise})
		var route := {"loop_id": spec.id, "pts": pts, "segs": segs, "total": total, "count": count,
			"spacing": total / count, "phase": spec.phase, "bus": spec.bus, "styles": styles, "base": equivalent_count}
		traffic_loops.append(route)
		equivalent_count += count
		var sections := ceili(total / SIGNAL_GRID_CELL)
		for i in sections:
			var start := i * total / sections
			var end := (i + 1) * total / sections
			var middle := _sample_closed_loop(pts, segs, (start + end) * 0.5)
			var reach := DISTANT_RADIUS + (end - start) * 0.5
			_index_area(_traffic_grid, Rect2(middle, Vector2.ZERO).grow(reach), SIGNAL_GRID_CELL,
					{"route": route, "start": start, "end": end, "middle": middle, "reach_squared": reach * reach})


func set_traffic_focus(vehicle: Node3D) -> void:
	_traffic_focus = vehicle
	refresh_traffic(_player_position)


func refresh_traffic(player_pos: Vector3) -> void:
	_traffic_timer = 0.0
	_player_position = player_pos
	var focus := _traffic_focus.global_position if is_instance_valid(_traffic_focus) else player_pos
	_schedule_traffic(focus, true)


func _traffic_views() -> Array[Array]:
	var views: Array[Array] = []
	if remote_cameras.is_empty():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			views.append(camera.get_frustum())
	else:
		for camera in remote_cameras:
			views.append(camera.get_frustum())
	return views


func _schedule_traffic(focus: Vector3, before_view: bool) -> void:
	traffic_center = focus
	_occlusion_rays_left = MAX_OCCLUSION_RAYS
	var views := _traffic_views()
	for i in range(traffic_cars.size() - 1, -1, -1):
		var car := traffic_cars[i]
		if focus.distance_squared_to(car.pos) < EXIT_RADIUS * EXIT_RADIUS:
			continue
		var pose: Transform3D = car.body.transform
		_sleep_driver(car)
		if _in_view(views, pose, car.kind):
			_make_proxy(car, pose)
	for i in range(_proxies.size() - 1, -1, -1):
		var proxy := _proxies[i]
		var pose: Transform3D = proxy.pose
		if focus.distance_squared_to(pose.origin) <= ENTRY_RADIUS * ENTRY_RADIUS:
			if _spawn_clear(pose, proxy.kind, focus, proxy):
				_remove_proxy(proxy)
				_activate(proxy, proxy.dist, true)
		elif not _in_view(views, pose, proxy.kind):
			_remove_proxy(proxy)

	var center := Vector2(focus.x, focus.z)
	var cell := Vector2i((center / SIGNAL_GRID_CELL).floor())
	for section: Dictionary in _traffic_grid.get(cell, []):
		if center.distance_squared_to(section.middle) > section.reach_squared:
			continue
		var route: Dictionary = section.route
		var offset: float = route.phase + elapsed * VIRTUAL_SPEED / route.spacing
		var first := ceili(section.start / route.spacing - offset)
		var last := ceili(section.end / route.spacing - offset)
		for index in range(first, last):
			var slot := posmod(index, route.count)
			if _occupied.has(route.base + slot) or elapsed < _next_arrival.get(route.base + slot, 0.0):
				continue
			var distance: float = (index + offset) * route.spacing
			var style: Dictionary = route.styles[slot]
			var pose := _traffic_pose(route, distance, _models[style.kind].wheelbase)
			var radius := focus.distance_to(pose.origin)
			if radius > DISTANT_RADIUS:
				continue
			if before_view and _on_crossing(pose, style.kind):
				for back in range(4, 45, 4):
					var upstream := fposmod(distance - back, route.total)
					var approach := _traffic_pose(route, upstream, _models[style.kind].wheelbase)
					if not _on_crossing(approach, style.kind):
						distance = upstream
						pose = approach
						radius = focus.distance_to(pose.origin)
						break
			if radius > ENTRY_RADIUS:
				if not before_view:
					if _in_view(views, pose, style.kind):
						if not _hidden_approach(views, pose, style.kind, radius):
							continue
					else:
						var next := fposmod(distance + TRAFFIC_INTERVAL * style.cruise_speed, route.total)
						var ahead := _traffic_pose(route, next, _models[style.kind].wheelbase)
						if not _in_view(views, ahead, style.kind):
							continue
			elif not before_view:
				var waiting: float = elapsed - _waiting_since.get_or_add(route.base + slot, elapsed)
				if radius < PREFERRED_ENTRY and waiting < (ENTRY_RADIUS - PREFERRED_ENTRY) / VIRTUAL_SPEED:
					continue
				if _in_view(views, pose, style.kind):
					continue
			if not _spawn_clear(pose, style.kind, focus):
				continue
			var entry := {"loop_id": route.loop_id, "pts": route.pts, "segs": route.segs, "total": route.total,
				"start_dist": (slot + route.phase) * route.spacing, "kind": style.kind, "paint": style.paint,
				"cruise_speed": style.cruise_speed, "dist": distance, "slot": route.base + slot}
			if radius <= ENTRY_RADIUS:
				_activate(entry, distance, false)
			else:
				_make_proxy(entry, pose, radius >= PROXY_HORIZON)
	_reserve_proxy_gaps()


func _reserve_proxy_gaps() -> void:
	for car in traffic_cars:
		car.erase("proxy_stop")
	if _proxies.is_empty():
		return
	var lanes: Dictionary[Vector2i, Array] = {}
	for proxy in _proxies:
		var pose: Transform3D = proxy.pose
		proxy.pos = pose.origin
		proxy.forward = -pose.basis.z.slide(Vector3.UP).normalized()
		proxy.travel_left = INF
		_index_area(lanes, Rect2(Vector2(pose.origin.x, pose.origin.z), Vector2.ZERO).grow(PROXY_LOOKAHEAD), CROSSWALK_GRID_CELL, proxy)
	for other in traffic_cars + _proxies:
		var pos: Vector3 = other.pos
		var cell := Vector2i((Vector2(pos.x, pos.z) / CROSSWALK_GRID_CELL).floor())
		for proxy: Dictionary in lanes.get(cell, []):
			if other.slot == proxy.slot:
				continue
			var offset: Vector3 = pos - proxy.pos
			if offset.length_squared() > PROXY_LOOKAHEAD * PROXY_LOOKAHEAD or not _same_road_layer(pos, proxy.pos):
				continue
			var forward: Vector3 = proxy.forward
			if forward.dot(other.forward) < 0.65 or absf(offset.dot(forward.cross(Vector3.UP))) > 3.2:
				continue
			var separation := offset.dot(forward)
			if separation > 0.0:
				proxy.travel_left = minf(proxy.travel_left, maxf(0.0, separation - ENTRY_GAP - 1.0))
			elif other.has("body"):
				var gap: float = -offset.dot(other.forward) - _models[proxy.kind].bounds.size.z * 0.5
				other.proxy_stop = minf(other.get("proxy_stop", INF), other.dist + maxf(gap, 0.0))


func _in_view(views: Array[Array], pose: Transform3D, kind: int) -> bool:
	for planes in views:
		if _in_frustum(planes, pose, kind):
			return true
	return false


func _in_frustum(planes: Array, pose: Transform3D, kind: int) -> bool:
	var box: AABB = _models[kind].bounds
	for plane: Plane in planes:
		var outside := true
		for i in 8:
			if not plane.is_point_over(pose * box.get_endpoint(i)):
				outside = false
				break
		if outside:
			return false
	return true


func _hidden_approach(views: Array[Array], pose: Transform3D, kind: int, radius: float) -> bool:
	var box: AABB = _models[kind].bounds
	for i in views.size():
		if views.size() > 1 and not _in_frustum(views[i], pose, kind):
			continue
		var camera := get_viewport().get_camera_3d() if remote_cameras.is_empty() else remote_cameras[i]
		var eye := camera.get_camera_transform().origin
		if radius >= PROXY_HORIZON and eye.distance_to(pose.origin) >= PROXY_HORIZON and (pose.origin - eye).dot(pose.basis.z) > 0.0:
			continue
		if _occlusion_rays_left <= 0:
			return false
		var ray := PhysicsRayQueryParameters3D.create(eye, pose * box.get_center(), 1 | Layout.WRECK_OBSTACLE_MASK)
		var space := get_world_3d().direct_space_state
		for corner in range(-1, 8):
			if _occlusion_rays_left <= 0:
				return false
			if corner >= 0:
				ray.to = pose * box.get_endpoint(corner)
			_occlusion_rays_left -= 1
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or not (hit.collider.is_in_group(&"metro_city_buildings") or hit.collider.is_in_group(&"driving_terrain")):
				return false
	return true


func _horizon_material(source: StandardMaterial3D) -> StandardMaterial3D:
	if not _horizon_materials.has(source):
		var faded := source.duplicate() as StandardMaterial3D
		faded.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		faded.distance_fade_min_distance = PROXY_HORIZON - 10.0
		faded.distance_fade_max_distance = PROXY_HORIZON - 70.0
		_horizon_materials[source] = faded
	return _horizon_materials[source]


func _on_crossing(pose: Transform3D, kind: int) -> bool:
	var pos := pose.origin
	var bounds: AABB = pose * _models[kind].bounds
	var point := Vector2(pos.x, pos.z)
	var cell := Vector2i((point / CROSSWALK_GRID_CELL).floor())
	var footprint := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	for zone: Rect2 in _spawn_exclusions.get(cell, []):
		if footprint.intersects(zone):
			return true
	return false


func _spawn_clear(pose: Transform3D, kind: int, player_pos: Vector3, existing := {}) -> bool:
	if _on_crossing(pose, kind) or not _lane_clear(pose, kind, player_pos, existing):
		return false
	for proxy in _proxies:
		if not existing.is_empty() and proxy.slot == existing.slot:
			continue
		if not _vehicle_clear(pose, kind, proxy.pose, proxy.kind, not existing.is_empty()):
			return false
	return true


func _vehicle_clear(pose: Transform3D, kind: int, other: Transform3D, other_kind: int, handoff: bool) -> bool:
	var offset := other.origin - pose.origin
	if offset.length_squared() > ENTRY_GAP * ENTRY_GAP or not _same_road_layer(pose.origin, other.origin):
		return true
	var hull: AABB = _models[other_kind].bounds
	if handoff:
		var bounds: AABB = pose * _models[kind].bounds
		return not bounds.intersects(other * hull)
	var parallel := absf(pose.basis.z.dot(other.basis.z)) > 0.8
	return absf(pose.basis.x.dot(offset)) >= (3.2 if parallel else 3.2 + hull.size.z * 0.5)


func _lane_clear(pose: Transform3D, kind: int, player_pos: Vector3, existing := {}) -> bool:
	var pos := pose.origin
	var bounds: AABB = pose * _models[kind].bounds
	var work_area := _reserved_work_area()
	if bounds.intersects(work_area):
		if existing.is_empty() or bounds.intersects(_dispatch_crash) or (pose != existing.pose and _approaching_work_site(pose, kind)):
			return false
	elif get_parent().overlaps_work_bay(bounds):
		return false
	var closure: AABB = _crash_areas.get(Roads.below_skyline(pos), AABB())
	if bounds.intersects(closure) or (pos.distance_to(player_pos) < 15.0 and _same_road_layer(pos, player_pos)):
		return false
	for car in traffic_cars:
		if not _vehicle_clear(pose, kind, car.body.transform, car.kind, not existing.is_empty()):
			return false
	for incident in _incidents:
		if pos.distance_to(incident.position) < 18.0 and _same_road_layer(pos, incident.position):
			return false
	for wreck in _wrecks:
		if pos.distance_to(wreck.body.position) < 18.0 and _same_road_layer(pos, wreck.body.position):
			return false
	return true


func _make_proxy(car: Dictionary, pose: Transform3D, horizon := false) -> void:
	var entry := {"pose": pose, "pos": pose.origin, "forward": -pose.basis.z.slide(Vector3.UP).normalized(),
		"horizon": horizon, "batch_index": -1, "slot": car.slot, "dist": car.dist, "start_dist": car.start_dist,
		"loop_id": car.loop_id, "pts": car.pts, "segs": car.segs, "total": car.total, "kind": car.kind,
		"paint": car.paint, "cruise_speed": car.cruise_speed, "travel_left": INF}
	_proxy_batch(car.kind, horizon).add(entry)
	_proxies.append(entry)
	_waiting_since.erase(car.slot)
	_occupied[car.slot] = true


func _remove_proxy(proxy: Dictionary) -> void:
	_occupied.erase(proxy.slot)
	_proxies.erase(proxy)
	_proxy_batch(proxy.kind, proxy.horizon).remove(proxy)
	proxy.batch_index = -1
	proxy.erase("pose")


func _move_proxies(delta: float, focus: Vector3) -> void:
	var work_area := _reserved_work_area()
	for proxy in _proxies:
		var travel := minf(delta * proxy.cruise_speed, proxy.travel_left)
		if travel <= 0.0:
			continue
		var next := fposmod(proxy.dist + travel, proxy.total)
		var pose := _traffic_pose(proxy, next, _models[proxy.kind].wheelbase)
		if pose.origin.distance_to(focus) <= ENTRY_RADIUS:
			if not _lane_clear(pose, proxy.kind, focus, proxy):
				continue
		elif work_area.has_volume() or not _crash_areas.is_empty():
			var bounds: AABB = pose * _models[proxy.kind].bounds
			var closure: AABB = _crash_areas.get(Roads.below_skyline(pose.origin), AABB())
			if bounds.intersects(closure) or bounds.intersects(_dispatch_crash) or (bounds.intersects(work_area) and _approaching_work_site(pose, proxy.kind)):
				continue
		proxy.travel_left -= travel
		proxy.dist = next
		proxy.pose = pose
		proxy.pos = pose.origin
		_proxy_batch(proxy.kind, proxy.horizon).update(proxy)


func _activate(car: Dictionary, distance: float, from_proxy: bool) -> void:
	var body: TrafficCar
	for candidate in _pool:
		if candidate.drive.kind == car.kind:
			body = candidate
			_pool.erase(candidate)
			break
	if body == null:
		body = TrafficCar.new()
		body.name = "TrafficCar_%02d" % traffic_root.get_child_count()
		body.sync_to_physics = false
		body.wrecked.connect(_detach_incident)
		traffic_root.add_child(body)
		body.damage = _populate_vehicle(body, car.kind, car.paint, true)
		_set_actor_visibility(body)
	else:
		body.damage.paint = car.paint
		for panel in body.damage.paint_meshes:
			panel.material_override = car.paint
	body.drive = car
	var damage := body.damage
	car.body = body
	car.half_len = damage.hull.z * 0.5
	car.half_wheelbase = absf(damage.wheels[0].position.z)
	car.wheels = damage.wheels
	car.brake_lights = damage.brake_lights
	car.dist = distance
	car.speed = car.cruise_speed if from_proxy else car.cruise_speed * 0.6
	car.hold = 0.0
	car.braking = false
	car.wheel_angle = 0.0
	_place_traffic_car(car, 0.0)
	damage.start_transform = body.transform
	body.reset_physics_interpolation()
	body.add_to_group(&"metro_city_traffic")
	body.show()
	body.collision_layer = 1
	body.collision_mask = 1
	damage.collider.disabled = false
	traffic_cars.append(car)
	_waiting_since.erase(car.slot)
	_occupied[car.slot] = true


func _sleep_driver(car: Dictionary) -> void:
	var body: TrafficCar = car.body
	traffic_cars.erase(car)
	_occupied.erase(car.slot)
	body.remove_from_group(&"metro_city_traffic")
	body.damage.reset()
	body.hide()
	body.collision_layer = 0
	body.collision_mask = 0
	body.damage.collider.disabled = true
	car.hold = 0.0
	car.speed = 0.0
	car.braking = false
	car.brake_lights.hide()
	car.wheel_angle = 0.0
	for wheel: MeshInstance3D in car.wheels:
		wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)
	_pool.append(body)


func reserve_crash_site(site: Node3D) -> void:
	_dispatch_crash = AABB(site.global_position - CRASH_CLEARANCE, CRASH_CLEARANCE * 2.0)
	site.tree_exiting.connect(func() -> void: _dispatch_crash = AABB(), CONNECT_ONE_SHOT)
	for proxy in _proxies.duplicate():
		if _dispatch_crash.intersects(proxy.pose * _models[proxy.kind].bounds):
			_remove_proxy(proxy)
	for driver in traffic_cars.duplicate():
		if _dispatch_crash.intersects(driver.body.transform * _models[driver.kind].bounds):
			_sleep_driver(driver)


func reserve_tow_pickup(order: DispatchDuty, player_pos: Vector3) -> void:
	_tow_order = order
	var coupe: Node3D = order._coupe if order is RacingGame.MetroCraneTowDuty else order._items[0]
	_pickup_obstacle = coupe.global_position
	var work_area := _reserved_work_area()
	var views := _traffic_views()
	for i in range(traffic_cars.size() - 1, -1, -1):
		var car := traffic_cars[i]
		if work_area.has_point(car.pos) and car.pos.distance_to(player_pos) > ENTRY_GAP and not _in_view(views, car.body.transform, car.kind):
			_sleep_driver(car)
	var collider := coupe.find_children("*", "CollisionShape3D", true, false).front() as CollisionShape3D
	var size := (collider.shape as BoxShape3D).size
	var local_pose := coupe.global_transform.affine_inverse() * collider.global_transform
	var footprint := local_pose * AABB(-size * 0.5, size).grow(0.35)
	var bounds := coupe.global_transform * footprint
	if _pickup_occupied(bounds):
		_pending_pickup = {"coupe": coupe, "collider": collider, "bounds": bounds, "footprint": footprint}
		collider.disabled = true
		coupe.hide()
	else:
		_pending_pickup.clear()


func _pickup_occupied(bounds: AABB) -> bool:
	for car in traffic_cars:
		if bounds.intersects(car.body.transform * _models[car.kind].bounds):
			return true
	for body in _incidents:
		if (body.visible or not body.damage.collider.disabled) and bounds.intersects(body.transform * _models[body.drive.kind].bounds):
			return true
	for proxy in _proxies:
		if bounds.intersects(proxy.pose * _models[proxy.kind].bounds):
			return true
	return false


func _reveal_pickup() -> void:
	if is_instance_valid(_tow_order):
		if _pickup_occupied(_pending_pickup.coupe.global_transform * _pending_pickup.footprint):
			return
		if _tow_order.stage == 0 and not _tow_order.locked:
			_pending_pickup.collider.disabled = false
		_pending_pickup.coupe.show()
	_pending_pickup.clear()


func _approaching_work_site(pose: Transform3D, kind: int) -> bool:
	if not _pending_pickup.is_empty() and _pending_pickup.bounds.intersects(pose * _models[kind].bounds):
		return false
	var obstacle := _dispatch_crash.get_center() if _dispatch_crash.has_volume() else _pickup_obstacle
	return -pose.basis.z.dot(obstacle - pose.origin) > 0.0


func _reserved_work_area() -> AABB:
	if is_instance_valid(_tow_order) and _tow_order.stage == 0:
		var pickup := AABB(_tow_order.target_position - CRASH_CLEARANCE, CRASH_CLEARANCE * 2.0)
		return pickup.merge(_dispatch_crash) if _dispatch_crash.has_volume() else pickup
	return _dispatch_crash


func _populate_vehicle(body: PhysicsBody3D, kind: int, paint: StandardMaterial3D, active_lights: bool) -> VehicleDamage:
	var damage := VehicleDamage.new()
	damage.name = "VehicleVisual"
	damage.track = get_parent()
	damage.track.crash_effect_intensity_changed.connect(damage._update_smoke)
	damage.body = body
	damage.paint = paint
	damage.wreck_strength = VehicleDamage.BUS_WRECK_STRENGTH if kind == 5 else VehicleDamage.CAR_WRECK_STRENGTH
	body.add_child(damage)
	var parent := _bodywork.build(kind, paint, active_lights)
	damage.add_child(parent)
	damage.chassis = parent
	damage.paint_meshes.append(parent.paint_panel)
	damage.lights = parent.lights
	for light in damage.lights:
		damage.light_materials.append(light.material_override)
	damage.brake_lights = parent.brake_lights
	var main_panel := parent.paint_panel
	damage.chassis_bounds = main_panel.transform * main_panel.get_aabb()
	for panel: MeshInstance3D in parent.find_children("*", "MeshInstance3D", false, false):
		damage.chassis_bounds = damage.chassis_bounds.merge(panel.transform * panel.get_aabb())

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = _wheel_mesh
			w.material_override = _wheel_mat
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.rotation.z = PI * 0.5
			w.position = Vector3(sx * parent.wheel_x, 0.36, sz * parent.wheel_z)
			damage.add_child(w)
			damage.wheels.append(w)

	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = parent.hull
	collider.shape = shape
	collider.position.y = parent.hull.y * 0.5 + 0.14
	body.add_child(collider)
	damage.collider = collider
	damage.hull = parent.hull
	return damage


func _same_road_layer(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) <= LAYER_CLEARANCE and Roads.below_skyline(a) == Roads.below_skyline(b)


func _update_traffic(delta: float, player_pos: Vector3) -> void:
	traffic_steps = 0
	ai_pair_checks = 0
	var restricted := _crash_areas
	if not restricted.is_empty():
		var below := Roads.below_skyline(player_pos)
		if restricted.has(below) and player_pos.y >= restricted[below].position.y and player_pos.y <= restricted[below].end.y:
			restricted = restricted.duplicate()
			restricted[below] = restricted[below].merge(AABB(player_pos - CRASH_CLEARANCE, CRASH_CLEARANCE * 2.0))
	var work_area := _reserved_work_area()
	var count := traffic_cars.size()
	_traffic_positions.resize(count)
	_active_traffic_grid.clear()
	for i in count:
		var p: Vector3 = traffic_cars[i].pos
		_traffic_positions[i] = p
		var cell := Vector2i(floori(p.x / TRAFFIC_PAIR_CELL), floori(p.z / TRAFFIC_PAIR_CELL))
		if not _active_traffic_grid.has(cell):
			_active_traffic_grid[cell] = [i]
		else:
			_active_traffic_grid[cell].append(i)

	for i in count:
		traffic_steps += 1
		var car := traffic_cars[i]
		var body: TrafficCar = car.body
		var cruise: float = car.cruise_speed
		var target_speed := cruise
		var pos := _traffic_positions[i]
		var fwd: Vector3 = car.forward
		var half_len: float = car.half_len

		if not restricted.is_empty() or work_area.has_volume():
			var closure: AABB = restricted.get(Roads.below_skyline(pos), AABB())
			var front := pos + fwd * half_len
			var approaching := work_area.has_volume() and _approaching_work_site(body.transform, car.kind)
			if closure.has_point(front) or (approaching and work_area.has_point(front)):
				car.speed = 0.0
				target_speed = 0.0
			elif closure.has_point(front + fwd * 10.0) or (approaching and work_area.has_point(front + fwd * 10.0)):
				target_speed = 0.0

		if car.hold > 0.0:
			car.hold = maxf(0.0, car.hold - delta)
			target_speed = 0.0

		if car.has("proxy_stop"):
			var gap := fposmod(car.proxy_stop - car.dist, car.total) - half_len
			target_speed = minf(target_speed, _traffic_gap_speed(gap, cruise))

		var stop_speed := _signal_speed_limit(pos, fwd, half_len, cruise)
		target_speed = minf(target_speed, stop_speed)

		var rel_player := player_pos - pos
		var p_fwd := rel_player.dot(fwd)
		var p_lat := absf(rel_player.x * fwd.z - rel_player.z * fwd.x)
		if p_fwd > -1.0 and p_fwd < half_len + 15.0 and p_lat < 3.1 and _same_road_layer(pos, player_pos):
			var gap := p_fwd - half_len - 2.6
			if gap <= 2.4:
				target_speed = 0.0
				if p_fwd < half_len + 3.2:
					car.hold = maxf(car.hold, 0.8)
			else:
				target_speed = minf(target_speed, cruise * clampf((gap - 2.4) / 10.0, 0.0, 1.0))

		var car_cell := Vector2i(floori(pos.x / TRAFFIC_PAIR_CELL), floori(pos.z / TRAFFIC_PAIR_CELL))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var bucket: Variant = _active_traffic_grid.get(Vector2i(car_cell.x + dx, car_cell.y + dz))
				if bucket == null:
					continue
				for j: int in bucket:
					if i == j:
						continue
					ai_pair_checks += 1
					var rel := _traffic_positions[j] - pos
					if rel.length_squared() > 360.0 or not _same_road_layer(pos, _traffic_positions[j]):
						continue
					var other := traffic_cars[j]
					var o_fwd := rel.dot(fwd)
					var o_lat := absf(rel.x * fwd.z - rel.z * fwd.x)
					var other_fwd: Vector3 = other.forward
					var other_half: float = other.half_len
					var align := fwd.dot(other_fwd)
					var lat_lim := 2.4 if align > 0.5 else 3.2
					if o_fwd > 0.2 and o_fwd < half_len + other_half + 13.0 and o_lat < lat_lim:
						var gap: float = o_fwd - half_len - other_half
						target_speed = minf(target_speed, _traffic_gap_speed(gap, cruise))

		var across := fwd.cross(Vector3.UP)
		var half_width := body.damage.hull.x * 0.5
		for wreck in _wrecks:
			var rel := wreck.body.position - pos
			if rel.length_squared() > 440.0 or rel.dot(fwd) <= 0.0 or not _same_road_layer(pos, wreck.body.position):
				continue
			var pose := wreck.body.transform * wreck.wreck_hull_pose()
			var to_hull := pose.origin - pos
			var half := wreck.chassis_bounds.size * wreck.chassis.scale * 0.5
			var world_to_hull := pose.basis.transposed()
			var lateral_extent := (world_to_hull * across).abs().dot(half)
			if absf(to_hull.dot(across)) < half_width + lateral_extent + 0.35:
				var forward_extent := (world_to_hull * fwd).abs().dot(half)
				var gap := to_hull.dot(fwd) - half_len - forward_extent
				target_speed = minf(target_speed, _traffic_gap_speed(gap, cruise))

		var cell := Vector2i((Vector2(pos.x, pos.z) / CROSSWALK_GRID_CELL).floor())
		for pedestrian: Node3D in _crosswalk_grid.get(cell, []):
			var rel := pedestrian.position - pos
			if not _same_road_layer(pos, pedestrian.position):
				continue
			var pf := rel.dot(fwd)
			var pl := absf(rel.x * fwd.z - rel.z * fwd.x)
			if pf > 0.5 and pf < half_len + 10.5 and pl < 3.0:
				target_speed = 0.0
				break

		var rate := 13.5 if target_speed < car.speed else 5.2
		car.braking = target_speed + 0.35 < car.speed or target_speed < 0.5
		car.speed = move_toward(car.speed, target_speed, rate * delta)
		if car.speed == 0.0:
			car.brake_lights.visible = car.braking
			continue
		car.dist = fposmod(car.dist + car.speed * delta, car.total)
		_place_traffic_car(car, delta)
		_traffic_positions[i] = car.pos


func _traffic_gap_speed(gap: float, cruise: float) -> float:
	var speed := cruise * clampf((gap - 3.2) / 9.5, 0.0, 1.0)
	return 0.0 if speed < 0.5 else speed


func _signal_speed_limit(pos: Vector3, fwd: Vector3, half_len: float, cruise: float) -> float:
	var point := Vector2(pos.x, pos.z)
	var heading := Vector2(fwd.x, fwd.z)
	var best_limit := cruise
	var cell := Vector2i((point / SIGNAL_GRID_CELL).floor())
	for intersection in _signal_grid.get(cell, []):
		var center: Vector2 = intersection.pos
		if point.distance_squared_to(center) > 6400.0:
			continue
		for approach: Dictionary in intersection.approaches:
			var dist_to_line := Roads.stop_line_distance(approach, point, heading) - half_len
			if dist_to_line < -0.4 or dist_to_line > 30.0:
				continue
			if signal_state(intersection.signal_group, approach.axis) == SignalColor.GREEN:
				continue
			if dist_to_line <= 1.2:
				return 0.0
			best_limit = minf(best_limit, cruise * clampf((dist_to_line - 1.2) / 20.0, 0.0, 1.0))
	return best_limit


func _traffic_pose(route: Dictionary, distance: float, half_wheelbase: float) -> Transform3D:
	var sample := _sample_closed_loop(route.pts, route.segs, distance)
	var look := _sample_closed_loop(route.pts, route.segs, fposmod(distance + 2.6, route.total))
	return Roads.road_pose(sample, sample.direction_to(look), half_wheelbase)


func _place_traffic_car(car: Dictionary, delta: float) -> void:
	var body: TrafficCar = car.body
	body.transform = _traffic_pose(car, car.dist, car.half_wheelbase)
	car.pos = body.position
	car.forward = -body.basis.z.slide(Vector3.UP).normalized()
	car.brake_lights.visible = car.braking
	if delta > 0.0:
		car.wheel_angle = fposmod(car.wheel_angle - car.speed * delta / 0.36, TAU)
		for w: MeshInstance3D in car.wheels:
			w.rotation.x = car.wheel_angle


func _sample_closed_loop(pts: PackedVector2Array, segs: PackedFloat32Array, d: float) -> Vector2:
	var first := mini(segs.bsearch(d), segs.size() - 1)
	var start := segs[first - 1] if first > 0 else 0.0
	var t := clampf((d - start) / (segs[first] - start), 0.0, 1.0)
	return pts[first].lerp(pts[(first + 1) % pts.size()], t)


func _build_pedestrians() -> void:
	pedestrians_root = Node3D.new()
	pedestrians_root.name = "CityPedestrians"
	add_child(pedestrians_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 77341
	var ped_id := 0
	for path in Layout.pedestrian_paths():
		var kind: String = path.kind
		var count: int = path.count
		if kind == "crosswalk":
			var a: Vector2 = path.a
			var b: Vector2 = path.b
			var total := a.distance_to(b)
			for j in range(count):
				var entry := _make_pedestrian_node(ped_id, rng)
				entry.kind = "crosswalk"
				entry.ground_y = 0.09
				entry.a = a
				entry.b = b
				entry.total = total
				entry.signal_id = path.signal_id
				entry.signal_group = path.signal_group
				entry.walk_axis = path.walk_axis
				entry.dist = 0.0 if ped_id % 2 == 0 else total
				entry.start_dist = entry.dist
				entry.forward_dir = 1.0 if ped_id % 2 == 0 else -1.0
				entry.start_dir = entry.forward_dir
				entry.walk_speed = rng.randf_range(1.65, 2.05)
				_place_pedestrian(entry, 0.0, Vector3(9999.0, 0.0, 9999.0))
				pedestrians.append(entry)
				_index_area(_crosswalk_grid, Rect2(a, Vector2.ZERO).expand(b).grow(20.0), CROSSWALK_GRID_CELL, entry.node)
				ped_id += 1
		else:
			var pts: PackedVector2Array = path.points
			var segs := PackedFloat32Array()
			var total := 0.0
			var segment_count := pts.size() - 1 if kind == "sidewalk" else pts.size()
			for i in range(segment_count):
				total += pts[i].distance_to(pts[(i + 1) % pts.size()])
				segs.append(total)
			for j in range(count):
				var entry := _make_pedestrian_node(ped_id, rng)
				entry.kind = kind
				entry.ground_y = path.ground_y
				entry.pts = pts
				entry.segs = segs
				entry.total = total
				entry.dist = fposmod(float(j) * (total / float(count)) + rng.randf_range(0.0, 6.0), total)
				entry.start_dist = entry.dist
				entry.forward_dir = 1.0 if (ped_id % 2 == 0) else -1.0
				entry.start_dir = entry.forward_dir
				entry.walk_speed = rng.randf_range(1.35, 1.85)
				_place_pedestrian(entry, 0.0, Vector3(9999.0, 0.0, 9999.0))
				pedestrians.append(entry)
				ped_id += 1


func _batch_pedestrians() -> void:
	var count := pedestrians.size()
	var palette := Image.create_empty(count, 4, false, Image.FORMAT_RGBA8)
	var material := ShaderMaterial.new()
	material.shader = PEDESTRIAN_SHADER
	var meshes := [
		_bake_pedestrian_mesh(false, material),
		_bake_pedestrian_mesh(true, material),
	]
	var groups: Dictionary[Array, Array] = {}
	for i in count:
		var ped := pedestrians[i]
		var root: Node3D = ped.node
		var hair: bool = ped.hair
		palette.set_pixel(i, 0, TrafficBodywork.INK if i % 2 == 0 else Color("33444e"))
		palette.set_pixel(i, 1, COAT_COLORS[i % COAT_COLORS.size()])
		palette.set_pixel(i, 2, SKIN_COLORS[i % SKIN_COLORS.size()])
		palette.set_pixel(i, 3, Color("262220") if i % 3 != 0 else Color("6c462e"))
		var cell := Vector2i(floori(root.position.x / PEDESTRIAN_BATCH_SIZE), floori(root.position.z / PEDESTRIAN_BATCH_SIZE))
		var key := [cell, hair]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	material.set_shader_parameter(&"palette", ImageTexture.create_from_image(palette))
	for key in groups:
		var group: Array = groups[key]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_custom_data = true
		instances.mesh = meshes[int(key[1])]
		instances.instance_count = group.size()
		var batch := MultiMeshInstance3D.new()
		batch.name = "PedestrianBatch"
		batch.multimesh = instances
		pedestrians_root.add_child(batch, true)
		var bounds := AABB()
		for slot in group.size():
			var i: int = group[slot]
			var ped := pedestrians[i]
			var root: Node3D = ped.node
			ped.render_group = instances
			ped.render_slot = slot
			ped.palette_index = i
			ped.render_transform = root.transform
			ped.render_step = -1
			var swing := sin(ped.stride) * PED_MAX_SWING if ped.moving else 0.0
			_update_pedestrian_pose(ped, instances, root, swing)
			var path_box := _pedestrian_bounds(ped)
			bounds = path_box if slot == 0 else bounds.merge(path_box)
		instances.custom_aabb = bounds
		batch.visibility_range_end = 260.0 + bounds.size.length() * 0.5
		batch.visibility_range_end_margin = 15.0


func _pedestrian_bounds(ped: Dictionary) -> AABB:
	var y: float = ped.ground_y
	if ped.kind == "crosswalk":
		var a: Vector2 = ped.a
		var b: Vector2 = ped.b
		var box := AABB(Vector3(a.x, y, a.y), Vector3.ZERO).expand(Vector3(b.x, y + 2.2, b.y))
		return box.grow(2.8)
	var pts: PackedVector2Array = ped.pts
	var box := AABB(Vector3(pts[0].x, y, pts[0].y), Vector3.ZERO)
	for p in pts:
		box = box.expand(Vector3(p.x, y + 2.2, p.y))
	return box.grow(2.8)


func waiting_passenger_mesh(palette: Image) -> ArrayMesh:
	var material := ShaderMaterial.new()
	material.shader = PEDESTRIAN_SHADER
	material.set_shader_parameter(&"palette", ImageTexture.create_from_image(palette))
	return _bake_pedestrian_mesh(true, material, true)


func make_waiting_passenger(parent: Node3D, slot: int, coat: Material) -> Dictionary:
	var node := Node3D.new()
	node.name = "WaitingPassenger_%02d" % slot
	parent.add_child(node)
	var arm := Node3D.new()
	arm.position = RIGHT_ARM.pivot
	node.add_child(arm)
	var sleeve := _ped_mesh(arm, _ped_part_meshes[RIGHT_ARM.mesh], coat, RIGHT_ARM.offset)
	return {"node": node, "right_arm": arm, "sleeve": sleeve}


func _bake_pedestrian_mesh(hair: bool, material: Material, waiting := false) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var attributes := PackedFloat32Array()
	var indices := PackedInt32Array()
	var animation_bounds := AABB()
	for i in PEDESTRIAN_PARTS.size() - int(not hair):
		var part: Dictionary = PEDESTRIAN_PARTS[i]
		if waiting and part.joint == "right_arm":
			continue
		var pivot: Vector3 = part.pivot
		var local_offset: Vector3 = part.offset
		var mesh: Mesh = _ped_part_meshes[part.mesh]
		var arrays := mesh.surface_get_arrays(0)
		var offset := vertices.size()
		var angle: float = PED_MAX_SWING * part.swing_scale
		var minimum_cosine := cos(angle)
		var maximum_sine := sin(angle)
		var attribute := PackedFloat32Array([float(i), pivot.x, pivot.y, pivot.z])
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var vertex := point + local_offset
			var y_margin := absf(vertex.z) * maximum_sine
			var z_margin := absf(vertex.y) * maximum_sine
			var low := pivot + Vector3(vertex.x, minf(vertex.y, vertex.y * minimum_cosine) - y_margin, minf(vertex.z, vertex.z * minimum_cosine) - z_margin)
			var high := pivot + Vector3(vertex.x, maxf(vertex.y, vertex.y * minimum_cosine) + y_margin, maxf(vertex.z, vertex.z * minimum_cosine) + z_margin)
			if vertices.is_empty():
				animation_bounds.position = low
			animation_bounds = animation_bounds.expand(low).expand(high)
			vertices.append(vertex)
			attributes.append_array(attribute)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(offset + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = attributes
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	var format := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	mesh.surface_set_material(0, material)
	mesh.custom_aabb = animation_bounds.grow(0.001)
	return mesh


static func pedestrian_instance_data(palette_index: int, step := PED_SWING_SCALE) -> Color:
	return Color(palette_index, step >> 8, step & 255, 0.0)


func _update_pedestrian_pose(ped: Dictionary, instances: MultiMesh, root: Node3D, swing: float) -> void:
	var pose := root.transform
	var step := roundi((swing + 1.0) * PED_SWING_SCALE)
	if step == ped.render_step and pose == ped.render_transform:
		return
	var slot: int = ped.render_slot
	instances.set_instance_transform(slot, pose)
	instances.set_instance_custom_data(slot, pedestrian_instance_data(ped.palette_index, step))
	ped.render_transform = pose
	ped.render_step = step


func _make_pedestrian_node(ped_id: int, rng: RandomNumberGenerator) -> Dictionary:
	var node := Node3D.new()
	node.name = "Pedestrian_%02d" % ped_id
	pedestrians_root.add_child(node)
	return {"node": node, "hair": rng.randf() < 0.65, "stride": rng.randf() * TAU, "dodge": Vector2.ZERO,
		"hop": 0.0, "moving": true, "render_group": null, "pos_2d": Vector2.ZERO, "pending_delta": 0.0, "palette_index": ped_id}


func make_pedestrian_figure(parent: Node3D, figure_name: String, pants: Material, coat: Material, skin: Material, hair: Material) -> Dictionary:
	var root := Node3D.new()
	root.name = figure_name
	parent.add_child(root)
	var figure := {"node": root, "coat_parts": []}
	var materials: Array[Material] = [pants, coat, skin, hair]
	for i in PEDESTRIAN_PARTS.size() - int(hair == null):
		var part: Dictionary = PEDESTRIAN_PARTS[i]
		var part_parent := root
		var joint: String = part.joint
		if not joint.is_empty():
			part_parent = Node3D.new()
			part_parent.position = part.pivot
			root.add_child(part_parent)
			figure[joint] = part_parent
		var color_row: int = part.color_row
		var mesh := _ped_mesh(part_parent, _ped_part_meshes[part.mesh], materials[color_row], part.offset)
		if color_row == 1:
			figure.coat_parts.append(mesh)
		elif color_row == 2:
			figure.head = mesh
	return figure


func _ped_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _update_pedestrians(delta: float, player_pos: Vector3) -> void:
	_ped_tick += 1
	var p2 := Vector2(player_pos.x, player_pos.z)
	for ped in pedestrians:
		if ped.kind == "crosswalk":
			_place_pedestrian(ped, delta, player_pos)
			continue
		var d2: float = (ped.pos_2d as Vector2).distance_squared_to(p2)
		if d2 <= PED_NEAR_RADIUS_SQ:
			var step_dt: float = delta + ped.pending_delta
			ped.pending_delta = 0.0
			_place_pedestrian(ped, step_dt, player_pos)
		elif d2 <= PED_MID_RADIUS_SQ:
			ped.pending_delta += delta
			if ((ped.palette_index as int) + _ped_tick) & 3 == 0:
				var step_dt: float = ped.pending_delta
				ped.pending_delta = 0.0
				_place_pedestrian(ped, step_dt, player_pos)
		else:
			ped.pending_delta += delta


func _place_pedestrian(ped: Dictionary, delta: float, player_pos: Vector3) -> void:
	var base_2d := Vector2.ZERO
	var dir_2d := Vector2.UP
	var moving := true
	var kind: String = ped.kind
	var dist: float = ped.dist
	var total: float = ped.total
	var forward: float = ped.forward_dir
	var speed: float = ped.walk_speed

	if kind == "crosswalk":
		var a: Vector2 = ped.a
		var b: Vector2 = ped.b
		var at_start := dist <= 0.15 and forward > 0.0
		var at_end := dist >= total - 0.15 and forward < 0.0
		var can_walk := signal_state(ped.signal_group, ped.walk_axis) == SignalColor.GREEN
		if (at_start or at_end) and not can_walk:
			moving = false
		else:
			dist += forward * speed * delta
			if dist >= total:
				dist = total
				forward = -1.0
				moving = false
			elif dist <= 0.0:
				dist = 0.0
				forward = 1.0
				moving = false
		var t := clampf(dist / maxf(total, 0.001), 0.0, 1.0)
		base_2d = a.lerp(b, t)
		dir_2d = ((b - a) * forward).normalized()
	else:
		var next_dist := dist + forward * speed * delta
		var look_dist: float
		if kind == "sidewalk":
			dist = clampf(next_dist, 0.0, total)
			if next_dist >= total or next_dist <= 0.0:
				forward = -forward
			look_dist = clampf(dist + forward * 0.8, 0.0, total)
		else:
			dist = fposmod(next_dist, total)
			look_dist = fposmod(dist + forward * 0.8, total)
		var points: PackedVector2Array = ped.pts
		var segments: PackedFloat32Array = ped.segs
		base_2d = _sample_closed_loop(points, segments, dist)
		var ahead := _sample_closed_loop(points, segments, look_dist)
		var diff := ahead - base_2d
		if diff.length_squared() > 0.0001:
			dir_2d = diff.normalized()
	ped.dist = dist
	ped.forward_dir = forward

	var p2 := Vector2(player_pos.x, player_pos.z)
	var dodge: Vector2 = ped.dodge
	var hop: float = ped.hop
	var target_dodge := Vector2.ZERO
	var close_approach := 0.0
	if player_pos.y <= 4.5:
		var away := base_2d + dodge - p2
		var dist_to_player := away.length()
		if dist_to_player < 5.0:
			close_approach = 1.0 - smoothstep(0.7, 2.6, dist_to_player)
			var dodge_direction := away.normalized() if dist_to_player > 0.01 else dir_2d.orthogonal()
			target_dodge = dodge_direction * minf(5.0 - dist_to_player, 2.2 + close_approach * 0.4)
			if hop <= 0.01:
				hop = 1.0
	dodge = dodge.lerp(target_dodge, 1.0 - exp(-9.0 * delta)) if delta > 0.0 else Vector2.ZERO
	if hop > 0.0 and delta > 0.0:
		hop = maxf(0.0, hop - delta * 2.8)
	ped.dodge = dodge
	ped.hop = hop

	var final_2d := base_2d + dodge
	ped.pos_2d = final_2d
	var on_road := kind == "crosswalk" and dist > 1.8 and dist < total - 1.8
	var ground_y: float = 0.02 if on_road else ped.ground_y
	var hop_y := sin(hop * PI) * (0.34 + close_approach * 0.22)
	var node: Node3D = ped.node
	node.position = Vector3(final_2d.x, ground_y + hop_y, final_2d.y)
	node.rotation.y = atan2(-dir_2d.x, -dir_2d.y)
	ped.moving = moving

	var swing := 0.0
	if moving:
		var stride: float = ped.stride
		stride += delta * speed * 4.4
		ped.stride = stride
		swing = sin(stride) * PED_MAX_SWING
	var instances: MultiMesh = ped.render_group
	if instances != null:
		_update_pedestrian_pose(ped, instances, node, swing)
