extends "res://assets/cars/fleet_bodywork.gd"

const TrafficBodywork = preload("res://assets/cars/traffic_bodywork.gd")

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
	METRO_TAXI = 32,
	METRO_BUS = 33,
	DELIVERY_SCOOTER = 34,
}

const FORK_TIP_REACH := 1.65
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
	Kind.METRO_TAXI: {
		"size": Vector3(1.94, 1.54, 4.48), "radius": 0.35, "front_axle": 1.35, "rear_axle": -1.35,
		"mass": 1440, "acceleration": 11.4, "braking": 24.5, "parking_steer": 0.30, "road_steer": 0.16,
		"yaw": 1.18, "lean": 0.082,
	},
	Kind.METRO_BUS: {
		"size": Vector3(2.44, 2.86, 8.20), "radius": 0.46, "front_axle": 2.52, "rear_axle": -2.42,
		"mass": 5600, "acceleration": 6.9, "braking": 16.5, "parking_steer": 0.20, "road_steer": 0.10,
		"yaw": 0.82, "lean": 0.15, "chase_scale": 1.62, "cockpit_eye": Vector3(-0.62, 1.32, -3.76),
	},
	Kind.DELIVERY_SCOOTER: {
		"size": Vector3(0.78, 1.76, 2.06), "radius": 0.265, "front_axle": 0.72, "rear_axle": -0.72,
		"mass": 210, "acceleration": 8.2, "braking": 16.5, "parking_steer": 0.48, "road_steer": 0.16,
		"yaw": 1.55, "lean": 0.52, "speed_limit": 28.5, "chase_scale": 0.65, "cockpit_eye": Vector3(0, 0.86, -0.18),
	},
}

var kind: Kind
var taxi_sign_lens: StandardMaterial3D
var _block_taxi: bool
var joint: Node3D
var linkage: Node3D
var tool: Node3D
var supports: Array[Node3D] = []
var extra_wheels: Array[Node3D] = []
var _amber := PARTS.material(AMBER)
var _wheel_trip := 0.0
var _crane_extension: MeshInstance3D
var _crane_cable: MeshInstance3D
var _crane_hook: MeshInstance3D
var _scoop: Node3D


func _init(index: int, radius: float, paint: Color, block_taxi := false) -> void:
	_block_taxi = block_taxi
	super(index, radius, paint)


func _build_vehicle(index: int, radius: float) -> void:
	kind = index as Kind
	if kind == Kind.METRO_TAXI and _block_taxi:
		var traffic := TrafficBodywork.new()
		var chassis := traffic.build(TrafficBodywork.TAXI, accent, true)
		chassis.rotation.y = PI
		body.add_child(chassis)
		_road_wheels(radius, chassis.wheel_x, chassis.wheel_z, -chassis.wheel_z, 0.28)
		taxi_sign_lens = traffic.taxi_sign_lens
		brake = traffic.brake
		brake.emission_energy_multiplier = 0.15
		chassis.brake_lights.show()
		return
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
	if kind in [Kind.METRO_TAXI, Kind.METRO_BUS]:
		_steel.metallic = 0.48
		_steel.roughness = 0.33
	if kind == Kind.METRO_TAXI:
		_metro_taxi(radius)
		return
	if kind == Kind.METRO_BUS:
		_metro_bus(radius)
		return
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


func _arched_profiles(profiles: Array[Vector4], radius: float, arch: float) -> Array[Vector4]:
	var positions: Array[float] = []
	for index in range(1, profiles.size()):
		var start := profiles[index - 1].x
		var finish := profiles[index].x
		var steps := ceili((finish - start) / 0.26)
		for step in steps:
			positions.append(lerpf(start, finish, float(step) / steps))
	positions.append(profiles[-1].x)
	var axles: Array[float] = [CHASSIS[kind].rear_axle, CHASSIS[kind].front_axle]
	for axle in axles:
		for step in 13:
			positions.append(axle - arch * cos(PI * float(step) / 12.0))
	positions.sort()
	var result: Array[Vector4] = []
	for z in positions:
		if not result.is_empty() and z - result[-1].x < 0.001:
			continue
		var profile := _profile_at(profiles, z)
		for axle in axles:
			var offset := z - axle
			if absf(offset) <= arch:
				profile.z = maxf(profile.z, radius + sqrt(maxf(arch * arch - offset * offset, 0.0)))
		result.append(profile)
	return result


func _profile_at(profiles: Array[Vector4], z: float) -> Vector4:
	for index in range(1, profiles.size()):
		var ahead := profiles[index]
		if ahead.x >= z:
			var behind := profiles[index - 1]
			return behind.lerp(ahead, inverse_lerp(behind.x, ahead.x, z))
	return profiles[-1]


