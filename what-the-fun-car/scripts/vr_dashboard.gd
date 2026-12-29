extends Node3D

const Bodywork := preload("res://assets/cars/rally_bodywork.gd")
const INK := Color("152d35")
const TEAL := Color("a6d7c4")
const GOLD := Color("ffd38a")
const LEATHER := Color("222a31")
const DISPLAY := Transform3D(Basis(Vector3.RIGHT, -0.47), Vector3(0, -0.469, -0.9))

var _wheel: MeshInstance3D
var _speed: Label3D
var _ready_action: Label3D


func _ready() -> void:
	_build_dashboard()
	_build_wheel()
	_speed = _readout(DISPLAY.translated_local(Vector3.UP * 0.02), AppLocale.title_font(), 104, Bodywork.IVORY)
	_readout(DISPLAY.translated_local(Vector3.DOWN * 0.031), AppLocale.body_font(), 48, TEAL).text = "KM/H"
	var signal_pose := Transform3D(Basis(Vector3.RIGHT, -0.27), Vector3(0, -0.277, -1.0))
	_ready_action = _readout(signal_pose, AppLocale.title_font(), 112, INK)
	var frame := Bodywork.block(_ready_action, Vector3(0, -0.004, -0.012), Vector3(0.35, 0.112, 0.008), INK)
	var lamp := Bodywork.block(_ready_action, Vector3(0, -0.004, -0.006), Vector3(0.336, 0.098, 0.004), Color("72f5bd"))
	for part: MeshInstance3D in [frame, lamp]:
		part.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	update(0.0, 0.0)


func update(steering: float, speed_kph: float, ready_action: String = "") -> void:
	_wheel.rotation.z = -steering * deg_to_rad(46.0)
	_speed.text = str(roundi(speed_kph))
	_ready_action.visible = not ready_action.is_empty()
	_ready_action.text = ready_action


func _build_dashboard() -> void:
	var dash := Node3D.new()
	var frame := Bodywork.material(INK)
	var trim := Bodywork.material(Color("50767a"))
	Bodywork.block(dash, Vector3(0, 0.41, -0.47), Vector3(1.13, 0.08, 0.09), INK)
	Bodywork.block(dash, Vector3(0, -0.66, -1), Vector3(1.34, 0.52, 0.12), INK)
	Bodywork.block(dash, Vector3(0, -0.435, -0.94), Vector3(1.34, 0.014, 0.012), GOLD)
	Bodywork.block(dash, Vector3(0, -0.72, -0.87), Vector3(1.34, 0.34, 0.16), LEATHER)
	Bodywork.block(dash, Vector3(0, -0.92, -0.23), Vector3(1.34, 0.06, 1.36), LEATHER)
	for side: float in [-1.0, 1.0]:
		var roof := Vector3(side * 0.52, 0.41, -0.47)
		var sill := Vector3(side * 0.56, -0.43, -1.015)
		Bodywork.rail(dash, sill, roof, 0.085, frame)
		var inset := Vector3(-side * 0.043, 0, 0.025)
		Bodywork.rail(dash, sill + inset, roof + inset, 0.014, trim)
		Bodywork.block(dash, Vector3(side * 0.615, -0.65, -0.23), Vector3(0.11, 0.52, 1.46), INK)
		Bodywork.block(dash, Vector3(side * 0.36, -0.503, -0.935), Vector3(0.18, 0.071, 0.014), LEATHER)
		for slat in 3:
			Bodywork.block(dash, Vector3(side * 0.36, -0.52 + slat * 0.017, -0.924), Vector3(0.16, 0.006, 0.01), Color("56747a"))
	Bodywork.block(dash, DISPLAY * Vector3(0, 0, -0.039), Vector3(0.306, 0.15, 0.062), Bodywork.METAL).basis = DISPLAY.basis
	Bodywork.block(dash, DISPLAY * Vector3(0, 0, -0.009), Vector3(0.29, 0.134, 0.012), Color("0b1a20")).basis = DISPLAY.basis
	_assemble(dash)


func _build_wheel() -> void:
	var wheel := Node3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.172
	rim.outer_radius = 0.212
	rim.rings = 48
	rim.ring_segments = 10
	Bodywork.part(wheel, Vector3.ZERO, rim, Bodywork.material(LEATHER)).rotation.x = PI * 0.5
	Bodywork.cylinder(wheel, Vector3(0, 0.192, 0), 0.022, 0.033, GOLD, 12).rotation.z = PI * 0.5
	for side: float in [-1.0, 1.0]:
		Bodywork.block(wheel, Vector3(side * 0.097, -0.018, 0), Vector3(0.19, 0.034, 0.019), Bodywork.METAL).rotation.z = -side * 0.18
		Bodywork.block(wheel, Vector3(side * 0.123, -0.023, 0.01), Vector3(0.07, 0.012, 0.003), INK).rotation.z = -side * 0.18
	Bodywork.block(wheel, Vector3(0, -0.1, 0), Vector3(0.036, 0.185, 0.019), Bodywork.METAL)
	Bodywork.cylinder(wheel, Vector3(0, 0, -0.086), 0.044, 0.21, LEATHER, 16).rotation.x = PI * 0.5
	Bodywork.cylinder(wheel, Vector3(0, 0, 0.016), 0.047, 0.02, Bodywork.IVORY, 16).rotation.x = PI * 0.5
	Bodywork.cylinder(wheel, Vector3(0, 0, 0.027), 0.036, 0.009, Color("c74224"), 16).rotation.x = PI * 0.5
	_wheel = _assemble(wheel)
	_wheel.position = Vector3(0, -0.497, -0.735)
	_wheel.rotation.x = -0.4


func _assemble(parts: Node3D) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: MeshInstance3D in parts.get_children():
		var arrays := (part.mesh as PrimitiveMesh).get_mesh_arrays()
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		surface.set_color(part.material_override.albedo_color)
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			surface.set_normal(part.basis * normals[index])
			surface.add_vertex(part.transform * positions[index])
	parts.free()
	surface.index()
	var material := Bodywork.material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var result := Bodywork.part(self, Vector3.ZERO, surface.commit(), material)
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result


func _readout(pose: Transform3D, font: Font, font_size: int, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.transform = pose
	label.font = font
	label.font_size = font_size
	label.pixel_size = 0.00075
	label.modulate = tint
	label.outline_size = 0
	add_child(label)
	return label
