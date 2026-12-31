extends RacingTrack

signal road_objects_reset
signal crash_effect_intensity_changed

const Layout = preload("res://scripts/port_alder_layout.gd")
const Gully = preload("res://scripts/alder_gully.gd")
const Ridge = preload("res://scripts/alder_ridge.gd")
const Terrain = preload("res://scripts/port_alder_terrain.gd")
const Scenery = preload("res://scripts/port_alder_scenery.gd")
const Water = preload("res://scripts/course_water.gdshader")
const GRASS := Color("9fac7d")
const SAND := Color("e9cf9b")
const PAINT := Color("fff0ce")
const GOLD := Color("e6b659")
const FLIGHT_DEPTH_STEP := 4.0 / 16777216.0
const FLIGHT_VEHICLE_AIRSPEED := 37.0
const FLIGHT_BIRD_AIRSPEED := 18.0
const ISLAND_SURFACE_Y := -0.04
const PROP_CHUNK_SIZE := 96.0
const PROP_DRAW_DISTANCE := 180.0
const PROP_LOD_BIAS := 4.0
const CRASH_BURST_LIMIT := 6
const IMPACT_BURST_LIMIT := 8
const FLASH_LIMIT := 8
const BREAK_THRESHOLDS := {"cone": 4400.0, "sign": 6600.0, "tire": 8800.0, "crate": 13200.0, "drum": 16500.0}
const PROP_FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const ORCHARD_WEST := -275.0
const ORCHARD_EAST := -65.0
const ORCHARD_HALF_DEPTH := 108.0
const ORCHARD_RELIEF_AREA := Rect2(ORCHARD_WEST, -ORCHARD_HALF_DEPTH, ORCHARD_EAST - ORCHARD_WEST, 2.0 * ORCHARD_HALF_DEPTH)
const JUNCTION_CELL_SIZE := 64.0
const EDGE_PAINT_CLEARANCE := 5.0
const CROSSINGS := [
	Rect2(-8, -15.8, 16, 3.6), Rect2(-8, 12.2, 16, 3.6),
	Rect2(-15.8, -8.5, 3.6, 17), Rect2(12.2, -8.5, 3.6, 17),
	Rect2(-8, 75.2, 16, 3.6), Rect2(-8, 97.2, 16, 3.6)
]

class PropBatch extends MultiMeshInstance3D:
	var intact: Array[RoadProp] = []

	func withdraw(body: RoadProp) -> void:
		var last: RoadProp = intact.pop_back()
		multimesh.visible_instance_count = intact.size()
		if last != body:
			intact[body.render_slot] = last
			last.render_slot = body.render_slot
			last.sync_visual(last.global_transform, true)
		body.render_slot = intact.size()

	func restore(body: RoadProp) -> void:
		body.render_slot = intact.size()
		intact.append(body)
		body.sync_visual(body.global_transform, true)
		multimesh.visible_instance_count = intact.size()


class CrashChips extends MultiMeshInstance3D:
	const LIFE := 0.67
	const VELOCITIES := [
		Vector3(-1.6, 2.5, -0.8), Vector3(1.0, 3.7, -1.7), Vector3(-0.4, 4.5, -2.4),
		Vector3(2.2, 2.9, -1.1), Vector3(-2.0, 3.8, -2.0)
	]
	var _age := 0.0
	var _size: float

	func _init() -> void:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.instance_count = VELOCITIES.size()
		multimesh.custom_aabb = AABB(Vector3(-3, -4, -3), Vector3(6, 7, 6))
		stop()

	func scatter(mesh: Mesh, point: Vector3, direction: Vector3, size: float, count: int) -> void:
		global_transform = Transform3D(Basis(Vector3.UP, atan2(direction.x, direction.z)), point)
		multimesh.mesh = mesh
		multimesh.visible_instance_count = count
		_size = size
		_age = 0.0
		_physics_process(0.0)
		show()
		set_physics_process(true)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			stop()
			return
		var scale_out := 1.0 - smoothstep(LIFE * 0.70, LIFE, _age)
		for i in multimesh.visible_instance_count:
			var velocity: Vector3 = VELOCITIES[i]
			var offset := velocity * _age + Vector3.DOWN * (7.0 * _age * _age)
			var spin := Basis(Vector3.FORWARD, i + velocity.x * 3.0 * _age) * Basis(Vector3.RIGHT, velocity.y * _age)
			multimesh.set_instance_transform(i, Transform3D(spin.scaled_local(Vector3.ONE * _size * scale_out), offset))

	func stop() -> void:
		set_physics_process(false)
		multimesh.visible_instance_count = 0
		hide()


class ImpactBurst extends Node3D:
	const MAX_SPARKS := 16
	const HIT_SPARKS := 6
	const SPARK_DIRS: Array[Vector3] = [
		Vector3(-0.35, 0.55, 1.0), Vector3(0.42, 0.48, 1.0), Vector3(-0.18, 0.82, 0.85),
		Vector3(0.58, 0.15, 0.92), Vector3(-0.62, 0.22, 0.88), Vector3(0.12, -0.25, 1.05),
		Vector3(-0.85, 0.65, 0.72), Vector3(0.88, 0.58, 0.68), Vector3(0.0, 1.15, 0.55),
		Vector3(-0.98, 0.10, 0.45), Vector3(1.02, -0.08, 0.42), Vector3(-0.52, 0.95, 0.48),
		Vector3(0.55, 0.92, 0.50), Vector3(-0.75, -0.28, 0.68), Vector3(0.72, -0.32, 0.70),
		Vector3(0.22, 1.05, 0.25)
	]
	const SPARK_SPEEDS: Array[float] = [
		9.5, 11.2, 8.8, 10.4, 9.0, 12.0, 14.2, 13.6,
		15.8, 11.8, 12.6, 16.5, 15.0, 10.8, 11.4, 17.2
	]
	var sparks := MultiMeshInstance3D.new()
	var core := MeshInstance3D.new()
	var light := OmniLight3D.new()
	var _core_material := StandardMaterial3D.new()
	var _age := 0.0
	var _life := 0.24
	var _core_life := 0.085
	var _light_life := 0.09
	var _peak_energy := 2.6
	var _core_min := 0.22
	var _core_max := 0.78
	var _speed_scale := 1.0
	var _spark_scale := 1.0
	var _gravity := 18.0
	var _local_down := Vector3.DOWN

	func _init(spark_mesh: Mesh, core_mesh: Mesh) -> void:
		sparks.name = "Sparks"
		sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sparks.multimesh = MultiMesh.new()
		sparks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		sparks.multimesh.use_colors = true
		sparks.multimesh.instance_count = MAX_SPARKS
		sparks.multimesh.mesh = spark_mesh
		sparks.multimesh.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
		add_child(sparks)
		if not OS.has_feature("android"):
			_core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_core_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_core_material.albedo_color = Color(1.0, 0.96, 0.80, 0.94)
		core.name = "FlashCore"
		core.mesh = core_mesh
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.material_override = _core_material
		add_child(core)
		light.name = "FlashLight"
		light.shadow_enabled = false
		light.light_color = Color(1.0, 0.80, 0.46)
		light.omni_attenuation = 1.6
		add_child(light)
		stop()

	func burst(point: Vector3, direction: Vector3, kill: bool, intensity: float, density: float) -> void:
		var outward := direction.normalized() if direction.length_squared() > 0.0001 else Vector3.UP
		var ref_up := Vector3.RIGHT if absf(outward.y) > 0.96 else Vector3.UP
		global_transform = Transform3D(Basis.looking_at(-outward, ref_up), point)
		_local_down = global_basis.inverse() * Vector3.DOWN
		var target_count := MAX_SPARKS if kill else HIT_SPARKS
		var count := clampi(ceili(target_count * intensity * density), 1, target_count)
		_life = 0.44 if kill else 0.24
		_core_life = 0.14 if kill else 0.085
		_light_life = 0.18 if kill else 0.09
		_peak_energy = 0.0 if OS.has_feature("android") else (6.2 if kill else 2.6) * intensity
		light.omni_range = 15.0 if kill else 7.5
		_core_min = 0.42 if kill else 0.22
		_core_max = 1.65 if kill else 0.78
		_speed_scale = 1.25 if kill else 0.95
		_spark_scale = 1.32 if kill else 0.88
		_gravity = 21.0 if kill else 18.0
		_core_material.albedo_color = Color(1.0, 0.98, 0.86, 0.96) if kill else Color(1.0, 0.96, 0.78, 0.92)
		sparks.multimesh.visible_instance_count = count
		for i in count:
			var tint := Color(1.0, 0.97, 0.76)
			if i >= 10:
				tint = Color(1.0, 0.48, 0.20)
			elif i >= 4:
				tint = Color(1.0, 0.76, 0.30)
			sparks.multimesh.set_instance_color(i, tint)
		_age = 0.0
		_physics_process(0.0)
		show()
		set_physics_process(true)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= _life:
			stop()
			return
		var fade := 1.0 - smoothstep(_life * 0.45, _life, _age)
		for i in sparks.multimesh.visible_instance_count:
			var base_vel := SPARK_DIRS[i].normalized() * (SPARK_SPEEDS[i] * _speed_scale)
			var offset := base_vel * _age + _local_down * (0.5 * _gravity * _age * _age)
			var vel := base_vel + _local_down * (_gravity * _age)
			var heading := vel.normalized() if vel.length_squared() > 0.0001 else Vector3.BACK
			var ref_up := Vector3.RIGHT if absf(heading.y) > 0.96 else Vector3.UP
			var size := _spark_scale * fade
			var streak := Vector3(size, size, size * clampf(vel.length() * 0.11, 0.65, 2.2))
			sparks.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(-heading, ref_up).scaled_local(streak), offset))
		var core_t := _age / _core_life
		core.visible = core_t < 1.0
		if core.visible:
			core.scale = Vector3.ONE * lerpf(_core_min, _core_max, clampf(core_t, 0.0, 1.0))
			_core_material.albedo_color.a = 0.94 * (1.0 - core_t * core_t)
		var light_t := _age / _light_life
		light.visible = light_t < 1.0 and _peak_energy > 0.0
		light.light_energy = _peak_energy * pow(maxf(0.0, 1.0 - light_t), 2.0) if light.visible else 0.0

	func stop() -> void:
		set_physics_process(false)
		sparks.multimesh.visible_instance_count = 0
		core.visible = false
		light.light_energy = 0.0
		light.visible = false
		hide()


