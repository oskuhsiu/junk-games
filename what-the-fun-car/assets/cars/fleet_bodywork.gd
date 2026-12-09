extends RefCounted

const PARTS = preload("res://assets/cars/rally_bodywork.gd")
const CHARCOAL := Color("29343a")
const CREAM := Color("faeed4")
const GLASS := Color("315866")
const GLASS_LIGHT := Color("6d9297")
const STEEL := Color("b2b9b8")
const IRON := Color("606d70")
const AMBER := Color("f0b966")
const DRUM_RADIUS := 0.66
const TRACK_RADIUS := 0.37
const TRACK_AXLE_HEIGHT := 0.40
const TRACK_AXLE_Z := 1.83
const TRACK_LENGTH := 4.0 * TRACK_AXLE_Z + TAU * TRACK_RADIUS
const TRACK_LINKS := 54

var model := Node3D.new()
var body := MeshInstance3D.new()
var brake := PARTS.material(Color("ad3835"))
var accent: StandardMaterial3D
var _trim := PARTS.material(CHARCOAL)
var _cream := PARTS.material(CREAM)
var _glass := PARTS.material(GLASS)
var _reflection := PARTS.material(GLASS_LIGHT)
var _steel := PARTS.material(STEEL)
var _headlight := PARTS.material(CREAM)
var _doors: Array[Node3D] = []
var work_tip: Node3D
var _drums: Array[Node3D] = []
var _track_pivots: Array[Node3D] = []
var _track: MultiMesh
var _track_distance := 0.0
var _track_angle := 0.0
var _drum_angle := 0.0


func _init(vehicle_index: int, wheel_radius: float, paint: Color) -> void:
	body.name = "body"
	model.add_child(body)
	accent = PARTS.material(paint)
	accent.roughness = 0.42
	_glass.roughness = 0.28
	brake.emission_enabled = true
	brake.emission = Color("f44b46")
	brake.emission_energy_multiplier = 0.15
	_headlight.emission_enabled = true
	_headlight.emission = CREAM
	_headlight.emission_energy_multiplier = 0.23
	_build_vehicle(vehicle_index, wheel_radius)


func _build_vehicle(vehicle_index: int, wheel_radius: float) -> void:
	match vehicle_index:
		5:
			_box_truck()
			_road_wheels(wheel_radius, 0.90, 1.63, -1.64, 0.34)
		6:
			_road_roller(wheel_radius)
		7:
			_city_bus()
			_road_wheels(wheel_radius, 0.90, 2.00, -1.90, 0.33)
		8:
			_parade_tank()
		_:
			assert(false, "Unsupported fleet vehicle %d" % vehicle_index)


func set_work_pose(deployment: float, _swing: float = 0.0, _cycle: float = 0.0) -> void:
	for door: Node3D in _doors:
		door.rotation.y = deployment * float(door.get_meta("open_angle"))


func update_motion(distance: float) -> void:
	if not _drums.is_empty():
		_drum_angle = fposmod(_drum_angle + distance / DRUM_RADIUS, TAU)
		for drum: Node3D in _drums:
			drum.rotation.x = _drum_angle
	if _track != null:
		if not is_zero_approx(distance):
			_track_distance = fposmod(_track_distance + distance, TRACK_LENGTH)
			_track_angle = fposmod(_track_angle + distance / 0.344, TAU)
			_update_track_links()
		for pivot: Node3D in _track_pivots:
			pivot.rotation.x = _track_angle


