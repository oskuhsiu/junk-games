extends "res://assets/cars/vehicle_bodywork.gd"

signal meal_contact(previous: Node3D, holder: Node3D)

const WHEEL_NAMES: Array[String] = ["FrontWheel", "RearWheel"]
const SEAT := Vector3(0, 0, -0.145)
const WALK_SPEED := 1.9
const DISMOUNT := 0.85
const COLLECT := 0.74
const DOOR_CONTACT := Vector2(0.302, 0.394)
const LOAD := 1.86
const BOX_CONTACT := Vector2(1.18, 1.265)
const BOX_HANDLE := Vector3(0, 0.46, 0)
const RETURN_TO_SEAT := 0.65

var shell: Node3D
var rider: Node3D
var box: Node3D
var lid: Node3D
var kickstand: Node3D
var bag: Node3D
var meal_hand: Node3D
var handoff_active := false

var _white := PARTS.material(Color("fffaf4"))
var _uniform := PARTS.material(Color("f11971"))
var _pants := PARTS.material(Color("222439"))
var _visor := PARTS.material(Color("17334b"))
var _badge: ArrayMesh
var _front_wheel: Node3D
var _handlebar: Node3D
var _torso: Node3D
var _foot_down := 1.0
var _elapsed := 0.0
var _pickup: bool
var _person_hand: Node3D
var _door_time: float
var _box_time: float
var _duration: float
var _parked: Transform3D
var _door: Vector3
var _curb: Transform3D
var _door_yaw: float
var _beside_seat: Vector3
var _beside_box: Vector3

class RiderSide:
	var sign: float
	var grip: Node3D
	var sleeve: Node3D
	var elbow: Node3D
	var forearm: Node3D
	var glove: Node3D
	var thigh: Node3D
	var shin: Node3D
	var boot: Node3D

var _sides: Array[RiderSide] = []


func _build_vehicle(index: int, radius: float) -> void:
	kind = index as Kind
	_badge = _steam_wheel()
	for finish: StandardMaterial3D in [accent, _white, _uniform]:
		finish.emission_enabled = true
		finish.emission = finish.albedo_color
		finish.emission_energy_multiplier = 0.62 if finish == _white else 0.49
	_visor.roughness = 0.18
	_front_wheel = _wheel(WHEEL_NAMES[0], radius, CHASSIS[kind].front_axle)
	_wheel(WHEEL_NAMES[1], radius, CHASSIS[kind].rear_axle)
	_fairing()
	_build_box()
	_build_rider()
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.3, 3.2, -0.48)
	fill.light_energy = 1.3
	fill.omni_range = 4.2
	fill.light_cull_mask = 2
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.set_layer_mask_value(2, true)
	model.add_child(fill)
	set_ride_pose(0.0, 0.0)


func _wheel(title: String, radius: float, z: float) -> Node3D:
	var wheel := _joint(model, title, Vector3(0, radius, z))
	_axial_cylinder(wheel, Vector3.ZERO, radius, 0.145, _trim, 20)
	_axial_cylinder(wheel, Vector3.ZERO, radius * 0.71, 0.15, _steel, 20)
	_axial_cylinder(wheel, Vector3.ZERO, radius * 0.61, 0.156, _pants, 20)
	for spoke in 5:
		var angle := TAU * spoke / 5.0
		_piece(wheel, Vector3(0, 0.08, 0).rotated(Vector3.RIGHT, angle), Vector3(0.164, 0.16, 0.03), _steel).rotation.x = angle
	_axial_cylinder(wheel, Vector3.ZERO, 0.06, 0.184, _trim, 12)
	_axial_cylinder(wheel, Vector3.ZERO, 0.032, 0.2, _steel, 10)
	return wheel