func _metro_arch_trim(profiles: Array[Vector4], arch: float, chamfer: float, width: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front: float = CHASSIS[kind].front_axle
	var rear: float = CHASSIS[kind].rear_axle
	for index in range(1, profiles.size()):
		var a := profiles[index - 1]
		var b := profiles[index]
		var z := (a.x + b.x) * 0.5
		if minf(absf(z - front), absf(z - rear)) >= arch + 0.035:
			continue
		for side: float in [-1.0, 1.0]:
			var left := Vector3(side * (a.y + 0.004), a.z + chamfer, a.x)
			var right := Vector3(side * (b.y + 0.004), b.z + chamfer, b.x)
			PARTS.add_quad(surface, left, right, right + Vector3.UP * width, left + Vector3.UP * width, Vector3.RIGHT * side)
	PARTS.part(body, Vector3.ZERO, surface.commit(), _trim).name = "WheelArchTrim"


func _metro_side_panel(side: float, area: Rect2, profiles: Array[Vector4], relief: float, finish: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := ceili(area.size.x / 0.22)
	var a := _profile_at(profiles, area.position.x)
	for step in range(1, steps + 1):
		var z := lerpf(area.position.x, area.end.x, float(step) / steps)
		var b := _profile_at(profiles, z)
		var left := Vector3(side * (a.y + relief), area.position.y, a.x)
		var right := Vector3(side * (b.y + relief), area.position.y, b.x)
		PARTS.add_quad(surface, left, right, right + Vector3.UP * area.size.y, left + Vector3.UP * area.size.y, Vector3.RIGHT * side)
		a = b
	PARTS.part(body, Vector3.ZERO, surface.commit(), finish)


func _metro_glow(color: Color, energy: float) -> StandardMaterial3D:
	var finish := PARTS.material(color)
	finish.emission_enabled = true
	finish.emission = color
	finish.emission_energy_multiplier = energy
	return finish


func _metro_exhaust(pos: Vector3, radius: float) -> void:
	_spool(body, pos, radius, radius, 0.13, _steel).rotation.x = PI * 0.5
	_spool(body, pos + Vector3.FORWARD * 0.068, radius * 0.76, radius * 0.76, 0.012, _trim).rotation.x = PI * 0.5


func _metro_taxi(radius: float) -> void:
	var arch := radius + 0.048
	var sides := _arched_profiles([
		Vector4(-2.23, 0.825, 0.395, 0.851), Vector4(-2.14, 0.898, 0.345, 0.912),
		Vector4(-1.95, 0.943, 0.318, 0.948), Vector4(-1.53, 0.959, 0.311, 0.971),
		Vector4(-1.05, 0.964, 0.310, 0.974), Vector4(-0.63, 0.956, 0.310, 0.964),
		Vector4(0.10, 0.951, 0.310, 0.950), Vector4(0.87, 0.953, 0.310, 0.935),
		Vector4(1.30, 0.965, 0.312, 0.911), Vector4(1.54, 0.964, 0.322, 0.884),
		Vector4(1.88, 0.936, 0.337, 0.847), Vector4(2.10, 0.903, 0.364, 0.807),
		Vector4(2.23, 0.826, 0.402, 0.763),
	], radius, arch)
	_shell(accent, sides, 0.029)
	_metro_arch_trim(sides, arch, 0.029, 0.025)
	_shell(_trim, [
		Vector4(-2.12, 0.59, 0.31, 0.51), Vector4(-1.59, 0.60, 0.29, 0.53),
		Vector4(-0.75, 0.65, 0.29, 0.51), Vector4(0, 0.67, 0.29, 0.51),
		Vector4(0.74, 0.65, 0.29, 0.51), Vector4(1.59, 0.60, 0.29, 0.52), Vector4(2.10, 0.59, 0.33, 0.50),
	], 0.037)
	var glass: Array[Vector4] = [
		Vector4(-1.59, 0.862, 0.954, 1.047), Vector4(-1.42, 0.840, 0.955, 1.186),
		Vector4(-1.23, 0.813, 0.955, 1.342), Vector4(-1.06, 0.789, 0.950, 1.465),
		Vector4(-0.75, 0.787, 0.949, 1.483), Vector4(-0.42, 0.783, 0.941, 1.492),
		Vector4(-0.06, 0.782, 0.935, 1.490), Vector4(0.31, 0.790, 0.929, 1.483),
		Vector4(0.49, 0.797, 0.926, 1.456), Vector4(0.63, 0.810, 0.923, 1.320),
		Vector4(0.76, 0.831, 0.920, 1.196), Vector4(0.91, 0.852, 0.913, 1.048),
		Vector4(1.00, 0.862, 0.909, 0.997),
	]
	_shell(_glass, glass, 0.033)
	_shell(accent, [
		Vector4(-1.083, 0.731, 1.445, 1.465), Vector4(-0.91, 0.775, 1.454, 1.487),
		Vector4(-0.69, 0.776, 1.459, 1.496), Vector4(-0.37, 0.772, 1.465, 1.505),
		Vector4(-0.05, 0.771, 1.463, 1.503), Vector4(0.27, 0.778, 1.455, 1.496),
		Vector4(0.49, 0.751, 1.437, 1.466),
	], 0.009)
	var chrome := PARTS.material(Color("bbc9cb"))
	chrome.metallic = 0.64
	chrome.roughness = 0.26
	var gloss := PARTS.material(Color("192127"))
	gloss.roughness = 0.24
	for side: float in [-1.0, 1.0]:
		_metro_side_panel(side, Rect2(-0.954, 0.351, 1.90, 0.079), sides, 0.009, _trim)
		for index in range(1, glass.size()):
			var a := glass[index - 1]
			var b := glass[index]
			PARTS.rail(body, Vector3(side * a.y, a.z + 0.033, a.x), Vector3(side * b.y, b.z + 0.033, b.x), 0.020, chrome)
		for z: float in [-0.96, -0.12, 0.92]:
			var profile := _profile_at(sides, z)
			PARTS.rail(body, Vector3(side * profile.y, 0.436, z), Vector3(side * profile.y, profile.w - 0.030, z + 0.012), 0.010, gloss)
		for z: float in [-0.33, 0.61]:
			var profile := _profile_at(sides, z)
			_box(Vector3(side * (profile.y + 0.008), profile.w - 0.171, z), Vector3(0.023, 0.031, 0.142), gloss)
			_box(Vector3(side * (profile.y + 0.023), profile.w - 0.170, z), Vector3(0.018, 0.022, 0.115), chrome)
		PARTS.rail(body, Vector3(side * 0.854, 0.972, 0.935), Vector3(side * 0.770, 1.436, 0.452), 0.052, accent)
		var c_sail := SurfaceTool.new()
		c_sail.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c_back_lo := Vector3(side * 0.864, 0.962, -1.602)
		var c_front_lo := Vector3(side * 0.848, 0.962, -1.365)
		var c_front_hi := Vector3(side * 0.774, 1.462, -0.885)
		var c_back_hi := Vector3(side * 0.776, 1.460, -1.085)
		var c_in := Vector3(-side * 0.055, 0.0, 0.0)
		var c_out := Vector3(side * 0.012, 0.0, 0.0)
		var p0 := c_back_lo + c_out
		var p1 := c_front_lo + c_out
		var p2 := c_front_hi + c_out
		var p3 := c_back_hi + c_out
		var q0 := c_back_lo + c_in
		var q1 := c_front_lo + c_in
		var q2 := c_front_hi + c_in
		var q3 := c_back_hi + c_in
		if side > 0.0:
			PARTS.add_quad(c_sail, p0, p1, p2, p3, Vector3(1, 0.14, 0))
			PARTS.add_quad(c_sail, q0, p0, p3, q3, Vector3(0, 0.55, -0.83))
			PARTS.add_quad(c_sail, p1, q1, q2, p2, Vector3(0, -0.45, 0.89))
		else:
			PARTS.add_quad(c_sail, p1, p0, p3, p2, Vector3(-1, 0.14, 0))
			PARTS.add_quad(c_sail, p0, q0, q3, p3, Vector3(0, 0.55, -0.83))
			PARTS.add_quad(c_sail, q1, p1, p2, q2, Vector3(0, -0.45, 0.89))
		PARTS.part(body, Vector3.ZERO, c_sail.commit(), accent)
		var b_pillar := _box(Vector3(side * 0.812, 1.215, -0.123), Vector3(0.036, 0.510, 0.084), gloss)
		b_pillar.rotation.z = side * 0.14
		PARTS.rail(body, Vector3(side * 0.856, 1.033, 0.805), Vector3(side * 0.995, 1.099, 0.774), 0.045, gloss)
		_box(Vector3(side * 1.001, 1.114, 0.769), Vector3(0.194, 0.088, 0.166), accent).rotation.y = side * -0.16
		_box(Vector3(side * 1.003, 1.116, 0.689), Vector3(0.156, 0.061, 0.014), chrome).rotation.y = side * -0.16
		var hood_points := PackedVector2Array([Vector2(1.03, 0.58), Vector2(1.28, 0.55), Vector2(1.52, 0.52), Vector2(1.78, 0.49), Vector2(2.02, 0.46)])
		for index in range(1, hood_points.size()):
			var a := hood_points[index - 1]
			var b := hood_points[index]
			PARTS.rail(body, Vector3(side * a.y, _profile_at(sides, a.x).w, a.x), Vector3(side * b.y, _profile_at(sides, b.x).w, b.x), 0.021, accent)
		PARTS.rail(body, Vector3(side * 0.50, 1.090, 0.877), Vector3(side * 0.065, 1.138, 0.831), 0.023, gloss)
	_metro_taxi_checkers(sides, gloss)
	_metro_taxi_sign(gloss)
	_metro_taxi_fascias(chrome, gloss)


func _metro_taxi_checkers(profiles: Array[Vector4], black: StandardMaterial3D) -> void:
	var finishes := [black, PARTS.material(Color("f6f5ef"))]
	for shade in finishes.size():
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			for row in 2:
				for tile in range((shade + row) % 2, 40, 2):
					var a := _profile_at(profiles, lerpf(-1.985, 1.940, float(tile) / 40.0))
					var b := _profile_at(profiles, lerpf(-1.985, 1.940, float(tile + 1) / 40.0))
					var left := Vector3(side * (a.y + 0.0045), a.w - 0.128 + row * 0.047, a.x)
					var right := Vector3(side * (b.y + 0.0045), b.w - 0.128 + row * 0.047, b.x)
					PARTS.add_quad(surface, left, right, right + Vector3.UP * 0.047, left + Vector3.UP * 0.047, Vector3.RIGHT * side)
		PARTS.part(body, Vector3.ZERO, surface.commit(), finishes[shade]).name = "TaxiCheckers"


func _metro_taxi_sign(gloss: StandardMaterial3D) -> void:
	_shell(gloss, [
		Vector4(-0.155, 0.342, 1.485, 1.528), Vector4(-0.090, 0.407, 1.480, 1.551),
		Vector4(0.251, 0.419, 1.475, 1.553), Vector4(0.365, 0.331, 1.477, 1.526),
	], 0.018)
	taxi_sign_lens = _metro_glow(Color("ffe4a0"), 0.78)
	_shell(taxi_sign_lens, [
		Vector4(-0.090, 0.329, 1.540, 1.688), Vector4(-0.037, 0.371, 1.535, 1.710),
		Vector4(0.268, 0.372, 1.535, 1.710), Vector4(0.324, 0.328, 1.540, 1.686),
	], 0.027)
	_letter("TAXI", Vector3(0, 1.616, 0.328), 0.0, 0.00152, gloss.albedo_color)
	_letter("TAXI", Vector3(0, 1.616, -0.094), PI, 0.00152, gloss.albedo_color)
	_box(Vector3(0, 1.711, 0.120), Vector3(0.232, 0.014, 0.079), gloss)
	_box(Vector3(0, 1.719, 0.120), Vector3(0.194, 0.011, 0.053), _steel)


func set_taxi_occupied(occupied: bool) -> void:
	if taxi_sign_lens == null:
		return
	var color := Color("ff7a48") if occupied else Color("ffe4a0")
	if taxi_sign_lens.albedo_color == color:
		return
	taxi_sign_lens.albedo_color = color
	taxi_sign_lens.emission = color
	taxi_sign_lens.emission_energy_multiplier = 0.22 if occupied else 0.78


func _metro_taxi_fascias(chrome: StandardMaterial3D, gloss: StandardMaterial3D) -> void:
	_shell(_trim, [
		Vector4(2.018, 0.883, 0.327, 0.515), Vector4(2.132, 0.881, 0.325, 0.537),
		Vector4(2.209, 0.842, 0.348, 0.531), Vector4(2.255, 0.774, 0.381, 0.509),
	], 0.037)
	_shell(_trim, [
		Vector4(-2.249, 0.789, 0.374, 0.520), Vector4(-2.187, 0.867, 0.330, 0.544),
		Vector4(-2.086, 0.883, 0.326, 0.544), Vector4(-2.000, 0.889, 0.360, 0.514),
	], 0.037)
	_box(Vector3(0, 0.657, 2.236), Vector3(0.888, 0.176, 0.055), chrome)
	_box(Vector3(0, 0.658, 2.268), Vector3(0.853, 0.146, 0.025), gloss)
	for row in 4:
		_box(Vector3(0, 0.603 + row * 0.036, 2.284), Vector3(0.813 - row * 0.005, 0.014, 0.017), chrome)
	_box(Vector3(0, 0.431, 2.257), Vector3(0.790, 0.080, 0.029), gloss)
	_box(Vector3(0, 0.812, -2.234), Vector3(1.044, 0.034, 0.027), chrome)
	_box(Vector3(0, 0.413, -2.254), Vector3(0.710, 0.095, 0.030), gloss)
	for position: float in [-0.25, -0.125, 0.125, 0.25]:
		_box(Vector3(position, 0.394, -2.267), Vector3(0.022, 0.067, 0.046), _trim).rotation.x = -0.20
	for side: float in [-1.0, 1.0]:
		var projector := Vector3(side * 0.657, 0.676, 2.239)
		_box(projector + Vector3(0, 0, -0.011), Vector3(0.347, 0.151, 0.078), gloss).rotation.y = side * 0.19
		_box(projector + Vector3(0.021 * side, 0.044, 0.024), Vector3(0.212, 0.022, 0.019), _headlight).rotation.y = side * 0.19
		_spool(body, projector + Vector3(0, 0, 0.024), 0.053, 0.053, 0.026, chrome).rotation.x = PI * 0.5
		_spool(body, projector + Vector3(0, 0, 0.038), 0.041, 0.041, 0.021, _headlight).rotation.x = PI * 0.5
		_box(Vector3(side * 0.792, 0.671, 2.235), Vector3(0.071, 0.086, 0.039), _amber).rotation.y = side * 0.35
		var fog := Vector3(side * 0.651, 0.440, 2.249)
		_spool(body, fog, 0.056, 0.056, 0.028, gloss).rotation.x = PI * 0.5
		_spool(body, fog + Vector3(0, 0, 0.016), 0.040, 0.040, 0.013, _headlight).rotation.x = PI * 0.5
		_box(Vector3(side * 0.654, 0.719, -2.221), Vector3(0.379, 0.185, 0.084), gloss).rotation.y = -side * 0.14
		for row in 2:
			_box(Vector3(side * 0.690, 0.682 + row * 0.067, -2.267), Vector3(0.276, 0.044, 0.027), brake).rotation.y = -side * 0.14
		_box(Vector3(side * 0.513, 0.715, -2.268), Vector3(0.044, 0.055, 0.026), _cream)
		_metro_exhaust(Vector3(side * 0.662, 0.354, -2.187), 0.051)
	for direction: float in [-1.0, 1.0]:
		var y := 0.553 if direction > 0.0 else 0.580
		_box(Vector3(0, y, direction * 2.268), Vector3(0.477, 0.137, 0.025), gloss)
		_box(Vector3(0, y, direction * 2.282), Vector3(0.435, 0.105, 0.012), _cream)
		_letter("TX-204", Vector3(0, y, direction * 2.291), PI if direction < 0.0 else 0.0, 0.00100, gloss.albedo_color)


func _metro_bus(radius: float) -> void:
	var arch := radius + 0.078
	var lower := _arched_profiles([
		Vector4(-4.10, 1.056, 0.415, 1.360), Vector4(-4.05, 1.122, 0.381, 1.397),
		Vector4(-3.92, 1.170, 0.354, 1.423), Vector4(-3.74, 1.194, 0.341, 1.427),
		Vector4(-3.20, 1.201, 0.338, 1.427), Vector4(-2.72, 1.202, 0.338, 1.427),
		Vector4(-2.00, 1.202, 0.338, 1.427), Vector4(-1.45, 1.202, 0.338, 1.427),
		Vector4(-0.82, 1.202, 0.338, 1.427), Vector4(-0.12, 1.202, 0.338, 1.427),
		Vector4(0.58, 1.202, 0.338, 1.427), Vector4(1.29, 1.202, 0.338, 1.427),
		Vector4(2.04, 1.202, 0.338, 1.427), Vector4(2.76, 1.202, 0.338, 1.427),
		Vector4(3.48, 1.201, 0.340, 1.425), Vector4(3.74, 1.189, 0.345, 1.419),
		Vector4(3.93, 1.164, 0.359, 1.411), Vector4(4.05, 1.123, 0.384, 1.390),
		Vector4(4.10, 1.055, 0.428, 1.357),
	], radius, arch)
	_shell(accent, lower, 0.045)
	_metro_arch_trim(lower, arch, 0.045, 0.054)
	var underbody: Array[Vector4] = []
	for profile in lower:
		underbody.append(Vector4(profile.x * 0.96, profile.y * 0.68, 0.327, 0.605))
	_shell(_trim, underbody, 0.044)
	_shell(_trim, [
		Vector4(-4.10, 1.051, 0.386, 0.575), Vector4(-4.01, 1.107, 0.326, 0.622),
		Vector4(-3.85, 1.173, 0.318, 0.652), Vector4(-3.64, 1.183, 0.344, 0.633),
	], 0.038)
	_shell(_trim, [
		Vector4(3.72, 1.181, 0.349, 0.63), Vector4(3.90, 1.176, 0.321, 0.651),
		Vector4(4.047, 1.145, 0.330, 0.645), Vector4(4.12, 1.065, 0.388, 0.590),
	], 0.044)
	var upper: Array[Vector4] = [
		Vector4(-4.088, 1.052, 1.356, 2.253), Vector4(-4.041, 1.117, 1.369, 2.444),
		Vector4(-3.941, 1.169, 1.376, 2.612), Vector4(-3.751, 1.192, 1.381, 2.676),
		Vector4(-3.499, 1.197, 1.381, 2.698), Vector4(-3.03, 1.198, 1.381, 2.703),
		Vector4(-2.34, 1.198, 1.381, 2.703), Vector4(-1.65, 1.198, 1.381, 2.703),
		Vector4(-0.96, 1.198, 1.381, 2.703), Vector4(-0.27, 1.198, 1.381, 2.703),
		Vector4(0.43, 1.198, 1.381, 2.703), Vector4(1.12, 1.198, 1.381, 2.703),
		Vector4(1.81, 1.198, 1.381, 2.703), Vector4(2.50, 1.198, 1.381, 2.703),
		Vector4(3.19, 1.198, 1.381, 2.701), Vector4(3.56, 1.195, 1.381, 2.688),
		Vector4(3.73, 1.181, 1.381, 2.642), Vector4(3.83, 1.153, 1.380, 2.559),
		Vector4(3.92, 1.133, 1.380, 2.430), Vector4(3.98, 1.112, 1.377, 2.230),
		Vector4(4.04, 1.092, 1.375, 1.900), Vector4(4.092, 1.052, 1.375, 1.510),
	]
	_shell(_cream, upper, 0.061)
	_metro_bus_sides(lower, upper)
	_metro_bus_roof(upper)
	_metro_bus_front()
	_metro_bus_rear()


func _metro_bus_sides(lower: Array[Vector4], upper: Array[Vector4]) -> void:
	var bays: Array[Vector2] = [Vector2(-3.20, 0.88), Vector2(-2.21, 0.96),
		Vector2(-1.15, 0.98), Vector2(-0.07, 1.02), Vector2(1.02, 1.00),
		Vector2(2.10, 0.97), Vector2(3.20, 1.03)]
	for side: float in [-1.0, 1.0]:
		for span: Vector2 in [Vector2(-3.86, -2.995), Vector2(-1.856, 1.964), Vector2(3.075, 3.93)]:
			_metro_side_panel(side, Rect2(span.x, 0.393, span.y - span.x, 0.231), lower, 0.006, _trim)
		_metro_side_panel(side, Rect2(-3.84, 1.347, 7.73, 0.054), lower, 0.007, _steel)
		_metro_side_panel(side, Rect2(-3.80, 1.382, 7.63, 0.025), lower, 0.009, _cream)
		for index in bays.size():
			if side < 0.0 and index in [3, 6]:
				continue
			var bay := bays[index]
			var start := bay.x - bay.y * 0.5
			_metro_side_panel(side, Rect2(start - 0.018, 1.507, bay.y + 0.036, 0.824), upper, 0.006, _trim)
			_metro_side_panel(side, Rect2(start + 0.024, 1.553, bay.y - 0.048, 0.731), upper, 0.009, _glass)
			_metro_side_panel(side, Rect2(start + 0.035, 2.178, bay.y - 0.070, 0.057), upper, 0.011, _reflection)
			var edge := _profile_at(upper, start + bay.y)
			_box(Vector3(side * (edge.y + 0.013), 1.918, edge.x), Vector3(0.016, 0.80, 0.046), _trim)
		for z: float in [-3.71, -1.78, 1.86, 3.72]:
			var profile := _profile_at(lower, z)
			_box(Vector3(side * (profile.y + 0.012), 0.775, z), Vector3(0.024, 0.063, 0.120), _amber)
		var origin := Vector3(side * 1.211, 1.184, 0.24 if side > 0.0 else -1.269)
		_letter("METRO TRANSIT", origin, PI * 0.5 * side, 0.00146, CREAM)
		var stalk := Vector3(side * 1.122, 2.037, 3.752)
		var elbow := Vector3(side * 1.360, 2.067, 3.851)
		PARTS.rail(body, stalk, elbow, 0.059, _trim)
		PARTS.rail(body, elbow, Vector3(side * 1.360, 1.954, 4.015), 0.049, _steel)
		_box(Vector3(side * 1.375, 1.926, 4.024), Vector3(0.151, 0.289, 0.159), accent)
		_box(Vector3(side * 1.376, 1.928, 3.944), Vector3(0.129, 0.257, 0.019), _trim)
		_box(Vector3(side * 1.377, 1.971, 3.932), Vector3(0.104, 0.150, 0.012), _reflection)
		_box(Vector3(side * 1.377, 1.831, 3.932), Vector3(0.104, 0.078, 0.012), _reflection)
	_metro_bus_door(bays[3], lower, upper)
	_metro_bus_door(Vector2(3.47, 0.76), lower, upper)


func _metro_bus_door(bay: Vector2, lower: Array[Vector4], upper: Array[Vector4]) -> void:
	var z := bay.x - bay.y * 0.5
	_metro_side_panel(-1.0, Rect2(z - 0.026, 0.577, bay.y + 0.052, 0.825), lower, 0.016, _steel)
	_metro_side_panel(-1.0, Rect2(z - 0.026, 1.402, bay.y + 0.052, 0.941), upper, 0.024, _steel)
	_metro_side_panel(-1.0, Rect2(z, 0.600, bay.y, 0.828), lower, 0.027, _trim)
	_metro_side_panel(-1.0, Rect2(z, 1.407, bay.y, 0.914), upper, 0.035, _trim)
	for leaf in 2:
		var start := z + leaf * bay.y * 0.5 + 0.023
		var width := bay.y * 0.5 - 0.046
		_metro_side_panel(-1.0, Rect2(start, 0.695, width, 0.421), lower, 0.035, accent)
		_metro_side_panel(-1.0, Rect2(start, 1.151, width, 0.244), lower, 0.039, _glass)
		_metro_side_panel(-1.0, Rect2(start, 1.395, width, 0.892), upper, 0.051, _glass)
		_metro_side_panel(-1.0, Rect2(start + 0.008, 2.176, width - 0.016, 0.057), upper, 0.055, _reflection)
		var handle_z := bay.x + (-0.088 if leaf == 0 else 0.088)
		var profile := _profile_at(upper, handle_z)
		var x := -profile.y - 0.081
		_box(Vector3(x + 0.010, 1.497, handle_z), Vector3(0.043, 0.043, 0.034), _trim)
		_box(Vector3(x + 0.010, 1.718, handle_z), Vector3(0.043, 0.043, 0.034), _trim)
		PARTS.rail(body, Vector3(x, 1.497, handle_z), Vector3(x, 1.718, handle_z), 0.026, _steel)
	var center := _profile_at(lower, bay.x)
	_box(Vector3(-center.y + 0.018, 0.601, bay.x), Vector3(0.178, 0.130, bay.y - 0.035), _trim)
	_box(Vector3(-center.y - 0.034, 0.571, bay.x), Vector3(0.129, 0.042, bay.y - 0.079), _steel)
	for rib in 3:
		_box(Vector3(-center.y - 0.060 + float(rib) * 0.033, 0.598, bay.x), Vector3(0.011, 0.011, bay.y - 0.118), _trim)


func _metro_bus_roof(upper: Array[Vector4]) -> void:
	var crown: Array[Vector4] = []
	var roof: Array[Vector4] = []
	for profile in upper:
		if absf(profile.x) < 3.76:
			crown.append(Vector4(profile.x, profile.y - 0.012, profile.w - 0.115, profile.w + 0.007))
			roof.append(Vector4(profile.x, profile.y - 0.116, profile.w - 0.021, profile.w + 0.015))
	_shell(_trim, crown, 0.035)
	_shell(_cream, roof, 0.012)
	for z: float in [-1.94, 1.94]:
		_shell(_trim, [
			Vector4(z - 0.65, 0.43, 2.693, 2.755), Vector4(z - 0.48, 0.610, 2.694, 2.771),
			Vector4(z + 0.49, 0.610, 2.694, 2.771), Vector4(z + 0.65, 0.44, 2.693, 2.751),
		], 0.020)
		_shell(_cream, [
			Vector4(z - 0.576, 0.404, 2.742, 2.801), Vector4(z - 0.403, 0.583, 2.745, 2.855),
			Vector4(z - 0.112, 0.593, 2.745, 2.864), Vector4(z + 0.189, 0.592, 2.745, 2.864),
			Vector4(z + 0.440, 0.580, 2.745, 2.851), Vector4(z + 0.587, 0.425, 2.740, 2.787),
		], 0.020)
		for side: float in [-1.0, 1.0]:
			_box(Vector3(side * 0.592, 2.803, z), Vector3(0.021, 0.055, 0.637), _trim)
			for slat in 9:
				_box(Vector3(side * 0.606, 2.801, z + (slat - 4) * 0.071), Vector3(0.011, 0.041, 0.018), _steel).rotation.x = 0.20
	for z: float in [-3.19, 3.18]:
		_box(Vector3(0, 2.717, z), Vector3(0.804, 0.035, 0.506), _trim)
		_box(Vector3(0, 2.740, z), Vector3(0.756, 0.018, 0.457), _cream)
		_box(Vector3(0, 2.752, z + 0.132), Vector3(0.201, 0.014, 0.044), _steel)
	var rear_marker := _metro_glow(Color("d4473a"), 0.41)
	var front_marker := _metro_glow(Color("f9ac40"), 0.49)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 0.954, 2.589, 3.809), Vector3(0.149, 0.045, 0.044), front_marker).rotation.y = side * 0.18
		_box(Vector3(side * 0.953, 2.632, -3.906), Vector3(0.151, 0.048, 0.038), rear_marker).rotation.y = side * -0.18


