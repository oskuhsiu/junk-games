extends Node3D

const COURSE := preload("res://scripts/world/course.gd")
const LAND_SHADER := preload("res://scripts/world/shaders/landscape.gdshader")
const SEA_SHADER := preload("res://scripts/world/shaders/sea.gdshader")
const ROAD_SHADER := preload("res://scripts/world/shaders/asphalt.gdshader")
const RIM_COLLISION_MASK := 2
const PROFILE_REACH := 270.0
const CELL_SIZE := 128.0
const GROUND_STEP := 16.0
const PATCH_STEP := 4.0
const GROUND_MIN := Vector2(-3184.0, -4560.0)
const GROUND_MAX := Vector2(3328.0, 1568.0)
const SEA_DEPTH := 180.0
const SEA_MASK_RANGE := 200.0
const SURF_RANGE := 144.0
const SURF_LAND_RANGE := 20.0
const RIDE_PATCH := Rect2(Vector2(-640.0, -2080.0), Vector2(1152.0, 2208.0))
const LIP_BANDS := [
	0.0, 0.19, 0.39, 0.56, 0.82, 1.08, 1.36, 1.67, 1.96, 2.30, 2.62, 4.05,
	4.70, 5.10, 5.52, 6.19, 7.45, 8.65, 9.5, 10.5, 11.5,
]
const EXPOSED_HEIGHT := [
	0.0, -0.14, -0.69, -1.23, -1.39, -2.76, -4.88, -6.82, -7.01, -9.62, -11.3, -11.85,
	-12.7, -14.7, -18.3, -23.8, -29.3, -30.4, -37.0, -46.0, -55.0,
]
const GORGE_ROAD: Array[Vector2] = [
	Vector2(618, -490), Vector2(542, -620), Vector2(393, -700), Vector2(337, -796),
	Vector2(411, -882), Vector2(558, -958), Vector2(609, -1008), Vector2(562, -1050),
	Vector2(429, -1100), Vector2(329, -1171), Vector2(362, -1241), Vector2(541, -1302),
	Vector2(704, -1349), Vector2(775, -1390), Vector2(731, -1438), Vector2(600, -1467),
	Vector2(591, -1520), Vector2(677, -1565), Vector2(811, -1611), Vector2(820, -1680),
	Vector2(741, -1738), Vector2(652, -1765), Vector2(603, -1823), Vector2(628, -1920),
]
const HEADLAND_ROAD: Array[Vector2] = [
	Vector2(-414, -1574), Vector2(-448, -1592), Vector2(-466, -1621), Vector2(-445, -1645),
	Vector2(-412, -1651), Vector2(-395, -1668), Vector2(-417, -1689), Vector2(-467, -1687),
	Vector2(-510, -1695), Vector2(-530, -1714), Vector2(-515, -1737), Vector2(-481, -1752),
	Vector2(-448, -1766), Vector2(-466, -1795), Vector2(-511, -1820), Vector2(-549, -1861),
	Vector2(-465, -1936), Vector2(-413, -1972), Vector2(-447, -2020), Vector2(-491, -2039),
	Vector2(-544, -2046), Vector2(-569, -2008), Vector2(-555, -1966), Vector2(-564, -1919),
	Vector2(-590, -1874), Vector2(-589, -1816), Vector2(-561, -1763), Vector2(-574, -1710),
	Vector2(-554, -1649), Vector2(-528, -1597), Vector2(-485, -1558), Vector2(-440, -1533),
	Vector2(-403, -1538), Vector2(-392, -1554),
]
const MASSIFS := [
	Vector4(890.0, 420.0, 490.0, 560.0),
	Vector4(1450.0, -360.0, 650.0, 820.0),
	Vector4(1535.0, -1440.0, 660.0, 920.0),
	Vector4(2170.0, -1780.0, 860.0, 1270.0),
	Vector4(1130.0, -2560.0, 675.0, 950.0),
	Vector4(1790.0, -2840.0, 880.0, 840.0),
	Vector4(2630.0, -3520.0, 1300.0, 1120.0),
	Vector4(530.0, -3750.0, 790.0, 850.0),
	Vector4(-600.0, -4400.0, 1400.0, 860.0),
	Vector4(2280.0, 930.0, 950.0, 1720.0),
	Vector4(-2130.0, -2400.0, 740.0, 1130.0),
	Vector4(-2560.0, -2550.0, 1060.0, 520.0),
	Vector4(-2720.0, -3350.0, 780.0, 1200.0),
	Vector4(-3180.0, -3600.0, 850.0, 420.0),
	Vector4(-3410.0, -4510.0, 1360.0, 690.0),
	Vector4(-1550.0, -2260.0, 205.0, 260.0),
	Vector4(-1120.0, -1635.0, 165.0, 120.0),
	Vector4(-1230.0, -1730.0, 100.0, 138.0),
	Vector4(-663.0, -702.0, 171.0, 111.0),
	Vector4(-756.0, -738.0, 105.0, 142.0),
	Vector4(-882.0, -892.0, 76.0, 113.0),
	Vector4(-4620.0, -6270.0, 2260.0, 1220.0),
	Vector4(-2250.0, -6060.0, 1810.0, 1120.0),
	Vector4(100.0, -6290.0, 2020.0, 1125.0),
	Vector4(3350.0, -5940.0, 1770.0, 1520.0),
	Vector4(-501.0, -1768.0, 288.0, 285.0),
	Vector4(-475.0, -2000.0, 246.0, 297.0),
	Vector4(-472.0, -1579.0, 259.0, 216.0),
]
const MASSIF_HEIGHTS := [460.0, 470.0, 398.0, 637.0, 421.0, 630.0, 720.0, 610.0, 810.0, 650.0, 666.0, 330.0, 620.0, 360.0, 610.0, 219.0, 200.0, 183.0, 179.0, 148.0, 177.0, 1010.0, 870.0, 940.0, 1180.0, 126.0, 112.0, 102.0]

