extends Node3D

const COURSE := preload("res://scripts/world/course.gd")
const LAND_SHADER := preload("res://scripts/world/shaders/landscape.gdshader")
const SEA_SHADER := preload("res://scripts/world/shaders/sea.gdshader")
const RIM_COLLISION_MASK := 2
const PROFILE_REACH := 240.0
const CELL_SIZE := 128.0
const NEAR_EXTENT := 640.0
const NEAR_STEP := 9.0
const DISTANT_STEP := 48.0
const GROUND_STEP := 32.0
const GROUND_MIN := Vector2(-4992.0, -15872.0)
const GROUND_MAX := Vector2(5312.0, 4096.0)
const SEA_DEPTH := 180.0
const SEA_MASK_RANGE := 200.0
const SURF_RANGE := 144.0
const SURF_LAND_RANGE := 20.0
const ISLAND_MOUNDS := [
	Vector4(-1830.0, -2980.0, 340.0, 610.0),
	Vector4(-2510.0, -4740.0, 550.0, 980.0),
	Vector4(-1480.0, -7440.0, 385.0, 770.0),
	Vector4(-1050.0, -11640.0, 295.0, 485.0),
	Vector4(-1720.0, -12220.0, 365.0, 540.0),
]
const LIP_BANDS := [
	0.0, 0.19, 0.39, 0.56, 0.82, 1.08, 1.36, 1.67, 1.96, 2.30, 2.62, 4.05,
	4.70, 5.10, 5.52, 6.19, 7.45, 8.65, 9.5, 10.5, 11.5,
]
const EXPOSED_HEIGHT := [
	0.0, -0.14, -0.69, -1.23, -1.39, -2.76, -4.88, -6.82, -7.01, -9.62, -11.3, -11.85,
	-12.7, -14.7, -18.3, -23.8, -29.3, -30.4, -37.0, -46.0, -55.0,
]

var _course: COURSE
var _land_material: ShaderMaterial
var _distant_road_material: StandardMaterial3D
var _coast_noise := FastNoiseLite.new()
var _relief_noise := FastNoiseLite.new()
var _massif_noise := FastNoiseLite.new()
var _rock_noise := FastNoiseLite.new()
var _ridge_centers := PackedVector3Array()
var _ridge_stations := PackedFloat32Array()
var _ridge_depths := PackedFloat32Array()
var _ridge_cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _near_eastings: PackedFloat32Array
var _near_northings: Array[PackedFloat32Array] = []
var _distant_northings: Array[PackedFloat32Array] = []
var _distant_ridge: Array[Node3D] = []
var _near_heights: Dictionary[int, PackedFloat32Array] = {}


func build(course: COURSE, checkpoint: Callable = Callable()) -> void:
	_course = course
	_coast_noise.seed = 7361
	_coast_noise.frequency = 0.0026
	_coast_noise.fractal_octaves = 3
	_relief_noise.seed = 31086
	_relief_noise.frequency = 0.0029
	_relief_noise.fractal_octaves = 3
	_relief_noise.fractal_gain = 0.41
	_massif_noise.seed = 88321
	_massif_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_massif_noise.frequency = 0.0024
	_massif_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_massif_noise.fractal_octaves = 4
	_massif_noise.fractal_gain = 0.40
	_rock_noise.seed = 8521
	_rock_noise.frequency = 0.079
	_rock_noise.fractal_octaves = 3
	_land_material = ShaderMaterial.new()
	_land_material.shader = LAND_SHADER
	_land_material.set_shader_parameter("rock_surface", preload("res://assets/rock_face.res"))
	_distant_road_material = StandardMaterial3D.new()
	_distant_road_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_distant_road_material.albedo_color = Color("42453c")
	_index_ridge()
	_near_eastings = _grid_axis(-NEAR_EXTENT, NEAR_EXTENT, NEAR_STEP)
	var first_z := _course.frame_at(-COURSE.ROLL_IN).origin.z + 120.0
	var end_z := _course.frame_at(_course.length + COURSE.RUNOUT).origin.z - 100.0
	var all_northings := _grid_axis(GROUND_MIN.y, end_z, DISTANT_STEP)
	for section in range(COURSE.STAGE_COUNT, 0, -1):
		var south := end_z if section == COURSE.STAGE_COUNT else _course.frame_at(_course.stage_end(section)).origin.z
		var north := first_z if section == 1 else _course.frame_at(_course.stage_start(section)).origin.z
		var distant := _grid_axis(south, north, DISTANT_STEP)
		_distant_northings.push_front(distant)
		_near_northings.push_front(_grid_axis(south, north, NEAR_STEP))
		all_northings.append_array(distant.slice(1))
	all_northings.append_array(_grid_axis(first_z, GROUND_MAX.y, DISTANT_STEP).slice(1))

	var west := _grid_axis(GROUND_MIN.x, -NEAR_EXTENT, DISTANT_STEP)
	var east := _grid_axis(NEAR_EXTENT, GROUND_MAX.x, DISTANT_STEP)
	await _build_height_band(self, "OuterCoast", west, all_northings, 0, checkpoint)
	await _build_height_band(self, "InlandMountains", east, all_northings, 0, checkpoint)
	await _build_height_band(self, "SouthCoast", _near_eastings, _grid_axis(GROUND_MIN.y, end_z, DISTANT_STEP), 0, checkpoint)
	await _build_height_band(self, "SummitBackcountry", _near_eastings, _grid_axis(first_z, GROUND_MAX.y, DISTANT_STEP), 0, checkpoint)
	for section in range(1, COURSE.STAGE_COUNT + 1):
		var distant := Node3D.new()
		distant.name = "DistantRidge%02d" % section
		add_child(distant)
		_distant_ridge.append(distant)
		await _build_height_band(distant, "Ridge", _near_eastings, _distant_northings[section - 1], 0, checkpoint)
		_build_distant_road(section, distant)
	var mask: ImageTexture = await _build_shore_mask(checkpoint)
	_build_water(mask)


