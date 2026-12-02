extends Node3D

const FOLIAGE := preload("res://scripts/world/shaders/foliage.gdshader")
const SURFACE := preload("res://scripts/world/shaders/roadside_surface.gdshader")
const ROCK := preload("res://scripts/world/shaders/landscape.gdshader")
const ATMOSPHERE := preload("res://scripts/world/atmosphere.gd")
const COURSE := preload("res://scripts/world/course.gd")
const TREE_SHAPES := 8
const STEM_HEIGHTS: Array[float] = [0.0, 3.0, 6.0, 9.0, 14.0, 22.0]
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
const PACE_MARKER_INDEX := DUST_INDEX + 1
const PACE_MARKER_SPACING := 10.0
const PACE_MARKER_HALF_WIDTH := 0.085
const PACE_MARKER_HEIGHT := 1.26
const PACE_MARKER_PAVED_OFFSET := 0.42
const BATCH_LENGTH := 150.0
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
var _course: Node
var _first_station := 0.0
var _last_station := 0.0
var pace_markers: Array[Dictionary] = []
var _pass_features: Array[Vector2] = []


func build(course: Node, landscape: Node, section: int, checkpoint: Callable = Callable()) -> void:
	_course = course
	_first_station = -16.0 if section == 1 else course.stage_start(section)
	_last_station = course.length + 24.0 if section == COURSE.STAGE_COUNT else course.stage_end(section)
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
		_mesh_cache.append(_pace_post())
	_meshes = _mesh_cache

	_rng.seed = 497866 + section * 89
	await _plant_trees(landscape, section, checkpoint)
	await _scatter_stone(landscape, checkpoint)
	await _plant_grass(landscape, checkpoint)
	await _plant_ledge_groves(landscape, checkpoint)
	_place_launch_rocks()
	_place_pace_markers(landscape)
	_pass_features.sort_custom(_station_precedes)
	await _bake_batches(checkpoint)


func pass_side_between(first: float, last: float, lateral: float) -> float:
	var index := _pass_features.bsearch_custom(Vector2(first, 0.0), _station_precedes, false)
	var nearest := 1.12
	var side := 0.0
	while index < _pass_features.size():
		var feature := _pass_features[index]
		if feature.x > last:
			break
		var separation := absf(feature.y - lateral)
		if separation < nearest:
			nearest = separation
			side = signf(feature.y)
		index += 1
	return side


static func _station_precedes(first: Vector2, second: Vector2) -> bool:
	return first.x < second.x


func _plant_trees(landscape: Node, section: int, checkpoint: Callable) -> void:
	var distance := _first_station + 4.5
	var stand := 0
	while distance < _last_station:
		var left: float = _course.wall_at(distance, -1.0)
		var right: float = _course.wall_at(distance, 1.0)
		var wall := maxf(left, right)
		var cliff_hugger := wall > 0.72
		var knife_edge := wall < 0.37
		var frame: Transform3D = _course.frame_at(distance)
		var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
		var sunward := 1.0 if across.dot(ATMOSPHERE.SUN_VECTOR) >= 0.0 else -1.0
		var side := (-1.0 if left > right else 1.0) if cliff_hugger else sunward
		if knife_edge and stand % 5 == 3:
			side = -sunward
		var altitude := COURSE.climate_altitude(frame.origin.y)
		var alpine := smoothstep(2100.0, 3750.0, altitude)
		var coast := 1.0 - smoothstep(140.0, 440.0, altitude)
		if not _open_vista(distance):
			var beyond := _rng.randf_range(1.36, 3.25) if cliff_hugger else _rng.randf_range(0.52, 0.95)
			var yaw_offset := _rng.randf_range(-0.39, 0.39)
			var size := _rng.randf_range(0.78, 1.17) if knife_edge else _rng.randf_range(0.61, 1.25)
			size *= 1.0 - 0.08 * alpine
			var scale := Vector3(size * _rng.randf_range(1.03, 1.28), size * _rng.randf_range(0.84, 1.08), size * _rng.randf_range(0.95, 1.23))
			var variant := (stand * 3 + section) % TREE_SHAPES
			_place_pine(landscape, distance, side, beyond, scale, yaw_offset, variant)
			if cliff_hugger and _rng.randf() < 0.38 * (1.0 - alpine) and not _open_vista(distance + 3.9):
				_place_pine(landscape, distance + 3.9, side, _rng.randf_range(3.71, 5.2), scale * 0.69, yaw_offset + 1.14, 2)
		stand += 1
		if stand % 16 == 0 and checkpoint.is_valid():
			await checkpoint.call()
		var spacing: float
		if cliff_hugger:
			spacing = _rng.randf_range(5.4, 8.4) if stand % 4 <= 2 else _rng.randf_range(10.0, 14.0)
		elif knife_edge:
			spacing = _rng.randf_range(6.8, 10.8) if stand % 5 != 4 else _rng.randf_range(14.0, 19.0)
		else:
			spacing = _rng.randf_range(8.0, 14.0)
		distance += spacing * (1.0 + alpine * 0.28 + coast * 0.25)


