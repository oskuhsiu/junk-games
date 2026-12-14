extends RacingTrack

const Pit = preload("res://f1/pit_lane.gd")
const HALF := 8.0
const EDGE := 21.0
const TURNS := [
	Vector3(0, 55, -820), Vector3(510, 40, -820), Vector3(510, 40, -720),
	Vector3(200, 88, -720), Vector3(200, 110, -455), Vector3(480, 90, -215),
	Vector3(300, 125, 30), Vector3(600, 120, 260), Vector3(600, 130, 510),
	Vector3(0, 90, 510)
]

var frames: Array[Transform3D] = []
var spacing: float
var gates: Array[Dictionary] = []
var entries := PackedFloat32Array()
var lights: Array[MeshInstance3D] = []


func _ready() -> void:
	_build_curve()
	_build_road()
	_scenery()
	_build_start()
	Pit.build(self)


func _build_curve() -> void:
	road_width = HALF * 2.0
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	curve.add_point(Vector3.ZERO)
	for i in TURNS.size():
		var point: Vector3 = TURNS[i] * Vector3(1, 0, 1)
		var incoming: Vector3 = (point - TURNS[i - 1] * Vector3(1, 0, 1)).normalized()
		var outgoing: Vector3 = (TURNS[(i + 1) % TURNS.size()] * Vector3(1, 0, 1) - point).normalized()
		var angle := incoming.angle_to(outgoing)
		var trim: float = TURNS[i].y * tan(angle * 0.5)
		var arm: float = TURNS[i].y * 4.0 / 3.0 * tan(angle * 0.25)
		curve.add_point(point - incoming * trim, Vector3.ZERO, incoming * arm)
		curve.add_point(point + outgoing * trim, -outgoing * arm)
	curve.closed = true
	track_length = curve.get_baked_length()
	var count := ceili(track_length / 3.0)
	spacing = track_length / count
	for i in count:
		frames.append(_local_transform(i * spacing))
	_add_gate(0, 0)
	for i in TURNS.size():
		var start := curve.get_closest_offset(curve.get_point_position(2 * i + 1))
		var finish := curve.get_closest_offset(curve.get_point_position(2 * i + 2))
		entries.append(start)
		_add_gate((start + finish) * 0.5, 1 if i == 2 else (2 if i == 6 else 0))


func _add_gate(at: float, sector: int) -> void:
	checkpoint_offsets.append(at)
	gates.append({"distance": at, "frame": sample_transform(at), "half_width": EDGE, "sector": sector})


func grid(index: int) -> Transform3D:
	return sample_transform(-10.0 - index * 8.0).translated_local(Vector3(-3 if index % 2 == 0 else 3, 0, 0))


func curvature(distance: float) -> float:
	var i := roundi(distance / spacing)
	var a := frames[posmod(i - 2, frames.size())]
	var b := frames[posmod(i + 2, frames.size())]
	return -a.basis.z.signed_angle_to(b.basis.z, Vector3.UP) / (4.0 * spacing)


func surface(point: Vector3, previous: float) -> Dictionary:
	var i := roundi(previous / spacing)
	var distance := i * spacing
	var best := INF
	for j in range(i - 4, i + 5):
		var frame := frames[posmod(j, frames.size())]
		var delta := point - frame.origin
		var along := clampf(-frame.basis.z.dot(delta), -spacing * 0.5, spacing * 0.5)
		var error := (delta + frame.basis.z * along).length_squared()
		if error < best:
			best = error
			distance = j * spacing + along
	var frame := sample_transform(distance)
	var lateral := frame.basis.x.dot(point - frame.origin)
	var edge := absf(lateral) - HALF
	var normal := Vector3.UP
	var height := 0.0
	var material := "asphalt"
	var grip := 1.0
	var at := Pit.offset(distance, track_length)
	if at > Pit.ENTRY and at < Pit.EXIT and lateral > HALF and lateral < 19.0:
		material = "pit"
	elif edge > 0.0 and edge < 1.6:
		material = "kerb"
		grip = 0.86
		height = minf(edge, 1.6 - edge) * 0.085
		normal = (Vector3.UP - frame.basis.x * signf(lateral) * signf(0.8 - edge) * 0.085).normalized()
	elif edge >= 1.6:
		material = "runoff" if edge <= 7.0 else "grass"
		grip = 0.7 if edge <= 7.0 else 0.42
	return {"distance": distance, "lateral": lateral, "normal": normal, "height": height,
		"material": material, "grip": grip, "half_width": HALF, "curvature": curvature(distance)}


