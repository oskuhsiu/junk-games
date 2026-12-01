extends Node3D

const ROAD_SHADER := preload("res://scripts/world/shaders/asphalt.gdshader")
const STAGE_COUNT := 10
const STAGES := [
	{
		"name": "Sunward",
		"planar_m": 1185.0,
		"drop_m": 350.0,
		"ridge_boost": 0.31,
		"widths": Vector2(4.8, 4.4),
		"x": [0, -24, -46, -8, 56, 76, 36, -75, -150, -375, -600, -640, -585, -520, -460, -445],
		"z": [0, -70, -155, -246, -330, -418, -503, -630, -710, -940, -1145, -1085, -1020, -990, -1050, -1230],
		"crests": [0.62],
		"rocks": [0.34, 0.92]
	},
	{
		"name": "Twin Valleys",
		"planar_m": 1192.0,
		"drop_m": 360.0,
		"ridge_boost": 0.44,
		"widths": Vector2(4.3, 4.2),
		"x": [0, 31, 66, 15, -50, -68, -11, -74, -151, -329, -506, -547, -489, -423, -363, -349],
		"z": [0, -76, -151, -242, -326, -408, -501, -607, -690, -844, -973, -911, -844, -813, -874, -1056],
		"crests": [0.34, 0.76],
		"rocks": [0.13, 0.27, 0.43, 0.72, 0.90]
	},
	{
		"name": "Needle Bend",
		"planar_m": 1200.0,
		"drop_m": 368.0,
		"ridge_boost": 0.41,
		"widths": Vector2(4.2, 4.1),
		"x": [0, -39, -64, -3, 72, 48, -29, -82, -160, -359, -559, -601, -543, -478, -416, -402],
		"z": [0, -77, -158, -244, -330, -414, -501, -612, -695, -923, -1126, -1063, -995, -962, -1025, -1211],
		"crests": [0.34, 0.76],
		"rocks": [0.11, 0.23, 0.34, 0.46, 0.69, 0.76, 0.91]
	},
	{
		"name": "Ochre Chicane",
		"planar_m": 1208.0,
		"drop_m": 378.0,
		"ridge_boost": 0.47,
		"widths": Vector2(4.1, 4.0),
		"x": [0, 46, 27, -55, -85, -12, 68, -71, -149, -327, -505, -548, -489, -422, -360, -346],
		"z": [0, -74, -158, -239, -321, -404, -492, -598, -681, -884, -1060, -995, -927, -895, -956, -1143],
		"crests": [0.34, 0.76],
		"rocks": [0.10, 0.19, 0.30, 0.39, 0.48, 0.66, 0.72, 0.87, 0.93]
	},
	{
		"name": "High Spine",
		"planar_m": 1216.0,
		"drop_m": 388.0,
		"ridge_boost": 0.50,
		"widths": Vector2(3.9, 3.85),
		"x": [0, -38, -79, -8, 69, 21, -72, -85, -160, -362, -562, -603, -545, -478, -416, -401],
		"z": [0, -72, -153, -235, -320, -405, -489, -594, -677, -980, -1256, -1191, -1123, -1089, -1152, -1340],
		"crests": [0.3, 0.45, 0.76],
		"rocks": [0.10, 0.16, 0.23, 0.28, 0.46, 0.51, 0.55, 0.72, 0.77, 0.91, 0.95]
	},
	{
		"name": "Saltwind",
		"planar_m": 1224.0,
		"drop_m": 398.0,
		"ridge_boost": 0.44,
		"widths": Vector2(3.85, 3.78),
		"x": [0, 54, 18, -78, -35, 72, 31, -78, -156, -334, -513, -556, -497, -429, -367, -353],
		"z": [0, -73, -151, -232, -313, -395, -479, -581, -665, -967, -1242, -1177, -1107, -1073, -1137, -1325],
		"crests": [0.3, 0.45, 0.76],
		"rocks": [0.09, 0.15, 0.21, 0.26, 0.30, 0.46, 0.50, 0.55, 0.58, 0.72, 0.76, 0.79, 0.91, 0.95]
	},
	{
		"name": "Fracture",
		"planar_m": 1232.0,
		"drop_m": 408.0,
		"ridge_boost": 0.43,
		"widths": Vector2(3.78, 3.7),
		"x": [0, -52, -21, 77, 32, -79, -40, -90, -166, -393, -618, -660, -601, -534, -470, -456],
		"z": [0, -70, -146, -227, -308, -390, -473, -589, -672, -1049, -1398, -1332, -1262, -1227, -1291, -1481],
		"crests": [0.3, 0.45, 0.72],
		"rocks": [0.08, 0.13, 0.18, 0.23, 0.28, 0.43, 0.48, 0.52, 0.56, 0.69, 0.73, 0.77, 0.88, 0.91, 0.94, 0.97]
	},
	{
		"name": "Sky Knife",
		"planar_m": 1240.0,
		"drop_m": 418.0,
		"ridge_boost": 0.34,
		"widths": Vector2(3.6, 3.53),
		"x": [0, 58, 12, -79, -20, 75, 8, -84, -164, -367, -571, -615, -554, -485, -420, -405],
		"z": [0, -68, -144, -225, -305, -385, -467, -575, -660, -887, -1086, -1018, -947, -911, -977, -1168],
		"crests": [0.24, 0.39, 0.53, 0.76],
		"rocks": [0.08, 0.12, 0.16, 0.20, 0.24, 0.39, 0.43, 0.56, 0.60, 0.64, 0.76, 0.79, 0.82, 0.90, 0.92, 0.94, 0.96, 0.98]
	},
	{
		"name": "Headland Rush",
		"planar_m": 1248.0,
		"drop_m": 428.0,
		"ridge_boost": 0.31,
		"widths": Vector2(3.5, 3.45),
		"x": [0, -60, -8, 83, 21, -88, -17, -91, -170, -373, -574, -619, -558, -489, -423, -408],
		"z": [0, -67, -141, -220, -301, -381, -461, -576, -662, -913, -1136, -1067, -994, -958, -1024, -1216],
		"crests": [0.24, 0.39, 0.53, 0.76],
		"rocks": [0.07, 0.105, 0.14, 0.18, 0.22, 0.25, 0.38, 0.415, 0.45, 0.55, 0.59, 0.63, 0.74, 0.77, 0.80, 0.89, 0.91, 0.93, 0.95, 0.97, 0.985]
	},
	{
		"name": "Drop Line",
		"planar_m": 1256.0,
		"drop_m": 440.0,
		"ridge_boost": 0.31,
		"widths": Vector2(3.45, 3.4),
		"x": [0, 62, 4, -88, -19, 88, 3, -88, -169, -372, -577, -623, -561, -491, -425, -410],
		"z": [0, -65, -139, -217, -296, -375, -456, -565, -651, -902, -1125, -1055, -981, -944, -1011, -1204],
		"crests": [0.24, 0.39, 0.53, 0.76],
		"rocks": [0.065, 0.095, 0.125, 0.155, 0.185, 0.215, 0.24, 0.37, 0.40, 0.43, 0.445, 0.54, 0.57, 0.60, 0.63, 0.735, 0.765, 0.795, 0.885, 0.905, 0.925, 0.945, 0.96, 0.975, 0.987]
	},
]
const SUMMIT_ALTITUDE := 600.0
const ROLL_IN := 18.0
const RUNOUT := 36.0
const SAMPLE_SPACING := 0.45
const MESH_CHUNK_SIZE := 240