func _fairing() -> void:
	_shell(accent, [
		Vector4(-0.98, 0.18, 0.54, 0.67), Vector4(-0.77, 0.29, 0.48, 0.71),
		Vector4(-0.48, 0.3, 0.35, 0.74), Vector4(-0.18, 0.26, 0.2, 0.71),
		Vector4(-0.045, 0.21, 0.18, 0.58), Vector4(0.045, 0.2, 0.18, 0.25),
	], 0.038)
	_shell(_white, [
		Vector4(-0.989, 0.176, 0.58, 0.659), Vector4(-0.77, 0.295, 0.57, 0.69),
		Vector4(-0.48, 0.306, 0.475, 0.65), Vector4(-0.18, 0.266, 0.35, 0.48),
		Vector4(-0.046, 0.215, 0.27, 0.345),
	], 0.024)
	_shell(_pants, [
		Vector4(-0.565, 0.18, 0.71, 0.82), Vector4(-0.4, 0.23, 0.7, 0.82),
		Vector4(-0.13, 0.18, 0.685, 0.79), Vector4(-0.024, 0.15, 0.65, 0.745),
	], 0.04)
	_shell(accent, [
		Vector4(-0.13, 0.245, 0.14, 0.23), Vector4(0.36, 0.24, 0.14, 0.225),
		Vector4(0.52, 0.23, 0.21, 0.36), Vector4(0.56, 0.21, 0.32, 0.49),
	], 0.026)
	_box(Vector3(0, 0.233, 0.202), Vector3(0.458, 0.035, 0.445), _trim).name = "Footboard"
	_shell(_white, [
		Vector4(0.408, 0.218, 0.27, 0.46), Vector4(0.46, 0.247, 0.24, 0.96),
		Vector4(0.555, 0.27, 0.295, 1.056), Vector4(0.687, 0.257, 0.604, 1.025),
		Vector4(0.79, 0.137, 0.705, 0.922),
	], 0.047)
	_shell(accent, [
		Vector4(0.485, 0.09, 0.9, 1.08), Vector4(0.577, 0.203, 0.6, 1.077),
		Vector4(0.695, 0.213, 0.584, 1.033), Vector4(0.807, 0.125, 0.682, 0.925),
		Vector4(0.847, 0.057, 0.78, 0.888),
	], 0.035)
	_shell(_white, [
		Vector4(0.526, 0.101, 0.527, 0.575), Vector4(0.737, 0.136, 0.539, 0.605),
		Vector4(0.912, 0.128, 0.467, 0.55), Vector4(0.984, 0.08, 0.424, 0.477),
	], 0.021)
	_shell(accent, [
		Vector4(-1.101, 0.163, 0.42, 0.614), Vector4(-0.995, 0.238, 0.466, 0.661),
		Vector4(-0.776, 0.28, 0.482, 0.684),
	], 0.042)
	_shell(_white, [
		Vector4(-1.108, 0.163, 0.513, 0.59), Vector4(-0.995, 0.244, 0.527, 0.651),
		Vector4(-0.771, 0.294, 0.569, 0.69),
	], 0.022)
	_box(Vector3(0, 0.604, -1.108), Vector3(0.214, 0.071, 0.042), brake)
	_box(Vector3(0, 0.375, -1.046), Vector3(0.174, 0.19, 0.035), _trim).rotation.x = -0.24
	_handlebar = _joint(body, "Handlebar", Vector3(0, 1.137, 0.528))
	_piece(_handlebar, Vector3.ZERO, Vector3(0.55, 0.044, 0.053), _trim)
	_oval(_handlebar, Vector3.ZERO, Vector3(0.415, 0.205, 0.242), accent)
	_spool(_handlebar, Vector3(0, 0, 0.085), 0.103, 0.098, 0.092, _white).rotation.x = PI / 2.0
	_spool(_handlebar, Vector3(0, 0, 0.136), 0.078, 0.076, 0.018, _headlight).rotation.x = PI / 2.0
	for s: float in [-1.0, 1.0]:
		var side := RiderSide.new()
		side.sign = s
		_sides.append(side)
		var title := "Left" if s > 0 else "Right"
		PARTS.rail(body, Vector3(s * 0.104, 0.268, 0.72), Vector3(s * 0.104, 0.69, 0.626), 0.053, _steel)
		PARTS.rail(body, Vector3(s * 0.117, 0.26, -0.72), Vector3(s * 0.177, 0.308, -0.283), 0.105, _trim)
		PARTS.rail(body, Vector3(s * 0.121, 0.29, -0.722), Vector3(s * 0.172, 0.62, -0.594), 0.048, _steel)
		_box(Vector3(s * 0.21, 0.604, -1.048), Vector3(0.072, 0.063, 0.077), _amber)
		_box(Vector3(s * 0.201, 0.801, 0.763), Vector3(0.063, 0.108, 0.044), _amber).rotation.y = s * 0.58
		PARTS.rail(_handlebar, Vector3(s * 0.236, 0, 0), Vector3(s * 0.286, 0, -0.073), 0.045, _trim)
		side.grip = _joint(_handlebar, title + "Grip", Vector3(s * 0.338, 0, -0.073))
		_axial_cylinder(side.grip, Vector3.ZERO, 0.032, 0.155, _pants, 10)
		PARTS.rail(_handlebar, Vector3(s * 0.213, -0.01, 0), Vector3(s * 0.388, 0, 0.049), 0.015, _steel)
		PARTS.rail(_handlebar, Vector3(s * 0.212, 0, 0), Vector3(s * 0.418, 0.252, 0.019), 0.019, _trim)
		var mirror := _joint(_handlebar, title + "Mirror", Vector3(s * 0.445, 0.267, 0.019))
		mirror.rotation.y = -s * 0.22
		_oval(mirror, Vector3.ZERO, Vector3(0.194, 0.126, 0.072), _trim)
		_oval(mirror, Vector3(0, 0, -0.026), Vector3(0.153, 0.092, 0.032), _reflection)
	shell = _joint(body, "Shell", Vector3.ZERO)
	for part: Node3D in body.get_children():
		if part != shell:
			part.reparent(shell, false)
	kickstand = _joint(body, "Kickstand", Vector3(0.185, 0.2, -0.045))
	PARTS.rail(kickstand, Vector3.ZERO, Vector3(0.147, -0.187, -0.06), 0.038, _steel)
	_piece(kickstand, Vector3(0.147, -0.187, -0.06), Vector3(0.09, 0.026, 0.077), _trim)
	kickstand.rotation.x = -PI / 2.0


