extends Node3D

const FOLIAGE := preload("res://scripts/world/shaders/foliage.gdshader")
const SURFACE := preload("res://scripts/world/shaders/roadside_surface.gdshader")
const ROCK := preload("res://scripts/world/shaders/landscape.gdshader")
const ATMOSPHERE := preload("res://scripts/world/atmosphere.gd")
const TREE_SHAPES := 8
const STEM_HEIGHTS: Array[float] = [0.0, 6.0, 12.0, 18.0, 24.0, 34.0]
const TREE_VARIANTS := TREE_SHAPES * 6
const ROCK_VARIANTS := 3
const GRASS_VARIANTS := 3
const ROCK_FIRST := TREE_VARIANTS
const GRASS_FIRST := ROCK_FIRST + ROCK_VARIANTS
const WOODLAND_FIRST := GRASS_FIRST + GRASS_VARIANTS
const WOODLAND_VARIANTS := 4
const SHRUB_INDEX := WOODLAND_FIRST + WOODLAND_VARIANTS
const GRAVEL_INDEX := SHRUB_INDEX + 1
const LAUNCH_FIRST := GRAVEL_INDEX + 1
const LAUNCH_VARIANTS := 3
const DUST_INDEX := LAUNCH_FIRST + LAUNCH_VARIANTS
const BATCH_LENGTH := 150.0
const STAGE_ONE_TREE_CLEARINGS: Array[Vector2] = [Vector2(575.0, 583.0), Vector2(1017.0, 1025.0)]
const CROWN_PROFILE := [
	Vector2(0.04, -0.50), Vector2(0.60, -0.41), Vector2(0.92, -0.23), Vector2(1.0, 0.08),
	Vector2(0.78, 0.42), Vector2(0.44, 0.67), Vector2(0.025, 0.76),
]

static var _mesh_cache: Array[Mesh] = []
static var _canopy_bases := PackedFloat32Array()
static var _canopy_bounds: Array[AABB] = []

var _meshes: Array[Mesh] = []
var _placements: Dictionary[Vector2i, Array] = {}
var _rng := RandomNumberGenerator.new()


func build(course: Node, landscape: Node, checkpoint: Callable = Callable()) -> void:
	if _mesh_cache.is_empty():
		var canopy := ShaderMaterial.new()
		canopy.shader = FOLIAGE
		var blades := ShaderMaterial.new()
		blades.shader = FOLIAGE
		blades.set_shader_parameter("wind_strength", 0.115)
		var bark := ShaderMaterial.new()
		bark.shader = SURFACE
		var rock := ShaderMaterial.new()
		rock.shader = ROCK
		rock.set_shader_parameter("rock_surface", preload("res://assets/rock_face.res"))
		rock.set_shader_parameter("sandstone", Color("aa9f8a"))
		rock.set_shader_parameter("ochre", Color("a48b63"))
		rock.set_shader_parameter("basalt", Color("454c49"))
		var launch_material := StandardMaterial3D.new()
		launch_material.vertex_color_use_as_albedo = true
		launch_material.roughness = 0.96
		launch_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		launch_material.emission_enabled = true
		launch_material.emission = Color("b8a47b")
		launch_material.emission_energy_multiplier = 0.045

		for variant in TREE_VARIANTS:
			var shape := variant % TREE_SHAPES
			_rng.seed = 12431 + shape * 2007
			var pine := _umbrella_pine(shape, bark, canopy, STEM_HEIGHTS[floori(float(variant) / float(TREE_SHAPES))])
			var crown_vertices: PackedVector3Array = pine.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
			var canopy_base := INF
			var canopy_bounds := AABB(crown_vertices[0], Vector3.ZERO)
			for point: Vector3 in crown_vertices:
				canopy_base = minf(canopy_base, point.y)
				canopy_bounds = canopy_bounds.expand(point)
			_canopy_bases.append(canopy_base)
			_canopy_bounds.append(canopy_bounds)
			_mesh_cache.append(pine)
			if checkpoint.is_valid():
				await checkpoint.call()
		for variant in ROCK_VARIANTS:
			_rng.seed = 64081 + variant * 532
			_mesh_cache.append(_limestone(rock))
		for variant in GRASS_VARIANTS:
			_rng.seed = 8721 + variant * 1171
			_mesh_cache.append(_grass_tuft(variant, blades))
		for variant in WOODLAND_VARIANTS:
			_rng.seed = 8127 + variant * 833
			_mesh_cache.append(_woodland_tree(variant, bark, canopy))
		_rng.seed = 43702
		_mesh_cache.append(_coastal_shrub(bark, canopy))
		_rng.seed = 64256
		_mesh_cache.append(_limestone(rock, 10, 7))
		for variant in LAUNCH_VARIANTS:
			_rng.seed = 17354 + variant * 379
			_mesh_cache.append(_launch_stone(variant, launch_material))
		_mesh_cache.append(_powder_fan())
	_meshes = _mesh_cache

	_rng.seed = 497866 + course.stage * 89
	await _plant_trees(course, landscape, checkpoint)
	await _scatter_stone(course, landscape, checkpoint)
	await _plant_grass(course, landscape, checkpoint)
	await _plant_ledge_groves(course, landscape, checkpoint)
	_place_launch_rocks(course)
	var woodland_index := 0
	for point: Vector3 in landscape.woodland_positions():
		var size := _rng.randf_range(0.74, 2.25)
		var scale := Vector3(size * _rng.randf_range(0.73, 1.27), size * _rng.randf_range(0.79, 1.33), size)
		_place(WOODLAND_FIRST + _rng.randi_range(0, WOODLAND_VARIANTS - 1), -point.z, point, scale, _rng.randf_range(0.0, TAU))
		woodland_index += 1
		if woodland_index % 160 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	var verge_index := 0
	for point: Vector3 in landscape.finish_verge_points:
		var variant := GRASS_FIRST + verge_index % GRASS_VARIANTS
		var size := _rng.randf_range(0.84, 1.38)
		if verge_index % 4 == 1:
			variant = SHRUB_INDEX
		elif verge_index % 4 == 3:
			variant = GRAVEL_INDEX
			size *= 0.38
		_place(variant, course.length, point, Vector3(size, size * 0.80, size), _rng.randf_range(0.0, TAU))
		verge_index += 1
	await _bake_batches(checkpoint)


