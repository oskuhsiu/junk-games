extends Node3D

enum Kind { SINGLE, BIPLANE, TWIN_TURBOPROP, JET }

const BODYWORK = preload("res://assets/cars/rally_bodywork.gd")
const PAINT := Color("ffba38")
const ACCENT := Color("d94131")
const CREAM := Color("fff0d0")
const DARK := Color("27343b")
const GLASS := Color("337187")
const BRASS := Color("d59959")
const ALLOY := Color("b1bbbe")

var kind: Kind = Kind.SINGLE
var biplane_upper_wing_lift := 0.0
var collision_meshes: Array[MeshInstance3D] = []
var _airframe: Node3D
var _propellers: Array[Node3D] = []
var _paint_finish := BODYWORK.material(PAINT)


func _ready() -> void:
	_airframe = Node3D.new()
	_airframe.name = "Airframe"
	add_child(_airframe)
	match kind:
		Kind.SINGLE:
			_single()
		Kind.BIPLANE:
			_biplane()
		Kind.TWIN_TURBOPROP:
			_twin_turboprop()
		Kind.JET:
			_jet()


func _single() -> void:
	_fuselage([
		Vector4(-2.72, 0.08, 0.29, 0.27), Vector4(-2.54, 0.06, 0.43, 0.39),
		Vector4(-1.69, 0.02, 0.53, 0.48), Vector4(-0.7, -0.01, 0.56, 0.51),
		Vector4(0.70, -0.03, 0.51, 0.45), Vector4(2.27, 0.02, 0.23, 0.25),
		Vector4(3.04, 0.11, 0.12, 0.12),
	], [ACCENT, ACCENT, PAINT, PAINT, PAINT, PAINT])
	_fuselage([
		Vector4(-1.0, 0.39, 0.32, 0.12), Vector4(-0.58, 0.5, 0.40, 0.34),
		Vector4(0.12, 0.48, 0.41, 0.40), Vector4(0.19, 0.47, 0.407, 0.397),
		Vector4(0.73, 0.36, 0.23, 0.19), Vector4(0.94, 0.30, 0.12, 0.08),
	], [GLASS, Color("245d74"), CREAM, GLASS, GLASS])
	_airfoil([
		Vector4(-4.05, -0.51, 0.42, 0.02), Vector4(-3.84, -0.79, 0.53, 0.0),
		Vector4(-3.35, -0.94, 0.60, -0.04), Vector4(-3.14, -0.95, 0.61, -0.06),
		Vector4(0.0, -1.16, 0.88, -0.25),
		Vector4(3.14, -0.95, 0.61, -0.06), Vector4(3.35, -0.94, 0.60, -0.04),
		Vector4(3.84, -0.79, 0.53, 0.0), Vector4(4.05, -0.51, 0.42, 0.02),
	], 0.14, [ACCENT, ACCENT, CREAM, PAINT, PAINT, CREAM, ACCENT, ACCENT])
	_airfoil([
		Vector4(-1.46, 2.51, 3.14, 0.31), Vector4(-1.27, 2.21, 3.2, 0.29),
		Vector4(0.0, 1.91, 3.25, 0.26),
		Vector4(1.27, 2.21, 3.2, 0.29), Vector4(1.46, 2.51, 3.14, 0.31),
	], 0.12, [ACCENT, PAINT, PAINT, ACCENT])
	var fin := _airfoil([
		Vector4(0.16, 1.63, 3.20, 0.0), Vector4(1.08, 2.45, 3.24, 0.0),
		Vector4(1.27, 2.6, 3.23, 0.0), Vector4(1.34, 2.71, 3.08, 0.0),
	], 0.12, [ACCENT, CREAM, ACCENT])
	fin.rotation.z = PI * 0.5

	var strut := BODYWORK.material(CREAM)
	for side: float in [-1.0, 1.0]:
		BODYWORK.rail(_airframe, Vector3(side * 0.46, -0.23, -0.7), Vector3(side * 0.91, -0.8, -0.72), 0.12, strut)
		var tyre := BODYWORK.cylinder(_airframe, Vector3(side * 0.91, -0.8, -0.72), 0.30, 0.21, DARK, 12)
		tyre.rotation.z = PI * 0.5
		collision_meshes.append(tyre)
		BODYWORK.cylinder(_airframe, Vector3(side * 1.02, -0.8, -0.72), 0.16, 0.026, CREAM, 12).rotation.z = PI * 0.5
	var tail_wheel := BODYWORK.cylinder(_airframe, Vector3(0.0, -0.14, 2.67), 0.13, 0.11, DARK, 10)
	tail_wheel.rotation.z = PI * 0.5
	collision_meshes.append(tail_wheel)

	_propeller(Vector3(0.0, 0.08, -2.79), 2, 1.0, DARK, "Propeller")