static var _foundation := PackedFloat32Array()
static var _foundation_vertices := PackedVector3Array()
static var _foundation_normals := PackedVector3Array()
static var _foundation_colors := PackedColorArray()
static var _foundation_shore := PackedFloat32Array()
static var _far_meshes: Array[ArrayMesh] = []

var _course: COURSE
var _land_material: ShaderMaterial
var _coast_noise := FastNoiseLite.new()
var _relief_noise := FastNoiseLite.new()
var _massif_noise := FastNoiseLite.new()
var _rock_noise := FastNoiseLite.new()
var _ridge_centers := PackedVector3Array()
var _ridge_stations := PackedFloat32Array()
var _ridge_walls := PackedFloat32Array()
var _ridge_cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _eastings := PackedFloat32Array()
var _northings := PackedFloat32Array()
var _ground_elevations := PackedFloat32Array()
var _patch_elevations := PackedFloat32Array()
var _patch_columns := 0
var _patch_rows := 0
var _lower_road_cells: Dictionary[Vector2i, bool] = {}
var finish_verge_points := PackedVector3Array()


func build(course: Node, checkpoint: Callable = Callable()) -> void:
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
	_index_ridge()
	var depth_mask: ImageTexture = await _build_ground(checkpoint)
	await _build_ribbon(-1.0, checkpoint)
	await _build_ribbon(1.0, checkpoint)
	await _build_finish_bluff(checkpoint)
	await _build_lower_road("GorgeSwitchbacks", GORGE_ROAD, checkpoint)
	await _build_lower_road("HeadlandSwitchbacks", HEADLAND_ROAD, checkpoint, true)
	_build_water(depth_mask)


func shoulder_point(distance: float, side: float, beyond_edge: float) -> Vector3:
	var frame: Transform3D = _course.frame_at(distance)
	var edge: float = _course.edge_at(distance, side)
	var wall: float = _course.wall_at(distance) if side > 0.0 else 0.0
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
	var wall := _course.wall_at(distance) if side > 0.0 else 0.0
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


func _ground_height(x: float, z: float) -> float:
	var coast_warp := _coast_noise.get_noise_2d(x, z)
	var relief := _relief_noise.get_noise_2d(x, z)
	var nearest_coast := -150.0 + clampf(z * 0.11, -550.0, 155.0)
	nearest_coast += 95.0 * sin(z * 0.0036) + 82.0 * sin(z * 0.0081 + 0.32)
	nearest_coast += 37.0 * sin(z * 0.014 - 1.7)
	var inland := x - nearest_coast - 95.0 * coast_warp
	var coast_shelf := 75.0 * smoothstep(-740.0, -120.0, inland)
	var foothills := 117.0 * smoothstep(-65.0, 170.0, inland)
	var continental_lift := 116.0 * smoothstep(120.0, 1100.0, inland)
	var height := -154.0 + coast_shelf + foothills + continental_lift
	var highland := 0.0
	var east_shift := _coast_noise.get_noise_2d(x * 0.69 - 730.0, z * 0.61 + 981.0) * 157.0
	var north_shift := _coast_noise.get_noise_2d(x * 0.71 + 429.0, z * 0.74 - 355.0) * 128.0
	for i in MASSIFS.size():
		var massif: Vector4 = MASSIFS[i]
		var warp := smoothstep(140.0, 580.0, minf(massif.z, massif.w))
		var east := (x - massif.x + east_shift * warp) / massif.z
		var north := (z - massif.y + north_shift * warp) / massif.w
		var radius_squared := east * east + north * north
		if radius_squared < 3.0:
			var spur := east * 0.82 + north * 0.57
			var spine := exp(-1.35 * spur * spur)
			highland += MASSIF_HEIGHTS[i] * exp(-2.75 * radius_squared) * (0.73 + spine * 0.27)
	height += highland
	var land_influence := smoothstep(-35.0, 85.0, height)
	height += (relief * (38.0 + highland * 0.145) + coast_warp * 39.0) * land_influence
	var spines := _massif_noise.get_noise_2d(x + relief * 37.0, z + coast_warp * 32.0)
	var gullies := _massif_noise.get_noise_2d(z * 1.62 - 711.0, x * 1.13 + 681.0)
	var ridges := 1.0 - smoothstep(0.0, 0.69, absf(spines))
	height += (ridges - 0.49 + gullies * 0.44) * (19.0 + highland * 0.13) * land_influence
	var creek_bed := pow(1.0 - absf(_relief_noise.get_noise_2d(x * 0.95 + 321.0, z * 1.03 - 191.0)), 4.0)
	height -= 27.0 * creek_bed * smoothstep(120.0, 720.0, highland)
	var gorge := _gorge_weight(x, z)
	if gorge > 0.0:
		var axis := 481.0 + 71.0 * sin(z * 0.0051 + 0.7) + 26.0 * sin(z * 0.013)
		var slope := x - axis
		var floor_y := 48.0 + (z + 1440.0) * 0.018 + relief * 32.0 + ridges * 12.0
		floor_y += 36.0 * smoothstep(70.0, 258.0, absf(slope))
		floor_y += 98.0 * smoothstep(180.0, 510.0, slope)
		height = lerpf(height, minf(height, floor_y), gorge)
	var terrace_phase := (height + relief * 3.5) / 13.5
	var terrace := (floorf(terrace_phase) + smoothstep(0.70, 0.97, fposmod(terrace_phase, 1.0))) * 13.5 - relief * 3.5
	height = lerpf(height, terrace, gorge * 0.93)
	return height