func _metro_route_display(caption: String, location: Vector3, width: float, pixel_size: float, pitch: float, yaw: float) -> void:
	var bezel := PARTS.material(Color("171f23"))
	var lens := PARTS.material(Color("2c2c23"))
	var frame := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	_box(location, Vector3(width, 0.237, 0.070), bezel).basis = frame
	_box(location + frame.z * 0.037, Vector3(width - 0.070, 0.176, 0.020), lens).basis = frame
	var matrix := SurfaceTool.new()
	matrix.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := roundi(width * 25.0)
	for column in columns:
		for row in 5:
			var dot := Vector3(lerpf(0.052 - width * 0.5, width * 0.5 - 0.052, float(column) / (columns - 1)), (row - 2) * 0.031, 0.048)
			var a := dot + Vector3(-0.008, -0.008, 0)
			var b := dot + Vector3(0.008, -0.008, 0)
			var c := dot + Vector3(0.008, 0.008, 0)
			var d := dot + Vector3(-0.008, 0.008, 0)
			PARTS.add_quad(matrix, a, b, c, d, Vector3.BACK)
	PARTS.part(body, location, matrix.commit(), _metro_glow(Color("634b26"), 0.27)).basis = frame
	var label := Label3D.new()
	label.text = caption
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = pixel_size
	label.modulate = Color("ffb649")
	label.transform = Transform3D(frame, location + frame.z * 0.052)
	body.add_child(label)