func _biplane() -> void:
	_fuselage([
		Vector4(-2.52, 0.22, 0.43, 0.43), Vector4(-2.43, 0.22, 0.56, 0.54),
		Vector4(-1.94, 0.20, 0.56, 0.54), Vector4(-1.85, 0.18, 0.54, 0.51),
		Vector4(-0.50, 0.02, 0.53, 0.47), Vector4(0.70, -0.06, 0.46, 0.38),
		Vector4(2.58, -0.43, 0.20, 0.23), Vector4(2.99, -0.40, 0.10, 0.14),
	], [BRASS, DARK, BRASS, PAINT, PAINT, PAINT, PAINT], "Fuselage")
	_fuselage([
		Vector4(-0.18, 0.41, 0.15, 0.12), Vector4(-0.01, 0.41, 0.35, 0.29),
		Vector4(0.04, 0.41, 0.35, 0.29),
	], [GLASS, BRASS])
	var seat_rim := BODYWORK.cylinder(_airframe, Vector3(0, 0.34, 0.48), 0.39, 0.07, BRASS, 12)
	seat_rim.scale.z = 1.28
	var cockpit := BODYWORK.cylinder(_airframe, Vector3(0, 0.38, 0.48), 0.33, 0.04, DARK, 12)
	cockpit.scale.z = 1.32
	BODYWORK.block(_airframe, Vector3(0, 0.43, 0.77), Vector3(0.39, 0.20, 0.11), Color("9d563e")).rotation.x = 0.21

	var upper_wing_height := 1.12 + biplane_upper_wing_lift
	for upper: bool in [false, true]:
		var y := upper_wing_height if upper else -0.32
		var z := -0.45 if upper else 0.10
		var span := 4.15 if upper else 3.80
		_airfoil([
			Vector4(-span, z - 0.56, z + 0.54, y), Vector4(-span + 0.24, z - 0.84, z + 0.78, y),
			Vector4(-span + 0.59, z - 0.86, z + 0.79, y), Vector4(-span + 0.76, z - 0.86, z + 0.79, y),
			Vector4(0, z - 0.91, z + 0.79, y),
			Vector4(span - 0.76, z - 0.86, z + 0.79, y), Vector4(span - 0.59, z - 0.86, z + 0.79, y),
			Vector4(span - 0.24, z - 0.84, z + 0.78, y), Vector4(span, z - 0.56, z + 0.54, y),
		], 0.084, [CREAM, PAINT, CREAM, PAINT, PAINT, CREAM, PAINT, CREAM], "UpperWing" if upper else "LowerWing")

	var strut := BODYWORK.material(DARK)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.98, 0.18]:
			BODYWORK.rail(_airframe, Vector3(side * 2.86, -0.30, 0.08), Vector3(side * 3.04, upper_wing_height + 0.01, z), 0.095, strut)
			BODYWORK.rail(_airframe, Vector3(side * 0.38, 0.24, z + 0.32), Vector3(side * 0.78, upper_wing_height, z), 0.074, strut)
		BODYWORK.rail(_airframe, Vector3(side * 0.33, -0.18, -1.34), Vector3(side * 0.87, -0.77, -1.03), 0.11, strut)
		BODYWORK.rail(_airframe, Vector3(side * 0.39, -0.26, -0.02), Vector3(side * 0.87, -0.77, -1.03), 0.09, strut)
		_wheel(Vector3(side * 0.88, -0.77, -1.03), 0.33, 0.17)
	BODYWORK.rail(_airframe, Vector3(0, -0.46, 2.40), Vector3(0, -0.95, 2.66), 0.08, strut)
	_wheel(Vector3(0, -0.95, 2.66), 0.15, 0.10)
	_airfoil([
		Vector4(-1.51, 2.57, 2.92, -0.29), Vector4(-1.22, 2.17, 3.03, -0.29),
		Vector4(0, 1.83, 3.08, -0.29), Vector4(1.22, 2.17, 3.03, -0.29), Vector4(1.51, 2.57, 2.92, -0.29),
	], 0.10, [CREAM, PAINT, PAINT, CREAM], "Tailplane")
	_airfoil([
		Vector4(-0.31, 1.91, 3.06, 0), Vector4(0.54, 2.11, 3.12, 0), Vector4(0.83, 2.24, 3.07, 0),
		Vector4(1.11, 2.44, 2.93, 0), Vector4(1.19, 2.62, 2.80, 0),
	], 0.14, [PAINT, CREAM, PAINT, PAINT], "Fin").rotation.z = PI * 0.5
	_propeller(Vector3(0, 0.22, -2.60), 2, 1.03, Color("9d563e"), "Propeller")