func _plant_trees(course: Node, landscape: Node, checkpoint: Callable) -> void:
	var length: float = course.length
	var stage_info: Dictionary = course.get_stage_info()
	var distance := -11.5
	var stand := 0
	while distance < length - 46.0:
		var wall: float = course.wall_at(distance)
		var cliff_hugger := wall > 0.72
		var knife_edge: bool = distance >= stage_info.ridge_start_m and distance <= stage_info.ridge_end_m
		var frame: Transform3D = course.frame_at(distance)
		var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
		var sunward := 1.0 if across.dot(ATMOSPHERE.SUN_VECTOR) >= 0.0 else -1.0
		var side := 1.0 if cliff_hugger else sunward
		if knife_edge and stand % 5 == 3:
			side = -sunward
		if not _open_vista(course, distance, side):
			var shelf := cliff_hugger and side > 0.0
			var beyond := _rng.randf_range(1.36, 3.25) if shelf else _rng.randf_range(0.52, 0.95)
			var yaw_offset := _rng.randf_range(-0.39, 0.39)
			var size := _rng.randf_range(0.78, 1.17) if knife_edge else _rng.randf_range(0.61, 1.25)
			var scale := Vector3(size * _rng.randf_range(0.88, 1.21), size * _rng.randf_range(0.84, 1.18), size * _rng.randf_range(0.68, 1.15))
			var variant: int = (stand * 3 + course.stage) % TREE_SHAPES
			_place_pine(course, landscape, distance, side, beyond, scale, yaw_offset, variant)
			if shelf and _rng.randf() < 0.38 and not _open_vista(course, distance + 3.9, side):
				_place_pine(course, landscape, distance + 3.9, side, _rng.randf_range(3.71, 5.2), scale * 0.69, yaw_offset + 1.14, 2)
		stand += 1
		if stand % 16 == 0 and checkpoint.is_valid():
			await checkpoint.call()
		if cliff_hugger:
			distance += _rng.randf_range(6.9, 11.0) if stand % 4 <= 1 else _rng.randf_range(14.5, 23.0)
		elif knife_edge:
			distance += _rng.randf_range(10.5, 17.5) if stand % 5 != 4 else _rng.randf_range(22.0, 28.0)
		else:
			distance += _rng.randf_range(22.0, 37.0)


func _place_pine(course: Node, landscape: Node, distance: float, side: float, beyond: float, scale: Vector3, yaw_offset: float, variant: int) -> void:
	var frame: Transform3D = course.frame_at(distance)
	var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
	var leeward := -1.0 if across.dot(ATMOSPHERE.SUN_VECTOR) >= 0.0 else 1.0
	for attempt in 3:
		var candidate_side := side if attempt == 0 else (-side if attempt == 1 else leeward)
		if _open_vista(course, distance, candidate_side):
			continue
		var depth := beyond if attempt == 0 else (0.68 if attempt == 1 else 1.8)
		if candidate_side < 0.0 or course.wall_at(distance) < 0.72:
			depth = 4.1 + 0.65 * (0.5 + 0.5 * sin(distance * 0.19 + variant))
		var root: Vector3 = landscape.shoulder_point(distance, candidate_side, depth)
		var inward := -across * candidate_side
		var yaw := atan2(-inward.z, inward.x) + yaw_offset
		var size := scale
		size.y = clampf(size.y, 0.94, 1.08)
		var pine_variant := variant
		while pine_variant + TREE_SHAPES < TREE_VARIANTS and root.y + _canopy_bases[pine_variant] * size.y < frame.origin.y + 8.8:
			pine_variant += TREE_SHAPES
		if root.y + _canopy_bases[pine_variant] * size.y < frame.origin.y + 8.8:
			continue
		var turning := Basis(Vector3.UP, yaw)
		var placement := Transform3D(Basis(turning.x * size.x, turning.y * size.y, turning.z * size.z), root)
		if not _pine_shades_rock(course, distance, placement, pine_variant):
			var keep_instance := true
			if course.stage == 1:
				for clearing: Vector2 in STAGE_ONE_TREE_CLEARINGS:
					if distance >= clearing.x and distance <= clearing.y:
						keep_instance = false
			_place(pine_variant, distance, root, size, yaw, Basis.IDENTITY, keep_instance)
			return