func _build_distant_road(section: int, parent: Node3D) -> void:
	var first := _course.stage_start(section)
	var last := _course.stage_end(section)
	var segments := ceili((last - first) / 12.0)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for row in segments + 1:
		var distance := lerpf(first, last, row / float(segments))
		var frame: Transform3D = _course.frame_at(distance)
		var width: float = _course.half_width_at(distance)
		for side: float in [-1.0, 1.0]:
			var point := frame * Vector3(side * width, 0.0, 0.0)
			point.y = _distant_height_at(point.x, point.z, section) + 0.08
			vertices.append(point)
			normals.append(frame.basis.y)
			colors.append(Color.WHITE)
		if row < segments:
			var vertex := row * 2
			indices.append_array(PackedInt32Array([vertex, vertex + 2, vertex + 1, vertex + 1, vertex + 2, vertex + 3]))
	var road := _add_mesh(parent, "DistantRoad", vertices, normals, colors, indices)
	road.material_override = _distant_road_material


func _distant_height_at(x: float, z: float, section: int) -> float:
	var northings := _distant_northings[section - 1]
	var column := clampi(_near_eastings.bsearch(x, false) - 1, 0, _near_eastings.size() - 2)
	var row := clampi(northings.bsearch(z, false) - 1, 0, northings.size() - 2)
	var west := _near_eastings[column]
	var east := _near_eastings[column + 1]
	var south := northings[row]
	var north := northings[row + 1]
	var u := inverse_lerp(west, east, x)
	var v := inverse_lerp(south, north, z)
	var a := _ground_height(west, south)
	var b := _ground_height(east, south)
	var c := _ground_height(west, north)
	if u + v <= 1.0:
		return a + (b - a) * u + (c - a) * v
	var d := _ground_height(east, north)
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


func build_section(section: int, parent: Node3D, checkpoint: Callable = Callable()) -> void:
	await _build_height_band(parent, "RidgeFoundation", _near_eastings, _near_northings[section - 1], section, checkpoint)
	var first := -COURSE.ROLL_IN if section == 1 else _course.stage_start(section)
	var last := _course.length + COURSE.RUNOUT if section == COURSE.STAGE_COUNT else _course.stage_end(section)
	await _build_ribbon(-1.0, first, last, parent, checkpoint)
	await _build_ribbon(1.0, first, last, parent, checkpoint)
	if section == COURSE.STAGE_COUNT:
		await _build_coastal_apron(parent, checkpoint)
	parent.tree_entered.connect(_set_distant_visible.bind(section, false))
	parent.tree_exiting.connect(_set_distant_visible.bind(section, true))
	if parent.is_inside_tree():
		_set_distant_visible(section, false)


func _set_distant_visible(section: int, visible_ridge: bool) -> void:
	_distant_ridge[section - 1].visible = visible_ridge
	if visible_ridge:
		release_section(section)


func release_section(section: int) -> void:
	_near_heights.erase(section)


func shoulder_point(distance: float, side: float, beyond_edge: float) -> Vector3:
	var frame: Transform3D = _course.frame_at(distance)
	var edge: float = _course.edge_at(distance, side)
	var wall: float = _course.wall_at(distance, side)
	if beyond_edge > LIP_BANDS[-1]:
		var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
		var point := frame.origin + across * (side * (edge + beyond_edge))
		point.y = _ground_surface_at(point.x, point.z)
		return point
	var reach := _rim_reach(frame, distance, side, edge) if beyond_edge > 0.0 else INF
	return _rim_vertex(frame, distance, side, edge, wall, beyond_edge, reach)


func height_at(x: float, z: float) -> float:
	var ground := _ground_surface_at(x, z)
	var ridge := _nearest_ridge(x, z)
	if absf(ridge.z) > LIP_BANDS[-1] + 9.0 or ridge.x < -COURSE.ROLL_IN:
		return ground
	var query := Vector3(x, 0.0, z)
	var distance := _course.project_distance(query, ridge.x)
	var frame := _course.frame_at(distance)
	var difference := query - frame.origin
	difference.y = 0.0
	var forward := Vector3(frame.basis.z.x, 0.0, frame.basis.z.z)
	if absf(difference.dot(forward)) > 0.36:
		return ground
	var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z)
	var lateral := difference.dot(across) / across.length_squared()
	var side := 1.0 if lateral >= 0.0 else -1.0
	var edge := _course.edge_at(distance, side)
	var paved := _course.half_width_at(distance)
	if absf(lateral) <= paved:
		return (frame.origin + frame.basis.x * lateral).y
	var wall := _course.wall_at(distance, side)
	if absf(lateral) <= edge:
		return _rim_vertex(frame, distance, side, edge, wall, absf(lateral) - edge, INF).y
	var reach := _rim_reach(frame, distance, side, edge)
	var past := _rim_vertex(frame, distance, side, edge, wall, 0.0, reach)
	var outward := across.normalized() * side
	for band in range(1, LIP_BANDS.size()):
		var next := _rim_vertex(frame, distance, side, edge, wall, LIP_BANDS[band], reach)
		var inner := (query - past).dot(outward)
		var outer := (query - next).dot(outward)
		if inner * outer <= 0.0 and not is_equal_approx(inner, outer):
			ground = maxf(ground, lerpf(past.y, next.y, inner / (inner - outer)))
		past = next
	return ground


