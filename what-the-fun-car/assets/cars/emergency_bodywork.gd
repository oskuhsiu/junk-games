extends RefCounted

const PARTS = preload("res://assets/cars/rally_bodywork.gd")

const NAVY := Color("23364c")
const CREAM := Color("fbefd2")
const GLASS := Color("294f61")
const GLASS_LIGHT := Color("55848c")
const CHARCOAL := Color("303439")
const STEEL := Color("b4b7a8")
const FIRE_RED := Color("ad473d")
const ORANGE := Color("de793c")
const TEAL := Color("207d7a")
const RED_LENS := Color("e34139")
const BLUE_LENS := Color("35b9f0")

var model := Node3D.new()
var body := MeshInstance3D.new()
var brake := PARTS.material(Color("ad3835"))
var accent := PARTS.material(TEAL)
var _beacons: Array[StandardMaterial3D] = []
var _beacon_time := 0.0
var _beacons_active := false
var _vehicle: int


func _init(vehicle: int, wheel_radius: float, paint: Color) -> void:
	_vehicle = vehicle
	body.name = "body"
	model.add_child(body)
	accent.albedo_color = paint
	accent.roughness = 0.43
	brake.emission_enabled = true
	brake.emission = RED_LENS
	brake.emission_energy_multiplier = 0.15
	var left_lens := RED_LENS if vehicle != 4 else BLUE_LENS
	var right_lens := BLUE_LENS if vehicle != 3 else RED_LENS
	for tint: Color in [left_lens, right_lens]:
		_beacons.append(_glowing(tint, 0.08))
	match vehicle:
		2:
			_patrol()
			_wheels(wheel_radius, 0.81, 1.14, -1.16, 0.25)
		3:
			_fire()
			_wheels(wheel_radius, 0.86, 1.48, -1.36, 0.37)
		4:
			_ambulance()
			_wheels(wheel_radius, 0.84, 1.23, -1.22, 0.28)


func set_beacons(active: bool) -> void:
	if active == _beacons_active:
		return
	_beacons_active = active
	_beacon_time = 0.0
	update_beacons(0.0)


func update_beacons(delta: float) -> void:
	if _beacons_active:
		_beacon_time += delta
	var interval := 0.34 if _vehicle == 2 else (0.54 if _vehicle == 3 else 0.45)
	var side := int(_beacon_time / interval) % 2
	var phase := fmod(_beacon_time, interval)
	var lit := phase < interval * 0.76
	if _vehicle == 3:
		lit = phase < 0.14 or (phase > 0.22 and phase < 0.40)
	for index: int in _beacons.size():
		_beacons[index].emission_energy_multiplier = 1.45 if _beacons_active and index == side and lit else 0.08