func _pine_shades_rock(course: Node, distance: float, placement: Transform3D, variant: int) -> bool:
	for rock: Dictionary in course.rocks:
		if absf(distance - rock.distance_m) > 42.0:
			continue
		var frame: Transform3D = course.frame_at(rock.distance_m)
		var to_local := frame.affine_inverse()
		var sunlight := frame.basis.inverse() * ATMOSPHERE.SUN_VECTOR
		var shadow_min := Vector2(INF, INF)
		var shadow_max := Vector2(-INF, -INF)
		var highest := -INF
		for corner in 8:
			var local := to_local * (placement * _canopy_bounds[variant].get_endpoint(corner))
			var shadow := Vector2(local.x, local.z) - Vector2(sunlight.x, sunlight.z) * (local.y / sunlight.y)
			shadow_min = shadow_min.min(shadow)
			shadow_max = shadow_max.max(shadow)
			highest = maxf(highest, local.y)
		if highest <= 0.0:
			continue
		var overlaps_lane: bool = shadow_min.x < rock.lateral_m + rock.half_width_m + 0.38 and shadow_max.x > rock.lateral_m - rock.half_width_m - 0.38
		if overlaps_lane and shadow_min.y < 10.0 + rock.half_length_m and shadow_max.y > -10.0 - rock.half_length_m:
			return true
	return false


func _open_vista(course: Node, distance: float, side: float) -> bool:
	var portion: float = distance / course.length
	var launch := side < 0.0 and portion >= 0.471 and portion <= 0.525
	var overlook := side > 0.0 and portion >= 0.383 and portion <= 0.410
	var first_carve := portion >= 0.252 and portion <= 0.320
	return first_carve or launch or overlook or course.is_crest_vista(distance)


func _scatter_stone(course: Node, landscape: Node, checkpoint: Callable) -> void:
	var length: float = course.length
	var distance := -14.5
	while distance < length + 4.0:
		var wall: float = course.wall_at(distance)
		var shelf := wall > 0.73 and _rng.randf() < 0.84
		var side := 1.0 if shelf or _rng.randf() > 0.55 else -1.0
		var clear := _open_vista(course, distance, side)
		var size := _rng.randf_range(0.53, 1.22) if not shelf else _rng.randf_range(0.71, 1.77)
		if shelf and _rng.randf() < 0.16:
			size *= 1.28
		if clear:
			size *= 0.34
		var offset := _rng.randf_range(0.12, 0.32) if not shelf else size * 0.74 + _rng.randf_range(0.2, 0.83)
		var place: Vector3 = landscape.shoulder_point(distance, side, offset)
		place.y -= size * (0.14 if shelf else 0.26)
		var scale := Vector3(1.0, _rng.randf_range(0.68, 1.37), _rng.randf_range(0.7, 1.31)) * size
		_place(ROCK_FIRST + _rng.randi_range(0, ROCK_VARIANTS - 1), distance, place, scale, _rng.randf_range(0.0, TAU))
		if shelf and _rng.randf() < 0.55:
			var scatter: Vector3 = landscape.shoulder_point(distance + 1.8, side, maxf(0.28, offset - 0.56))
			_place(ROCK_FIRST + _rng.randi_range(0, ROCK_VARIANTS - 1), distance + 1.8, scatter, Vector3.ONE * (size * 0.47), _rng.randf_range(0.0, TAU))
		for stone in _rng.randi_range(6, 13):
			var station := distance + stone * _rng.randf_range(0.19, 0.61)
			var shoulder_side := -side if stone % 2 == 0 else side
			var grit: Vector3 = landscape.shoulder_point(station, shoulder_side, _rng.randf_range(-0.39, -0.015))
			var pebble := _rng.randf_range(0.043, 0.164)
			var gravel := Vector3(1.0, _rng.randf_range(0.49, 0.92), _rng.randf_range(0.65, 1.28)) * pebble
			_place(GRAVEL_INDEX, station, grit, gravel, _rng.randf_range(0.0, TAU))
		var gap := _rng.randf_range(3.1, 7.5) if shelf else _rng.randf_range(5.5, 12.2)
		if shelf and _rng.randf() < 0.31:
			gap = _rng.randf_range(13.0, 25.0)
		distance += gap
		if checkpoint.is_valid():
			await checkpoint.call()


func _plant_grass(course: Node, landscape: Node, checkpoint: Callable) -> void:
	var length: float = course.length
	for side: float in [-1.0, 1.0]:
		var distance := -16.0 + _rng.randf()
		while distance < length + 6.0:
			var paved: float = course.half_width_at(distance)
			var edge: float = course.edge_at(distance, side)
			var wall: float = course.wall_at(distance)
			var exposed := side < 0.0 or wall < 0.37
			var offset := -(edge - paved) * _rng.randf_range(0.08, 0.87)
			var on_shelf := side > 0.0 and wall > 0.8 and _rng.randf() < 0.38
			if on_shelf:
				offset = _rng.randf_range(0.45, 4.9)
			elif exposed and _rng.randf() < 0.27:
				var shelf_depth := _rng.randf_range(2.71, 3.97) if _rng.randf() < 0.61 else _rng.randf_range(8.73, 10.25)
				var shelf_point: Vector3 = landscape.shoulder_point(distance, side, shelf_depth)
				var shrub := _rng.randf_range(0.65, 1.72)
				_place(SHRUB_INDEX, distance, shelf_point, Vector3(shrub, shrub * _rng.randf_range(0.72, 1.20), shrub), _rng.randf_range(0.0, TAU))
			var point: Vector3 = landscape.shoulder_point(distance, side, offset)
			var size := _rng.randf_range(0.76, 1.34) if on_shelf else _rng.randf_range(0.46, 1.08)
			if exposed:
				size *= 0.67
			var variant := _rng.randi_range(0, 1) if _rng.randf() < 0.82 else 2
			var scale := Vector3(1.2, 1.0, 1.2) * size
			_place(GRASS_FIRST + variant, distance, point, scale, _rng.randf_range(0.0, TAU))
			if _rng.randf() < 0.31:
				var neighbor := distance + _rng.randf_range(0.29, 0.58)
				var sprigs: Vector3 = landscape.shoulder_point(neighbor, side, offset - 0.04)
				_place(GRASS_FIRST, neighbor, sprigs, scale * _rng.randf_range(0.46, 0.76), _rng.randf_range(0.0, TAU))
			distance += _rng.randf_range(1.23, 3.98) if exposed else _rng.randf_range(0.66, 2.72)
			if checkpoint.is_valid():
				await checkpoint.call()