func _index_ridge() -> void:
	var length: float = _course.length
	var segment_count := ceili((length + COURSE.ROLL_IN + COURSE.RUNOUT) / 14.0)
	_ridge_centers.resize(segment_count + 1)
	_ridge_stations.resize(segment_count + 1)
	_ridge_depths.resize(segment_count + 1)
	_ridge_cells.clear()
	for i in segment_count + 1:
		var distance := lerpf(-COURSE.ROLL_IN, length + COURSE.RUNOUT, i / float(segment_count))
		_ridge_centers[i] = _course.frame_at(distance).origin
		_ridge_stations[i] = distance
		_ridge_depths[i] = -_ridge_centers[i].z
	for i in _ridge_centers.size() - 1:
		var a := _ridge_centers[i]
		var b := _ridge_centers[i + 1]
		var left := floori((minf(a.x, b.x) - PROFILE_REACH) / CELL_SIZE)
		var right := floori((maxf(a.x, b.x) + PROFILE_REACH) / CELL_SIZE)
		var top := floori((minf(a.z, b.z) - PROFILE_REACH) / CELL_SIZE)
		var bottom := floori((maxf(a.z, b.z) + PROFILE_REACH) / CELL_SIZE)
		for cz in range(top, bottom + 1):
			for cx in range(left, right + 1):
				var cell := Vector2i(cx, cz)
				if not _ridge_cells.has(cell):
					_ridge_cells[cell] = PackedInt32Array()
				var segments := _ridge_cells[cell]
				segments.append(i)
				_ridge_cells[cell] = segments


func _nearest_ridge(x: float, z: float) -> Vector3:
	var cell := Vector2i(floori(x / CELL_SIZE), floori(z / CELL_SIZE))
	if not _ridge_cells.has(cell):
		return Vector3(INF, 0.0, INF)
	var closest := PROFILE_REACH * PROFILE_REACH
	var station := INF
	var summit := 0.0
	var lateral := 0.0
	for index in _ridge_cells[cell]:
		var a := _ridge_centers[index]
		var b := _ridge_centers[index + 1]
		var dx := b.x - a.x
		var dz := b.z - a.z
		var length_squared := dx * dx + dz * dz
		if length_squared < 0.0001:
			continue
		var u := clampf(((x - a.x) * dx + (z - a.z) * dz) / length_squared, 0.0, 1.0)
		var px := x - (a.x + dx * u)
		var pz := z - (a.z + dz * u)
		var distance_squared := px * px + pz * pz
		if distance_squared < closest:
			closest = distance_squared
			summit = lerpf(a.y, b.y, u)
			lateral = -px * dz + pz * dx
			station = lerpf(_ridge_stations[index], _ridge_stations[index + 1], u)
	return Vector3(station, summit, sqrt(closest) * (-1.0 if lateral < 0.0 else 1.0))


func _ground_height(x: float, z: float) -> float:
	var depth := -z
	var sample := clampi(_ridge_depths.bsearch(depth, false) - 1, 0, _ridge_depths.size() - 2)
	var blend := clampf(inverse_lerp(_ridge_depths[sample], _ridge_depths[sample + 1], depth), 0.0, 1.0)
	var axis := _ridge_centers[sample].lerp(_ridge_centers[sample + 1], blend)
	var coast_warp := _coast_noise.get_noise_2d(x, z)
	var relief := _relief_noise.get_noise_2d(x, z)
	var fault := _massif_noise.get_noise_2d(x * 0.52 + relief * 64.0, z * 0.58 + coast_warp * 71.0)
	var shore := -1060.0 + 200.0 * sin(z * 0.00098) + 103.0 * sin(z * 0.0043)
	shore += 840.0 * smoothstep(9400.0, 11550.0, depth) + coast_warp * 122.0
	var inland := x - shore
	var continental := smoothstep(-360.0, 290.0, inland)
	var tail := 1.0 - smoothstep(_ridge_depths[-1], _ridge_depths[-1] + 550.0, depth)
	var span := x - axis.x * 0.36
	var crest_line := 1280.0 + 475.0 * sin(z * 0.00073 + 0.8)
	var interior := exp(-pow((x - crest_line) / 1600.0, 2.0))
	var serration := 0.88 + fault * 0.19 + 0.16 * sin(z * 0.0016 + 0.4)
	var inland_peak := maxf(75.0, axis.y * 0.78 + 105.0) * interior * serration
	var foothill := maxf(0.0, axis.y * 0.83 - 180.0) * exp(-pow(span / 1550.0, 2.0))
	var valley := exp(-pow((x - axis.x - 385.0 - sin(z * 0.0012) * 155.0) / 225.0, 2.0))
	foothill *= 1.0 - valley * 0.58
	var height := -148.0 + 205.0 * continental + 68.0 * smoothstep(240.0, 3200.0, inland)
	height += (maxf(inland_peak, foothill) + relief * (24.0 + axis.y * 0.010)) * continental * tail

	var lateral_span := maxf(0.0, absf(x - axis.x) - 8.0)
	var drop := (axis.y * 0.57 + 155.0) * (1.0 - exp(-pow(lateral_span / 485.0, 1.28)))
	var mountain := axis.y - 26.0 - drop + relief * 22.0
	var mountain_weight := continental * tail * (1.0 - smoothstep(780.0, 2650.0, lateral_span))
	height = maxf(height, lerpf(-148.0, mountain, mountain_weight))

	var island := 0.0
	for p: Vector4 in ISLAND_MOUNDS:
		var radius := Vector2((x - p.x - coast_warp * 84.0) / p.z, (z - p.y - relief * 92.0) / p.w)
		island = maxf(island, exp(-2.55 * radius.length_squared()) * (265.0 + minf(230.0, p.z * 0.50)))
	height += island * (1.0 - continental * 0.80)
	var inland_fade := smoothstep(GROUND_MAX.x - 1600.0, GROUND_MAX.x - DISTANT_STEP, x)
	var north_fade := smoothstep(GROUND_MAX.y - 1600.0, GROUND_MAX.y - DISTANT_STEP, z)
	var south_fade := smoothstep(-GROUND_MIN.y - 1600.0, -GROUND_MIN.y - DISTANT_STEP, depth)
	height = lerpf(height, -SEA_DEPTH, maxf(inland_fade, maxf(north_fade, south_fade)))

	var ridge := _nearest_ridge(x, z)
	if not is_finite(ridge.x):
		return height
	var lateral := absf(ridge.z)
	var shoulder := maxf(0.0, lateral - 7.0)
	var rolloff := 17.0 + 3.9 * shoulder / (1.0 + 0.004 * shoulder)
	var grains := _rock_noise.get_noise_2d(x * 0.54 + 91.0, z * 0.54 - 31.0)
	var spine := ridge.y - rolloff + (grains * 6.4 + relief * 17.0) * smoothstep(8.0, 72.0, lateral)
	var wall := _course.wall_at(ridge.x, signf(ridge.z))
	var wall_weight := wall * smoothstep(8.0, 17.0, lateral) * (1.0 - smoothstep(35.0, 90.0, lateral))
	var wall_crown := ridge.y + 25.0 + grains * 9.0 - maxf(0.0, lateral - 23.0) * 2.4
	spine = lerpf(spine, wall_crown, wall_weight)
	var beyond_finish := smoothstep(_ridge_depths[-1], _ridge_depths[-1] + 125.0, depth)
	var ridge_weight := (1.0 - smoothstep(115.0, PROFILE_REACH, lateral)) * (1.0 - beyond_finish)
	height = lerpf(height, maxf(height, spine), ridge_weight)
	var clearance := ridge.y - 23.0 + 48.0 * smoothstep(9.0, 55.0, lateral)
	return minf(height, clearance)


