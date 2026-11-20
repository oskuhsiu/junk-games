extends RefCounted

const Encounters = preload("res://encounters.gd")

const INK := Color("#26343c")
const TEAL := Color("#3a9690")
const DEEP_TEAL := Color("#265d60")
const ORANGE := Color("#e88437")
const CREAM := Color("#ffdea2")
const BRASS := Color("#d49a39")
const SAND := Color("#c88d58")
const SPIT := Color("#9ceaff")
const NOSE := Color("#a0d941")
const BOMB := Color("#793f29")
const SKIN := Color("#f8ad85")
const SKIN_LIGHT := Color("#ffc4a0")
const SKIN_SHADE := Color("#d57e65")

var materials := {}
var meshes := {}

func material(color: Color, glow := false) -> StandardMaterial3D:
	var key := [color, glow]
	if materials.has(key):
		return materials[key]
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.72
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
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#387a91")
	sky.sky_horizon_color = Color("#f7ddaa")
	sky.ground_horizon_color = Color("#edb87f")
	sky.ground_bottom_color = Color("#b16e50")
	sky.sun_angle_max = 20.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#ffe8c9")
	environment.ambient_light_energy = 0.58
	environment.fog_enabled = true
	environment.fog_light_color = Color("#ecc49a")
	environment.fog_density = 0.008
	var sky_node := WorldEnvironment.new()
	sky_node.environment = environment
	parent.add_child(sky_node)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff1d3")
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-51, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 25.0
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#9be3f0")
	fill.light_energy = 0.38
	fill.rotation_degrees = Vector3(-26, 145, 0)
	parent.add_child(fill)
	shape(parent, "pipe", Vector3(0, -0.18, 0), Vector3(152, 0.3, 152), SAND)
	shape(parent, "pipe", Vector3(0, -0.08, 0), Vector3(8.55, 0.16, 8.55), Color("#78988c"))
	for row in 6:
		for column in 8:
			var x := (column - 3.5) * 1.1
			var z := -(row + 0.5) * 0.87
			if Vector2(x, z).length() < 3.9:
				shape(parent, "box", Vector3(x, 0.005, z), Vector3(1.07, 0.014, 0.84), [Color("#8eab99"), Color("#a1b9a2")][(row + column) % 2])
	for i in 20:
		var angle := -102.0 + i * 11.0
		var radius := 26.0 + float((i * 7) % 13)
		var height := 2.1 + float((i * 11) % 8) * 0.75
		var hill := shape(parent, "octagon", polar(radius, angle, -0.25), Vector3(6.0, height, 4.4), [Color("#ac7153"), Color("#cf9766"), Color("#c38661")][i % 3])
		hill.rotation.y = i * 0.39
	for i in 10:
		var angle := -78.0 + i * 17.2
		var radius := 19.0 + float((i * 7) % 6)
		var at := polar(radius, angle)
		var crate := node(parent, at)
		crate.rotation.y = -deg_to_rad(angle) + 0.2
		var crate_height := 0.73 + 0.17 * float(i % 3)
		shape(crate, "box", Vector3(0, crate_height * 0.5, 0), Vector3(1.46, crate_height, 1.1), [Color("#a06640"), DEEP_TEAL, Color("#aa5e43")][i % 3])
		for side in [-1, 1]:
			shape(crate, "box", Vector3(0.62 * side, crate_height * 0.5, 0.565), Vector3(0.12, crate_height, 0.04), BRASS)
		if i % 2 == 0:
			var plank := shape(crate, "box", Vector3(0, crate_height * 0.5, 0.57), Vector3(1.32, 0.11, 0.045), CREAM.lerp(SAND, 0.35))
			plank.rotation.z = 0.33
	enclosure(parent)
	return wall(parent)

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
	for i in 6:
		var center := -50.0 + i * 20.0
		var pivot := polar(4.9, center)
		arc(parent, Vector3.ZERO, 4.15, 4.5, center - 10, center + 10, 0.0, Encounters.FRONT_WALL_HEIGHT, [DEEP_TEAL, Color("#326b68")][i % 2])
		arc(parent, Vector3.ZERO, 4.16, 4.49, center - 10, center + 10, 0.91, Encounters.FRONT_WALL_HEIGHT, BRASS)
		arc(parent, Vector3.ZERO, 4.13, 4.36, center - 10, center + 10, 0.12, 0.23, INK)
		var panel := node(parent, polar(4.125, center, 0.52))
		panel.rotation.y = -deg_to_rad(center)
		shape(panel, "box", Vector3.ZERO, Vector3(1.28, 0.46, 0.055), INK)
		shape(panel, "box", Vector3(0, 0, 0.034), Vector3(1.19, 0.38, 0.026), [TEAL, Color("#4f9d8e")][i % 2])
		for rivet in [-0.53, 0.53]:
			disc(panel, Vector3(rivet, 0.12, 0.056), Vector3(0.058, 0.018, 0.058), BRASS)
			disc(panel, Vector3(rivet, -0.12, 0.056), Vector3(0.058, 0.018, 0.058), BRASS)
		for stripe in [-1, 0, 1]:
			var slash := shape(panel, "box", Vector3(float(stripe) * 0.11, 0, 0.050), Vector3(0.038, 0.24, 0.014), CREAM)
			slash.rotation.z = -0.38
		var warning := node(parent)
		arc(warning, Vector3.ZERO, 4.20, 4.40, center - 7.5, center + 7.5, 1.05, 1.069, Color("#ffd560"), 0.0, true)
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
		shape(lamp, "cone", Vector3(0, 0.435, 0), Vector3(0.17, 0.085, 0.17), BRASS)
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