func _plant_ledge_groves(course: Node, landscape: Node, checkpoint: Callable) -> void:
	for side: float in [-1.0, 1.0]:
		var distance := _rng.randf_range(0.0, 8.0)
		while distance < course.length:
			var wall: float = course.wall_at(distance) if side > 0.0 else 0.0
			if wall < 0.68:
				var shelf: Vector2 = [Vector2(3.9, 4.9), Vector2(8.0, 9.8), Vector2(17.4, 19.7), Vector2(27.0, 30.0)][_rng.randi_range(0, 3)]
				var depth := _rng.randf_range(shelf.x, shelf.y)
				var cluster_size := _rng.randi_range(4, 9)
				for sprig in cluster_size:
					var station := distance + _rng.randf_range(-2.7, 2.7)
					var offset := clampf(depth + _rng.randf_range(-0.45, 0.45), shelf.x, shelf.y)
					var root: Vector3 = landscape.shoulder_point(station, side, offset)
					var size := _rng.randf_range(0.77, 1.93)
					if sprig % 3 != 1:
						_place(SHRUB_INDEX, station, root, Vector3(size, size * _rng.randf_range(0.63, 1.03), size), _rng.randf_range(0.0, TAU))
					else:
						_place(GRASS_FIRST + sprig % 2, station, root, Vector3(size, size * 1.42, size), _rng.randf_range(0.0, TAU))
			distance += _rng.randf_range(6.0, 13.0)
			if checkpoint.is_valid():
				await checkpoint.call()


func _place_launch_rocks(course: Node) -> void:
	var rock_index := 0
	for rock: Dictionary in course.rocks:
		var distance: float = rock.distance_m
		var frame: Transform3D = course.frame_at(distance)
		var center := frame * Vector3(rock.lateral_m, 0.006, 0.0)
		var size := Vector3(rock.half_width_m, rock.height_m, rock.half_length_m)
		_place(LAUNCH_FIRST + rock_index % LAUNCH_VARIANTS, distance, center, size, 0.0, frame.basis)
		_place(DUST_INDEX, distance, frame * Vector3(rock.lateral_m, 0.012, rock.half_length_m * 0.10), Vector3(rock.half_width_m * 1.72, 1.0, 0.72 + rock.half_length_m), 0.0, frame.basis)
		for pebble in 19:
			var angle := _rng.randf_range(0.0, TAU)
			var offset := Vector3(cos(angle) * rock.half_width_m, 0.017, sin(angle) * rock.half_length_m)
			offset *= _rng.randf_range(1.12, 1.88)
			if pebble > 12:
				offset.z = rock.half_length_m + _rng.randf_range(0.21, 1.30)
				offset.x *= 0.70
			var lateral: float = rock.lateral_m + offset.x
			if absf(lateral) < course.half_width_at(distance - offset.z) - 0.12:
				var grit := _rng.randf_range(0.039, 0.091)
				_place(LAUNCH_FIRST + pebble % LAUNCH_VARIANTS, distance, frame * Vector3(lateral, 0.014, offset.z), Vector3(grit, grit * 0.46, grit * _rng.randf_range(0.71, 1.30)), angle, frame.basis)
		rock_index += 1


func _place(mesh_index: int, distance: float, point: Vector3, scale: Vector3, yaw: float, orientation: Basis = Basis.IDENTITY, keep_instance: bool = true) -> void:
	var tint := Color(_rng.randf_range(0.88, 1.0), _rng.randf_range(0.91, 1.0), _rng.randf_range(0.85, 1.0))
	if not keep_instance:
		return
	var key := Vector2i(mesh_index, floori(distance / BATCH_LENGTH))
	var entries: Array = _placements.get_or_add(key, [])
	var turning := orientation * Basis(Vector3.UP, yaw)
	var basis := Basis(turning.x * scale.x, turning.y * scale.y, turning.z * scale.z)
	entries.append([Transform3D(basis, point), tint])


