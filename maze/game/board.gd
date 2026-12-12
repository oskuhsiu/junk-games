extends StaticBody3D

const PLAN := """
+---+---+---+---+---+---+---+---+---+---+---+---+---+
|                           |                   | G |
+   +   +---+---+---+---+   +   +---+---+---+   +   +
|   |                   |   |           |   |   |   |
+---+---+---+---+---+---+   +---+---+   +   +   +   +
|       |                             C |       |   |
+   +   +   +---+   +   +---+---+---+   +---+   +   +
|   |   |       |   |               |   |       |   |
+   +   +---+---+   +---+---+---+---+   +---+---+   +
|   |   |                 B         |               |
+   +---+   +   +---+---+   +   +   +---+   +---+---+
|           |           |   |   |   |       |       |
+---+---+---+---+---+---+   +---+   +   +---+---+   +
|                           |       |           |   |
+   +---+---+   +---+   +   +   +---+---+---+   +   +
|           |   |       |   |   |           |   |   |
+---+---+---+   +---+---+   +---+---+---+   +   +   +
| S           A         |                   |       |
+---+---+---+---+---+---+---+---+---+---+---+---+---+
"""
const PAPER := 2
const EYE := 4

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
	for edge in walls():
		var center := Vector3(edge.x + edge.z - 13, 1, edge.y + edge.w - 9) * 0.5
		var angle := PI / 2 if edge.x == edge.z else 0.0
		var segment := _place(wall, center)
		segment.rotation.y = angle
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = segment.transform
		add_child(collision)
		_place(shade, Vector3(center.x, 0.001, center.z), EYE).rotation.y = angle
	_landmark(preload("res://art/tape.svg"), Vector3(-3, 0, 4), Vector3.BACK)
	_landmark(preload("res://art/stamp.svg"), Vector3.ZERO, Vector3.FORWARD)
	_landmark(preload("res://art/star.svg"), Vector3(3, 0, -2), Vector3.RIGHT)
	cookie.position = Vector3(6, 0.45, -4)
	cookie.mesh = whole
	add_child(cookie)

static func walls() -> Array[Vector4i]:
	var edges: Array[Vector4i] = []
	var lines := PLAN.split("\n", false)
	for y in range(10):
		for x in range(14):
			if x < 13 and lines[y * 2][x * 4 + 1] == "-":
				edges.append(Vector4i(x, y, x + 1, y))
			if y < 9 and lines[y * 2 + 1][x * 4] == "|":
				edges.append(Vector4i(x, y, x, y + 1))
	return edges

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

func _landmark(texture: Texture2D, center: Vector3, toward_wall: Vector3) -> void:
	var floor_mark := sticker(self, texture, 0.68, 1)
	floor_mark.position = center + Vector3.UP * 0.006
	var wall_mark := sticker(self, texture, 0.47, EYE)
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
