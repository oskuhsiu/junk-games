extends StaticBody3D

const PAPER := 2
const EYE := 4
const MARKS := [preload("res://art/tape.svg"), preload("res://art/stamp.svg"), preload("res://art/star.svg")]

const Themes := preload("res://themes.gd")

var layout := MazeLayout.tutorial()
var segments: Array[MeshInstance3D] = []
var collisions: Array[CollisionShape3D] = []
var shades: Array[MeshInstance3D] = []
var signs := Node3D.new()

var theme_id := -1
var quality := preload("res://quality.gd").new()
var _theme: Themes
var _walls: Dictionary[Vector2i, ShaderMaterial] = {}
var _trim := StandardMaterial3D.new()
var _paper := ShaderMaterial.new()
var _shade := ShaderMaterial.new()
var _sheet: PlaneMesh
var _border: Array[MeshInstance3D] = []
var _sides: Array[ArrayMesh] = []
var _shape := BoxShape3D.new()
var _shadow := PlaneMesh.new()
var _tops := MultiMesh.new()
var _models := []
var whole: ArrayMesh
var bitten: ArrayMesh
var cookie := MeshInstance3D.new()

func _ready() -> void:
	var desk := _plane(Vector2(88, 88), preload("res://art/desk.png"), 4)
	_place(desk, Vector3.DOWN * 0.08, PAPER)
	_sheet = _plane(Vector2(layout.size + Vector2i.ONE), preload("res://art/paper.png"), 3)
	_paper.shader = preload("res://art/paper.gdshader")
	_paper.set_shader_parameter("sheet", preload("res://art/paper.png"))
	_place(_sheet, Vector3.ZERO).material_override = _paper
	_place(_sheet, Vector3(0.06, -0.04, 0.06), PAPER).rotation.y = -0.018
	_trim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for angle in [0.0, PI / 2]:
		var border := PlaneMesh.new()
		border.material = _trim
		for edge in 2:
			var line := _place(border, Vector3.ZERO, PAPER)
			line.rotation.y = angle
			_border.append(line)
	for level in 3:
		_models.append([_biscuit(false, level), _biscuit(true, level)])
	_shape.size = Vector3(1, 1, 0.1)
	var box := BoxMesh.new()
	box.size = _shape.size
	var arrays := box.get_mesh_arrays()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for caps in 4:
		var visible_faces := PackedInt32Array()
		for index in indices:
			var face := normals[index]
			if absf(face.z) > 0.5 or (face.x < -0.5 and caps & 1) or (face.x > 0.5 and caps & 2):
				visible_faces.append(index)
		arrays[Mesh.ARRAY_INDEX] = visible_faces
		var sides := ArrayMesh.new()
		sides.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_sides.append(sides)
	_shadow.size = Vector2(1.48, 0.58)
	_shade.shader = preload("res://art/shade.gdshader")
	_shadow.material = _shade
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.185, 0.15, 0.14)
	var top := PlaneMesh.new()
	top.size = Vector2(1.1, 0.1)
	top.material = ink
	_tops.transform_format = MultiMesh.TRANSFORM_3D
	_tops.mesh = top
	var lines := MultiMeshInstance3D.new()
	lines.multimesh = _tops
	lines.layers = PAPER
	add_child(lines)
	add_child(signs)
	set_layout(layout)
	quality.changed.connect(_apply_quality)
	quality.over_budget.connect(_report_slow)
	if not set_theme_id(0):
		push_error("Missing cardboard theme")
	cookie.mesh = whole
	add_child(cookie)