func _ground_surface_at(x: float, z: float) -> float:
	if absf(x) <= NEAR_EXTENT:
		for section in range(1, COURSE.STAGE_COUNT + 1):
			var northings := _near_northings[section - 1]
			if z < northings[0] or z > northings[-1]:
				continue
			var column := clampi(_near_eastings.bsearch(x, false) - 1, 0, _near_eastings.size() - 2)
			var row := clampi(northings.bsearch(z, false) - 1, 0, northings.size() - 2)
			var u := inverse_lerp(_near_eastings[column], _near_eastings[column + 1], x)
			var v := inverse_lerp(northings[row], northings[row + 1], z)
			var a := _near_height(section, column, row)
			var east := _near_height(section, column + 1, row)
			var north := _near_height(section, column, row + 1)
			if u + v <= 1.0:
				return a + (east - a) * u + (north - a) * v
			var end := _near_height(section, column + 1, row + 1)
			return end + (north - end) * (1.0 - u) + (east - end) * (1.0 - v)
	return _ground_height(x, z)


func _near_height(section: int, column: int, row: int) -> float:
	if _near_heights.has(section):
		return _near_heights[section][row * _near_eastings.size() + column]
	return _band_height(_near_eastings[column], _near_northings[section - 1][row], section)


func _grid_axis(first: float, last: float, step: float) -> PackedFloat32Array:
	var count := ceili((last - first) / step)
	var axis := PackedFloat32Array()
	axis.resize(count + 1)
	for i in range(count + 1):
		axis[i] = lerpf(first, last, i / float(count))
	return axis


func _band_height(x: float, z: float, section: int) -> float:
	var height := _ground_height(x, z)
	if section == 0 or absf(x) < NEAR_EXTENT - 35.0:
		return height
	var distant := _distant_northings[section - 1]
	var row := clampi(distant.bsearch(z, false) - 1, 0, distant.size() - 2)
	var u := inverse_lerp(distant[row], distant[row + 1], z)
	var edge := lerpf(_ground_height(x, distant[row]), _ground_height(x, distant[row + 1]), u)
	return lerpf(height, edge, smoothstep(NEAR_EXTENT - 35.0, NEAR_EXTENT, absf(x)))


func _boundary_normal(x: float, z: float) -> Vector3:
	var dx := _ground_height(x - 2.0, z) - _ground_height(x + 2.0, z)
	var dz := _ground_height(x, z - 2.0) - _ground_height(x, z + 2.0)
	return Vector3(dx, 4.0, dz).normalized()