func _box_truck() -> void:
	_shell(_trim, [Vector4(-2.52, 0.94, 0.63, 0.98), Vector4(2.48, 0.94, 0.63, 0.98)], 0.07)
	_shell(_cream, [
		Vector4(-2.55, 0.99, 0.90, 2.51), Vector4(-2.48, 1.08, 0.89, 2.55),
		Vector4(0.56, 1.08, 0.89, 2.55), Vector4(0.64, 1.00, 0.92, 2.49),
	], 0.10, true)
	_shell(accent, [
		Vector4(0.68, 0.83, 0.90, 1.35), Vector4(0.78, 0.98, 0.82, 1.38),
		Vector4(2.32, 1.00, 0.60, 1.36), Vector4(2.53, 0.89, 0.60, 1.26),
	], 0.08)
	_truck_cab()
	_box(Vector3(0, 0.59, 2.49), Vector3(1.85, 0.17, 0.20), _trim)
	_box(Vector3(0, 0.58, -2.52), Vector3(2.08, 0.14, 0.18), _trim)
	_box(Vector3(0, 0.99, 2.529), Vector3(0.92, 0.40, 0.07), _trim)
	for slat: int in 5:
		_box(Vector3(0, 0.85 + slat * 0.070, 2.568), Vector3(0.80, 0.018, 0.025), _steel)
	_box(Vector3(0, 0.945, -2.595), Vector3(0.65, 0.17, 0.025), _steel)
	_letter("FREIGHT", Vector3(0, 0.95, -2.61), PI, 0.00116, CHARCOAL)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 1.078, 1.24, -0.96), Vector3(0.035, 0.46, 3.01), accent)
		_box(Vector3(side * 1.083, 1.51, -0.96), Vector3(0.030, 0.046, 3.01), _steel)
		_box(Vector3(side * 1.081, 2.394, -0.96), Vector3(0.026, 0.055, 2.99), _steel)
		_box(Vector3(side * 1.086, 1.93, -0.97), Vector3(0.035, 0.48, 1.98), _trim)
		_letter("ALDER FREIGHT", Vector3(side * 1.109, 1.93, -0.97), side * PI * 0.5, 0.00216, CREAM)
		for z: float in [-2.42, 0.5]:
			_box(Vector3(side * 1.082, 1.73, z), Vector3(0.027, 1.26, 0.068), _steel)
			PARTS.block(body, Vector3(side * 1.101, 1.05, z), Vector3(0.028, 0.057, 0.12), AMBER)
		var door_start := body.get_child_count()
		_box(Vector3(side * 0.465, 1.76, -2.558), Vector3(0.88, 1.40, 0.040), _steel)
		_box(Vector3(side * 0.46, 1.76, -2.582), Vector3(0.81, 1.32, 0.023), _cream)
		_box(Vector3(side * 0.465, 1.25, -2.595), Vector3(0.81, 0.29, 0.027), accent)
		_box(Vector3(side * 0.46, 1.73, -2.599), Vector3(0.035, 1.0, 0.035), _trim)
		_box(Vector3(side * 0.39, 1.34, -2.602), Vector3(0.19, 0.047, 0.035), _steel)
		for height: float in [1.35, 1.82, 2.21]:
			_box(Vector3(side * 0.905, height, -2.583), Vector3(0.14, 0.049, 0.056), _steel)
		_hinge_panels(door_start, Vector3(side * 0.91, 1.75, -2.58), -side * 1.67)
		_box(Vector3(side * 0.78, 1.44, 2.21), Vector3(0.07, 0.051, 0.18), _steel)
		_box(Vector3(side * 1.03, 1.67, 2.21), Vector3(0.335, 0.041, 0.069), _trim)
		_box(Vector3(side * 1.158, 1.74, 2.22), Vector3(0.078, 0.23, 0.10), _trim)
		_box(Vector3(side * 0.90, 0.60, 0.91), Vector3(0.30, 0.076, 0.59), _steel)
		_box(Vector3(side * 0.71, 0.98, 2.509), Vector3(0.33, 0.24, 0.102), _trim)
		_box(Vector3(side * 0.71, 1.01, 2.563), Vector3(0.25, 0.121, 0.030), _headlight)
		PARTS.block(body, Vector3(side * 0.71, 0.901, 2.565), Vector3(0.25, 0.048, 0.032), AMBER)
		_box(Vector3(side * 0.83, 0.76, -2.599), Vector3(0.27, 0.12, 0.041), brake)