func _metro_bus_front() -> void:
	var bottom := Vector3(1.041, 1.485, 4.109)
	var top := Vector3(0.991, 2.333, 3.976)
	var flip := Vector3(-1, 1, 1)
	PARTS.panel(body, bottom * flip, bottom, top, top * flip, Vector3.BACK, _trim)
	var glass_bottom := bottom.lerp(top, 0.045) + Vector3(-0.048, 0, 0.005)
	var glass_top := top.lerp(bottom, 0.04) + Vector3(-0.053, 0, 0.005)
	PARTS.panel(body, glass_bottom * flip, glass_bottom, glass_top, glass_top * flip, Vector3.BACK, _glass)
	var tint_start := glass_top.lerp(glass_bottom, 0.234) + Vector3.BACK * 0.005
	var tint_end := glass_top + Vector3.BACK * 0.005
	var tint := PARTS.material(Color("203b46"))
	PARTS.panel(body, tint_start * flip, tint_start, tint_end, tint_end * flip, Vector3.BACK, tint)
	var shine := tint_start.lerp(tint_end, 0.38) + Vector3.BACK * 0.005
	var shine_top := shine.lerp(tint_end, 0.29)
	PARTS.panel(body, shine * flip, shine, shine_top, shine_top * flip, Vector3.BACK, _reflection)
	_metro_route_display("M1  METRO PLAZA", Vector3(0, 2.460, 3.903), 1.815, 0.00167, -0.54, 0.0)
	_box(Vector3(0, 0.886, 4.101), Vector3(1.077, 0.253, 0.066), _trim)
	for slat in 5:
		_box(Vector3(0, 0.799 + slat * 0.043, 4.137), Vector3(1.002, 0.015, 0.021), _steel)
	_box(Vector3(0, 0.496, 4.118), Vector3(0.991, 0.103, 0.024), _trim)
	for side: float in [-1.0, 1.0]:
		PARTS.rail(body, Vector3(side * 0.277, 1.578, 4.114), Vector3(side * 0.813, 1.795, 4.083), 0.030, _trim)
		PARTS.rail(body, Vector3(side * 0.862, 1.699, 4.096), Vector3(side * 0.746, 1.950, 4.057), 0.025, _trim)
		var lamp := Vector3(side * 0.803, 0.866, 4.095)
		_box(lamp, Vector3(0.373, 0.278, 0.073), _trim).rotation.y = side * 0.14
		_box(lamp + Vector3(0, 0.028, 0.044), Vector3(0.260, 0.117, 0.026), _headlight).rotation.y = side * 0.14
		_box(lamp + Vector3(0, 0.097, 0.042), Vector3(0.268, 0.019, 0.028), _steel).rotation.y = side * 0.14
		_box(lamp + Vector3(0.021 * side, -0.064, 0.044), Vector3(0.221, 0.048, 0.026), _amber).rotation.y = side * 0.14
		var fog := Vector3(side * 0.789, 0.502, 4.110)
		_box(fog, Vector3(0.188, 0.101, 0.048), _trim)
		_box(fog + Vector3.BACK * 0.025, Vector3(0.137, 0.053, 0.018), _headlight)