func _patrol() -> void:
	var navy := PARTS.material(NAVY)
	_shell(navy, [
		Vector4(-1.83, 0.76, 0.38, 0.64),
		Vector4(-1.66, 0.91, 0.40, 0.74),
		Vector4(-0.68, 0.91, 0.43, 0.77),
		Vector4(0.64, 0.92, 0.43, 0.75),
		Vector4(1.58, 0.89, 0.37, 0.70),
		Vector4(1.83, 0.73, 0.32, 0.57),
	], 0.10)
	_cab(0.74, 0.59, 0.73, -1.25, 0.67, 0.20, -0.68, 1.42, navy)
	_lamp_bar(1.48, -0.26, 1.20)
	for side: float in [-1.0, 1.0]:
		PARTS.block(body, Vector3(side * 0.895, 0.617, -0.05), Vector3(0.072, 0.227, 1.32), CREAM)
		PARTS.block(body, Vector3(side * 0.855, 0.34, -0.05), Vector3(0.18, 0.18, 1.36), NAVY)
		_block(Vector3(side * 0.935, 0.517, -0.05), Vector3(0.02, 0.034, 1.33), accent)
		PARTS.block(body, Vector3(side * 0.937, 0.707, -0.31), Vector3(0.028, 0.035, 0.16), STEEL)
		PARTS.block(body, Vector3(side * 0.935, 0.638, -0.09), Vector3(0.008, 0.174, 0.017), Color("a4a598"))
		_shield(side)
		_letter("PATROL", Vector3(side * 0.937, 0.646, -0.41), side * PI * 0.5, 0.00122, NAVY)
		PARTS.block(body, Vector3(side * 0.80, 0.88, 0.38), Vector3(0.26, 0.09, 0.15), NAVY)
		_block(Vector3(side * 0.52, 0.507, 1.786), Vector3(0.39, 0.114, 0.08), _glowing(CREAM, 0.26))
		_block(Vector3(side * 0.524, 0.556, -1.827), Vector3(0.38, 0.085, 0.037), brake)
	_block(Vector3(0, 0.467, 1.821), Vector3(0.62, 0.113, 0.037), navy)
	for height: float in [0.443, 0.486]:
		PARTS.block(body, Vector3(0, height, 1.846), Vector3(0.59, 0.013, 0.021), STEEL)
	PARTS.block(body, Vector3(0, 0.326, 1.757), Vector3(1.48, 0.09, 0.20), CHARCOAL)
	PARTS.block(body, Vector3(0, 0.382, -1.79), Vector3(1.58, 0.095, 0.151), CHARCOAL)
	PARTS.block(body, Vector3(0, 0.533, -1.84), Vector3(0.32, 0.084, 0.017), CREAM)
	_letter("07", Vector3(0, 0.537, -1.852), PI, 0.0011, NAVY)
	PARTS.rail(body, Vector3(-0.48, 1.28, -0.64), Vector3(-0.55, 1.69, -0.83), 0.019, PARTS.material(CHARCOAL))