func _road_roller(wheel_radius: float) -> void:
	work_tip = Node3D.new()
	work_tip.name = "DrumContact"
	work_tip.position = Vector3(0, 0.02, 1.53)
	model.add_child(work_tip)
	_shell(accent, [
		Vector4(-1.99, 0.88, 0.60, 1.34), Vector4(-1.82, 1.02, 0.58, 1.51),
		Vector4(-0.63, 1.02, 0.63, 1.51), Vector4(-0.46, 0.95, 0.65, 1.37),
	], 0.11)
	_shell(accent, [
		Vector4(-0.96, 0.91, 0.62, 1.34), Vector4(-0.57, 0.96, 0.57, 1.12),
		Vector4(0.49, 0.92, 0.61, 1.07), Vector4(0.76, 0.85, 0.67, 1.00),
	], 0.05)
	_shell(accent, [
		Vector4(0.51, 0.93, 0.83, 1.04), Vector4(0.89, 1.03, 0.83, 1.03),
	], 0.06)
	_box(Vector3(0, 1.129, -0.05), Vector3(1.78, 0.083, 1.19), _trim)
	_shell(accent, [
		Vector4(-0.88, 0.94, 2.46, 2.57), Vector4(-0.82, 0.99, 2.43, 2.59),
		Vector4(0.55, 0.99, 2.43, 2.59), Vector4(0.65, 0.90, 2.46, 2.57),
	], 0.035)
	_box(Vector3(0, 0.63, -1.989), Vector3(1.83, 0.18, 0.18), _trim)
	_box(Vector3(0, 1.128, -2.006), Vector3(0.90, 0.43, 0.035), _trim)
	for slat: int in 6:
		_box(Vector3(0, 0.976 + slat * 0.060, -2.03), Vector3(0.74, 0.019, 0.023), _steel)
	_box(Vector3(0.24, 1.27, -0.31), Vector3(0.49, 0.19, 0.39), _trim)
	_box(Vector3(0.24, 1.48, -0.51), Vector3(0.49, 0.45, 0.115), _trim).rotation.x = 0.12
	_box(Vector3(0.22, 1.44, 0.38), Vector3(0.52, 0.54, 0.25), accent)
	_box(Vector3(0.22, 1.72, 0.36), Vector3(0.47, 0.09, 0.30), _trim)
	PARTS.cylinder(body, Vector3(0.22, 1.79, 0.24), 0.16, 0.037, STEEL, 14).rotation.x = 0.38
	PARTS.cylinder(body, Vector3(-0.63, 1.82, -1.11), 0.052, 0.78, CHARCOAL, 12)
	PARTS.cylinder(body, Vector3(-0.63, 2.22, -1.11), 0.086, 0.040, STEEL, 12)
	var drum_finish := PARTS.material(Color("949c9a"))
	drum_finish.roughness = 0.54
	for side: float in [-1.0, 1.0]:
		PARTS.rail(body, Vector3(side * 0.78, 1.14, 0.49), Vector3(side * 0.87, 2.44, 0.48), 0.079, _trim)
		PARTS.rail(body, Vector3(side * 0.78, 1.14, -0.63), Vector3(side * 0.87, 2.44, -0.72), 0.086, _trim)
		PARTS.rail(body, Vector3(side * 0.85, 1.70, -0.64), Vector3(side * 0.85, 1.70, -0.21), 0.038, _steel)
		_box(Vector3(side * 0.99, 0.84, -0.08), Vector3(0.32, 0.083, 0.50), _trim)
		var drum_arm := _box(Vector3(side * 1.045, 0.824, 1.19), Vector3(0.17, 0.24, 1.24), accent)
		drum_arm.rotation.x = 0.21
		_box(Vector3(side * 1.045, 0.66, 1.58), Vector3(0.18, 0.36, 0.31), accent)
		PARTS.cylinder(body, Vector3(side * 1.129, 0.66, 1.53), 0.121, 0.04, CHARCOAL, 16).rotation.z = PI * 0.5
		_box(Vector3(side * 1.026, 1.32, -1.23), Vector3(0.034, 0.21, 1.09), _trim)
		_letter("COMPACT", Vector3(side * 1.047, 1.325, -1.23), side * PI * 0.5, 0.0015, CREAM)
		_box(Vector3(side * 0.83, 1.29, -1.994), Vector3(0.20, 0.126, 0.060), brake)
		_box(Vector3(side * 0.81, 2.367, 0.563), Vector3(0.23, 0.17, 0.13), _trim)
		_box(Vector3(side * 0.81, 2.367, 0.635), Vector3(0.18, 0.12, 0.035), _headlight)
		_box(Vector3(side * 0.801, 0.998, 0.68), Vector3(0.23, 0.09, 0.049), _headlight)
		var wheel_index := 0 if side > 0 else 1
		var wheel := _pivot(wheel_index, Vector3(side * 0.496, DRUM_RADIUS, 1.53))
		_drums.append(wheel)
		_axial_cylinder(wheel, Vector3.ZERO, DRUM_RADIUS, 0.99, drum_finish, 32)
		_axial_cylinder(wheel, Vector3(side * 0.49, 0, 0), 0.607, 0.055, _steel, 32)
		_axial_cylinder(wheel, Vector3(side * 0.515, 0, 0), 0.507, 0.033, drum_finish, 32)
		for rib: int in 8:
			var angle := rib * TAU / 8
			var radial := Vector3(0, cos(angle), sin(angle))
			_axial_cylinder(wheel, Vector3(side * 0.525, 0, 0) + radial * 0.35, 0.032, 0.041, _trim, 6)
		_road_tire(_pivot(wheel_index + 2, Vector3(side * 0.871, wheel_radius, -1.29)), wheel_radius, 0.43, side)