func _twin_turboprop() -> void:
	_cabin([
		Vector4(-4.21, 0.01, 0.11, 0.15), Vector4(-3.72, 0.10, 0.47, 0.42),
		Vector4(-2.83, 0.19, 0.69, 0.68), Vector4(-2.32, 0.18, 0.73, 0.74),
		Vector4(1.83, 0.18, 0.73, 0.74), Vector4(2.62, 0.24, 0.55, 0.55),
		Vector4(3.57, 0.42, 0.25, 0.29), Vector4(4.12, 0.45, 0.09, 0.12),
	], 7, Color("287e83"))
	_airfoil([
		Vector4(-5.35, -0.28, 0.51, 0.80), Vector4(-4.91, -0.65, 0.66, 0.76),
		Vector4(-3.99, -0.71, 0.75, 0.71), Vector4(-3.82, -0.72, 0.77, 0.70),
		Vector4(0, -1.02, 1.05, 0.65),
		Vector4(3.82, -0.72, 0.77, 0.70), Vector4(3.99, -0.71, 0.75, 0.71),
		Vector4(4.91, -0.65, 0.66, 0.76), Vector4(5.35, -0.28, 0.51, 0.80),
	], 0.13, [PAINT, CREAM, PAINT, CREAM, CREAM, PAINT, CREAM, PAINT], "HighWing")
	for side: float in [-1.0, 1.0]:
		var engine := _fuselage([
			Vector4(-1.78, 0.38, 0.29, 0.29), Vector4(-1.66, 0.38, 0.39, 0.37),
			Vector4(-1.03, 0.39, 0.39, 0.38), Vector4(0.42, 0.42, 0.31, 0.33),
			Vector4(0.97, 0.51, 0.12, 0.14),
		], [ALLOY, PAINT, CREAM, CREAM], "LeftNacelle" if side < 0 else "RightNacelle")
		engine.position.x = side * 2.10
		_propeller(Vector3(side * 2.10, 0.38, -1.83), 4, 0.96, DARK, "LeftPropeller" if side < 0 else "RightPropeller")
	_airfoil([
		Vector4(0.46, 2.21, 4.11, 0), Vector4(1.35, 2.86, 4.13, 0),
		Vector4(1.51, 2.97, 4.13, 0), Vector4(1.85, 3.21, 4.10, 0),
	], 0.14, [PAINT, CREAM, PAINT], "Fin").rotation.z = PI * 0.5
	_airfoil([
		Vector4(-1.96, 3.57, 4.15, 1.78), Vector4(-1.62, 3.29, 4.17, 1.77),
		Vector4(0, 2.91, 4.18, 1.73), Vector4(1.62, 3.29, 4.17, 1.77), Vector4(1.96, 3.57, 4.15, 1.78),
	], 0.11, [PAINT, CREAM, CREAM, PAINT], "HighTailplane")
	_tricycle_gear(0.99, 0.47, -2.79)


