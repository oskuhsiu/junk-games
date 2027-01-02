extends RefCounted

const Parts = preload("res://assets/cars/rally_bodywork.gd")
const TRAFFIC_FONT = preload("res://assets/type/Barlow-SemiBold.ttf")
const TAXI := 1
const INK := Color("1c2930")
const CHARCOAL := Color("273138")
const CREAM := Color("f4ecd8")
const TAXI_YELLOW := Color("f3be34")
const GLASS := Color("294856")


class Chassis extends Node3D:
	var paint_panel: MeshInstance3D
	var lights: Array[MeshInstance3D] = []
	var brake_lights := Node3D.new()
	var wheel_x := 0.88
	var wheel_z := 1.32
	var hull := Vector3(1.98, 1.48, 4.40)


var brake: StandardMaterial3D
var _headlight_mat: StandardMaterial3D
var _parked_headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var taxi_sign_lens: StandardMaterial3D
var _van_roof_mat: StandardMaterial3D
var _detail_box_mesh := BoxMesh.new()
var _box_meshes: Dictionary[Vector3, BoxMesh] = {}
var _vehicle_box_pairs: Dictionary[Array, ArrayMesh] = {}
var _vehicle_details: Dictionary[int, ArrayMesh] = {}


func _init() -> void:
	_trim_mat = material(CHARCOAL, 0.75)
	_glass_mat = material(GLASS, 0.25, 0.15)
	_headlight_mat = material(Color("fff6d4"), 0.25, 0.0, Color("fff0ba"), 1.1)
	_parked_headlight_mat = material(CREAM, 0.3)
	_taillight_mat = material(Color("8a2420"), 0.4)
	brake = material(Color("ff3b2f"), 0.25, 0.0, Color("ff3b2f"), 1.65)
	taxi_sign_lens = material(Color("ffedb7"), 0.3, 0.0, TAXI_YELLOW, 0.9)
	_van_roof_mat = material(CREAM, 0.65)