class TargetFlash extends Node3D:
	var shell := MeshInstance3D.new()
	var owner_id := 0
	var _material := StandardMaterial3D.new()
	var _meshes: Array[MeshInstance3D] = []
	var _age := 0.0
	var _duration := 0.06
	var _peak_alpha := 0.88

	func _init(box_mesh: Mesh) -> void:
		if not OS.has_feature("android"):
			_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.albedo_color = Color(1.0, 0.99, 0.95, 0.88)
		shell.name = "FlashShell"
		shell.mesh = box_mesh
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.material_override = _material
		add_child(shell)
		stop()

	func flash_node(target: Node3D, duration: float, kill: bool) -> void:
		stop()
		owner_id = target.get_instance_id()
		_collect_meshes(target)
		if _meshes.is_empty():
			owner_id = 0
			return
		_duration = duration
		_peak_alpha = 0.96 if kill else 0.88
		_material.albedo_color = Color(1.0, 0.99, 0.95, _peak_alpha)
		for mesh in _meshes:
			mesh.material_overlay = _material
		_age = 0.0
		shell.visible = false
		show()
		set_physics_process(true)

	func flash_box(pose: Transform3D, box_size: Vector3, duration: float, kill: bool, target_id := 0) -> void:
		stop()
		owner_id = target_id
		_duration = duration
		_peak_alpha = 0.92 if kill else 0.78
		_material.albedo_color = Color(1.0, 0.99, 0.95, _peak_alpha)
		global_transform = pose
		shell.scale = box_size
		shell.visible = true
		_age = 0.0
		show()
		set_physics_process(true)

	func _collect_meshes(node: Node) -> void:
		if node.has_meta(&"skip_hit_flash"):
			return
		if node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			if mesh.visible:
				_meshes.append(mesh)
		for child in node.get_children():
			_collect_meshes(child)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= _duration:
			stop()
			return
		var progress := _age / _duration
		_material.albedo_color.a = _peak_alpha * (1.0 - smoothstep(0.62, 1.0, progress))

	func stop() -> void:
		set_physics_process(false)
		for mesh in _meshes:
			if is_instance_valid(mesh) and mesh.material_overlay == _material:
				mesh.material_overlay = null
		_meshes.clear()
		owner_id = 0
		shell.visible = false
		hide()

	func _exit_tree() -> void:
		stop()


class WreckPiece:
	var mesh: ArrayMesh
	var shape: ConvexPolygonShape3D
	var pose: Transform3D

	func _init(art: ArrayMesh, hull: ConvexPolygonShape3D, offset: Vector3, yaw: float) -> void:
		mesh = art
		shape = hull
		pose = Transform3D(Basis(Vector3.UP, yaw), offset)


class RoadProp extends RigidBody3D:
	var broken := false
	var break_threshold: float
	var pieces: Array[WreckPiece]
	var collider: CollisionShape3D
	var intact_mass: float
	var intact_shape: Shape3D
	var intact_shape_pose: Transform3D
	var wreck_mesh: MeshInstance3D
	var _debris: Array[RigidBody3D] = []
	var render_batch: PropBatch
	var render_slot: int
	var render_from_world: Transform3D
	var render_mesh_bounds: AABB
	var _rendered_transform := Transform3D.IDENTITY

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		sync_visual(state.transform)

	func sync_visual(world_pose: Transform3D, force := false) -> void:
		if broken or (not force and world_pose.is_equal_approx(_rendered_transform)):
			return
		_rendered_transform = world_pose
		var pose := render_from_world * world_pose
		render_batch.multimesh.set_instance_transform(render_slot, pose)
		var bounds := pose * render_mesh_bounds
		if not render_batch.multimesh.custom_aabb.encloses(bounds):
			render_batch.multimesh.custom_aabb = render_batch.multimesh.custom_aabb.merge(bounds)
		var radius := Vector2(pose.origin.x, pose.origin.z).length() + 1.5
		render_batch.visibility_range_end = maxf(render_batch.visibility_range_end, PROP_DRAW_DISTANCE + radius)

	func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
		var kind: String = get_meta("kind")
		var parent := get_parent()
		var will_break := not broken and strength >= break_threshold
		if parent != null and parent.has_method(&"spawn_impact_feedback"):
			if not broken:
				var center := global_transform * render_mesh_bounds.get_center()
				var box_size := render_mesh_bounds.size + Vector3.ONE * 0.08
				parent.spawn_impact_feedback(point, -direction, will_break, self, box_size, Transform3D(global_basis, center))
			else:
				parent.spawn_impact_feedback(point, -direction, false, wreck_mesh)
		if will_break:
			broken = true
			_scatter.call_deferred()
			return StringName(kind + "_break")
		return StringName(kind + "_hit")

	func _scatter() -> void:
		if not broken or wreck_mesh != null:
			return
		render_batch.withdraw(self)
		var first := pieces[0]
		wreck_mesh = MeshInstance3D.new()
		wreck_mesh.name = "Wreckage"
		wreck_mesh.mesh = first.mesh
		wreck_mesh.transform = first.pose
		add_child(wreck_mesh)
		collider.shape = first.shape
		collider.transform = first.pose
		mass = intact_mass / pieces.size()
		sleeping = false
		for index in range(1, pieces.size()):
			var piece := pieces[index]
			var fragment := RigidBody3D.new()
			fragment.set_meta(&"impact_sound_source_id", get_instance_id())
			fragment.set_meta(&"impact_sound_cue", StringName(get_meta("kind") + "_hit"))
			fragment.mass = mass
			fragment.continuous_cd = true
			fragment.physics_material_override = physics_material_override
			fragment.transform = transform * piece.pose
			fragment.linear_velocity = linear_velocity + global_basis * Vector3(piece.pose.origin.x * 2.7, 0.9, piece.pose.origin.z * 2.7)
			fragment.angular_velocity = angular_velocity + Vector3(piece.pose.origin.z, 0.5, -piece.pose.origin.x) * 3.0
			var art := MeshInstance3D.new()
			art.mesh = piece.mesh
			fragment.add_child(art)
			var hull := CollisionShape3D.new()
			hull.shape = piece.shape
			fragment.add_child(hull)
			get_parent().add_child(fragment)
			_debris.append(fragment)

	func restore() -> void:
		broken = false
		if wreck_mesh == null:
			return
		for fragment in _debris:
			fragment.queue_free()
		_debris.clear()
		wreck_mesh.queue_free()
		wreck_mesh = null
		mass = intact_mass
		collider.set_deferred("shape", intact_shape)
		collider.set_deferred("transform", intact_shape_pose)
		render_batch.restore(self)


