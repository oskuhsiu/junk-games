extends RefCounted

const Campaign = preload("res://campaign.gd")
const Encounters = preload("res://encounters.gd")

const INK := Color("#172e38")
const TEAL := Color("#328c88")
const DEEP_TEAL := Color("#1c555a")
const ORANGE := Color("#d95b2d")
const CREAM := Color("#ffe0a2")
const BRASS := Color("#d49b43")
const SPIT := Color("#9ceaff")
const NOSE := Color("#a0d941")
const BOMB := Color("#793f29")
const GOLD := Color("#ffd24a")
const GOLD_LIGHT := Color("#ffea8a")
const GOLD_DEEP := Color("#d99a1e")
const SKIN := Color("#f8ad85")
const SKIN_LIGHT := Color("#ffc4a0")
const SKIN_SHADE := Color("#d57e65")

var materials := {}
var meshes := {}
var horizon := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var key_light := DirectionalLight3D.new()

func material(color: Color, glow := false) -> StandardMaterial3D:
	var key := [color, glow]
	if materials.has(key):
		return materials[key]
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.38
	result.metallic_specular = 0.58
	if color == BRASS:
		result.metallic = 0.64
		result.roughness = 0.22
		result.metallic_specular = 0.76
	elif color == INK or color == DEEP_TEAL or color == TEAL or color == ORANGE:
		result.metallic = 0.14
		result.roughness = 0.34
	if glow:
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materials[key] = result
	return result

func node(parent: Node3D, at := Vector3.ZERO) -> Node3D:
	var result := Node3D.new()
	parent.add_child(result)
	result.position = at
	return result

func shape(parent: Node3D, primitive: String, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	if not meshes.has(primitive):
		match primitive:
			"ball":
				var sphere := SphereMesh.new()
				sphere.radius = 0.5
				sphere.height = 1.0
				sphere.radial_segments = 16
				sphere.rings = 8
				meshes[primitive] = sphere
			"box":
				meshes[primitive] = BoxMesh.new()
			"pipe", "octagon", "cone":
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.0 if primitive == "cone" else 0.5
				cylinder.bottom_radius = 0.5
				cylinder.height = 1.0
				cylinder.radial_segments = 8 if primitive == "octagon" else 16
				cylinder.rings = 1
				meshes[primitive] = cylinder
	var result := MeshInstance3D.new()
	result.mesh = meshes[primitive]
	result.material_override = material(color, glow)
	if glow or color.a < 1.0:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)
	result.position = at
	result.scale = size
	return result

func ring(parent: Node3D, at: Vector3, inner: float, outer: float, color: Color, glow := false) -> MeshInstance3D:
	var key := [inner, outer]
	if not meshes.has(key):
		var mesh := TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = outer
		mesh.rings = 48
		mesh.ring_segments = 8
		meshes[key] = mesh
	var result := MeshInstance3D.new()
	result.mesh = meshes[key]
	result.material_override = material(color, glow)
	if glow or color.a < 1.0:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)
	result.position = at
	return result