func _metro_bus_rear() -> void:
	_box(Vector3(0, 1.898, -4.084), Vector3(1.847, 0.617, 0.054), _trim)
	_box(Vector3(0, 1.897, -4.114), Vector3(1.752, 0.511, 0.028), _glass)
	_box(Vector3(0, 2.051, -4.131), Vector3(1.681, 0.056, 0.018), _reflection)
	_metro_route_display("M1", Vector3(0, 1.420, -4.096), 0.501, 0.00183, 0.0, PI)
	_box(Vector3(0, 1.043, -4.100), Vector3(1.394, 0.370, 0.042), _trim)
	for slat in 18:
		_box(Vector3((float(slat) - 8.5) * 0.070, 1.040, -4.123), Vector3(0.019, 0.288, 0.024), _steel).rotation.y = -0.25
	_box(Vector3(0, 0.509, -4.101), Vector3(1.572, 0.109, 0.059), _trim)
	_box(Vector3(0, 0.757, -4.111), Vector3(0.353, 0.100, 0.026), _cream)
	_letter("MB-501", Vector3(0, 0.757, -4.130), PI, 0.00082, Color("233339"))
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 0.945, 1.058, -4.097)
		_box(base, Vector3(0.202, 0.528, 0.076), _trim).rotation.y = -side * 0.15
		for row in 5:
			_box(base + Vector3(0, 0.024 + row * 0.044, -0.045), Vector3(0.121, 0.035, 0.024), brake).rotation.y = -side * 0.15
		_box(base + Vector3(0, -0.063, -0.045), Vector3(0.121, 0.054, 0.026), _amber).rotation.y = -side * 0.15
		_box(base + Vector3(0, -0.152, -0.041), Vector3(0.096, 0.043, 0.023), _cream).rotation.y = -side * 0.15
	_metro_exhaust(Vector3(-0.786, 0.386, -4.050), 0.069)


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
	_crane_extension = _piece(tool, Vector3.ZERO, Vector3(0.25, 0.23, 1.16), _steel)
	var pulley := _joint(tool, "Hook", Vector3.ZERO)
	_crane_cable = _piece(pulley, Vector3.ZERO, Vector3(0.032, 0.79, 0.032), _trim)
	_crane_hook = _piece(pulley, Vector3.ZERO, Vector3(0.17, 0.11, 0.10), _amber)
	work_tip = _joint(pulley, "HookPoint", Vector3.ZERO)
	set_work_pose(0)