func _build_height_band(parent: Node3D, mesh_name: String, eastings: PackedFloat32Array, northings: PackedFloat32Array, section: int, checkpoint: Callable) -> void:
	var columns := eastings.size()
	var rows := northings.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var heights := PackedFloat32Array()
	vertices.resize(rows * columns)
	normals.resize(vertices.size())
	colors.resize(vertices.size())
	heights.resize(vertices.size())
	for row in rows:
		var z := northings[row]
		for column in columns:
			var x := eastings[column]
			var index := row * columns + column
			var y := _band_height(x, z, section)
			heights[index] = y
			vertices[index] = Vector3(x, y, z)
			var dirt := _coast_noise.get_noise_2d(x + 54.0, z + 65.0) * 0.5 + 0.5
			var altitude := COURSE.climate_altitude(y)
			var alpine := smoothstep(2800.0, 3900.0, altitude) * 0.12
			var woods := smoothstep(12.0, 150.0, altitude) * (1.0 - smoothstep(2200.0, 4050.0, altitude)) * smoothstep(40.0, 440.0, absf(x))
			colors[index] = Color(alpine, 0.0, dirt, woods)
		if checkpoint.is_valid():
			await checkpoint.call()
	if section > 0:
		_near_heights[section] = heights
	for row in rows:
		for column in columns:
			var index := row * columns + column
			if row == 0 or row == rows - 1 or is_equal_approx(absf(eastings[column]), NEAR_EXTENT):
				normals[index] = _boundary_normal(eastings[column], northings[row])
				continue
			var west := vertices[row * columns + maxi(column - 1, 0)]
			var east := vertices[row * columns + mini(column + 1, columns - 1)]
			var south := vertices[maxi(row - 1, 0) * columns + column]
			var north := vertices[mini(row + 1, rows - 1) * columns + column]
			normals[index] = (north - south).cross(east - west).normalized()
		if row % 4 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	for start in range(0, rows - 1, 18):
		var end := mini(start + 18, rows - 1)
		var indices := PackedInt32Array()
		indices.resize((end - start) * (columns - 1) * 6)
		var cursor := 0
		for row in end - start:
			for column in columns - 1:
				var index := row * columns + column
				var ahead := index + columns
				indices[cursor] = index
				indices[cursor + 1] = index + 1
				indices[cursor + 2] = ahead
				indices[cursor + 3] = index + 1
				indices[cursor + 4] = ahead + 1
				indices[cursor + 5] = ahead
				cursor += 6
		var first := start * columns
		var last := (end + 1) * columns
		var tile := _add_mesh(parent, "%s%03d" % [mesh_name, start], vertices.slice(first, last), normals.slice(first, last), colors.slice(first, last), indices)
		if section > 0:
			_add_contact(tile)
		if checkpoint.is_valid():
			await checkpoint.call()