var stage := 1
var length: float
var rocks: Array[Dictionary] = []
var _frames: Array[Transform3D] = []
var _crest_stations := PackedFloat32Array()
var _section_step: float
var _definition: Dictionary

func build(stage_num: int = 1, checkpoint: Callable = Callable()) -> void:
	assert(stage_num >= 1 and stage_num <= STAGE_COUNT)
	stage = stage_num
	_definition = STAGES[stage - 1]
	for child in get_children():
		child.free()
	var plan := Curve3D.new()
	plan.bake_interval = 0.3
	var bends: Array[Vector2] = []
	for i in _definition.x.size():
		bends.append(Vector2(_definition.x[i], _definition.z[i]))
	for i in bends.size():
		var previous := bends[maxi(0, i - 1)]
		var following := bends[mini(bends.size() - 1, i + 1)]
		var handle := (following - previous) / (4.0 if i >= 8 else 6.5)
		plan.add_point(Vector3(bends[i].x, 0, bends[i].y), -Vector3(handle.x, 0, handle.y), Vector3(handle.x, 0, handle.y))
	var source_length := plan.get_baked_length()
	var scale_factor: float = _definition.planar_m / source_length
	var run: float = _definition.planar_m
	var origin := Vector3(24.0 - stage * 2.0, 0.0, -550.0 - stage * 4.0)
	var crest_origins := PackedVector3Array()
	var crest_headings := PackedVector3Array()
	for crest: float in _definition.crests:
		var lip := crest * source_length
		crest_origins.append(origin + plan.sample_baked(lip, true) * scale_factor)
		crest_headings.append(plan.sample_baked(lip - 15.0, true).direction_to(plan.sample_baked(lip + 58.0, true)))
	var count := ceili(run / SAMPLE_SPACING)
	var raw_points := PackedVector3Array()
	var accumulated := PackedFloat32Array()
	raw_points.resize(count + 1)
	accumulated.resize(count + 1)
	var increment := run / float(count)
	var height := 0.0
	for i in range(count + 1):
		var station := i * increment
		var point := origin + plan.sample_baked(station / scale_factor, true) * scale_factor
		for crest_index in _definition.crests.size():
			var offset: float = station - _definition.crests[crest_index] * run
			var straight := smoothstep(-48.0, -15.0, offset) * (1.0 - smoothstep(78.0, 112.0, offset))
			point = point.lerp(crest_origins[crest_index] + crest_headings[crest_index] * offset, straight)
		if i > 0:
			var previous := raw_points[i - 1]
			var planar_step := Vector2(point.x - previous.x, point.z - previous.z).length()
			height -= planar_step * _slope(station - increment * 0.5, run)
		point.y = height
		raw_points[i] = point
		if checkpoint.is_valid() and i % 300 == 299:
			await checkpoint.call()
	var height_scale: float = _definition.drop_m / -height
	for i in range(count + 1):
		raw_points[i].y = SUMMIT_ALTITUDE + raw_points[i].y * height_scale
		if i > 0:
			accumulated[i] = accumulated[i - 1] + raw_points[i].distance_to(raw_points[i - 1])
		if checkpoint.is_valid() and i % 300 == 299:
			await checkpoint.call()
	length = accumulated[count]
	_crest_stations.clear()
	for crest: float in _definition.crests:
		var index := crest * count
		_crest_stations.append(lerpf(accumulated[floori(index)], accumulated[ceili(index)], fposmod(index, 1.0)))
	var center := PackedVector3Array()
	var segments := ceili(length / SAMPLE_SPACING)
	_section_step = length / float(segments)
	center.resize(segments + 1)
	var source := 0
	for i in range(segments + 1):
		var station := i * _section_step
		while source < count - 1 and accumulated[source + 1] < station:
			source += 1
		var amount := inverse_lerp(accumulated[source], accumulated[source + 1], station)
		center[i] = raw_points[source].lerp(raw_points[source + 1], amount)
		if checkpoint.is_valid() and i % 300 == 299:
			await checkpoint.call()
	_frames.resize(segments + 1)
	for i in range(segments + 1):
		var previous := center[maxi(0, i - 2)]
		var following := center[mini(segments, i + 2)]
		var forward := previous.direction_to(following)
		var across := forward.cross(Vector3.UP).normalized()
		var past := center[maxi(0, i - 20)].direction_to(center[maxi(1, i)])
		var ahead := center[mini(segments - 1, i)].direction_to(center[mini(segments, i + 20)])
		var curvature := (ahead - past).dot(across) / 9.0
		var rise := clampf(-curvature * 6.5, -0.13, 0.13) + 0.012 * sin(i * _section_step * 0.061)
		across = across.rotated(forward, -rise)
		_frames[i] = Transform3D(Basis(across, across.cross(forward).normalized(), -forward), center[i])
		if checkpoint.is_valid() and i % 300 == 299:
			await checkpoint.call()
	rocks.clear()
	for i in _definition.rocks.size():
		var distance: float = _definition.rocks[i] * length
		var lane: float = [-0.48, 0.46, -0.12, 0.52, -0.44, 0.08][(i + stage - 1) % 6]
		if stage == 1 and i == 0:
			lane = -0.08
		elif stage > 1 and i == 1:
			var frame := frame_at(distance)
			lane = -0.72 if frame.basis.x.x > 0.0 else 0.72
		rocks.append({"distance_m": distance, "lateral_m": lane * half_width_at(distance), "half_width_m": 0.45 if stage > 1 and i == 1 else 0.45 + 0.04 * ((i + stage) % 4), "half_length_m": 0.58 + 0.045 * ((i * 3 + stage) % 4), "height_m": 0.45 + 0.035 * ((i + stage) % 5)})
	await _build_asphalt(checkpoint)
	_build_finish()