func _fire() -> void:
	var red := PARTS.material(FIRE_RED)
	var cream := PARTS.material(CREAM)
	_shell(red, [
		Vector4(-2.30, 0.98, 0.60, 0.99),
		Vector4(-2.19, 1.02, 0.52, 1.04),
		Vector4(2.09, 1.00, 0.47, 1.04),
		Vector4(2.28, 0.95, 0.51, 1.02),
	], 0.07)
	_shell(red, [
		Vector4(0.72, 0.98, 0.95, 1.21),
		Vector4(0.77, 1.01, 0.93, 1.24),
		Vector4(2.24, 0.99, 0.94, 1.24),
		Vector4(2.30, 0.89, 0.96, 1.21),
	], 0.045)
	_cab(0.93, 0.88, 1.22, 0.75, 2.27, 2.19, 0.79, 2.24, cream)
	_lamp_bar(2.31, 1.86, 1.46)
	_shell(red, [
		Vector4(-2.28, 1.01, 0.95, 1.98),
		Vector4(-2.18, 1.04, 0.92, 2.12),
		Vector4(0.66, 1.04, 0.92, 2.12),
		Vector4(0.72, 1.01, 0.95, 1.98),
	], 0.06)
	_block(Vector3(0, 2.10, -0.79), Vector3(1.93, 0.17, 2.93), cream)
	var ladder := PARTS.material(STEEL)
	for x: float in [0.31, 0.68]:
		_block(Vector3(x, 2.28, -0.91), Vector3(0.045, 0.13, 2.50), ladder)
	for rung: int in 9:
		_block(Vector3(0.495, 2.312, -2.03 + rung * 0.283), Vector3(0.33, 0.044, 0.049), ladder)
	PARTS.cylinder(body, Vector3(-0.46, 2.24, 0.11), 0.19, 0.16, CHARCOAL, 16)
	PARTS.cylinder(body, Vector3(-0.46, 2.42, 0.11), 0.09, 0.35, FIRE_RED, 12)
	PARTS.cylinder(body, Vector3(-0.46, 2.61, 0.25), 0.08, 0.38, STEEL, 12).rotation.x = PI * 0.36
	for side: float in [-1.0, 1.0]:
		PARTS.block(body, Vector3(side * 1.012, 1.13, 1.54), Vector3(0.043, 0.081, 1.18), CREAM)
		PARTS.block(body, Vector3(side * 0.95, 0.62, 0.93), Vector3(0.26, 0.081, 0.58), STEEL)
		PARTS.block(body, Vector3(side * 1.012, 1.33, 1.92), Vector3(0.25, 0.13, 0.22), CHARCOAL)
		PARTS.block(body, Vector3(side * 1.052, 1.04, -0.79), Vector3(0.033, 0.088, 2.93), CREAM)
		_block(Vector3(side * 1.066, 1.115, -0.80), Vector3(0.023, 0.049, 2.92), accent)
		for longitudinal: float in [-1.63, -0.75]:
			PARTS.block(body, Vector3(side * 1.054, 1.59, longitudinal), Vector3(0.054, 0.75, 0.79), CHARCOAL)
			PARTS.block(body, Vector3(side * 1.086, 1.59, longitudinal), Vector3(0.025, 0.65, 0.68), STEEL)
			for slat: int in 8:
				PARTS.block(body, Vector3(side * 1.101, 1.302 + slat * 0.080, longitudinal), Vector3(0.01, 0.014, 0.656), Color("777d77"))
			PARTS.block(body, Vector3(side * 1.112, 1.296, longitudinal), Vector3(0.027, 0.038, 0.18), CHARCOAL)
		PARTS.block(body, Vector3(side * 1.064, 1.59, 0.13), Vector3(0.048, 0.72, 0.73), CHARCOAL)
		for tap: int in 3:
			var valve := PARTS.cylinder(body, Vector3(side * 1.107, 1.53 + tap * 0.15, 0.19), 0.058, 0.06, STEEL, 12)
			valve.rotation.z = PI * 0.5
			PARTS.block(body, Vector3(side * 1.112, 1.52 + tap * 0.15, -0.015), Vector3(0.033, 0.033, 0.128), ORANGE)
		_letter("PUMP 02", Vector3(side * 1.101, 1.27, 0.14), side * PI * 0.5, 0.00105, CREAM)
		_block(Vector3(side * 0.67, 0.91, 2.292), Vector3(0.30, 0.14, 0.048), _glowing(CREAM, 0.26))
		_block(Vector3(side * 0.85, 1.05, -2.308), Vector3(0.17, 0.125, 0.066), brake)
		_block(Vector3(side * 0.83, 1.93, -2.305), Vector3(0.21, 0.105, 0.07), _beacons[0 if side < 0 else 1])
	_block(Vector3(0, 0.89, 2.29), Vector3(0.93, 0.43, 0.054), PARTS.material(CHARCOAL))
	for slat: int in 5:
		PARTS.block(body, Vector3(0, 0.74 + slat * 0.076, 2.327), Vector3(0.82, 0.025, 0.027), STEEL)
	PARTS.block(body, Vector3(0, 0.50, 2.26), Vector3(1.91, 0.14, 0.23), STEEL)
	PARTS.block(body, Vector3(0, 0.59, -2.29), Vector3(2.0, 0.15, 0.23), STEEL)
	PARTS.block(body, Vector3(0, 1.50, -2.29), Vector3(1.15, 0.78, 0.06), CHARCOAL)
	for winding: int in 5:
		PARTS.cylinder(body, Vector3(-0.34 + winding * 0.17, 1.50, -2.34), 0.26, 0.164, Color("5b5751") if winding % 2 == 0 else Color("73665a"), 16).rotation.z = PI * 0.5
	for edge: float in [-0.44, 0.44]:
		PARTS.cylinder(body, Vector3(edge, 1.5, -2.35), 0.29, 0.039, STEEL, 16).rotation.z = PI * 0.5