func _bake_batches(checkpoint: Callable) -> void:
	for key in _placements:
		var entries: Array = _placements[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = _meshes[key.x]
		batch.instance_count = entries.size()
		for index in entries.size():
			batch.set_instance_transform(index, entries[index][0])
			batch.set_instance_color(index, entries[index][1])
		var instance := MultiMeshInstance3D.new()
		instance.name = "Roadside_%d_%d" % [key.x, key.y]
		instance.multimesh = batch
		instance.extra_cull_margin = 0.25
		if key.x == DUST_INDEX:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.visibility_range_end = 110.0
		elif key.x >= LAUNCH_FIRST:
			instance.visibility_range_end = 430.0
		elif key.x == GRAVEL_INDEX:
			instance.visibility_range_end = 170.0
		elif key.x == SHRUB_INDEX:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.visibility_range_end = 530.0
		elif key.x >= WOODLAND_FIRST:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif key.x >= GRASS_FIRST:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.visibility_range_end = 265.0
		elif key.x >= ROCK_FIRST:
			instance.visibility_range_end = 740.0
		else:
			instance.visibility_range_end = 1090.0
		add_child(instance)
		if checkpoint.is_valid():
			await checkpoint.call()
	_placements.clear()


func _umbrella_pine(variant: int, bark: Material, foliage: Material, stem_height: float) -> Mesh:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood.set_material(bark)
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	crown.set_material(foliage)
	var height: float = [5.9, 8.0, 4.6, 6.58, 5.54, 5.1, 7.4, 4.1][variant] + stem_height
	var drift: Vector3 = [
		Vector3(1.36, 0, -0.45), Vector3(0.55, 0, 0.28), Vector3(1.78, 0, -0.83),
		Vector3(1.98, 0, 0.81), Vector3(0.92, 0, -0.43),
		Vector3(2.1, 0, 0.42), Vector3(1.5, 0, -0.8), Vector3(1.9, 0, 0.55),
	][variant]
	var trunk: Array[Vector3] = [
		Vector3(0.0, -0.51, 0.0), Vector3(0.02, 0.35, 0.04),
		Vector3(-0.58, height * 0.46, 0.13) + drift * 0.01,
		Vector3(-0.66, height * 0.67, -0.19) + drift * 0.08,
		Vector3(-0.23, height * 0.85, 0.09) + drift * 0.40,
		Vector3(0.04, height * 0.99, -0.06) + drift
	]
	var girth: float = [1.04, 0.88, 0.67, 0.89, 0.81, 0.91, 0.69, 1.11][variant] * (1.0 + stem_height * 0.012)
	_tube(wood, trunk, [0.34 * girth, 0.263 * girth, 0.213 * girth, 0.15 * girth, 0.091 * girth, 0.019], 10)
	for root_index in 5:
		var root_angle := TAU * float(root_index) / 5.0 + _rng.randf_range(-0.38, 0.38)
		var reach := _rng.randf_range(0.55, 1.23)
		var root_direction := Vector3(cos(root_angle), 0.0, sin(root_angle))
		var root_tip := root_direction * reach - Vector3.UP * _rng.randf_range(0.35, 0.7)
		_tube(wood, [Vector3(0.0, 0.36, 0.0), root_direction * (reach * 0.56) - Vector3.UP * 0.13, root_tip], [0.118 * girth, 0.085 * girth, 0.012], 6)

	var fork_count: int = [7, 4, 5, 6, 5, 4, 3, 7][variant]
	var crown_spread: float = [1.06, 0.78, 0.74, 1.22, 0.81, 1.1, 0.98, 1.18][variant]
	var crown_depth: float = [0.61, 0.49, 0.36, 0.40, 0.76, 0.31, 0.86, 0.46][variant]
	var fill: float = [1.00, 0.51, 0.76, 0.83, 0.64, 0.39, 0.82, 0.75][variant]
	for fork_index in fork_count:
		var angle := TAU * float(fork_index) / float(fork_count) + _rng.randf_range(-0.56, 0.56) + variant * 0.5
		if variant == 5:
			angle = lerpf(-1.1, 1.1, fork_index / float(fork_count - 1))
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-outward.z, 0.0, outward.x)
		var spread := _rng.randf_range(2.36, 4.39) * crown_spread
		var attachment := _rng.randf_range(0.18, 1.73)
		var segment := 3 + floori(attachment)
		var fork_base := trunk[segment].lerp(trunk[segment + 1], fposmod(attachment, 1.0))
		var lift := _rng.randf_range(-1.42, 0.69) + outward.x * (0.82 if variant == 3 else 0.23)
		var fork_tip := outward * spread + drift + Vector3.UP * (height + lift)
		var elbow := fork_base.lerp(fork_tip, 0.64) + across * _rng.randf_range(-0.46, 0.46) + Vector3.UP * 0.23
		var riser := fork_base.lerp(fork_tip, 0.27) + Vector3.UP * _rng.randf_range(0.04, 0.37)
		_tube(wood, [fork_base, riser, elbow, fork_tip], [0.131 * girth, 0.10 * girth, 0.062 * girth, 0.012], 7)
		var canopy_size := _rng.randf_range(0.77, 1.42)
		_crown_pad(crown, fork_tip + Vector3.UP * 0.19, Vector3(_rng.randf_range(1.05, 1.76), crown_depth, _rng.randf_range(0.78, 1.61)) * canopy_size)
		for twig_side: float in [-1.0, 1.0]:
			if _rng.randf() > fill:
				continue
			var twig_tip := fork_tip + across * twig_side * _rng.randf_range(0.98, 1.79)
			twig_tip += outward * _rng.randf_range(-0.93, 0.46) + Vector3.UP * _rng.randf_range(-0.32, 0.78)
			var twig_half := elbow.lerp(twig_tip, 0.57) - Vector3.UP * 0.12
			_tube(wood, [elbow, twig_half, twig_tip], [0.067 * girth, 0.039 * girth, 0.009], 6)
			_crown_pad(crown, twig_tip + Vector3.UP * 0.13, Vector3(1.02, crown_depth * 0.72, 0.83) * canopy_size)
	_crown_pad(crown, trunk[5] + Vector3.UP * 0.42, Vector3(1.53, crown_depth + 0.12, 1.29))
	if variant == 2 or variant == 4 or variant == 6:
		var leader := trunk[4] + Vector3(-1.56, 0.98, 0.79)
		_tube(wood, [trunk[2], trunk[3] + Vector3(-0.95, 0.0, 0.31), leader], [0.115, 0.082, 0.018], 7)
		_crown_pad(crown, leader, Vector3(1.67, crown_depth, 1.45))
	wood.index()
	crown.index()
	var pine := wood.commit()
	crown.commit(pine)
	return pine