static var _prop_meshes: Dictionary[String, ArrayMesh] = {}

var repair_bay_open := false
var for_flight := false
var for_vehicle_flight := false
var _orchard_lots: Array[Dictionary] = []
var _terrain := Terrain.new(_elevation, [ORCHARD_RELIEF_AREA, Gully.CUT_AREA, Ridge.RELIEF_AREA])
var _route_districts: Array[Dictionary] = []
var _streets: Array[Dictionary] = []
var _junction_cells: Dictionary[Vector2i, Array] = {}
var _prop_batch_starts: Dictionary[MultiMeshInstance3D, AABB] = {}
var _crash_chip_meshes: Dictionary[Color, ArrayMesh] = {}
var _crash_bursts: Array[CrashChips] = []
var _next_crash_burst := 0
var _spark_mesh: BoxMesh
var _core_mesh: SphereMesh
var _flash_box_mesh: BoxMesh
var _impact_bursts: Array[ImpactBurst] = []
var _next_impact_burst := 0
var _target_flashes: Array[TargetFlash] = []
var _next_target_flash := 0
var crash_particle_density := 1.0
var crash_effect_intensity := 1.0:
	set(value):
		if crash_effect_intensity == value:
			return
		crash_effect_intensity = value
		if is_zero_approx(value):
			_clear_crash_debris()
		crash_effect_intensity_changed.emit()


func _ready() -> void:
	road_width = 14.0
	for lot in Layout.lots():
		var center: Vector2 = lot.point
		var size: Vector3 = lot.size
		var rotation := Vector2.from_angle(lot.yaw).abs()
		var footprint := Vector2(size.x * rotation.x + size.z * rotation.y, size.z * rotation.x + size.x * rotation.y)
		var pad := Rect2(center - footprint * 0.5, footprint).grow(Terrain.STEP)
		if pad.grow(9.0).intersects(ORCHARD_RELIEF_AREA):
			_orchard_lots.append({"pad": pad, "height": _orchard_height(center)})
	_build_island()
	_build_streets()
	_build_airfield()
	_build_forecourts()
	_build_crossings()
	if repair_bay_open:
		_build_repair_bay()
	if OS.has_feature("android"):
		for surface in get_children():
			if surface is MeshInstance3D:
				surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not for_flight or for_vehicle_flight:
		_build_road_objects()
	Scenery.new().build(self)
	Gully.build_landmarks(self)
	Ridge.build_landmarks(self)


func get_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Layout.SPAWN)


func get_airfield_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Layout.AIRFIELD_SPAWN)


func destination_lines() -> Array:
	var lines := Layout.STREETS + Layout.AIRFIELD_MAP_LINES
	for route: Dictionary in Gully.ROUTES + Ridge.ROUTES:
		lines.append(route.points)
	return lines


func destination_shore() -> Array:
	return Layout.SHORE


func destination_bounds() -> Rect2:
	return Layout.BOUNDS


func flight_start_position() -> Vector3:
	return Vector3(-32.0, 54.0, 194.0)


func flight_bounds() -> Rect2:
	return Layout.BOUNDS.grow(64.0)


func flight_wrap_bounds() -> bool:
	return true


func flight_show_landmarks() -> bool:
	return true


func flight_landmark_altitude() -> float:
	return 18.0


func flight_airspeed(is_bird: bool) -> float:
	return FLIGHT_BIRD_AIRSPEED if is_bird else FLIGHT_VEHICLE_AIRSPEED