func _set_outriggers(deployment: float) -> void:
	linkage.position.y = 0.70 - deployment * 0.39
	for support: Node3D in supports:
		support.position.x = signf(support.position.x) * (0.98 + deployment * 0.55)
		support.position.y = 0.83 - deployment * 0.56


func reach_with_crane(target: Vector3, outriggers: float) -> void:
	_set_outriggers(outriggers)
	var tip := target
	tip.y = maxf(3.5, target.y + 0.72)
	var reach := tip - joint.position - linkage.position
	joint.rotation.y = atan2(reach.x, reach.z)
	linkage.rotation.x = -atan2(reach.y, Vector2(reach.x, reach.z).length())
	tool.position.z = minf(2.00, reach.length() * 0.65)
	var extension := reach.length() - tool.position.z
	_crane_extension.position.z = extension * 0.5
	_crane_extension.scale.z = extension / 1.16
	var pulley := work_tip.get_parent_node_3d()
	pulley.position.z = extension
	pulley.rotation.x = -linkage.rotation.x
	var drop := tip.y - target.y
	_crane_cable.position.y = -drop * 0.5
	_crane_cable.scale.y = drop / 0.79
	_crane_hook.position.y = -drop
	work_tip.position.y = -drop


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
	_scoop = _joint(tool, "Bucket", Vector3(0, -1.33, 0.28))
	_piece(_scoop, Vector3.ZERO, Vector3(0.60, 0.28, 0.56), _steel)
	for side: float in [-1.0, 1.0]:
		_piece(_scoop, Vector3(side * 0.28, 0.12, 0), Vector3(0.068, 0.28, 0.56), _steel)
	work_tip = _joint(_scoop, "BucketLoad", Vector3.UP * 0.20)