func _gorge_weight(x: float, z: float) -> float:
	var reach := smoothstep(-2180.0, -1820.0, z) * (1.0 - smoothstep(-601.0, -376.0, z))
	return reach * smoothstep(70.0, 195.0, x) * (1.0 - smoothstep(693.0, 1260.0, x))


func _index_ridge() -> void:
	var length: float = _course.length
	var segment_count := ceili((length + COURSE.ROLL_IN + COURSE.RUNOUT) / 14.0)
	_ridge_centers.resize(segment_count + 1)
	_ridge_stations.resize(segment_count + 1)
	_ridge_cells.clear()
	for i in segment_count + 1:
		var distance := lerpf(-COURSE.ROLL_IN, length + COURSE.RUNOUT, i / float(segment_count))
		_ridge_centers[i] = _course.frame_at(distance).origin
		_ridge_stations[i] = distance
	_ridge_walls.resize(_ridge_centers.size())
	for i in _ridge_centers.size():
		_ridge_walls[i] = _course.wall_at(_ridge_stations[i])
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


func _terrain_sample(x: float, z: float, foundation: float) -> Vector3:
	var cell := Vector2i(floori(x / CELL_SIZE), floori(z / CELL_SIZE))
	if not _ridge_cells.has(cell):
		return Vector3(INF, foundation, INF)
	var buttress := _rock_noise.get_noise_2d(x * 0.31 + 329.0, z * 0.31 - 257.0)
	var joints := _rock_noise.get_noise_2d(x * 0.79 - 141.0, z * 0.79 + 119.0)
	var relief := buttress * 8.0 + joints * 2.2
	var gully_noise := _relief_noise.get_noise_2d(x * 8.0 + 740.0, z * 8.0 - 340.0) * 0.65
	gully_noise += _massif_noise.get_noise_2d(x * 6.0 - 917.0, z * 6.0 + 429.0) * 0.35
	var erosion := 35.0 + 55.0 * smoothstep(-0.20, 0.22, gully_noise * 2.0)
	var upper_surface := foundation
	var road_clearance := INF
	var road_distance := PROFILE_REACH
	var station := INF
	var closest := PROFILE_REACH
	var lateral := INF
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
		var distance := sqrt(px * px + pz * pz)
		if distance >= PROFILE_REACH:
			continue
		road_distance = minf(road_distance, distance)
		var summit := lerpf(a.y, b.y, u)
		var cut_distance := maxf(0.0, distance - 10.0)
		road_clearance = minf(road_clearance, summit - 55.0 + cut_distance * cut_distance * 0.2)
		var beyond := maxf(0.0, distance - 2.5)
		var spread := maxf(0.0, beyond - 8.0)
		var drop := 55.0 + 3.6 * spread / (1.0 + 0.00125 * spread)
		var ridge := summit - drop + relief
		var side := -1.0 if -px * dz + pz * dx < 0.0 else 1.0
		if side < 0.0:
			var along := lerpf(_ridge_stations[index], _ridge_stations[index + 1], u) / _course.length
			var summit_flank := 1.0 - smoothstep(0.17, 0.26, along)
			ridge -= erosion * smoothstep(50.0, 100.0, distance) * summit_flank
		var terrace_phase := (ridge + buttress * 13.0) / 18.0
		var terrace := (floorf(terrace_phase) + smoothstep(0.56, 0.96, fposmod(terrace_phase, 1.0))) * 18.0 - buttress * 13.0
		var terrace_strength := 0.36
		if side < 0.0:
			terrace_strength *= (1.0 - smoothstep(60.0, 175.0, distance)) * smoothstep(-0.28, 0.25, joints + buttress * 0.5)
		ridge = lerpf(ridge, terrace, terrace_strength)
		if side > 0.0 and beyond < 87.0:
			var wall := lerpf(_ridge_walls[index], _ridge_walls[index + 1], u)
			var wall_crown := summit + 29.0 + buttress * 15.0 - maxf(0.0, beyond - 23.0) * 2.9
			var weight := wall * smoothstep(7.5, 14.0, beyond) * (1.0 - smoothstep(39.0, 87.0, beyond))
			ridge = lerpf(ridge, wall_crown, weight)
		var radial_fade := 1.0 - smoothstep(232.0, PROFILE_REACH, distance)
		var surface := lerpf(foundation, maxf(foundation, ridge), radial_fade)
		if surface > upper_surface or (is_equal_approx(surface, upper_surface) and distance < closest):
			upper_surface = surface
			closest = distance
			lateral = distance * side
			station = lerpf(_ridge_stations[index], _ridge_stations[index + 1], u)
	var terrain_height := minf(upper_surface, road_clearance)
	var summit_start := _ridge_centers[0]
	var saddle_axis := z - summit_start.z - 77.0 + (x - summit_start.x) * 0.035
	var saddle := 1.0 - smoothstep(45.0, 85.0, absf(saddle_axis))
	var seaward := smoothstep(18.0, 42.0, road_distance) * (1.0 - smoothstep(summit_start.x + 70.0, summit_start.x + 140.0, x))
	var bench := summit_start.y - 380.0 + saddle_axis * 0.12 - maxf(0.0, road_distance - 60.0) * 0.25 + buttress * 5.0
	terrain_height = lerpf(terrain_height, minf(terrain_height, bench), saddle * seaward)
	return Vector3(station, terrain_height, lateral)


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
		offset = offset * (1.0 - 0.70 * reveal) - 2.18 * overhang * reveal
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


