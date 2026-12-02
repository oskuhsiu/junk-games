extends Node3D

const ROAD_SHADER := preload("res://scripts/world/shaders/asphalt.gdshader")
const STAGE_COUNT := 10
const SUMMIT_ALTITUDE := 5050.0
const COAST_ALTITUDE := 85.0
const ELEVATION_STRETCH := (SUMMIT_ALTITUDE - COAST_ALTITUDE) / (3900.0 - COAST_ALTITUDE)
const ROLL_IN := 18.0
const RUNOUT := 46.0
const SAMPLE_SPACING := 0.45
const MESH_CHUNK_SIZE := 240
const RIDGE_START := 0.29
const RIDGE_END := 0.63
const GATE_APPROACH := 38.0
const GATE_DEPARTURE := 25.0
const ROAD_WIDTH_SCALE := 0.65
const TURN_WAVELENGTH := 232.0
const WIDTHS := [4.85, 4.70, 4.62, 4.55, 4.48, 4.45, 4.36, 4.30, 4.22, 4.15, 4.70]
const STAGES := [
	{
		"name": "Sunward", "run": 1250.0, "plunge": 0.30,
		"walls": [Vector3(-0.12, 0.20, 1), Vector3(0.66, 0.86, -1)],
		"crests": [0.62], "rocks": [0.34, 0.90]
	},
	{
		"name": "Twin Valleys", "run": 1265.0, "plunge": 0.28,
		"walls": [Vector3(0.06, 0.29, -1), Vector3(0.69, 0.87, 1)],
		"crests": [0.36, 0.76], "rocks": [0.13, 0.27, 0.43, 0.70, 0.90]
	},
	{
		"name": "Needle Bend", "run": 1215.0, "plunge": 0.36,
		"walls": [Vector3(0.09, 0.35, 1), Vector3(0.73, 0.88, -1)],
		"crests": [0.52, 0.78], "rocks": [0.11, 0.23, 0.34, 0.45, 0.66, 0.81, 0.91]
	},
	{
		"name": "Ochre Chicane", "run": 1210.0, "plunge": 0.32,
		"walls": [Vector3(0.09, 0.24, 1), Vector3(0.26, 0.44, -1), Vector3(0.71, 0.88, 1)],
		"crests": [0.59, 0.78], "rocks": [0.10, 0.19, 0.30, 0.39, 0.48, 0.66, 0.72, 0.86, 0.93]
	},
	{
		"name": "High Spine", "run": 1280.0, "plunge": 0.34,
		"walls": [Vector3(0.08, 0.26, -1), Vector3(0.75, 0.89, 1)],
		"crests": [0.23, 0.46, 0.73], "rocks": [0.10, 0.16, 0.23, 0.28, 0.41, 0.49, 0.55, 0.67, 0.76, 0.86, 0.94]
	},
	{
		"name": "Saltwind", "run": 1250.0, "plunge": 0.30,
		"walls": [Vector3(0.07, 0.31, 1), Vector3(0.64, 0.89, -1)],
		"crests": [0.28, 0.54, 0.82], "rocks": [0.09, 0.15, 0.21, 0.26, 0.32, 0.40, 0.46, 0.53, 0.60, 0.69, 0.75, 0.80, 0.87, 0.94]
	},
	{
		"name": "Fracture", "run": 1240.0, "plunge": 0.36,
		"walls": [Vector3(0.08, 0.27, -1), Vector3(0.36, 0.52, 1), Vector3(0.70, 0.88, -1)],
		"crests": [0.23, 0.51, 0.77], "rocks": [0.08, 0.13, 0.18, 0.23, 0.28, 0.34, 0.41, 0.46, 0.52, 0.57, 0.64, 0.70, 0.75, 0.80, 0.88, 0.94]
	},
	{
		"name": "Sky Knife", "run": 1250.0, "plunge": 0.34,
		"walls": [Vector3(0.08, 0.23, 1), Vector3(0.72, 0.89, -1)],
		"crests": [0.28, 0.50, 0.73, 0.85], "rocks": [0.08, 0.12, 0.16, 0.20, 0.24, 0.32, 0.39, 0.43, 0.48, 0.55, 0.60, 0.64, 0.70, 0.75, 0.79, 0.83, 0.89, 0.94]
	},
	{
		"name": "Headland Rush", "run": 1270.0, "plunge": 0.35,
		"walls": [Vector3(0.07, 0.24, -1), Vector3(0.67, 0.89, 1)],
		"crests": [0.24, 0.46, 0.64, 0.81], "rocks": [0.07, 0.11, 0.15, 0.19, 0.23, 0.27, 0.31, 0.36, 0.40, 0.44, 0.49, 0.54, 0.59, 0.63, 0.67, 0.72, 0.77, 0.81, 0.85, 0.90, 0.94]
	},
	{
		"name": "Drop Line", "run": 1230.0, "plunge": 0.32,
		"walls": [Vector3(0.07, 0.27, 1), Vector3(0.37, 0.53, -1), Vector3(0.69, 0.85, 1)],
		"crests": [0.24, 0.46, 0.65, 0.80], "rocks": [0.065, 0.101, 0.137, 0.173, 0.209, 0.245, 0.281, 0.317, 0.353, 0.389, 0.425, 0.461, 0.497, 0.533, 0.569, 0.605, 0.641, 0.677, 0.713, 0.749, 0.785, 0.821, 0.857, 0.893, 0.929]
	}
]