func district_at(point: Vector2) -> String:
	for route in _route_districts:
		var bounds: Rect2 = route.bounds
		if not bounds.has_point(point):
			continue
		var points: PackedVector2Array = route.points
		for index in range(1, points.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(point, points[index - 1], points[index])
			if point.distance_to(nearest) <= route.radius and _clear_of_junction(point, -1, 0.0):
				return route.district
	return Layout.district(point)


func _orchard_height(point: Vector2) -> float:
	var rise := smoothstep(-ORCHARD_EAST, 178.0, -point.x) * (1.0 - smoothstep(197.0, -ORCHARD_WEST, -point.x))
	var driveway := (1.0 - smoothstep(-236.0, -211.0, point.x)) * smoothstep(11.0, 21.0, point.y) * (1.0 - smoothstep(46.0, 66.0, point.y))
	return 15.0 * rise * (1.0 - smoothstep(32.0, ORCHARD_HALF_DEPTH, absf(point.y))) * (1.0 - driveway)


func _elevation(point: Vector2) -> float:
	var orchard := _orchard_height(point)
	if orchard > 0.0:
		for lot in _orchard_lots:
			var pad: Rect2 = lot.pad
			var distance := point.distance_to(point.clamp(pad.position, pad.end))
			if distance < 9.0:
				var weight := (1.0 - smoothstep(0.0, 9.0, distance)) * smoothstep(8.0, 12.0, absf(point.y))
				orchard = lerpf(orchard, lot.height, weight)
	return orchard + Gully.height_offset(point) + Ridge.height_offset(point)


func ground_height(point: Vector2) -> float:
	return _terrain.height_at(point)


func _ground_material(key: String, tint: Color, flight_layer: int) -> StandardMaterial3D:
	var material := _material(key, tint)
	if for_flight:
		material.use_z_clip_scale = true
		material.z_clip_scale = 1.0 - flight_layer * FLIGHT_DEPTH_STEP
	return material


func _build_island() -> void:
	var shore := PackedVector2Array(Layout.SHORE)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var ground_body := StaticBody3D.new()
	ground_body.add_to_group(&"driving_terrain")
	if for_vehicle_flight:
		ground_body.collision_layer |= Layout.FLIGHT_SURFACE_MASK
		_terrain.project(shore, ISLAND_SURFACE_Y, vertices, normals)
	else:
		_terrain.add_flat_ground(shore, Gully.CUT_AREA, ground_body, ISLAND_SURFACE_Y)
		_terrain.project(shore, ISLAND_SURFACE_Y, vertices, normals, ground_body)
		_terrain.add_driving_surface(shore, ground_body, ISLAND_SURFACE_Y)
	var flight_ground_faces := vertices if for_vehicle_flight else PackedVector3Array()
	var ground := _mesh("PortAlderGround", vertices, normals, _ground_material("alder_sand", SAND, -6))
	ground.add_child(ground_body)
	var grass_polygons := Geometry2D.offset_polygon(shore, -18.0, Geometry2D.JOIN_ROUND)
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	for polygon: PackedVector2Array in grass_polygons:
		_flat_polygon(polygon, -0.032, vertices, normals)
	_mesh("PortAlderMeadow", vertices, normals, _ground_material("alder_grass", GRASS, -5))
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	for index in range(shore.size()):
		var start := shore[index]
		var finish := shore[(index + 1) % shore.size()]
		var steps := ceili(start.distance_to(finish) / Terrain.STEP)
		for step in steps:
			var near := start.lerp(finish, float(step) / steps)
			var far := start.lerp(finish, float(step + 1) / steps)
			var a := Vector3(near.x, ground_height(near) + ISLAND_SURFACE_Y, near.y)
			var b := Vector3(far.x, ground_height(far) + ISLAND_SURFACE_Y, far.y)
			_quad(vertices, normals, a, b, Vector3(b.x, Terrain.FLOOR_Y, b.z), Vector3(a.x, Terrain.FLOOR_Y, a.z))
	_mesh("PortAlderShore", vertices, normals, _material("alder_cliff", Color("b29e77")))
	if for_vehicle_flight:
		flight_ground_faces.append_array(vertices)
		var surface := ConcavePolygonShape3D.new()
		surface.set_faces(flight_ground_faces)
		surface.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.shape = surface
		ground_body.add_child(collider)
	var water := ShaderMaterial.new()
	water.shader = Water
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	for edge: float in [-1900.0, 1900.0]:
		var span := PackedVector2Array([Vector2(-2100, 0), Vector2(2100, 0), Vector2(2100, edge), Vector2(-2100, edge)])
		for ocean in Geometry2D.clip_polygons(span, shore):
			for vertex in Geometry2D.triangulate_polygon(ocean):
				var point := ocean[vertex]
				vertices.append(Vector3(point.x, -2.9, point.y))
				normals.append(Vector3.UP)
	var ocean := _mesh("AlderSound", vertices, normals, water, for_flight)
	if for_flight:
		var water_body := ocean.get_child(0) as StaticBody3D
		water_body.add_to_group(&"flight_water")
		if for_vehicle_flight:
			water_body.collision_layer |= Layout.FLIGHT_SURFACE_MASK


func _flat_polygon(polygon: PackedVector2Array, height: float, vertices: PackedVector3Array, normals: PackedVector3Array) -> void:
	_terrain.project(polygon, height, vertices, normals)


func _build_streets() -> void:
	var pavement := PackedVector3Array()
	var pavement_normals := PackedVector3Array()
	var shoulders := PackedVector3Array()
	var shoulder_normals := PackedVector3Array()
	for street_index in range(Layout.STREETS.size()):
		var points := PackedVector2Array(Layout.STREETS[street_index])
		var width: float = Layout.street_width(street_index)
		for index in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var segment := {"a": a, "b": b, "width": width, "street": street_index}
			_streets.append(segment)
			var bounds := Rect2(a, Vector2.ZERO).expand(b).grow(width * 0.5 + EDGE_PAINT_CLEARANCE)
			var first := Vector2i((bounds.position / JUNCTION_CELL_SIZE).floor())
			var last := Vector2i((bounds.end / JUNCTION_CELL_SIZE).floor())
			for z in range(first.y, last.y + 1):
				for x in range(first.x, last.x + 1):
					var cell := Vector2i(x, z)
					if not _junction_cells.has(cell):
						_junction_cells[cell] = []
					_junction_cells[cell].append(segment)
		_stroke(points, width + 2.6, -0.015, shoulders, shoulder_normals)
		_stroke(points, width, 0.006, pavement, pavement_normals)
	for district: String in ["Cannery Wash", "Cape Lookout"]:
		var routes: Array = Gully.ROUTES if district == "Cannery Wash" else Ridge.ROUTES
		for index in routes.size():
			var route: Dictionary = routes[index]
			var points := PackedVector2Array(route.points)
			var bounds := Rect2(points[0], Vector2.ZERO)
			for point in points:
				bounds = bounds.expand(point)
			var radius: float = route.width * 0.5
			_route_districts.append({"points": points, "radius": radius, "bounds": bounds.grow(radius), "district": district})
			_stroke(points, route.width + 2.2, -0.018, shoulders, shoulder_normals)
			var surface := PackedVector3Array()
			var surface_normals := PackedVector3Array()
			_stroke(points, route.width, -0.010 + index * 0.003, surface, surface_normals)
			var route_name := district.replace(" ", "") + "Surface" + str(index + 1)
			_mesh(route_name, surface, surface_normals, _ground_material("alder_route_" + route.color.to_html(), route.color, -1))
	_mesh("PortAlderRoadShoulders", shoulders, shoulder_normals, _ground_material("alder_road_dust", Color("c8b48c"), -4))
	var asphalt := ShaderMaterial.new()
	asphalt.shader = Asphalt
	asphalt.set_shader_parameter("asphalt", Color("424d4d"))
	_mesh("PortAlderStreets", pavement, pavement_normals, asphalt)
	var centre_vertices := PackedVector3Array()
	var centre_normals := PackedVector3Array()
	var edge_vertices := PackedVector3Array()
	var edge_normals := PackedVector3Array()
	for segment: Dictionary in _streets:
		var a: Vector2 = segment.a
		var b: Vector2 = segment.b
		var length := a.distance_to(b)
		var forward := (b - a).normalized()
		var side := Vector2(-forward.y, forward.x)
		var distance := 8.0
		while distance < length - 8.0:
			var centre := a + forward * distance
			if _clear_of_junction(centre, segment.street, 4.0):
				_line_mark(centre, forward, 3.2, 0.15, centre_vertices, centre_normals)
			for direction: float in [-1.0, 1.0]:
				var edge := centre + side * direction * (float(segment.width) * 0.5 - 0.42)
				if _clear_of_junction(edge, segment.street, EDGE_PAINT_CLEARANCE):
					_line_mark(edge, forward, 7.6, 0.11, edge_vertices, edge_normals)
			distance += 10.0
	_mesh("PortAlderCentreDashes", centre_vertices, centre_normals, _ground_material("alder_gold_paint", GOLD, 1))
	_mesh("PortAlderEdgePaint", edge_vertices, edge_normals, _ground_material("alder_cream_paint", PAINT, 1))


func _stroke(points: PackedVector2Array, width: float, height: float, vertices: PackedVector3Array, normals: PackedVector3Array) -> void:
	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var direction := (b - a).normalized()
		var side := Vector2(-direction.y, direction.x) * width * 0.5
		_flat_polygon(PackedVector2Array([a - side, b - side, b + side, a + side]), height, vertices, normals)
	for point: Vector2 in points:
		var disk := PackedVector2Array()
		for index in range(16):
			var angle := TAU * float(index) / 16.0
			disk.append(point + Vector2(cos(angle), sin(angle)) * width * 0.5)
		_flat_polygon(disk, height, vertices, normals)


func _clear_of_junction(point: Vector2, street: int, clearance: float) -> bool:
	assert(clearance <= EDGE_PAINT_CLEARANCE)
	for crossing: Rect2 in CROSSINGS:
		if crossing.grow(4.0).has_point(point):
			return false
	var cell := Vector2i((point / JUNCTION_CELL_SIZE).floor())
	for segment: Dictionary in _junction_cells.get(cell, []):
		if segment.street == street:
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(point, segment.a, segment.b)
		if point.distance_to(nearest) < float(segment.width) * 0.5 + clearance:
			return false
	return true


func _line_mark(centre: Vector2, forward: Vector2, length: float, width: float, vertices: PackedVector3Array, normals: PackedVector3Array, height: float = 0.024) -> void:
	var side := Vector2(-forward.y, forward.x) * width * 0.5
	var start := centre - forward * length * 0.5
	var finish := centre + forward * length * 0.5
	_flat_polygon(PackedVector2Array([start - side, finish - side, finish + side, start + side]), height, vertices, normals)


func _build_airfield() -> void:
	var runway: Rect2 = Layout.RUNWAY
	var apron: Rect2 = Layout.AIRFIELD_APRON
	var center := runway.get_center()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	_line_mark(apron.get_center(), Vector2.RIGHT, apron.size.x, apron.size.y, vertices, normals, 0.002)
	_mesh("AirfieldApron", vertices, normals, _ground_material("alder_apron", Color("667172"), -2))
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	_stroke(PackedVector2Array(Layout.AIRFIELD_ACCESS), 18.0, 0.004, vertices, normals)
	_mesh("AirfieldTaxiway", vertices, normals, _ground_material("alder_taxiway", Color("525e61"), -1))
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	_line_mark(center, Vector2.RIGHT, runway.size.x, runway.size.y, vertices, normals, 0.009)
	var asphalt := ShaderMaterial.new()
	asphalt.shader = Asphalt
	asphalt.set_shader_parameter("asphalt", Color("49565a"))
	_mesh("AlderRunway", vertices, normals, asphalt)

	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	for x in range(int(runway.position.x) + 65, int(runway.end.x) - 58, 24):
		_line_mark(Vector2(x, center.y), Vector2.RIGHT, 12.0, 0.48, vertices, normals)
	_line_mark(Vector2(center.x, runway.position.y + 1.4), Vector2.RIGHT, runway.size.x - 8.0, 0.32, vertices, normals)
	for limits: Vector2 in [Vector2(runway.position.x + 4.0, -9.0), Vector2(9.0, runway.end.x - 4.0)]:
		_line_mark(Vector2((limits.x + limits.y) * 0.5, runway.end.y - 1.4), Vector2.RIGHT, limits.y - limits.x, 0.32, vertices, normals)
	for direction: float in [1.0, -1.0]:
		var edge := runway.position.x if direction > 0.0 else runway.end.x
		for side: float in [-1.0, 1.0]:
			for offset in range(4, 14, 3):
				var stripe := Vector2(edge + direction * 10.0, center.y + side * offset)
				_line_mark(stripe, Vector2.RIGHT, 12.0, 1.45, vertices, normals)
		var designation := Label3D.new()
		designation.name = "Runway09" if direction > 0.0 else "Runway27"
		designation.text = "09" if direction > 0.0 else "27"
		designation.font = PROP_FONT
		designation.font_size = 128
		designation.pixel_size = 0.080
		designation.modulate = PAINT
		designation.outline_size = 0
		designation.shaded = true
		designation.transform = Transform3D(
			Basis(Vector3.UP, -direction * PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5),
			Vector3(edge + direction * 26.0, 0.034, center.y)
		)
		add_child(designation)
	_mesh("AirfieldRunwayPaint", vertices, normals, _ground_material("alder_cream_paint", PAINT, 1))

	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	_line_mark(Vector2(0, -300.0), Vector2.DOWN, 52.0, 0.30, vertices, normals)
	_stroke(PackedVector2Array([Vector2(0, -305), Vector2(10, -295), Vector2(64, -295)]), 0.27, 0.025, vertices, normals)
	for z: float in [-291.4, -298.6]:
		_line_mark(Vector2(65, z), Vector2.RIGHT, 9.0, 0.25, vertices, normals)
	_line_mark(Vector2(69.5, -295), Vector2.DOWN, 7.45, 0.25, vertices, normals)
	for z: float in [-317.0, -316.35]:
		_line_mark(Vector2(0, z), Vector2.RIGHT, 16.0, 0.28, vertices, normals)
	_mesh("AirfieldTaxiPaint", vertices, normals, _ground_material("alder_gold_paint", GOLD, 1))


func _build_crossings() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for crossing: Rect2 in CROSSINGS:
		var along_x := crossing.size.x > crossing.size.y
		var span := crossing.size.x if along_x else crossing.size.y
		var stripe_length := crossing.size.y if along_x else crossing.size.x
		var forward := Vector2.DOWN if along_x else Vector2.RIGHT
		var across := Vector2.RIGHT if along_x else Vector2.DOWN
		var count := floori(span / 1.45)
		for index in range(count):
			var centre := crossing.get_center() + across * ((index - (count - 1) * 0.5) * 1.45)
			_line_mark(centre, forward, stripe_length, 0.74, vertices, normals)
	_mesh("PortAlderZebraCrossings", vertices, normals, _ground_material("alder_cream_paint", PAINT, 1))


func _build_forecourts() -> void:
	var treatments := {
		"market": {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "tint": Color("ddc6a2")},
		"cannery": {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "tint": Color("64747a")},
		"farm": {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "tint": Color("bf9b65")}
	}
	var loading_vertices := PackedVector3Array()
	var loading_normals := PackedVector3Array()
	var paving_vertices := PackedVector3Array()
	var paving_normals := PackedVector3Array()
	for lot: Dictionary in Layout.lots():
		var kind: String = lot.kind
		if kind == "home":
			continue
		var size_value: Vector3 = lot.size
		var forward := Vector2(sin(float(lot.yaw)), cos(float(lot.yaw)))
		var right := Vector2(forward.y, -forward.x)
		var facade: Vector2 = lot.point + forward * size_value.z * 0.5
		var treatment := "market"
		var depth := 4.5
		if kind == "cannery" or kind == "water_tower":
			treatment = "cannery"
			depth = 12.0
		elif kind == "barn" or kind == "grain_silo":
			treatment = "farm"
			depth = 8.0
		var nearest_depth := INF
		for segment: Dictionary in _streets:
			var a: Vector2 = segment.a
			var b: Vector2 = segment.b
			var tangent := (b - a).normalized()
			var normal := Vector2(-tangent.y, tangent.x)
			var separation := (facade - a).dot(normal)
			var approach := forward.dot(normal)
			if separation * approach >= 0.0 or absf(approach) < 0.4:
				continue
			var distance := (absf(separation) - float(segment.width) * 0.5 - 1.0) / absf(approach)
			var projected := (facade + forward * distance - a).dot(tangent)
			if distance > 0.0 and distance < 32.0 and projected > -2.0 and projected < a.distance_to(b) + 2.0:
				nearest_depth = minf(nearest_depth, distance)
		if is_finite(nearest_depth):
			depth = maxf(2.0, nearest_depth)
		var half_width := size_value.x * 0.5 + (3.0 if treatment == "cannery" else 1.2)
		var back := -0.4
		if kind == "water_tower" or kind == "grain_silo":
			back = -size_value.z - 2.0
		var pad := PackedVector2Array([
			facade - right * half_width + forward * back,
			facade + right * half_width + forward * back,
			facade + right * half_width + forward * depth,
			facade - right * half_width + forward * depth
		])
		var batch: Dictionary = treatments[treatment]
		_flat_polygon(pad, -0.006, batch.vertices, batch.normals)
		if kind == "cannery" and depth > 5.0:
			var bays := maxi(2, roundi(size_value.x / 8.0))
			var bay_width := size_value.x / bays
			var bay_depth := minf(7.0, depth - 0.7)
			for index in range(bays):
				var offset := -size_value.x * 0.5 + (index + 0.5) * bay_width
				var centre := facade + right * offset + forward * (bay_depth * 0.5 + 0.4)
				for side: float in [-1.0, 1.0]:
					_line_mark(centre + right * side * bay_width * 0.36, forward, bay_depth, 0.10, loading_vertices, loading_normals, -0.002)
				_line_mark(centre + forward * bay_depth * 0.5, right, bay_width * 0.72, 0.10, loading_vertices, loading_normals, -0.002)
		if treatment == "market":
			var distance := 2.0
			while distance < depth:
				_line_mark(facade + forward * distance, right, half_width * 2.0, 0.045, paving_vertices, paving_normals, -0.002)
				distance += 2.5
			var offset := -half_width + 2.5
			while offset < half_width:
				_line_mark(facade + right * offset + forward * (depth + back) * 0.5, forward, depth - back, 0.045, paving_vertices, paving_normals, -0.002)
				offset += 2.5
	for key: String in treatments:
		var batch: Dictionary = treatments[key]
		_mesh("PortAlderForecourt_" + key, batch.vertices, batch.normals, _ground_material("alder_forecourt_" + key, batch.tint, -3))
	_mesh("PortAlderLoadingBays", loading_vertices, loading_normals, _ground_material("alder_loading_paint", Color("b9c5b7"), -2))
	_mesh("PortAlderPavingJoints", paving_vertices, paving_normals, _ground_material("alder_paving_joints", Color("b9a688"), -2))


func _build_repair_bay() -> void:
	var bay := Layout.REPAIR_BAY
	var apron := Rect2(bay.position - Vector2(1.0, 2.5), bay.size + Vector2(2.0, 8.0))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	_flat_polygon(PackedVector2Array([
		apron.position, Vector2(apron.end.x, apron.position.y),
		apron.end, Vector2(apron.position.x, apron.end.y)
	]), 0.006, vertices, normals)
	_mesh("RepairBayPavement", vertices, normals, _ground_material("alder_repair_pavement", Color("546b69"), -1))
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	for x: float in [bay.position.x, bay.end.x]:
		_line_mark(Vector2(x, bay.get_center().y), Vector2.DOWN, bay.size.y, 0.19, vertices, normals)
	for z: float in [bay.position.y, bay.end.y]:
		_line_mark(Vector2(bay.get_center().x, z), Vector2.RIGHT, bay.size.x, 0.19, vertices, normals)
	_mesh("RepairBayMarkings", vertices, normals, _ground_material("alder_gold_paint", GOLD, 1))


func _build_road_objects(objects: Array[Dictionary] = Layout.props()) -> void:
	var chunks: Dictionary = {}
	var resources: Dictionary = {}
	var wreckage := _build_wreckage()
	var material := PhysicsMaterial.new()
	material.friction = 0.65
	material.bounce = 0.08
	for kind: String in ["cone", "crate", "drum", "sign", "tire"]:
		if not _prop_meshes.has(kind):
			var geometry := ImporterMesh.from_mesh(_cargo_mesh(kind))
			geometry.generate_lods(25.0, 25.0, [])
			_prop_meshes[kind] = geometry.get_mesh()
		var shape: Shape3D
		var center := Vector3.ZERO
		var orientation := Basis.IDENTITY
		var mass_value := 18.0
		var elevation := 0.53
		match kind:
			"cone":
				var cylinder := CylinderShape3D.new()
				cylinder.radius = 0.38
				cylinder.height = 1.0
				shape = cylinder
				center.y = 0.5
				mass_value = 4.5
				elevation = -0.04
			"crate":
				var box := BoxShape3D.new()
				box.size = Vector3(1.2, 1.14, 1.2)
				shape = box
			"drum":
				var cylinder := CylinderShape3D.new()
				cylinder.radius = 0.44
				cylinder.height = 1.14
				shape = cylinder
				mass_value = 28.0
			"sign":
				var frame := ConvexPolygonShape3D.new()
				var vertices := PackedVector3Array()
				for side: float in [-1.0, 1.0]:
					for end: float in [-1.0, 1.0]:
						vertices.append(Vector3(side * 0.49, -0.58, end * 0.37))
						vertices.append(Vector3(side * 0.49, 0.62, end * 0.07))
				frame.points = vertices
				shape = frame
				mass_value = 5.0
				elevation = 0.54
			"tire":
				var cylinder := CylinderShape3D.new()
				cylinder.radius = 0.53
				cylinder.height = 0.30
				shape = cylinder
				orientation = Basis(Vector3.RIGHT, PI * 0.5)
				mass_value = 8.5
				elevation = 0.49
		resources[kind] = {"shape": shape, "center": center, "orientation": orientation, "mass": mass_value, "elevation": elevation}
	for object: Dictionary in objects:
		var kind: String = object.kind
		var resource: Dictionary = resources[kind]
		var body := RoadProp.new()
		body.name = "%s%d" % [{"cone": "TrafficCone", "crate": "CargoCrate", "drum": "RoadDrum", "sign": "MarketSign", "tire": "SpareTire"}[kind], road_props.size() + 1]
		body.set_meta("kind", kind)
		body.mass = resource.mass
		body.intact_mass = body.mass
		body.break_threshold = BREAK_THRESHOLDS[kind]
		body.pieces = wreckage[kind]
		body.sleeping = true
		body.continuous_cd = true
		body.linear_damp = 0.2
		body.angular_damp = 0.7
		body.physics_material_override = material
		var point: Vector2 = object.point
		var grade_x := ground_height(point + Vector2.RIGHT * 0.5) - ground_height(point - Vector2.RIGHT * 0.5)
		var grade_z := ground_height(point + Vector2.DOWN * 0.5) - ground_height(point - Vector2.DOWN * 0.5)
		var normal := Vector3(-grade_x, 1.0, -grade_z).normalized()
		var orientation := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, object.yaw)
		body.transform = Transform3D(orientation, Vector3(point.x, ground_height(point) + resource.elevation / normal.y, point.y))
		var collider := CollisionShape3D.new()
		collider.shape = resource.shape
		collider.transform = Transform3D(resource.orientation, resource.center)
		body.collider = collider
		body.intact_shape = collider.shape
		body.intact_shape_pose = collider.transform
		body.add_child(collider)
		add_child(body)
		var index := road_props.size()
		road_props.append(body)
		_prop_starts.append(body.transform)
		var cell := Vector2i((object.point / PROP_CHUNK_SIZE).floor())
		var key := "%s_%d_%d" % [kind, cell.x, cell.y]
		if not chunks.has(key):
			chunks[key] = {"kind": kind, "cell": cell, "indices": []}
		chunks[key].indices.append(index)
	for key: String in chunks:
		var chunk: Dictionary = chunks[key]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = _prop_meshes[chunk.kind]
		instances.instance_count = chunk.indices.size()
		var batch := PropBatch.new()
		batch.name = "RoadProps_" + key
		batch.position = Vector3((chunk.cell.x + 0.5) * PROP_CHUNK_SIZE, 0, (chunk.cell.y + 0.5) * PROP_CHUNK_SIZE)
		batch.multimesh = instances
		batch.lod_bias = PROP_LOD_BIAS
		batch.visibility_range_end = PROP_DRAW_DISTANCE
		add_child(batch)
		var bounds := AABB()
		for slot in range(chunk.indices.size()):
			var body: RoadProp = road_props[chunk.indices[slot]]
			batch.intact.append(body)
			body.render_batch = batch
			body.render_slot = slot
			body.render_from_world = batch.global_transform.affine_inverse()
			body.render_mesh_bounds = instances.mesh.get_aabb()
			var pose := body.render_from_world * body.global_transform
			var body_bounds := pose * body.render_mesh_bounds
			bounds = body_bounds if slot == 0 else bounds.merge(body_bounds)
			body.sync_visual(body.global_transform)
		instances.custom_aabb = bounds
		_prop_batch_starts[batch] = bounds
	reset_road_props()


