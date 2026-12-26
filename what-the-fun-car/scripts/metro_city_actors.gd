extends Node3D

const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const PEDESTRIAN_SHADER = preload("res://scripts/metro_pedestrian.gdshader")
const TRAFFIC_FONT = preload("res://assets/type/Barlow-SemiBold.ttf")

enum SignalColor { GREEN, AMBER, RED }

const CYCLE_SECONDS := 22.0
const GREEN_SECONDS := 8.0
const AMBER_SECONDS := 2.0
const CLEAR_SECONDS := 1.0
const HALF_CYCLE := 11.0
const CRASH_CLEARANCE := 12.0
const SIGNAL_GRID_CELL := 128.0
const CROSSWALK_GRID_CELL := 64.0
const STATIC_ACTOR_BATCH_SIZE := 256.0
const PEDESTRIAN_BATCH_SIZE := 96.0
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

const INK := Color("1c2930")
const CHARCOAL := Color("273138")
const CREAM := Color("f4ecd8")
const TAXI_YELLOW := Color("f3be34")
const GLASS := Color("294856")
const CAR_COLORS := [
	Color("f3be34"), Color("d9583b"), Color("2f8c86"), Color("f0e5c8"),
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

	func step_fall(delta: float) -> void:
		if not broken:
			if _shudder_time <= 0.0:
				return
			_shudder_time = maxf(0.0, _shudder_time - delta)
			if _shudder_time <= 0.0:
				visual.basis = Basis.IDENTITY
			else:
				var sway := sin(_shudder_time * 58.0) * 0.12 * (_shudder_time / 0.14)
				visual.basis = Basis(_shudder_axis, sway)
			return
		var fall_span := FALL_SECONDS - KILL_HITSTOP
		if _fall_time >= fall_span:
			return
		if _hitstop > 0.0:
			_hitstop = maxf(0.0, _hitstop - delta)
			return
		_fall_time = minf(_fall_time + delta, fall_span)
		var t := _fall_time / fall_span
		var fall := t * t
		visual.basis = Basis(Vector3.UP.cross(_fall_direction), _fall_angle * fall)
		visual.position = Vector3.UP * (0.16 * fall) + _fall_direction * (0.36 * fall)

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
			smoke.amount = 24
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
		var ground: float = track.ground_height(Vector2(next.x, next.z))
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
	var damage: VehicleDamage

	func reset() -> void:
		damage.reset()
		set_batched(true)

	func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		set_batched(false)
		return damage.apply_impact(strength, direction, point)

	func apply_cannon_hit(direction: Vector3, point: Vector3) -> StringName:
		return apply_crash_impact(damage.cannon_strength(), direction, point)


class TrafficCar extends AnimatableBody3D:
	var damage: VehicleDamage
	var drive: Dictionary

	func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		var cue := damage.apply_impact(strength, direction, point)
		if damage.wrecked:
			drive.speed = 0.0
			drive.braking = false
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

var traffic_cars: Array[Dictionary] = []
var pedestrians: Array[Dictionary] = []
var parked_bodies: Array[ParkedCar] = []

var _signal_grid: Dictionary[Vector2i, Array] = {}
var _crosswalk_grid: Dictionary[Vector2i, Array] = {}
var _traffic_positions := PackedVector3Array()
var _active_traffic: Array[Dictionary] = []
var _wrecks: Array[VehicleDamage] = []
var _crash_area := Rect2()
var _signal_states := PackedInt32Array([-1, -1, -1, -1])
var _bulb_mats: Array = []
var _ped_walk_mats: Array = []
var _ped_stop_mats: Array = []
var _wheel_mesh: CylinderMesh
var _wheel_mat: StandardMaterial3D
var _brake_mat: StandardMaterial3D
var _headlight_mat: StandardMaterial3D
var _parked_headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _taxi_beacon_mat: StandardMaterial3D
var _van_roof_mat: StandardMaterial3D
var _batched_car_paint_mat: StandardMaterial3D
var _detail_box_mesh := BoxMesh.new()
var _box_meshes: Dictionary[Vector3, BoxMesh] = {}
var _vehicle_box_pairs: Dictionary[Array, ArrayMesh] = {}
var _vehicle_details: Dictionary[int, ArrayMesh] = {}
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
	if OS.has_feature("android"):
		for group: Node3D in [parked_root, traffic_root, signal_root, signal_batches]:
			for part: GeometryInstance3D in group.find_children("*", "GeometryInstance3D", true, false):
				var radius: float = part.multimesh.custom_aabb.size.length() * 0.5 if part is StaticActorBatch else 0.0
				var is_body := _car_materials.has(part.material_override) or part.material_override == _batched_car_paint_mat
				part.visibility_range_end = (440.0 if is_body else 220.0) + radius
				part.visibility_range_end_margin = 15.0
	_update_signal_materials()


func reset_actors() -> void:
	_crash_area = Rect2()
	elapsed = 0.0
	_update_signal_materials()
	for post: BreakableSignalPost in signal_root.get_children():
		post.reset()
	for body in parked_bodies:
		body.reset()
	for car in traffic_cars:
		var body: TrafficCar = car.body
		body.damage.reset()
		car.dist = car.start_dist
		car.speed = car.cruise_speed * 0.6
		car.hold = 0.0
		car.braking = false
		car.wheel_angle = 0.0
		for wheel: MeshInstance3D in car.wheels:
			wheel.rotation.x = 0.0
		_place_traffic_car(car, 0.0)
	for ped in pedestrians:
		ped.dist = ped.start_dist
		ped.forward_dir = ped.start_dir
		ped.dodge = Vector2.ZERO
		ped.hop = 0.0
		ped.stride = 0.0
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
	var zone := Rect2(Vector2(body.position.x, body.position.z), Vector2.ZERO).grow(CRASH_CLEARANCE)
	_crash_area = _crash_area.merge(zone) if _crash_area.has_area() else zone
	if body is ParkedCar:
		body.set_batched(false)
	else:
		body.drive.speed = 0.0
		body.drive.braking = true
		body.damage.brake_lights.show()


func take_for_towing(body: PhysicsBody3D) -> void:
	body.damage.recovery = VehicleDamage.Recovery.TOWED
	body.damage.collider.disabled = true
	body.damage._update_smoke()


func release_crash(involved: Array[PhysicsBody3D]) -> void:
	_crash_area = Rect2()
	for body in involved:
		if body is ParkedCar or body.damage.wrecked or body.damage.recovery == VehicleDamage.Recovery.TOWED:
			take_for_towing(body)
			body.hide()
		else:
			body.damage.recovery = VehicleDamage.Recovery.NONE
			body.drive.hold = 0.0


func step_city(delta: float, player_pos: Vector3) -> void:
	elapsed += delta
	_update_signal_materials()
	for post: BreakableSignalPost in signal_root.get_children():
		post.step_fall(delta)
	_wrecks.clear()
	for body in parked_bodies:
		if body.damage.recovery != VehicleDamage.Recovery.NONE:
			continue
		if body.damage.wrecked:
			body.damage.step_wreck(delta)
			_wrecks.append(body.damage)
		else:
			body.damage.step_shudder(delta)
	_active_traffic.clear()
	for car in traffic_cars:
		var body: TrafficCar = car.body
		if body.damage.recovery != VehicleDamage.Recovery.NONE:
			continue
		if body.damage.wrecked:
			body.damage.step_wreck(delta)
			car.pos = body.position
			_wrecks.append(body.damage)
		else:
			body.damage.step_shudder(delta)
			_active_traffic.append(car)
	_update_pedestrians(delta, player_pos)
	_update_traffic(delta, player_pos)


func _init_shared_resources() -> void:
	_wheel_mesh = CylinderMesh.new()
	_wheel_mesh.top_radius = 0.36
	_wheel_mesh.bottom_radius = 0.36
	_wheel_mesh.height = 0.28
	_wheel_mesh.radial_segments = 12
	_wheel_mesh.rings = 0

	_wheel_mat = _simple_mat(Color("22272a"), 0.90)
	_trim_mat = _simple_mat(CHARCOAL, 0.75)
	_glass_mat = _simple_mat(GLASS, 0.25, 0.15)
	_headlight_mat = _simple_mat(Color("fff6d4"), 0.25, 0.0, Color("fff0ba"), 1.1)
	_parked_headlight_mat = _simple_mat(CREAM, 0.3)
	_taillight_mat = _simple_mat(Color("8a2420"), 0.4)
	_brake_mat = _simple_mat(Color("ff3b2f"), 0.25, 0.0, Color("ff3b2f"), 1.65)
	_taxi_beacon_mat = _simple_mat(Color("ffedb7"), 0.3, 0.0, TAXI_YELLOW, 0.9)
	_van_roof_mat = _simple_mat(CREAM, 0.65)

	_batched_car_paint_mat = StandardMaterial3D.new()
	_batched_car_paint_mat.roughness = 0.42
	_batched_car_paint_mat.metallic = 0.08
	_batched_car_paint_mat.vertex_color_use_as_albedo = true
	_batched_car_paint_mat.vertex_color_is_srgb = true

	for col in CAR_COLORS:
		_car_materials.append(_simple_mat(col, 0.42, 0.08))

	for g in range(2):
		var group_arr := []
		var walk_arr := []
		var stop_arr := []
		for axis_i in range(2):
			var bulbs := [
				_simple_mat(Color("283439"), 0.45),
				_simple_mat(Color("283439"), 0.45),
				_simple_mat(Color("283439"), 0.45),
			]
			group_arr.append(bulbs)
			walk_arr.append(_simple_mat(Color("223035"), 0.45))
			stop_arr.append(_simple_mat(Color("223035"), 0.45))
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


func _simple_mat(color: Color, roughness := 0.8, metallic := 0.0, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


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

	var housing_mat := _simple_mat(Color("192329"), 0.65)
	var pole_mat := _simple_mat(Color("34434a"), 0.65, 0.2)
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
		body.add_to_group(&"metro_city_parked_cars")
		body.position = spot.pos
		body.rotation.y = spot.yaw
		parked_root.add_child(body)
		var kind: int = spot.kind
		var col_idx: int = 0 if kind == 1 else spot.color_idx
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

	var rng := RandomNumberGenerator.new()
	rng.seed = 51923
	var car_id := 0
	for loop_spec in Layout.traffic_loops():
		var pts: PackedVector2Array = loop_spec.points
		var seg_lens := PackedFloat32Array()
		var total := 0.0
		for i in range(pts.size()):
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var d := a.distance_to(b)
			total += d
			seg_lens.append(total)
		var count: int = loop_spec.count
		for j in range(count):
			var start_d := fposmod((float(j) + float(loop_spec.phase)) * (total / float(count)), total)
			var is_bus := bool(loop_spec.bus) and j == 0
			var kind := 5 if is_bus else (1 if rng.randf() < 0.28 else (rng.randi() % 5))
			var col_idx := 2 if is_bus else (0 if kind == 1 else rng.randi() % CAR_COLORS.size())
			var body := TrafficCar.new()
			body.name = "TrafficCar_%02d" % car_id
			body.sync_to_physics = false
			body.add_to_group(&"metro_city_traffic")
			traffic_root.add_child(body)
			var damage := _populate_vehicle(body, kind, _car_materials[col_idx], true)
			body.damage = damage
			var cruise := 9.2 if is_bus else rng.randf_range(11.0, 13.8)
			var entry := {
				"body": body,
				"loop_id": loop_spec.id,
				"pts": pts,
				"segs": seg_lens,
				"total": total,
				"dist": start_d,
				"start_dist": start_d,
				"speed": cruise * 0.6,
				"cruise_speed": cruise,
				"half_len": damage.hull.z * 0.5,
				"wheels": damage.wheels,
				"brake_lights": damage.brake_lights,
				"wheel_angle": 0.0,
				"pos": Vector3.ZERO,
				"forward": Vector3.FORWARD,
				"hold": 0.0,
				"braking": false,
			}
			body.drive = entry
			_place_traffic_car(entry, 0.0)
			damage.start_transform = body.transform
			traffic_cars.append(entry)
			car_id += 1


func _populate_vehicle(body: PhysicsBody3D, kind: int, paint: StandardMaterial3D, active_lights: bool) -> VehicleDamage:
	var damage := VehicleDamage.new()
	damage.name = "VehicleVisual"
	damage.track = get_parent()
	damage.track.crash_effect_intensity_changed.connect(damage._update_smoke)
	damage.body = body
	damage.paint = paint
	damage.wreck_strength = VehicleDamage.BUS_WRECK_STRENGTH if kind == 5 else VehicleDamage.CAR_WRECK_STRENGTH
	body.add_child(damage)
	var parent := Node3D.new()
	parent.name = "Chassis"
	damage.add_child(parent)
	damage.chassis = parent
	var body_size := Vector3(1.94, 0.68, 4.35)
	var cabin_size := Vector3(1.66, 0.60, 2.05)
	var cabin_off := Vector3(0.0, 1.12, 0.16)
	var wheel_x := 0.88
	var wheel_z := 1.32
	var hull := Vector3(1.98, 1.48, 4.40)

	match kind:
		2:
			body_size = Vector3(1.76, 0.66, 3.40)
			cabin_size = Vector3(1.56, 0.62, 1.85)
			cabin_off = Vector3(0.0, 1.10, 0.22)
			wheel_x = 0.80
			wheel_z = 1.05
			hull = Vector3(1.80, 1.46, 3.46)
		3:
			body_size = Vector3(2.04, 0.80, 4.55)
			cabin_size = Vector3(1.82, 0.72, 2.55)
			cabin_off = Vector3(0.0, 1.28, 0.25)
			wheel_x = 0.94
			wheel_z = 1.40
			hull = Vector3(2.08, 1.76, 4.60)
		4:
			body_size = Vector3(2.06, 1.45, 4.75)
			cabin_size = Vector3(1.90, 0.56, 1.45)
			cabin_off = Vector3(0.0, 1.42, -1.45)
			wheel_x = 0.95
			wheel_z = 1.46
			hull = Vector3(2.10, 2.05, 4.80)
		5:
			body_size = Vector3(2.42, 2.25, 8.60)
			cabin_size = Vector3(2.36, 0.92, 7.90)
			cabin_off = Vector3(0.0, 1.88, 0.0)
			wheel_x = 1.12
			wheel_z = 2.65
			hull = Vector3(2.46, 2.65, 8.65)

	var body_center := Vector3(0.0, 0.28 + body_size.y * 0.5, 0.0)
	if kind == 4:
		damage.paint_meshes.append(_v_box(parent, body_size, body_center, paint))
		_v_box(parent, Vector3(1.98, 0.72, 3.15), Vector3(0.0, 1.56, 0.74), _van_roof_mat)
		_v_box(parent, Vector3(1.80, 0.56, 0.14), Vector3(0.0, 1.44, -2.35), _glass_mat)
	elif kind == 5:
		damage.paint_meshes.append(_v_box(parent, body_size, body_center, paint))
		var route_mat := _simple_mat(Color("ffc773"), 0.4, 0.0, Color("f5a548"), 0.9)
		damage.lights.append(_v_box(parent, Vector3(1.44, 0.132, 0.036), Vector3(0.0, 2.434, -4.375), route_mat))
		_traffic_label(parent, "M1  METRO PLAZA", Vector3(0.0, 2.434, -4.397), 0.0043, PI)
	else:
		damage.paint_meshes.append(_vehicle_box_pair(parent, paint, body_size, body_center, cabin_size, cabin_off))
		var glass_center := cabin_off + Vector3(0.0, -0.02, 0.0)
		var side_glass := Vector3(cabin_size.x + 0.06, cabin_size.y * 0.70, cabin_size.z - 0.22)
		var end_glass := Vector3(cabin_size.x - 0.18, cabin_size.y * 0.70, cabin_size.z + 0.06)
		_vehicle_box_pair(parent, _glass_mat, side_glass, glass_center, end_glass, glass_center)
		if kind == 1:
			var beacon := cabin_off + Vector3(0.0, cabin_size.y * 0.5 + 0.115, -0.15)
			damage.lights.append(_v_box(parent, Vector3(0.62, 0.17, 0.30), beacon, _taxi_beacon_mat))
			for end: float in [-1.0, 1.0]:
				var yaw := PI if end < 0.0 else 0.0
				_traffic_label(parent, "TAXI", beacon + Vector3(0.0, 0.001, end * 0.153), 0.0047, yaw)
				_traffic_label(parent, "TX-204", Vector3(0.0, 0.486, end * 2.294), 0.0028, yaw)

	if kind == 1 or kind == 5:
		if not _vehicle_details.has(kind):
			_vehicle_details[kind] = _taxi_details(body_size, cabin_size, cabin_off) if kind == 1 else _bus_details()
		Parts.part(parent, Vector3.ZERO, _vehicle_details[kind], null).name = "TaxiDetails" if kind == 1 else "BusDetails"

	var bumper_z := body_size.z * 0.5 + 0.03
	var bumper_y := 0.40 if kind == 1 or kind == 5 else 0.38
	var bumper_size := Vector3(body_size.x * 0.92, 0.20, 0.14)
	_vehicle_box_pair(parent, _trim_mat, bumper_size, Vector3(0.0, bumper_y, -bumper_z), bumper_size, Vector3(0.0, bumper_y, bumper_z))

	var hl_y := 0.72 if kind < 5 else 0.88
	var hl_x := body_size.x * 0.34
	var headlight_material := _headlight_mat if active_lights else _parked_headlight_mat
	var headlight_size := Vector3(0.32, 0.16, 0.08)
	var left_headlight := Vector3(-hl_x, hl_y, -bumper_z - 0.02)
	var right_headlight := Vector3(hl_x, hl_y, -bumper_z - 0.02)
	damage.lights.append(_vehicle_box_pair(parent, headlight_material, headlight_size, left_headlight, headlight_size, right_headlight))
	for light in damage.lights:
		damage.light_materials.append(light.material_override)

	var brake_node := Node3D.new()
	parent.add_child(brake_node)
	var taillight_size := Vector3(0.34, 0.15, 0.08)
	var left_taillight := Vector3(-hl_x, hl_y, bumper_z + 0.02)
	var right_taillight := Vector3(hl_x, hl_y, bumper_z + 0.02)
	_vehicle_box_pair(parent, _taillight_mat, taillight_size, left_taillight, taillight_size, right_taillight)
	if active_lights:
		var brake_size := Vector3(0.38, 0.18, 0.10)
		var left_brake := Vector3(-hl_x, hl_y, bumper_z + 0.04)
		var right_brake := Vector3(hl_x, hl_y, bumper_z + 0.04)
		_vehicle_box_pair(brake_node, _brake_mat, brake_size, left_brake, brake_size, right_brake)
	brake_node.visible = false
	damage.brake_lights = brake_node
	var main_panel := damage.paint_meshes[0]
	damage.chassis_bounds = main_panel.transform * main_panel.get_aabb()
	for panel: MeshInstance3D in parent.find_children("*", "MeshInstance3D", false, false):
		damage.chassis_bounds = damage.chassis_bounds.merge(panel.transform * panel.get_aabb())

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = _wheel_mesh
			w.material_override = _wheel_mat
			w.rotation.z = PI * 0.5
			w.position = Vector3(sx * wheel_x, 0.36, sz * wheel_z)
			damage.add_child(w)
			damage.wheels.append(w)

	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = hull
	collider.shape = shape
	collider.position.y = hull.y * 0.5 + 0.14
	body.add_child(collider)
	damage.collider = collider
	damage.hull = hull
	return damage


func _taxi_details(body_size: Vector3, cabin_size: Vector3, cabin_off: Vector3) -> ArrayMesh:
	var surfaces: Dictionary[Material, SurfaceTool] = {}
	var white := _simple_mat(Color("fff9ee"), 0.54)
	var black := _simple_mat(Color("151b1e"), 0.48)
	var chrome := _simple_mat(Color("b9c9c9"), 0.28, 0.65)
	var reflection := _simple_mat(Color("5b8089"), 0.32, 0.14)
	var glass_x := (cabin_size.x + 0.06) * 0.5
	var sign := cabin_off + Vector3(0.0, cabin_size.y * 0.5, -0.15)
	_detail_box(surfaces, Vector3(0.72, 0.048, 0.41), sign + Vector3.UP * 0.024, _trim_mat)
	_detail_box(surfaces, Vector3(0.72, 0.17, 0.052), Vector3(0.0, 0.735, -2.193), _trim_mat)
	for slat in 3:
		_detail_box(surfaces, Vector3(0.66, 0.012, 0.022), Vector3(0.0, 0.684 + slat * 0.046, -2.225), chrome)
	for side: float in [-1.0, 1.0]:
		for column in 28:
			var z := (column - 13.5) * 0.134
			for row in 2:
				var finish := white if (column + row) % 2 == 0 else black
				_detail_box(surfaces, Vector3(0.008, 0.084, 0.133), Vector3(side * (body_size.x * 0.5 + 0.003), 0.77 + row * 0.085, z), finish)
		_detail_box(surfaces, Vector3(0.019, 0.028, 1.87), cabin_off + Vector3(side * (glass_x + 0.007), -0.235, 0.0), chrome)
		_detail_box(surfaces, Vector3(0.010, 0.045, 1.81), cabin_off + Vector3(side * (glass_x + 0.005), 0.157, 0.0), reflection)
		for pillar: Vector2 in [Vector2(-0.83, 0.22), Vector2(-0.03, 0.04), Vector2(0.83, -0.20)]:
			var point := cabin_off + Vector3(side * (glass_x + 0.011), -0.02, pillar.x)
			_detail_box(surfaces, Vector3(0.022, 0.421, 0.078), point, black, Basis(Vector3.RIGHT, pillar.y))
		var glass_front := cabin_off.z - (cabin_size.z + 0.06) * 0.5
		_detail_box(surfaces, Vector3(0.072, 0.424, 0.022), Vector3(side * 0.727, cabin_off.y - 0.02, glass_front - 0.007), _trim_mat)
		_detail_box(surfaces, Vector3(0.19, 0.045, 0.076), Vector3(side * 0.936, 1.008, -0.67), _trim_mat)
		_detail_box(surfaces, Vector3(0.142, 0.104, 0.195), Vector3(side * 1.019, 1.048, -0.68), _trim_mat)
		_detail_box(surfaces, Vector3(0.102, 0.068, 0.012), Vector3(side * 1.034, 1.048, -0.582), reflection)
		for handle_z: float in [-0.22, 0.70]:
			_detail_box(surfaces, Vector3(0.018, 0.026, 0.14), Vector3(side * 0.976, 0.921, handle_z), chrome)
	for end: float in [-1.0, 1.0]:
		_detail_box(surfaces, Vector3(0.36, 0.13, 0.035), Vector3(0.0, 0.486, end * 2.264), _trim_mat)
		_detail_box(surfaces, Vector3(0.31, 0.095, 0.016), Vector3(0.0, 0.486, end * 2.284), white)
	return _detail_mesh(surfaces)


func _bus_details() -> ArrayMesh:
	var surfaces: Dictionary[Material, SurfaceTool] = {}
	var cream := _simple_mat(CREAM, 0.55)
	var steel := _simple_mat(Color("b4c1c0"), 0.33, 0.55)
	var reflection := _simple_mat(Color("557b87"), 0.30, 0.15)
	var dark := _simple_mat(INK, 0.62)
	var rake := Basis(Vector3.RIGHT, 0.045)
	_detail_box(surfaces, Vector3(2.45, 1.15, 8.62), Vector3(0.0, 2.0, 0.0), cream)
	_detail_box(surfaces, Vector3(2.37, 0.075, 8.48), Vector3(0.0, 2.597, 0.0), _trim_mat)
	_detail_box(surfaces, Vector3(2.24, 0.795, 0.055), Vector3(0.0, 1.934, -4.344), dark, rake)
	_detail_box(surfaces, Vector3(2.11, 0.692, 0.021), Vector3(0.0, 1.932, -4.377), _glass_mat, rake)
	_detail_box(surfaces, Vector3(2.05, 0.062, 0.016), Vector3(0.0, 2.214, -4.386), reflection, rake)
	_detail_box(surfaces, Vector3(1.65, 0.203, 0.070), Vector3(0.0, 2.434, -4.34), dark)
	_detail_box(surfaces, Vector3(2.04, 0.66, 0.052), Vector3(0.0, 1.943, 4.327), _trim_mat)
	_detail_box(surfaces, Vector3(1.91, 0.55, 0.021), Vector3(0.0, 1.943, 4.356), _glass_mat)
	_detail_box(surfaces, Vector3(1.86, 0.054, 0.012), Vector3(0.0, 2.155, 4.366), reflection)
	_detail_box(surfaces, Vector3(1.45, 0.49, 0.047), Vector3(0.0, 1.035, 4.324), dark)
	for slat in 5:
		_detail_box(surfaces, Vector3(1.33, 0.024, 0.025), Vector3(0.0, 0.866 + slat * 0.080, 4.351), steel)
	for wiper: float in [-1.0, 1.0]:
		_detail_box(surfaces, Vector3(0.024, 0.38, 0.019), Vector3(wiper * 0.43, 1.775, -4.411), dark, Basis(Vector3.BACK, wiper * 0.87))
	for pod_z: float in [-1.38, 1.35]:
		_detail_box(surfaces, Vector3(1.57, 0.07, 1.36), Vector3(0.0, 2.64, pod_z), dark)
		_detail_box(surfaces, Vector3(1.45, 0.125, 1.20), Vector3(0.0, 2.712, pod_z), cream)
		for side: float in [-1.0, 1.0]:
			for slat in 5:
				_detail_box(surfaces, Vector3(0.018, 0.049, 0.098), Vector3(side * 0.726, 2.712, pod_z + (slat - 2) * 0.171), _trim_mat)
	for side: float in [-1.0, 1.0]:
		_detail_box(surfaces, Vector3(0.032, 0.052, 8.27), Vector3(side * 1.224, 1.425, 0.0), steel)
		for skirt: Vector2 in [Vector2(-3.63, 1.15), Vector2(0.0, 4.42), Vector2(3.63, 1.15)]:
			_detail_box(surfaces, Vector3(0.048, 0.301, skirt.y), Vector3(side * 1.221, 0.511, skirt.x), _trim_mat)
		for bay in 7:
			if side > 0.0 and (bay == 0 or bay == 3):
				continue
			var bay_z := (bay - 3) * 1.12
			_detail_box(surfaces, Vector3(0.038, 0.755, 1.057), Vector3(side * 1.237, 1.956, bay_z), dark)
			_detail_box(surfaces, Vector3(0.016, 0.632, 0.950), Vector3(side * 1.259, 1.957, bay_z), _glass_mat)
			_detail_box(surfaces, Vector3(0.012, 0.052, 0.920), Vector3(side * 1.265, 2.190, bay_z), reflection)
		_detail_box(surfaces, Vector3(0.27, 0.054, 0.14), Vector3(side * 1.28, 2.075, -4.11), _trim_mat)
		_detail_box(surfaces, Vector3(0.10, 0.32, 0.187), Vector3(side * 1.369, 1.959, -4.13), _trim_mat)
		_detail_box(surfaces, Vector3(0.070, 0.25, 0.014), Vector3(side * 1.380, 1.962, -4.032), reflection)
	for door_z: float in [-3.36, 0.0]:
		_detail_box(surfaces, Vector3(0.05, 1.713, 1.06), Vector3(1.247, 1.433, door_z), steel)
		_detail_box(surfaces, Vector3(0.024, 1.614, 0.978), Vector3(1.274, 1.433, door_z), dark)
		for leaf: float in [-1.0, 1.0]:
			var leaf_z := door_z + leaf * 0.239
			_detail_box(surfaces, Vector3(0.012, 1.104, 0.417), Vector3(1.291, 1.660, leaf_z), _glass_mat)
			_detail_box(surfaces, Vector3(0.012, 0.048, 0.394), Vector3(1.298, 2.130, leaf_z), reflection)
			_detail_box(surfaces, Vector3(0.015, 0.200, 0.031), Vector3(1.300, 1.431, door_z + leaf * 0.084), steel)
		_detail_box(surfaces, Vector3(0.060, 0.072, 1.049), Vector3(1.265, 0.599, door_z), steel)
	return _detail_mesh(surfaces)


func _traffic_label(parent: Node3D, caption: String, point: Vector3, pixel_size: float, yaw: float) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font = TRAFFIC_FONT
	label.font_size = 32
	label.pixel_size = pixel_size
	label.modulate = INK
	label.outline_size = 0
	label.position = point
	label.rotation.y = yaw
	parent.add_child(label)


func _detail_box(surfaces: Dictionary[Material, SurfaceTool], size: Vector3, point: Vector3, finish: Material, orientation := Basis.IDENTITY) -> void:
	if not surfaces.has(finish):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(finish)
		surfaces[finish] = surface
	surfaces[finish].append_from(_detail_box_mesh, 0, Transform3D(orientation.scaled_local(size), point))


func _detail_mesh(surfaces: Dictionary[Material, SurfaceTool]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in surfaces.values():
		surface.commit(mesh)
	return mesh


func _v_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	if not _box_meshes.has(size):
		var box := BoxMesh.new()
		box.size = size
		_box_meshes[size] = box
	return Parts.part(parent, pos, _box_meshes[size], mat)


func _vehicle_box_pair(parent: Node3D, finish: Material, first_size: Vector3, first_pos: Vector3, second_size: Vector3, second_pos: Vector3) -> MeshInstance3D:
	var boxes := [first_size, first_pos, second_size, second_pos]
	var mesh: ArrayMesh = _vehicle_box_pairs.get(boxes)
	if mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.append_from(_detail_box_mesh, 0, Transform3D(Basis.from_scale(first_size), first_pos))
		surface.append_from(_detail_box_mesh, 0, Transform3D(Basis.from_scale(second_size), second_pos))
		var arrays := surface.commit_to_arrays()
		var box_arrays := _detail_box_mesh.surface_get_arrays(0)
		for attribute: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
			var box_attribute: Variant = box_arrays[attribute]
			arrays[attribute] = box_attribute + box_attribute
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_vehicle_box_pairs[boxes] = mesh
	return Parts.part(parent, Vector3.ZERO, mesh, finish)


func _update_traffic(delta: float, player_pos: Vector3) -> void:
	var restricted := _crash_area
	if restricted.has_area():
		restricted = restricted.merge(Rect2(Vector2(player_pos.x, player_pos.z), Vector2.ZERO).grow(CRASH_CLEARANCE))
	_traffic_positions.resize(_active_traffic.size())
	for i in _active_traffic.size():
		_traffic_positions[i] = _active_traffic[i].pos

	for i in _active_traffic.size():
		var car := _active_traffic[i]
		var body: TrafficCar = car.body
		var cruise: float = car.cruise_speed
		var target_speed := cruise
		var pos := _traffic_positions[i]
		var fwd: Vector3 = car.forward
		var half_len: float = car.half_len

		if restricted.has_area():
			var heading := Vector2(fwd.x, fwd.z)
			var front := Vector2(pos.x, pos.z) + heading * half_len
			if restricted.has_point(front):
				car.speed = 0.0
				target_speed = 0.0
			elif restricted.has_point(front + heading * 10.0):
				target_speed = 0.0

		if car.hold > 0.0:
			car.hold = maxf(0.0, car.hold - delta)
			target_speed = 0.0

		var stop_speed := _signal_speed_limit(pos, fwd, half_len, cruise)
		target_speed = minf(target_speed, stop_speed)

		if player_pos.y <= 4.5:
			var rel_player := player_pos - pos
			rel_player.y = 0.0
			var p_fwd := rel_player.dot(fwd)
			var p_lat := absf(rel_player.x * fwd.z - rel_player.z * fwd.x)
			if p_fwd > -1.0 and p_fwd < half_len + 15.0 and p_lat < 3.1:
				var gap := p_fwd - half_len - 2.6
				if gap <= 2.4:
					target_speed = 0.0
					if p_fwd < half_len + 3.2:
						car.hold = maxf(car.hold, 0.8)
				else:
					target_speed = minf(target_speed, cruise * clampf((gap - 2.4) / 10.0, 0.0, 1.0))

		for j in _traffic_positions.size():
			if i == j:
				continue
			var rel := _traffic_positions[j] - pos
			rel.y = 0.0
			if rel.length_squared() > 360.0:
				continue
			var other := _active_traffic[j]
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
			var rel := (wreck.body.position - pos).slide(Vector3.UP)
			if rel.length_squared() > 440.0 or rel.dot(fwd) <= 0.0:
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
			rel.y = 0.0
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


func _place_traffic_car(car: Dictionary, delta: float) -> void:
	var sample := _sample_closed_loop(car.pts, car.segs, car.dist)
	var look := _sample_closed_loop(car.pts, car.segs, fposmod(car.dist + 2.6, car.total))
	var dir := look - sample
	if dir.length_squared() < 0.0001:
		dir = Vector2(0.0, -1.0)
	dir = dir.normalized()
	var pos := Vector3(sample.x, 0.0, sample.y)
	var fwd := Vector3(dir.x, 0.0, dir.y)
	var yaw := atan2(-dir.x, -dir.y)
	var body: AnimatableBody3D = car.body
	body.position = pos
	body.rotation.y = yaw
	car.pos = pos
	car.forward = fwd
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
		palette.set_pixel(i, 0, INK if i % 2 == 0 else Color("33444e"))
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
	return {"node": node, "hair": rng.randf() < 0.65, "stride": rng.randf() * TAU, "dodge": Vector2.ZERO, "hop": 0.0, "moving": true, "render_group": null}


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
	for ped in pedestrians:
		_place_pedestrian(ped, delta, player_pos)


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
