extends "res://assets/cars/vehicle_bodywork.gd"

signal meal_contact(previous: Node3D, holder: Node3D)

const SCOOTER_SHADER = preload("res://assets/cars/delivery_scooter.gdshader")
const RIDER_SHADER = preload("res://assets/cars/delivery_rider.gdshader")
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
var _scooter_mat := ShaderMaterial.new()
var _rider_mat := ShaderMaterial.new()
var _badge: ArrayMesh
var _box_unit := BoxMesh.new()
var _sphere_unit: SphereMesh
var _sphere_small: SphereMesh
var _cyl_cache: Dictionary[int, CylinderMesh] = {}
var _front_wheel: Node3D
var _handlebar: Node3D
var _torso: Node3D
var _joint_nodes: Array[Node3D] = []
var _joint_transforms: Array[Transform3D] = []
var _last_ride_steer := INF
var _last_ride_foot := INF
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


class MeshBatch extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var custom := PackedFloat32Array()
	var idx := PackedInt32Array()
	var use_joints := false
	var bounds := AABB()

	func _init(with_joints := false) -> void:
		use_joints = with_joints

	func append_mesh(mesh: Mesh, xform: Transform3D, finish: StandardMaterial3D, joint_idx := 0) -> AABB:
		var arrays := mesh.surface_get_arrays(0)
		var sv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var si: Variant = arrays[Mesh.ARRAY_INDEX]
		var offset := v.size()
		var n_basis := xform.basis.inverse().transposed()
		var color := finish.albedo_color
		var em := finish.emission_energy_multiplier if finish.emission_enabled else 0.0
		var mat_uv := Vector2(finish.roughness, em)
		var local_box := AABB()
		for i in sv.size():
			var p := xform * sv[i]
			v.append(p)
			n.append((n_basis * sn[i]).normalized())
			c.append(color)
			uv.append(mat_uv)
			if use_joints:
				custom.append(float(joint_idx))
				custom.append(0.0)
				custom.append(0.0)
				custom.append(0.0)
			if i == 0:
				local_box = AABB(p, Vector3.ZERO)
			else:
				local_box = local_box.expand(p)
		if si != null and not (si as PackedInt32Array).is_empty():
			for index: int in si:
				idx.append(offset + index)
		else:
			for i in sv.size():
				idx.append(offset + i)
		bounds = local_box if not bounds.has_volume() and offset == 0 else bounds.merge(local_box)
		return local_box

	func commit(parent: Node3D, node_name: String, material: Material, cast_shadow: GeometryInstance3D.ShadowCastingSetting, custom_aabb := AABB()) -> MeshInstance3D:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = idx
		var format := 0
		if use_joints:
			arrays[Mesh.ARRAY_CUSTOM0] = custom
			format = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
		if custom_aabb.has_volume():
			mesh.custom_aabb = custom_aabb
		var inst := MeshInstance3D.new()
		inst.name = node_name
		inst.mesh = mesh
		inst.material_override = material
		inst.cast_shadow = cast_shadow
		parent.add_child(inst)
		return inst


func _build_vehicle(index: int, radius: float) -> void:
	kind = index as Kind
	_scooter_mat.shader = SCOOTER_SHADER
	_rider_mat.shader = RIDER_SHADER
	_sphere_unit = SphereMesh.new()
	_sphere_unit.radial_segments = 12
	_sphere_unit.rings = 6
	_sphere_small = SphereMesh.new()
	_sphere_small.radial_segments = 8
	_sphere_small.rings = 4
	_badge = _steam_wheel()
	for finish: StandardMaterial3D in [accent, _white, _uniform]:
		finish.emission_enabled = true
		finish.emission = finish.albedo_color
		finish.emission_energy_multiplier = 0.72 if finish == _white else 0.58
	_visor.roughness = 0.18
	_front_wheel = _wheel(WHEEL_NAMES[0], radius, CHASSIS[kind].front_axle)
	_wheel(WHEEL_NAMES[1], radius, CHASSIS[kind].rear_axle)
	_fairing()
	_build_box()
	_build_rider()
	set_ride_pose(0.0, 0.0)