func _city_bus() -> void:
	_shell(_trim, [
		Vector4(-3.16, 0.97, 0.37, 0.80), Vector4(-2.98, 1.03, 0.34, 0.85),
		Vector4(2.99, 1.03, 0.35, 0.85), Vector4(3.16, 0.99, 0.42, 0.81),
	], 0.08)
	_shell(accent, [
		Vector4(-3.17, 0.99, 0.72, 1.39), Vector4(-2.99, 1.08, 0.68, 1.42),
		Vector4(2.98, 1.08, 0.68, 1.44), Vector4(3.17, 1.00, 0.71, 1.40),
	], 0.06)
	_shell(_cream, [
		Vector4(-3.17, 1.0, 1.36, 2.40), Vector4(-2.94, 1.08, 1.35, 2.57),
		Vector4(2.92, 1.08, 1.39, 2.57), Vector4(3.17, 1.00, 1.40, 2.42),
	], 0.11)
	_box(Vector3(0, 1.91, 3.172), Vector3(1.79, 0.74, 0.046), _trim).rotation.x = -0.065
	_box(Vector3(0, 1.90, 3.197), Vector3(1.67, 0.63, 0.041), _glass).rotation.x = -0.065
	_box(Vector3(0, 2.15, 3.197), Vector3(1.65, 0.062, 0.024), _reflection).rotation.x = -0.065
	_box(Vector3(0, 1.91, 3.217), Vector3(0.042, 0.66, 0.025), _trim).rotation.x = -0.065
	_box(Vector3(0, 2.351, 3.153), Vector3(1.54, 0.211, 0.06), _trim)
	_letter("06  WATERFRONT", Vector3(0, 2.35, 3.189), 0.0, 0.00168, AMBER)
	_box(Vector3(0, 0.53, 3.152), Vector3(1.96, 0.19, 0.19), _trim)
	_box(Vector3(0, 0.57, -3.146), Vector3(1.94, 0.17, 0.18), _trim)
	_box(Vector3(0, 1.91, -3.176), Vector3(1.76, 0.61, 0.031), _trim)
	_box(Vector3(0, 1.911, -3.196), Vector3(1.64, 0.51, 0.028), _glass)
	_box(Vector3(0, 2.11, -3.212), Vector3(1.61, 0.055, 0.018), _reflection)
	_box(Vector3(0, 1.014, -3.18), Vector3(1.09, 0.42, 0.023), accent)
	_box(Vector3(0, 1.014, -3.195), Vector3(0.95, 0.25, 0.018), _trim)
	for slat: int in 4:
		_box(Vector3(0, 0.928 + slat * 0.059, -3.208), Vector3(0.83, 0.019, 0.012), _steel)
	_box(Vector3(0, 1.315, -3.176), Vector3(0.61, 0.16, 0.029), _trim)
	_letter("06", Vector3(0, 1.316, -3.197), PI, 0.00156, AMBER)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 1.084, 1.415, 0.0), Vector3(0.023, 0.067, 5.89), _steel)
		_box(Vector3(side * 1.084, 2.325, 0.0), Vector3(0.023, 0.052, 5.87), _steel)
		for z: float in [-2.50, -1.43, -0.36, 0.72, 1.79, 2.64]:
			if side < 0.0 and (z == 0.72 or z == 2.64):
				continue
			var width := 0.84 if z < 2.0 else 0.48
			_box(Vector3(side * 1.083, 1.92, z), Vector3(0.037, 0.70, width), _trim)
			_box(Vector3(side * 1.106, 1.922, z), Vector3(0.018, 0.60, width - 0.085), _glass)
			_box(Vector3(side * 1.12, 2.159, z), Vector3(0.010, 0.059, width - 0.115), _reflection)
		for z: float in [-2.68, 2.93]:
			PARTS.block(body, Vector3(side * 1.091, 0.79, z), Vector3(0.042, 0.054, 0.14), AMBER)
		_box(Vector3(side * 0.80, 0.82, 3.17), Vector3(0.30, 0.28, 0.061), _trim)
		_box(Vector3(side * 0.80, 0.846, 3.211), Vector3(0.215, 0.13, 0.036), _headlight)
		PARTS.block(body, Vector3(side * 0.80, 0.752, 3.207), Vector3(0.215, 0.045, 0.030), AMBER)
		_box(Vector3(side * 0.84, 0.98, -3.176), Vector3(0.18, 0.30, 0.048), _trim)
		_box(Vector3(side * 0.84, 1.027, -3.206), Vector3(0.117, 0.115, 0.028), brake)
		PARTS.block(body, Vector3(side * 0.84, 0.925, -3.202), Vector3(0.117, 0.049, 0.023), AMBER)
		_box(Vector3(side * 1.104, 1.96, 2.94), Vector3(0.18, 0.046, 0.22), _trim)
		_box(Vector3(side * 1.171, 1.85, 3.02), Vector3(0.057, 0.253, 0.137), _trim)
	for door: Vector2 in [Vector2(0.72, 0.83), Vector2(2.65, 0.66)]:
		_box(Vector3(-1.091, 1.42, door.x), Vector3(0.046, 1.67, door.y), _trim)
		for side: float in [-1.0, 1.0]:
			var door_start := body.get_child_count()
			var mid := door.x + side * door.y * 0.24
			_box(Vector3(-1.118, 1.70, mid), Vector3(0.022, 0.98, door.y * 0.42), _glass)
			_box(Vector3(-1.131, 2.121, mid), Vector3(0.009, 0.069, door.y * 0.39), _reflection)
			_box(Vector3(-1.118, 0.939, mid), Vector3(0.022, 0.47, door.y * 0.42), accent)
			_hinge_panels(door_start, Vector3(-1.12, 1.45, door.x + side * door.y * 0.48), side * 1.43)
		_box(Vector3(-1.09, 0.605, door.x), Vector3(0.17, 0.082, door.y), _steel)
	_letter("WATERFRONT TRANSIT", Vector3(1.091, 1.133, 0.10), PI * 0.5, 0.00162, CREAM)
	_letter("06", Vector3(-1.091, 1.12, -1.06), -PI * 0.5, 0.00215, CREAM)