func toy(parent: Node3D, kind: String) -> Dictionary:
	var root := node(parent)
	shape(root, "ball", Vector3(0, 0.025, 0), Vector3(1.0, 0.035, 0.86), Color(0.13, 0.11, 0.09, 0.29), true)
	var rig := node(root)
	var body := node(rig)
	var boss := kind in ["mini", "king"]
	var color := {"D": ORANGE, "S": TEAL, "H": Color("#c6533a"), "mini": ORANGE, "king": DEEP_TEAL}[kind] as Color
	var width := 1.32 if boss else 0.59
	var core_y := 2.06 if boss else 1.40
	var core_height := 1.67 if boss else 0.49
	var core_depth := 1.28 if boss else 0.57
	shape(body, "octagon", Vector3(0, core_y, 0), Vector3(width, core_height, core_depth), color)
	for sign_y in [-1, 1]:
		shape(body, "octagon", Vector3(0, core_y + core_height * 0.43 * sign_y, 0), Vector3(width * 1.02, 0.064 if boss else 0.045, core_depth * 1.04), CREAM)
	var eye_y := 2.63 if boss else 1.65
	var eye_z := 0.64 if boss else 0.272
	var eye_size := 0.27 if boss else 0.155
	disc(body, Vector3(0, eye_y, eye_z), Vector3(eye_size * 1.28, 0.10, eye_size * 1.28), INK)
	var eye := disc(body, Vector3(0, eye_y, eye_z + 0.057), Vector3(eye_size, 0.021, eye_size), Color("#ffd96e"), true)
	disc(eye, Vector3(-0.19, 0.56, 0.19), Vector3(0.19, 0.10, 0.19), Color("#fff2be"), true)
	var hatch := node(body, Vector3(0, 1.86 if boss else 1.43, 0.69 if boss else 0.257))
	disc(hatch, Vector3.ZERO, Vector3(0.67 if boss else 0.33, 0.090, 0.67 if boss else 0.28), BRASS)
	disc(hatch, Vector3(0, 0, 0.048), Vector3(0.54 if boss else 0.26, 0.026, 0.54 if boss else 0.213), CREAM if boss else color)
	var doors := []
	var pendulum := node(body, Vector3(0, 2.20, 0.66))
	if kind == "king":
		hatch.hide()
		articulate_clock(body, pendulum, doors)
	var limbs := []
	var arms := []
	for side in [-1.0, 1.0]:
		var shin := node(rig, Vector3(side * (0.40 if boss else 0.155), 0.53 if boss else 0.61, 0.014))
		var foot_width := 0.55 if boss else 0.23
		var leg_height := 0.91 if boss else 0.56
		shin.visible = kind != "S"
		shape(shin, "octagon", Vector3(0, leg_height * 0.13, 0), Vector3(foot_width * 0.57, leg_height, foot_width * 0.65), DEEP_TEAL)
		shape(shin, "ball", Vector3(0, leg_height * 0.43, 0.01), Vector3(foot_width * 0.70, foot_width * 0.70, foot_width * 0.70), BRASS)
		shape(shin, "ball", Vector3(0, -0.43 if boss else -0.49, foot_width * 0.32), Vector3(foot_width, foot_width * 0.56, foot_width * 1.35), CREAM)
		shape(shin, "box", Vector3(0, -0.53 if boss else -0.58, foot_width * 0.31), Vector3(foot_width * 0.91, 0.05, foot_width * 1.16), INK)
		limbs.append(shin)
		var arm := node(body, Vector3(side * (0.68 if boss else 0.227), 2.27 if boss else 1.49, 0.027))
		shape(arm, "ball", Vector3.ZERO, Vector3.ONE * (0.54 if boss else 0.235), TEAL if kind != "S" else ORANGE)
		shape(arm, "octagon", Vector3(side * (0.18 if boss else 0.077), -0.25 if boss else -0.18, 0.055), Vector3(0.36, 0.53, 0.38) if boss else Vector3(0.108, 0.32, 0.145), DEEP_TEAL)
		shape(arm, "ball", Vector3(side * (0.24 if boss else 0.078), -0.48 if boss else -0.34, 0.065), Vector3.ONE * (0.38 if boss else 0.138), INK)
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
	var key := node(body, Vector3(0, 2.96 if boss else 1.76, -0.15))
	if kind == "king":
		shape(key, "octagon", Vector3(0, 0.008, 0.04), Vector3(0.71, 0.10, 0.68), CREAM)
		for side in [-1, 1]:
			shape(key, "pipe", Vector3(0.26 * side, 0.10, 0.08), Vector3(0.083, 0.17, 0.083), CREAM)
		shape(key, "octagon", Vector3(0, 0.19, 0.04), Vector3(0.66, 0.10, 0.63), TEAL)
		shape(key, "cone", Vector3(0, 0.095, 0.22), Vector3(0.20, 0.17, 0.20), BRASS)
	else:
		var key_scale := 1.65 if boss else 1.0
		shape(key, "pipe", Vector3(0, 0.014, 0), Vector3(0.06, 0.13, 0.06) * key_scale, BRASS)
		for side in [-1, 1]:
			var handle := ring(key, Vector3(0.067 * side, 0.06, 0) * key_scale, 0.036 * key_scale, 0.067 * key_scale, BRASS)
			handle.rotation.x = PI / 2.0
	var shield := node(body, Vector3(0, 1.48, 0.34))
	if kind == "H":
		build_shield(shield)
	var hammers := []
	if boss:
		for side in [-1.0, 1.0]:
			var hammer := node(body, Vector3(0.82 * side, 1.78, 0.23))
			build_hammer(hammer)
			hammers.append(hammer)
	var weak := node(parent)
	var fastener := node(weak)
	disc(fastener, Vector3(0, 0, -0.08), Vector3(1.72, 0.30, 1.72), INK)
	disc(fastener, Vector3(0, 0, 0.08), Vector3(1.52, 0.14, 1.52), Color("#ffdfa2"), true)
	disc(fastener, Vector3(0, 0, 0.16), Vector3(1.32, 0.18, 1.32), BRASS)
	for tooth in 3:
		var joint := node(fastener)
		joint.rotation.z = TAU * tooth / 3.0
		disc(joint, Vector3(0, 0.47, 0.26), Vector3(0.39, 0.14, 0.39), CREAM, true)
		disc(joint, Vector3(0, 0.47, 0.36), Vector3(0.17, 0.10, 0.17), INK)
	weak.hide()
	return {"root": root, "rig": rig, "body": body, "eye": eye, "hatch": hatch, "limbs": limbs, "arms": arms, "spring": spring, "key": key, "shield": shield, "hammers": hammers, "weak": weak, "doors": doors, "pendulum": pendulum}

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
	var center := Vector3(0, 1.09, 0.047)
	disc(parent, center, Vector3(0.49, 0.48, 0.49), ORANGE)
	disc(parent, center + Vector3(0, 0, 0.19), Vector3(0.52, 0.12, 0.52), CREAM)
	disc(parent, center - Vector3(0, 0, 0.19), Vector3(0.52, 0.12, 0.52), CREAM)