func _woodland_tree(variant: int, bark: Material, foliage: Material) -> Mesh:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood.set_material(bark)
	var height: float = [5.3, 7.6, 6.2, 9.1][variant]
	_tube(wood, [Vector3.DOWN * 0.25, Vector3(0.13, height * 0.6, 0.2), Vector3(0.39, height, 0.08)], [0.25, 0.14, 0.048], 5)
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	crown.set_material(foliage)
	_crown_pad(crown, Vector3(0.39, height, 0.08), Vector3(2.28, 1.66, 1.94), 7)
	_crown_pad(crown, Vector3(-1.01, height - 0.87, -0.57), Vector3(1.44, 1.23, 1.31), 7)
	_crown_pad(crown, Vector3(1.40, height - 0.57, 0.97), Vector3(1.36, 1.09, 1.26), 7)
	if variant >= 2:
		_crown_pad(crown, Vector3(-1.6, height - 2.1, 0.63), Vector3(2.05, 1.45, 1.62), 7)
		_crown_pad(crown, Vector3(0.91, height - 2.7, -1.03), Vector3(1.72, 1.61, 1.52), 7)
	wood.index()
	crown.index()
	var tree := wood.commit()
	crown.commit(tree)
	return tree


func _coastal_shrub(bark: Material, foliage: Material) -> Mesh:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood.set_material(bark)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.set_material(foliage)
	for stem in 6:
		var angle := (stem + _rng.randf_range(-0.20, 0.20)) * TAU / 6.0
		var tip := Vector3(cos(angle) * 0.42, _rng.randf_range(0.30, 0.67), sin(angle) * 0.37)
		_tube(wood, [Vector3.DOWN * 0.22, tip * 0.61 - Vector3.UP * 0.06, tip], [0.034, 0.020, 0.006], 5)
		_crown_pad(leaves, tip, Vector3(0.35, 0.30, 0.33) * _rng.randf_range(0.61, 1.38), 10)
	wood.index()
	leaves.index()
	var shrub := wood.commit()
	leaves.commit(shrub)
	return shrub


func _tube(surface: SurfaceTool, points: Array[Vector3], radii: Array[float], sides: int) -> void:
	var phase := _rng.randf_range(0.0, TAU)
	var reference := Vector3.FORWARD
	if absf((points[-1] - points[0]).normalized().dot(reference)) > 0.87:
		reference = Vector3.RIGHT
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var distances := PackedFloat32Array([0.0])
	for index in points.size():
		if index > 0:
			distances.append(distances[-1] + points[index].distance_to(points[index - 1]))
		var axis := (points[mini(index + 1, points.size() - 1)] - points[maxi(0, index - 1)]).normalized()
		var tangent := axis.cross(reference).normalized()
		var binormal := axis.cross(tangent)
		for side in sides + 1:
			var angle := TAU * float(side) / float(sides)
			var normal := tangent * cos(angle) + binormal * sin(angle)
			var ridges := 1.0 + 0.108 * sin(angle * 3.0 + phase) + 0.062 * cos(angle * 5.0 + phase + index * 0.32)
			positions.append(points[index] + normal * radii[index] * ridges)
			normals.append(normal)
	var tint := Color("86674e").lerp(Color("9b7455"), _rng.randf())
	for index in points.size() - 1:
		for side in sides:
			var a := index * (sides + 1) + side
			var d := a + sides + 1
			for vertex: int in [a, d, a + 1, a + 1, d, d + 1]:
				var row := floori(float(vertex) / float(sides + 1))
				var uv := Vector2(float(vertex % (sides + 1)) / float(sides), distances[row])
				_vertex(surface, positions[vertex], normals[vertex], tint, uv)