func _parade_tank() -> void:
	_shell(_trim, [
		Vector4(-2.05, 0.77, 0.40, 0.79), Vector4(-1.82, 0.86, 0.27, 0.90),
		Vector4(1.86, 0.89, 0.28, 0.90), Vector4(2.12, 0.77, 0.42, 0.78),
	], 0.09)
	_shell(accent, [
		Vector4(-2.13, 0.96, 0.74, 1.09), Vector4(-1.84, 1.05, 0.69, 1.34),
		Vector4(-1.34, 1.06, 0.69, 1.37), Vector4(1.20, 1.06, 0.70, 1.39),
		Vector4(1.79, 1.01, 0.73, 1.17), Vector4(2.11, 0.83, 0.79, 0.99),
	], 0.09)
	_shell(accent, [
		Vector4(-0.99, 0.57, 1.27, 1.61), Vector4(-0.73, 0.72, 1.29, 1.76),
		Vector4(0.51, 0.72, 1.28, 1.76), Vector4(0.90, 0.59, 1.29, 1.55),
	], 0.13)
	PARTS.cylinder(body, Vector3(0.16, 1.795, -0.29), 0.34, 0.14, CHARCOAL, 12)
	var cupola := CylinderMesh.new()
	cupola.bottom_radius = 0.32
	cupola.top_radius = 0.26
	cupola.height = 0.25
	cupola.radial_segments = 12
	cupola.rings = 0
	PARTS.part(body, Vector3(0.16, 1.945, -0.29), cupola, accent)
	PARTS.cylinder(body, Vector3(0.16, 2.081, -0.29), 0.24, 0.045, STEEL, 12)
	_box(Vector3(0.16, 1.988, -0.044), Vector3(0.27, 0.065, 0.041), _glass)
	_box(Vector3(0, 1.50, 0.917), Vector3(0.72, 0.16, 0.036), _trim)
	_box(Vector3(0, 1.50, 0.94), Vector3(0.53, 0.079, 0.027), _glass)
	_box(Vector3(0, 1.518, 0.956), Vector3(0.51, 0.024, 0.010), _reflection)
	PARTS.cylinder(body, Vector3(0, 1.38, 1.64), 0.12, 1.46, IRON, 12).rotation.x = PI * 0.5
	PARTS.cylinder(body, Vector3(0, 1.38, 2.31), 0.16, 0.15, CHARCOAL, 12).rotation.x = PI * 0.5
	work_tip = Node3D.new()
	work_tip.position = Vector3(0, 1.38, 2.385)
	body.add_child(work_tip)
	_box(Vector3(0, 0.858, 2.116), Vector3(1.15, 0.108, 0.078), _steel)
	_box(Vector3(0, 0.94, -2.135), Vector3(0.73, 0.12, 0.047), _trim)
	_letter("MUSEUM • 08", Vector3(0, 0.943, -2.164), PI, 0.00113, CREAM)
	for rib: int in 6:
		_box(Vector3(0, 1.375, -1.35 - rib * 0.073), Vector3(0.88, 0.05, 0.032), _trim)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 1.02, 0.834, 0.0), Vector3(0.40, 0.108, 3.42), accent)
		_box(Vector3(side * 1.204, 0.874, 0.0), Vector3(0.033, 0.061, 3.35), _cream)
		_box(Vector3(side * 1.03, 0.794, 1.81), Vector3(0.38, 0.10, 0.41), accent).rotation.x = 0.27
		_box(Vector3(side * 1.03, 0.794, -1.81), Vector3(0.38, 0.10, 0.41), accent).rotation.x = -0.27
		_box(Vector3(side * 0.715, 1.487, -0.08), Vector3(0.037, 0.169, 0.84), _cream)
		_letter("08", Vector3(side * 0.737, 1.487, -0.08), side * PI * 0.5, 0.00178, CHARCOAL)
		PARTS.rail(body, Vector3(side * 0.82, 1.42, -1.61), Vector3(side * 0.82, 1.42, -0.94), 0.047, _steel)
		PARTS.rail(body, Vector3(side * 0.82, 1.34, -1.61), Vector3(side * 0.82, 1.42, -1.61), 0.044, _steel)
		PARTS.rail(body, Vector3(side * 0.82, 1.34, -0.94), Vector3(side * 0.82, 1.42, -0.94), 0.044, _steel)
		var lamp := PARTS.cylinder(body, Vector3(side * 0.66, 1.186, 1.70), 0.14, 0.103, CHARCOAL, 14)
		lamp.rotation.x = PI * 0.5
		var lens := CylinderMesh.new()
		lens.top_radius = 0.106
		lens.bottom_radius = 0.106
		lens.height = 0.031
		lens.radial_segments = 14
		lens.rings = 0
		PARTS.part(body, Vector3(side * 0.66, 1.186, 1.759), lens, _headlight).rotation.x = PI * 0.5
		_box(Vector3(side * 0.78, 0.983, -2.117), Vector3(0.22, 0.123, 0.054), brake)
		var wheel_index := 0 if side > 0.0 else 1
		_track_wheel(_pivot(wheel_index, Vector3(side * 0.985, TRACK_AXLE_HEIGHT, TRACK_AXLE_Z)), 0.344, side)
		_track_wheel(_pivot(wheel_index + 2, Vector3(side * 0.985, TRACK_AXLE_HEIGHT, -TRACK_AXLE_Z)), 0.344, side)
		for z: float in [-1.24, -0.62, 0.0, 0.62, 1.24]:
			var roller := Node3D.new()
			roller.position = Vector3(side * 0.981, 0.324, z)
			model.add_child(roller)
			_track_wheel(roller, 0.276, side)
	var link := BoxMesh.new()
	link.size = Vector3(0.49, 0.051, 0.158)
	link.material = PARTS.material(Color("4e5859"))
	_track = MultiMesh.new()
	_track.transform_format = MultiMesh.TRANSFORM_3D
	_track.mesh = link
	_track.instance_count = TRACK_LINKS * 2
	_track.custom_aabb = AABB(Vector3(-1.24, 0.0, -2.29), Vector3(2.48, 0.80, 4.58))
	var tracks := MultiMeshInstance3D.new()
	tracks.name = "TrackLinks"
	tracks.multimesh = _track
	model.add_child(tracks)
	_update_track_links()