var length: float
var rocks: Array[Dictionary] = []
var _frames: Array[Transform3D] = []
var _boundaries := PackedFloat64Array()
var _crest_stations := PackedFloat32Array()
var _section_step: float

static func climate_altitude(altitude: float) -> float:
	return minf(altitude, COAST_ALTITUDE) + maxf(altitude - COAST_ALTITUDE, 0.0) / ELEVATION_STRETCH

func build() -> void:
	var points := PackedVector3Array([Vector3.ZERO])
	var stage_indices := PackedInt32Array([0])
	var crest_indices := PackedInt32Array()
	var position := Vector3.ZERO
	var horizontal_distance := 0.0
	for definition: Dictionary in STAGES:
		var run: float = definition.run
		var segments := ceili(run / SAMPLE_SPACING)
		var step := run / float(segments)
		for crest: float in definition.crests:
			crest_indices.append(points.size() - 1 + roundi(crest * segments))
		for index in segments:
			var station := (index + 0.5) * step
			var travel := horizontal_distance + station
			var phase := TAU * travel / TURN_WAVELENGTH + 0.4 * sin(TAU * travel / 1540.0)
			var amplitude := 31.0 + 5.0 * sin(TAU * travel / 1860.0)
			var heading := deg_to_rad(amplitude * sin(phase) + 7.0 * sin(TAU * travel / 1856.0))
			position += Vector3(sin(heading), -_slope(station, run, definition), -cos(heading)) * step
			points.append(position)
		horizontal_distance += run
		stage_indices.append(points.size() - 1)

	var elevation_scale := (SUMMIT_ALTITUDE - COAST_ALTITUDE) / -position.y
	var stations := PackedFloat64Array()
	stations.resize(points.size())
	for index in points.size():
		points[index].y = SUMMIT_ALTITUDE + points[index].y * elevation_scale
		if index > 0:
			stations[index] = stations[index - 1] + points[index].distance_to(points[index - 1])
	length = stations[-1]

	_boundaries.clear()
	for index in stage_indices:
		_boundaries.append(stations[index])
	_crest_stations.clear()
	for index in crest_indices:
		_crest_stations.append(stations[index])

	var count := ceili(length / SAMPLE_SPACING)
	_section_step = length / float(count)
	var center := PackedVector3Array()
	center.resize(count + 1)
	var source := 0
	for index in range(count + 1):
		var station := index * _section_step
		while source < points.size() - 2 and stations[source + 1] < station:
			source += 1
		var amount := inverse_lerp(stations[source], stations[source + 1], station)
		center[index] = points[source].lerp(points[source + 1], amount)

	_frames.resize(count + 1)
	for index in range(count + 1):
		var previous := center[maxi(0, index - 2)]
		var following := center[mini(count, index + 2)]
		var forward := previous.direction_to(following)
		var across := forward.cross(Vector3.UP).normalized()
		var past := center[maxi(0, index - 20)].direction_to(center[maxi(1, index)])
		var ahead := center[mini(count - 1, index)].direction_to(center[mini(count, index + 20)])
		var curvature := (ahead - past).dot(across) / 9.0
		var rise := clampf(-curvature * 8.0, -0.17, 0.17) + 0.012 * sin(index * _section_step * 0.061)
		across = across.rotated(forward, -rise)
		_frames[index] = Transform3D(Basis(across, across.cross(forward).normalized(), -forward), center[index])

	rocks.clear()
	for stage_num in range(1, STAGE_COUNT + 1):
		var start := stage_start(stage_num)
		var finish := stage_end(stage_num)
		var stations_for_stage: Array = STAGES[stage_num - 1].rocks
		for index in stations_for_stage.size():
			var distance := lerpf(start, finish, stations_for_stage[index])
			var lane: float = [-0.54, 0.53, -0.14, 0.55, -0.51, 0.13][(index + stage_num - 1) % 6]
			if stage_num == 1 and index == 0:
				lane = -0.08
			rocks.append({
				"distance_m": distance,
				"lateral_m": lane * half_width_at(distance),
				"half_width_m": (0.45 + 0.04 * ((index + stage_num) % 4)) * ROAD_WIDTH_SCALE,
				"half_length_m": 0.58 + 0.045 * ((index * 3 + stage_num) % 4),
				"height_m": 0.45 + 0.035 * ((index + stage_num) % 5)
			})