func _ambulance() -> void:
	var white := PARTS.material(Color("f2ead8"))
	var orange := PARTS.material(ORANGE)
	_shell(white, [
		Vector4(-2.06, 0.94, 0.43, 1.0),
		Vector4(-1.96, 0.98, 0.35, 1.06),
		Vector4(0.67, 0.97, 0.35, 1.06),
		Vector4(1.08, 0.90, 0.40, 1.04),
		Vector4(1.90, 0.88, 0.43, 0.96),
		Vector4(2.04, 0.78, 0.43, 0.88),
	], 0.095)
	_cab(0.83, 0.74, 1.01, 0.42, 1.38, 0.91, 0.45, 1.88, white)
	_shell(white, [
		Vector4(-2.06, 0.96, 0.74, 2.07),
		Vector4(-1.93, 1.00, 0.69, 2.32),
		Vector4(0.37, 1.00, 0.68, 2.32),
		Vector4(0.51, 0.91, 0.74, 2.13),
	], 0.11)
	_block(Vector3(0, 2.297, -0.79), Vector3(1.51, 0.096, 2.24), white)
	_lamp_bar(2.28, 0.42, 1.44)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(side * 0.995, 1.10, -0.78), Vector3(0.025, 0.24, 2.43), orange)
		_block(Vector3(side * 1.013, 0.936, -0.78), Vector3(0.023, 0.058, 2.44), accent)
		_block(Vector3(side * 0.867, 0.811, 1.21), Vector3(0.078, 0.14, 1.22), orange)
		PARTS.block(body, Vector3(side * 0.864, 1.365, 1.01), Vector3(0.27, 0.094, 0.167), CHARCOAL)
		PARTS.block(body, Vector3(side * 1.001, 1.69, -0.02), Vector3(0.028, 0.40, 0.49), CHARCOAL)
		PARTS.block(body, Vector3(side * 1.017, 1.696, -0.02), Vector3(0.014, 0.325, 0.415), GLASS)
		PARTS.block(body, Vector3(side * 1.027, 1.82, -0.02), Vector3(0.006, 0.04, 0.41), GLASS_LIGHT)
		_star(Vector3(side * 1.013, 1.67, -1.11), side * PI * 0.5, 0.27)
		_letter("MEDICAL", Vector3(side * 1.017, 1.101, -0.89), side * PI * 0.5, 0.00155, CREAM)
		_block(Vector3(side * 0.59, 0.753, 2.018), Vector3(0.334, 0.14, 0.055), _glowing(CREAM, 0.26))
		PARTS.block(body, Vector3(side * 0.432, 1.481, -2.073), Vector3(0.83, 1.29, 0.055), Color("d5cbb5"))
		_block(Vector3(side * 0.437, 1.478, -2.105), Vector3(0.762, 1.22, 0.023), white)
		_block(Vector3(side * 0.437, 1.10, -2.124), Vector3(0.76, 0.24, 0.025), orange)
		PARTS.block(body, Vector3(side * 0.438, 1.72, -2.13), Vector3(0.57, 0.38, 0.036), GLASS)
		PARTS.block(body, Vector3(side * 0.438, 1.852, -2.151), Vector3(0.54, 0.042, 0.014), GLASS_LIGHT)
		PARTS.block(body, Vector3(side * 0.146, 1.36, -2.149), Vector3(0.11, 0.047, 0.035), CHARCOAL)
		for hinge_height: float in [1.30, 1.95]:
			PARTS.block(body, Vector3(side * 0.78, hinge_height, -2.134), Vector3(0.097, 0.062, 0.043), STEEL)
		_block(Vector3(side * 0.85, 0.83, -2.103), Vector3(0.15, 0.19, 0.047), brake)
		_block(Vector3(side * 0.78, 2.089, -2.087), Vector3(0.29, 0.108, 0.08), _beacons[0 if side < 0 else 1])
	_letter("MEDICAL", Vector3(0, 1.10, -2.15), PI, 0.0016, CREAM)
	PARTS.block(body, Vector3(0, 0.723, 2.039), Vector3(0.69, 0.15, 0.049), CHARCOAL)
	PARTS.block(body, Vector3(0, 0.481, 2.044), Vector3(1.64, 0.13, 0.20), CHARCOAL)
	PARTS.block(body, Vector3(0, 0.59, -2.094), Vector3(1.88, 0.13, 0.28), CHARCOAL)