func _crown_pad(surface: SurfaceTool, center: Vector3, size: Vector3, sides: int = 18) -> void:
	var seed := _rng.randf_range(0.0, TAU)
	var drift := Vector2(cos(seed), sin(seed)) * _rng.randf_range(0.09, 0.29)
	var light := Color("66804a").lerp(Color("9b9e58"), _rng.randf() * 0.73)
	var shade := Color("173d32").lerp(Color("3c5033"), _rng.randf() * 0.72)
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for profile: Vector2 in CROWN_PROFILE:
		var shade_mix := smoothstep(-0.67, 0.86, profile.y)
		for side in sides:
			var angle := TAU * float(side) / sides
			var lobe := 1.0 + sin(angle * 2.0 - seed) * 0.09 + sin(3.0 * angle + seed) * 0.17 + cos(5.0 * angle + seed) * 0.10
			lobe += sin(angle * 8.0 + profile.y * 2.1 - seed) * 0.08 + _rng.randf_range(-0.074, 0.074)
			var y := profile.y + profile.x * (cos(angle * 2.0 + seed) * 0.23 + sin(angle * 6.0 - seed) * 0.09)
			var xz := Vector3(cos(angle), 0.0, -sin(angle)) * profile.x * lobe
			positions.append(center + Vector3(xz.x + drift.x * y, y, xz.z + drift.y * y) * size)
			normals.append((Vector3(xz.x, y, xz.z) / size).normalized())
			colors.append(shade.lerp(light, clampf(shade_mix + _rng.randf_range(-0.13, 0.18), 0.0, 1.0)))
			uvs.append(Vector2(float(side) / sides, 0.36 + shade_mix * 0.64))
	for ring in CROWN_PROFILE.size() - 1:
		for side in sides:
			var a := ring * sides + side
			var b := ring * sides + (side + 1) % sides
			for vertex: int in [a, a + sides, b, b, a + sides, b + sides]:
				_vertex(surface, positions[vertex], normals[vertex], colors[vertex], uvs[vertex])
	if sides < 18:
		return
	for side in sides:
		var along := TAU * (side + _rng.randf_range(-0.42, 0.42)) / sides
		var radial := Vector3(cos(along), 0.0, -sin(along))
		var base := positions[3 * sides + side].lerp(center, 0.11)
		var tip := base + radial * size * _rng.randf_range(0.13, 0.35) + Vector3.UP * _rng.randf_range(-0.13, 0.14)
		var cross := Vector3(radial.z, 0.14, -radial.x) * _rng.randf_range(0.035, 0.081)
		var fork := base.lerp(tip, 0.45) + Vector3.UP * 0.034
		var tint := shade.lerp(light, _rng.randf_range(0.48, 0.78))
		_vertex(surface, base, Vector3.UP, shade, Vector2(0.5, 0.52))
		_vertex(surface, fork - cross, Vector3.UP, tint, Vector2(0.0, 0.74))
		_vertex(surface, tip, Vector3.UP, light, Vector2(0.5, 1.0))
		_vertex(surface, base, Vector3.UP, shade, Vector2(0.5, 0.52))
		_vertex(surface, tip, Vector3.UP, light, Vector2(0.5, 1.0))
		_vertex(surface, fork + cross, Vector3.UP, tint, Vector2(1.0, 0.74))


func _limestone(material: Material, sides: int = 11, rings: int = 7) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var relief := FastNoiseLite.new()
	relief.seed = _rng.randi_range(0, 90000)
	relief.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	relief.frequency = 0.81
	relief.fractal_octaves = 2
	relief.fractal_gain = 0.27
	var shear := _rng.randf_range(-0.19, 0.26)
	var silhouette := Vector3(_rng.randf_range(0.91, 1.07), _rng.randf_range(0.61, 0.83), _rng.randf_range(0.69, 0.93))
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	for ring in rings + 1:
		var elevation := lerpf(-PI * 0.5, PI * 0.5, ring / float(rings))
		for side in sides:
			var angle := TAU * float(side) / sides
			var direction := Vector3(cos(angle) * cos(elevation), sin(elevation), -sin(angle) * cos(elevation))
			var fractures := relief.get_noise_3dv(direction * 1.67)
			var strata := direction.y + direction.x * 0.18 + fractures * 0.24
			var weathering := relief.get_noise_3dv(direction + Vector3(8.7, -5.6, 4.1))
			var radius := 1.0 + weathering * 0.36 + fractures * 0.076 + smoothstep(-0.33, 0.33, strata) * 0.13
			var point := direction * silhouette * radius
			point.x += shear * direction.y
			point.y += 0.12 + point.x * 0.083 - 0.15 * smoothstep(0.57, 1.0, strata)
			positions.append(point)
			colors.append(Color(1.0, (1.0 - smoothstep(-0.38, -0.12, point.y)) * 0.34, 0.46 + weathering * 0.3, 0.0))
	for ring in rings:
		for side in sides:
			var a := ring * sides + side
			var b := ring * sides + (side + 1) % sides
			for triangle: Array in [[a, a + sides, b], [b, a + sides, b + sides]]:
				var edge_a: Vector3 = positions[triangle[1]] - positions[triangle[0]]
				var edge_b: Vector3 = positions[triangle[2]] - positions[triangle[0]]
				var face := edge_a.cross(edge_b)
				if face.is_zero_approx():
					continue
				var normal := -face.normalized()
				for vertex: int in triangle:
					_vertex(surface, positions[vertex], normal, colors[vertex], Vector2.ZERO)
	surface.index()
	return surface.commit()


func _launch_stone(variant: int, material: Material) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var rings := PackedVector3Array()
	var sides := 12
	for ring in 3:
		for side in sides:
			var angle := TAU * side / float(sides)
			var radius := 1.0 if ring == 0 else _rng.randf_range(0.68, 0.88)
			var height := 0.0 if ring == 0 else _rng.randf_range(0.30, 0.58)
			if ring == 2:
				radius = _rng.randf_range(0.23, 0.57)
				height = _rng.randf_range(0.72, 1.0)
			var point := Vector3(cos(angle) * radius, height, -sin(angle) * radius)
			if ring > 0:
				point += Vector3(0.10 * (variant - 1), 0.0, 0.11 * sin(variant + 1.0))
			rings.append(point)
	var top := Vector3(0.1 * (variant - 1), 1.0, -0.09)
	for ring in 2:
		for side in sides:
			var a := rings[ring * sides + side]
			var b := rings[ring * sides + (side + 1) % sides]
			var c := rings[(ring + 1) * sides + side]
			var d := rings[(ring + 1) * sides + (side + 1) % sides]
			for triangle: Array in [[a, c, b], [b, c, d]]:
				var normal: Vector3 = -(triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).normalized()
				var tint := Color("e3cf9d").lerp(Color("fff1cb"), _rng.randf_range(0.0, 0.88))
				if ring == 0:
					tint = tint.lerp(Color("686052"), 0.32)
				if (side + ring + variant) % 5 == 1:
					tint = Color("393a33").lerp(Color("70634b"), _rng.randf())
				for point: Vector3 in triangle:
					_vertex(surface, point, normal, tint, Vector2(point.x, point.y))
	for side in sides:
		var a := rings[2 * sides + side]
		var b := rings[2 * sides + (side + 1) % sides]
		var normal := -(top - a).cross(b - a).normalized()
		var tint := Color("e5d6b7").lerp(Color("fff0ce"), _rng.randf())
		for point: Vector3 in [a, top, b]:
			_vertex(surface, point, normal, tint, Vector2(point.x, point.y))
	surface.index()
	return surface.commit()