func _cyl(sides: int) -> CylinderMesh:
	if not _cyl_cache.has(sides):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.0
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = sides
		mesh.rings = 0
		_cyl_cache[sides] = mesh
	return _cyl_cache[sides]


func _add_box(batch: MeshBatch, center: Vector3, size: Vector3, finish: StandardMaterial3D, basis := Basis.IDENTITY, joint_idx := 0) -> AABB:
	return batch.append_mesh(_box_unit, Transform3D(basis * Basis.from_scale(size), center), finish, joint_idx)


func _add_oval(batch: MeshBatch, center: Vector3, size: Vector3, finish: StandardMaterial3D, small := false, basis := Basis.IDENTITY, joint_idx := 0) -> AABB:
	var mesh := _sphere_small if small else _sphere_unit
	return batch.append_mesh(mesh, Transform3D(basis * Basis.from_scale(size), center), finish, joint_idx)


func _add_axial_cyl(batch: MeshBatch, center: Vector3, radius: float, width: float, finish: StandardMaterial3D, sides: int, parent_xform := Transform3D.IDENTITY, joint_idx := 0) -> AABB:
	var local := Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(radius, width, radius)), center)
	return batch.append_mesh(_cyl(sides), parent_xform * local, finish, joint_idx)


func _add_spool(batch: MeshBatch, center: Vector3, bottom: float, top: float, height: float, finish: StandardMaterial3D, sides := 10, xform_extra := Transform3D.IDENTITY, joint_idx := 0) -> AABB:
	var mesh: Mesh
	if is_equal_approx(bottom, top):
		mesh = _cyl(sides)
		var local := Transform3D(Basis.from_scale(Vector3(bottom, height, bottom)), center)
		return batch.append_mesh(mesh, xform_extra * local, finish, joint_idx)
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = bottom
	cyl.top_radius = top
	cyl.height = height
	cyl.radial_segments = sides
	cyl.rings = 0
	return batch.append_mesh(cyl, xform_extra * Transform3D(Basis.IDENTITY, center), finish, joint_idx)


func _add_rail(batch: MeshBatch, a: Vector3, b: Vector3, width: float, finish: StandardMaterial3D, parent_xform := Transform3D.IDENTITY, joint_idx := 0) -> AABB:
	var basis := Basis(Quaternion(Vector3.UP, (b - a).normalized())) * Basis.from_scale(Vector3(width, a.distance_to(b), width))
	return batch.append_mesh(_box_unit, parent_xform * Transform3D(basis, (a + b) * 0.5), finish, joint_idx)


func _add_shell(batch: MeshBatch, finish: StandardMaterial3D, profiles: Array[Vector4], chamfer: float) -> void:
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
	for index: int in [0, rings.size() - 1]:
		var ring := rings[index]
		var outward := Vector3.FORWARD if index == 0 else Vector3.BACK
		for edge: int in 3:
			PARTS.add_quad(surface, ring[edge], ring[edge + 1], ring[6 - edge], ring[7 - edge], outward)
	batch.append_mesh(surface.commit(), Transform3D.IDENTITY, finish)


