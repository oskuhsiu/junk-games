extends "res://scripts/course_scenery.gd"

const STEEL := Color("393943")
const SHELL := Color("eee9df")
const GLASS := Color("465675")
const SCARLET := Color("cf1f20")
const CHARCOAL := Color("201e25")
const CELL := 260.0
const CROWD := [SHELL, SCARLET, LAPIS, GOLD, CHARCOAL, Color("ee6f28"), Color("618bb6")]


func build(track: Node3D) -> void:
	_track = track
	_rng.seed = 974
	_mountains()
	_woodland()
	_paddock()
	_grandstands()
	_barriers()
	for batch: Dictionary in _batches.values():
		_track._color_box_batch("CircuitDetail", batch.transforms, batch.colors)


func _part(_kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	var cell := Vector2i(floori(center.x / CELL), floori(center.z / CELL))
	if not _batches.has(cell):
		var transforms: Array[Transform3D] = []
		_batches[cell] = {"transforms": transforms, "colors": PackedColorArray()}
	var batch: Dictionary = _batches[cell]
	batch.transforms.append(Transform3D(orientation * Basis.from_scale(size), center))
	batch.colors.append(tint)


func _mountains() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.0032
	noise.fractal_octaves = 6
	var terrain := SurfaceTool.new()
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://f1/atlas_ridge.gdshader")
	stone.set_shader_parameter("stone", _track.grain)
	terrain.set_material(stone)
	const SECTORS := 768
	for ring in 16:
		var radius := 855 + ring * 43
		for i in SECTORS:
			var angle := TAU * i / SECTORS
			var radial := Vector3(sin(angle), 0, cos(angle)) * radius
			var fold := noise.get_noise_2d(radial.x, radial.z)
			var crest := noise.get_noise_2d(radial.x * 0.54, radial.z * 0.54)
			var height := ring * (14.5 + 19.0 * crest + 10 * fold) - 25.0
			if ring > 2:
				height = maxf(height, ring * 4.5 + 35 * fold)
			terrain.add_vertex(Vector3(300, height, -150) + radial)
			if ring > 0:
				var here := ring * SECTORS + i
				var next := ring * SECTORS + (i + 1) % SECTORS
				for index in [here, here - SECTORS, next, next, here - SECTORS, next - SECTORS]:
					terrain.add_index(index)
	terrain.generate_normals()
	var mountains := MeshInstance3D.new()
	mountains.name = "Summits"
	mountains.mesh = terrain.commit()
	mountains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track.add_child(mountains)


func _cutout(image: Image) -> StandardMaterial3D:
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var cutout := StandardMaterial3D.new()
	cutout.albedo_texture = ImageTexture.create_from_image(image)
	cutout.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cutout.alpha_scissor_threshold = 0.42
	cutout.cull_mode = BaseMaterial3D.CULL_DISABLED
	cutout.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return cutout


func _canopy(tint: Color, pine: bool) -> Material:
	var image := Image.create_empty(160, 192, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(77, 66, 6, 126), Color("4f392c"))
	for branch in 130:
		var rise := branch / 130.0
		var width := (62.0 - 60 * rise) if pine else (53 * sqrt(1.0 - pow(2 * rise - 1, 2)))
		var x := 80.0 + width * _rng.randf_range(0.45 if pine else 0.0, 1.0) * (-1 if branch % 2 else 1)
		var y := lerpf(156 if pine else 134, 15, rise)
		var sun := clampf(rise * 0.5 + x * 0.004 + _rng.randf_range(-0.27, 0.27), 0, 1)
		var shade := tint.darkened(0.52).lerp(tint, sun)
		for leaf in 92:
			var px := lerpf(80, x, _rng.randf()) if pine else x
			var dx := _rng.randfn(0, 5.0 if pine else 8.4)
			var dy := _rng.randfn(0, 3.6 if pine else 7.2) - (absf(px - 80) * 0.21 if pine else 0.0)
			var value := shade * _rng.randf_range(0.74, 1.24)
			image.fill_rect(Rect2i(int(px + dx), int(y + dy), _rng.randi_range(2, 4), 3), Color(value, 1.0))
	var foliage := _cutout(image)
	foliage.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	foliage.billboard_keep_scale = true
	return foliage


func _woodland() -> void:
	var crown := QuadMesh.new()
	var colors := [Color("425132"), Color("65713c"), Color("849340"), Color("df9528"), Color("ba4c23")]
	var groups := []
	for i in colors.size():
		var trees: Array[Transform3D] = []
		groups.append(trees)
	for i in range(0, _track.frames.size(), 2):
		var frame: Transform3D = _track.frames[i]
		for side: int in [-1, 1]:
			if absf(frame.origin.z) < 195 and frame.origin.x < 1:
				continue
			var section := sin(0.032 * i) * side
			if section < -0.78:
				continue
			var offset := _rng.randf_range(35, 67)
			var point := frame * Vector3(side * offset, 0, 0)
			if not _clear_of_road(point, 30.0):
				continue
			var kind := clampi(roundi(section * 2 + 1.5) + _rng.randi_range(-1, 1), 0, 4)
			var height := _rng.randf_range(8.0, 19.0)
			var width := height * _rng.randf_range(0.45, 0.62) if kind < 2 else height * _rng.randf_range(0.7, 1.1)
			var size := Vector3(width, height, width)
			groups[kind].append(Transform3D(Basis.from_scale(size), point + Vector3.UP * height * 0.49))
	for i in range(0, _track.frames.size(), 3):
		var frame: Transform3D = _track.frames[i]
		for side in [-1, 1]:
			var point := frame * Vector3(side * _rng.randf_range(72, 118), 0, 0)
			if not _clear_of_road(point, 55.0):
				continue
			var height := _rng.randf_range(13.0, 28.0)
			var size := Vector3(height * 0.66, height, height * 0.66)
			groups[_rng.randi_range(0, 2)].append(Transform3D(Basis.from_scale(size), point + Vector3.UP * height * 0.49))
	for i in colors.size():
		_track._multimesh("Grove", crown, groups[i], _canopy(colors[i], i < 2))


func _paddock() -> void:
	_part(0, CHARCOAL, Vector3(30, 2.5, 0), Vector3(17, 5, 282))
	_part(0, GLASS, Vector3(30, 7.3, 0), Vector3(17, 4.6, 282))
	for height in [5.2, 9.8]:
		_part(0, SHELL, Vector3(29, height, 0), Vector3(20, 0.6, 284))
		_part(0, SCARLET, Vector3(18.95, height - 0.42, 0), Vector3(0.25, 0.3, 284))
	for i in range(-11, 12):
		var z := i * 12.0
		var team: Color = [LAPIS, GOLD, SCARLET, SHELL][floori((i + 11) / 6.0)]
		_part(0, team, Vector3(21, 4.2, z), Vector3(1.3, 1.2, 11.7))
		_part(0, SHELL, Vector3(21.3, 1.9, z - 6), Vector3(1.1, 3.8, 0.5))
		_part(0, Color("8d96a5"), Vector3(21.43, 8.48, z), Vector3(0.2, 1.25, 11.9))
		_part(0, CHARCOAL, Vector3(21.23, 6.55, z), Vector3(0.25, 0.11, 12))
		for j in 3:
			_part(0, STEEL, Vector3(21.2, 7.3, z - 6 + 4 * j), Vector3(0.55, 4.3, 0.26))
		_beam(SHELL, Vector3(21.1, 5.35, z - 6), Vector3(20.0, 9.7, z - 2), 0.37, 0.34)
	for i in 5:
		var height := 2.5 + i * 5
		_part(0, GLASS, Vector3(31, height, -154), Vector3(16, 5, 19))
		_part(0, SHELL, Vector3(31, height + 2.2, -154), Vector3(19, 0.7, 22))
		_part(0, STEEL, Vector3(31, height - 1.8, -154), Vector3(17, 1.2, 20))
	_part(0, SCARLET, Vector3(23, 13, -145), Vector3(4.4, 26, 5))
	_label("ATLAS", Vector3(30, 23, -144.35), Basis.IDENTITY, 0.11, SHELL)
	for z in range(-158, 190, 12):
		_part(0, SCARLET, Vector3(9.078, 0.56, z), Vector3(0.025, 0.86, 7.9))
		for j in 3:
			var at := Vector3(9.052, 0, z + 4.4 + j * 0.96)
			_beam(SHELL, at + Vector3(0, 0.18, 0), at + Vector3(0, 0.95, -0.65), 0.055, 0.35)


func _grandstands() -> void:
	var photo := Image.create_empty(2048, 32, false, Image.FORMAT_RGBA8)
	for i in 128:
		var tint: Color = CROWD[_rng.randi_range(0, CROWD.size() - 1)]
		var skin: Color = [Color("966444"), Color("f0bd8e"), Color("c99672")][_rng.randi_range(0, 2)]
		var h := _rng.randi_range(0, 8)
		var x := 16 * i
		var fabric := tint.darkened(_rng.randf_range(0.05, 0.41))
		photo.fill_rect(Rect2i(x + 2, h + 10, 11, 20), fabric)
		photo.fill_rect(Rect2i(x, h + 11, 14, 7), fabric)
		photo.fill_rect(Rect2i(x + 4, h + 3, 7, 7), skin)
		photo.fill_rect(Rect2i(x + 4, h + 1, 7, 4), CHARCOAL)
		if i % 3:
			photo.fill_rect(Rect2i(x + 4, h, 9, 4), tint)
		if i % 5 == 0:
			photo.fill_rect(Rect2i(x + 6, h + 12, 3, 5), SHELL)
	var rows: Array[Transform3D] = []
	for distance in [-102, 30, 162, 612, 1080, 3330]:
		var frame: Transform3D = _track.sample_transform(distance)
		for row in 10:
			var center := frame * Vector3(-24 - row * 1.1, 1.25 + row * 0.76, 0)
			_part(0, STEEL, center, Vector3(1.2, 1, 126), frame.basis)
			var basis := frame.basis * Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(121, 1.45, 1))
			rows.append(Transform3D(basis, center + Vector3.UP * 1.08 + frame.basis.z * _rng.randf_range(-2, 2)))
		_part(0, SHELL, frame * Vector3(-27.8, 13.3, 0), Vector3(18, 0.48, 131), frame.basis * Basis(Vector3.BACK, 0.14))
		_part(0, SCARLET, frame * Vector3(-18.95, 14.4, 0), Vector3(0.52, 0.91, 131), frame.basis)
		for z in range(-60, 61, 15):
			_part(0, STEEL, frame * Vector3(-35, 7, z), Vector3(0.48, 14, 0.48), frame.basis)
			_beam(STEEL, frame * Vector3(-35, 10, z), frame * Vector3(-19, 14, z), 0.29, 0.25)
			_beam(SHELL, frame * Vector3(-35, 14, z), frame * Vector3(-23, 13.9, z), 0.21, 0.2)
	_track._multimesh("Crowd", QuadMesh.new(), rows, _cutout(photo))