func stage_start(stage_num: int) -> float:
	return _boundaries[stage_num - 1]

func stage_end(stage_num: int) -> float:
	return _boundaries[stage_num]

func stage_at(distance: float) -> int:
	return clampi(_boundaries.bsearch(distance, false), 1, STAGE_COUNT)

func gate_at(stage_num: int) -> float:
	return stage_end(stage_num) - (4.0 if stage_num == STAGE_COUNT else 0.0)

func is_gate_zone(distance: float) -> bool:
	var stage_num := stage_at(distance)
	return distance >= gate_at(stage_num) - GATE_APPROACH or (stage_num > 1 and distance <= stage_start(stage_num) + GATE_DEPARTURE)

func get_stage_info(stage_num: int) -> Dictionary:
	var start := stage_start(stage_num)
	var finish := stage_end(stage_num)
	var span := finish - start
	var local_crests := PackedFloat32Array()
	for index in range(_crest_stations.bsearch(start), _crest_stations.bsearch(finish)):
		local_crests.append(_crest_stations[index] - start)
	var local_rocks: Array[Dictionary] = []
	for rock: Dictionary in rocks:
		var distance: float = rock.distance_m
		if distance >= start and distance < finish:
			var local := rock.duplicate()
			local.distance_m -= start
			local_rocks.append(local)
	return {
		"stage": stage_num,
		"stage_count": STAGE_COUNT,
		"name": STAGES[stage_num - 1].name,
		"course_length_m": span,
		"stage_start_m": start,
		"stage_end_m": finish,
		"gate_distance_m": gate_at(stage_num),
		"vertical_drop_m": frame_at(start).origin.y - frame_at(finish).origin.y,
		"estimated_completion_s": span / 44.5,
		"road_start_width_m": half_width_at(start) * 2.0,
		"ridge_width_m": half_width_at(start + span * 0.5) * 2.0,
		"ridge_start_m": span * RIDGE_START,
		"ridge_end_m": span * RIDGE_END,
		"crest_distances_m": local_crests,
		"rocks": local_rocks
	}

