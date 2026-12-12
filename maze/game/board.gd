extends StaticBody3D

const PAPER := 2
const EYE := 4
const MARKS := [preload("res://art/tape.svg"), preload("res://art/stamp.svg"), preload("res://art/star.svg")]

var layout := MazeLayout.tutorial()
var segments: Array[MeshInstance3D] = []
var collisions: Array[CollisionShape3D] = []
var shades: Array[MeshInstance3D] = []
var signs := Node3D.new()

var whole := _biscuit(false)
var bitten := _biscuit(true)
var cookie := MeshInstance3D.new()

func _ready() -> void:
	var desk := _plane(Vector2(48, 48), preload("res://art/desk.png"), 4)
	_place(desk, Vector3.DOWN * 0.08, PAPER)
	var paper := _plane(Vector2(14, 10), preload("res://art/paper.png"), 3)
	_place(paper, Vector3.ZERO)
	_place(paper, Vector3(0.06, -0.04, 0.06), PAPER).rotation.y = -0.018
	var wall := BoxMesh.new()
	wall.size = Vector3(1, 1, 0.1)
	var cardboard := ShaderMaterial.new()
	cardboard.shader = preload("res://art/cardboard.gdshader")
	cardboard.set_shader_parameter("cardboard", preload("res://art/cardboard.png"))
	wall.material = cardboard
	var shape := BoxShape3D.new()
	shape.size = wall.size
	var shade := PlaneMesh.new()
	shade.size = Vector2(1.48, 0.58)
	var material := ShaderMaterial.new()
	material.shader = preload("res://art/shade.gdshader")
	shade.material = material
	for i in layout.walls.size():
		segments.append(_place(wall, Vector3.ZERO))
		var collision := CollisionShape3D.new()
		collision.shape = shape
		add_child(collision)
		collisions.append(collision)
		shades.append(_place(shade, Vector3.ZERO, EYE))
	add_child(signs)
	set_layout(layout)
	cookie.position = Vector3(6, 0.45, -4)
	cookie.mesh = whole
	add_child(cookie)

func set_layout(next: MazeLayout) -> void:
	layout = next
	var i := 0
	for edge in layout.walls:
		var center := Vector3(edge.x + edge.z - 13, 1, edge.y + edge.w - 9) * 0.5
		var angle := PI / 2 if edge.x == edge.z else 0.0
		segments[i].position = center
		segments[i].rotation.y = angle
		collisions[i].transform = segments[i].transform
		shades[i].position = Vector3(center.x, 0.001, center.z)
		shades[i].rotation.y = angle
		i += 1
	for sign_node in signs.get_children():
		sign_node.free()
	for mark in MARKS.size():
		_landmark(MARKS[mark], layout.marks[mark])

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
	var center := Vector3(cell.x - 6, 0, cell.y - 4)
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

func _biscuit(bite: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_texture = preload("res://art/cookie.svg")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	var rim := PackedVector3Array()
	for i in range(64):
		var radius := 1.0 if i % 2 else 0.96
		if bite and i >= 3 and i <= 13:
			radius = [0.89, 0.74, 0.70, 0.73, 0.57, 0.55, 0.58, 0.73, 0.70, 0.74, 0.89][i - 3]
		var point := Vector2.from_angle(TAU * i / 64) * radius
		rim.append(Vector3(point.x, point.y, 0))
	for i in range(64):
		var p := rim[i]
		var q := rim[(i + 1) % 64]
		var depth := Vector3.FORWARD * 0.25
		for point: Vector3 in [Vector3.ZERO, p, q, p, q, q + depth, p, q + depth, p + depth]:
			surface.set_uv(Vector2(point.x, -point.y) * 0.5 + Vector2.ONE * 0.5)
			surface.add_vertex(point)
	return surface.commit()