func get_stage_info() -> Dictionary:
	return {
		"stage": stage,
		"stage_count": STAGE_COUNT,
		"name": _definition.name,
		"course_length_m": length,
		"vertical_drop_m": frame_at(0.0).origin.y - frame_at(length).origin.y,
		"estimated_completion_s": length / 44.5,
		"road_start_width_m": _definition.widths.x,
		"ridge_width_m": _definition.widths.y,
		"ridge_start_m": length * 0.25,
		"ridge_end_m": length * 0.59,
		"crest_distances_m": _crest_stations.duplicate(),
		"rocks": rocks.duplicate(true)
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
	var narrow := maxf(_knife_edge_at(distance), smoothstep(0.68, 0.96, distance / length))
	return lerpf(_definition.widths.x, _definition.widths.y, narrow) * 0.5

func bay_crest_fallaway_at(distance: float) -> float:
	var offset := distance - _crest_stations[-1]
	return smoothstep(-6.0, 7.0, offset) * (1.0 - smoothstep(47.0, 84.0, offset))

func edge_at(distance: float, side: float) -> float:
	var roughness := 0.05 * sin(distance * 0.39 + side * 3.17)
	roughness += 0.055 * sin(distance * 0.135 - side * 1.25)
	var bite := 0.13 * pow(0.5 + 0.5 * sin(distance * 0.87 + side * 13.4), 6.0)
	return half_width_at(distance) + 0.27 + roughness - bite

func wall_at(distance: float) -> float:
	return 1.0 - smoothstep(0.237, 0.268, distance / length)

func is_crest_vista(distance: float) -> bool:
	for lip in _crest_stations:
		if distance >= lip - 24.0 and distance <= lip + 64.0:
			return true
	return false

func project_distance(point: Vector3, hint: float) -> float:
	var result := hint
	for i in 4:
		var station := frame_at(result)
		var forward := -station.basis.z
		forward.y = 0.0
		var difference := point - station.origin
		result = clampf(result + difference.dot(forward) / forward.length_squared(), -ROLL_IN, length + RUNOUT)
	return result

func _slope(station: float, run: float) -> float:
	var portion := station / run
	var grade := 0.263 + stage * 0.002 + 0.013 * sin(station * 0.013 + stage)
	var ridge := smoothstep(0.22, 0.25, portion) * (1.0 - smoothstep(0.58, 0.62, portion))
	grade += ridge * (_definition.ridge_boost + 0.018 * sin(station * 0.025))
	grade += 0.018 * smoothstep(0.87, 0.98, portion)
	for crest: float in _definition.crests:
		var offset := station - crest * run
		var approach := smoothstep(-25.0, -11.0, offset) * (1.0 - smoothstep(0.0, 2.8, offset))
		var plunge := smoothstep(-0.65, 2.8, offset) * (1.0 - smoothstep(13.0, 24.0, offset))
		var landing := smoothstep(22.0, 34.0, offset) * (1.0 - smoothstep(65.0, 84.0, offset))
		grade = lerpf(grade, 0.055, approach)
		grade = lerpf(grade, 0.15, landing)
		grade = lerpf(grade, 0.68 + stage * 0.016, plunge)
	return grade

func _knife_edge_at(distance: float) -> float:
	var portion := distance / length
	return smoothstep(0.22, 0.25, portion) * (1.0 - smoothstep(0.59, 0.63, portion))

func _build_asphalt(checkpoint: Callable = Callable()) -> void:
	var asphalt := ShaderMaterial.new()
	asphalt.shader = ROAD_SHADER
	asphalt.set_shader_parameter("course_length", length)
	var segments := ceili((length + ROLL_IN + RUNOUT) / SAMPLE_SPACING)
	var step := (length + ROLL_IN + RUNOUT) / float(segments)
	for start in range(0, segments, MESH_CHUNK_SIZE):
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		var end := mini(start + MESH_CHUNK_SIZE, segments)
		for i in range(start, end + 1):
			var distance := i * step - ROLL_IN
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
		add_child(ribbon)
		if checkpoint.is_valid():
			await checkpoint.call()

func _build_finish() -> void:
	var gate := Node3D.new()
	gate.name = "FinishGate"
	gate.transform = frame_at(length - 4.0)
	add_child(gate)
	var width := half_width_at(length - 4.0) + 0.20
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
	sign.text = "FINISH" if stage == STAGE_COUNT else "STAGE  %d" % (stage + 1)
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
