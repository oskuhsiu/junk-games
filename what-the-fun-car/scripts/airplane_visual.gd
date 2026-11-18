extends Node3D

const BODYWORK = preload("res://assets/cars/rally_bodywork.gd")
const PAINT := Color("ffba38")
const ACCENT := Color("d94131")
const CREAM := Color("fff0d0")
const DARK := Color("27343b")
const GLASS := Color("337187")

var _airframe: Node3D
var _propeller: Node3D
var _paint_finish := BODYWORK.material(PAINT)


func _ready() -> void:
	_airframe = Node3D.new()
	_airframe.name = "Airframe"
	add_child(_airframe)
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
		BODYWORK.cylinder(_airframe, Vector3(side * 0.91, -0.8, -0.72), 0.30, 0.21, DARK, 12).rotation.z = PI * 0.5
		BODYWORK.cylinder(_airframe, Vector3(side * 1.02, -0.8, -0.72), 0.16, 0.026, CREAM, 12).rotation.z = PI * 0.5
	BODYWORK.cylinder(_airframe, Vector3(0.0, -0.14, 2.67), 0.13, 0.11, DARK, 10).rotation.z = PI * 0.5

	_propeller = Node3D.new()
	_propeller.name = "Propeller"
	_propeller.position = Vector3(0.0, 0.08, -2.79)
	_propeller.rotation.z = 0.4
	_airframe.add_child(_propeller)
	for side: float in [-1.0, 1.0]:
		BODYWORK.block(_propeller, Vector3(0.0, side * 0.48, 0.0), Vector3(0.17, 0.96, 0.07), DARK)
		BODYWORK.block(_propeller, Vector3(0.0, side * 1.03, 0.0), Vector3(0.16, 0.18, 0.062), CREAM)
	var spinner := CylinderMesh.new()
	spinner.top_radius = 0.025
	spinner.bottom_radius = 0.25
	spinner.height = 0.29
	spinner.radial_segments = 12
	spinner.rings = 0
	BODYWORK.part(_propeller, Vector3(0.0, 0.0, -0.10), spinner, BODYWORK.material(CREAM)).rotation.x = -PI * 0.5


func set_paint(color: Color) -> void:
	_paint_finish.albedo_color = color


func advance_propeller(delta: float) -> void:
	_propeller.rotation.z = fposmod(_propeller.rotation.z + delta * 39.0, TAU)


func _fuselage(profiles: Array[Vector4], colors: Array[Color]) -> void:
	var sections: Array[PackedVector3Array] = []
	for profile: Vector4 in profiles:
		var section := PackedVector3Array()
		for i: int in 8:
			var angle := TAU * i / 8.0 + PI * 0.125
			section.append(Vector3(cos(angle) * profile.z, profile.y + sin(angle) * profile.w, profile.x))
		sections.append(section)
	_loft(sections, colors, Vector3.BACK)


func _airfoil(profiles: Array[Vector4], thickness: float, colors: Array[Color]) -> MeshInstance3D:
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
	return _loft(sections, colors, Vector3.RIGHT)


func _loft(sections: Array[PackedVector3Array], colors: Array[Color], axis: Vector3) -> MeshInstance3D:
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
	return BODYWORK.part(_airframe, Vector3.ZERO, mesh, null)