func _add_contact(instance: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.name = "CliffContact"
	body.collision_layer = RIM_COLLISION_MASK
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = instance.mesh.create_trimesh_shape()
	body.add_child(collision)
	instance.add_child(body)


func _build_shore_mask(checkpoint: Callable) -> ImageTexture:
	var columns := roundi((GROUND_MAX.x - GROUND_MIN.x) / GROUND_STEP) + 1
	var rows := roundi((GROUND_MAX.y - GROUND_MIN.y) / GROUND_STEP) + 1
	var heights := PackedFloat32Array()
	heights.resize(columns * rows)
	for row in rows:
		for column in columns:
			var world_x := GROUND_MIN.x + column * GROUND_STEP
			var world_z := GROUND_MIN.y + row * GROUND_STEP
			heights[row * columns + column] = _ground_height(world_x, world_z) - 0.13
		if row % 4 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	return await _shore_mask(heights, columns, rows, checkpoint)


func _rim_reach(frame: Transform3D, distance: float, side: float, edge: float) -> float:
	var before := _course.frame_at(distance - 6.5).basis.x
	var after := _course.frame_at(distance + 6.5).basis.x
	var forward := Vector3(-frame.basis.z.x, 0.0, -frame.basis.z.z).normalized()
	var convergence := -side * (after - before).dot(forward) / 13.0
	return maxf(2.0, 0.74 / maxf(0.001, convergence) - edge)


func _rim_vertex(frame: Transform3D, distance: float, side: float, edge: float, wall: float, beyond: float, reach: float) -> Vector3:
	var across := edge + beyond
	var bevel := (0.44 if side > 0.0 else 0.082) * (1.0 - smoothstep(0.0, 0.37, wall))
	if beyond <= 0.0:
		var paved_edge: float = _course.half_width_at(distance)
		var shoulder := edge - paved_edge
		var scrape := clampf((beyond + shoulder) / maxf(shoulder, 0.04), 0.0, 1.0)
		var rumple := _rock_noise.get_noise_2d(distance * 0.85, side * 71.0)
		var drop := bevel * smoothstep(0.19, 1.0, scrape) + rumple * 0.064 * sin(scrape * PI)
		return frame.origin + frame.basis.x * side * across - Vector3.UP * drop

	var index := clampi(LIP_BANDS.bsearch(beyond), 1, LIP_BANDS.size() - 1)
	var blend := inverse_lerp(LIP_BANDS[index - 1], LIP_BANDS[index], beyond)
	var exposed := lerpf(EXPOSED_HEIGHT[index - 1], EXPOSED_HEIGHT[index], blend)
	var raised := beyond * 0.27 + 5.0 * smoothstep(4.25, 8.9, beyond)
	raised += 7.0 * smoothstep(9.2, 15.1, beyond) + 8.0 * smoothstep(16.4, 26.0, beyond)
	var buttress := _rock_noise.get_noise_3d(distance * 0.51, exposed * 0.72, side * 143.0)
	var joint := _rock_noise.get_noise_3d(distance * 1.13, exposed * 1.18, side * 61.0)
	var weathering := smoothstep(0.22, 5.0, beyond)
	var relief := (buttress * (2.5 + beyond * 0.18) + joint * (0.55 + beyond * 0.025)) * weathering * (1.0 - wall * 0.65)
	var fracture := _rock_noise.get_noise_3d(distance * 0.82, exposed * 1.6, side * 117.0)
	relief += fracture * 1.65 * smoothstep(1.0, 7.0, beyond) * (1.0 - wall * 0.73)
	var flank := smoothstep(55.0, 475.0, frame.origin.y)
	exposed *= lerpf(0.59, 1.12, flank)
	if side > 0.0:
		exposed -= 8.9 * smoothstep(0.35, 4.7, beyond) + 11.0 * smoothstep(5.0, 16.5, beyond)
	raised *= 0.93 + 0.21 * sin(distance * 0.019) + 0.09 * sin(distance * 0.061)
	var banked_edge := frame.origin + frame.basis.x * (side * edge) - Vector3.UP * bevel
	var horizontal := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
	var ledges := 0.14 * smoothstep(0.39, 0.82, beyond) * (1.0 - smoothstep(0.82, 1.36, beyond))
	ledges += 0.27 * smoothstep(1.24, 1.96, beyond) * (1.0 - smoothstep(1.96, 2.62, beyond))
	ledges += 0.66 * smoothstep(1.8, 4.05, beyond) * (1.0 - smoothstep(4.05, 7.5, beyond))
	ledges += 1.06 * smoothstep(7.3, 10.4, beyond) * (1.0 - smoothstep(10.4, 14.0, beyond))
	var offset := beyond * (1.0 + buttress * 0.12) + (ledges * (0.85 + joint * 0.52) + joint * 0.31 * weathering) * (1.0 - wall)
	offset += fracture * 0.79 * smoothstep(1.5, 9.0, beyond) * (1.0 - wall * 0.81)
	if side < 0.0:
		var reveal := _course.bay_crest_fallaway_at(distance)
		var overhang := smoothstep(0.35, 3.55, beyond) * (1.0 - smoothstep(13.0, 24.9, beyond))
		offset = maxf(beyond * 0.10, offset * (1.0 - 0.70 * reveal) - 2.18 * overhang * reveal)
	var knee := reach * 0.58
	if offset > knee:
		offset = reach - (reach - knee) * exp((knee - offset) / (reach - knee))
	var point := banked_edge + horizontal * (side * offset) + Vector3.UP * (lerpf(exposed, raised, wall) + relief)
	if beyond >= 7.45:
		var seam_y := _ground_surface_at(point.x, point.z) - 0.12
		point.y = lerpf(point.y, seam_y, smoothstep(7.45, LIP_BANDS[-1], beyond))
	if beyond >= 0.39:
		var nearest := _nearest_ridge(point.x, point.z)
		if absf(nearest.x - distance) > 8.0 and absf(nearest.z) < _course.edge_at(nearest.x, signf(nearest.z)) + 0.9:
			var station := _course.project_distance(point, nearest.x)
			var road := _course.frame_at(station)
			var road_across := Vector3(road.basis.x.x, 0.0, road.basis.x.z)
			var lateral := (point - road.origin).dot(road_across) / road_across.length_squared()
			point.y = minf(point.y, (road * Vector3(lateral, 0.0, 0.0)).y - 0.12)
	return point


func _cliff_bands() -> PackedFloat32Array:
	var bands := PackedFloat32Array([0.0])
	for band in range(1, LIP_BANDS.size()):
		var height_span: float = absf(EXPOSED_HEIGHT[band] - EXPOSED_HEIGHT[band - 1])
		var subdivisions := maxi(1, ceili(height_span / 2.8))
		if band >= LIP_BANDS.size() - 3:
			subdivisions = maxi(subdivisions, 5)
		for step in range(1, subdivisions + 1):
			bands.append(lerpf(LIP_BANDS[band - 1], LIP_BANDS[band], step / float(subdivisions)))
	return bands


func _rim_band_point(distance: float, side: float, column: int, bands: PackedFloat32Array) -> Vector3:
	var frame := _course.frame_at(distance)
	var edge := _course.edge_at(distance, side)
	var shoulder := edge - _course.half_width_at(distance)
	var beyond := -shoulder - 0.082 if column == 0 else -shoulder * 0.56
	if column >= 2:
		beyond = bands[column - 2]
	return _rim_vertex(frame, distance, side, edge, _course.wall_at(distance, side), beyond, _rim_reach(frame, distance, side, edge))


func _build_ribbon(side: float, first: float, last: float, parent: Node3D, checkpoint: Callable) -> void:
	var rows := ceili((last - first) / 1.55) + 1
	var bands := _cliff_bands()
	var columns := bands.size() + 2
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(rows * columns)
	normals.resize(rows * columns)
	colors.resize(rows * columns)
	for row in rows:
		var distance := lerpf(first, last, row / float(rows - 1))
		var frame: Transform3D = _course.frame_at(distance)
		var edge: float = _course.edge_at(distance, side)
		var shoulder: float = edge - _course.half_width_at(distance)
		var wall := _course.wall_at(distance, side)
		var reach := _rim_reach(frame, distance, side, edge)
		for column in columns:
			var beyond := -shoulder - 0.082 if column == 0 else -shoulder * 0.56
			if column >= 2:
				beyond = bands[column - 2]
			var point := _rim_vertex(frame, distance, side, edge, wall, beyond, reach)
			if column == 0:
				point.y -= 0.022
			var layer_noise := _rock_noise.get_noise_2d(distance * 0.38, side * 13.0 + beyond)
			var rock_lip := smoothstep(-shoulder, 0.48, beyond)
			var bare := 0.78 if side > 0.0 else 0.42
			var ridge_rock := lerpf(lerpf(bare, 0.99, rock_lip), smoothstep(0.2, 9.0, beyond) * 0.55, wall)
			var verge := (1.0 - smoothstep(-shoulder * 0.70, 0.54, beyond)) * (0.49 + 0.27 * layer_noise)
			var dirt := verge * lerpf(0.37 if side > 0.0 else 0.85, 1.21, wall)
			var index := row * columns + column
			vertices[index] = point
			colors[index] = Color(ridge_rock, dirt, layer_noise * 0.5 + 0.5, 0.0)
		if row % 8 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	for row in rows:
		for column in columns:
			var index := row * columns + column
			var outward := vertices[row * columns + mini(column + 1, columns - 1)] - vertices[row * columns + maxi(0, column - 1)]
			var span := 1 if column < 4 else 2
			var along := vertices[mini(row + span, rows - 1) * columns + column] - vertices[maxi(0, row - span) * columns + column]
			if (row == 0 and first > 0.0) or (row == rows - 1 and last < _course.length):
				var station := first if row == 0 else last
				along = _rim_band_point(station + 1.0, side, column, bands) - _rim_band_point(station - 1.0, side, column, bands)
			normals[index] = (outward.cross(along) * side).normalized()
			if column >= 2 and bands[column - 2] >= 8.65:
				var point := vertices[index]
				var dx := _ground_surface_at(point.x - 0.5, point.z) - _ground_surface_at(point.x + 0.5, point.z)
				var dz := _ground_surface_at(point.x, point.z - 0.5) - _ground_surface_at(point.x, point.z + 0.5)
				var terrain_normal := Vector3(dx, 1.0, dz).normalized()
				normals[index] = normals[index].lerp(terrain_normal, smoothstep(8.65, LIP_BANDS[-1], bands[column - 2])).normalized()
		if row % 8 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	var rim := Node3D.new()
	rim.name = "LeftRim" if side < 0.0 else "RightRim"
	parent.add_child(rim)
	for start in range(0, rows - 1, 48):
		var chunk_rows := mini(49, rows - start)
		var indices := PackedInt32Array()
		indices.resize((chunk_rows - 1) * (columns - 1) * 6)
		var cursor := 0
		for row in chunk_rows - 1:
			for column in columns - 1:
				var index := row * columns + column
				var ahead := index + columns
				var outer := index + 1
				if side > 0.0:
					indices[cursor] = index
					indices[cursor + 1] = ahead
					indices[cursor + 2] = outer
					indices[cursor + 3] = outer
					indices[cursor + 4] = ahead
					indices[cursor + 5] = ahead + 1
				else:
					indices[cursor] = index
					indices[cursor + 1] = outer
					indices[cursor + 2] = ahead
					indices[cursor + 3] = outer
					indices[cursor + 4] = ahead + 1
					indices[cursor + 5] = ahead
				cursor += 6
			if row % 16 == 0 and checkpoint.is_valid():
				await checkpoint.call()
		var first_vertex := start * columns
		var end_vertex := (start + chunk_rows) * columns
		var chunk := _add_mesh(rim, "Cliff%03d" % start, vertices.slice(first_vertex, end_vertex), normals.slice(first_vertex, end_vertex), colors.slice(first_vertex, end_vertex), indices)
		var middle_station := lerpf(first, last, (start + (chunk_rows - 1) * 0.5) / (rows - 1))
		if _course.wall_at(middle_station, side) > 0.65:
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_add_contact(chunk)
		if checkpoint.is_valid():
			await checkpoint.call()


func _build_coastal_apron(parent: Node3D, checkpoint: Callable) -> void:
	var distance := _course.length + COURSE.RUNOUT
	var frame := _course.frame_at(distance)
	var forward := Vector3(-frame.basis.z.x, 0.0, -frame.basis.z.z).normalized()
	var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
	var bands := _cliff_bands()
	var back := PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		var edge := _course.edge_at(distance, side)
		var shoulder := edge - _course.half_width_at(distance)
		var wall := 0.0
		var reach := _rim_reach(frame, distance, side, edge)
		var profile := bands.duplicate()
		profile.insert(0, -shoulder * 0.56)
		profile.insert(0, -shoulder - 0.082)
		if side < 0.0:
			profile.reverse()
		else:
			back.append(frame.origin - Vector3.UP * 0.04)
		for beyond in profile:
			var point := _rim_vertex(frame, distance, side, edge, wall, beyond, reach)
			point.y -= 0.04
			back.append(point)
	var columns := back.size()
	var rows := 43
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(rows * columns)
	normals.resize(vertices.size())
	colors.resize(vertices.size())
	indices.resize((rows - 1) * (columns - 1) * 6)
	var left_extent := absf((back[0] - frame.origin).dot(across))
	var right_extent := absf((back[-1] - frame.origin).dot(across))
	for row in rows:
		var ahead := float(row)
		for column in columns:
			var origin := back[column]
			var lateral := (origin - frame.origin).dot(across)
			var erosion := sin(ahead * 0.19 + lateral * 0.43) * 0.08 + sin(ahead * 0.47 - lateral * 0.31) * 0.045
			var width_scale := 1.0 + erosion * smoothstep(0.0, 6.0, ahead)
			var drift := (sin(ahead * 0.095) * 1.8 - smoothstep(5.0, 35.0, ahead) * 2.8) * smoothstep(0.0, 8.0, ahead)
			var point := origin + forward * ahead + across * (lateral * (width_scale - 1.0) + drift)
			var edge_extent := left_extent if lateral < 0.0 else right_extent
			var ground := _ground_surface_at(point.x, point.z)
			var original_ground := _ground_surface_at(origin.x, origin.z)
			var width := _course.half_width_at(distance) + 0.35 + smoothstep(0.0, 8.0, ahead) * 2.2 * (1.0 - smoothstep(16.0, 37.0, ahead))
			var falloff := pow(maxf(0.0, absf(lateral) - width), 1.25) * 2.3
			var weathering := _rock_noise.get_noise_2d(point.x * 2.1, point.z * 2.1) * 0.55 * smoothstep(0.0, 6.0, ahead)
			var crown := minf(frame.origin.y - 0.04, maxf(ground, frame.origin.y - ahead * 0.65 - ahead * ahead * 0.010 - falloff + weathering - 0.04))
			var width_weight := 1.0 - smoothstep(maxf(0.0, edge_extent - 3.0), edge_extent, absf(lateral))
			var weight := width_weight * (1.0 - smoothstep(2.0, 34.0, ahead))
			var apron := lerpf(ground - 0.04, crown, weight)
			point.y = lerpf(ground + origin.y - original_ground, apron, smoothstep(0.0, 4.0, ahead))
			var index := row * columns + column
			vertices[index] = point
			var gravel := (1.0 - smoothstep(9.0, 30.0, ahead)) * (1.0 - smoothstep(width - 0.5, width + 2.0, absf(lateral)))
			colors[index] = Color(lerpf(0.75, 0.18, smoothstep(15.0, 42.0, ahead)), gravel * 0.81, 0.47 + weathering * 0.23, 0.0)
		if row % 4 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	var cursor := 0
	for row in rows:
		for column in columns:
			var index := row * columns + column
			var across_step := vertices[row * columns + mini(column + 1, columns - 1)] - vertices[row * columns + maxi(0, column - 1)]
			var along := vertices[mini(row + 1, rows - 1) * columns + column] - vertices[maxi(0, row - 1) * columns + column]
			normals[index] = across_step.cross(along).normalized()
			if row == rows - 1 or column == columns - 1:
				continue
			var next := index + columns
			indices[cursor] = index
			indices[cursor + 1] = next
			indices[cursor + 2] = index + 1
			indices[cursor + 3] = index + 1
			indices[cursor + 4] = next
			indices[cursor + 5] = next + 1
			cursor += 6
		if row % 4 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	var apron := _add_mesh(parent, "CoastalApron", vertices, normals, colors, indices)
	_add_contact(apron)


func _shore_mask(heights: PackedFloat32Array, columns: int, rows: int, checkpoint: Callable) -> ImageTexture:
	var distances := PackedFloat32Array()
	distances.resize(heights.size())
	distances.fill(SURF_RANGE)
	for row in rows:
		for column in columns:
			var index := row * columns + column
			var height := heights[index]
			if column + 1 < columns and (height >= 0.0) != (heights[index + 1] >= 0.0):
				var gap := GROUND_STEP * height / (height - heights[index + 1])
				distances[index] = minf(distances[index], gap)
				distances[index + 1] = minf(distances[index + 1], GROUND_STEP - gap)
			if row + 1 < rows and (height >= 0.0) != (heights[index + columns] >= 0.0):
				var gap := GROUND_STEP * height / (height - heights[index + columns])
				distances[index] = minf(distances[index], gap)
				distances[index + columns] = minf(distances[index + columns], GROUND_STEP - gap)
		if row % 8 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	var diagonal := GROUND_STEP * sqrt(2.0)
	for direction: int in [1, -1]:
		for row_index in rows:
			var row := row_index if direction > 0 else rows - 1 - row_index
			for column_index in columns:
				var column := column_index if direction > 0 else columns - 1 - column_index
				var index := row * columns + column
				var nearest := distances[index]
				if column_index > 0:
					nearest = minf(nearest, distances[index - direction] + GROUND_STEP)
				if row_index > 0:
					var previous := index - direction * columns
					nearest = minf(nearest, distances[previous] + GROUND_STEP)
					if column > 0:
						nearest = minf(nearest, distances[previous - 1] + diagonal)
					if column < columns - 1:
						nearest = minf(nearest, distances[previous + 1] + diagonal)
				distances[index] = nearest
			if row_index % 8 == 0 and checkpoint.is_valid():
				await checkpoint.call()
	var mask := PackedByteArray()
	mask.resize(heights.size() * 2)
	for i in heights.size():
		var distance := distances[i] if heights[i] < 0.0 else -distances[i]
		mask[i * 2] = roundi(clampf((heights[i] + SEA_DEPTH) / SEA_MASK_RANGE, 0.0, 1.0) * 255.0)
		mask[i * 2 + 1] = roundi(clampf((distance + SURF_LAND_RANGE) / (SURF_RANGE + SURF_LAND_RANGE), 0.0, 1.0) * 255.0)
		if i % 4096 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	return ImageTexture.create_from_image(Image.create_from_data(columns, rows, false, Image.FORMAT_RG8, mask))


func _add_mesh(parent: Node3D, mesh_name: String, vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _land_material)
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _build_water(depth_mask: ImageTexture) -> void:
	var water_material := ShaderMaterial.new()
	water_material.shader = SEA_SHADER
	water_material.set_shader_parameter("depth_mask", depth_mask)
	water_material.set_shader_parameter("mask_origin", GROUND_MIN - Vector2.ONE * GROUND_STEP * 0.5)
	water_material.set_shader_parameter("mask_extent", GROUND_MAX - GROUND_MIN + Vector2.ONE * GROUND_STEP)
	water_material.set_shader_parameter("surf_range", SURF_RANGE)
	water_material.set_shader_parameter("surf_land_range", SURF_LAND_RANGE)
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(45000.0, 45000.0)
	water_plane.material = water_material
	var ocean := MeshInstance3D.new()
	ocean.name = "CoastalWaters"
	ocean.mesh = water_plane
	ocean.position = Vector3(0.0, 0.13, (GROUND_MIN.y + GROUND_MAX.y) * 0.5)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