func frame_at(distance: float) -> Transform3D:
	if distance < 0.0:
		var summit := _frames[0]
		summit.origin -= summit.basis.z * maxf(distance, -ROLL_IN)
		return summit
	if distance >= length:
		var finish := _frames[-1]
		finish.origin -= finish.basis.z * minf(distance - length, RUNOUT)
		return finish
	var index := mini(floori(distance / _section_step), _frames.size() - 2)
	var amount := (distance - index * _section_step) / _section_step
	return _frames[index].interpolate_with(_frames[index + 1], amount)

func half_width_at(distance: float) -> float:
	var stage_num := stage_at(distance)
	var portion := _stage_portion(distance, stage_num)
	var width_blend := smoothstep(0.78 if stage_num == STAGE_COUNT else 0.0, 1.0, portion)
	var width := lerpf(WIDTHS[stage_num - 1], WIDTHS[stage_num], width_blend)
	var ridge := smoothstep(RIDGE_START - 0.08, RIDGE_START, portion) * (1.0 - smoothstep(RIDGE_END, RIDGE_END + 0.09, portion))
	return (width - ridge * 0.38) * ROAD_WIDTH_SCALE * 0.5

func bay_crest_fallaway_at(distance: float) -> float:
	var index := _crest_stations.bsearch(distance + 6.0, false) - 1
	if index < 0:
		return 0.0
	var offset := distance - _crest_stations[index]
	return smoothstep(-6.0, 7.0, offset) * (1.0 - smoothstep(47.0, 84.0, offset))

func edge_at(distance: float, side: float) -> float:
	var roughness := 0.05 * sin(distance * 0.39 + side * 3.17)
	roughness += 0.055 * sin(distance * 0.135 - side * 1.25)
	var bite := 0.13 * pow(0.5 + 0.5 * sin(distance * 0.87 + side * 13.4), 6.0)
	return half_width_at(distance) + 0.27 + roughness - bite

func wall_at(distance: float, side: float) -> float:
	var stage_num := stage_at(distance)
	var portion := _stage_portion(distance, stage_num)
	var wall := 0.0
	for band: Vector3 in STAGES[stage_num - 1].walls:
		if side == band.z:
			var section := smoothstep(band.x, band.x + 0.055, portion) * (1.0 - smoothstep(band.y - 0.055, band.y, portion))
			wall = maxf(wall, section)
	var approach := smoothstep(GATE_APPROACH, GATE_APPROACH + 20.0, gate_at(stage_num) - distance)
	var departure := smoothstep(GATE_DEPARTURE, GATE_DEPARTURE + 20.0, distance - stage_start(stage_num)) if stage_num > 1 else 1.0
	return wall * approach * departure

func is_crest_vista(distance: float) -> bool:
	var index := _crest_stations.bsearch(distance + 24.0, false) - 1
	return index >= 0 and distance <= _crest_stations[index] + 64.0

func project_distance(point: Vector3, hint: float) -> float:
	var result := hint
	for index in 4:
		var station := frame_at(result)
		var forward := -station.basis.z
		forward.y = 0.0
		var difference := point - station.origin
		result = clampf(result + difference.dot(forward) / forward.length_squared(), -ROLL_IN, length + RUNOUT)
	return result

func _stage_portion(distance: float, stage_num: int) -> float:
	return clampf(inverse_lerp(stage_start(stage_num), stage_end(stage_num), distance), 0.0, 1.0)

func _slope(station: float, run: float, definition: Dictionary) -> float:
	var portion := station / run
	var grade := 0.246
	var plunge := smoothstep(0.13, 0.32, portion) * (1.0 - smoothstep(0.62, 0.88, portion))
	grade += plunge * (float(definition.plunge) + 0.012 * sin(station * 0.025))
	for crest: float in definition.crests:
		var offset := station - crest * run
		var approach := smoothstep(-25.0, -11.0, offset) * (1.0 - smoothstep(0.0, 2.8, offset))
		var lip := smoothstep(-0.65, 2.8, offset) * (1.0 - smoothstep(13.0, 24.0, offset))
		var landing := smoothstep(22.0, 34.0, offset) * (1.0 - smoothstep(65.0, 84.0, offset))
		grade = lerpf(grade, 0.055, approach)
		grade = lerpf(grade, 0.15, landing)
		grade = lerpf(grade, 0.72, lip)
	return grade