func _resize() -> void:
	_sheet.size = Vector2(layout.size + Vector2i.ONE)
	_sheet.material.uv1_scale = Vector3(_sheet.size.x / 3.0, _sheet.size.y / 3.0, 1)
	for i in 4:
		var axis := i >> 1
		var line := _border[i]
		line.mesh.size = Vector2(layout.size[axis] + 0.58, 0.055)
		var distance := layout.size[1 - axis] * 0.5 + 0.28
		line.position = line.basis.z * distance * (1 if i % 2 else -1) + Vector3.UP * 0.002
	var count := layout.walls.size()
	_tops.instance_count = count
	while segments.size() > count:
		segments.pop_back().free()
		collisions.pop_back().free()
		shades.pop_back().free()
	while segments.size() < count:
		segments.append(_place(_sides[3], Vector3.ZERO, EYE))
		var collision := CollisionShape3D.new()
		collision.shape = _shape
		add_child(collision)
		collisions.append(collision)
		shades.append(_place(_shadow, Vector3.ZERO, EYE))

func set_layout(next: MazeLayout) -> void:
	layout = next
	_resize()
	cookie.position = layout.world(layout.goal) + Vector3.UP * 0.45
	var i := 0
	for edge in layout.walls:
		var center := Vector3(edge.x + edge.z - layout.size.x, 1, edge.y + edge.w - layout.size.y) * 0.5
		var vertical := edge.x == edge.z
		var angle := PI / 2 if vertical else 0.0
		var step := Vector4i(0, -1, 0, -1) if vertical else Vector4i(1, 0, 1, 0)
		var caps := 3
		if layout.size != MazeLayout.BASE:
			if layout.walls.has(edge - step):
				caps -= 1
			if layout.walls.has(edge + step):
				caps -= 2
		segments[i].mesh = _sides[caps]
		var faces := Themes.faces(layout, edge)
		if not _walls.has(faces):
			var material := ShaderMaterial.new()
			material.shader = preload("res://art/cardboard.gdshader")
			material.set_shader_parameter("faces", faces)
			_walls[faces] = material
		segments[i].material_override = _walls[faces]
		segments[i].position = center
		segments[i].rotation.y = angle
		collisions[i].transform = segments[i].transform
		_tops.set_instance_transform(i, segments[i].transform)
		shades[i].position = Vector3(center.x, 0.001, center.z)
		shades[i].rotation.y = angle
		i += 1
	for material: ShaderMaterial in _walls.values() + [_paper]:
		Themes.set_details(material, layout.puzzle_seed)
	for sign_node in signs.get_children():
		sign_node.free()
	for mark in MARKS.size():
		_landmark(MARKS[mark], layout.marks[mark])

func open_wall(index: int, opened: bool) -> void:
	segments[index].visible = not opened
	shades[index].visible = not opened
	collisions[index].set_deferred("disabled", opened)
	var top := segments[index].transform
	if opened:
		top.origin.y = -1.0
	_tops.set_instance_transform(index, top)

func set_theme_id(id: int) -> bool:
	if id == theme_id:
		return true
	var next := Themes.new()
	if not next.prepare(id):
		return false
	_theme = next
	theme_id = id
	_trim.albedo_color = Themes.SETS[id][2]
	_apply_quality()
	return true

func set_peephole(index: int, enabled: bool) -> void:
	var material := segments[index].material_override as ShaderMaterial
	var faces: Vector2i = material.get_shader_parameter("faces")
	if enabled:
		material = _walls[faces].duplicate()
		material.set_shader_parameter("peephole", true)
		segments[index].material_override = material
	else:
		segments[index].material_override = _walls[faces]

func _apply_quality() -> void:
	var level := quality.levels.y
	_shade.set_shader_parameter("level", level)
	var materials := _walls.values()
	for segment in segments:
		if segment.material_override not in materials:
			materials.append(segment.material_override)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("atlas", _theme.colors[level])
		material.set_shader_parameter("detail", _theme.detail if level > 0 else null)
		material.set_shader_parameter("level", level)
	var eaten := bitten != null and cookie.mesh == bitten
	whole = _models[quality.levels.z][0]
	bitten = _models[quality.levels.z][1]
	cookie.mesh = bitten if eaten else whole