func _build_ribbon(side: float, checkpoint: Callable) -> void:
	var length: float = _course.length
	var rows := ceili((length + COURSE.ROLL_IN + COURSE.RUNOUT) / 0.85) + 1
	var bands := _cliff_bands()
	var columns := bands.size() + 2
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(rows * columns)
	normals.resize(rows * columns)
	colors.resize(rows * columns)
	for row in rows:
		var distance := lerpf(-COURSE.ROLL_IN, length + COURSE.RUNOUT, row / float(rows - 1))
		var frame: Transform3D = _course.frame_at(distance)
		var edge: float = _course.edge_at(distance, side)
		var shoulder: float = edge - _course.half_width_at(distance)
		var wall: float = _course.wall_at(distance) if side > 0.0 else 0.0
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
	rim.name = "WestRim" if side < 0.0 else "EastRim"
	add_child(rim)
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
		var chunk := _add_mesh("Cliff%03d" % start, vertices.slice(first_vertex, end_vertex), normals.slice(first_vertex, end_vertex), colors.slice(first_vertex, end_vertex), indices)
		var middle_station := lerpf(-COURSE.ROLL_IN, length + COURSE.RUNOUT, (start + (chunk_rows - 1) * 0.5) / (rows - 1))
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if side > 0.0 and _course.wall_at(middle_station) > 0.65 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		remove_child(chunk)
		rim.add_child(chunk)
		if checkpoint.is_valid():
			await checkpoint.call()
		var contact := StaticBody3D.new()
		contact.name = "CliffContact"
		contact.collision_layer = RIM_COLLISION_MASK
		contact.collision_mask = 0
		var collision := CollisionShape3D.new()
		collision.shape = chunk.mesh.create_trimesh_shape()
		contact.add_child(collision)
		chunk.add_child(contact)
		if checkpoint.is_valid():
			await checkpoint.call()


func _build_finish_bluff(checkpoint: Callable) -> void:
	var distance := _course.length + COURSE.RUNOUT
	var frame := _course.frame_at(distance)
	var forward := Vector3(-frame.basis.z.x, 0.0, -frame.basis.z.z).normalized()
	var across := Vector3(frame.basis.x.x, 0.0, frame.basis.x.z).normalized()
	var bands := _cliff_bands()
	var back := PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		var edge := _course.edge_at(distance, side)
		var shoulder := edge - _course.half_width_at(distance)
		var wall := _course.wall_at(distance) if side > 0.0 else 0.0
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
			var crown := maxf(ground, frame.origin.y - ahead * 0.65 - ahead * ahead * 0.010 - falloff + weathering - 0.04)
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
	for base_row: int in [3, 7, 12, 16, 21, 27]:
		for side: float in [-1.0, 1.0]:
			var row := base_row + (2 if side > 0.0 else 0)
			var target := side * (_course.half_width_at(distance) + 1.1 + 0.4 * sin(row * 0.25 + side))
			var best_column := 0
			var best_distance := INF
			for column in columns:
				var lateral := (back[column] - frame.origin).dot(across)
				var difference := absf(lateral - target)
				if difference < best_distance:
					best_column = column
					best_distance = difference
			finish_verge_points.append(vertices[row * columns + best_column])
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
	var bluff := _add_mesh("FinishBluff", vertices, normals, colors, indices)
	bluff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var contact := StaticBody3D.new()
	contact.name = "CliffContact"
	contact.collision_layer = RIM_COLLISION_MASK
	contact.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = bluff.mesh.create_trimesh_shape()
	contact.add_child(collision)
	bluff.add_child(contact)
	if checkpoint.is_valid():
		await checkpoint.call()