func _build_road() -> void:
	var grass := _material("grass", Color("507b53"))
	var ground := _box("Infield", Vector3(3800, 0.2, 3800), Vector3(300, -0.13, 0), grass)
	ground.create_trimesh_collision()
	var asphalt := ShaderMaterial.new()
	asphalt.shader = Asphalt
	var paint := _material("paint", Color("fff9e7"))
	var red := _material("red", Color("ed3925"))
	var dark := _material("wall", Color("192f42"))
	var shoulders := _material("shoulders", Color("778388"))
	var mint := _material("mint", Color("1cd9b3"))
	var strips := {}
	for mat in [asphalt, paint, red, dark, shoulders, mint]:
		strips[mat] = [PackedVector3Array(), PackedVector3Array()]
	for i in frames.size():
		var a := frames[i]
		var b := frames[(i + 1) % frames.size()]
		_strip(strips[asphalt], a, b, -HALF, 0, HALF, 0)
		for side: float in [-1.0, 1.0]:
			_strip(strips[paint], a, b, side * (HALF - 0.18), 0.008, side * HALF, 0.008)
			var at := Pit.offset((i + 0.5) * spacing, track_length)
			if side > 0 and at > Pit.ENTRY and at < Pit.EXIT:
				_strip(strips[shoulders], a, b, HALF, 0, 19.0, 0)
				_strip(strips[paint], a, b, 18.8, 0.008, 19.0, 0.008)
			else:
				var kerb: Array = strips[red if i % 2 else paint]
				_strip(kerb, a, b, side * HALF, 0, side * (HALF + 0.8), 0.068)
				_strip(kerb, a, b, side * (HALF + 0.8), 0.068, side * (HALF + 1.6), 0)
				_strip(strips[shoulders], a, b, side * (HALF + 1.6), 0, side * (HALF + 7.0), 0)
				_strip(strips[mint], a, b, side * (HALF + 1.6), 0.008, side * (HALF + 2.4), 0.008)
			var wall := side * EDGE
			_strip(strips[dark], a, b, wall, -0.05, wall, 1.45)
			_strip(strips[paint if i % 6 < 3 else mint], a, b, wall - side * 0.025, 0.8, wall - side * 0.025, 1.35)
	for mat: Material in strips:
		_mesh("Ribbon", strips[mat][0], strips[mat][1], mat, mat == dark)
	for i in [0, 1, 3, 7, 9]:
		for m in [200, 150, 100, 50]:
			var frame := sample_transform(entries[i] - m)
			frame = frame.translated_local(Vector3(-11.8 if curvature(entries[i] + 15.0) > 0.0 else 11.8, 1.4, 0))
			_box("Board", Vector3(3.7, 2.4, 0.2), frame.origin, paint).basis = frame.basis
			_sign(frame, str(m), 0.014, dark.albedo_color)


func _strip(buffer: Array, a: Transform3D, b: Transform3D, x: float, y: float, u: float, v: float) -> void:
	var p := Vector3(x, y, 0)
	var q := Vector3(u, v, 0)
	if x > u or (x == u and x < 0):
		_quad(buffer[0], buffer[1], a * q, a * p, b * p, b * q)
	else:
		_quad(buffer[0], buffer[1], a * p, a * q, b * q, b * p)


func _sign(frame: Transform3D, text: String, scale_factor: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.pixel_size = scale_factor
	label.font_size = 110
	label.modulate = tint
	label.outline_size = 0
	label.transform = frame.translated_local(Vector3(0, 0, 0.14))
	add_child(label)


func _build_start() -> void:
	var white: Material = _materials.paint
	var navy: Material = _materials.wall
	for i in 32:
		_box("Flag", Vector3(1, 0.02, 0.66), Vector3(i % 16 - 7.5, 0, 0.33 if i < 16 else -0.33), white if (i + int(i / 16.0)) % 2 else navy)
	for index in 4:
		var frame := grid(index)
		_box("Grid", Vector3(2.6, 0.02, 0.12), frame * Vector3(0, 0, -2.9), white)
		for side in [-1, 1]:
			_box("Grid", Vector3(0.12, 0.02, 1.4), frame * Vector3(side * 1.24, 0, -2.2), white)
	for side in [-1, 1]:
		_box("Pier", Vector3(1, 7, 1.3), Vector3(19 * side, 3.5, 0), navy).create_trimesh_collision()
	_box("Bridge", Vector3(39, 2.6, 1.4), Vector3(0, 7, 0), navy)
	_box("Trim", Vector3(39, 0.22, 1.5), Vector3(0, 8.3, 0), _materials.mint)
	_sign(Transform3D(Basis.IDENTITY, Vector3(0, 7, 0.66)), "A T L A S     /     C I R C U I T", 0.018, Color.WHITE)
	for i in 5:
		var light := _box("Light", Vector3(0.7, 0.7, 0.25), Vector3((i - 2) * 0.85, 5.35, 0), _materials.red)
		light.visible = false
		lights.append(light)


func _scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 974
	var peaks: Array[Transform3D] = []
	for i in 48:
		var angle := i * TAU / 48.0
		var height := rng.randf_range(120, 390)
		var center := Vector3(300, height * 0.5 - 15, -150) + Vector3(sin(angle), 0, cos(angle)) * 1450.0
		peaks.append(Transform3D(Basis.from_scale(Vector3(680, height, 680)), center))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.075
	cone.height = 1
	cone.radial_segments = 6
	_multimesh("Ridge", cone, peaks, _material("haze", Color("7293ac")))
	var trees: Array[Transform3D] = []
	for i in range(0, frames.size(), 3):
		var side := 1.0 if sin(i * 0.04) > 0.0 else -1.0
		var height := rng.randf_range(6, 18)
		var at := frames[i] * Vector3(side * rng.randf_range(31, 40), height * 0.5, 0)
		trees.append(Transform3D(Basis.from_scale(Vector3(7, height, 7)), at))
	_multimesh("Pines", cone, trees, _material("pines", Color("23605a")))
	for distance in [30, 138, 562, 1110, 1960, 3450]:
		var frame := sample_transform(distance)
		for row in 6:
			var center := frame * Vector3(-24 - row, row * 1.25, 0)
			_box("Stand", Vector3(2, 2.0, 98), center, _materials.mint if row % 2 else _materials.wall).basis = frame.basis
		_box("Canopy", Vector3(13, 0.6, 100), frame * Vector3(-25, 11, 0), _materials.paint).basis = frame.basis * Basis(Vector3.BACK, 0.12)
		for column in range(-45, 46, 15):
			_box("Pillar", Vector3(0.7, 11, 0.7), frame * Vector3(-30, 5, column), _materials.wall).basis = frame.basis