func _powder_fan() -> Mesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var center := Vector3(0.0, 0.0, 0.23)
	var rim: Array[Vector3] = [Vector3(-0.29, 0.0, -0.30), Vector3(-0.91, 0.0, 0.14), Vector3(-0.72, 0.0, 0.58), Vector3(-0.47, 0.0, 1.0), Vector3(0.13, 0.0, 0.86), Vector3(0.61, 0.0, 0.93), Vector3(0.89, 0.0, 0.30), Vector3(0.50, 0.0, -0.28)]
	for index in rim.size():
		_vertex(surface, center, Vector3.UP, Color(0.75, 0.66, 0.48, 0.43), Vector2.ZERO)
		_vertex(surface, rim[(index + 1) % rim.size()], Vector3.UP, Color(0.81, 0.73, 0.55, 0.0), Vector2.ZERO)
		_vertex(surface, rim[index], Vector3.UP, Color(0.81, 0.73, 0.55, 0.0), Vector2.ZERO)
	surface.index()
	return surface.commit()


func _grass_tuft(variant: int, material: Material) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for blade in 16:
		var angle := (blade + _rng.randf()) * TAU / 16.0
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var width := Vector3(-outward.z, 0.0, outward.x) * _rng.randf_range(0.009, 0.021)
		var base := outward * _rng.randf_range(0.019, 0.134) - Vector3.UP * 0.059
		var height := _rng.randf_range(0.13, 0.43) if variant == 1 else _rng.randf_range(0.12, 0.34)
		var lean := _rng.randf_range(0.05, 0.24)
		var middle := base + outward * (lean * 0.29) + Vector3.UP * (height * 0.64)
		var tip := base + outward * lean + Vector3.UP * height
		var normal := (middle - base).cross(width).normalized()
		var shadow := Color("365930").lerp(Color("5e7530"), _rng.randf())
		var sun := Color("82aa43").lerp(Color("c8ba58"), _rng.randf() * (0.95 if variant == 1 else 0.4))
		var mid := shadow.lerp(sun, 0.68)
		_vertex(surface, base - width, normal, shadow, Vector2.ZERO)
		_vertex(surface, middle - width * 0.69, normal, mid, Vector2(0.0, 0.61))
		_vertex(surface, base + width, normal, shadow, Vector2(1.0, 0.0))
		_vertex(surface, base + width, normal, shadow, Vector2(1.0, 0.0))
		_vertex(surface, middle - width * 0.69, normal, mid, Vector2(0.0, 0.61))
		_vertex(surface, middle + width * 0.69, normal, mid, Vector2(1.0, 0.61))
		_vertex(surface, middle - width * 0.69, normal, mid, Vector2(0.0, 0.61))
		_vertex(surface, tip, normal, sun, Vector2(0.5, 1.0))
		_vertex(surface, middle + width * 0.69, normal, mid, Vector2(1.0, 0.61))
		if variant == 2 and blade % 4 == 1:
			for leaf_side: float in [-1.0, 1.0]:
				var stem := middle.lerp(tip, 0.22 if leaf_side > 0.0 else 0.48)
				var leaf_tip := stem + outward * 0.09 + width.normalized() * (0.074 * leaf_side) + Vector3.UP * 0.035
				var leaf_rib := stem.lerp(leaf_tip, 0.52) + Vector3.UP * 0.012
				var blade_edge := outward * 0.026
				_vertex(surface, stem, Vector3.UP, shadow, Vector2(0.5, 0.58))
				_vertex(surface, leaf_rib - blade_edge, Vector3.UP, mid, Vector2(0.0, 0.72))
				_vertex(surface, leaf_tip, Vector3.UP, sun, Vector2(0.5, 0.88))
				_vertex(surface, stem, Vector3.UP, shadow, Vector2(0.5, 0.58))
				_vertex(surface, leaf_tip, Vector3.UP, mid, Vector2(0.5, 0.88))
				_vertex(surface, leaf_rib + blade_edge, Vector3.UP, sun, Vector2(1.0, 0.72))
			for petal in 5:
				var ray := TAU * float(petal) / 5.0
				var rim := tip + Vector3(cos(ray) * 0.048, 0.015, sin(ray) * 0.048)
				var wing := Vector3(-sin(ray) * 0.016, 0.0, cos(ray) * 0.016)
				var gold := Color("efbd44").lerp(Color("ffde72"), _rng.randf())
				_vertex(surface, tip, Vector3.UP, Color("d3a332"), Vector2(0.5, 1.0))
				_vertex(surface, rim - wing, Vector3.UP, gold, Vector2(0.3, 1.0))
				_vertex(surface, rim + wing, Vector3.UP, gold, Vector2(0.7, 1.0))
	surface.index()
	return surface.commit()


func _vertex(surface: SurfaceTool, point: Vector3, normal: Vector3, color: Color, uv: Vector2) -> void:
	surface.set_normal(normal)
	surface.set_color(color)
	surface.set_uv(uv)
	surface.add_vertex(point)