static func material(color: Color, roughness := 0.8, metallic := 0.0, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func build(kind: int, paint: StandardMaterial3D, active_lights: bool) -> Chassis:
	var parent := Chassis.new()
	parent.name = "Chassis"
	var body_size := Vector3(1.94, 0.68, 4.35)
	var cabin_size := Vector3(1.66, 0.60, 2.05)
	var cabin_off := Vector3(0.0, 1.12, 0.16)

	match kind:
		2:
			body_size = Vector3(1.76, 0.66, 3.40)
			cabin_size = Vector3(1.56, 0.62, 1.85)
			cabin_off = Vector3(0.0, 1.10, 0.22)
			parent.wheel_x = 0.80
			parent.wheel_z = 1.05
			parent.hull = Vector3(1.80, 1.46, 3.46)
		3:
			body_size = Vector3(2.04, 0.80, 4.55)
			cabin_size = Vector3(1.82, 0.72, 2.55)
			cabin_off = Vector3(0.0, 1.28, 0.25)
			parent.wheel_x = 0.94
			parent.wheel_z = 1.40
			parent.hull = Vector3(2.08, 1.76, 4.60)
		4:
			body_size = Vector3(2.06, 1.45, 4.75)
			cabin_size = Vector3(1.90, 0.56, 1.45)
			cabin_off = Vector3(0.0, 1.42, -1.45)
			parent.wheel_x = 0.95
			parent.wheel_z = 1.46
			parent.hull = Vector3(2.10, 2.05, 4.80)
		5:
			body_size = Vector3(2.42, 2.25, 8.60)
			cabin_size = Vector3(2.36, 0.92, 7.90)
			cabin_off = Vector3(0.0, 1.88, 0.0)
			parent.wheel_x = 1.12
			parent.wheel_z = 2.65
			parent.hull = Vector3(2.46, 2.65, 8.65)

	var body_center := Vector3(0.0, 0.28 + body_size.y * 0.5, 0.0)
	if kind == 4:
		parent.paint_panel = _v_box(parent, body_size, body_center, paint)
		_v_box(parent, Vector3(1.98, 0.72, 3.15), Vector3(0.0, 1.56, 0.74), _van_roof_mat)
		_v_box(parent, Vector3(1.80, 0.56, 0.14), Vector3(0.0, 1.44, -2.35), _glass_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif kind == 5:
		parent.paint_panel = _v_box(parent, body_size, body_center, paint)
		var route_mat := material(Color("ffc773"), 0.4, 0.0, Color("f5a548"), 0.9)
		var route_box := _v_box(parent, Vector3(1.44, 0.132, 0.036), Vector3(0.0, 2.434, -4.375), route_mat)
		route_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.lights.append(route_box)
		_traffic_label(parent, "M1  METRO PLAZA", Vector3(0.0, 2.434, -4.397), 0.0043, PI)
	else:
		parent.paint_panel = _vehicle_box_pair(parent, paint, body_size, body_center, cabin_size, cabin_off)
		var glass_center := cabin_off + Vector3(0.0, -0.02, 0.0)
		var side_glass := Vector3(cabin_size.x + 0.06, cabin_size.y * 0.70, cabin_size.z - 0.22)
		var end_glass := Vector3(cabin_size.x - 0.18, cabin_size.y * 0.70, cabin_size.z + 0.06)
		_vehicle_box_pair(parent, _glass_mat, side_glass, glass_center, end_glass, glass_center).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == TAXI:
			var beacon := cabin_off + Vector3(0.0, cabin_size.y * 0.5 + 0.115, -0.15)
			var sign_box := _v_box(parent, Vector3(0.62, 0.17, 0.30), beacon, taxi_sign_lens)
			sign_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.lights.append(sign_box)
			for end: float in [-1.0, 1.0]:
				var yaw := PI if end < 0.0 else 0.0
				_traffic_label(parent, "TAXI", beacon + Vector3(0.0, 0.001, end * 0.153), 0.0047, yaw)
				_traffic_label(parent, "TX-204", Vector3(0.0, 0.486, end * 2.294), 0.0028, yaw)

	if kind == TAXI or kind == 5:
		if not _vehicle_details.has(kind):
			_vehicle_details[kind] = _taxi_details(body_size, cabin_size, cabin_off) if kind == TAXI else _bus_details()
		var details := Parts.part(parent, Vector3.ZERO, _vehicle_details[kind], null)
		details.name = "TaxiDetails" if kind == TAXI else "BusDetails"
		details.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var bumper_z := body_size.z * 0.5 + 0.03
	var bumper_y := 0.40 if kind == TAXI or kind == 5 else 0.38
	var bumper_size := Vector3(body_size.x * 0.92, 0.20, 0.14)
	_vehicle_box_pair(parent, _trim_mat, bumper_size, Vector3(0.0, bumper_y, -bumper_z), bumper_size, Vector3(0.0, bumper_y, bumper_z)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var hl_y := 0.72 if kind < 5 else 0.88
	var hl_x := body_size.x * 0.34
	var headlight_material := _headlight_mat if active_lights else _parked_headlight_mat
	var headlight_size := Vector3(0.32, 0.16, 0.08)
	var left_headlight := Vector3(-hl_x, hl_y, -bumper_z - 0.02)
	var right_headlight := Vector3(hl_x, hl_y, -bumper_z - 0.02)
	var headlights := _vehicle_box_pair(parent, headlight_material, headlight_size, left_headlight, headlight_size, right_headlight)
	headlights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.lights.append(headlights)

	parent.add_child(parent.brake_lights)
	var taillight_size := Vector3(0.34, 0.15, 0.08)
	var left_taillight := Vector3(-hl_x, hl_y, bumper_z + 0.02)
	var right_taillight := Vector3(hl_x, hl_y, bumper_z + 0.02)
	_vehicle_box_pair(parent, _taillight_mat, taillight_size, left_taillight, taillight_size, right_taillight).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if active_lights:
		var brake_size := Vector3(0.38, 0.18, 0.10)
		var left_brake := Vector3(-hl_x, hl_y, bumper_z + 0.04)
		var right_brake := Vector3(hl_x, hl_y, bumper_z + 0.04)
		_vehicle_box_pair(parent.brake_lights, brake, brake_size, left_brake, brake_size, right_brake).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.brake_lights.hide()
	return parent


func _taxi_details(body_size: Vector3, cabin_size: Vector3, cabin_off: Vector3) -> ArrayMesh:
	var surfaces: Dictionary[Material, SurfaceTool] = {}
	var white := material(Color("fff9ee"), 0.54)
	var black := material(Color("151b1e"), 0.48)
	var chrome := material(Color("b9c9c9"), 0.28, 0.65)
	var reflection := material(Color("5b8089"), 0.32, 0.14)
	var glass_x := (cabin_size.x + 0.06) * 0.5
	var sign := cabin_off + Vector3(0.0, cabin_size.y * 0.5, -0.15)
	_detail_box(surfaces, Vector3(0.72, 0.048, 0.41), sign + Vector3.UP * 0.024, _trim_mat)
	_detail_box(surfaces, Vector3(0.72, 0.17, 0.052), Vector3(0.0, 0.735, -2.193), _trim_mat)
	for slat in 3:
		_detail_box(surfaces, Vector3(0.66, 0.012, 0.022), Vector3(0.0, 0.684 + slat * 0.046, -2.225), chrome)
	for side: float in [-1.0, 1.0]:
		for column in 28:
			var z := (column - 13.5) * 0.134
			for row in 2:
				var finish := white if (column + row) % 2 == 0 else black
				_detail_box(surfaces, Vector3(0.008, 0.084, 0.133), Vector3(side * (body_size.x * 0.5 + 0.003), 0.77 + row * 0.085, z), finish)
		_detail_box(surfaces, Vector3(0.019, 0.028, 1.87), cabin_off + Vector3(side * (glass_x + 0.007), -0.235, 0.0), chrome)
		_detail_box(surfaces, Vector3(0.010, 0.045, 1.81), cabin_off + Vector3(side * (glass_x + 0.005), 0.157, 0.0), reflection)
		for pillar: Vector2 in [Vector2(-0.83, 0.22), Vector2(-0.03, 0.04), Vector2(0.83, -0.20)]:
			var point := cabin_off + Vector3(side * (glass_x + 0.011), -0.02, pillar.x)
			_detail_box(surfaces, Vector3(0.022, 0.421, 0.078), point, black, Basis(Vector3.RIGHT, pillar.y))
		var glass_front := cabin_off.z - (cabin_size.z + 0.06) * 0.5
		_detail_box(surfaces, Vector3(0.072, 0.424, 0.022), Vector3(side * 0.727, cabin_off.y - 0.02, glass_front - 0.007), _trim_mat)
		_detail_box(surfaces, Vector3(0.19, 0.045, 0.076), Vector3(side * 0.936, 1.008, -0.67), _trim_mat)
		_detail_box(surfaces, Vector3(0.142, 0.104, 0.195), Vector3(side * 1.019, 1.048, -0.68), _trim_mat)
		_detail_box(surfaces, Vector3(0.102, 0.068, 0.012), Vector3(side * 1.034, 1.048, -0.582), reflection)
		for handle_z: float in [-0.22, 0.70]:
			_detail_box(surfaces, Vector3(0.018, 0.026, 0.14), Vector3(side * 0.976, 0.921, handle_z), chrome)
	for end: float in [-1.0, 1.0]:
		_detail_box(surfaces, Vector3(0.36, 0.13, 0.035), Vector3(0.0, 0.486, end * 2.264), _trim_mat)
		_detail_box(surfaces, Vector3(0.31, 0.095, 0.016), Vector3(0.0, 0.486, end * 2.284), white)
	return _detail_mesh(surfaces)


func _bus_details() -> ArrayMesh:
	var surfaces: Dictionary[Material, SurfaceTool] = {}
	var cream := material(CREAM, 0.55)
	var steel := material(Color("b4c1c0"), 0.33, 0.55)
	var reflection := material(Color("557b87"), 0.30, 0.15)
	var dark := material(INK, 0.62)
	var rake := Basis(Vector3.RIGHT, 0.045)
	_detail_box(surfaces, Vector3(2.45, 1.15, 8.62), Vector3(0.0, 2.0, 0.0), cream)
	_detail_box(surfaces, Vector3(2.37, 0.075, 8.48), Vector3(0.0, 2.597, 0.0), _trim_mat)
	_detail_box(surfaces, Vector3(2.24, 0.795, 0.055), Vector3(0.0, 1.934, -4.344), dark, rake)
	_detail_box(surfaces, Vector3(2.11, 0.692, 0.021), Vector3(0.0, 1.932, -4.377), _glass_mat, rake)
	_detail_box(surfaces, Vector3(2.05, 0.062, 0.016), Vector3(0.0, 2.214, -4.386), reflection, rake)
	_detail_box(surfaces, Vector3(1.65, 0.203, 0.070), Vector3(0.0, 2.434, -4.34), dark)
	_detail_box(surfaces, Vector3(2.04, 0.66, 0.052), Vector3(0.0, 1.943, 4.327), _trim_mat)
	_detail_box(surfaces, Vector3(1.91, 0.55, 0.021), Vector3(0.0, 1.943, 4.356), _glass_mat)
	_detail_box(surfaces, Vector3(1.86, 0.054, 0.012), Vector3(0.0, 2.155, 4.366), reflection)
	_detail_box(surfaces, Vector3(1.45, 0.49, 0.047), Vector3(0.0, 1.035, 4.324), dark)
	for slat in 5:
		_detail_box(surfaces, Vector3(1.33, 0.024, 0.025), Vector3(0.0, 0.866 + slat * 0.080, 4.351), steel)
	for wiper: float in [-1.0, 1.0]:
		_detail_box(surfaces, Vector3(0.024, 0.38, 0.019), Vector3(wiper * 0.43, 1.775, -4.411), dark, Basis(Vector3.BACK, wiper * 0.87))
	for pod_z: float in [-1.38, 1.35]:
		_detail_box(surfaces, Vector3(1.57, 0.07, 1.36), Vector3(0.0, 2.64, pod_z), dark)
		_detail_box(surfaces, Vector3(1.45, 0.125, 1.20), Vector3(0.0, 2.712, pod_z), cream)
		for side: float in [-1.0, 1.0]:
			for slat in 5:
				_detail_box(surfaces, Vector3(0.018, 0.049, 0.098), Vector3(side * 0.726, 2.712, pod_z + (slat - 2) * 0.171), _trim_mat)
	for side: float in [-1.0, 1.0]:
		_detail_box(surfaces, Vector3(0.032, 0.052, 8.27), Vector3(side * 1.224, 1.425, 0.0), steel)
		for skirt: Vector2 in [Vector2(-3.63, 1.15), Vector2(0.0, 4.42), Vector2(3.63, 1.15)]:
			_detail_box(surfaces, Vector3(0.048, 0.301, skirt.y), Vector3(side * 1.221, 0.511, skirt.x), _trim_mat)
		for bay in 7:
			if side > 0.0 and (bay == 0 or bay == 3):
				continue
			var bay_z := (bay - 3) * 1.12
			_detail_box(surfaces, Vector3(0.038, 0.755, 1.057), Vector3(side * 1.237, 1.956, bay_z), dark)
			_detail_box(surfaces, Vector3(0.016, 0.632, 0.950), Vector3(side * 1.259, 1.957, bay_z), _glass_mat)
			_detail_box(surfaces, Vector3(0.012, 0.052, 0.920), Vector3(side * 1.265, 2.190, bay_z), reflection)
		_detail_box(surfaces, Vector3(0.27, 0.054, 0.14), Vector3(side * 1.28, 2.075, -4.11), _trim_mat)
		_detail_box(surfaces, Vector3(0.10, 0.32, 0.187), Vector3(side * 1.369, 1.959, -4.13), _trim_mat)
		_detail_box(surfaces, Vector3(0.070, 0.25, 0.014), Vector3(side * 1.380, 1.962, -4.032), reflection)
	for door_z: float in [-3.36, 0.0]:
		_detail_box(surfaces, Vector3(0.05, 1.713, 1.06), Vector3(1.247, 1.433, door_z), steel)
		_detail_box(surfaces, Vector3(0.024, 1.614, 0.978), Vector3(1.274, 1.433, door_z), dark)
		for leaf: float in [-1.0, 1.0]:
			var leaf_z := door_z + leaf * 0.239
			_detail_box(surfaces, Vector3(0.012, 1.104, 0.417), Vector3(1.291, 1.660, leaf_z), _glass_mat)
			_detail_box(surfaces, Vector3(0.012, 0.048, 0.394), Vector3(1.298, 2.130, leaf_z), reflection)
			_detail_box(surfaces, Vector3(0.015, 0.200, 0.031), Vector3(1.300, 1.431, door_z + leaf * 0.084), steel)
		_detail_box(surfaces, Vector3(0.060, 0.072, 1.049), Vector3(1.265, 0.599, door_z), steel)
	return _detail_mesh(surfaces)


func _traffic_label(parent: Node3D, caption: String, point: Vector3, pixel_size: float, yaw: float) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font = TRAFFIC_FONT
	label.font_size = 32
	label.pixel_size = pixel_size
	label.modulate = INK
	label.outline_size = 0
	label.visibility_range_end = 65.0
	label.visibility_range_end_margin = 6.0
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = point
	label.rotation.y = yaw
	parent.add_child(label)


func _detail_box(surfaces: Dictionary[Material, SurfaceTool], size: Vector3, point: Vector3, finish: Material, orientation := Basis.IDENTITY) -> void:
	if not surfaces.has(finish):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(finish)
		surfaces[finish] = surface
	surfaces[finish].append_from(_detail_box_mesh, 0, Transform3D(orientation.scaled_local(size), point))


func _detail_mesh(surfaces: Dictionary[Material, SurfaceTool]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in surfaces.values():
		surface.commit(mesh)
	return mesh


func _v_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	if not _box_meshes.has(size):
		var box := BoxMesh.new()
		box.size = size
		_box_meshes[size] = box
	return Parts.part(parent, pos, _box_meshes[size], mat)


func _vehicle_box_pair(parent: Node3D, finish: Material, first_size: Vector3, first_pos: Vector3, second_size: Vector3, second_pos: Vector3) -> MeshInstance3D:
	var boxes := [first_size, first_pos, second_size, second_pos]
	var mesh: ArrayMesh = _vehicle_box_pairs.get(boxes)
	if mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.append_from(_detail_box_mesh, 0, Transform3D(Basis.from_scale(first_size), first_pos))
		surface.append_from(_detail_box_mesh, 0, Transform3D(Basis.from_scale(second_size), second_pos))
		var arrays := surface.commit_to_arrays()
		var box_arrays := _detail_box_mesh.surface_get_arrays(0)
		for attribute: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
			var box_attribute: Variant = box_arrays[attribute]
			arrays[attribute] = box_attribute + box_attribute
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_vehicle_box_pairs[boxes] = mesh
	return Parts.part(parent, Vector3.ZERO, mesh, finish)