func reset_road_props() -> void:
	super.reset_road_props()
	_clear_crash_debris()
	for index in range(road_props.size()):
		var body: RoadProp = road_props[index]
		if body.broken:
			body.restore()
		body.sync_visual(global_transform * _prop_starts[index])
	for batch: MultiMeshInstance3D in _prop_batch_starts:
		var bounds := _prop_batch_starts[batch]
		batch.multimesh.custom_aabb = bounds
		var radius := Vector2(maxf(absf(bounds.position.x), absf(bounds.end.x)), maxf(absf(bounds.position.z), absf(bounds.end.z))).length()
		batch.visibility_range_end = PROP_DRAW_DISTANCE + radius
	road_objects_reset.emit()


func spawn_crash_debris(point: Vector3, direction: Vector3, tint: Color, size: float) -> void:
	if is_zero_approx(crash_effect_intensity):
		return
	if not _crash_chip_meshes.has(tint):
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		builder.set_material(_material("alder_prop_colors", Color.WHITE))
		_prop_part(builder, "box", Vector3(1.0, 0.44, 0.65), Vector3.ZERO, tint)
		builder.index()
		_crash_chip_meshes[tint] = builder.commit()
	if _next_crash_burst == _crash_bursts.size():
		var chips := CrashChips.new()
		chips.name = "CrashChips%d" % _next_crash_burst
		add_child(chips)
		chips.add_to_group(&"crash_debris")
		_crash_bursts.append(chips)
	var burst := _crash_bursts[_next_crash_burst]
	_next_crash_burst = (_next_crash_burst + 1) % CRASH_BURST_LIMIT
	var count := ceili(CrashChips.VELOCITIES.size() * crash_effect_intensity * crash_particle_density)
	burst.scatter(_crash_chip_meshes[tint], point, direction, size, count)


