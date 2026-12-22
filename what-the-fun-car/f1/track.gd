extends RacingTrack

const Venue = preload("res://f1/atlas.gd")
const Pit = preload("res://f1/pit_lane.gd")
const HALF := 8.0
const EDGE := 21.0
const TURNS := [
	Vector3(0, 55, -820), Vector3(510, 40, -820), Vector3(510, 40, -720),
	Vector3(200, 88, -720), Vector3(200, 110, -455), Vector3(480, 90, -215),
	Vector3(300, 125, 30), Vector3(600, 120, 260), Vector3(600, 130, 510),
	Vector3(0, 90, 510)
]

var grain: Texture2D
var frames: Array[Transform3D] = []
var spacing: float
var gates: Array[Dictionary] = []
var entries := PackedFloat32Array()
var lights: Array[MeshInstance3D] = []
var _colored_boxes := StandardMaterial3D.new()


func _ready() -> void:
	_colored_boxes.roughness = 0.94
	_colored_boxes.vertex_color_use_as_albedo = true
	_colored_boxes.vertex_color_is_srgb = true
	_build_curve()
	_build_road()
	Venue.new().build(self)
	_build_start()
	Pit.build(self)


func light_circuit(environment: Environment, sun: DirectionalLight3D) -> void:
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://f1/atlas_sky.gdshader")
	environment.sky = Sky.new()
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.sky.sky_material = sky
	environment.ambient_light_color = Color("dee6ff")
	environment.ambient_light_energy = 0.42
	environment.ambient_light_sky_contribution = 0.24
	environment.tonemap_exposure = 1.0
	environment.fog_light_color = Color("d7d4d7")
	environment.fog_density = 0.00052
	sun.rotation_degrees = Vector3(-37, 57, 0)
	sun.light_color = Color("ffe7c7")
	sun.light_energy = 0.76
	sun.directional_shadow_max_distance = 155.0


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


func _pavement(tint: Color, circuit := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://f1/atlas_surface.gdshader")
	material.set_shader_parameter("stone", grain)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("circuit", circuit)
	return material


func _build_road() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.46
	noise.fractal_octaves = 2
	var image := noise.get_image(256, 256)
	image.generate_mipmaps()
	grain = ImageTexture.create_from_image(image)
	var grass := _pavement(Color("5d793e"))
	var ground := _box("Infield", Vector3(3800, 0.2, 3800), Vector3(300, -0.13, 0), grass)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.create_trimesh_collision()
	var paint := _material("paint", Color("f9f5ed"))
	var red := _material("red", Color("e5261d"))
	var dark := _material("wall", Color("282933"))
	var shoulders := _pavement(Color("7b7a76"))
	var ochre := _material("ochre", Color("f6b021"))
	var strips := {}
	for mat in [paint, red, dark, shoulders, ochre]:
		strips[mat] = [PackedVector3Array(), PackedVector3Array()]
	var asphalt := SurfaceTool.new()
	asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	asphalt.set_material(_pavement(Color("4c4e52"), true))
	asphalt.set_normal(Vector3.UP)
	for i in range(frames.size() + 1):
		var distance := i * spacing
		var turn := curvature(distance)
		var approach := curvature(distance + 45.0) + curvature(distance - 45.0)
		var lane := clampf(turn * 80 - approach * 34, -1, 1) * 2.0
		for side: float in [-HALF, HALF]:
			asphalt.set_uv(Vector2(side, distance))
			asphalt.set_uv2(Vector2(side - lane, minf(1.0, 65.0 * (absf(turn) + absf(approach)))))
			asphalt.add_vertex(frames[i % frames.size()] * Vector3(side, 0, 0))
		if i > 0:
			for index in [-2, 1, -1, -2, 0, 1]:
				asphalt.add_index(i * 2 + index)
	var road := MeshInstance3D.new()
	road.name = "Tarmac"
	road.mesh = asphalt.commit()
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)
	for i in frames.size():
		var a := frames[i]
		var b := frames[(i + 1) % frames.size()]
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
				_strip(strips[ochre], a, b, side * (HALF + 1.6), 0.008, side * (HALF + 2.04), 0.008)
			var wall := side * EDGE
			_strip(strips[dark], a, b, wall, -0.05, wall, 1.45)
			_strip(strips[paint if i % 12 < 6 else red], a, b, wall - side * 0.035, 0.16, wall - side * 0.035, 1.38)
	for mat: Material in strips:
		var strip := _mesh("Ribbon", strips[mat][0], strips[mat][1], mat, mat == dark)
		if mat != dark:
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in [0, 1, 3, 7, 9]:
		var outside := -11.8 if curvature(entries[i] + 15.0) > 0.0 else 11.8
		for m in [200, 150, 100, 50]:
			var frame := sample_transform(entries[i] - m)
			var positions := [outside, -outside] if i == 3 and m >= 150 else [outside]
			for lateral in positions:
				var board := frame.translated_local(Vector3(lateral, 1.4, 0))
				_box("Board", Vector3(3.7, 2.4, 0.2), board.origin, paint).basis = board.basis
				_sign(board, str(m), 0.014, dark.albedo_color)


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


func _color_box_batch(name_value: String, transforms: Array[Transform3D], colors: PackedColorArray) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = BoxMesh.new()
	instances.instance_count = transforms.size()
	for index in transforms.size():
		instances.set_instance_transform(index, transforms[index])
		instances.set_instance_color(index, colors[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = name_value
	instance.multimesh = instances
	instance.material_override = _colored_boxes
	add_child(instance)


func _build_start() -> void:
	var white_color: Color = _materials.paint.albedo_color
	var navy_color: Color = _materials.wall.albedo_color
	var flat_xforms: Array[Transform3D] = []
	var flat_colors := PackedColorArray()
	var flag_scale := Basis.from_scale(Vector3(1, 0.02, 0.66))
	for i in 32:
		flat_xforms.append(Transform3D(flag_scale, Vector3(i % 16 - 7.5, 0, 0.33 if i < 16 else -0.33)))
		flat_colors.append(white_color if (i + int(i / 16.0)) % 2 else navy_color)
	var front_scale := Basis.from_scale(Vector3(2.6, 0.02, 0.12))
	var side_scale := Basis.from_scale(Vector3(0.12, 0.02, 1.4))
	for index in 4:
		var frame := grid(index)
		flat_xforms.append(Transform3D(front_scale, frame * Vector3(0, 0, -2.9)))
		flat_colors.append(white_color)
		for side in [-1, 1]:
			flat_xforms.append(Transform3D(side_scale, frame * Vector3(side * 1.24, 0, -2.2)))
			flat_colors.append(white_color)
	_color_box_batch("StartMarkings", flat_xforms, flat_colors)
	var navy: Material = _materials.wall

	for side in [-1, 1]:
		_box("Pier", Vector3(1, 7, 1.3), Vector3(19 * side, 3.5, 0), navy).create_trimesh_collision()
	_box("Bridge", Vector3(39, 2.6, 1.4), Vector3(0, 7, 0), navy)
	_box("Trim", Vector3(39, 0.22, 1.5), Vector3(0, 8.3, 0), _materials.red)
	_sign(Transform3D(Basis.IDENTITY, Vector3(0, 7, 0.66)), "A T L A S     /     C I R C U I T", 0.018, Color.WHITE)
	for i in 5:
		var light := _box("Light", Vector3(0.7, 0.7, 0.25), Vector3((i - 2) * 0.85, 5.35, 0), _materials.red)
		light.visible = false
		lights.append(light)