func reach_with_excavator(target: Vector3, curl: float, deployment: float) -> void:
	var offset := target - joint.position
	var radius := Vector2(offset.x, offset.z).length()
	var yaw := atan2(offset.x, offset.z) - asin(linkage.position.x / radius)
	var depth := sqrt(radius * radius - linkage.position.x * linkage.position.x)
	var wrist := Vector2(depth - linkage.position.z, offset.y - linkage.position.y) - Vector2(sin(curl), cos(curl)) * work_tip.position.y
	var boom := Vector2(tool.position.z, tool.position.y)
	var dipper := Vector2(_scoop.position.z, _scoop.position.y)
	var extension := maxf(1.0, wrist.length() / ((boom.length() + dipper.length()) * 0.96))
	var distance := wrist.length() / extension
	var bend := acos((distance * distance - boom.length_squared() - dipper.length_squared()) / (2.0 * boom.length() * dipper.length()))
	var rise := wrist.angle() + atan2(dipper.length() * sin(bend), boom.length() + dipper.length() * cos(bend))
	joint.rotation.y = lerp_angle(0.0, yaw, deployment)
	linkage.rotation.x = (boom.angle() - rise) * deployment
	tool.rotation.x = (dipper.angle() - boom.angle() + bend) * deployment
	_scoop.rotation.x = curl * deployment - linkage.rotation.x - tool.rotation.x
	var scale_factor := lerpf(1.0, extension, deployment)
	linkage.scale = Vector3(1.0, scale_factor, scale_factor)
	_scoop.scale = linkage.scale.inverse()