func spawn_impact_feedback(point: Vector3, direction: Vector3, kill := false, flash_target: Node3D = null, flash_size := Vector3.ZERO, flash_pose := Transform3D.IDENTITY) -> void:
	if is_zero_approx(crash_effect_intensity):
		return
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.08, 0.08, 0.56)
		if OS.has_feature("android"):
			_spark_mesh.material = _material("alder_prop_colors", Color.WHITE)
		else:
			var spark_material := StandardMaterial3D.new()
			spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			spark_material.vertex_color_use_as_albedo = true
			_spark_mesh.material = spark_material
		_core_mesh = SphereMesh.new()
		_core_mesh.radius = 0.5
		_core_mesh.height = 1.0
		_core_mesh.radial_segments = 10
		_core_mesh.rings = 5
		_flash_box_mesh = BoxMesh.new()
		_flash_box_mesh.size = Vector3.ONE
	if _next_impact_burst == _impact_bursts.size():
		var impact_burst := ImpactBurst.new(_spark_mesh, _core_mesh)
		impact_burst.name = "ImpactBurst%d" % _next_impact_burst
		add_child(impact_burst)
		impact_burst.add_to_group(&"impact_feedback")
		_impact_bursts.append(impact_burst)
	var burst := _impact_bursts[_next_impact_burst]
	_next_impact_burst = (_next_impact_burst + 1) % IMPACT_BURST_LIMIT
	burst.burst(point, direction, kill, crash_effect_intensity, crash_particle_density)
	if flash_target == null and flash_size == Vector3.ZERO:
		return
	flash_target_visual(flash_target, kill, flash_size, flash_pose)