func _track_wheel(wheel: Node3D, radius: float, side: float) -> void:
	_track_pivots.append(wheel)
	_axial_cylinder(wheel, Vector3.ZERO, radius, 0.409, _trim, 20)
	_axial_cylinder(wheel, Vector3(side * 0.212, 0, 0), radius * 0.78, 0.030, _steel, 18)
	_axial_cylinder(wheel, Vector3(side * 0.228, 0, 0), radius * 0.58, 0.031, accent, 16)
	_axial_cylinder(wheel, Vector3(side * 0.244, 0, 0), radius * 0.23, 0.018, _steel, 8)
	for spoke: int in 3:
		var angle := spoke * TAU / 3
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(0.021, radius * 0.35, 0.047)
		var offset := Vector3(side * 0.242, cos(angle) * radius * 0.38, sin(angle) * radius * 0.38)
		PARTS.part(wheel, offset, spoke_mesh, _trim).rotation.x = angle


func _update_track_links() -> void:
	var straight := TRACK_AXLE_Z * 2.0
	var arc := PI * TRACK_RADIUS
	for index: int in TRACK_LINKS:
		var distance := fposmod(_track_distance + index * TRACK_LENGTH / TRACK_LINKS, TRACK_LENGTH)
		var angle := 0.0
		var y := TRACK_AXLE_HEIGHT + TRACK_RADIUS
		var z := distance - TRACK_AXLE_Z
		if distance >= straight * 2.0 + arc:
			angle = PI + (distance - straight * 2.0 - arc) / TRACK_RADIUS
			y = TRACK_AXLE_HEIGHT + TRACK_RADIUS * cos(angle)
			z = -TRACK_AXLE_Z + TRACK_RADIUS * sin(angle)
		elif distance >= straight + arc:
			angle = PI
			y = TRACK_AXLE_HEIGHT - TRACK_RADIUS
			z = TRACK_AXLE_Z - (distance - straight - arc)
		elif distance >= straight:
			angle = (distance - straight) / TRACK_RADIUS
			y = TRACK_AXLE_HEIGHT + TRACK_RADIUS * cos(angle)
			z = TRACK_AXLE_Z + TRACK_RADIUS * sin(angle)
		var basis := Basis(Vector3.RIGHT, angle)
		_track.set_instance_transform(index, Transform3D(basis, Vector3(0.99, y, z)))
		_track.set_instance_transform(index + TRACK_LINKS, Transform3D(basis, Vector3(-0.99, y, z)))