func _build_ground(checkpoint: Callable) -> ImageTexture:
	_eastings = _grid_axis(GROUND_MIN.x, GROUND_MAX.x)
	_northings = _grid_axis(GROUND_MIN.y, GROUND_MAX.y)
	var columns := _eastings.size()
	var rows := _northings.size()
	var mask_columns := roundi((GROUND_MAX.x - GROUND_MIN.x) / GROUND_STEP) + 1
	var mask_rows := roundi((GROUND_MAX.y - GROUND_MIN.y) / GROUND_STEP) + 1
	var first_column := _eastings.find(GROUND_MIN.x)
	var first_row := _northings.find(GROUND_MIN.y)
	var patch_left := _eastings.find(RIDE_PATCH.position.x)
	var patch_right := _eastings.find(RIDE_PATCH.end.x)
	var patch_top := _northings.find(RIDE_PATCH.position.y)
	var patch_bottom := _northings.find(RIDE_PATCH.end.y)
	assert(patch_left >= 0 and patch_right > patch_left and patch_top >= 0 and patch_bottom > patch_top)
	if _foundation.is_empty():
		var foundation := PackedFloat32Array()
		var base_vertices := PackedVector3Array()
		var base_normals := PackedVector3Array()
		var base_colors := PackedColorArray()
		var base_shore := PackedFloat32Array()
		foundation.resize(rows * columns)
		base_vertices.resize(rows * columns)
		base_normals.resize(rows * columns)
		base_colors.resize(rows * columns)
		base_shore.resize(mask_rows * mask_columns)
		for row in rows:
			var z := _northings[row]
			for column in columns:
				var x := _eastings[column]
				var index := row * columns + column
				var y := _ground_height(x, z)
				foundation[index] = y
				base_vertices[index] = Vector3(x, y, z)
				var dirt := _coast_noise.get_noise_2d(x + 54.0, z + 65.0) * 0.5 + 0.5
				var woodland := _gorge_weight(x, z) * (1.0 - smoothstep(126.0, 220.0, y))
				base_colors[index] = Color(0.0, 0.0, dirt, woodland)
				var mr := row - first_row
				var mc := column - first_column
				if mr >= 0 and mr < mask_rows and mc >= 0 and mc < mask_columns:
					base_shore[mr * mask_columns + mc] = y - 0.13
			if row % 2 == 0 and checkpoint.is_valid():
				await checkpoint.call()
		for row in rows:
			for column in columns:
				var index := row * columns + column
				var west := base_vertices[row * columns + maxi(column - 1, 0)]
				var east := base_vertices[row * columns + mini(column + 1, columns - 1)]
				var north := base_vertices[maxi(row - 1, 0) * columns + column]
				var south := base_vertices[mini(row + 1, rows - 1) * columns + column]
				base_normals[index] = (south - north).cross(east - west).normalized()
			if row % 8 == 0 and checkpoint.is_valid():
				await checkpoint.call()
		_foundation = foundation
		_foundation_vertices = base_vertices
		_foundation_normals = base_normals
		_foundation_colors = base_colors
		_foundation_shore = base_shore
	var shore_heights := _foundation_shore.duplicate()
	_ground_elevations = _foundation
	_patch_columns = roundi(RIDE_PATCH.size.x / PATCH_STEP) + 1
	_patch_rows = roundi(RIDE_PATCH.size.y / PATCH_STEP) + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(_patch_columns * _patch_rows)
	normals.resize(vertices.size())
	colors.resize(vertices.size())
	_patch_elevations.resize(vertices.size())
	for row in _patch_rows:
		var z := RIDE_PATCH.position.y + row * PATCH_STEP
		for column in _patch_columns:
			var x := RIDE_PATCH.position.x + column * PATCH_STEP
			var index := row * _patch_columns + column
			var ridge_sample := _terrain_sample(x, z, _coarse_surface_at(x, z))
			var y := ridge_sample.y
			vertices[index] = Vector3(x, y, z)
			_patch_elevations[index] = y
			var dirt := _coast_noise.get_noise_2d(x + 54.0, z + 65.0) * 0.5 + 0.5
			var woodland := _gorge_weight(x, z) * (1.0 - smoothstep(126.0, 220.0, y))
			var exposed := 1.0 - smoothstep(128.0, 208.0, absf(ridge_sample.z))
			colors[index] = Color(exposed * 0.89, 0.0, dirt, woodland)
			if row % 4 == 0 and column % 4 == 0:
				var mr := roundi((z - GROUND_MIN.y) / GROUND_STEP)
				var mc := roundi((x - GROUND_MIN.x) / GROUND_STEP)
				shore_heights[mr * mask_columns + mc] = y - 0.13
		if checkpoint.is_valid():
			await checkpoint.call()
	for row in _patch_rows:
		for column in _patch_columns:
			var index := row * _patch_columns + column
			var west := vertices[row * _patch_columns + maxi(column - 1, 0)]
			var east := vertices[row * _patch_columns + mini(column + 1, _patch_columns - 1)]
			var north := vertices[maxi(row - 1, 0) * _patch_columns + column]
			var south := vertices[mini(row + 1, _patch_rows - 1) * _patch_columns + column]
			normals[index] = (south - north).cross(east - west).normalized()
		if row % 4 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	if _far_meshes.is_empty():
		var far_meshes: Array[ArrayMesh] = []
		for band: Vector2i in [Vector2i(0, patch_top), Vector2i(patch_top, patch_bottom), Vector2i(patch_bottom, rows - 1)]:
			for start in range(band.x, band.y, 16):
				var end := mini(start + 16, band.y)
				var column_spans: Array[Vector2i] = [Vector2i(0, columns - 1)]
				if band.x == patch_top:
					column_spans = [Vector2i(0, patch_left), Vector2i(patch_right, columns - 1)]
				for span in column_spans:
					var tile: MeshInstance3D = await _ground_tile(
						"CoastalMassifs", start, end, span.x, span.y, columns,
						_foundation_vertices, _foundation_normals, _foundation_colors, checkpoint
					)
					far_meshes.append(tile.mesh as ArrayMesh)
		_far_meshes = far_meshes
	else:
		for mesh in _far_meshes:
			var tile := MeshInstance3D.new()
			tile.name = "CoastalMassifs"
			tile.mesh = mesh
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tile)
			if checkpoint.is_valid():
				await checkpoint.call()
	for start in range(0, _patch_rows - 1, 16):
		var tile: MeshInstance3D = await _ground_tile(
			"RidgeFoundation", start, mini(start + 16, _patch_rows - 1), 0, _patch_columns - 1, _patch_columns,
			vertices, normals, colors, checkpoint
		)
		var contact := StaticBody3D.new()
		contact.name = "CliffContact"
		contact.collision_layer = RIM_COLLISION_MASK
		contact.collision_mask = 0
		var collision := CollisionShape3D.new()
		collision.shape = tile.mesh.create_trimesh_shape()
		contact.add_child(collision)
		tile.add_child(contact)
		if checkpoint.is_valid():
			await checkpoint.call()
	return await _shore_mask(shore_heights, mask_columns, mask_rows, checkpoint)