func _forklift() -> void:
	_shell(accent, [Vector4(-1.58, 0.62, 0.43, 0.98), Vector4(-1.26, 0.70, 0.45, 1.13), Vector4(-0.56, 0.70, 0.46, 0.92), Vector4(0.71, 0.68, 0.43, 0.70)], 0.08)
	_box(Vector3(0, 0.84, -0.36), Vector3(0.59, 0.12, 0.53), _trim)
	_box(Vector3(0, 1.06, -0.57), Vector3(0.59, 0.47, 0.093), _trim)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.74, 0.27]:
			PARTS.rail(body, Vector3(side * 0.63, 0.64, z), Vector3(side * 0.61, 1.91, z), 0.07, _trim)
		_piece(model, Vector3(side * 0.40, 1.02, 0.76), Vector3(0.10, 1.96, 0.14), _steel)
	_box(Vector3(0, 1.96, -0.24), Vector3(1.36, 0.091, 1.23), accent)
	joint = _joint(model, "ForkCarriage", Vector3(0, 0.15, 0.83))
	_piece(joint,Vector3.UP * 0.23, Vector3(1.07, 0.48, 0.11), _trim)
	for side: float in [-1.0, 1.0]:
		_piece(joint, Vector3(side * 0.36, 0, 0.40), Vector3(0.13, 0.074, 0.87), _steel)
	work_tip = _joint(joint, "ForkTips", Vector3(0, 0.02, FORK_TIP_REACH - joint.position.z))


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
			_set_outriggers(deployment)
			joint.rotation.y = swing
			linkage.rotation.x = -0.18 - deployment * 0.49
			tool.position.z = 1.42 + deployment * 0.92
			_crane_extension.position.z = 0.56
			_crane_extension.scale.z = 1.0
			var pulley := work_tip.get_parent_node_3d()
			pulley.position.z = 1.10
			pulley.rotation.x = -linkage.rotation.x
			_crane_cable.position.y = -0.38
			_crane_cable.scale.y = 1.0
			_crane_hook.position.y = -0.83
			work_tip.position.y = -0.87
		Kind.CONCRETE_MIXER:
			tool.rotation.y = cycle * TAU
			linkage.rotation.y = swing
			linkage.rotation.x = -deployment * 0.28
		Kind.EXCAVATOR:
			joint.rotation.y = swing
			linkage.rotation.x = 0.0
			tool.rotation.x = 0.0
			_scoop.rotation.x = 0.0
			linkage.scale = Vector3.ONE
			_scoop.scale = Vector3.ONE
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