func _build_box() -> void:
	var rack := _joint(body, "RearRack", Vector3(0, 0.793, -0.79))
	_piece(rack, Vector3.ZERO, Vector3(0.693, 0.046, 0.614), _trim)
	for s: float in [-1.0, 1.0]:
		PARTS.rail(rack, Vector3(s * 0.24, -0.185, 0.138), Vector3(s * 0.307, 0, -0.262), 0.042, _steel)
		PARTS.rail(rack, Vector3(s * 0.274, -0.18, 0.265), Vector3(s * 0.307, 0, 0.26), 0.042, _steel)
	box = _joint(rack, "InsulatedBox", Vector3(0, 0.023, 0))
	_piece(box, Vector3(0, 0.04, 0), Vector3(0.642, 0.08, 0.558), _uniform)
	for s: float in [-1.0, 1.0]:
		_piece(box, Vector3(s * 0.299, 0.276, 0), Vector3(0.044, 0.47, 0.556), _uniform)
		_piece(box, Vector3(0, 0.276, s * 0.256), Vector3(0.561, 0.47, 0.044), _uniform)
		var panel := _joint(box, "SidePanel", Vector3(s * 0.322, 0.27, 0))
		panel.rotation.y = s * PI / 2.0
		_box_art(panel)
	var rear := _joint(box, "RearPanel", Vector3(0, 0.27, -0.28))
	rear.rotation.y = PI
	_box_art(rear)
	lid = _joint(box, "Lid", Vector3(0, 0.51, 0.274))
	_piece(lid, Vector3(0, 0.013, -0.274), Vector3(0.659, 0.035, 0.58), _pants)
	_piece(lid, Vector3(0, 0.052, -0.274), Vector3(0.663, 0.057, 0.586), _uniform)
	_piece(lid, Vector3(0, 0.004, -0.579), Vector3(0.113, 0.065, 0.033), _trim)
	_piece(lid, Vector3(0, 0.082, -0.274), Vector3(0.293, 0.013, 0.048), _white)