func _place_pine(landscape: Node, distance: float, side: float, beyond: float, scale: Vector3, yaw_offset: float, variant: int) -> void:
	var frame: Transform3D = _course.frame_at(distance)
	var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
	var leeward := -1.0 if across.dot(ATMOSPHERE.SUN_VECTOR) >= 0.0 else 1.0
	for attempt in 3:
		var candidate_side := side if attempt == 0 else (-side if attempt == 1 else leeward)
		var depth := beyond if attempt == 0 else (0.68 if attempt == 1 else 1.8)
		if _course.wall_at(distance, candidate_side) < 0.72:
			depth = 0.90 + 0.34 * (0.5 + 0.5 * sin(distance * 0.19 + variant))
		var root: Vector3 = landscape.shoulder_point(distance, candidate_side, depth)
		var inward := -across * candidate_side
		var yaw := atan2(-inward.z, inward.x) + yaw_offset
		var size := scale
		size.y = clampf(size.y, 0.94, 1.08)
		var turning := Basis(Vector3.UP, yaw)
		var placement := Transform3D(Basis(turning.x * size.x, turning.y * size.y, turning.z * size.z), root)
		var footprint := placement * _canopy_bounds[variant]
		var required_height := frame.origin.y + 4.6
		for sample in range(-6, 7):
			var station := distance + sample * 2.0
			var road: Transform3D = _course.frame_at(station)
			var lane: float = _course.half_width_at(station)
			if road.origin.x > footprint.position.x - lane and road.origin.x < footprint.end.x + lane and road.origin.z > footprint.position.z - lane and road.origin.z < footprint.end.z + lane:
				required_height = maxf(required_height, road.origin.y + 3.4)
		var pine_variant := variant
		while pine_variant + TREE_SHAPES < TREE_VARIANTS and root.y + _canopy_bases[pine_variant] * size.y < required_height:
			pine_variant += TREE_SHAPES
		if root.y + _canopy_bases[pine_variant] * size.y < required_height:
			continue
		if not _pine_shades_rock(distance, placement, pine_variant):
			var placed: Variant = _place(pine_variant, distance, root, size, yaw)
			if placed != null:
				var canopy := (frame.affine_inverse() * placement) * _canopy_bounds[pine_variant]
				if canopy.position.y < 7.2:
					var inner := canopy.position.x if candidate_side > 0.0 else -canopy.end.x
					_pass_features.append(Vector2(distance, candidate_side * maxf(0.85, inner)))
			return


func _pine_shades_rock(distance: float, placement: Transform3D, variant: int) -> bool:
	for rock: Dictionary in _course.rocks:
		if float(rock.distance_m) > distance + 42.0:
			break
		if float(rock.distance_m) < distance - 42.0:
			continue
		var frame: Transform3D = _course.frame_at(rock.distance_m)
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


func _open_vista(distance: float) -> bool:
	return _course.is_gate_zone(distance) or _course.is_crest_vista(distance)