func flash_target_visual(flash_target: Node3D, kill := false, flash_size := Vector3.ZERO, flash_pose := Transform3D.IDENTITY) -> void:
	if is_zero_approx(crash_effect_intensity):
		return
	if _flash_box_mesh == null:
		_flash_box_mesh = BoxMesh.new()
		_flash_box_mesh.size = Vector3.ONE
	var owner_id := flash_target.get_instance_id() if flash_target != null else 0
	var flash: TargetFlash
	if owner_id != 0:
		for candidate in _target_flashes:
			if candidate.owner_id == owner_id:
				flash = candidate
				break
	if flash == null:
		if _next_target_flash == _target_flashes.size():
			var created := TargetFlash.new(_flash_box_mesh)
			created.name = "TargetFlash%d" % _next_target_flash
			add_child(created)
			created.add_to_group(&"impact_feedback")
			_target_flashes.append(created)
		flash = _target_flashes[_next_target_flash]
		_next_target_flash = (_next_target_flash + 1) % FLASH_LIMIT
	var duration := 0.095 if kill else 0.06
	if flash_size != Vector3.ZERO:
		flash.flash_box(flash_pose, flash_size, duration, kill, owner_id)
	elif flash_target != null:
		flash.flash_node(flash_target, duration, kill)


func _clear_crash_debris() -> void:
	for burst in _crash_bursts:
		burst.stop()
	_next_crash_burst = 0
	for impact_burst in _impact_bursts:
		impact_burst.stop()
	_next_impact_burst = 0
	for flash in _target_flashes:
		flash.stop()
	_next_target_flash = 0


func _build_wreckage() -> Dictionary:
	var layouts := {
		"cone": [["flat_cone", Vector3.ZERO, 0.0]],
		"sign": [
			["sign_panel", Vector3(-0.14, -0.45, -0.53), -0.22],
			["sign_panel", Vector3(0.17, -0.39, 0.62), 2.87]
		],
		"crate": [
			["slat", Vector3(-0.14, -0.49, -0.18), -0.28],
			["slat", Vector3(0.13, -0.34, 0.44), 0.52],
			["slat", Vector3(-0.53, -0.38, 0.07), 1.69],
			["slat", Vector3(0.53, -0.34, -0.30), 1.13],
			["fruit", Vector3(-0.30, 0.0, 0.50), 0.0],
			["fruit", Vector3(0.56, -0.03, 0.30), 0.0],
			["fruit", Vector3(0.05, 0.12, -0.46), 0.0],
			["fruit", Vector3(-0.46, -0.03, -0.36), 0.0]
		],
		"drum": [["dented_drum", Vector3(0, -0.54, 0), 0.0]],
		"tire": [
			["tire_arc", Vector3(0.38, -0.41, 0.05), 0.13],
			["tire_arc", Vector3(-0.22, -0.38, -0.37), 2.22],
			["tire_arc", Vector3(-0.20, -0.35, 0.43), -2.32]
		]
	}
	var meshes: Dictionary[String, ArrayMesh] = {}
	var hulls: Dictionary[String, ConvexPolygonShape3D] = {}
	var wreckage := {}
	for kind: String in layouts:
		var pieces: Array[WreckPiece] = []
		for entry: Array in layouts[kind]:
			var part: String = entry[0]
			if not meshes.has(part):
				meshes[part] = _cargo_mesh(part)
				hulls[part] = meshes[part].create_convex_shape()
			pieces.append(WreckPiece.new(meshes[part], hulls[part], entry[1], entry[2]))
		wreckage[kind] = pieces
	return wreckage