func _box_art(panel: Node3D) -> void:
	_emblem(panel, Vector3(0, 0.033, 0.004), 0.261)
	for x: float in [-0.172, 0, 0.172]:
		_piece(panel, Vector3(x, -0.174, 0), Vector3(0.144, 0.045, 0.01), _white).rotation.z = 0.45


func _steam_wheel() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector3(0, -0.155, 0)
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 16.0)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 16.0)
		PARTS.add_quad(surface, centre + a * 0.344, centre + b * 0.344, centre + b * 0.251, centre + a * 0.251, Vector3.BACK)
	for i in 5:
		var ray := Vector3.UP.rotated(Vector3.BACK, TAU * i / 5.0)
		var edge := ray.cross(Vector3.BACK) * 0.031
		var tip := ray * 0.252 + edge
		PARTS.add_quad(surface, centre - edge, centre + edge, centre + tip + edge, centre + tip - edge, Vector3.BACK)
		var spoke := ray * 0.085
		var next := spoke.rotated(Vector3.BACK, TAU / 5.0)
		PARTS.add_quad(surface, centre, centre + spoke, centre + (spoke + next) * 0.62, centre + next, Vector3.BACK)
	for i in 3:
		var plume := Vector3((i - 1) * 0.182 - 0.033, 0.247, 0)
		var rise := 0.056 if i == 1 else 0.044
		for j in 6:
			var p := plume + Vector3(0.041 * sin(TAU * j / 6.0), j * rise, 0)
			var q := plume + Vector3(0.041 * sin(TAU * (j + 1) / 6.0), (j + 1) * rise, 0)
			PARTS.add_quad(surface, p, q, q + Vector3.RIGHT * 0.071, p + Vector3.RIGHT * 0.071, Vector3.BACK)
	return surface.commit()


func _emblem(parent: Node3D, location: Vector3, size: float) -> MeshInstance3D:
	var icon := PARTS.part(parent, location, _badge, _white)
	icon.name = "SteamWheel"
	icon.scale = Vector3.ONE * size
	return icon