func _ground_tile(
	mesh_name: String, row_start: int, row_end: int, column_start: int, column_end: int, source_columns: int,
	source_vertices: PackedVector3Array, source_normals: PackedVector3Array,
	source_colors: PackedColorArray, checkpoint: Callable
) -> MeshInstance3D:
	var columns := column_end - column_start + 1
	var rows := row_end - row_start + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	indices.resize((rows - 1) * (columns - 1) * 6)
	var cursor := 0
	for row in rows:
		var first := (row_start + row) * source_columns + column_start
		vertices.append_array(source_vertices.slice(first, first + columns))
		normals.append_array(source_normals.slice(first, first + columns))
		colors.append_array(source_colors.slice(first, first + columns))
		if row == rows - 1:
			continue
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
		if row % 4 == 0 and checkpoint.is_valid():
			await checkpoint.call()
	var tile := _add_mesh(mesh_name, vertices, normals, colors, indices)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if checkpoint.is_valid():
		await checkpoint.call()
	return tile


func _grid_axis(core_min: float, core_max: float) -> PackedFloat32Array:
	var low := PackedFloat32Array()
	var current := core_min
	while current > -12400.0:
		var span := core_min - current
		current -= lerpf(GROUND_STEP, 126.0, smoothstep(0.0, 3390.0, span))
		low.append(current)
	low.reverse()
	for i in roundi((core_max - core_min) / GROUND_STEP) + 1:
		low.append(core_min + i * GROUND_STEP)
	current = core_max
	while current < 12400.0:
		var span := current - core_max
		current += lerpf(GROUND_STEP, 126.0, smoothstep(0.0, 3390.0, span))
		low.append(current)
	return low


func _ground_surface_at(x: float, z: float) -> float:
	if not RIDE_PATCH.has_point(Vector2(x, z)):
		return _coarse_surface_at(x, z)
	var x_step := (x - RIDE_PATCH.position.x) / PATCH_STEP
	var z_step := (z - RIDE_PATCH.position.y) / PATCH_STEP
	var column := clampi(floori(x_step), 0, _patch_columns - 2)
	var row := clampi(floori(z_step), 0, _patch_rows - 2)
	var u := x_step - column
	var v := z_step - row
	var a := row * _patch_columns + column
	var east := _patch_elevations[a + 1]
	var south := _patch_elevations[a + _patch_columns]
	if u + v <= 1.0:
		var start := _patch_elevations[a]
		return start + (east - start) * u + (south - start) * v
	var end := _patch_elevations[a + _patch_columns + 1]
	return end + (south - end) * (1.0 - u) + (east - end) * (1.0 - v)