func _scatter_stone(landscape: Node, checkpoint: Callable) -> void:
	var distance := _first_station + 1.5
	while distance < _last_station:
		var left: float = _course.wall_at(distance, -1.0)
		var right: float = _course.wall_at(distance, 1.0)
		var wall := maxf(left, right)
		var shelf := wall > 0.73 and _rng.randf() < 0.84
		var side := (-1.0 if left > right else 1.0) if shelf else (1.0 if _rng.randf() > 0.55 else -1.0)
		var clear := _open_vista(distance)
		var size := _rng.randf_range(0.53, 1.22) if not shelf else _rng.randf_range(0.71, 1.77)
		if shelf and _rng.randf() < 0.16:
			size *= 1.28
		if clear:
			size *= 0.34
		var offset := size * 0.87 + _rng.randf_range(0.16, 0.45)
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
			var grit: Vector3 = landscape.shoulder_point(station, shoulder_side, _rng.randf_range(-0.16, 0.06))
			var pebble := _rng.randf_range(0.043, 0.164)
			var gravel := Vector3(1.0, _rng.randf_range(0.49, 0.92), _rng.randf_range(0.65, 1.28)) * pebble
			_place(GRAVEL_INDEX, station, grit, gravel, _rng.randf_range(0.0, TAU))
		var gap := _rng.randf_range(3.1, 7.5) if shelf else _rng.randf_range(5.5, 12.2)
		if shelf and _rng.randf() < 0.31:
			gap = _rng.randf_range(13.0, 25.0)
		distance += gap
		if checkpoint.is_valid():
			await checkpoint.call()


func _plant_grass(landscape: Node, checkpoint: Callable) -> void:
	for side: float in [-1.0, 1.0]:
		var distance := _first_station + _rng.randf()
		while distance < _last_station:
			var paved: float = _course.half_width_at(distance)
			var edge: float = _course.edge_at(distance, side)
			var wall: float = _course.wall_at(distance, side)
			var exposed := wall < 0.37
			var offset := -(edge - paved) * _rng.randf_range(0.08, 0.87)
			var on_shelf := wall > 0.8 and _rng.randf() < 0.38
			if on_shelf:
				offset = _rng.randf_range(0.45, 4.9)
			elif exposed and _rng.randf() < 0.27:
				var shelf_depth := _rng.randf_range(2.71, 3.97) if _rng.randf() < 0.61 else _rng.randf_range(8.73, 10.25)
				var shelf_point: Vector3 = landscape.shoulder_point(distance, side, shelf_depth)
				var shrub := _rng.randf_range(0.65, 1.72)
				_place(SHRUB_INDEX, distance, shelf_point, Vector3(shrub, shrub * _rng.randf_range(0.72, 1.20), shrub), _rng.randf_range(0.0, TAU))
			if not _open_vista(distance) and _rng.randf() < 0.34:
				var shrub_size := _rng.randf_range(1.1, 1.9)
				var shrub_root: Vector3 = landscape.shoulder_point(distance, side, shrub_size * 1.10 + 0.25)
				_place(SHRUB_INDEX, distance, shrub_root, Vector3(shrub_size * 1.20, shrub_size, shrub_size), _rng.randf_range(0.0, TAU))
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
			var spacing := _rng.randf_range(1.23, 3.98) if exposed else _rng.randf_range(0.66, 2.72)
			distance += spacing * (1.0 + smoothstep(2300.0, 3750.0, COURSE.climate_altitude(point.y)) * 0.25)
			if checkpoint.is_valid():
				await checkpoint.call()


