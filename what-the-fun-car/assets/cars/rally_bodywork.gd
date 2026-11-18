extends RefCounted

const PICKUP: PackedScene = preload("res://assets/cars/vehicle-truck-yellow.glb")
const PAINT_SHADER: Shader = preload("res://assets/cars/paint.gdshader")
const COLORMAP: Texture2D = preload("res://assets/cars/Textures/colormap.png")
const IVORY := Color("fff1d2")
const PETROL := Color("152930")
const METAL := Color("b6beb9")
const RUBBER := Color("242829")
const WHEEL_NAMES: Array[String] = ["wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right"]


static func pickup(color: Color) -> Node3D:
	var model := PICKUP.instantiate() as Node3D
	var body := model.get_node("body") as MeshInstance3D
	var paint := ShaderMaterial.new()
	paint.shader = PAINT_SHADER
	paint.set_shader_parameter("colormap", COLORMAP)
	paint.set_shader_parameter("paint_color", color)
	body.material_override = paint
	for side: float in [-1.0, 1.0]:
		block(body, Vector3(side * 0.146, 0.605, 0.809), Vector3(0.095, 0.008, 0.49), IVORY)
		block(body, Vector3(side * 0.146, 0.906, 0.112), Vector3(0.095, 0.008, 0.46), IVORY)
		block(body, Vector3(side * 0.41, 0.75, -0.44), Vector3(0.055, 0.38, 0.055), PETROL).rotation.x = -0.19
		number_plate(body, "07", side, Vector3(side * 0.604, 0.448, 0.03), 0.186)
	block(body, Vector3(0.0, 0.949, -0.482), Vector3(0.86, 0.06, 0.06), PETROL)
	block(body, Vector3(0.0, 0.375, 1.409), Vector3(0.98, 0.17, 0.057), PETROL)
	for height: float in [0.337, 0.387, 0.432]:
		block(body, Vector3(0.0, height, 1.439), Vector3(0.58, 0.012, 0.012), Color("667579"))
	for x: float in [-0.38, 0.38]:
		var mount := cylinder(body, Vector3(x, 0.4, 1.449), 0.095, 0.054, Color("677477"), 12)
		mount.rotation.x = PI * 0.5
		var lens := cylinder(body, Vector3(x, 0.4, 1.481), 0.072, 0.017, Color("ded4ad"), 12)
		lens.rotation.x = PI * 0.5
	block(body, Vector3(0.0, 0.41, -1.401), Vector3(0.19, 0.045, 0.018), Color("676f70"))
	block(body, Vector3(0.0, 0.268, -1.409), Vector3(0.61, 0.035, 0.024), Color("394b51"))
	return model