func build_section(stage_num: int, parent: Node3D, checkpoint: Callable = Callable()) -> void:
	var asphalt := ShaderMaterial.new()
	asphalt.shader = ROAD_SHADER
	asphalt.set_shader_parameter("course_length", length)
	var previous_gate := stage_start(stage_num) if stage_num > 1 else -1000.0
	asphalt.set_shader_parameter("gate_stations", Vector2(previous_gate, gate_at(stage_num)))
	var first := -ROLL_IN if stage_num == 1 else stage_start(stage_num)
	var last := length + RUNOUT if stage_num == STAGE_COUNT else stage_end(stage_num)
	var segments := ceili((last - first) / SAMPLE_SPACING)
	await _build_asphalt(first, last, segments, asphalt, parent, checkpoint)
	_build_gate(stage_num, parent)

func _build_asphalt(first: float, last: float, segments: int, asphalt: ShaderMaterial, parent: Node3D, checkpoint: Callable) -> void:
	for start in range(0, segments, MESH_CHUNK_SIZE):
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		var end := mini(start + MESH_CHUNK_SIZE, segments)
		for i in range(start, end + 1):
			var distance := lerpf(first, last, i / float(segments))
			var frame := frame_at(distance)
			var width := half_width_at(distance)
			for side: float in [-1.0, 1.0]:
				var chip := pow(0.5 + 0.5 * sin(distance * 1.67 + side), 3.0)
				chip *= 0.047 + 0.12 * pow(0.5 + 0.5 * sin(distance * 0.38 - side * 2.1), 4.0)
				var across := side * (width - chip)
				points.append(frame * Vector3(across, 0, 0))
				normals.append(frame.basis.y)
				uv.append(Vector2(across, distance))
				colors.append(Color.BLACK if side < 0.0 else Color.RED)
			if i < end:
				var index := (i - start) * 2
				indices.append_array(PackedInt32Array([index, index + 2, index + 1, index + 1, index + 2, index + 3]))

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, asphalt)
		var ribbon := MeshInstance3D.new()
		ribbon.name = "Asphalt"
		ribbon.mesh = mesh
		parent.add_child(ribbon)
		if checkpoint.is_valid():
			await checkpoint.call()

func _build_gate(stage_num: int, parent: Node3D) -> void:
	var gate := Node3D.new()
	gate.name = "FinishGate" if stage_num == STAGE_COUNT else "CheckpointGate"
	gate.transform = frame_at(gate_at(stage_num))
	parent.add_child(gate)
	var width := half_width_at(gate_at(stage_num)) + 0.20
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#263637")
	steel.metallic = 0.35
	steel.roughness = 0.56
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color("#ff6930")
	orange.roughness = 0.71
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#fff1cf")
	for side in [-1.0, 1.0]:
		_gate_piece(gate, Vector3(side * width, 2.3, 0), Vector3(0.22, 4.6, 0.24), orange)
		_gate_piece(gate, Vector3(side * width, 1.20, 0), Vector3(0.23, 0.58, 0.25), enamel)
	_gate_piece(gate, Vector3(0, 4.5, 0), Vector3(width * 2.0 + 0.22, 0.49, 0.25), orange)
	_gate_piece(gate, Vector3(0, 4.5, 0.04), Vector3(2.92, 0.58, 0.26), steel)
	var sign := Label3D.new()
	sign.text = "FINISH" if stage_num == STAGE_COUNT else "STAGE  %d" % (stage_num + 1)
	sign.position = Vector3(0, 4.5, 0.18)
	sign.font_size = 80
	sign.pixel_size = 0.0045
	sign.outline_size = 0
	sign.modulate = Color("#fff4d7")
	gate.add_child(sign)

func _gate_piece(parent: Node3D, center: Vector3, dimensions: Vector3, material: Material) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	piece.mesh = box
	piece.position = center
	piece.material_override = material
	parent.add_child(piece)