func _plant_ledge_groves(landscape: Node, checkpoint: Callable) -> void:
	for side: float in [-1.0, 1.0]:
		var distance := _first_station + _rng.randf_range(0.0, 8.0)
		while distance < _last_station:
			if _course.wall_at(distance, side) < 0.68 and not _open_vista(distance):
				var shelf: Vector2 = [Vector2(3.9, 4.9), Vector2(8.0, 9.8), Vector2(17.4, 19.7), Vector2(27.0, 30.0)][_rng.randi_range(0, 3)]
				var depth := _rng.randf_range(shelf.x, shelf.y)
				var center: Vector3 = landscape.shoulder_point(distance, side, depth)
				var alpine := smoothstep(2300.0, 3750.0, COURSE.climate_altitude(center.y))
				var cluster_size := _rng.randi_range(4, 9) - roundi(alpine * 3.0)
				for sprig in cluster_size:
					var station := distance + _rng.randf_range(-2.7, 2.7)
					var offset := clampf(depth + _rng.randf_range(-0.45, 0.45), shelf.x, shelf.y)
					var root: Vector3 = landscape.shoulder_point(station, side, offset)
					var size := _rng.randf_range(0.77, 1.93)
					if sprig == 0 and depth > 17.0 and root.y > 32.0 and COURSE.climate_altitude(root.y) < 920.0:
						var tree_size := Vector3(size, size * 0.86, size)
						_place(WOODLAND_FIRST + _rng.randi_range(0, WOODLAND_VARIANTS - 1), station, root, tree_size, _rng.randf_range(0.0, TAU))
					elif sprig % 3 != 1:
						_place(SHRUB_INDEX, station, root, Vector3(size, size * _rng.randf_range(0.63, 1.03), size), _rng.randf_range(0.0, TAU))
					else:
						_place(GRASS_FIRST + sprig % 2, station, root, Vector3(size, size * 1.42, size), _rng.randf_range(0.0, TAU))
			distance += _rng.randf_range(6.0, 13.0)
			if checkpoint.is_valid():
				await checkpoint.call()


func _place_launch_rocks() -> void:
	var rock_index := 0
	for rock: Dictionary in _course.rocks:
		var distance: float = rock.distance_m
		if distance < _first_station:
			continue
		if distance >= _last_station:
			break
		var frame: Transform3D = _course.frame_at(distance)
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
			if absf(lateral) < _course.half_width_at(distance - offset.z) - 0.12:
				var grit := _rng.randf_range(0.039, 0.091)
				_place(LAUNCH_FIRST + pebble % LAUNCH_VARIANTS, distance - offset.z, frame * Vector3(lateral, 0.014, offset.z), Vector3(grit, grit * 0.46, grit * _rng.randf_range(0.71, 1.30)), angle, frame.basis)
		rock_index += 1


func _place_pace_markers(landscape: Node) -> void:
	for side: float in [-1.0, 1.0]:
		var phase := 0.0 if side < 0.0 else PACE_MARKER_SPACING * 0.5
		var distance := ceilf((_first_station - phase) / PACE_MARKER_SPACING) * PACE_MARKER_SPACING + phase
		while distance < _last_station:
			if not (_course.is_gate_zone(distance - 0.8) or _course.is_gate_zone(distance + 0.8)):
				var frame: Transform3D = _course.frame_at(distance)
				var edge: float = _course.edge_at(distance, side)
				var paved: float = _course.half_width_at(distance)
				var beyond := maxf(0.09, paved + PACE_MARKER_PAVED_OFFSET - edge)
				var point: Vector3 = landscape.shoulder_point(distance, side, beyond)
				var heading := atan2(frame.basis.z.x, frame.basis.z.z)
				var placement: Variant = _place(PACE_MARKER_INDEX, distance, point, Vector3.ONE, heading)
				if placement != null:
					pace_markers.append({"distance_m": distance, "side": side, "transform": placement})
					_pass_features.append(Vector2(distance, (point - frame.origin).dot(frame.basis.x)))
			distance += PACE_MARKER_SPACING