func _wheel(title: String, radius: float, z: float) -> Node3D:
	var wheel := _joint(model, title, Vector3(0, radius, z))
	var batch := MeshBatch.new()
	_add_axial_cyl(batch, Vector3.ZERO, radius, 0.145, _trim, 16)
	_add_axial_cyl(batch, Vector3.ZERO, radius * 0.71, 0.15, _steel, 16)
	_add_axial_cyl(batch, Vector3.ZERO, radius * 0.61, 0.156, _pants, 14)
	for spoke in 5:
		var angle := TAU * spoke / 5.0
		_add_box(batch, Vector3(0, 0.08, 0).rotated(Vector3.RIGHT, angle), Vector3(0.164, 0.16, 0.03), _steel, Basis(Vector3.RIGHT, angle))
	_add_axial_cyl(batch, Vector3.ZERO, 0.06, 0.184, _trim, 10)
	_add_axial_cyl(batch, Vector3.ZERO, 0.032, 0.2, _steel, 8)
	batch.commit(wheel, "WheelMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	return wheel


func _fairing() -> void:
	shell = _joint(body, "Shell", Vector3.ZERO)
	var batch := MeshBatch.new()
	_add_shell(batch, accent, [
		Vector4(-0.98, 0.18, 0.54, 0.67), Vector4(-0.77, 0.29, 0.48, 0.71),
		Vector4(-0.48, 0.3, 0.35, 0.74), Vector4(-0.18, 0.26, 0.2, 0.71),
		Vector4(-0.045, 0.21, 0.18, 0.58), Vector4(0.045, 0.2, 0.18, 0.25),
	], 0.038)
	_add_shell(batch, _white, [
		Vector4(-0.989, 0.176, 0.58, 0.659), Vector4(-0.77, 0.295, 0.57, 0.69),
		Vector4(-0.48, 0.306, 0.475, 0.65), Vector4(-0.18, 0.266, 0.35, 0.48),
		Vector4(-0.046, 0.215, 0.27, 0.345),
	], 0.024)
	_add_shell(batch, _pants, [
		Vector4(-0.565, 0.18, 0.71, 0.82), Vector4(-0.4, 0.23, 0.7, 0.82),
		Vector4(-0.13, 0.18, 0.685, 0.79), Vector4(-0.024, 0.15, 0.65, 0.745),
	], 0.04)
	_add_shell(batch, accent, [
		Vector4(-0.13, 0.245, 0.14, 0.23), Vector4(0.36, 0.24, 0.14, 0.225),
		Vector4(0.52, 0.23, 0.21, 0.36), Vector4(0.56, 0.21, 0.32, 0.49),
	], 0.026)
	_joint(shell, "Footboard", Vector3(0, 0.233, 0.202))
	_add_box(batch, Vector3(0, 0.233, 0.202), Vector3(0.458, 0.035, 0.445), _trim)
	_add_shell(batch, _white, [
		Vector4(0.408, 0.218, 0.27, 0.46), Vector4(0.46, 0.247, 0.24, 0.96),
		Vector4(0.555, 0.27, 0.295, 1.056), Vector4(0.687, 0.257, 0.604, 1.025),
		Vector4(0.79, 0.137, 0.705, 0.922),
	], 0.047)
	_add_shell(batch, accent, [
		Vector4(0.485, 0.09, 0.9, 1.08), Vector4(0.577, 0.203, 0.6, 1.077),
		Vector4(0.695, 0.213, 0.584, 1.033), Vector4(0.807, 0.125, 0.682, 0.925),
		Vector4(0.847, 0.057, 0.78, 0.888),
	], 0.035)
	_add_shell(batch, _white, [
		Vector4(0.526, 0.101, 0.527, 0.575), Vector4(0.737, 0.136, 0.539, 0.605),
		Vector4(0.912, 0.128, 0.467, 0.55), Vector4(0.984, 0.08, 0.424, 0.477),
	], 0.021)
	_add_shell(batch, accent, [
		Vector4(-1.101, 0.163, 0.42, 0.614), Vector4(-0.995, 0.238, 0.466, 0.661),
		Vector4(-0.776, 0.28, 0.482, 0.684),
	], 0.042)
	_add_shell(batch, _white, [
		Vector4(-1.108, 0.163, 0.513, 0.59), Vector4(-0.995, 0.244, 0.527, 0.651),
		Vector4(-0.771, 0.294, 0.569, 0.69),
	], 0.022)
	var tail := _piece(shell, Vector3(0, 0.604, -1.108), Vector3(0.214, 0.071, 0.042), brake)
	tail.name = "BrakeLight"
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(batch, Vector3(0, 0.375, -1.046), Vector3(0.174, 0.19, 0.035), _trim, Basis(Vector3.RIGHT, -0.24))

	_handlebar = _joint(shell, "Handlebar", Vector3(0, 1.137, 0.528))
	var bar_batch := MeshBatch.new()
	_add_box(bar_batch, Vector3.ZERO, Vector3(0.55, 0.044, 0.053), _trim)
	_add_oval(bar_batch, Vector3.ZERO, Vector3(0.415, 0.205, 0.242), accent)
	_add_spool(bar_batch, Vector3.ZERO, 0.103, 0.098, 0.092, _white, 12, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.085)))
	_add_spool(bar_batch, Vector3.ZERO, 0.078, 0.076, 0.018, _headlight, 12, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.136)))
	for s: float in [-1.0, 1.0]:
		var side := RiderSide.new()
		side.sign = s
		_sides.append(side)
		var title := "Left" if s > 0 else "Right"
		_add_rail(batch, Vector3(s * 0.104, 0.268, 0.72), Vector3(s * 0.104, 0.69, 0.626), 0.053, _steel)
		_add_rail(batch, Vector3(s * 0.117, 0.26, -0.72), Vector3(s * 0.177, 0.308, -0.283), 0.105, _trim)
		_add_rail(batch, Vector3(s * 0.121, 0.29, -0.722), Vector3(s * 0.172, 0.62, -0.594), 0.048, _steel)
		_add_box(batch, Vector3(s * 0.21, 0.604, -1.048), Vector3(0.072, 0.063, 0.077), _amber)
		_add_box(batch, Vector3(s * 0.201, 0.801, 0.763), Vector3(0.063, 0.108, 0.044), _amber, Basis(Vector3.UP, s * 0.58))
		_add_rail(bar_batch, Vector3(s * 0.236, 0, 0), Vector3(s * 0.286, 0, -0.073), 0.045, _trim)
		side.grip = _joint(_handlebar, title + "Grip", Vector3(s * 0.338, 0, -0.073))
		_add_axial_cyl(bar_batch, Vector3.ZERO, 0.032, 0.155, _pants, 8, Transform3D(Basis.IDENTITY, side.grip.position))
		_add_rail(bar_batch, Vector3(s * 0.213, -0.01, 0), Vector3(s * 0.388, 0, 0.049), 0.015, _steel)
		_add_rail(bar_batch, Vector3(s * 0.212, 0, 0), Vector3(s * 0.418, 0.252, 0.019), 0.019, _trim)
		var mirror := _joint(_handlebar, title + "Mirror", Vector3(s * 0.445, 0.267, 0.019))
		mirror.rotation.y = -s * 0.22
		var mirror_xf := mirror.transform
		bar_batch.append_mesh(_sphere_small, mirror_xf * Transform3D(Basis.from_scale(Vector3(0.194, 0.126, 0.072)), Vector3.ZERO), _trim)
		bar_batch.append_mesh(_sphere_small, mirror_xf * Transform3D(Basis.from_scale(Vector3(0.153, 0.092, 0.032)), Vector3(0, 0, -0.026)), _reflection)
	batch.commit(shell, "ShellMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	bar_batch.commit(_handlebar, "HandlebarMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

	kickstand = _joint(body, "Kickstand", Vector3(0.185, 0.2, -0.045))
	var stand_batch := MeshBatch.new()
	_add_rail(stand_batch, Vector3.ZERO, Vector3(0.147, -0.187, -0.06), 0.038, _steel)
	_add_box(stand_batch, Vector3(0.147, -0.187, -0.06), Vector3(0.09, 0.026, 0.077), _trim)
	stand_batch.commit(kickstand, "KickstandMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	kickstand.rotation.x = -PI / 2.0


func _build_box() -> void:
	var rack := _joint(body, "RearRack", Vector3(0, 0.793, -0.79))
	var rack_batch := MeshBatch.new()
	_add_box(rack_batch, Vector3.ZERO, Vector3(0.693, 0.046, 0.614), _trim)
	for s: float in [-1.0, 1.0]:
		_add_rail(rack_batch, Vector3(s * 0.24, -0.185, 0.138), Vector3(s * 0.307, 0, -0.262), 0.042, _steel)
		_add_rail(rack_batch, Vector3(s * 0.274, -0.18, 0.265), Vector3(s * 0.307, 0, 0.26), 0.042, _steel)
	rack_batch.commit(rack, "RackMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	box = _joint(rack, "InsulatedBox", Vector3(0, 0.023, 0))
	var box_batch := MeshBatch.new()
	_add_box(box_batch, Vector3(0, 0.04, 0), Vector3(0.642, 0.08, 0.558), _uniform)
	for s: float in [-1.0, 1.0]:
		_add_box(box_batch, Vector3(s * 0.299, 0.276, 0), Vector3(0.044, 0.47, 0.556), _uniform)
		_add_box(box_batch, Vector3(0, 0.276, s * 0.256), Vector3(0.561, 0.47, 0.044), _uniform)
		var panel := _joint(box, "SidePanel", Vector3(s * 0.322, 0.27, 0))
		panel.rotation.y = s * PI / 2.0
		_add_box_art(box_batch, panel)
	var rear := _joint(box, "RearPanel", Vector3(0, 0.27, -0.28))
	rear.rotation.y = PI
	_add_box_art(box_batch, rear)
	box_batch.commit(box, "BoxMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

	lid = _joint(box, "Lid", Vector3(0, 0.51, 0.274))
	var lid_batch := MeshBatch.new()
	_add_box(lid_batch, Vector3(0, 0.013, -0.274), Vector3(0.659, 0.035, 0.58), _pants)
	_add_box(lid_batch, Vector3(0, 0.052, -0.274), Vector3(0.663, 0.057, 0.586), _uniform)
	_add_box(lid_batch, Vector3(0, 0.004, -0.579), Vector3(0.113, 0.065, 0.033), _trim)
	_add_box(lid_batch, Vector3(0, 0.082, -0.274), Vector3(0.293, 0.013, 0.048), _white)
	lid_batch.commit(lid, "LidMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _add_box_art(batch: MeshBatch, panel: Node3D) -> void:
	var icon := _joint(panel, "SteamWheel", Vector3(0, 0.033, 0.004))
	icon.scale = Vector3.ONE * 0.261
	batch.append_mesh(_badge, panel.transform * icon.transform, _white)
	for x: float in [-0.172, 0, 0.172]:
		var stripe_xf := panel.transform * Transform3D(Basis(Vector3.BACK, 0.45) * Basis.from_scale(Vector3(0.144, 0.045, 0.01)), Vector3(x, -0.174, 0))
		batch.append_mesh(_box_unit, stripe_xf, _white)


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


func _build_rider() -> void:
	rider = _joint(body, "Rider", SEAT)
	var batch := MeshBatch.new(true)
	_torso = _joint(rider, "Windbreaker", Vector3.ZERO)
	_joint_nodes.clear()
	_joint_nodes.append(_torso)

	_add_oval(batch, Vector3(0, -0.011, -0.02), Vector3(0.438, 0.211, 0.289), _pants, false, Basis.IDENTITY, 0)
	_add_spool(batch, Vector3(0, 0.235, 0), 0.201, 0.258, 0.456, _uniform, 12, Transform3D(Basis.from_scale(Vector3(1, 1, 0.638)), Vector3.ZERO), 0)
	_add_spool(batch, Vector3(0, 0.029, 0), 0.207, 0.213, 0.071, _pants, 12, Transform3D(Basis.from_scale(Vector3(1, 1, 0.648)), Vector3.ZERO), 0)
	_add_spool(batch, Vector3(0, 0.471, 0), 0.234, 0.112, 0.093, _uniform, 12, Transform3D(Basis.from_scale(Vector3(1, 1, 0.677)), Vector3.ZERO), 0)
	_add_spool(batch, Vector3(0, 0.537, 0), 0.102, 0.1, 0.115, _pants, 10, Transform3D.IDENTITY, 0)
	_add_box(batch, Vector3(0, 0.266, 0.152), Vector3(0.019, 0.398, 0.017), _white, Basis(Vector3.RIGHT, 0.081), 0)
	for s: float in [-1.0, 1.0]:
		_add_rail(batch, Vector3(0, 0.216, -0.156), Vector3(s * 0.185, 0.326, -0.108), 0.041, _white, Transform3D.IDENTITY, 0)

	var helmet := _joint(_torso, "Helmet", Vector3(0, 0.691, 0.012))
	helmet.rotation.x = -0.119
	var hxf := helmet.transform
	batch.append_mesh(_sphere_unit, hxf * Transform3D(Basis.from_scale(Vector3(0.449, 0.46, 0.473)), Vector3.ZERO), _uniform, 0)
	_add_spool(batch, Vector3.ZERO, 0.177, 0.212, 0.075, _white, 12, hxf * Transform3D(Basis.from_scale(Vector3(1, 1, 1.068)), Vector3(0, -0.107, 0)), 0)
	_add_spool(batch, Vector3(0, -0.155, 0), 0.154, 0.181, 0.046, _pants, 12, hxf, 0)
	batch.append_mesh(_sphere_unit, hxf * Transform3D(Basis.from_scale(Vector3(0.433, 0.245, 0.306)), Vector3(0, 0, 0.123)), _visor, 0)
	batch.append_mesh(_sphere_small, hxf * Transform3D(Basis.from_scale(Vector3(0.384, 0.066, 0.235)), Vector3(0, 0.052, 0.157)), _reflection, 0)
	batch.append_mesh(_sphere_small, hxf * Transform3D(Basis.from_scale(Vector3(0.326, 0.133, 0.184)), Vector3(0, -0.116, 0.165)), _uniform, 0)
	batch.append_mesh(_sphere_small, hxf * Transform3D(Basis.from_scale(Vector3(0.413, 0.049, 0.295)), Vector3(0, 0.113, 0.144)), _uniform, 0)

	for side in _sides:
		var s := side.sign
		var title := "Left" if s > 0 else "Right"
		_add_axial_cyl(batch, Vector3(0.211 * s, -0.023, 0.017), 0.058, 0.023, _pants, 8, hxf, 0)
		_add_axial_cyl(batch, Vector3(0.223 * s, -0.023, 0.017), 0.034, 0.017, _steel, 6, hxf, 0)
		_add_oval(batch, Vector3(s * 0.211, 0.436, 0), Vector3(0.18, 0.18, 0.179), _uniform, true, Basis.IDENTITY, 0)

		var sleeve_idx := _joint_nodes.size()
		side.sleeve = _joint(rider, title + "Sleeve", Vector3.ZERO)
		_joint_nodes.append(side.sleeve)
		_add_spool(batch, Vector3.ZERO, 0.081, 0.091, 1.0, _uniform, 10, Transform3D.IDENTITY, sleeve_idx)
		_add_spool(batch, Vector3.ZERO, 0.087, 0.088, 0.141, _white, 10, Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0, -0.248, 0)), sleeve_idx)
		var patch := _joint(side.sleeve, "SteamWheel", Vector3(0.091 * s, 0.117, 0))
		patch.rotation.y = s * PI / 2.0
		patch.scale = Vector3(0.121, 0.121 / 0.313, 0.121)
		batch.append_mesh(_badge, patch.transform, _white, sleeve_idx)

		var elbow_idx := _joint_nodes.size()
		side.elbow = _joint(rider, title + "Elbow", Vector3.ZERO)
		_joint_nodes.append(side.elbow)
		_add_oval(batch, Vector3.ZERO, Vector3.ONE * 0.16, _uniform, true, Basis.IDENTITY, elbow_idx)

		var forearm_idx := _joint_nodes.size()
		side.forearm = _joint(rider, title + "Forearm", Vector3.ZERO)
		_joint_nodes.append(side.forearm)
		_add_spool(batch, Vector3.ZERO, 0.058, 0.081, 1.0, _uniform, 10, Transform3D.IDENTITY, forearm_idx)
		_add_spool(batch, Vector3(0, -0.43, 0), 0.061, 0.065, 0.17, _pants, 10, Transform3D.IDENTITY, forearm_idx)

		var glove_idx := _joint_nodes.size()
		side.glove = _joint(rider, title + "Glove", Vector3.ZERO)
		_joint_nodes.append(side.glove)
		var palm_aabb := _add_oval(batch, Vector3.ZERO, Vector3(0.131, 0.122, 0.148), _pants, true, Basis.IDENTITY, glove_idx)
		var thumb_aabb := _add_oval(batch, Vector3(-s * 0.046, -0.018, 0.024), Vector3(0.066, 0.08, 0.079), _trim, true, Basis.IDENTITY, glove_idx)
		side.glove.set_meta(&"local_aabb", palm_aabb.merge(thumb_aabb))

		var thigh_idx := _joint_nodes.size()
		side.thigh = _joint(rider, title + "Thigh", Vector3.ZERO)
		_joint_nodes.append(side.thigh)
		_add_spool(batch, Vector3.ZERO, 0.092, 0.112, 1.0, _pants, 10, Transform3D.IDENTITY, thigh_idx)

		var shin_idx := _joint_nodes.size()
		side.shin = _joint(rider, title + "Shin", Vector3.ZERO)
		_joint_nodes.append(side.shin)
		_add_spool(batch, Vector3.ZERO, 0.065, 0.093, 1.0, _pants, 10, Transform3D.IDENTITY, shin_idx)

		var boot_idx := _joint_nodes.size()
		side.boot = _joint(rider, title + "Foot", Vector3.ZERO)
		_joint_nodes.append(side.boot)
		_add_box(batch, Vector3(0, 0.026, 0.048), Vector3(0.133, 0.046, 0.235), _steel, Basis.IDENTITY, boot_idx)
		_add_oval(batch, Vector3(0, 0.077, 0.049), Vector3(0.154, 0.129, 0.253), _pants, true, Basis.IDENTITY, boot_idx)

	_joint_transforms.resize(_joint_nodes.size())
	batch.commit(rider, "RiderMesh", _rider_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, 2.1, 1.8)))


func create_meal_bag(hand: Node3D) -> Node3D:
	assert(not is_instance_valid(bag))
	bag = _joint(hand, "MealBag", Vector3.ZERO)
	var kraft := PARTS.material(Color("e0a057"))
	var batch := MeshBatch.new()
	_add_box(batch, Vector3(0, -0.228, 0), Vector3(0.236, 0.292, 0.149), kraft)
	_add_box(batch, Vector3(0, -0.123, 0), Vector3(0.25, 0.076, 0.16), _cream)
	for s: float in [-1.0, 1.0]:
		_add_rail(batch, Vector3.ZERO, Vector3(s * 0.075, -0.092, 0), 0.018, _trim)
		_add_box(batch, Vector3(0, -0.159, s * 0.082), Vector3(0.053, 0.089, 0.012), _uniform)
	batch.commit(bag, "BagMesh", _scooter_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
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
	for i in _joint_nodes.size():
		_joint_transforms[i] = _joint_nodes[i].transform
	_rider_mat.set_shader_parameter(&"joints", _joint_transforms)


func set_ride_pose(speed_mps: float, delta: float) -> void:
	var steer := _front_wheel.rotation.y
	_handlebar.rotation.y = steer
	var planted := 1.0 - smoothstep(0.05, 0.97, absf(speed_mps))
	_foot_down = move_toward(_foot_down, planted, delta * 5.5)
	if steer == _last_ride_steer and _foot_down == _last_ride_foot and not handoff_active:
		return
	_last_ride_steer = steer
	_last_ride_foot = _foot_down
	_pose(1.0)


func begin_handoff(world: Node3D, door: Vector3, curb: Transform3D, pickup: bool, hand: Node3D, meal: Node3D) -> void:
	if handoff_active:
		return
	assert(meal == bag and bag.get_parent() == (hand if pickup else box))
	handoff_active = true
	_last_ride_steer = INF
	_last_ride_foot = INF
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
	_last_ride_steer = INF
	_last_ride_foot = INF
	_foot_down = 1.0
	set_ride_pose(0, 0)