func _cargo_mesh(kind: String) -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := _material("alder_prop_colors", Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.metallic_specular = 0.12
	builder.set_material(material)
	var wood := Color("ba7844")
	var cream := Color("e5bb7d")
	var dark := Color("334a49")
	var orange := Color("dc623d")
	match kind:
		"slat":
			_prop_part(builder, "box", Vector3(1.15, 0.075, 0.18), Vector3.ZERO, wood)
			for end: float in [-0.48, 0.48]:
				_prop_part(builder, "box", Vector3(0.10, 0.045, 0.18), Vector3(end, 0.055, 0), cream)
		"fruit":
			_prop_part(builder, "sphere", Vector3(0.37, 0.37, 0.37), Vector3.ZERO, orange)
			_prop_part(builder, "box", Vector3(0.10, 0.026, 0.045), Vector3(0.02, 0.18, 0), Color("718f59"), Basis(Vector3.UP, 0.6))
		"flat_cone":
			_prop_part(builder, "box", Vector3(0.79, 0.075, 0.79), Vector3(0, 0.038, 0), Color("2c3438"))
			_prop_part(builder, "cylinder", Vector3(0.71, 0.11, 0.66), Vector3(0.04, 0.12, 0), Color("ff7838"))
			var crease := Basis(Vector3.BACK, -0.13)
			_prop_part(builder, "cylinder", Vector3(0.49, 0.082, 0.43), Vector3(0.14, 0.18, 0), PAINT, crease)
			_prop_part(builder, "cylinder", Vector3(0.32, 0.075, 0.24), Vector3(0.22, 0.21, 0), Color("ff7838"), crease)
		"dented_drum":
			_prop_part(builder, "cylinder", Vector3(0.91, 0.06, 0.91), Vector3(0, 0.03, 0), dark)
			_prop_part(builder, "cylinder", Vector3(0.88, 0.14, 0.87), Vector3(0, 0.11, 0), orange)
			var buckle := Basis(Vector3.BACK, -0.105)
			_prop_part(builder, "cylinder", Vector3(0.84, 0.075, 0.88), Vector3(0.05, 0.17, 0), PAINT, buckle)
			_prop_part(builder, "cylinder", Vector3(0.64, 0.10, 0.79), Vector3(-0.045, 0.22, 0.025), orange, buckle)
			var lid := Basis(Vector3.BACK, 0.14)
			_prop_part(builder, "cylinder", Vector3(0.86, 0.08, 0.85), Vector3(-0.11, 0.29, 0.025), orange, lid)
			_prop_part(builder, "cylinder", Vector3(0.88, 0.045, 0.86), Vector3(-0.11, 0.33, 0.025), dark, lid)
			_prop_part(builder, "cylinder", Vector3(0.79, 0.026, 0.78), Vector3(-0.11, 0.36, 0.025), cream, lid)
			_prop_part(builder, "cylinder", Vector3(0.09, 0.035, 0.09), Vector3(0.08, 0.40, 0.12), dark, lid)
		"tire_arc":
			for index in range(8):
				var angle := lerpf(-0.88, 0.88, index / 7.0)
				var radial := Vector3(cos(angle), 0, sin(angle))
				var arc := Basis(Vector3.UP, -angle)
				var center := radial * 0.40 - Vector3.RIGHT * 0.35
				_prop_part(builder, "box", Vector3(0.24, 0.17, 0.135), center, Color("273238"), arc)
				_prop_part(builder, "box", Vector3(0.066, 0.19, 0.072), center + radial * 0.095, Color("344148"), arc)
				if index == 2:
					_prop_part(builder, "box", Vector3(0.05, 0.015, 0.10), center + Vector3.UP * 0.088, PAINT, arc)
		"sign_panel":
			_sign_face(builder, 1.0, Vector3.ZERO, Basis(Vector3.RIGHT, -PI * 0.5))
		"cone":
			_prop_part(builder, "box", Vector3(0.79, 0.09, 0.79), Vector3(0, 0.045, 0), Color("2c3438"))
			var edges := [0.09, 0.43, 0.68, 0.97]
			var radii := [0.35, 0.222, 0.157, 0.096]
			for index in range(3):
				var sleeve := CylinderMesh.new()
				sleeve.height = edges[index + 1] - edges[index]
				sleeve.bottom_radius = radii[index]
				sleeve.top_radius = radii[index + 1]
				sleeve.radial_segments = 10
				sleeve.rings = 0
				_prop_geometry(builder, sleeve, Transform3D(Basis.IDENTITY, Vector3(0, (edges[index + 1] + edges[index]) * 0.5, 0)), PAINT if index == 1 else Color("ff7838"))
		"crate":
			_prop_part(builder, "box", Vector3(1.18, 0.11, 1.18), Vector3(0, -0.51, 0), wood)
			for level in range(4):
				var height := -0.35 + level * 0.245
				for side: float in [-1.0, 1.0]:
					_prop_part(builder, "box", Vector3(1.2, 0.18, 0.075), Vector3(0, height, side * 0.565), wood)
					_prop_part(builder, "box", Vector3(0.075, 0.18, 1.2), Vector3(side * 0.565, height, 0), wood)
			for side: float in [-1.0, 1.0]:
				_prop_part(builder, "box", Vector3(1.45, 0.10, 0.055), Vector3(0, 0.02, side * 0.61), cream, Basis(Vector3.FORWARD, -0.69))
				_prop_part(builder, "box", Vector3(0.055, 0.10, 1.45), Vector3(side * 0.61, 0.02, 0), cream, Basis(Vector3.RIGHT, -0.69))
				for other: float in [-1.0, 1.0]:
					_prop_part(builder, "box", Vector3(0.11, 1.14, 0.11), Vector3(side * 0.53, 0, other * 0.53), cream)
					_prop_part(builder, "sphere", Vector3(0.39, 0.39, 0.39), Vector3(side * 0.225, 0.37, other * 0.225), orange)
		"drum":
			_prop_part(builder, "cylinder", Vector3(0.88, 1.14, 0.88), Vector3.ZERO, orange)
			for side: float in [-1.0, 1.0]:
				_prop_part(builder, "cylinder", Vector3(0.895, 0.16, 0.895), Vector3(0, side * 0.27, 0), PAINT)
				_prop_part(builder, "cylinder", Vector3(0.91, 0.055, 0.91), Vector3(0, side * 0.535, 0), dark)
			_prop_part(builder, "cylinder", Vector3(0.79, 0.025, 0.79), Vector3(0, 0.58, 0), cream)
			_prop_part(builder, "cylinder", Vector3(0.09, 0.035, 0.09), Vector3(0.19, 0.60, 0.1), dark)
		"sign":
			for side: float in [-1.0, 1.0]:
				var tilt := Basis(Vector3.RIGHT, -side * 0.28)
				var center := Vector3(0, -0.005, side * 0.17)
				_sign_face(builder, side, center, tilt)
			_prop_part(builder, "cylinder", Vector3(1.01, 0.075, 0.075), Vector3(0, 0.60, 0), dark, Basis(Vector3.FORWARD, PI * 0.5))
		"tire":
			var tire := TorusMesh.new()
			tire.inner_radius = 0.27
			tire.outer_radius = 0.53
			tire.rings = 20
			tire.ring_segments = 6
			_prop_geometry(builder, tire, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled_local(Vector3(1, 1.15, 1)), Vector3.ZERO), Color("273238"))
			for index in range(14):
				var angle := TAU * index / 14.0
				var radius := Vector3(cos(angle), sin(angle), 0)
				var orientation := Basis(Vector3.BACK, angle)
				_prop_part(builder, "box", Vector3(0.045, 0.15, 0.285), radius * 0.515, Color("344148"), orientation)
			for index in range(4):
				var angle := TAU * index / 4.0 + 0.25
				var radius := Vector3(cos(angle), sin(angle), 0)
				for side: float in [-1.0, 1.0]:
					_prop_part(builder, "box", Vector3(0.035, 0.14, 0.012), radius * 0.405 + Vector3(0, 0, side * 0.151), PAINT, Basis(Vector3.BACK, angle))
	builder.index()
	return builder.commit()


func _sign_face(builder: SurfaceTool, side: float, center: Vector3, tilt: Basis) -> void:
	_prop_part(builder, "box", Vector3(0.95, 1.17, 0.075), center, PAINT, tilt)
	_prop_part(builder, "box", Vector3(0.78, 0.91, 0.026), center + tilt * Vector3(0, 0.015, side * 0.055), Color("326b69"), tilt)
	var face := tilt * Basis(Vector3.UP, PI if side < 0 else 0.0)
	_prop_part(builder, "text", Vector3.ONE, center + tilt * Vector3(0, 0.28, side * 0.078), PAINT, face)
	_prop_part(builder, "sphere", Vector3(0.29, 0.29, 0.055), center + tilt * Vector3(0, -0.005, side * 0.088), Color("dc623d"), tilt)
	_prop_part(builder, "box", Vector3(0.12, 0.055, 0.014), center + tilt * Vector3(0.045, 0.155, side * 0.09), Color("a8cc8c"), face * Basis(Vector3.BACK, 0.42))
	for row in range(2):
		_prop_part(builder, "box", Vector3(0.43 - row * 0.13, 0.022, 0.012), center + tilt * Vector3(0, -0.23 - row * 0.09, side * 0.078), PAINT, tilt)


func _prop_part(builder: SurfaceTool, kind: String, size_value: Vector3, point: Vector3, color: Color, orientation := Basis.IDENTITY) -> void:
	var primitive: PrimitiveMesh
	match kind:
		"cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.height = 1.0
			cylinder.radial_segments = 12
			cylinder.rings = 0
			primitive = cylinder
		"sphere":
			var sphere := SphereMesh.new()
			sphere.height = 1.0
			sphere.radius = 0.5
			sphere.radial_segments = 8
			sphere.rings = 4
			primitive = sphere
		"text":
			var text_mesh := TextMesh.new()
			text_mesh.font = PROP_FONT
			text_mesh.text = "FRUIT"
			text_mesh.font_size = 32
			text_mesh.pixel_size = 0.005
			text_mesh.depth = 0.001
			primitive = text_mesh
		_:
			primitive = BoxMesh.new()
	_prop_geometry(builder, primitive, Transform3D(orientation.scaled_local(size_value), point), color)


func _prop_geometry(builder: SurfaceTool, primitive: PrimitiveMesh, pose: Transform3D, color: Color) -> void:
	var arrays := primitive.get_mesh_arrays()
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := pose.basis.inverse().transposed()
	builder.set_color(color)
	for index in indices:
		builder.set_normal((normal_basis * normals[index]).normalized())
		builder.add_vertex(pose * positions[index])