func _oval(parent: Node3D, location: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var part := PARTS.part(parent, location, mesh, finish)
	part.scale = size
	return part


func _build_rider() -> void:
	rider = _joint(body, "Rider", SEAT)
	_torso = _joint(rider, "Windbreaker", Vector3.ZERO)
	_oval(_torso, Vector3(0, -0.011, -0.02), Vector3(0.438, 0.211, 0.289), _pants)
	_spool(_torso, Vector3(0, 0.235, 0), 0.201, 0.258, 0.456, _uniform).scale.z = 0.638
	_spool(_torso, Vector3(0, 0.029, 0), 0.207, 0.213, 0.071, _pants).scale.z = 0.648
	_spool(_torso, Vector3(0, 0.471, 0), 0.234, 0.112, 0.093, _uniform).scale.z = 0.677
	_spool(_torso, Vector3(0, 0.537, 0), 0.102, 0.1, 0.115, _pants)
	_piece(_torso, Vector3(0, 0.266, 0.152), Vector3(0.019, 0.398, 0.017), _white).rotation.x = 0.081
	for s: float in [-1.0, 1.0]:
		PARTS.rail(_torso, Vector3(0, 0.216, -0.156), Vector3(s * 0.185, 0.326, -0.108), 0.041, _white)
	var helmet := _joint(_torso, "Helmet", Vector3(0, 0.691, 0.012))
	helmet.rotation.x = -0.119
	_oval(helmet, Vector3.ZERO, Vector3(0.449, 0.46, 0.473), _uniform)
	_spool(helmet, Vector3(0, -0.107, 0), 0.177, 0.212, 0.075, _white).scale.z = 1.068
	_spool(helmet, Vector3(0, -0.155, 0), 0.154, 0.181, 0.046, _pants)
	_oval(helmet, Vector3(0, 0, 0.123), Vector3(0.433, 0.245, 0.306), _visor)
	_oval(helmet, Vector3(0, 0.052, 0.157), Vector3(0.384, 0.066, 0.235), _reflection)
	_oval(helmet, Vector3(0, -0.116, 0.165), Vector3(0.326, 0.133, 0.184), _uniform)
	_oval(helmet, Vector3(0, 0.113, 0.144), Vector3(0.413, 0.049, 0.295), _uniform)
	for side in _sides:
		var s := side.sign
		var title := "Left" if s > 0 else "Right"
		_axial_cylinder(helmet, Vector3(0.211 * s, -0.023, 0.017), 0.058, 0.023, _pants, 10)
		_axial_cylinder(helmet, Vector3(0.223 * s, -0.023, 0.017), 0.034, 0.017, _steel, 10)
		_oval(_torso, Vector3(s * 0.211, 0.436, 0), Vector3(0.18, 0.18, 0.179), _uniform)
		side.sleeve = _spool(rider, Vector3.ZERO, 0.081, 0.091, 1.0, _uniform)
		side.sleeve.name = title + "Sleeve"
		var band := _spool(side.sleeve, Vector3(0, -0.248, 0), 0.087, 0.088, 0.141, _white)
		band.rotation.x = 0.24
		var patch := _emblem(side.sleeve, Vector3(0.091 * s, 0.117, 0), 0.121)
		patch.rotation.y = s * PI / 2.0
		patch.scale.y /= 0.313
		side.elbow = _oval(rider, Vector3.ZERO, Vector3.ONE * 0.16, _uniform)
		side.elbow.name = title + "Elbow"
		side.forearm = _spool(rider, Vector3.ZERO, 0.058, 0.081, 1.0, _uniform)
		_spool(side.forearm, Vector3(0, -0.43, 0), 0.061, 0.065, 0.17, _pants)
		side.glove = _joint(rider, title + "Glove", Vector3.ZERO)
		_oval(side.glove, Vector3.ZERO, Vector3(0.131, 0.122, 0.148), _pants)
		_oval(side.glove, Vector3(-s * 0.046, -0.018, 0.024), Vector3(0.066, 0.08, 0.079), _trim)
		side.thigh = _spool(rider, Vector3.ZERO, 0.092, 0.112, 1.0, _pants)
		side.shin = _spool(rider, Vector3.ZERO, 0.065, 0.093, 1.0, _pants)
		side.boot = _joint(rider, title + "Foot", Vector3.ZERO)
		_piece(side.boot, Vector3(0, 0.026, 0.048), Vector3(0.133, 0.046, 0.235), _steel)
		_oval(side.boot, Vector3(0, 0.077, 0.049), Vector3(0.154, 0.129, 0.253), _pants)


func create_meal_bag(hand: Node3D) -> Node3D:
	assert(not is_instance_valid(bag))
	bag = _joint(hand, "MealBag", Vector3.ZERO)
	var kraft := PARTS.material(Color("e0a057"))
	_piece(bag, Vector3(0, -0.228, 0), Vector3(0.236, 0.292, 0.149), kraft)
	_piece(bag, Vector3(0, -0.123, 0), Vector3(0.25, 0.076, 0.16), _cream)
	for s: float in [-1.0, 1.0]:
		PARTS.rail(bag, Vector3.ZERO, Vector3(s * 0.075, -0.092, 0), 0.018, _trim)
		_piece(bag, Vector3(0, -0.159, s * 0.082), Vector3(0.053, 0.089, 0.012), _uniform)
	return bag


func _link(segment: Node3D, start: Vector3, end: Vector3) -> void:
	var axis := start - end
	var z := Vector3.RIGHT.cross(axis).normalized()
	segment.basis = Basis(axis.normalized().cross(z), axis, z)
	segment.position = (start + end) * 0.5


func _joint_point(a: Vector3, b: Vector3, length: float, pole: Vector3) -> Vector3:
	var direction := (b - a).normalized()
	var reach := sqrt(maxf(0.0, length * length - a.distance_squared_to(b) * 0.25))
	return (a + b) * 0.5 + pole.slide(direction).normalized() * reach


func _pose(seated: float, stride := 0.0, reach := 0.0, loading := -1.0, lift_foot := 0.0) -> void:
	_torso.position.y = 0.908 - 0.022 * seated + 0.011 * absf(stride)
	_torso.rotation.x = 0.172 * seated + 0.128 * reach
	_torso.rotation.y = _handlebar.rotation.y * 0.78 * seated
	for side in _sides:
		var s := side.sign
		var step := s * stride
		var walk := Vector3(s * 0.128, maxf(0.0, s * lift_foot) * 0.101, step * 0.244)
		if handoff_active and is_zero_approx(seated):
			var pose := _parked.affine_inverse() * rider.global_transform
			walk.y += _pavement_height(pose * walk) - pose.origin.y
		var pedal := Vector3(s * 0.151, 0.253, 0.326)
		if s < 0.0:
			pedal = pedal.lerp(Vector3(-0.408, 0, 0.07), _foot_down)
		side.boot.position = walk.lerp(pedal, seated)
		var ankle := side.boot.position + Vector3.UP * 0.091
		var hip := _torso.position + Vector3.RIGHT * s * 0.116
		var knee := _joint_point(hip, ankle, 0.423, Vector3(s * 0.248 * seated, 0, 1))
		_link(side.thigh, hip, knee - Vector3.UP * 0.041)
		_link(side.shin, knee + Vector3.UP * 0.047, ankle)
		var shoulder := _torso.transform * Vector3(s * 0.21, 0.437, 0)
		var wrist := Vector3(s * 0.314, 0.772 + absf(step) * 0.065, 0.071 - step * 0.21)
		if handoff_active and side.glove == meal_hand:
			if bag.get_parent() == meal_hand:
				wrist = Vector3(s * 0.354, 0.868, 0.098 + stride * 0.056)
			if reach > 0.0:
				wrist = wrist.lerp(rider.to_local(_person_hand.global_position), reach)
			if loading >= 0.0:
				var handle := rider.to_local(box.to_global(BOX_HANDLE))
				var lifted := Vector3(s * 0.265, handle.y + 0.473, 0.123)
				var above := handle + Vector3.UP * 0.473
				var path := lifted.lerp(above, smoothstep(0.613, 0.905, loading))
				path = path.lerp(handle, smoothstep(0.905, BOX_CONTACT.x, loading))
				path.y += 0.173 * smoothstep(BOX_CONTACT.y, 1.398, loading)
				path = path.lerp(Vector3(s * 0.193, path.y, 0.156), smoothstep(1.398, 1.556, loading))
				wrist = wrist.lerp(path, smoothstep(0.212, 0.613, loading) * (1.0 - smoothstep(1.556, LOAD, loading)))
		elif loading >= 0.0:
			var opening := smoothstep(0, 0.246, loading) * (1.0 - smoothstep(0.38, 0.71, loading))
			var closing := smoothstep(1.16, 1.475, loading) * (1.0 - smoothstep(1.748, LOAD, loading))
			var edge := lid.to_global(Vector3(signf(_beside_box.x) * 0.246, 0.018, -0.403))
			wrist = wrist.lerp(rider.to_local(edge), opening + closing)
		var grip := shell.transform * (_handlebar.transform * side.grip.position) - SEAT
		var holding := seated
		if handoff_active and seated > 0.0:
			grip = rider.to_local(side.grip.global_position)
			holding = smoothstep(0.2, 0.63, seated) if s * _beside_seat.x > 0 else smoothstep(0.71, 1.0, seated)
		side.glove.position = wrist.lerp(grip, holding)
		var elbow := _joint_point(shoulder, side.glove.position, 0.331, Vector3(s * (0.619 + seated), -1.0 + 0.573 * seated, -0.546))
		side.elbow.position = elbow
		_link(side.sleeve, shoulder, elbow)
		_link(side.forearm, elbow, side.glove.position)


func set_ride_pose(speed_mps: float, delta: float) -> void:
	_handlebar.rotation.y = _front_wheel.rotation.y
	var planted := 1.0 - smoothstep(0.05, 0.97, absf(speed_mps))
	_foot_down = move_toward(_foot_down, planted, delta * 5.5)
	_pose(1.0)


func begin_handoff(world: Node3D, door: Vector3, curb: Transform3D, pickup: bool, hand: Node3D, meal: Node3D) -> void:
	if handoff_active:
		return
	assert(meal == bag and bag.get_parent() == (hand if pickup else box))
	handoff_active = true
	_pickup = pickup
	_person_hand = hand
	_elapsed = 0.0
	_parked = body.global_transform
	_door = _parked.affine_inverse() * door
	_curb = _parked.affine_inverse() * curb
	var side := signf(_curb.basis.x.x)
	meal_hand = _sides[1 if side < 0 else 0].glove
	_door_yaw = atan2(_curb.basis.x.x, _curb.basis.x.z) + side * 0.37
	_beside_seat = Vector3(side * 0.676, 0, 0.023)
	_beside_box = Vector3(side * 0.611, 0, -0.79)
	_beside_seat.y = _pavement_height(_beside_seat)
	_beside_box.y = _pavement_height(_beside_box)
	_door_time = DISMOUNT + _beside_seat.distance_to(_door) / WALK_SPEED
	_box_time = _door_time + COLLECT + _door.distance_to(_beside_box) / WALK_SPEED
	_duration = _box_time + LOAD + RETURN_TO_SEAT + DISMOUNT
	rider.reparent(world)
	advance_handoff(0.0)


func _pavement_height(point: Vector3) -> float:
	var across := _curb.basis.x.dot(point - _curb.origin)
	return lerpf(_curb.origin.y, _door.y, smoothstep(-0.44, -0.18, across))


func _walk(from: Vector3, to: Vector3, progress: float, initial: float, final: float) -> void:
	var offset := to - from if _pickup else from - to
	var yaw := atan2(offset.x, offset.z)
	var angle := lerp_angle(initial, yaw, smoothstep(0.0, 0.179, progress))
	angle = lerp_angle(angle, final, smoothstep(0.825, 1.0, progress))
	if offset.length() < 1.0:
		angle = lerp_angle(initial, final, smoothstep(0.0, 1.0, progress))
	var count := maxi(1, roundi(offset.length() / 1.097))
	var distance := progress - sin(progress * TAU) * 0.67 / TAU
	var phase := (distance if _pickup else 1.0 - distance) * count * TAU
	var swing := smoothstep(0, 0.087, distance) * (1.0 - smoothstep(0.913, 1.0, distance))
	var position := from.lerp(to, distance)
	position.y = _pavement_height(position)
	rider.global_transform = _parked * Transform3D(Basis(Vector3.UP, angle), position)
	_pose(0.0, sin(phase), 0.0, -1.0, cos(phase) * swing)


func _mount(progress: float) -> void:
	var seated := smoothstep(0, 0.85, progress)
	var position := _beside_seat.lerp(SEAT, seated)
	position.y += 0.112 * sin(seated * PI)
	rider.global_transform = _parked * Transform3D(Basis.IDENTITY, position)
	kickstand.rotation.x = -PI * 0.5 * smoothstep(0.67, 1.0, progress)
	_pose(seated)


func reverse_handoff() -> void:
	assert(handoff_active)
	_pickup = not _pickup
	_elapsed = _duration - _elapsed
	if _pickup and bag.get_parent() == meal_hand and _elapsed >= _box_time + BOX_CONTACT.x:
		_transfer_meal(box)


func advance_handoff(delta: float) -> void:
	if not handoff_active:
		return
	var next := _elapsed + delta
	if _pickup:
		_contact_between_frames(_door_time + DOOR_CONTACT.x, next, meal_hand)
		_contact_between_frames(_box_time + BOX_CONTACT.x, next, box)
	else:
		_contact_between_frames(_duration - _box_time - BOX_CONTACT.y, next, meal_hand)
		_contact_between_frames(_duration - _door_time - DOOR_CONTACT.y, next, _person_hand)
	_elapsed = next
	if _elapsed >= _duration:
		cancel_handoff()
	else:
		_animate_handoff(_elapsed)


func _contact_between_frames(moment: float, next: float, holder: Node3D) -> void:
	if _elapsed >= moment or next < moment:
		return
	_animate_handoff(moment)
	_transfer_meal(holder)


func _transfer_meal(holder: Node3D) -> void:
	var previous := bag.get_parent() as Node3D
	bag.reparent(holder)
	bag.position = BOX_HANDLE if holder == box else Vector3.ZERO
	meal_contact.emit(previous, holder)


func _animate_handoff(elapsed: float) -> void:
	var time := elapsed if _pickup else _duration - elapsed
	var box_yaw := -signf(_beside_box.x) * PI / 2.0
	var loading := time - _box_time
	lid.rotation.x = 1.47 * smoothstep(0.211, 0.611, loading) * (1.0 - smoothstep(1.489, 1.76, loading))
	bag.visible = bag.get_parent() != box or lid.rotation.x > 0.0
	kickstand.rotation.x = 0.0
	if time < DISMOUNT:
		_mount(1.0 - time / DISMOUNT)
	elif time < _door_time:
		_walk(_beside_seat, _door, inverse_lerp(DISMOUNT, _door_time, time), 0, _door_yaw)
	elif time < _door_time + COLLECT:
		var at_door := time - _door_time
		rider.global_transform = _parked * Transform3D(Basis(Vector3.UP, _door_yaw), _door)
		_pose(0, 0, smoothstep(0, DOOR_CONTACT.x, at_door) * (1.0 - smoothstep(DOOR_CONTACT.y, COLLECT, at_door)))
	elif time < _box_time:
		_walk(_door, _beside_box, inverse_lerp(_door_time + COLLECT, _box_time, time), _door_yaw, box_yaw)
	elif loading < LOAD:
		rider.global_transform = _parked * Transform3D(Basis(Vector3.UP, box_yaw), _beside_box)
		_pose(0, 0, 0, loading)
	elif loading < LOAD + RETURN_TO_SEAT:
		_walk(_beside_box, _beside_seat, (loading - LOAD) / RETURN_TO_SEAT, box_yaw, 0)
	else:
		_mount(1.0 - (_duration - time) / DISMOUNT)


func cancel_handoff() -> void:
	if handoff_active:
		rider.reparent(body, false)
		rider.transform = Transform3D(Basis.IDENTITY, SEAT)
		handoff_active = false
		_person_hand = null
		bag.visible = bag.get_parent() != box
		lid.rotation.x = 0
		kickstand.rotation.x = -PI / 2.0
	_foot_down = 1.0
	set_ride_pose(0, 0)