func _jet() -> void:
	_cabin([
		Vector4(-4.85, 0.08, 0.09, 0.12), Vector4(-4.26, 0.13, 0.50, 0.41),
		Vector4(-3.37, 0.24, 0.74, 0.74), Vector4(-2.80, 0.22, 0.79, 0.80),
		Vector4(2.20, 0.22, 0.79, 0.80), Vector4(3.12, 0.29, 0.59, 0.56),
		Vector4(4.18, 0.49, 0.24, 0.25), Vector4(4.75, 0.54, 0.09, 0.10),
	], 10, Color("31527d"))
	for side: float in [-1.0, 1.0]:
		var sections: Array[Vector4] = [
			Vector4(side * 0.43, -1.23, 1.83, -0.06), Vector4(side * 2.22, -0.60, 1.60, 0.03),
			Vector4(side * 4.73, 1.29, 2.23, 0.32), Vector4(side * 5.02, 1.51, 2.32, 0.36),
			Vector4(side * 5.25, 1.95, 2.46, 0.94),
		]
		var colors: Array[Color] = [CREAM, CREAM, PAINT, PAINT]
		if side < 0:
			sections.reverse()
			colors.reverse()
		_airfoil(sections, 0.115, colors, "LeftSweptWing" if side < 0 else "RightSweptWing")
		var engine := _fuselage([
			Vector4(-1.57, -0.37, 0.40, 0.40), Vector4(-1.48, -0.37, 0.47, 0.46),
			Vector4(-1.32, -0.37, 0.49, 0.47), Vector4(-0.45, -0.37, 0.47, 0.44),
			Vector4(-0.04, -0.33, 0.36, 0.34), Vector4(0.20, -0.29, 0.27, 0.25),
		], [ALLOY, ALLOY, PAINT, PAINT, DARK], "LeftNacelle" if side < 0 else "RightNacelle")
		engine.position.x = side * 2.04
		var pylon := BODYWORK.block(_airframe, Vector3(side * 2.04, -0.01, -0.41), Vector3(0.14, 0.35, 0.85), ALLOY)
		pylon.rotation.x = -0.22
		for end: Vector2 in [Vector2(-1.58, 0.365), Vector2(0.21, 0.235)]:
			var fan := BODYWORK.cylinder(_airframe, Vector3(side * 2.04, -0.37 if end.x < 0 else -0.29, end.x), end.y, 0.032, DARK, 12)
			fan.rotation.x = PI * 0.5
			BODYWORK.cylinder(fan, Vector3(0, -0.027 if end.x < 0 else 0.027, 0), end.y * 0.31, 0.045, ALLOY, 8)
	_airfoil([
		Vector4(0.46, 1.93, 4.43, 0), Vector4(1.17, 2.98, 4.46, 0),
		Vector4(1.88, 3.61, 4.45, 0), Vector4(2.02, 3.72, 4.44, 0), Vector4(2.14, 3.82, 4.38, 0),
	], 0.14, [PAINT, PAINT, CREAM, PAINT], "Fin").rotation.z = PI * 0.5
	_airfoil([
		Vector4(-2.05, 3.94, 4.52, 0.56), Vector4(-1.76, 3.66, 4.48, 0.52),
		Vector4(0, 2.37, 4.14, 0.34), Vector4(1.76, 3.66, 4.48, 0.52), Vector4(2.05, 3.94, 4.52, 0.56),
	], 0.11, [PAINT, CREAM, CREAM, PAINT], "Tailplane")
	_tricycle_gear(1.36, 0.75, -3.23)