func _place(mesh_index: int, distance: float, point: Vector3, scale: Vector3, yaw: float, orientation: Basis = Basis.IDENTITY) -> Variant:
	if distance < _first_station or distance >= _last_station:
		return null
	var bounds := _meshes[mesh_index].get_aabb()
	var reach_x := maxf(absf(bounds.position.x), absf(bounds.end.x)) * scale.x
	var reach_z := maxf(absf(bounds.position.z), absf(bounds.end.z)) * scale.z
	var reach := Vector2(reach_x, reach_z).length()
	if _course.is_gate_zone(distance) or _course.is_gate_zone(distance - reach) or _course.is_gate_zone(distance + reach):
		return null
	var turning := orientation * Basis(Vector3.UP, yaw)
	var basis := Basis(turning.x * scale.x, turning.y * scale.y, turning.z * scale.z)
	var placement := Transform3D(basis, point)
	if mesh_index >= ROCK_FIRST and mesh_index < GRASS_FIRST:
		var frame: Transform3D = _course.frame_at(distance)
		var road_bounds := (frame.affine_inverse() * placement) * bounds
		var lane: float = _course.half_width_at(distance) + 0.06
		if road_bounds.position.x < lane and road_bounds.end.x > -lane:
			return null
	if mesh_index == PACE_MARKER_INDEX:
		var frame: Transform3D = _course.frame_at(distance)
		var road_bounds := (frame.affine_inverse() * placement) * bounds
		var side := signf((point - frame.origin).dot(frame.basis.x))
		var inner_edge := road_bounds.position.x if side > 0.0 else -road_bounds.end.x
		var first := distance - road_bounds.end.z
		var last := distance - road_bounds.position.z
		var lane: float = maxf(_course.half_width_at(first), _course.half_width_at(last))
		if inner_edge - lane <= 0.08:
			return null
	var tint := Color(_rng.randf_range(0.88, 1.0), _rng.randf_range(0.91, 1.0), _rng.randf_range(0.85, 1.0))
	var key := Vector2i(mesh_index, floori(distance / BATCH_LENGTH))
	var entries: Array = _placements.get_or_add(key, [])
	entries.append([placement, tint])
	return placement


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
		instance.name = "PaceMarkers_%d" % key.y if key.x == PACE_MARKER_INDEX else "Roadside_%d_%d" % [key.x, key.y]
		instance.multimesh = batch
		instance.extra_cull_margin = 0.25
		if key.x == PACE_MARKER_INDEX:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.visibility_range_end = 225.0
		elif key.x == DUST_INDEX:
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
			instance.visibility_range_end = 600.0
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
	var height: float = [4.6, 5.4, 3.8, 4.9, 4.3, 4.2, 5.1, 3.6][variant] + stem_height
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
	var crown_spread: float = [1.19, 1.04, 1.0, 1.28, 1.07, 1.23, 1.15, 1.26][variant]
	var crown_depth: float = [0.61, 0.49, 0.36, 0.40, 0.76, 0.31, 0.86, 0.46][variant]
	var fill: float = [1.00, 0.86, 0.92, 0.96, 0.88, 0.82, 0.94, 0.91][variant]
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


func _crown_pad(surface: SurfaceTool, center: Vector3, size: Vector3, sides: int = 12) -> void:
	var seed := _rng.randf_range(0.0, TAU)
	var drift := Vector2(cos(seed), sin(seed)) * _rng.randf_range(0.09, 0.29)
	var light := Color("3d7139").lerp(Color("79934b"), _rng.randf() * 0.63)
	var shade := Color("103c2a").lerp(Color("244f2d"), _rng.randf() * 0.72)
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


func _pace_post() -> Mesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.63
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for part: Array in [
		[Vector3(0.0, 0.34, 0.0), Vector3(PACE_MARKER_HALF_WIDTH * 2.0, 0.92, 0.12), Color("eeeadd")],
		[Vector3(0.0, 0.945, 0.0), Vector3(PACE_MARKER_HALF_WIDTH * 2.0, 0.29, 0.12), Color("222d30")],
		[Vector3(0.0, PACE_MARKER_HEIGHT - 0.085, 0.0), Vector3(PACE_MARKER_HALF_WIDTH * 2.0, 0.17, 0.12), Color("eeeadd")],
		[Vector3(0.0, 0.945, 0.064), Vector3(0.103, 0.174, 0.008), Color("ff9b3c")],
		[Vector3(0.0, 0.945, -0.064), Vector3(0.103, 0.174, 0.008), Color("f7ecad")],
	]:
		var box := BoxMesh.new()
		box.size = part[1]
		var arrays := box.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			_vertex(surface, vertices[index] + part[0], normals[index], part[2], uvs[index])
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