func disc(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var result := shape(parent, "pipe", at, size, color, glow)
	result.rotation.x = PI / 2.0
	return result

func bar(parent: Node3D, first: Vector3, second: Vector3, width: float, color: Color, glow := false) -> MeshInstance3D:
	var result := shape(parent, "pipe", first, Vector3.ONE, color, glow)
	align_bar(result, first, second, width)
	return result

func align_bar(mesh: MeshInstance3D, first: Vector3, second: Vector3, width: float) -> void:
	var axis := second - first
	var direction := axis.normalized()
	var basis := Basis(Quaternion(Vector3.UP, direction)) if axis.length_squared() > 0.000001 else Basis.IDENTITY
	mesh.transform = Transform3D(basis.scaled_local(Vector3(width, axis.length(), width)), (first + second) * 0.5)

func polar(r: float, theta: float, y := 0.0) -> Vector3:
	return Vector3(sin(deg_to_rad(theta)) * r, y, -cos(deg_to_rad(theta)) * r)

func world(parent: Node3D) -> Array:
	horizon.shader = preload("res://art/painted_horizon.gdshader")
	horizon.set_shader_parameter("print_plate", preload("res://art/clockworks-horizon.webp"))
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.sky.sky_material = horizon
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e2d4bf")
	environment.ambient_light_energy = 0.50
	var sky_node := WorldEnvironment.new()
	sky_node.environment = environment
	parent.add_child(sky_node)
	key_light.light_energy = 0.78
	key_light.rotation_degrees = Vector3(-48, 35, 0)
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 22.0
	parent.add_child(key_light)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#a9d7d7")
	fill.light_energy = 0.19
	fill.rotation_degrees = Vector3(-16, 145, 0)
	parent.add_child(fill)
	var field := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(380, 380)
	field.mesh = plane
	field.position.y = -0.035
	ground.shader = preload("res://art/parade_ground.gdshader")
	ground.set_shader_parameter("print_plate", preload("res://art/clockworks-horizon.webp"))
	ground.set_shader_parameter("sand", preload("res://art/parade-ground.webp"))
	field.material_override = ground
	parent.add_child(field)
	set_level(1)
	shape(parent, "pipe", Vector3(0, -0.08, 0), Vector3(8.55, 0.16, 8.55), INK)
	ring(parent, Vector3(0, 0.008, 0), 4.02, 4.14, BRASS)
	for row in 6:
		for column in 8:
			var x := (column - 3.5) * 1.1
			var z := -(row + 0.5) * 0.87
			if Vector2(x, z).length() < 3.9:
				shape(parent, "box", Vector3(x, 0.005, z), Vector3(1.081, 0.014, 0.852), [Color("#466d6b"), Color("#52746e")][(row + column) % 2])
	enclosure(parent)
	return wall(parent)

func set_level(level: int) -> void:
	var palette := floori(3.0 * (level - 1) / Campaign.LEVEL_NAMES.size())
	for plate: ShaderMaterial in [horizon, ground]:
		plate.set_shader_parameter("heading", [0.0, 0.73, -0.97][palette])
		plate.set_shader_parameter("sky_tint", [Color.WHITE, Color("#ffe7c8"), Color("#e4edf8")][palette])
	key_light.light_color = [Color("#fff0cf"), Color("#ffdfb6"), Color("#f6e3ca")][palette]

func enclosure(parent: Node3D) -> void:
	var shell := node(parent)
	shell.name = "ProtectiveEnclosure"
	var top := Encounters.BACK_WALL_HEIGHT
	for i in 6:
		var angle := 80.0 + 40.0 * i
		var tint := DEEP_TEAL if i % 2 == 0 else Color("#326b68")
		arc(shell, Vector3.ZERO, 4.15, 4.5, angle - 20.0, angle + 20.0, 0.0, top, tint)
		arc(shell, Vector3.ZERO, 4.13, 4.50, angle - 20.0, angle + 20.0, top - 0.14, top, BRASS)
		arc(shell, Vector3.ZERO, 4.11, 4.43, angle - 20.0, angle + 20.0, 0.12, 0.23, INK)
		arc(shell, Vector3.ZERO, 4.13, 4.48, angle - 19.3, angle + 19.3, 1.26, 1.34, INK)
		var brace := node(shell, polar(4.12, angle - 19.0, top * 0.5))
		brace.rotation.y = -deg_to_rad(angle - 19.0)
		shape(brace, "box", Vector3.ZERO, Vector3(0.19, top - 0.24, 0.14), INK)
		for y in [0.41, 1.56, 1.87]:
			disc(brace, Vector3(0, y - top * 0.5, 0.084), Vector3(0.062, 0.021, 0.062), BRASS)
	var hatch := node(shell, polar(4.12, 180.0, 0.98))
	hatch.rotation.y = PI
	shape(hatch, "box", Vector3.ZERO, Vector3(1.76, 1.80, 0.16), INK)
	for side in [-1.0, 1.0]:
		shape(hatch, "box", Vector3(side * 0.412, 0, 0.088), Vector3(0.794, 1.66, 0.06), TEAL)
		shape(hatch, "box", Vector3(side * 0.16, 0, 0.148), Vector3(0.075, 0.29, 0.054), BRASS)

func wall(parent: Node3D) -> Array:
	var sections := []
	var faceplate := QuadMesh.new()
	faceplate.size = Vector2(1.23, 0.395)
	for i in 6:
		var center := -50.0 + i * 20.0
		var pivot := polar(4.9, center)
		arc(parent, Vector3.ZERO, 4.15, 4.5, center - 10, center + 10, 0.0, Encounters.FRONT_WALL_HEIGHT, [DEEP_TEAL, Color("#326b68")][i % 2])
		arc(parent, Vector3.ZERO, 4.16, 4.49, center - 10, center + 10, 0.91, Encounters.FRONT_WALL_HEIGHT, BRASS)
		arc(parent, Vector3.ZERO, 4.13, 4.36, center - 10, center + 10, 0.12, 0.23, INK)
		var panel := node(parent, polar(4.125, center, 0.52))
		panel.rotation.y = -deg_to_rad(center)
		shape(panel, "box", Vector3.ZERO, Vector3(1.28, 0.46, 0.055), INK)
		var print := StandardMaterial3D.new()
		print.albedo_texture = preload("res://art/barricade-plates.webp")
		print.uv1_scale = Vector3(1.0 / 3.0, 0.5, 1)
		print.uv1_offset = Vector3(float(i % 3) / 3.0, floori(i / 3.0) * 0.5, 0)
		print.roughness = 0.52
		var plate := MeshInstance3D.new()
		plate.mesh = faceplate
		plate.material_override = print
		plate.position.z = 0.045
		panel.add_child(plate)
		for rivet in [-0.53, 0.53]:
			disc(panel, Vector3(rivet, 0.12, 0.056), Vector3(0.058, 0.018, 0.058), BRASS)
			disc(panel, Vector3(rivet, -0.12, 0.056), Vector3(0.058, 0.018, 0.058), BRASS)
		var warning := node(parent)
		arc(warning, Vector3.ZERO, 4.20, 4.40, center - 7.5, center + 7.5, 1.05, 1.069, Color("#ffd560"), 0.0, true)
		arc(warning, Vector3.ZERO, 4.14, 4.46, center - 8.2, center + 8.2, 0.89, 0.912, ORANGE, 0.0, true)
		warning.hide()
		var tile := node(parent)
		arc(tile, Vector3.ZERO, 4.54, 4.87, center - 9.6, center + 9.6, 0.0, 0.062, Color("#a46d45"))
		var board := node(parent, pivot)
		board.rotation.y = -deg_to_rad(center)
		var segment := node(board)
		arc(segment, pivot, 4.9, 9.0, center - 9.78, center + 9.78, -0.025, 0.013, Color("#b28257"), board.rotation.y)
		arc(segment, pivot, 8.85, 9.0, center - 9.78, center + 9.78, 0.013, 0.021, Color("#906544"), board.rotation.y)
		for r in [5.6, 6.65, 7.7]:
			arc(segment, pivot, r, r + 0.035, center - 9.72, center + 9.72, 0.013, 0.017, Color("#9e714b"), board.rotation.y)
		var lamp := node(parent, polar(4.30, center - 8.5, 0.99))
		lamp.rotation.y = -deg_to_rad(center - 8.5)
		shape(lamp, "octagon", Vector3(0, 0.05, 0), Vector3(0.15, 0.12, 0.15), INK)
		shape(lamp, "pipe", Vector3(0, 0.18, 0), Vector3(0.038, 0.27, 0.038), BRASS)
		shape(lamp, "octagon", Vector3(0, 0.30, 0), Vector3(0.15, 0.11, 0.15), INK)
		var bulb := shape(lamp, "ball", Vector3(0, 0.36, 0), Vector3(0.118, 0.112, 0.118), CREAM, true)
		ring(lamp, Vector3(0, 0.36, 0), 0.066, 0.080, BRASS)
		shape(lamp, "cone", Vector3(0, 0.435, 0), Vector3(0.17, 0.085, 0.17), BRASS)
		shape(lamp, "ball", Vector3(0, 0.485, 0), Vector3(0.048, 0.048, 0.048), BRASS)
		var flag := node(lamp, Vector3(0, 0.28, 0))
		shape(flag, "box", Vector3(0.15, -0.065, 0), Vector3(0.26, 0.14, 0.021), [ORANGE, Color("#ecb75b")][i % 2])
		var emblem := shape(flag, "box", Vector3(0.15, -0.065, 0.013), Vector3(0.056, 0.056, 0.007), CREAM)
		emblem.rotation.z = PI / 4.0
		var chain := node(lamp, Vector3(-0.055, 0.12, 0))
		for link in 3:
			var loop := ring(chain, Vector3(0, -0.045 * link, 0.04), 0.014, 0.021, BRASS)
			loop.rotation.x = PI / 2.0
			loop.rotation.y = PI / 2.0 * (link % 2)
		var crack := node(panel, Vector3(-0.26, 0.21, 0.054))
		for j in 4:
			var start := Vector3(0.030 * (j % 2), -0.074 * j, 0)
			var finish := Vector3(0.030 * ((j + 1) % 2), -0.074 * (j + 1), 0)
			bar(crack, start, finish, 0.024 - 0.003 * j, INK)
		crack.hide()
		sections.append({"panel": panel, "tile": tile, "board": segment, "flag": flag, "lamp": lamp, "bulb": bulb, "chain": chain, "crack": crack, "warning": warning})
	return sections

func arc(parent: Node3D, origin: Vector3, inner: float, outer: float, left: float, right: float, base: float, top: float, color: Color, yaw := 0.0, glow := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var subdivisions := maxi(2, roundi((right - left) / 3.0))
	for i in subdivisions:
		var a := lerpf(left, right, float(i) / subdivisions)
		var b := lerpf(left, right, float(i + 1) / subdivisions)
		var points: Array[Vector3] = [
			polar(inner, a, base), polar(inner, b, base), polar(inner, b, top), polar(inner, a, top),
			polar(outer, a, base), polar(outer, b, base), polar(outer, b, top), polar(outer, a, top)
		]
		var faces := [[0,1,2,3], [5,4,7,6], [3,2,6,7], [1,0,4,5]]
		if i == 0:
			faces.append([4,0,3,7])
		if i == subdivisions - 1:
			faces.append([1,5,6,2])
		for face: Array in faces:
			for vertex in [face[0], face[2], face[1], face[0], face[3], face[2]]:
				surface.set_smooth_group(-1)
				surface.add_vertex((points[vertex] - origin).rotated(Vector3.UP, -yaw))
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = material(color, glow)
	parent.add_child(mesh)

func pressed_tin(parent: Node3D, stamp: String, at: Vector3, size: Vector3, profile: PackedVector2Array, paint: Array) -> MeshInstance3D:
	if not meshes.has(stamp):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in profile.size() - 1:
			var slope := profile[row + 1] - profile[row]
			for sector in 20:
				for corner in [0, 2, 1, 0, 3, 2]:
					var angle := TAU * (sector + int(corner == 1 or corner == 2)) / 20.0
					var radius_height := profile[row + int(corner >= 2)]
					var radial := Vector3(sin(angle), 0.0, cos(angle))
					surface.set_color(paint[row])
					surface.set_normal((radial * slope.y - Vector3.UP * slope.x).normalized())
					surface.add_vertex(radial * radius_height.x + Vector3.UP * radius_height.y)
		surface.index()
		meshes[stamp] = surface.commit()
	if not materials.has("enamel"):
		var enamel := StandardMaterial3D.new()
		enamel.vertex_color_use_as_albedo = true
		enamel.vertex_color_is_srgb = true
		enamel.roughness = 0.31
		enamel.metallic = 0.18
		enamel.metallic_specular = 0.66
		materials["enamel"] = enamel
	var part := MeshInstance3D.new()
	part.mesh = meshes[stamp]
	part.material_override = materials["enamel"]
	parent.add_child(part)
	part.position = at
	part.scale = size
	return part

func toy(parent: Node3D, kind: String, elite: bool = false) -> Dictionary:
	if kind == "B":
		return _balloon_toy(parent, elite)
	if kind == "C":
		return _mortar_toy(parent, elite)
	var root := node(parent)
	shape(root, "ball", Vector3(0, 0.025, 0), Vector3(1.0, 0.035, 0.86), Color(0.13, 0.11, 0.09, 0.29), true)
	var rig := node(root)
	if elite:
		rig.scale = Vector3.ONE * (1.3 if kind == "H" else 1.22)
	var body := node(rig)
	var boss := kind in ["mini", "king"]
	var color := {"D": ORANGE, "S": TEAL, "H": Color("#c6533a"), "W": Color("#d98b2b"), "mini": ORANGE, "king": DEEP_TEAL}[kind] as Color
	var width := 1.38 if boss else 0.60
	var core_y := 2.03 if boss else 1.43
	var core_height := 1.68 if boss else 0.56
	var core_depth := 1.32 if boss else 0.58
	pressed_tin(body, "boiler_" + kind, Vector3(0, core_y, 0), Vector3(width, core_height, core_depth),
		PackedVector2Array([Vector2(0,-0.68), Vector2(0.30,-0.68), Vector2(0.31,-0.51), Vector2(0.38,-0.50), Vector2(0.48,-0.46), Vector2(0.49,-0.40), Vector2(0.44,-0.38),
			Vector2(0.50,-0.08), Vector2(0.49,0.18), Vector2(0.47,0.22), Vector2(0.47,0.27), Vector2(0.40,0.41), Vector2(0.28,0.49), Vector2(0,0.49)]),
		[INK, DEEP_TEAL, BRASS, INK, BRASS, CREAM, color, color, CREAM, BRASS, color, color, INK])
	for r_side in [-1.0, 1.0]:
		disc(body, Vector3(r_side * (0.46 if boss else 0.20), core_y + (0.28 if boss else 0.09), 0.57 if boss else 0.25), Vector3.ONE * (0.082 if boss else 0.040), BRASS)
	var eye_y := 2.68 if boss else 1.66
	var eye_z := 0.51 if boss else 0.21
	var eye_size := 0.33 if boss else 0.16
	var head_scale := 1.0 if boss else 0.45
	pressed_tin(body, "head_" + kind, Vector3(0, eye_y, 0), Vector3.ONE * head_scale,
		PackedVector2Array([Vector2(0,-0.19), Vector2(0.39,-0.19), Vector2(0.48,-0.14), Vector2(0.49,0.12),
			Vector2(0.52,0.13), Vector2(0.52,0.17), Vector2(0.45,0.20), Vector2(0.33,0.29), Vector2(0.13,0.34), Vector2(0,0.34)]),
		[INK, BRASS, color, INK, CREAM, BRASS, color, color, BRASS])
	disc(body, Vector3(0, eye_y, eye_z - 0.01), Vector3(eye_size * 1.59, 0.11, eye_size * 1.59), BRASS)
	var bezel := ring(body, Vector3(0, eye_y, eye_z + 0.032), eye_size * 0.62, eye_size * 0.78, BRASS)
	bezel.rotation.x = PI / 2.0
	disc(body, Vector3(0, eye_y, eye_z + 0.043), Vector3(eye_size * 1.30, 0.059, eye_size * 1.30), INK)
	var eye := shape(body, "ball", Vector3(0, eye_y, eye_z + 0.075), Vector3(eye_size, eye_size, eye_size * 0.45), Color("#ffad3b"), true)
	shape(eye, "ball", Vector3(-0.18, 0.19, 0.39), Vector3(0.27, 0.21, 0.17), Color("#fff0ae"), true)
	shape(eye, "ball", Vector3(0.21, -0.17, 0.41), Vector3(0.11, 0.09, 0.10), CREAM, true)
	var hatch := node(body, Vector3(0, 1.84 if boss else 1.39, 0.66 if boss else 0.274))
	var panel_size := 1.0 if boss else 0.47
	disc(hatch, Vector3.ZERO, Vector3(0.65, 0.07, 0.52) * panel_size, BRASS)
	disc(hatch, Vector3(0, 0, 0.036) * panel_size, Vector3(0.53, 0.06, 0.423) * panel_size, CREAM)
	for vent in [-1, 0, 1]:
		shape(hatch, "box", Vector3(0, vent * 0.079, 0.069) * panel_size, Vector3(0.31 - absf(vent) * 0.06, 0.029, 0.01) * panel_size, INK)
	var doors := []
	var pendulum := node(body, Vector3(0, 2.20, 0.66))
	if kind == "king":
		hatch.hide()
		articulate_clock(body, pendulum, doors)
	var limbs := []
	var arms := []
	for side in [-1.0, 1.0]:
		var shin := node(rig, Vector3(side * (0.40 if boss else 0.155), 0.53 if boss else 0.61, 0.014))
		var foot_width := 0.55 if boss else 0.28
		var leg_height := 0.91 if boss else 0.56
		shin.visible = kind != "S"
		if kind != "S":
			pressed_tin(shin, "leg", Vector3(0, 0.19 if boss else 0.015, 0), Vector3(foot_width, leg_height, foot_width),
				PackedVector2Array([Vector2(0,-0.78), Vector2(0.42,-0.78), Vector2(0.46,-0.61), Vector2(0.40,-0.24),
					Vector2(0.31,-0.19), Vector2(0.30,0.15), Vector2(0.40,0.16), Vector2(0.40,0.25), Vector2(0.24,0.29), Vector2(0.23,0.89), Vector2(0,0.89)]),
				[INK, INK, TEAL, BRASS, DEEP_TEAL, INK, BRASS, BRASS, INK, INK])
			shape(shin, "ball", Vector3(0, -0.40 if boss else -0.50, foot_width * 0.28), Vector3(foot_width, foot_width * 0.72, foot_width * 1.46), CREAM)
			shape(shin, "octagon", Vector3(0, -0.50 if boss else -0.58, foot_width * 0.31), Vector3(foot_width * 1.02, 0.065, foot_width * 1.37), INK)
		limbs.append(shin)
		var arm := node(body, Vector3(side * (0.68 if boss else 0.227), 2.27 if boss else 1.49, 0.027))
		shape(arm, "ball", Vector3.ZERO, Vector3.ONE * (0.54 if boss else 0.235), TEAL if kind != "S" else ORANGE)
		var shoulder_cap := disc(arm, Vector3(side * (0.24 if boss else 0.105), 0, 0), Vector3(0.27, 0.048, 0.27) if boss else Vector3(0.125, 0.024, 0.125), BRASS)
		shoulder_cap.rotation.z = PI / 2.0
		pressed_tin(arm, "gauntlet", Vector3(side * (0.16 if boss else 0.084), -0.28 if boss else -0.17, 0.055),
			Vector3(0.39, 0.53, 0.38) if boss else Vector3(0.17, 0.28, 0.19),
			PackedVector2Array([Vector2(0,-0.5), Vector2(0.46,-0.5), Vector2(0.49,-0.36), Vector2(0.48,0.03),
				Vector2(0.49,0.09), Vector2(0.45,0.18), Vector2(0.33,0.20), Vector2(0.27,0.48), Vector2(0,0.48)]),
			[INK, BRASS, DEEP_TEAL, CREAM, TEAL, BRASS, INK, INK])
		shape(arm, "ball", Vector3(side * (0.24 if boss else 0.078), -0.48 if boss else -0.34, 0.065), Vector3.ONE * (0.38 if boss else 0.16), INK)
		arms.append(arm)
	var spring := node(rig)
	if kind == "S":
		shape(spring, "octagon", Vector3(0, 0.13, 0.038), Vector3(0.39, 0.18, 0.46), DEEP_TEAL)
		shape(spring, "octagon", Vector3(0, 0.045, 0.038), Vector3(0.41, 0.075, 0.47), CREAM)
		var previous := Vector3(0.14, 0.22, 0)
		for i in range(1, 25):
			var angle := TAU * i / 6.0
			var next := Vector3(cos(angle) * 0.14, 0.22 + 0.98 * i / 24.0, sin(angle) * 0.14)
			bar(spring, previous, next, 0.066, BRASS)
			previous = next
	var key := node(body, Vector3(0, 3.00 if boss else 1.81, -0.04))
	if kind == "king":
		shape(key, "octagon", Vector3(0, 0.008, 0.04), Vector3(0.71, 0.10, 0.68), CREAM)
		for side in [-1, 1]:
			shape(key, "pipe", Vector3(0.26 * side, 0.10, 0.08), Vector3(0.083, 0.17, 0.083), CREAM)
		shape(key, "octagon", Vector3(0, 0.19, 0.04), Vector3(0.66, 0.10, 0.63), TEAL)
		shape(key, "cone", Vector3(0, 0.095, 0.22), Vector3(0.20, 0.17, 0.20), BRASS)
	else:
		var key_scale := 1.65 if boss else 1.0
		shape(key, "pipe", Vector3(0, 0.014, 0), Vector3(0.069, 0.17, 0.069) * key_scale, BRASS)
		for side in [-1, 1]:
			var handle := ring(key, Vector3(0.092 * side, 0.101, 0) * key_scale, 0.050 * key_scale, 0.091 * key_scale, BRASS)
			handle.rotation.x = PI / 2.0
	var shield := node(body, Vector3(0, 1.48, 0.34))
	if kind == "H":
		build_shield(shield)
	var horn: Node3D = null
	var horn_glow: MeshInstance3D = null
	if kind == "W":
		var hat := node(body, Vector3(0.0, 1.84, 0.0))
		shape(hat, "pipe", Vector3(0.0, 0.02, 0.0), Vector3(0.46, 0.04, 0.46), INK)
		shape(hat, "pipe", Vector3(0.0, 0.15, 0.0), Vector3(0.32, 0.26, 0.32), DEEP_TEAL)
		shape(hat, "pipe", Vector3(0.0, 0.07, 0.0), Vector3(0.34, 0.055, 0.34), BRASS)
		shape(hat, "ball", Vector3(0.0, 0.30, 0.06), Vector3(0.09, 0.14, 0.09), ORANGE)
		key.position = Vector3(0.0, 1.50, -0.32)
		key.rotation.x = -PI / 2.0
		horn = node(body, Vector3(0.0, 1.56, 0.24))
		var stem := shape(horn, "pipe", Vector3(0.0, 0.0, 0.08), Vector3(0.085, 0.20, 0.085), BRASS)
		stem.rotation.x = PI / 2.0
		var bell_flare := shape(horn, "cone", Vector3(0.0, 0.0, 0.22), Vector3(0.32, 0.22, 0.32), BRASS)
		bell_flare.rotation.x = -PI / 2.0
		var horn_rim := ring(horn, Vector3(0.0, 0.0, 0.32), 0.14, 0.175, BRASS)
		horn_rim.rotation.x = PI / 2.0
		horn_glow = disc(horn, Vector3(0.0, 0.0, 0.31), Vector3(0.24, 0.02, 0.24), Color("#ffe87a"), true)
		horn_glow.hide()
	var crown: Node3D = _build_crown(body, 2.13 if kind == "W" else 1.84) if elite else null
	var hammers := []
	if boss:
		for side in [-1.0, 1.0]:
			var hammer := node(body, Vector3(0.82 * side, 1.78, 0.23))
			build_hammer(hammer)
			hammers.append(hammer)
	var weak := _weak_fastener(parent)
	return {"root": root, "rig": rig, "body": body, "eye": eye, "hatch": hatch, "limbs": limbs, "arms": arms, "spring": spring, "key": key, "shield": shield, "horn": horn, "horn_glow": horn_glow, "crown": crown, "elite": elite, "hammers": hammers, "weak": weak, "doors": doors, "pendulum": pendulum}

func _build_crown(parent: Node3D, y: float) -> Node3D:
	var crown := node(parent, Vector3(0.0, y, 0.0))
	ring(crown, Vector3(0.0, 0.02, 0.0), 0.145, 0.195, BRASS)
	shape(crown, "pipe", Vector3(0.0, 0.045, 0.0), Vector3(0.34, 0.075, 0.34), BRASS)
	for spike in 6:
		var angle := TAU * spike / 6.0
		var tooth := shape(crown, "cone", Vector3(sin(angle) * 0.155, 0.145, cos(angle) * 0.155), Vector3(0.10, 0.15, 0.10), BRASS)
		tooth.rotation.y = angle
	shape(crown, "ball", Vector3(0.0, 0.06, 0.185), Vector3(0.075, 0.075, 0.05), Color("#ffe47a"), true)
	return crown

func _weak_fastener(parent: Node3D) -> Node3D:
	var weak := node(parent)
	var fastener := node(weak)
	disc(fastener, Vector3(0, 0, -0.08), Vector3(1.72, 0.30, 1.72), INK)
	disc(fastener, Vector3(0, 0, 0.08), Vector3(1.52, 0.14, 1.52), Color("#ffdfa2"), true)
	disc(fastener, Vector3(0, 0, 0.16), Vector3(1.32, 0.18, 1.32), BRASS)
	var weak_rim := ring(fastener, Vector3(0, 0, 0.14), 0.68, 0.79, BRASS)
	weak_rim.rotation.x = PI / 2.0
	for tooth in 3:
		var joint := node(fastener)
		joint.rotation.z = TAU * tooth / 3.0
		disc(joint, Vector3(0, 0.47, 0.26), Vector3(0.39, 0.14, 0.39), CREAM, true)
		disc(joint, Vector3(0, 0.47, 0.36), Vector3(0.17, 0.10, 0.17), INK)
	weak.hide()
	return weak

func _balloon_toy(parent: Node3D, elite: bool = false) -> Dictionary:
	var root := node(parent)
	shape(root, "ball", Vector3(0, 0.025, 0), Vector3(0.86, 0.030, 0.86), Color(0.13, 0.11, 0.09, 0.22), true)
	var rig := node(root)
	if elite:
		rig.scale = Vector3.ONE * 1.22
	var body := node(rig)
	pressed_tin(body, "basket_B", Vector3(0, 0.24, 0), Vector3(0.46, 0.38, 0.46),
		PackedVector2Array([Vector2(0,-0.54), Vector2(0.34,-0.54), Vector2(0.46,-0.32), Vector2(0.48,0.18),
			Vector2(0.52,0.28), Vector2(0.50,0.44), Vector2(0.38,0.48), Vector2(0,0.48)]),
		[INK, BRASS, DEEP_TEAL, TEAL, BRASS, CREAM, INK])
	ring(body, Vector3(0, 0.41, 0), 0.18, 0.23, BRASS)
	disc(body, Vector3(0, 0.27, 0.21), Vector3(0.19, 0.07, 0.19), BRASS)
	disc(body, Vector3(0, 0.27, 0.235), Vector3(0.14, 0.045, 0.14), INK)
	var eye := shape(body, "ball", Vector3(0, 0.27, 0.25), Vector3(0.12, 0.12, 0.05), Color("#ffad3b"), true)
	var hatch := node(body)
	hatch.hide()
	var limbs := [node(rig), node(rig)]
	var arms := []
	for side in [-1.0, 1.0]:
		var fin := node(body, Vector3(side * 0.22, 0.25, 0.0))
		shape(fin, "box", Vector3(side * 0.05, 0.0, 0.0), Vector3(0.12, 0.08, 0.15), BRASS)
		arms.append(fin)
	var key := node(body, Vector3(0, 0.28, -0.23))
	shape(key, "pipe", Vector3(0, 0, -0.04), Vector3(0.05, 0.11, 0.05), BRASS)
	for side in [-1.0, 1.0]:
		var loop := ring(key, Vector3(side * 0.065, 0.0, -0.095), 0.032, 0.058, BRASS)
		loop.rotation.x = PI / 2.0
	var balloon := node(body, Vector3(0, 1.10, 0))
	pressed_tin(balloon, "balloon_globe_B", Vector3.ZERO, Vector3(0.64, 0.64, 0.64),
		PackedVector2Array([Vector2(0,-0.50), Vector2(0.16,-0.47), Vector2(0.34,-0.36), Vector2(0.47,-0.16),
			Vector2(0.50,0.0), Vector2(0.47,0.18), Vector2(0.35,0.36), Vector2(0.18,0.47), Vector2(0,0.50)]),
		[BRASS, ORANGE, CREAM, ORANGE, CREAM, ORANGE, CREAM, BRASS])
	ring(balloon, Vector3.ZERO, 0.30, 0.335, BRASS)
	shape(balloon, "pipe", Vector3(0, 0.33, 0), Vector3(0.16, 0.09, 0.16), BRASS, true)
	shape(balloon, "ball", Vector3(0, 0.38, 0), Vector3(0.14, 0.09, 0.14), Color("#fff0ae"), true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			bar(balloon, Vector3(sx * 0.15, -0.68, sz * 0.15), Vector3(sx * 0.13, -0.28, sz * 0.13), 0.016, CREAM)
	var crown: Node3D = _build_crown(balloon, 0.42) if elite else null
	var spring := node(rig)
	var shield := node(body)
	var pendulum := node(body)
	var weak := _weak_fastener(parent)
	return {
		"root": root, "rig": rig, "body": body, "eye": eye, "hatch": hatch,
		"limbs": limbs, "arms": arms, "spring": spring, "key": key,
		"shield": shield, "horn": null, "horn_glow": null, "crown": crown, "elite": elite,
		"hammers": [], "weak": weak, "doors": [], "pendulum": pendulum,
		"balloon": balloon,
	}

func _mortar_toy(parent: Node3D, elite: bool = false) -> Dictionary:
	var root := node(parent)
	shape(root, "ball", Vector3(0, 0.025, 0), Vector3(1.18, 0.035, 1.08), Color(0.13, 0.11, 0.09, 0.30), true)
	var rig := node(root)
	if elite:
		rig.scale = Vector3.ONE * 1.22
	var body := node(rig)
	pressed_tin(body, "mortar_hull_C", Vector3(0, 0.86, 0), Vector3(0.76, 0.56, 0.72),
		PackedVector2Array([Vector2(0,-0.52), Vector2(0.46,-0.52), Vector2(0.50,-0.32), Vector2(0.48,0.12),
			Vector2(0.51,0.22), Vector2(0.44,0.40), Vector2(0.28,0.50), Vector2(0,0.50)]),
		[INK, BRASS, DEEP_TEAL, ORANGE, BRASS, CREAM, INK])
	disc(body, Vector3(0, 0.86, 0.35), Vector3(0.24, 0.08, 0.24), BRASS)
	disc(body, Vector3(0, 0.86, 0.378), Vector3(0.18, 0.05, 0.18), INK)
	var eye := shape(body, "ball", Vector3(0, 0.86, 0.40), Vector3(0.14, 0.14, 0.06), Color("#ffad3b"), true)
	var hatch := node(body)
	hatch.hide()
	var limbs := []
	for side in [-1.0, 1.0]:
		var leg := node(rig, Vector3(side * 0.34, 0.56, 0.22))
		bar(leg, Vector3(0, 0.08, 0), Vector3(side * 0.16, -0.52, 0.18), 0.11, INK)
		shape(leg, "octagon", Vector3(side * 0.16, -0.53, 0.18), Vector3(0.24, 0.09, 0.26), BRASS)
		limbs.append(leg)
	bar(body, Vector3(0, 0.62, -0.18), Vector3(0, 0.05, -0.52), 0.12, INK)
	shape(body, "octagon", Vector3(0, 0.04, -0.52), Vector3(0.26, 0.08, 0.26), BRASS)
	var arms := []
	for side in [-1.0, 1.0]:
		var mount := node(body, Vector3(side * 0.39, 0.92, 0.02))
		var gear := disc(mount, Vector3.ZERO, Vector3(0.24, 0.07, 0.24), BRASS)
		gear.rotation.z = PI / 2.0
		arms.append(mount)
	var key := node(body, Vector3(0, 0.96, -0.35))
	shape(key, "pipe", Vector3(0, 0, -0.06), Vector3(0.065, 0.15, 0.065), BRASS)
	for side in [-1.0, 1.0]:
		var loop := ring(key, Vector3(side * 0.085, 0, -0.13), 0.045, 0.080, BRASS)
		loop.rotation.x = PI / 2.0
	var barrel := node(body, Vector3(0, 0.98, 0.04))
	barrel.rotation.x = PI / 4.0
	pressed_tin(barrel, "mortar_barrel_C", Vector3(0, 0.38, 0), Vector3(0.36, 0.78, 0.36),
		PackedVector2Array([Vector2(0,-0.48), Vector2(0.46,-0.48), Vector2(0.50,-0.32), Vector2(0.42,0.28),
			Vector2(0.52,0.36), Vector2(0.52,0.48), Vector2(0.36,0.48), Vector2(0.34,0.38), Vector2(0,0.38)]),
		[INK, BRASS, DEEP_TEAL, BRASS, BRASS, CREAM, INK, INK])
	ring(barrel, Vector3(0, 0.72, 0), 0.16, 0.21, BRASS)
	var orb := shape(barrel, "ball", Vector3(0, 0.74, 0), Vector3(0.30, 0.30, 0.30), Color("#ff5b2e"), true)
	shape(orb, "ball", Vector3(-0.18, 0.18, 0.20), Vector3(0.32, 0.28, 0.24), Color("#ffe49e"), true)
	var crown: Node3D = _build_crown(body, 1.15) if elite else null
	var spring := node(rig)
	var shield := node(body)
	var pendulum := node(body)
	var weak := _weak_fastener(parent)
	return {
		"root": root, "rig": rig, "body": body, "eye": eye, "hatch": hatch,
		"limbs": limbs, "arms": arms, "spring": spring, "key": key,
		"shield": shield, "horn": null, "horn_glow": null, "crown": crown, "elite": elite,
		"hammers": [], "weak": weak, "doors": [], "pendulum": pendulum,
		"barrel": barrel, "orb": orb,
	}

func enemy_projectile(parent: Node3D, kind: String, radius: float) -> Node3D:
	var root := node(parent)
	if kind == "flywheel":
		var wheel := disc(root, Vector3.ZERO, Vector3(radius * 2.0, radius * 0.42, radius * 2.0), BRASS, true)
		wheel.rotation.x = PI / 2.0
		ring(root, Vector3.ZERO, radius * 0.72, radius * 0.98, ORANGE, true)
		shape(root, "ball", Vector3.ZERO, Vector3.ONE * radius * 0.75, CREAM, true)
	else:
		shape(root, "ball", Vector3.ZERO, Vector3.ONE * 2.0 * radius, Color("#ff5b2e"), true)
		shape(root, "ball", Vector3(-0.24, 0.28, 0.34) * radius, Vector3.ONE * 0.62 * radius, Color("#fff0ae"), true)
		var band := ring(root, Vector3.ZERO, radius * 0.82, radius * 1.06, BRASS, true)
		band.rotation.x = PI / 2.0
	return root

func build_shield(parent: Node3D) -> void:
	disc(parent, Vector3.ZERO, Vector3(0.43, 0.042, 0.55), BRASS)
	disc(parent, Vector3(0, 0, 0.024), Vector3(0.365, 0.025, 0.477), TEAL)
	disc(parent, Vector3(0, 0, 0.046), Vector3(0.117, 0.055, 0.117), CREAM)
	for i in 6:
		var a := TAU * i / 6.0
		disc(parent, Vector3(0.182 * cos(a), 0.23 * sin(a), 0.036), Vector3(0.045, 0.030, 0.045), CREAM)

func build_hammer(parent: Node3D) -> void:
	shape(parent, "octagon", Vector3(0, 0.49, 0.035), Vector3(0.116, 1.12, 0.12), BRASS)
	shape(parent, "octagon", Vector3(0, 0.22, 0.035), Vector3(0.16, 0.38, 0.16), INK)
	var mallet := pressed_tin(parent, "mallet", Vector3(0, 1.09, 0.047), Vector3.ONE,
		PackedVector2Array([Vector2(0,-0.31), Vector2(0.21,-0.31), Vector2(0.28,-0.25), Vector2(0.29,-0.20),
			Vector2(0.27,-0.17), Vector2(0.27,-0.09), Vector2(0.276,-0.075), Vector2(0.276,0.075), Vector2(0.27,0.09),
			Vector2(0.27,0.17), Vector2(0.29,0.20), Vector2(0.28,0.25), Vector2(0.21,0.31), Vector2(0,0.31)]),
		[CREAM, CREAM, BRASS, ORANGE, CREAM, BRASS, ORANGE, BRASS, CREAM, ORANGE, BRASS, CREAM, CREAM])
	mallet.rotation.x = PI / 2.0

func _golden_material(color: Color) -> StandardMaterial3D:
	var key := ["golden", color]
	if materials.has(key):
		return materials[key]
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.metallic = 0.78
	result.roughness = 0.18
	result.metallic_specular = 0.85
	result.emission_enabled = true
	result.emission = color
	result.emission_energy_multiplier = 0.55
	materials[key] = result
	return result

func projectile(parent: Node3D, slot: int, radius: float, glow := false, golden := false) -> Node3D:
	var result := node(parent)
	match slot:
		0:
			shape(result, "ball", Vector3.ZERO, Vector3.ONE * 2.0 * radius, SPIT, glow)
			shape(result, "ball", Vector3(-0.25, 0.28, 0.35) * radius, Vector3.ONE * 0.65 * radius, Color("#e1fcff"), true)
		1:
			shape(result, "ball", Vector3.ZERO, Vector3(2.0, 1.65, 1.85) * radius, NOSE, glow)
			shape(result, "ball", Vector3(-0.41, 0.24, 0.34) * radius, Vector3.ONE * 0.80 * radius, Color("#d1ed70"), glow)
		2:
			if golden:
				var base := shape(result, "ball", Vector3(0, -0.38, 0) * radius, Vector3(1.95, 1.02, 1.87) * radius, GOLD_DEEP, glow)
				var mid := shape(result, "ball", Vector3(-0.15, 0.13, 0) * radius, Vector3(1.45, 1.0, 1.37) * radius, GOLD, glow)
				var top := shape(result, "ball", Vector3(0.08, 0.60, 0) * radius, Vector3(0.92, 0.85, 0.91) * radius, GOLD_LIGHT, glow)
				base.material_override = _golden_material(GOLD_DEEP)
				mid.material_override = _golden_material(GOLD)
				top.material_override = _golden_material(GOLD_LIGHT)
				shape(result, "ball", Vector3(-0.35, 0.45, 0.35) * radius, Vector3.ONE * 0.42 * radius, Color("#fff8d6"), true)
			else:
				shape(result, "ball", Vector3(0, -0.38, 0) * radius, Vector3(1.95, 1.02, 1.87) * radius, BOMB, glow)
				shape(result, "ball", Vector3(-0.15, 0.13, 0) * radius, Vector3(1.45, 1.0, 1.37) * radius, Color("#945237"), glow)
				shape(result, "ball", Vector3(0.08, 0.60, 0) * radius, Vector3(0.92, 0.85, 0.91) * radius, Color("#ab6240"), glow)
	return result

func articulate_clock(body: Node3D, pendulum: Node3D, doors: Array) -> void:
	shape(body, "box", Vector3(0, 1.86, 0.63), Vector3(0.80, 0.77, 0.15), INK)
	shape(pendulum, "box", Vector3(0, -0.17, 0.085), Vector3(0.098, 0.39, 0.055), BRASS)
	shape(pendulum, "ball", Vector3(0, -0.33, 0.10), Vector3(0.245, 0.24, 0.10), BRASS)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_texture = preload("res://art/clock-case.webp")
	enamel.roughness = 0.42
	var inset := QuadMesh.new()
	inset.size = Vector2(0.35, 0.69)
	for side in [-1.0, 1.0]:
		var door := node(body, Vector3(side * 0.43, 1.86, 0.74))
		shape(door, "box", Vector3(-0.22 * side, 0, 0), Vector3(0.435, 0.78, 0.080), CREAM)
		var face := MeshInstance3D.new()
		face.mesh = inset
		face.material_override = enamel
		face.position = Vector3(-0.22 * side, 0, 0.052)
		door.add_child(face)
		shape(door, "ball", Vector3(-0.34 * side, 0, 0.063), Vector3.ONE * 0.079, BRASS)
		for hinge in [-0.30, 0.30]:
			shape(door, "box", Vector3(0, hinge, 0.045), Vector3(0.11, 0.13, 0.050), BRASS)
		doors.append(door)

func mud_crown(parent: Node3D, radius: float, tint_color := Color("#a5623890")) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := deg_to_rad(i * 7.5)
		var b := deg_to_rad((i + 1) * 7.5)
		var height_a := 0.45 + 0.55 * pow(absf(sin(a * 6.0)), 1.6)
		var height_b := 0.45 + 0.55 * pow(absf(sin(b * 6.0)), 1.6)
		var base_a := Vector3(cos(a) * 0.81 * radius, 0, sin(a) * 0.81 * radius)
		var base_b := Vector3(cos(b) * 0.81 * radius, 0, sin(b) * 0.81 * radius)
		var crest_a := Vector3(cos(a) * radius, height_a, sin(a) * radius)
		var crest_b := Vector3(cos(b) * radius, height_b, sin(b) * radius)
		for vertex in [base_a, crest_a, crest_b, base_a, crest_b, base_b]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var tint := material(tint_color, true).duplicate() as StandardMaterial3D
	tint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = tint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

func mud_slick(parent: Node3D) -> Node3D:
	var root := node(parent)
	shape(root, "pipe", Vector3(0.0, 0.012, 0.0), Vector3(1.96, 0.024, 1.96), Color("#466e69"), true)
	shape(root, "pipe", Vector3(0.0, 0.022, 0.0), Vector3(1.56, 0.018, 1.56), Color("#6a4b34"), true)
	ring(root, Vector3(0.0, 0.026, 0.0), 0.78, 0.96, Color("#7ec9c8d0"), true)
	shape(root, "ball", Vector3(-0.32, 0.032, -0.22), Vector3(0.46, 0.016, 0.24), Color("#c2f3f5cc"), true)
	shape(root, "ball", Vector3(0.28, 0.032, 0.20), Vector3(0.32, 0.014, 0.18), Color("#aeeaf0b8"), true)
	return root

func bomb_preview_ring(parent: Node3D) -> Dictionary:
	var root := node(parent, Vector3(0.0, 0.03, 0.0))
	root.name = "BombPreview"
	var outer := ring(root, Vector3.ZERO, 0.93, 1.0, Color("#a85f36c0"), true)
	var outer_material := outer.material_override.duplicate() as StandardMaterial3D
	outer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer.material_override = outer_material
	var fill := shape(root, "pipe", Vector3(0.0, -0.002, 0.0), Vector3(1.94, 0.004, 1.94), Color("#8a4d2e28"), true)
	var fill_material := fill.material_override.duplicate() as StandardMaterial3D
	fill_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill.material_override = fill_material
	var end_ring := ring(parent, Vector3(0.0, 0.032, 0.0), 0.88, 1.0, Color("#d98b54b0"), true)
	var end_material := end_ring.material_override.duplicate() as StandardMaterial3D
	end_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	end_ring.material_override = end_material
	end_ring.hide()
	var lane := bar(parent, Vector3.ZERO, Vector3.FORWARD, 0.12, Color("#d98b5490"), true)
	var lane_material := lane.material_override.duplicate() as StandardMaterial3D
	lane_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lane.material_override = lane_material
	lane.hide()
	root.hide()
	return {
		"root": root, "outer": outer, "outer_material": outer_material,
		"fill": fill, "fill_material": fill_material,
		"end_ring": end_ring, "end_material": end_material,
		"lane": lane, "lane_material": lane_material,
	}

func paint_barrel(parent: Node3D, theta: float, r: float) -> Node3D:
	var root := node(parent, polar(r, theta, 0.0))
	root.rotation.y = -deg_to_rad(theta)
	shape(root, "ball", Vector3(0, 0.025, 0), Vector3(1.15, 0.035, 1.15), Color(0.13, 0.11, 0.09, 0.28), true)
	shape(root, "octagon", Vector3(0, 0.21, 0), Vector3(0.92, 0.42, 0.92), INK)
	shape(root, "octagon", Vector3(0, 0.42, 0), Vector3(0.86, 0.06, 0.86), BRASS)
	shape(root, "pipe", Vector3(0, 0.90, 0), Vector3(0.80, 0.92, 0.80), Color("#e63e62"))
	shape(root, "pipe", Vector3(0, 0.90, 0), Vector3(0.82, 0.30, 0.82), Color("#ffcf40"))
	for band_y: float in [0.52, 0.90, 1.28]:
		ring(root, Vector3(0, band_y, 0), 0.38, 0.43, BRASS)
	shape(root, "pipe", Vector3(0, 1.37, 0), Vector3(0.72, 0.04, 0.72), Color("#33d6ff"), true)
	shape(root, "ball", Vector3(0, 1.45, 0), Vector3(0.24, 0.15, 0.24), Color("#fff184"), true)
	return root

func bell_pillar(parent: Node3D, theta: float) -> Dictionary:
	var root := node(parent, polar(Encounters.BELL_DISTANCE, theta, 0.0))
	root.rotation.y = -deg_to_rad(theta)
	shape(root, "ball", Vector3(0, 0.025, 0), Vector3(1.35, 0.035, 1.15), Color(0.13, 0.11, 0.09, 0.28), true)
	shape(root, "octagon", Vector3(0, 0.18, -0.34), Vector3(0.76, 0.36, 0.76), INK)
	shape(root, "octagon", Vector3(0, 0.38, -0.34), Vector3(0.62, 0.08, 0.62), BRASS)
	shape(root, "pipe", Vector3(0, 1.76, -0.34), Vector3(0.20, 2.74, 0.20), DEEP_TEAL)
	for collar_y: float in [0.95, 1.85, 2.75]:
		shape(root, "octagon", Vector3(0, collar_y, -0.34), Vector3(0.28, 0.09, 0.28), BRASS)
	shape(root, "box", Vector3(0, 3.08, -0.10), Vector3(0.22, 0.14, 0.82), INK)
	shape(root, "box", Vector3(0, 3.16, -0.10), Vector3(0.16, 0.05, 0.86), BRASS)
	bar(root, Vector3(0, 2.52, -0.34), Vector3(0, 3.05, 0.12), 0.07, BRASS)
	var pivot := node(root, Vector3(0.0, 2.98, 0.0))
	shape(pivot, "pipe", Vector3(0.0, -0.07, 0.0), Vector3(0.09, 0.16, 0.09), INK)
	var ready_mat := material(Color("#f4c24f")).duplicate() as StandardMaterial3D
	ready_mat.metallic = 0.72
	ready_mat.roughness = 0.20
	ready_mat.emission_enabled = true
	ready_mat.emission = Color("#ffd55c")
	ready_mat.emission_energy_multiplier = 0.42
	var cooldown_mat := material(Color("#6b513e")).duplicate() as StandardMaterial3D
	cooldown_mat.metallic = 0.32
	cooldown_mat.roughness = 0.64
	cooldown_mat.emission_enabled = false
	var crown_cap := shape(pivot, "ball", Vector3(0.0, -0.20, 0.0), Vector3(0.42, 0.24, 0.42), BRASS)
	var body_cone := shape(pivot, "cone", Vector3(0.0, -0.38, 0.0), Vector3(0.72, 0.48, 0.72), BRASS)
	var lip := ring(pivot, Vector3(0.0, -0.58, 0.0), 0.30, 0.38, BRASS)
	var clapper := shape(pivot, "ball", Vector3(0.0, -0.64, 0.0), Vector3(0.15, 0.15, 0.15), CREAM)
	var bell_meshes: Array[MeshInstance3D] = [crown_cap, body_cone, lip]
	for mesh in bell_meshes:
		mesh.material_override = ready_mat
	var glow_ring := ring(pivot, Vector3(0.0, -0.38, 0.0), 0.39, 0.44, Color("#ffe682cc"), true)
	glow_ring.rotation.x = PI / 2.0
	return {
		"root": root,
		"pivot": pivot,
		"bell_meshes": bell_meshes,
		"clapper": clapper,
		"glow_ring": glow_ring,
		"ready_material": ready_mat,
		"cooldown_material": cooldown_mat,
		"is_ready": true,
	}