func _cabin(profiles: Array[Vector4], window_count: int, trim: Color) -> void:
	var shell_colors: Array[Color] = []
	shell_colors.resize(profiles.size() - 1)
	shell_colors.fill(CREAM)
	_fuselage(profiles, shell_colors, "Cabin")
	var belt := SurfaceTool.new()
	var pinstripe := SurfaceTool.new()
	var glass := SurfaceTool.new()
	for surface: SurfaceTool in [belt, pinstripe, glass]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side_radius := cos(PI * 0.125)
	var roof_radius := sin(PI * 0.125)
	for side: float in [-1.0, 1.0]:
		var outward := Vector3(side, 0, 0)
		for index: int in profiles.size() - 1:
			var a := profiles[index]
			var b := profiles[index + 1]
			var a_mid := Vector3(side * (a.z * side_radius + 0.008), a.y, a.x)
			var b_mid := Vector3(side * (b.z * side_radius + 0.008), b.y, b.x)
			BODYWORK.add_quad(belt, a_mid - Vector3.UP * a.w * 0.34, b_mid - Vector3.UP * b.w * 0.34, b_mid, a_mid, outward)
			BODYWORK.add_quad(pinstripe, a_mid, b_mid, b_mid + Vector3.UP * b.w * 0.06, a_mid + Vector3.UP * a.w * 0.06, outward)
		var front := profiles[1]
		var back := profiles[2]
		var front_roof := Vector3(side * (front.z * roof_radius + 0.008), front.y + front.w * side_radius + 0.01, front.x)
		var front_side := Vector3(side * (front.z * side_radius + 0.008), front.y + front.w * roof_radius + 0.01, front.x)
		var back_roof := Vector3(side * (back.z * roof_radius + 0.008), back.y + back.w * side_radius + 0.01, back.x)
		var back_side := Vector3(side * (back.z * side_radius + 0.008), back.y + back.w * roof_radius + 0.01, back.x)
		BODYWORK.add_quad(glass,
			Vector3(side * 0.032, front_roof.y, front.x), front_roof,
			back_roof, Vector3(side * 0.032, back_roof.y, back.x), Vector3.UP)
		if side > 0:
			BODYWORK.add_quad(glass, front_side, front_roof, back_roof, back_side, outward)
		else:
			BODYWORK.add_quad(glass, front_roof, front_side, back_side, back_roof, outward)
		var cabin := profiles[3]
		for index: int in window_count:
			var z := lerpf(cabin.x + 0.28, profiles[4].x - 0.21, float(index) / (window_count - 1))
			var center := Vector3(side * (cabin.z * side_radius + 0.008), cabin.y + 0.16, z)
			var edge := PackedVector3Array()
			for corner: int in 8:
				var angle := PI * 0.125 - side * TAU * corner / 8.0
				edge.append(center + Vector3(0, cos(angle) * 0.105, sin(angle) * 0.13))
			glass.set_normal(outward)
			for corner: int in range(1, 7):
				glass.add_vertex(edge[0])
				glass.add_vertex(edge[corner])
				glass.add_vertex(edge[corner + 1])
	BODYWORK.part(_airframe, Vector3.ZERO, belt.commit(), _paint_finish).name = "CabinBelt"
	BODYWORK.part(_airframe, Vector3.ZERO, pinstripe.commit(), BODYWORK.material(trim)).name = "Pinstripe"
	BODYWORK.part(_airframe, Vector3.ZERO, glass.commit(), BODYWORK.material(GLASS)).name = "Windows"


func _tricycle_gear(track: float, main_z: float, nose_z: float) -> void:
	var metal := BODYWORK.material(ALLOY)
	for side: float in [-1.0, 1.0]:
		BODYWORK.rail(_airframe, Vector3(side * 0.47, -0.20, main_z - 0.17), Vector3(side * track, -0.83, main_z), 0.11, metal)
		_wheel(Vector3(side * track, -0.83, main_z), 0.27, 0.21)
	BODYWORK.rail(_airframe, Vector3(0, -0.24, nose_z + 0.09), Vector3(0, -0.89, nose_z), 0.10, metal)
	_wheel(Vector3(0, -0.89, nose_z), 0.21, 0.15)


func _wheel(center: Vector3, radius: float, width: float) -> void:
	var tyre := BODYWORK.cylinder(_airframe, center, radius, width, DARK, 12)
	collision_meshes.append(tyre)
	tyre.name = "LeftWheel" if center.x < 0 else ("RightWheel" if center.x > 0 else "CenterWheel")
	tyre.rotation.z = PI * 0.5
	BODYWORK.cylinder(tyre, Vector3.ZERO, radius * 0.48, width + 0.02, ALLOY, 12)