func _coarse_surface_at(x: float, z: float) -> float:
	var columns := _eastings.size()
	var column := clampi(_eastings.bsearch(x, false) - 1, 0, columns - 2)
	var row := clampi(_northings.bsearch(z, false) - 1, 0, _northings.size() - 2)
	var u := clampf(inverse_lerp(_eastings[column], _eastings[column + 1], x), 0.0, 1.0)
	var v := clampf(inverse_lerp(_northings[row], _northings[row + 1], z), 0.0, 1.0)
	var a := row * columns + column
	var east := _ground_elevations[a + 1]
	var south := _ground_elevations[a + columns]
	if u + v <= 1.0:
		var start := _ground_elevations[a]
		return start + (east - start) * u + (south - start) * v
	var end := _ground_elevations[a + columns + 1]
	return end + (south - end) * (1.0 - u) + (east - end) * (1.0 - v)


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


func _build_lower_road(road_name: String, waypoints: Array[Vector2], checkpoint: Callable, closed: bool = false) -> void:
	const PAVEMENT := [-1.0, -0.83, 0.0, 0.83, 1.0]
	const BANK_PROFILE := [
		Vector4(0.0, -0.05, 0.54, 0.75), Vector4(1.05, -0.21, 0.57, 0.57),
		Vector4(2.35, -0.71, 0.88, 0.14), Vector4(5.6, 0.0, 0.98, 0.12),
		Vector4(10.6, 0.0, 0.08, 0.0), Vector4(18.0, 0.0, 0.04, 0.0),
		Vector4(18.8, 0.0, 0.13, 0.0), Vector4(29.0, 0.0, 0.04, 0.0),
		Vector4(29.8, 0.0, 0.13, 0.0), Vector4(40.0, 0.0, 0.04, 0.0),
		Vector4(46.0, -0.12, 0.0, 0.0),
	]
	var route := Curve3D.new()
	route.bake_interval = 1.0
	var knot_count := waypoints.size()
	for i in range(knot_count + int(closed)):
		var point := waypoints[i % knot_count]
		var previous := posmod(i - 1, knot_count) if closed else maxi(0, i - 1)
		var next := (i + 1) % knot_count if closed else mini(i + 1, knot_count - 1)
		var tangent := (waypoints[next] - waypoints[previous]) / 6.0
		route.add_point(Vector3(point.x, 0, point.y), Vector3(-tangent.x, 0, -tangent.y), Vector3(tangent.x, 0, tangent.y))
	var length := route.get_baked_length()
	var count := ceili(length / 1.9)
	var asphalt := ShaderMaterial.new()
	asphalt.shader = ROAD_SHADER
	asphalt.set_shader_parameter("course_length", -1000.0)
	asphalt.set_shader_parameter("tar", Color("#555554"))
	asphalt.set_shader_parameter("aggregate", Color("#85837a"))
	asphalt.set_shader_parameter("dust", Color("#b8aa89"))
	for start in range(0, count, 80):
		var end := mini(start + 80, count)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(asphalt)
		var banks := SurfaceTool.new()
		banks.begin(Mesh.PRIMITIVE_TRIANGLES)
		banks.set_material(_land_material)
		for i in range(start, end + 1):
			var station := length * i / count
			var center := route.sample_baked(station, true)
			var before := fposmod(station - 1.5, length) if closed else maxf(0.0, station - 1.5)
			var after := fposmod(station + 1.5, length) if closed else minf(length, station + 1.5)
			var along := route.sample_baked(before).direction_to(route.sample_baked(after))
			var across := along.cross(Vector3.UP)
			var taper := 1.0 if closed else smoothstep(0.0, 23.0, minf(station, length - station))
			var width := 4.15 * lerpf(0.12, 1.0, taper)
			var west := center - across * width
			var east := center + across * width
			var crossfall := clampf((_ground_surface_at(east.x, east.z) - _ground_surface_at(west.x, west.z)) / (width * 2.0), -0.13, 0.13)
			var elevation := -INF
			for fraction: float in PAVEMENT:
				var point := center + across * width * fraction
				elevation = maxf(elevation, _ground_surface_at(point.x, point.z) - width * fraction * crossfall)
			elevation += 0.34
			for fraction: float in PAVEMENT:
				var point := center + across * width * fraction
				point.y = elevation + width * fraction * crossfall
				surface.set_uv(Vector2(fraction * width, station))
				surface.set_color(Color(fraction * 0.5 + 0.5, 0.0, 0.0))
				surface.add_vertex(point)

			for side: float in [-1.0, 1.0]:
				var verge_y := elevation + width * crossfall * side
				var noise := _rock_noise.get_noise_2d(station * 0.72, side * 39.0)
				var slope_probe := center + across * (side * (width + 8.0))
				var grade := _ground_surface_at(slope_probe.x, slope_probe.z) - verge_y
				var cut := smoothstep(-0.40, 4.0, grade) * taper
				for column in BANK_PROFILE.size():
					var band := BANK_PROFILE.size() - 1 - column if side < 0.0 else column
					var profile: Vector4 = BANK_PROFILE[band]
					var reach := profile.x * taper * (1.0 + noise * 0.22)
					var point := center + across * (side * (width + reach))
					var ground := _ground_surface_at(point.x, point.z)
					point.y = maxf(ground + 0.10, verge_y + profile.y)
					if band == 0:
						point.y = verge_y + profile.y
					elif band == 3:
						point.y = maxf(ground + 0.12, verge_y + 0.66 * minf(grade, 0.0) + cut * (3.3 + noise * 1.85))
					elif band >= 4 and band <= 9:
						var bench_outer := 18.0 + floorf((band - 4) / 2.0) * 11.0
						var bench_inner := bench_outer - 9.0
						var corner_a := center + across * (side * (width + bench_inner * taper))
						var corner_b := center + across * (side * (width + bench_outer * taper))
						var bench_y := maxf(_ground_surface_at(corner_a.x, corner_a.z), _ground_surface_at(corner_b.x, corner_b.z)) + 0.28
						point.y = lerpf(ground + 0.12, bench_y, taper * _gorge_weight(center.x, center.z))
					elif band >= 10:
						point.y = ground + profile.y
					banks.set_color(Color(profile.z * taper, profile.w * taper, 0.47 + noise * 0.4, 0.0))
					banks.add_vertex(point)
					if band < 10:
						_lower_road_cells[Vector2i(floori(point.x / 10.0), floori(point.z / 10.0))] = true
			_lower_road_cells[Vector2i(floori(center.x / 10.0), floori(center.z / 10.0))] = true
			if i % 4 == 0 and checkpoint.is_valid():
				await checkpoint.call()
			if i == end:
				continue
			for mesh_surface: SurfaceTool in [surface, banks]:
				var columns := PAVEMENT.size() if mesh_surface == surface else BANK_PROFILE.size() * 2
				for column in columns - 1:
					if mesh_surface == banks and column == BANK_PROFILE.size() - 1:
						continue
					var index := (i - start) * columns + column
					for vertex: int in [index, index + columns, index + 1, index + 1, index + columns, index + columns + 1]:
						mesh_surface.add_index(vertex)
		surface.generate_normals()
		if checkpoint.is_valid():
			await checkpoint.call()
		banks.generate_normals()
		if checkpoint.is_valid():
			await checkpoint.call()
		var cuts := MeshInstance3D.new()
		cuts.name = road_name + "Banks%03d" % start
		cuts.mesh = banks.commit()
		cuts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cuts)
		if checkpoint.is_valid():
			await checkpoint.call()
		var instance := MeshInstance3D.new()
		instance.name = road_name if start == 0 else road_name + "%03d" % start
		instance.mesh = surface.commit()
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		if checkpoint.is_valid():
			await checkpoint.call()