static func comet(color: Color) -> Node3D:
	var model := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "body"
	model.add_child(body)
	var paint := material(color)
	paint.roughness = 0.38

	var profiles: Array[Vector4] = [
		Vector4(-1.535, 0.575, 0.202, 0.443),
		Vector4(-1.44, 0.738, 0.175, 0.53),
		Vector4(-0.9, 0.78, 0.378, 0.555),
		Vector4(-0.54, 0.751, 0.38, 0.51),
		Vector4(0.44, 0.735, 0.38, 0.492),
		Vector4(0.91, 0.77, 0.387, 0.532),
		Vector4(1.19, 0.758, 0.371, 0.492),
		Vector4(1.44, 0.724, 0.162, 0.407),
		Vector4(1.54, 0.58, 0.205, 0.34),
	]
	var rings: Array[PackedVector3Array] = []
	for profile: Vector4 in profiles:
		var z := profile.x
		var width := profile.y
		var low := profile.z
		var high := profile.w
		rings.append(PackedVector3Array([
			Vector3(-width + 0.06, low, z), Vector3(-width, high - 0.071, z),
			Vector3(-width + 0.11, high, z), Vector3(width - 0.11, high, z),
			Vector3(width, high - 0.071, z), Vector3(width - 0.06, low, z),
		]))
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals: Array[Vector3] = [Vector3.LEFT, Vector3(-1.0, 1.0, 0.0), Vector3.UP, Vector3(1.0, 1.0, 0.0), Vector3.RIGHT, Vector3.DOWN]
	for i: int in range(1, rings.size()):
		for j: int in 6:
			var edge := (j + 1) % 6
			add_quad(shell, rings[i - 1][j], rings[i - 1][edge], rings[i][edge], rings[i][j], normals[j])
	for i: int in [0, rings.size() - 1]:
		var ring := rings[i]
		var normal := Vector3.FORWARD if i == 0 else Vector3.BACK
		add_quad(shell, ring[0], ring[1], ring[4], ring[5], normal)
		add_quad(shell, ring[1], ring[2], ring[3], ring[4], normal)
	body.mesh = shell.commit()
	body.material_override = paint

	var roof_front_l := Vector3(-0.471, 0.941, 0.035)
	var roof_front_r := Vector3(0.471, 0.941, 0.035)
	var roof_back_l := Vector3(-0.435, 0.922, -0.58)
	var roof_back_r := Vector3(0.435, 0.922, -0.58)
	var windshield_l := Vector3(-0.58, 0.506, 0.63)
	var windshield_r := Vector3(0.58, 0.506, 0.63)
	var backlight_l := Vector3(-0.567, 0.552, -1.147)
	var backlight_r := Vector3(0.567, 0.552, -1.147)
	var glass := material(Color("284b59"))
	glass.roughness = 0.22
	panel(body, roof_front_l, roof_front_r, roof_back_r, roof_back_l, Vector3.UP, paint)
	panel(body, roof_front_l, roof_front_r, windshield_r, windshield_l, Vector3(0.0, 1.0, 1.0), glass)
	panel(body, roof_back_l, roof_back_r, backlight_r, backlight_l, Vector3(0.0, 1.0, -1.0), glass)
	for side: float in [-1.0, 1.0]:
		var roof_front := roof_front_l if side < 0.0 else roof_front_r
		var roof_back := roof_back_l if side < 0.0 else roof_back_r
		var windshield := windshield_l if side < 0.0 else windshield_r
		var backlight := backlight_l if side < 0.0 else backlight_r
		var side_normal := Vector3(side, 0.0, 0.0)
		panel(body, roof_front, roof_back, backlight, windshield, side_normal, glass)
		rail(body, roof_front, windshield, 0.035, paint)
		rail(body, roof_back, backlight, 0.064, paint)
		rail(body, roof_front.lerp(roof_back, 0.71), windshield.lerp(backlight, 0.67), 0.034, paint)

		var sill := block(body, Vector3(side * 0.636, 0.264, 0.045), Vector3(0.211, 0.229, 1.12), Color.WHITE)
		sill.material_override = paint
		block(body, Vector3(side * 0.715, 0.167, 0.045), Vector3(0.072, 0.05, 1.18), PETROL)
		block(body, Vector3(side * 0.676, 0.518, 0.415), Vector3(0.146, 0.08, 0.104), PETROL)
		block(body, Vector3(side * 0.737, 0.415, -0.364), Vector3(0.024, 0.024, 0.112), METAL)
		number_plate(body, "23", side, Vector3(side * 0.747, 0.352, 0.063), 0.207)

		block(body, Vector3(side * 0.381, 0.323, 1.504), Vector3(0.303, 0.1, 0.07), PETROL)
		block(body, Vector3(side * 0.381, 0.33, 1.543), Vector3(0.253, 0.067, 0.017), IVORY)
		block(body, Vector3(side * 0.586, 0.258, 1.48), Vector3(0.077, 0.035, 0.048), Color("f3933f"))
		block(body, Vector3(side * 0.506, 0.569, -1.354), Vector3(0.073, 0.092, 0.105), PETROL)

		var stripe := material(IVORY)
		var x := side * 0.123
		var half := 0.043
		for i: int in range(5, profiles.size()):
			var start := profiles[i - 1]
			var finish := profiles[i]
			panel(body, Vector3(x - half, start.w + 0.004, start.x), Vector3(x + half, start.w + 0.004, start.x), Vector3(x + half, finish.w + 0.004, finish.x), Vector3(x - half, finish.w + 0.004, finish.x), Vector3.UP, stripe)
		panel(body, Vector3(x - half, 0.946, 0.035), Vector3(x + half, 0.946, 0.035), Vector3(x + half, 0.927, -0.58), Vector3(x - half, 0.927, -0.58), Vector3.UP, stripe)

	block(body, Vector3(0.0, 0.236, 1.506), Vector3(1.16, 0.083, 0.121), PETROL)
	block(body, Vector3(0.0, 0.222, -1.515), Vector3(1.15, 0.071, 0.084), PETROL)
	block(body, Vector3(0.0, 0.344, -1.534), Vector3(1.12, 0.137, 0.028), PETROL)
	block(body, Vector3(0.0, 0.625, -1.368), Vector3(1.27, 0.049, 0.21), PETROL).rotation.x = -0.102
	block(body, Vector3(0.0, 0.652, -1.434), Vector3(1.20, 0.015, 0.031), IVORY)

	for index: int in WHEEL_NAMES.size():
		var side := 1.0 if index % 2 == 0 else -1.0
		var wheel := Node3D.new()
		wheel.name = WHEEL_NAMES[index]
		wheel.position = Vector3(side * 0.644, 0.254, 0.947 if index < 2 else -0.954)
		model.add_child(wheel)
		cylinder(wheel, Vector3.ZERO, 0.254, 0.263, RUBBER, 16).rotation.z = PI * 0.5
		cylinder(wheel, Vector3(side * 0.137, 0.0, 0.0), 0.168, 0.025, METAL, 16).rotation.z = PI * 0.5
		cylinder(wheel, Vector3(side * 0.153, 0.0, 0.0), 0.129, 0.013, PETROL, 12).rotation.z = PI * 0.5
		cylinder(wheel, Vector3(side * 0.166, 0.0, 0.0), 0.045, 0.021, IVORY, 10).rotation.z = PI * 0.5
		for spoke: int in 5:
			var angle := TAU * spoke / 5.0
			var radial := Vector3(0.0, cos(angle), sin(angle))
			block(wheel, Vector3(side * 0.165, 0.0, 0.0) + radial * 0.085, Vector3(0.018, 0.091, 0.033), METAL).rotation.x = angle
	return model