func _report_slow(p95: float) -> void:
	print("Maze ", OS.get_model_name(), " ", OS.get_name(), " seed ", layout.puzzle_seed,
		" tier ", layout.tier, " theme ", theme_id, " camera ", get_viewport().get_camera_3d().name,
		" resolution ", get_window().size, " P95 ", p95, " ms ", quality.levels)

func _plane(size: Vector2, texture: Texture2D, repeat: float) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3(size.x / repeat, size.y / repeat, 1)
	plane.material = material
	return plane

func _place(mesh: Mesh, at: Vector3, layers := 1) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.layers = layers
	add_child(item)
	return item

static func sticker(parent: Node3D, texture: Texture2D, width: float, layers: int) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.pixel_size = width / texture.get_width()
	sprite.layers = layers
	sprite.rotation.x = -PI / 2
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	parent.add_child(sprite)
	return sprite

func _landmark(texture: Texture2D, cell: Vector2i) -> void:
	var center := layout.world(cell)
	var backing := sticker(signs, preload("res://art/backing.svg"), 0.78, 1)
	backing.position = center + Vector3.UP * 0.004
	var floor_mark := sticker(signs, texture, 0.68, 1)
	floor_mark.position = center + Vector3.UP * 0.006
	for direction: Vector2i in MazeLayout.DIRECTIONS:
		if layout.walls.has(MazeLayout.edge(cell, direction)):
			_wall_mark(texture, center, direction, 0.47)
			return
	for direction: Vector2i in MazeLayout.DIRECTIONS:
		if cell + direction in layout.marks:
			continue
		var side := Vector2i(-direction.y, direction.x)
		for offset in [side, -side]:
			if layout.walls.has(MazeLayout.edge(cell + direction, offset)):
				_wall_mark(texture, center + Vector3(direction.x, 0, direction.y) * 0.74, offset, 0.32)
				break

func _wall_mark(texture: Texture2D, center: Vector3, side: Vector2i, width: float) -> void:
	var toward_wall := Vector3(side.x, 0, side.y)
	var wall_mark := sticker(signs, texture, width, EYE)
	wall_mark.position = center + toward_wall * 0.446 + Vector3.UP * 0.243
	wall_mark.look_at(wall_mark.position - toward_wall, Vector3.UP, true)
	var backing := sticker(signs, preload("res://art/backing.svg"), width * 1.08, EYE)
	backing.transform = wall_mark.transform
	backing.position += toward_wall * 0.002

func _biscuit(bite: bool, level: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_texture = preload("res://art/cookie.svg")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	var count: int = [24, 64, 128][level]
	var rim := PackedVector3Array()
	for i in count:
		var angle := TAU * i / count
		var radius := 1.0 if i % 2 else 0.96
		if bite and absf(angle - PI * 0.25) < 0.58:
			radius -= 0.43 * sqrt(1.0 - pow((angle - PI * 0.25) / 0.58, 2))
		var point := Vector2.from_angle(angle) * radius
		rim.append(Vector3(point.x, point.y, 0))
	var rings := [Vector2(1, 0), Vector2(1, 0.25)]
	if level > 0:
		rings = [Vector2(0.91, 0), Vector2(1, 0.07), Vector2(1, 0.25)]
	if level == 2:
		rings.append(Vector2(0.91, 0.32))
	for i in count:
		var p := rim[i]
		var q := rim[(i + 1) % count]
		var points := [Vector3.ZERO, p * rings[0].x, q * rings[0].x]
		for j in range(1, rings.size()):
			var top: Vector2 = rings[j - 1]
			var bottom: Vector2 = rings[j]
			var a := p * top.x + Vector3.FORWARD * top.y
			var b := q * top.x + Vector3.FORWARD * top.y
			var c := q * bottom.x + Vector3.FORWARD * bottom.y
			var d := p * bottom.x + Vector3.FORWARD * bottom.y
			points.append_array([a, b, c, a, c, d])
		for point: Vector3 in points:
			surface.set_uv(Vector2(point.x, -point.y) * 0.5 + Vector2.ONE * 0.5)
			surface.add_vertex(point)
	return surface.commit()