func _shell(finish: Material, profiles: Array[Vector4], chamfer: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for profile: Vector4 in profiles:
		var z := profile.x
		var width := profile.y
		var bottom := profile.z
		var top := profile.w
		rings.append(PackedVector3Array([
			Vector3(-width + chamfer, bottom, z), Vector3(-width, bottom + chamfer, z),
			Vector3(-width, top - chamfer, z), Vector3(-width + chamfer, top, z),
			Vector3(width - chamfer, top, z), Vector3(width, top - chamfer, z),
			Vector3(width, bottom + chamfer, z), Vector3(width - chamfer, bottom, z),
		]))
	var normals := [Vector3(-1, -1, 0), Vector3.LEFT, Vector3(-1, 1, 0), Vector3.UP, Vector3(1, 1, 0), Vector3.RIGHT, Vector3(1, -1, 0), Vector3.DOWN]
	for index: int in range(1, rings.size()):
		for edge: int in 8:
			var next := (edge + 1) % 8
			PARTS.add_quad(surface, rings[index - 1][edge], rings[index - 1][next], rings[index][next], rings[index][edge], normals[edge])
	for index: int in [0, rings.size() - 1]:
		var ring := rings[index]
		var outward := Vector3.FORWARD if index == 0 else Vector3.BACK
		PARTS.add_quad(surface, ring[0], ring[1], ring[6], ring[7], outward)
		PARTS.add_quad(surface, ring[1], ring[2], ring[5], ring[6], outward)
		PARTS.add_quad(surface, ring[2], ring[3], ring[4], ring[5], outward)
	PARTS.part(body, Vector3.ZERO, surface.commit(), finish)


func _cab(belt_width: float, roof_width: float, belt: float, back: float, front: float, top_front: float, top_back: float, roof: float, finish: Material) -> void:
	var glass := PARTS.material(GLASS)
	glass.roughness = 0.28
	var trim := PARTS.material(GLASS_LIGHT)
	var first := Vector3(-belt_width, belt, front)
	var second := Vector3(belt_width, belt, front)
	var top_first := Vector3(-roof_width, roof, top_front)
	var top_second := Vector3(roof_width, roof, top_front)
	PARTS.panel(body, first, second, top_second, top_first, Vector3.BACK, glass)
	PARTS.rail(body, first.lerp(second, 0.5), top_first.lerp(top_second, 0.5), 0.038, finish)
	PARTS.rail(body, top_first.lerp(first, 0.17), top_second.lerp(second, 0.17), 0.016, trim)
	PARTS.panel(body, Vector3(-belt_width, belt, back), Vector3(belt_width, belt, back), Vector3(roof_width, roof, top_back), Vector3(-roof_width, roof, top_back), Vector3.FORWARD, glass)
	for side: float in [-1.0, 1.0]:
		var lower_front := Vector3(side * belt_width, belt, front)
		var lower_back := Vector3(side * belt_width, belt, back)
		var upper_front := Vector3(side * roof_width, roof, top_front)
		var upper_back := Vector3(side * roof_width, roof, top_back)
		PARTS.panel(body, lower_front, lower_back, upper_back, upper_front, Vector3(side, 0, 0), glass)
		PARTS.rail(body, lower_front, upper_front, 0.052, finish)
		PARTS.rail(body, lower_back, upper_back, 0.068, finish)
		PARTS.rail(body, lower_front.lerp(lower_back, 0.56), upper_front.lerp(upper_back, 0.56), 0.045, finish)
		PARTS.rail(body, lower_front, lower_back, 0.05, finish)
	_block(Vector3(0, roof, (top_front + top_back) * 0.5), Vector3(roof_width * 2.08, 0.072, top_front - top_back + 0.085), finish)


func _wheels(radius: float, track: float, front: float, rear: float, width: float) -> void:
	for index: int in PARTS.WHEEL_NAMES.size():
		var side := 1.0 if index % 2 == 0 else -1.0
		var wheel := Node3D.new()
		wheel.name = PARTS.WHEEL_NAMES[index]
		wheel.position = Vector3(side * track, radius, front if index < 2 else rear)
		model.add_child(wheel)
		PARTS.cylinder(wheel, Vector3.ZERO, radius, width, CHARCOAL, 24).rotation.z = PI * 0.5
		var face := Vector3(side * (width * 0.5 + 0.005), 0, 0)
		PARTS.cylinder(wheel, face, radius * 0.78, 0.038, Color("25292e"), 24).rotation.z = PI * 0.5
		PARTS.cylinder(wheel, face + Vector3(side * 0.018, 0, 0), radius * 0.61, 0.033, STEEL, 18).rotation.z = PI * 0.5
		var hub := face + Vector3(side * 0.042, 0, 0)
		PARTS.cylinder(wheel, hub, radius * 0.23, 0.04, CHARCOAL, 14).rotation.z = PI * 0.5
		for lug: int in 6:
			var radial := Vector3(0, cos(lug * TAU / 6), sin(lug * TAU / 6))
			PARTS.cylinder(wheel, hub + radial * radius * 0.41, radius * 0.073, 0.015, CHARCOAL, 6).rotation.z = PI * 0.5


func _shield(side: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := side * 0.939
	var top_front := Vector3(x, 0.708, 0.369)
	var top_back := Vector3(x, 0.708, 0.132)
	var shoulder_front := Vector3(x, 0.609, 0.349)
	var shoulder_back := Vector3(x, 0.609, 0.153)
	var tip := Vector3(x, 0.552, 0.25)
	var normal := Vector3(side, 0, 0)
	PARTS.add_quad(surface, top_front, top_back, shoulder_back, shoulder_front, normal)
	var vertices := [shoulder_back, tip, shoulder_front] if side > 0.0 else [shoulder_front, tip, shoulder_back]
	for vertex: Vector3 in vertices:
		surface.set_normal(normal)
		surface.add_vertex(vertex)
	PARTS.part(body, Vector3.ZERO, surface.commit(), PARTS.material(NAVY))
	_letter("★", Vector3(side * 0.945, 0.645, 0.25), side * PI * 0.5, 0.00145, Color("e1b46a"))


func _star(center: Vector3, yaw: float, radius: float) -> void:
	var emblem := Node3D.new()
	emblem.position = center
	emblem.rotation.y = yaw
	body.add_child(emblem)
	var teal := PARTS.material(TEAL)
	for angle: int in 3:
		var bar := BoxMesh.new()
		bar.size = Vector3(radius * 0.57, radius * 2.0, 0.007)
		PARTS.part(emblem, Vector3.ZERO, bar, teal).rotation.z = angle * PI / 3.0
	PARTS.block(emblem, Vector3(0, 0, 0.008), Vector3(radius * 0.12, radius * 1.23, 0.009), CREAM)
	PARTS.block(emblem, Vector3(0, radius * 0.25, 0.008), Vector3(radius * 0.51, radius * 0.11, 0.009), CREAM).rotation.z = 0.53
	PARTS.block(emblem, Vector3(0, -radius * 0.19, 0.008), Vector3(radius * 0.44, radius * 0.1, 0.009), CREAM).rotation.z = 0.53


func _lamp_bar(y: float, z: float, width: float) -> void:
	PARTS.block(body, Vector3(0, y, z), Vector3(width, 0.09, 0.24), CHARCOAL)
	for index: int in 2:
		var side := -1.0 if index == 0 else 1.0
		_block(Vector3(side * width * 0.255, y + 0.078, z), Vector3(width * 0.445, 0.105, 0.197), _beacons[index])
	PARTS.block(body, Vector3(0, y + 0.075, z), Vector3(width * 0.10, 0.101, 0.196), STEEL)


func _letter(value: String, location: Vector3, yaw: float, size: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = value
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = size
	label.modulate = color
	label.position = location
	label.rotation.y = yaw
	body.add_child(label)


func _glowing(color: Color, intensity: float) -> StandardMaterial3D:
	var finish := PARTS.material(color)
	finish.roughness = 0.35
	finish.emission_enabled = true
	finish.emission = color
	finish.emission_energy_multiplier = intensity
	return finish


func _block(location: Vector3, size: Vector3, finish: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	PARTS.part(body, location, mesh, finish)