func woodland_positions() -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41579
	var trees := PackedVector3Array()
	var groves: Array[Vector4] = [
		Vector4(347, -637, 72, 59), Vector4(515, -756, 94, 67),
		Vector4(274, -883, 52, 102), Vector4(683, -911, 84, 62),
		Vector4(449, -1021, 68, 87), Vector4(738, -1123, 71, 108),
		Vector4(286, -1216, 63, 86), Vector4(558, -1301, 83, 52),
		Vector4(755, -1419, 93, 69), Vector4(464, -1504, 57, 94),
		Vector4(742, -1610, 69, 102), Vector4(551, -1752, 96, 69),
		Vector4(-491, -1628, 39, 48), Vector4(-566, -1764, 54, 71),
		Vector4(-428, -1891, 47, 65), Vector4(-523, -1991, 61, 48),
	]
	for grove in groves:
		var count := roundi(grove.z * grove.w * 0.022)
		for _tree in count:
			var angle := rng.randf_range(0.0, TAU)
			var radius := pow(rng.randf(), 0.67)
			var x := grove.x + cos(angle) * radius * grove.z
			var z := grove.y + sin(angle) * radius * grove.w
			var clearing := _coast_noise.get_noise_2d(x * 12.0 + 73.0, z * 12.0 - 49.0)
			if clearing > 0.27 or _lower_road_cells.has(Vector2i(floori(x / 10.0), floori(z / 10.0))):
				continue
			var y := _ground_surface_at(x, z)
			if y > 8.0 and y < 226.0:
				trees.append(Vector3(x, y - 0.28, z))
	return trees


func _add_mesh(mesh_name: String, vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> MeshInstance3D:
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
	add_child(instance)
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
	water_plane.size = Vector2(24800.0, 24800.0)
	water_plane.material = water_material
	var ocean := MeshInstance3D.new()
	ocean.name = "CoastalWaters"
	ocean.mesh = water_plane
	ocean.position.y = 0.13
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