func _road_wheels(radius: float, track: float, front: float, rear: float, width: float) -> void:
	for index: int in PARTS.WHEEL_NAMES.size():
		var side := 1.0 if index % 2 == 0 else -1.0
		var wheel := _pivot(index, Vector3(side * track, radius, front if index < 2 else rear))
		_road_tire(wheel, radius, width, side)


func _road_tire(wheel: Node3D, radius: float, width: float, side: float) -> void:
	_axial_cylinder(wheel, Vector3.ZERO, radius, width, _trim, 24)
	var face := width * 0.5
	_axial_cylinder(wheel, Vector3(side * face, 0, 0), radius * 0.87, 0.035, PARTS.material(IRON.darkened(0.38)), 24)
	_axial_cylinder(wheel, Vector3(side * (face + 0.019), 0, 0), radius * 0.63, 0.027, _steel, 20)
	_axial_cylinder(wheel, Vector3(side * (face + 0.037), 0, 0), radius * 0.25, 0.052, _trim, 12)
	for lug: int in 6:
		var angle := lug * TAU / 6
		var radial := Vector3(0, cos(angle), sin(angle))
		_axial_cylinder(wheel, Vector3(side * (face + 0.035), 0, 0) + radial * radius * 0.42, radius * 0.062, 0.021, _trim, 6)


func _pivot(index: int, location: Vector3) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = PARTS.WHEEL_NAMES[index]
	wheel.position = location
	model.add_child(wheel)
	return wheel


func _shell(finish: Material, profiles: Array[Vector4], chamfer: float, open_rear := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for profile: Vector4 in profiles:
		var z := profile.x
		var width := profile.y
		var lower := profile.z
		var upper := profile.w
		rings.append(PackedVector3Array([
			Vector3(-width + chamfer, lower, z), Vector3(-width, lower + chamfer, z),
			Vector3(-width, upper - chamfer, z), Vector3(-width + chamfer, upper, z),
			Vector3(width - chamfer, upper, z), Vector3(width, upper - chamfer, z),
			Vector3(width, lower + chamfer, z), Vector3(width - chamfer, lower, z),
		]))
	var normals: Array[Vector3] = [
		Vector3(-1, -1, 0), Vector3.LEFT, Vector3(-1, 1, 0), Vector3.UP,
		Vector3(1, 1, 0), Vector3.RIGHT, Vector3(1, -1, 0), Vector3.DOWN,
	]
	for index: int in range(1, rings.size()):
		for edge: int in normals.size():
			var next := (edge + 1) % normals.size()
			PARTS.add_quad(surface, rings[index - 1][edge], rings[index - 1][next], rings[index][next], rings[index][edge], normals[edge])
			if open_rear:
				PARTS.add_quad(surface, rings[index - 1][edge], rings[index - 1][next], rings[index][next], rings[index][edge], -normals[edge])
	for index: int in [0, rings.size() - 1]:
		if open_rear and index == 0:
			continue
		var ring := rings[index]
		var outward := Vector3.FORWARD if index == 0 else Vector3.BACK
		for edge: int in 3:
			PARTS.add_quad(surface, ring[edge], ring[edge + 1], ring[6 - edge], ring[7 - edge], outward)
			if open_rear:
				PARTS.add_quad(surface, ring[edge], ring[edge + 1], ring[6 - edge], ring[7 - edge], -outward)
	PARTS.part(body, Vector3.ZERO, surface.commit(), finish)


func _truck_cab() -> void:
	var low_left := Vector3(-0.90, 1.34, 2.49)
	var low_right := Vector3(0.90, 1.34, 2.49)
	var upper_left := Vector3(-0.80, 2.24, 2.18)
	var upper_right := Vector3(0.80, 2.24, 2.18)
	PARTS.panel(body, low_left, low_right, upper_right, upper_left, Vector3.BACK, _glass)
	PARTS.rail(body, low_left.lerp(low_right, 0.50), upper_left.lerp(upper_right, 0.50), 0.040, accent)
	PARTS.rail(body, upper_left.lerp(low_left, 0.16), upper_right.lerp(low_right, 0.16), 0.016, _reflection)
	PARTS.panel(body, Vector3(-0.90, 1.34, 0.78), Vector3(0.90, 1.34, 0.78), Vector3(0.80, 2.24, 0.72), Vector3(-0.80, 2.24, 0.72), Vector3.FORWARD, _glass)
	for side: float in [-1.0, 1.0]:
		var lower_front := Vector3(side * 0.90, 1.34, 2.49)
		var lower_back := Vector3(side * 0.90, 1.34, 0.78)
		var upper_front := Vector3(side * 0.80, 2.24, 2.18)
		var upper_back := Vector3(side * 0.80, 2.24, 0.72)
		PARTS.panel(body, lower_front, lower_back, upper_back, upper_front, Vector3(side, 0, 0), _glass)
		PARTS.rail(body, lower_front, upper_front, 0.058, accent)
		PARTS.rail(body, lower_back, upper_back, 0.068, accent)
		PARTS.rail(body, lower_front.lerp(lower_back, 0.67), upper_front.lerp(upper_back, 0.67), 0.039, accent)
		PARTS.rail(body, lower_front, lower_back, 0.065, accent)
	_box(Vector3(0, 2.24, 1.45), Vector3(1.67, 0.11, 1.538), accent)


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


func _axial_cylinder(parent: Node3D, pos: Vector3, radius: float, width: float, finish: Material, sides: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = sides
	mesh.rings = 0
	PARTS.part(parent, pos, mesh, finish).rotation.z = PI * 0.5


func _hinge_panels(first: int, hinge: Vector3, open_angle: float) -> void:
	var panels := body.get_children().slice(first)
	var door := Node3D.new()
	door.position = hinge
	door.set_meta("open_angle", open_angle)
	body.add_child(door)
	for panel: Node3D in panels:
		body.remove_child(panel)
		panel.position -= hinge
		door.add_child(panel)
	_doors.append(door)


func _box(location: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return PARTS.part(body, location, mesh, finish)