static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.72
	return result


static func block(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, pos, mesh, material(color))


static func cylinder(parent: Node3D, pos: Vector3, radius: float, length: float, color: Color, sides: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = sides
	mesh.rings = 0
	return part(parent, pos, mesh, material(color))


static func part(parent: Node3D, pos: Vector3, mesh: Mesh, finish: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = finish
	instance.position = pos
	parent.add_child(instance)
	return instance


static func rail(parent: Node3D, a: Vector3, b: Vector3, width: float, finish: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, a.distance_to(b), width)
	var instance := part(parent, (a + b) * 0.5, mesh, finish)
	instance.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


static func number_plate(parent: Node3D, number: String, side: float, pos: Vector3, radius: float) -> void:
	var plaque := cylinder(parent, pos, radius, 0.01, IVORY, 24)
	plaque.rotation.z = PI * 0.5
	var label := Label3D.new()
	label.text = number
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = radius * 0.012
	label.modulate = PETROL
	label.position = pos + Vector3(side * 0.008, 0.0, 0.0)
	label.rotation.y = side * PI * 0.5
	parent.add_child(label)


static func panel(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, finish: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_quad(surface, a, b, c, d, outward)
	part(parent, Vector3.ZERO, surface.commit(), finish)


static func add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var vertices := [a, b, c, a, c, d]
	if normal.dot(outward) < 0.0:
		normal = -normal
		vertices = [a, c, b, a, d, c]
	for vertex: Vector3 in vertices:
		surface.set_normal(normal)
		surface.add_vertex(vertex)