func _barriers() -> void:
	for side: float in [-1.0, 1.0]:
		for i in range(0, _track.frames.size(), 2):
			var frame: Transform3D = _track.frames[i]
			var next: Transform3D = _track.frames[(i + 2) % _track.frames.size()]
			var foot := frame * Vector3(side * 21.1, 1.42, 0)
			var top := foot + Vector3.UP * 3.5
			_beam(STEEL, foot, top, 0.13, 0.12)
			_beam(STEEL, top, next * Vector3(side * 21.1, 4.92, 0), 0.075, 0.075)
			_beam(STEEL, top, top + Vector3(-side * 0.75, 0.65, 0), 0.1, 0.1)
			if i % 4 == 0:
				_part(0, GOLD, foot + Vector3.UP * 0.5, Vector3(0.35, 0.95, 0.19), frame.basis)
	for entry: float in _track.entries:
		var direction := signf(_track.curvature(entry + 15))
		for i in 5:
			var frame: Transform3D = _track.sample_transform(entry + i * 10 + 12)
			var sign_frame := frame.translated_local(Vector3(-direction * 21, 2.75, 0)).rotated_local(Vector3.UP, direction * 0.86)
			_part(0, CHARCOAL, sign_frame.origin, Vector3(3.65, 2.45, 0.22), sign_frame.basis)
			for y in [-1, 1]:
				_beam(GOLD, sign_frame * Vector3(-direction * 0.7, y, 0.16), sign_frame * Vector3(direction * 0.68, 0, 0.16), 0.49, 0.28)
	for distance in [115, 365, 970, 1950, 3290]:
		var frame: Transform3D = _track.sample_transform(distance)
		_part(0, SCARLET, frame * Vector3(0, 7.63, 0), Vector3(45, 3.6, 2), frame.basis)
		_part(0, CHARCOAL, frame * Vector3(0, 5.82, 0), Vector3(45, 0.35, 2.2), frame.basis)
		_label("A T L A S    /    C I R C U I T", frame * Vector3(0, 7.63, 1.04), frame.basis, 0.064, SHELL)
		var slash := frame.basis * Basis(Vector3.BACK, deg_to_rad(-33.0))
		for side in [-1, 1]:
			_part(0, STEEL, frame * Vector3(side * 22, 2.94, 0), Vector3(0.95, 5.88, 1.3), frame.basis)
			for bar in 3:
				var center := Vector3(side * (15.0 + bar * 2), 7.63, 1.04)
				_part(0, SHELL, frame * center, Vector3(0.84, 3.46, 0.1), slash)