func projectile(parent: Node3D, slot: int, radius: float, glow := false) -> Node3D:
	var result := node(parent)
	match slot:
		0:
			shape(result, "ball", Vector3.ZERO, Vector3.ONE * 2.0 * radius, SPIT, glow)
			shape(result, "ball", Vector3(-0.25, 0.28, 0.35) * radius, Vector3.ONE * 0.65 * radius, Color("#e1fcff"), true)
		1:
			shape(result, "ball", Vector3.ZERO, Vector3(2.0, 1.65, 1.85) * radius, NOSE, glow)
			shape(result, "ball", Vector3(-0.41, 0.24, 0.34) * radius, Vector3.ONE * 0.80 * radius, Color("#d1ed70"), glow)
		2:
			shape(result, "ball", Vector3(0, -0.38, 0) * radius, Vector3(1.95, 1.02, 1.87) * radius, BOMB, glow)
			shape(result, "ball", Vector3(-0.15, 0.13, 0) * radius, Vector3(1.45, 1.0, 1.37) * radius, Color("#945237"), glow)
			shape(result, "ball", Vector3(0.08, 0.60, 0) * radius, Vector3(0.92, 0.85, 0.91) * radius, Color("#ab6240"), glow)
	return result

func articulate_clock(body: Node3D, pendulum: Node3D, doors: Array) -> void:
	shape(body, "box", Vector3(0, 1.86, 0.63), Vector3(0.80, 0.77, 0.15), INK)
	shape(pendulum, "box", Vector3(0, -0.17, 0.085), Vector3(0.098, 0.39, 0.055), BRASS)
	shape(pendulum, "ball", Vector3(0, -0.33, 0.10), Vector3(0.245, 0.24, 0.10), BRASS)
	for side in [-1.0, 1.0]:
		var door := node(body, Vector3(side * 0.43, 1.86, 0.74))
		shape(door, "box", Vector3(-0.22 * side, 0, 0), Vector3(0.435, 0.78, 0.080), CREAM)
		shape(door, "box", Vector3(-0.22 * side, 0, 0.047), Vector3(0.35, 0.69, 0.019), TEAL)
		shape(door, "ball", Vector3(-0.34 * side, 0, 0.063), Vector3.ONE * 0.079, BRASS)
		for hinge in [-0.30, 0.30]:
			shape(door, "box", Vector3(0, hinge, 0.045), Vector3(0.11, 0.13, 0.050), BRASS)
		doors.append(door)

func mud_crown(parent: Node3D, radius: float) -> MeshInstance3D:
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
	var tint := material(Color("#a5623890"), true).duplicate() as StandardMaterial3D
	tint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = tint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh
