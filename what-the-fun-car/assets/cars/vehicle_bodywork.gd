extends "res://assets/cars/fleet_bodywork.gd"

enum Kind {
	PASSENGER_VAN = 14,
	FAMILY_SUV,
	CITY_HATCH,
	FAMILY_SEDAN,
	FLATBED_TOW,
	MAIL_VAN,
	BAGGAGE_TUG,
	REFUSE_TRUCK,
	STREET_SWEEPER,
	SNOWPLOW,
	BUCKET_TRUCK,
	MOBILE_CRANE,
	CONCRETE_MIXER,
	EXCAVATOR,
	FORKLIFT,
	FARM_TRACTOR,
	BROADCAST_TRUCK,
}

const CHASSIS := {
	Kind.PASSENGER_VAN: {
		"size": Vector3(2.08, 2.13, 4.95), "radius": 0.39, "front_axle": 1.52, "rear_axle": -1.52,
		"mass": 1850, "acceleration": 9.4, "braking": 18, "parking_steer": 0.21, "road_steer": 0.115,
		"yaw": 0.94, "lean": 0.16,
	},
	Kind.FAMILY_SUV: {
		"size": Vector3(2.1, 1.96, 4.48), "radius": 0.45, "front_axle": 1.38, "rear_axle": -1.4,
		"mass": 1790, "acceleration": 11, "braking": 19, "parking_steer": 0.255, "road_steer": 0.145,
		"yaw": 1.08, "lean": 0.22,
	},
	Kind.CITY_HATCH: {
		"size": Vector3(1.72, 1.52, 3.26), "radius": 0.32, "front_axle": 1.06, "rear_axle": -1.04,
		"mass": 930, "acceleration": 11.8, "braking": 19.5, "parking_steer": 0.4, "road_steer": 0.195,
		"yaw": 1.53, "lean": 0.103,
	},
	Kind.FAMILY_SEDAN: {
		"size": Vector3(1.96, 1.49, 4.54), "radius": 0.35, "front_axle": 1.36, "rear_axle": -1.38,
		"mass": 1420, "acceleration": 10.9, "braking": 24.8, "parking_steer": 0.285, "road_steer": 0.155,
		"yaw": 1.12, "lean": 0.074,
	},
	Kind.FLATBED_TOW: {
		"size": Vector3(2.32, 2.52, 6), "radius": 0.49, "front_axle": 1.96, "rear_axle": -1.69,
		"mass": 3400, "acceleration": 7.8, "braking": 17, "parking_steer": 0.21, "road_steer": 0.12,
		"yaw": 0.9, "lean": 0.14,
	},
	Kind.MAIL_VAN: {
		"size": Vector3(1.77, 2.11, 3.46), "radius": 0.35, "front_axle": 0.98, "rear_axle": -1.04,
		"mass": 1430, "acceleration": 10.5, "braking": 19, "parking_steer": 0.34, "road_steer": 0.18,
		"yaw": 1.32, "lean": 0.14,
	},
	Kind.BAGGAGE_TUG: {
		"size": Vector3(1.67, 1.72, 2.78), "radius": 0.33, "front_axle": 0.78, "rear_axle": -0.82,
		"mass": 1550, "acceleration": 6.2, "braking": 17, "parking_steer": 0.34, "road_steer": 0.19,
		"yaw": 1.24, "lean": 0.079, "speed_limit": 10,
	},
	Kind.REFUSE_TRUCK: {
		"size": Vector3(2.48, 2.81, 5.92), "radius": 0.51, "front_axle": 1.87, "rear_axle": -1.7,
		"mass": 5100, "acceleration": 6.4, "braking": 16, "parking_steer": 0.2, "road_steer": 0.11,
		"yaw": 0.82, "lean": 0.15,
	},
	Kind.STREET_SWEEPER: {
		"size": Vector3(2.15, 1.98, 3.36), "radius": 0.33, "front_axle": 1.03, "rear_axle": -1.05,
		"mass": 1710, "acceleration": 5.9, "braking": 17, "parking_steer": 0.32, "road_steer": 0.18,
		"yaw": 1.22, "lean": 0.1, "speed_limit": 9,
	},
	Kind.SNOWPLOW: {
		"size": Vector3(2.78, 2.38, 5.13), "radius": 0.46, "front_axle": 1.05, "rear_axle": -1.46,
		"mass": 3430, "acceleration": 7.1, "braking": 17.3, "parking_steer": 0.22, "road_steer": 0.13,
		"yaw": 0.91, "lean": 0.13,
	},
	Kind.BUCKET_TRUCK: {
		"size": Vector3(2.26, 2.62, 5.4), "radius": 0.46, "front_axle": 1.66, "rear_axle": -1.62,
		"mass": 3580, "acceleration": 7.4, "braking": 17, "parking_steer": 0.22, "road_steer": 0.12,
		"yaw": 0.88, "lean": 0.14,
	},
	Kind.MOBILE_CRANE: {
		"size": Vector3(2.51, 2.66, 6.25), "radius": 0.52, "front_axle": 1.9, "rear_axle": -1.88,
		"mass": 5920, "acceleration": 5.8, "braking": 15.6, "parking_steer": 0.19, "road_steer": 0.1,
		"yaw": 0.79, "lean": 0.14, "speed_limit": 14,
	},
	Kind.CONCRETE_MIXER: {
		"size": Vector3(2.44, 2.94, 5.72), "radius": 0.49, "front_axle": 1.76, "rear_axle": -1.65,
		"mass": 4800, "acceleration": 6.7, "braking": 16, "parking_steer": 0.205, "road_steer": 0.11,
		"yaw": 0.81, "lean": 0.19,
	},
	Kind.EXCAVATOR: {
		"size": Vector3(2.26, 2.79, 3.46), "center_z": -0.25, "radius": 0.39, "front_axle": 0.95, "rear_axle": -0.95,
		"mass": 4230, "acceleration": 4.1, "braking": 15.5, "parking_steer": 0.43, "road_steer": 0.2,
		"yaw": 1.31, "lean": 0.038, "speed_limit": 6,
	},
	Kind.FORKLIFT: {
		"size": Vector3(1.57, 2.02, 3.35), "radius": 0.33, "front_axle": 0.43, "rear_axle": -1.01,
		"mass": 2010, "acceleration": 5.7, "braking": 17.8, "parking_steer": 0.45, "road_steer": 0.23,
		"yaw": 1.51, "lean": 0.091, "speed_limit": 7.8,
	},
	Kind.FARM_TRACTOR: {
		"size": Vector3(2.08, 2.28, 4.03), "radius": 0.36, "front_axle": 1.31, "rear_axle": -0.52,
		"mass": 2220, "acceleration": 6.5, "braking": 17, "parking_steer": 0.235, "road_steer": 0.12,
		"yaw": 0.89, "lean": 0.128, "speed_limit": 13.5,
	},
	Kind.BROADCAST_TRUCK: {
		"size": Vector3(2.3, 3.38, 5.46), "radius": 0.45, "front_axle": 1.69, "rear_axle": -1.69,
		"mass": 3670, "acceleration": 7, "braking": 16.8, "parking_steer": 0.195, "road_steer": 0.1,
		"yaw": 0.8, "lean": 0.15,
	},
}

var kind: Kind
var joint: Node3D
var linkage: Node3D
var tool: Node3D
var supports: Array[Node3D] = []
var extra_wheels: Array[Node3D] = []
var _amber := PARTS.material(AMBER)
var _wheel_trip := 0.0


func _build_vehicle(index: int, radius: float) -> void:
	kind = index as Kind
	var spec: Dictionary = CHASSIS[kind]
	var size: Vector3 = spec.size
	var width := size.x
	if kind == Kind.STREET_SWEEPER:
		width = 1.53
	elif kind == Kind.SNOWPLOW:
		width = 2.10
	elif kind == Kind.FARM_TRACTOR:
		width = 1.75
	var track := width * 0.39
	for wheel_index in 4:
		var side := 1.0 if wheel_index % 2 == 0 else -1.0
		var front := wheel_index < 2
		var wheel_radius := 0.63 if kind == Kind.FARM_TRACTOR and not front else radius
		var z: float = spec.front_axle if front else spec.rear_axle
		var wheel := _pivot(wheel_index, Vector3(track * side, wheel_radius, z))
		_road_tire(wheel, wheel_radius, width * 0.14, side)
	if kind <= Kind.FAMILY_SEDAN:
		_passenger(size, radius)
		return
	var front_end := size.z * 0.48
	var rear_end := -front_end
	if kind == Kind.FORKLIFT:
		front_end = 0.76
	elif kind == Kind.SNOWPLOW:
		front_end = 1.52
	elif kind == Kind.FARM_TRACTOR:
		rear_end = -0.96
	elif kind == Kind.EXCAVATOR:
		front_end = 1.34
		rear_end = -1.40
	_shell(_trim, [Vector4(rear_end, width * 0.38, 0.39, 0.78), Vector4(front_end, width * 0.38, 0.39, 0.78)], 0.07)
	if kind == Kind.EXCAVATOR:
		_excavator()
	elif kind == Kind.FORKLIFT:
		_forklift()
	elif kind == Kind.FARM_TRACTOR:
		_tractor()
	elif kind == Kind.BAGGAGE_TUG:
		_tug()
	elif kind == Kind.MAIL_VAN or kind == Kind.BROADCAST_TRUCK:
		_van(size)
	else:
		var top := minf(size.y - 0.13, 2.32)
		var cab_length := 1.22 if kind == Kind.STREET_SWEEPER else 1.50
		_cab(body, Vector3(0, 0.68, front_end - cab_length * 0.51), Vector3(width * 0.91, top - 0.68, cab_length))
		match kind:
			Kind.FLATBED_TOW:
				_flatbed()
			Kind.REFUSE_TRUCK:
				_refuse()
			Kind.STREET_SWEEPER:
				_sweeper()
			Kind.SNOWPLOW:
				_plow()
			Kind.BUCKET_TRUCK:
				_bucket()
			Kind.MOBILE_CRANE:
				_crane()
			Kind.CONCRETE_MIXER:
				_mixer()
	if kind in [Kind.REFUSE_TRUCK, Kind.MOBILE_CRANE, Kind.CONCRETE_MIXER]:
		for side: float in [-1.0, 1.0]:
			var wheel := _joint(model, "TandemAxle", Vector3(side * track, radius, float(spec.rear_axle) + radius * 2.10))
			_road_tire(wheel, radius, width * 0.14, side)
			extra_wheels.append(wheel)
	_lights(width, front_end, rear_end)


func _passenger(size: Vector3, radius: float) -> void:
	var width := size.x * 0.48
	var half := size.z * 0.49
	var sill := 0.59 if kind == Kind.FAMILY_SUV else radius * 0.91
	var belt := size.y * (0.53 if kind == Kind.PASSENGER_VAN else 0.60)
	var rear_glass := -half * (0.97 if kind != Kind.FAMILY_SEDAN else 0.71)
	var roof_rear := rear_glass + (0.54 if kind == Kind.FAMILY_SEDAN else 0.17)
	var front_glass := half * (0.74 if kind == Kind.PASSENGER_VAN else 0.49)
	var roof_front := front_glass - (0.37 if kind == Kind.PASSENGER_VAN else 0.54)
	var top := size.y - 0.04
	var axles: Array[float] = [CHASSIS[kind].rear_axle, CHASSIS[kind].front_axle]
	var sections: Array[Vector4] = [Vector4(-half, width * 0.88, sill + 0.055, belt * 0.94)]
	var arch := radius + 0.062
	var arch_edge := sqrt(arch * arch - pow(maxf(sill - radius, 0), 2))
	for axle in axles:
		for point in 11:
			var offset := lerpf(-arch_edge, arch_edge, point / 10.0)
			var lower := maxf(sill, radius + sqrt(maxf(0, arch * arch - offset * offset)))
			sections.append(Vector4(axle + offset, width, lower, belt))
	sections.append(Vector4(half * 0.90, width * 0.97, sill, belt * 0.94))
	sections.append(Vector4(half, width * 0.89, sill + 0.055, belt * 0.86))
	_shell(accent, sections, 0.035)
	_box(Vector3(0, (belt - 0.16 + sill) * 0.5, 0), Vector3(width * 1.40, belt - 0.16 - sill, half * 1.82), _trim)

	_shell(_glass, [Vector4(rear_glass, width * 0.94, belt - 0.05, belt + 0.05),
		Vector4(roof_rear, width * 0.85, belt - 0.04, top),
		Vector4(roof_front, width * 0.85, belt - 0.04, top),
		Vector4(front_glass, width * 0.94, belt - 0.05, belt + 0.05)], 0.035)
	_box(Vector3(0, top, (roof_rear + roof_front) * 0.5), Vector3(width * 1.72, 0.069, roof_front - roof_rear + 0.05), accent)
	for side: float in [-1.0, 1.0]:
		var low_front := Vector3(side * width * 0.94, belt, front_glass)
		var high_front := Vector3(side * width * 0.85, top, roof_front)
		PARTS.rail(body, low_front, high_front, 0.067, accent)
		PARTS.rail(body, Vector3(side * width * 0.94, belt, rear_glass), Vector3(side * width * 0.85, top, roof_rear), 0.090, accent)
		var pillars: Array = [0.39] if kind == Kind.CITY_HATCH else [0.29, 0.61]
		for fraction: float in pillars:
			var z := lerpf(roof_rear, roof_front, fraction)
			PARTS.rail(body, Vector3(side * width * 0.93, belt, z), Vector3(side * width * 0.86, top, z), 0.068, _trim)
			_box(Vector3(side * width, belt - 0.088, z + 0.13), Vector3(0.044, 0.041, 0.16), _steel)
		var central_sill := axles[1] - axles[0] - arch * 2.0
		_box(Vector3(side * width, sill + 0.051, (axles[1] + axles[0]) * 0.5), Vector3(0.052, 0.070, central_sill), _trim)
		for axle in axles:
			var previous := Vector3(side * width, sill + 0.035, axle - arch_edge)
			for point in range(1, 11):
				var offset := lerpf(-arch_edge, arch_edge, point / 10.0)
				var height := maxf(sill, radius + sqrt(maxf(0.0, arch * arch - offset * offset)))
				var next := Vector3(side * width, height + 0.035, axle + offset)
				PARTS.rail(body, previous, next, 0.047, _trim)
				previous = next
		var door_gap := lerpf(roof_rear, roof_front, 0.29 if kind != Kind.CITY_HATCH else 0.39)
		PARTS.rail(body, Vector3(side * width, sill + 0.11, door_gap), Vector3(side * width, belt - 0.07, door_gap + 0.02), 0.017, _trim)
		var sail := 0.27 if kind == Kind.PASSENGER_VAN else 0.11
		PARTS.rail(body, Vector3(side * width * 0.90, belt + 0.06, rear_glass + sail), Vector3(side * width * 0.855, top, roof_rear + sail), 0.081, accent)
		_box(Vector3(side * (width + 0.043), belt + 0.102, front_glass - 0.14), Vector3(0.14, 0.11, 0.22), accent)
		if kind == Kind.PASSENGER_VAN:
			_box(Vector3(side * width, belt - 0.15, -half * 0.48), Vector3(0.045, 0.035, half * 0.76), _steel)
		if kind == Kind.FAMILY_SUV:
			PARTS.rail(body, Vector3(side * width * 0.66, top + 0.057, roof_front), Vector3(side * width * 0.66, top + 0.057, roof_rear), 0.066, _trim)
	_lights(size.x, half, -half, belt * 0.73)
	_box(Vector3(0, belt * 0.69, half + 0.008), Vector3(width * 0.88, belt * 0.20, 0.045), _trim)
	for row in 3:
		_box(Vector3(0, belt * 0.62 + row * 0.044, half + 0.035), Vector3(width * 0.79, 0.017, 0.016), _steel)
	var wiper_base := Vector3(-width * 0.61, belt + 0.080, front_glass - 0.011)
	PARTS.rail(body, wiper_base, wiper_base + Vector3(width * 0.75, 0.056, -0.04), 0.027, _trim)
	_box(Vector3(0, belt * 0.55, -half - 0.014), Vector3(0.47, 0.14, 0.032), _cream)


func _cab(parent: Node3D, base: Vector3, size: Vector3) -> void:
	var cab := _joint(parent, "Cab", base)
	_piece(cab, Vector3.UP * size.y * 0.21, Vector3(size.x, size.y * 0.42, size.z), accent)
	var belt := size.y * 0.42
	var roof := size.y * 0.95
	var base_x := size.x * 0.47
	var roof_x := size.x * 0.44
	var front := size.z * 0.49
	var rear := -size.z * 0.46
	var roof_front := front - size.z * 0.14
	var roof_rear := rear + size.z * 0.037
	var bottom_right := Vector3(base_x, belt, front)
	var upper_right := Vector3(roof_x, roof, roof_front)
	PARTS.panel(cab, bottom_right * Vector3(-1, 1, 1), bottom_right, upper_right, upper_right * Vector3(-1, 1, 1), Vector3.BACK, _glass)
	PARTS.panel(cab, Vector3(-base_x, belt, rear), Vector3(base_x, belt, rear), Vector3(roof_x, roof, roof_rear), Vector3(-roof_x, roof, roof_rear), Vector3.FORWARD, _glass)
	_piece(cab, Vector3(0, roof, (roof_rear + roof_front) * 0.5), Vector3(size.x * 0.92, size.y * 0.07, roof_front - roof_rear + 0.11), accent)
	for side: float in [-1.0, 1.0]:
		var a := Vector3(side * base_x, belt, front)
		var b := Vector3(side * base_x, belt, rear)
		var c := Vector3(side * roof_x, roof, roof_rear)
		var d := Vector3(side * roof_x, roof, roof_front)
		PARTS.panel(cab, a, b, c, d, Vector3.RIGHT * side, _glass)
		PARTS.rail(cab, a, d, 0.066, accent)
		PARTS.rail(cab, b, c, 0.066, accent)
		PARTS.rail(cab, a.lerp(b, 0.70), d.lerp(c, 0.70), 0.042, _trim)
		PARTS.rail(cab, a * Vector3(0.63, 1, 1) + Vector3.UP * 0.025, a * Vector3(0.11, 1, 1) + Vector3(0, 0.080, -0.007), 0.027, _trim)
		_piece(cab, Vector3(side * size.x * 0.50, belt * 0.80, rear * 0.36), Vector3(0.045, 0.046, 0.16), _steel)
		_piece(cab, Vector3(side * size.x * 0.49, -0.025, 0), Vector3(0.105, 0.084, size.z * 0.66), _steel)
		PARTS.rail(cab, a + Vector3.UP * 0.09, a + Vector3(side * 0.11, 0.15, 0), 0.037, _steel)
		_piece(cab, a + Vector3(side * 0.13, 0.23, 0), Vector3(0.087, 0.19, 0.12), _trim)
	_piece(cab, Vector3(0, belt * 0.45, size.z * 0.50), Vector3(size.x * 0.44, 0.19, 0.046), _trim)
	for slat in 3:
		_piece(cab, Vector3(0, belt * 0.45 - 0.055 + 0.052 * slat, size.z * 0.50 + 0.03), Vector3(size.x * 0.39, 0.015, 0.012), _steel)


func _lights(width: float, front: float, rear: float, height: float = 0.76) -> void:
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * width * 0.34, height, front), Vector3(width * 0.19, 0.16, 0.083), _trim)
		_box(Vector3(side * width * 0.34, height + 0.008, front + 0.039), Vector3(width * 0.16, 0.108, 0.035), _headlight)
		_box(Vector3(side * width * 0.42, height + 0.012, front + 0.039), Vector3(0.048, 0.095, 0.035), _amber)
		_box(Vector3(side * width * 0.34, height, rear), Vector3(width * 0.15, 0.13, 0.075), brake)
	_box(Vector3(0, height - 0.18, front), Vector3(width * 0.79, 0.10, 0.09), _trim)
	_box(Vector3(0, height - 0.18, rear), Vector3(width * 0.78, 0.11, 0.09), _trim)


func _joint(parent: Node3D, title: String, where: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = title
	pivot.position = where
	parent.add_child(pivot, true)
	return pivot


func _piece(parent: Node3D, location: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return PARTS.part(parent, location, mesh, finish)


func _spool(parent: Node3D, location: Vector3, bottom: float, top: float, height: float, finish: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 0
	return PARTS.part(parent, location, mesh, finish)


func _flatbed() -> void:
	joint = _joint(body, "TiltBed", Vector3(0, 0.92, -1.55))
	_piece(joint, Vector3(0, 0, 0.61), Vector3(2.12, 0.15, 3.93), _steel)
	for side: float in [-1.0, 1.0]:
		_piece(joint, Vector3(side * 1.01, 0.12, 0.60), Vector3(0.08, 0.18, 3.91), _amber)
	_piece(joint, Vector3(0, 0.37, 2.47), Vector3(1.98, 0.65, 0.10), accent)
	_axial_cylinder(joint, Vector3(0, 0.25, 2.24), 0.20, 0.80, _trim, 16)
	work_tip = _joint(joint, "WinchLead", Vector3(0, 0.12, -1.35))


func _van(size: Vector3) -> void:
	var half := size.z * 0.48
	var high := 2.04 if kind == Kind.MAIL_VAN else 2.29
	_cab(body, Vector3(0, 0.56, half - 0.64), Vector3(size.x * 0.91, high - 0.56, 1.28))
	_shell(accent, [Vector4(-half, size.x * 0.44, 0.58, high - 0.08), Vector4(-half + 0.12, size.x * 0.47, 0.53, high),
		Vector4(half - 1.25, size.x * 0.47, 0.54, high)], 0.085)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * size.x * 0.469, 1.19, -0.61), Vector3(0.032, 0.18, size.z - 1.52), _cream)
	if kind == Kind.MAIL_VAN:
		joint = _joint(body, "LetterHatch", Vector3(-size.x * 0.479, 1.57, -0.38))
		_piece(joint, Vector3(0, -0.14, 0), Vector3(0.041, 0.28, 0.85), _steel)
		_piece(joint, Vector3(-0.026, -0.14, 0), Vector3(0.032, 0.07, 0.68), _trim)
		work_tip = _joint(joint, "LetterSlot", Vector3(0, -0.14, 0))
	else:
		joint = _joint(body, "SatelliteMast", Vector3(0, 2.33, -0.68))
		_spool(joint, Vector3.UP * 0.16, 0.14, 0.12, 0.32, _steel)
		tool = _joint(joint, "SatelliteDish", Vector3.UP * 0.34)
		_spool(tool, Vector3.UP * 0.09, 0.18, 0.66, 0.22, _cream)
		for side: float in [-1.0, 1.0]:
			PARTS.rail(tool, Vector3(side * 0.51, 0.18, 0), Vector3(0, 0.68, 0), 0.036, _steel)
		_spool(tool, Vector3.UP * 0.68, 0.069, 0.08, 0.12, _amber)
		work_tip = _joint(tool, "Receiver", Vector3.UP * 0.69)
		tool.rotation.z = -0.40


func _tug() -> void:
	_shell(accent, [Vector4(-1.32, 0.66, 0.46, 1.05), Vector4(-0.45, 0.76, 0.43, 1.05), Vector4(0.21, 0.75, 0.44, 0.67),
		Vector4(0.42, 0.74, 0.44, 0.93), Vector4(1.29, 0.68, 0.43, 0.84)], 0.06)
	_box(Vector3(0, 0.80, -0.28), Vector3(0.68, 0.12, 0.52), _trim)
	_box(Vector3(0, 1.01, -0.50), Vector3(0.68, 0.47, 0.10), _trim)
	for side: float in [-1.0, 1.0]:
		PARTS.rail(body, Vector3(side * 0.67, 0.87, 0.34), Vector3(side * 0.65, 1.61, 0.22), 0.055, _steel)
	_box(Vector3(0, 1.39, 0.27), Vector3(1.22, 0.37, 0.046), _glass).rotation.x = -0.15
	joint = _joint(body, "HitchPin", Vector3(0, 0.63, -1.35))
	_spool(joint, Vector3.ZERO, 0.067, 0.067, 0.21, _amber)
	work_tip = joint


func _refuse() -> void:
	_shell(accent, [Vector4(-2.77, 1.0, 0.86, 1.82), Vector4(-2.22, 1.12, 0.83, 2.60), Vector4(-1.85, 1.13, 0.83, 2.75), Vector4(1.05, 1.12, 0.83, 2.60)], 0.13)
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.7, -0.75, 0.2, 0.95]:
			PARTS.rail(body, Vector3(side * 1.128, 1.06, z - 0.2), Vector3(side * 1.128, 2.53, z + 0.05), 0.08, _cream)
	_box(Vector3(0, 1.30, -2.78), Vector3(1.80, 0.70, 0.10), _trim)
	joint = _joint(body, "BinLift", Vector3(0, 1.25, -2.77))
	_piece(joint, Vector3(0, -0.28, -0.10), Vector3(1.55, 0.47, 0.17), _steel)
	work_tip = _joint(joint, "BinCatch", Vector3(0, -0.51, -0.13))


func _sweeper() -> void:
	_shell(accent, [Vector4(-1.60, 0.64, 0.52, 1.49), Vector4(-1.35, 0.72, 0.55, 1.65), Vector4(0.25, 0.71, 0.55, 1.61)], 0.08)
	for z: float in [-1.19, -0.91, -0.63, -0.35]:
		_box(Vector3(-0.727, 1.28, z), Vector3(0.035, 0.30, 0.06), _steel)
	joint = _joint(body, "BrushArm", Vector3(-0.87, 0.39, 0.69))
	PARTS.rail(joint, Vector3(0.37, 0.23, -0.23), Vector3.ZERO, 0.071, _steel)
	tool = _joint(joint, "Bristles", Vector3.ZERO)
	_spool(tool, Vector3.ZERO, 0.36, 0.28, 0.10, _amber)
	for n in 14:
		var angle := n * TAU / 14.0
		var bristle := _piece(tool, Vector3(sin(angle) * 0.30, -0.074, cos(angle) * 0.30), Vector3(0.075, 0.13, 0.11), _trim)
		bristle.rotation = Vector3(0.38, angle, 0.0)
	work_tip = _joint(tool, "BrushContact", Vector3.DOWN * 0.13)


func _plow() -> void:
	_box(Vector3(0, 1.0, -1.36), Vector3(1.79, 0.55, 1.85), accent)
	_box(Vector3(0, 1.29, -1.36), Vector3(1.66, 0.074, 1.70), _cream)
	joint = _joint(body, "PlowLift", Vector3(0, 0.58, 1.42))
	for side: float in [-1.0, 1.0]:
		PARTS.rail(joint, Vector3(side * 0.48, 0.08, 0), Vector3(side * 0.73, -0.09, 0.77), 0.14, _steel)
	tool = _joint(joint, "Moldboard", Vector3(0, -0.03, 0.83))
	for n in 4:
		var level := float(n) / 3.0
		_piece(tool, Vector3(0, -0.25 + level * 0.54, 0.13 * pow(level - 0.5, 2) * 4), Vector3(2.69, 0.19, 0.12), _amber if n > 0 else _steel).rotation.x = (level - 0.5) * 0.60
	tool.rotation.y = -0.12
	work_tip = _joint(tool, "BladeEdge", Vector3(0, -0.31, 0.13))


func _bucket() -> void:
	_box(Vector3(0, 0.97, -0.68), Vector3(1.99, 0.51, 3.30), accent)
	joint = _joint(body, "LowerBoom", Vector3(0, 1.29, -1.49))
	_piece(joint, Vector3(0, 0, 1.12), Vector3(0.30, 0.30, 2.33), _amber)
	linkage = _joint(joint, "UpperBoom", Vector3(0, 0, 2.25))
	_piece(linkage, Vector3(0, 0.26, -1.1), Vector3(0.24, 0.22, 2.27), _cream)
	tool = _joint(linkage, "WorkBasket", Vector3(0, 0.27, -2.20))
	_piece(tool, Vector3(0, 0.28, 0), Vector3(1.05, 0.58, 0.76), _cream)
	for side: float in [-1.0, 1.0]:
		PARTS.rail(tool, Vector3(side * 0.47, 0.55, -0.31), Vector3(side * 0.47, 0.86, -0.31), 0.044, _steel)
	PARTS.rail(tool, Vector3(-0.47, 0.86, -0.31), Vector3(0.47, 0.86, -0.31), 0.044, _steel)
	work_tip = _joint(tool, "BucketFloor", Vector3.ZERO)
	set_work_pose(0)


func _crane() -> void:
	_box(Vector3(0, 1.00, -0.54), Vector3(2.20, 0.53, 4.01), accent)
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.0, 0.72]:
			var support := _joint(body, "Outrigger", Vector3(side * 0.98, 0.83, z))
			_piece(support, Vector3.ZERO, Vector3(0.32, 0.34, 0.32), _steel)
			_spool(support, Vector3.DOWN * 0.21, 0.20, 0.20, 0.11, _trim)
			supports.append(support)
	joint = _joint(body, "SlewRing", Vector3(0, 1.45, -0.30))
	_spool(joint, Vector3.ZERO, 0.61, 0.58, 0.29, _trim)
	_piece(joint, Vector3(0, 0.26, -0.67), Vector3(1.61, 0.55, 0.93), accent)
	for stripe: int in 4:
		_piece(joint, Vector3(-0.57 + stripe * 0.36, 0.26, -1.14), Vector3(0.135, 0.42, 0.035), _trim).rotation.z = -0.34
	linkage = _joint(joint, "Jib", Vector3(0, 0.70, 0))
	_piece(linkage, Vector3(0, 0, 1.15), Vector3(0.40, 0.36, 2.36), _amber)
	tool = _joint(linkage, "Extension", Vector3(0, 0, 1.42))
	_piece(tool, Vector3(0, 0, 0.56), Vector3(0.25, 0.23, 1.16), _steel)
	work_tip = _joint(tool, "Hook", Vector3(0, 0, 1.10))
	_piece(work_tip, Vector3(0, -0.38, 0), Vector3(0.032, 0.79, 0.032), _trim)
	_piece(work_tip, Vector3(0, -0.83, 0), Vector3(0.17, 0.11, 0.10), _amber)
	var hook_end := _joint(work_tip, "HookPoint", Vector3(0, -0.87, 0))
	work_tip = hook_end
	set_work_pose(0)


func _mixer() -> void:
	joint = _joint(body, "DrumAxle", Vector3(0, 1.69, -0.63))
	joint.rotation.x = PI * 0.5 + 0.17
	tool = _joint(joint, "MixingDrum", Vector3.ZERO)
	_spool(tool, Vector3.UP * 0.78, 0.98, 0.52, 1.07, accent)
	_spool(tool, Vector3.UP * 0.12, 0.98, 0.98, 0.26, _cream)
	_spool(tool, Vector3.DOWN * 0.62, 0.52, 0.98, 1.23, accent)
	for n in 3:
		var angle := n * TAU / 3.0
		_piece(tool, Vector3(sin(angle) * 0.979, 0.12, cos(angle) * 0.979), Vector3(0.19, 0.27, 0.023), _amber).rotation.y = angle
	linkage = _joint(body, "Chute", Vector3(0, 1.35, -1.78))
	_piece(linkage, Vector3(0, -0.15, -0.43), Vector3(0.53, 0.09, 1.02), _steel).rotation.x = -0.33
	for side: float in [-1.0, 1.0]:
		_piece(linkage, Vector3(side * 0.23, -0.075, -0.43), Vector3(0.054, 0.18, 1.02), _steel).rotation.x = -0.33
	work_tip = _joint(linkage, "ChuteLip", Vector3(0, -0.32, -0.92))


func _excavator() -> void:
	for side: float in [-1.0, 1.0]:
		var belt := _box(Vector3(side * 0.84, 0.43, 0), Vector3(0.42, 0.58, 2.20), _trim)
		for end: float in [-1.0, 1.0]:
			_axial_cylinder(belt, Vector3(0, 0, end * 1.10), 0.29, 0.42, _trim, 20)
			_axial_cylinder(belt, Vector3(side * 0.228, 0, end * 1.10), 0.21, 0.035, _steel, 16)
			_axial_cylinder(belt, Vector3(side * 0.251, 0, end * 1.10), 0.13, 0.028, _trim, 12)
		for n in 12:
			var z := -1.12 + n * 0.204
			for end: float in [-1.0, 1.0]:
				_piece(belt, Vector3(0, end * 0.29, z), Vector3(0.49, 0.055, 0.12), _trim)
		for z: float in [-0.54, 0.0, 0.54]:
			var roller := _joint(belt, "TrackRoller", Vector3(side * 0.237, -0.01, z))
			_axial_cylinder(roller, Vector3.ZERO, 0.23, 0.055, _steel, 16)
			_axial_cylinder(roller, Vector3(side * 0.039, 0, 0), 0.077, 0.039, _trim, 8)
			_piece(roller, Vector3(side * 0.038, 0.105, 0), Vector3(0.014, 0.10, 0.045), _trim)
			extra_wheels.append(roller)
	joint = _joint(body, "UpperCarriage", Vector3(0, 0.91, 0))
	_piece(joint, Vector3(0, 0.26, -0.09), Vector3(1.85, 0.54, 2.14), accent)
	_cab(joint, Vector3(0.48, 0.54, 0.02), Vector3(0.83, 1.12, 1.11))
	_piece(joint, Vector3(-0.30, 0.58, -0.61), Vector3(1.0, 0.26, 0.77), accent)
	linkage = _joint(joint, "Boom", Vector3(-0.46, 0.50, 0.15))
	PARTS.rail(linkage, Vector3.ZERO, Vector3(0, 1.16, 0.90), 0.24, _amber)
	PARTS.rail(linkage, Vector3(0, 1.16, 0.90), Vector3(0, 1.28, 1.24), 0.21, _amber)
	tool = _joint(linkage, "Dipper", Vector3(0, 1.28, 1.24))
	PARTS.rail(tool, Vector3.ZERO, Vector3(0, -1.25, 0.26), 0.21, _amber)
	_piece(tool, Vector3(0, -1.33, 0.28), Vector3(0.60, 0.28, 0.56), _steel)
	for side: float in [-1.0, 1.0]:
		_piece(tool, Vector3(side * 0.28, -1.21, 0.28), Vector3(0.068, 0.28, 0.56), _steel)
	work_tip = _joint(tool, "BucketTeeth", Vector3(0, -1.47, 0.56))


func _forklift() -> void:
	_shell(accent, [Vector4(-1.58, 0.62, 0.43, 0.98), Vector4(-1.26, 0.70, 0.45, 1.13), Vector4(-0.56, 0.70, 0.46, 0.92), Vector4(0.71, 0.68, 0.43, 0.70)], 0.08)
	_box(Vector3(0, 0.84, -0.36), Vector3(0.59, 0.12, 0.53), _trim)
	_box(Vector3(0, 1.06, -0.57), Vector3(0.59, 0.47, 0.093), _trim)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.74, 0.27]:
			PARTS.rail(body, Vector3(side * 0.63, 0.64, z), Vector3(side * 0.61, 1.91, z), 0.07, _trim)
		_box(Vector3(side * 0.40, 1.02, 0.76), Vector3(0.10, 1.96, 0.14), _steel)
	_box(Vector3(0, 1.96, -0.24), Vector3(1.36, 0.091, 1.23), accent)
	joint = _joint(body, "ForkCarriage", Vector3(0, 0.15, 0.83))
	_piece(joint,Vector3.UP * 0.23, Vector3(1.07, 0.48, 0.11), _trim)
	for side: float in [-1.0, 1.0]:
		_piece(joint, Vector3(side * 0.36, 0, 0.40), Vector3(0.13, 0.074, 0.87), _steel)
	work_tip = _joint(joint, "ForkTips", Vector3(0, 0.02, 0.82))


func _tractor() -> void:
	_cab(body, Vector3(0, 0.87, -0.42), Vector3(1.23, 1.31, 1.14))
	_shell(accent, [Vector4(-0.04, 0.51, 0.62, 1.38), Vector4(1.33, 0.51, 0.64, 1.34),Vector4(1.89, 0.46, 0.65, 1.17)], 0.05)
	_box(Vector3(0, 0.97, 1.90), Vector3(0.62, 0.28, 0.04), _trim)
	_spool(body, Vector3(0.4, 1.61, 0.55), 0.063, 0.063, 0.62, _trim)
	joint = _joint(body, "SeedDrill", Vector3(0, 0.59, -0.92))
	PARTS.rail(joint, Vector3.ZERO, Vector3(0, 0.22, -0.65), 0.12, _steel)
	_piece(joint, Vector3(0, 0.31, -0.75), Vector3(1.96, 0.37, 0.49),accent)
	_piece(joint, Vector3(0, 0.52, -0.75), Vector3(2.01, 0.07, 0.53), _cream)
	for n in 7:
		var x := (n - 3) * 0.27
		PARTS.rail(joint, Vector3(x, 0.18, -0.72), Vector3(x, -0.19, -0.9), 0.056, _trim)
	work_tip = _joint(joint, "SeedFurrow", Vector3(0, -0.21, -0.91))


func set_work_pose(deployment: float, swing: float = 0.0, cycle: float = 0.0) -> void:
	match kind:
		Kind.FLATBED_TOW:
			joint.rotation.x = -deployment * 0.24
			joint.position.z = -1.55 - deployment * 0.24
		Kind.MAIL_VAN:
			joint.rotation.z = -deployment * 1.15
		Kind.BAGGAGE_TUG:
			joint.position.y = 0.63 + deployment * 0.14
		Kind.REFUSE_TRUCK:
			joint.rotation.x = deployment * 2.20
		Kind.STREET_SWEEPER:
			joint.position.y = 0.39 - deployment * 0.25
			tool.rotation.y = cycle * TAU
		Kind.SNOWPLOW:
			joint.rotation.x = deployment * 0.24
			tool.rotation.y = -0.12 + swing
		Kind.BUCKET_TRUCK:
			joint.rotation.x = -0.13 - deployment * 1.26
			joint.rotation.y = swing
			linkage.rotation.x = deployment * 2.90
			tool.rotation.x = -joint.rotation.x - linkage.rotation.x
		Kind.MOBILE_CRANE:
			joint.rotation.y = swing
			linkage.position.y = 0.70 - deployment * 0.39
			linkage.rotation.x = -0.18 - deployment * 0.49
			tool.position.z = 1.42 + deployment * 0.92
			work_tip.get_parent_node_3d().rotation.x = -linkage.rotation.x
			for support: Node3D in supports:
				support.position.x = signf(support.position.x) * (0.98 + deployment * 0.55)
				support.position.y = 0.83 - deployment * 0.56
		Kind.CONCRETE_MIXER:
			tool.rotation.y = cycle * TAU
			linkage.rotation.y = swing
			linkage.rotation.x = -deployment * 0.28
		Kind.EXCAVATOR:
			joint.rotation.y = swing
			linkage.rotation.x = deployment * 0.47
			tool.rotation.x = -cycle * 0.92
		Kind.FORKLIFT:
			joint.position.y = 0.15 + deployment * 2.42
		Kind.FARM_TRACTOR:
			joint.rotation.x = -deployment * 0.44
		Kind.BROADCAST_TRUCK:
			joint.position.y = 2.33 + deployment * 0.63
			joint.rotation.y = swing
			tool.rotation.z = -0.40 - deployment * 0.54


func update_motion(distance: float) -> void:
	_wheel_trip += distance
	for wheel: Node3D in extra_wheels:
		wheel.rotation.x = fmod(_wheel_trip / float(CHASSIS[kind].radius), TAU)