func _propeller(center: Vector3, blades: int, size: float, blade_color: Color, node_name: String) -> void:
	var prop := Node3D.new()
	prop.name = node_name
	prop.position = center
	prop.rotation.z = 0.4
	prop.scale = Vector3.ONE * size
	_airframe.add_child(prop)
	_propellers.append(prop)
	for blade: int in blades:
		var angle := TAU * blade / blades
		var direction := Vector3(-sin(angle), cos(angle), 0)
		BODYWORK.block(prop, direction * 0.48, Vector3(0.17, 0.96, 0.07), blade_color).rotation.z = angle
		BODYWORK.block(prop, direction * 1.03, Vector3(0.16, 0.18, 0.062), CREAM).rotation.z = angle
	var spinner := CylinderMesh.new()
	spinner.top_radius = 0.025
	spinner.bottom_radius = 0.25
	spinner.height = 0.29
	spinner.radial_segments = 12
	spinner.rings = 0
	BODYWORK.part(prop, Vector3(0.0, 0.0, -0.10), spinner, BODYWORK.material(CREAM)).rotation.x = -PI * 0.5


func set_paint(color: Color) -> void:
	_paint_finish.albedo_color = color


func advance_propeller(delta: float) -> void:
	for prop: Node3D in _propellers:
		prop.rotation.z = fposmod(prop.rotation.z + delta * 39.0, TAU)


func _fuselage(profiles: Array[Vector4], colors: Array[Color], hull_name: String = "") -> MeshInstance3D:
	var sections: Array[PackedVector3Array] = []
	for profile: Vector4 in profiles:
		var section := PackedVector3Array()
		for i: int in 8:
			var angle := TAU * i / 8.0 + PI * 0.125
			section.append(Vector3(cos(angle) * profile.z, profile.y + sin(angle) * profile.w, profile.x))
		sections.append(section)
	return _loft(sections, colors, Vector3.BACK, hull_name)


func _airfoil(profiles: Array[Vector4], thickness: float, colors: Array[Color], hull_name: String = "") -> MeshInstance3D:
	var sections: Array[PackedVector3Array] = []
	for profile: Vector4 in profiles:
		var chord := profile.z - profile.y
		var depth := chord * thickness
		sections.append(PackedVector3Array([
			Vector3(profile.x, profile.w, profile.y),
			Vector3(profile.x, profile.w + depth * 0.63, profile.y + chord * 0.32),
			Vector3(profile.x, profile.w, profile.z),
			Vector3(profile.x, profile.w - depth * 0.37, profile.y + chord * 0.35),
		]))
	return _loft(sections, colors, Vector3.RIGHT, hull_name)


func _loft(sections: Array[PackedVector3Array], colors: Array[Color], axis: Vector3, hull_name: String) -> MeshInstance3D:
	var surfaces: Dictionary[Color, SurfaceTool] = {}
	for color: Color in colors:
		if surfaces.has(color):
			continue
		var finish := _paint_finish if color == PAINT else BODYWORK.material(color)
		finish.roughness = 0.48
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(finish)
		surfaces[color] = surface
	for i: int in sections.size() - 1:
		var surface := surfaces[colors[i]]
		var first := sections[i]
		var second := sections[i + 1]
		var center := Vector3.ZERO
		for j: int in first.size():
			center += first[j] + second[j]
		center /= 2.0 * first.size()
		for j: int in first.size():
			var next := (j + 1) % first.size()
			var face_center := (first[j] + first[next] + second[next] + second[j]) * 0.25
			BODYWORK.add_quad(surface, first[j], first[next], second[next], second[j], face_center - center)
	for end: int in [0, sections.size() - 1]:
		var section := sections[end]
		var normal := -axis if end == 0 else axis
		var surface := surfaces[colors[clampi(end - 1, 0, colors.size() - 1)]]
		surface.set_normal(normal)
		for i: int in range(1, section.size() - 1):
			var clockwise := (section[i + 1] - section[0]).cross(section[i] - section[0]).dot(normal) > 0.0
			surface.add_vertex(section[0])
			surface.add_vertex(section[i] if clockwise else section[i + 1])
			surface.add_vertex(section[i + 1] if clockwise else section[i])
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in surfaces.values():
		surface.commit(mesh)
	var part := BODYWORK.part(_airframe, Vector3.ZERO, mesh, null)
	if not hull_name.is_empty():
		part.name = hull_name
		collision_meshes.append(part)
	return part
