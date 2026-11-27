extends Node3D

const CAB_EYE := Vector3(-0.62, 2.82, -3.92)
const OBSERVATION_EYE := Vector3(-0.62, 2.82, 4.86)
const COACH_OFFSET := -12.0
const SERVICE_DOOR_SILL := Vector3(1.38, 0.99, -5.03)
const WHEEL_RADIUS := 0.43
const FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const PETROL := Color("235a56")
const IVORY := Color("f4e8c9")
const CORAL := Color("c4543d")
const GOLD := Color("d7ae57")
const INK := Color("203638")
const STEEL := Color("91a29b")
const DARK := Color("303c3c")
const GLASS := Color(0.36, 0.61, 0.65, 0.16)
const RATE := 22050

var locomotive: Node3D
var coach: Node3D
var door_sill: Marker3D
var _service_door: Node3D
var bogies: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _coupler: MeshInstance3D
var locomotive_paint: StandardMaterial3D
var _material: StandardMaterial3D
var _glass_material: StandardMaterial3D
var _glow_material: StandardMaterial3D
var _source_meshes: Dictionary[int, Array] = {}
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _diesel: AudioStreamPlayer
var _joints: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _points: AudioStreamPlayer
var _last_position := Vector3.ZERO
var _posed := false
var _wheel_angle := 0.0


func build() -> void:
	build_locomotive()
	coach = Node3D.new()
	coach.name = "ObservationCoach"
	add_child(coach)
	_build_coach()
	for offset: float in [COACH_OFFSET - 3.45, COACH_OFFSET + 3.45]:
		_add_bogie(offset)
	_coupler = MeshInstance3D.new()
	_coupler.name = "ArticulatedCoupler"
	var coupler_mesh := BoxMesh.new()
	coupler_mesh.size = Vector3.ONE
	_coupler.mesh = coupler_mesh
	var coupler_material := StandardMaterial3D.new()
	coupler_material.albedo_color = DARK
	_coupler.material_override = coupler_material
	add_child(_coupler)
	_diesel = _audio(_render_sound(0, 2.0, true), -80.0)
	_joints = _audio(_render_sound(1, 1.0, true), -80.0)
	_horn = _audio(render_horn(), -8.0)
	_points = _audio(_render_sound(3, 0.32, false), -9.0)
	_horn.max_polyphony = 2
	_points.max_polyphony = 2
	_diesel.play()
	_joints.play()


func build_locomotive() -> void:
	assert(locomotive == null)
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.65
	_glass_material = StandardMaterial3D.new()
	_glass_material.vertex_color_use_as_albedo = true
	_glass_material.vertex_color_is_srgb = true
	_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_material.roughness = 0.18
	_glass_material.metallic = 0.2
	_glow_material = StandardMaterial3D.new()
	_glow_material.albedo_color = Color("fff3c4")
	_glow_material.emission_enabled = true
	_glow_material.emission = Color("ffe6a0")
	_glow_material.emission_energy_multiplier = 0.55
	locomotive = Node3D.new()
	locomotive.name = "AlderValeDiesel27"
	add_child(locomotive)
	locomotive_paint = StandardMaterial3D.new()
	locomotive_paint.albedo_color = PETROL
	locomotive_paint.roughness = 0.65
	_build_locomotive()
	_add_bogie(-3.5)
	_add_bogie(3.5)


func _add_bogie(z: float) -> void:
	var bogie := Node3D.new()
	bogie.name = "Bogie%d" % bogies.size()
	bogie.position.z = z
	add_child(bogie)
	bogies.append(bogie)
	_build_bogie(bogie)


func set_wheel_angle(angle: float) -> void:
	for wheel: Node3D in _wheels:
		wheel.rotation.x = angle


func update_pose(network) -> void:
	var front: Transform3D = network.pose_at(3.5)
	var rear: Transform3D = network.pose_at(-3.5)
	var centre: Transform3D = network.pose_at()
	locomotive.global_transform = Transform3D(Basis.looking_at(front.origin - rear.origin, Vector3.UP), centre.origin)
	front = network.pose_at(COACH_OFFSET + 3.45)
	rear = network.pose_at(COACH_OFFSET - 3.45)
	centre = network.pose_at(COACH_OFFSET)
	coach.global_transform = Transform3D(Basis.looking_at(front.origin - rear.origin, Vector3.UP), centre.origin)
	var offsets := [3.5, -3.5, COACH_OFFSET + 3.45, COACH_OFFSET - 3.45]
	for index in bogies.size():
		bogies[index].global_transform = network.pose_at(offsets[index])
	var current_position := locomotive.global_position
	if _posed:
		var displacement := current_position - _last_position
		_wheel_angle = fposmod(_wheel_angle - displacement.dot(-locomotive.global_basis.z) / WHEEL_RADIUS, TAU)
	_last_position = current_position
	_posed = true
	set_wheel_angle(_wheel_angle)
	var from := locomotive.global_transform * Vector3(0, 0.81, 5.68)
	var to := coach.global_transform * Vector3(0, 0.81, -5.68)
	var connection := to - from
	_coupler.global_transform = Transform3D(Basis.looking_at(connection, Vector3.UP) * Basis.from_scale(Vector3(0.16, 0.16, connection.length())), (from + to) * 0.5)


func update_audio(speed_mps: float, running: bool) -> void:
	var speed := absf(speed_mps)
	var amount := 1.0 - exp(-9.0 * get_process_delta_time())
	_diesel.volume_db = lerpf(_diesel.volume_db, -25.0 + minf(speed * 0.4, 6.0) if running else -80.0, amount)
	_diesel.pitch_scale = 0.85 + minf(speed / 65.0, 0.45)
	_joints.volume_db = lerpf(_joints.volume_db, -34.0 + minf(speed * 0.65, 13.0) if running and speed > 0.12 else -80.0, amount)
	_joints.pitch_scale = clampf(speed / 8.0, 0.25, 3.0)
	if not running:
		_horn.stop()
		_points.stop()


func ring_horn() -> void:
	_horn.play()


func clack_points() -> void:
	_points.play()


func _build_locomotive() -> void:
	_hull([
		Vector4(-5.75, 0.84, 0.99, 1.65), Vector4(-5.35, 1.18, 0.99, 1.97),
		Vector4(-4.68, 1.31, 0.99, 2.12), Vector4(4.85, 1.31, 0.99, 2.12),
		Vector4(5.67, 1.17, 0.99, 1.97)
	], Color.WHITE)
	_hull([Vector4(-1.76, 1.23, 2.1, 3.28), Vector4(4.83, 1.23, 2.1, 3.28), Vector4(5.44, 1.07, 2.1, 3.04)], Color.WHITE)
	_finish(locomotive, "DieselPaint", locomotive_paint)
	_part(0, INK, Vector3(0, 0.96, 0), Vector3(2.22, 0.22, 10.85))
	_part(0, DARK, Vector3(0, 0.73, 0.1), Vector3(1.55, 0.36, 6.2))
	_hull([Vector4(-4.63, 1.33, 3.23, 3.55), Vector4(-4.38, 1.38, 3.23, 3.67), Vector4(-1.72, 1.38, 3.23, 3.67)], IVORY)
	_part(0, IVORY, Vector3(0, 2.19, -3.2), Vector3(2.62, 0.27, 2.99))
	for side: float in [-1.0, 1.0]:
		_part(0, CORAL, Vector3(side * 1.316, 1.72, 0.14), Vector3(0.022, 0.15, 9.95))
		_part(0, GOLD, Vector3(side * 1.33, 1.83, 0.14), Vector3(0.024, 0.036, 9.95))
		_part(0, GOLD, Vector3(side * 1.33, 1.6, 0.14), Vector3(0.024, 0.035, 9.95))
		for z: float in [-4.56, -1.82]:
			_part(0, IVORY, Vector3(side * 1.22, 2.79, z), Vector3(0.14, 1.02, 0.15))
		_part(0, IVORY, Vector3(side * 1.24, 3.23, -3.2), Vector3(0.12, 0.11, 2.7))
		_part(0, IVORY, Vector3(side * 1.245, 2.76, -2.32), Vector3(0.12, 0.93, 0.09))
		_part(0, STEEL, Vector3(side * 1.34, 2.16, -2.08), Vector3(0.06, 0.055, 0.23))
		_part(0, INK, Vector3(side * 1.244, 2.68, 2.9), Vector3(0.035, 0.84, 2.65))
		for slat in 13:
			_part(0, STEEL, Vector3(side * 1.268, 2.33 + slat * 0.055, 2.9), Vector3(0.022, 0.018, 2.53))
		for z: float in [-1.2, -0.38, 0.44]:
			_part(0, DARK, Vector3(side * 1.246, 2.68, z), Vector3(0.037, 0.45, 0.42))
			for slat in 4:
				_part(0, STEEL, Vector3(side * 1.27, 2.51 + slat * 0.1, z), Vector3(0.025, 0.023, 0.35))
		_part(0, STEEL, Vector3(side * 1.38, 1.04, -2.44), Vector3(0.36, 0.09, 1.05))
		_part(0, DARK, Vector3(side * 1.38, 0.75, -2.44), Vector3(0.36, 0.09, 1.05))
		_part(0, GOLD, Vector3(side * 1.332, 1.39, -0.75), Vector3(0.018, 0.025, 1.38))
		_part(0, GOLD, Vector3(side * 1.332, 1.33, -0.75), Vector3(0.018, 0.025, 1.03))
		_part(0, GOLD, Vector3(side * 1.332, 1.27, -0.75), Vector3(0.018, 0.025, 0.66))
		_part(1, STEEL, Vector3(side * 0.75, 1.46, -5.65), Vector3(0.39, 0.15, 0.39), Basis(Vector3.RIGHT, PI * 0.5))
		_part(0, INK, Vector3(side * 0.79, 2.75, -2.06), Vector3(0.54, 0.85, 0.26))
		_part(0, CORAL, Vector3(side * 0.79, 2.25, -2.15), Vector3(0.56, 0.12, 0.55))
	_part(0, IVORY, Vector3(0, 2.76, -4.56), Vector3(0.085, 1.0, 0.09))
	_part(0, INK, Vector3(0, 2.285, -4.39), Vector3(2.18, 0.16, 0.58))
	_part(0, DARK, Vector3(-0.62, 2.4, -4.17), Vector3(0.76, 0.13, 0.4), Basis(Vector3.RIGHT, -0.12))
	for x: float in [-0.82, -0.48]:
		_part(1, STEEL, Vector3(x, 2.46, -4.07), Vector3(0.21, 0.025, 0.21), Basis(Vector3.RIGHT, PI * 0.5))
		_part(1, IVORY, Vector3(x, 2.46, -4.051), Vector3(0.16, 0.03, 0.16), Basis(Vector3.RIGHT, PI * 0.5))
		_part(0, CORAL, Vector3(x, 2.48, -4.028), Vector3(0.015, 0.065, 0.012), Basis(Vector3.FORWARD, -0.6))
	_part(1, INK, Vector3(0.2, 2.47, -4.2), Vector3(0.08, 0.3, 0.08), Basis(Vector3.RIGHT, 0.45))
	_part(1, CORAL, Vector3(0.2, 2.61, -4.26), Vector3(0.13, 0.09, 0.13))
	_part(0, DARK, Vector3(0, 0.62, -5.67), Vector3(2.27, 0.45, 0.36), Basis(Vector3.RIGHT, -0.16))
	_part(0, CORAL, Vector3(0, 0.93, -5.81), Vector3(1.95, 0.12, 0.16))
	_part(0, DARK, Vector3(0, 0.93, 5.68), Vector3(2.22, 0.18, 0.19))
	_part(0, INK, Vector3(0, 1.32, 5.65), Vector3(0.73, 0.58, 0.08))
	for x: float in [-0.62, 0.62]:
		_part(1, DARK, Vector3(x, 3.45, 1.2), Vector3(0.53, 0.1, 0.53))
	_part(1, INK, Vector3(0.36, 3.51, 3.55), Vector3(0.25, 0.46, 0.25))
	for x: float in [-0.35, 0.35]:
		_part(1, GOLD, Vector3(x, 3.72, -2.5), Vector3(0.19, 0.6, 0.19), Basis(Vector3.RIGHT, PI * 0.5))
	_finish(locomotive, "DieselBody", _material)
	for side: float in [-1.0, 1.0]:
		_part(0, GLASS, Vector3(side * 1.235, 2.77, -3.18), Vector3(0.018, 0.82, 2.52))
	_part(0, GLASS, Vector3(0, 2.78, -4.555), Vector3(2.3, 0.84, 0.018))
	_finish(locomotive, "CabGlass", _glass_material)
	for side: float in [-1.0, 1.0]:
		_part(1, IVORY, Vector3(side * 0.75, 1.46, -5.743), Vector3(0.29, 0.025, 0.29), Basis(Vector3.RIGHT, PI * 0.5))
	_finish(locomotive, "Headlamps", _glow_material)
	for side: float in [-1.0, 1.0]:
		_letter(locomotive, "27", Vector3(side * 1.334, 1.35, -0.75), side * PI * 0.5, 0.0065, IVORY)
		_letter(locomotive, "ALDER VALE", Vector3(side * 1.277, 2.67, 0.43), side * PI * 0.5, 0.00275, IVORY)
	_letter(locomotive, "27", Vector3(0, 1.77, -5.606), PI, 0.0034, IVORY)


func set_doors_open(opened: bool) -> void:
	_service_door.position.z = SERVICE_DOOR_SILL.z + (0.88 if opened else 0.0)


func _build_coach() -> void:
	_part(0, DARK, Vector3(0, 0.93, 0), Vector3(2.25, 0.28, 10.9))
	_part(0, INK, Vector3(0, 0.73, 0), Vector3(1.42, 0.36, 6.05))
	_hull([Vector4(-5.67, 1.17, 1.08, 2.3), Vector4(-5.18, 1.31, 1.08, 2.3), Vector4(4.75, 1.31, 1.08, 2.3), Vector4(5.5, 1.10, 1.08, 2.3)], IVORY)
	_hull([Vector4(-5.67, 1.18, 3.13, 3.39), Vector4(-5.1, 1.36, 3.13, 3.58), Vector4(4.75, 1.36, 3.13, 3.58), Vector4(5.5, 1.1, 3.13, 3.39)], PETROL)
	for side: float in [-1.0, 1.0]:
		var trim_start := -4.62 if side > 0.0 else -5.0
		var trim_length := 4.7 - trim_start
		var trim_center := (4.7 + trim_start) * 0.5
		_part(0, PETROL, Vector3(side * 1.316, 1.49, trim_center), Vector3(0.024, 0.42, trim_length))
		_part(0, CORAL, Vector3(side * 1.331, 1.75, trim_center), Vector3(0.024, 0.13, trim_length))
		_part(0, GOLD, Vector3(side * 1.34, 1.85, trim_center), Vector3(0.024, 0.035, trim_length))
		_part(0, IVORY, Vector3(side * 1.27, 3.13, -0.15), Vector3(0.1, 0.1, 10.0))
		for index in 8:
			var z := -4.7 + index * 1.33
			if side > 0.0 and index == 0:
				z = -4.57
			_part(0, IVORY, Vector3(side * 1.27, 2.71, z), Vector3(0.095, 0.91, 0.11))
		for index in 7:
			var z := -4.04 + index * 1.33
			_part(0, PETROL, Vector3(side * 0.67, 1.84, z + 0.46), Vector3(0.68, 0.16, 0.6))
			_part(0, CORAL, Vector3(side * 0.67, 2.13, z + 0.69), Vector3(0.68, 0.54, 0.13))
			_part(1, GOLD, Vector3(side * 0.97, 2.02, z + 0.39), Vector3(0.035, 0.3, 0.035))
		for end_z: float in [-5.24, 5.1]:
			var z := -5.52 if side > 0.0 and end_z < 0.0 else end_z
			_part(0, IVORY, Vector3(side * 1.16, 2.72, z), Vector3(0.15, 0.9, 0.15))
		_part(0, STEEL, Vector3(side * 1.38, 0.99, -5.03), Vector3(0.35, 0.09, 0.7))
	_part(0, IVORY, Vector3(0, 2.7, -5.48), Vector3(0.14, 0.89, 0.12))
	_part(0, IVORY, Vector3(0, 2.7, 5.47), Vector3(0.14, 0.89, 0.12))
	_part(0, PETROL, Vector3(0, 2.22, 5.51), Vector3(2.14, 0.1, 0.08))
	_part(0, INK, Vector3(0, 1.28, -5.66), Vector3(0.74, 0.57, 0.07))
	_part(0, GOLD, Vector3(0, 1.4, 5.55), Vector3(0.58, 0.13, 0.03))
	for side: float in [-1.0, 1.0]:
		_part(0, CORAL, Vector3(side * 0.91, 1.93, 5.48), Vector3(0.13, 0.16, 0.09))
	_finish(coach, "CoachBody", _material)
	for side: float in [-1.0, 1.0]:
		var glass_start := -4.62 if side > 0.0 else -5.055
		_part(0, GLASS, Vector3(side * 1.274, 2.72, (4.775 + glass_start) * 0.5), Vector3(0.015, 0.79, 4.775 - glass_start))
	_part(0, GLASS, Vector3(0, 2.72, 5.475), Vector3(2.13, 0.79, 0.015))
	_part(0, GLASS, Vector3(0, 2.72, -5.48), Vector3(2.13, 0.79, 0.015))
	_finish(coach, "PanoramicGlazing", _glass_material)
	door_sill = Marker3D.new()
	door_sill.name = "DoorSill"
	door_sill.position = SERVICE_DOOR_SILL
	coach.add_child(door_sill)
	_part(0, INK, SERVICE_DOOR_SILL + Vector3(-0.025, 0.975, 0), Vector3(0.035, 1.95, 0.82))
	_part(0, GOLD, SERVICE_DOOR_SILL + Vector3(0.025, 1.98, 0), Vector3(0.06, 0.06, 0.94))
	_finish(coach, "ServiceDoorOpening", _material)
	_service_door = Node3D.new()
	_service_door.name = "ServiceDoorPanel"
	_service_door.position = SERVICE_DOOR_SILL
	coach.add_child(_service_door)
	_part(0, PETROL, Vector3(0.04, 0.975, 0), Vector3(0.055, 1.95, 0.82))
	_part(0, IVORY, Vector3(0.071, 1.45, 0), Vector3(0.012, 0.79, 0.62))
	_part(0, GLASS.darkened(0.3), Vector3(0.08, 1.45, 0), Vector3(0.014, 0.67, 0.5))
	_part(0, CORAL, Vector3(0.075, 0.76, 0), Vector3(0.018, 0.13, 0.82))
	_part(0, GOLD, Vector3(0.08, 0.86, 0), Vector3(0.018, 0.035, 0.82))
	_part(0, STEEL, Vector3(0.10, 1.01, -0.28), Vector3(0.05, 0.18, 0.035))
	_finish(_service_door, "SlidingDoor", _material)
	for side: float in [-1.0, 1.0]:
		_letter(coach, "ALDER VALE RAILWAY", Vector3(side * 1.335, 1.49, 0), side * PI * 0.5, 0.0031, IVORY)
	_letter(coach, "OBSERVATION", Vector3(0, 1.94, 5.56), 0.0, 0.0028, PETROL)


func _build_bogie(bogie: Node3D) -> void:
	_part(0, DARK, Vector3(0, 0.57, 0), Vector3(1.57, 0.26, 2.12))
	for side: float in [-1.0, 1.0]:
		_part(0, INK, Vector3(side * 0.86, 0.58, 0), Vector3(0.12, 0.2, 2.08))
		for z: float in [-0.7, 0.7]:
			_part(0, STEEL, Vector3(side * 0.91, 0.46, z), Vector3(0.2, 0.22, 0.28))
		for z: float in [-0.4, 0, 0.4]:
			_part(1, DARK, Vector3(side * 0.84, 0.77, z), Vector3(0.2, 0.3, 0.2))
	_finish(bogie, "BogieFrame", _material)
	for z: float in [-0.7, 0.7]:
		var axle := Node3D.new()
		axle.name = "Wheelset"
		axle.position = Vector3(0, WHEEL_RADIUS, z)
		bogie.add_child(axle)
		_wheels.append(axle)
		_part(1, STEEL, Vector3.ZERO, Vector3(0.18, 1.62, 0.18), Basis(Vector3.FORWARD, PI * 0.5))
		for side: float in [-1.0, 1.0]:
			_part(1, STEEL, Vector3(side * 0.7175, 0, 0), Vector3(WHEEL_RADIUS * 2.0, 0.135, WHEEL_RADIUS * 2.0), Basis(Vector3.FORWARD, PI * 0.5))
			_part(1, INK, Vector3(side * 0.801, 0, 0), Vector3(0.62, 0.04, 0.62), Basis(Vector3.FORWARD, PI * 0.5))
			_part(0, STEEL, Vector3(side * 0.827, 0.12, 0), Vector3(0.02, 0.24, 0.08))
		_finish(axle, "SteelWheels", _material)


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	if not _source_meshes.has(kind):
		var primitive: PrimitiveMesh
		if kind == 0:
			primitive = BoxMesh.new()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 16
			cylinder.rings = 0
			cylinder.height = 1.0
			cylinder.top_radius = 0.5
			cylinder.bottom_radius = 0.5
			primitive = cylinder
		_source_meshes[kind] = primitive.get_mesh_arrays()
	var source: Array = _source_meshes[kind]
	var transform := Transform3D(orientation * Basis.from_scale(size), center)
	var normal_basis := transform.basis.inverse().transposed()
	var source_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var start := _vertices.size()
	for index in source_vertices.size():
		_vertices.append(transform * source_vertices[index])
		_normals.append((normal_basis * source_normals[index]).normalized())
		_colors.append(tint)
	var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for index in source_indices:
		_indices.append(start + index)


func _hull(profiles: Array[Vector4], tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for p: Vector4 in profiles:
		var bevel := minf(0.18, (p.w - p.z) * 0.35)
		rings.append(PackedVector3Array([
			Vector3(-p.y + 0.1, p.z, p.x), Vector3(-p.y, p.z + 0.1, p.x),
			Vector3(-p.y, p.w - bevel, p.x), Vector3(-p.y + bevel, p.w, p.x),
			Vector3(p.y - bevel, p.w, p.x), Vector3(p.y, p.w - bevel, p.x),
			Vector3(p.y, p.z + 0.1, p.x), Vector3(p.y - 0.1, p.z, p.x)
		]))
	for index in range(1, rings.size()):
		for face in 8:
			var next := (face + 1) % 8
			_quad(rings[index - 1][face], rings[index - 1][next], rings[index][next], rings[index][face], tint)
	for index in [0, rings.size() - 1]:
		var ring := rings[index]
		for point in range(1, 7):
			if index == 0:
				_triangle(ring[0], ring[point + 1], ring[point], tint)
			else:
				_triangle(ring[0], ring[point], ring[point + 1], tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(a, b, c, tint)
	_triangle(a, c, d, tint)


func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var offset := _vertices.size()
	_vertices.append_array(PackedVector3Array([a, b, c]))
	_normals.append_array(PackedVector3Array([normal, normal, normal]))
	_colors.append_array(PackedColorArray([tint, tint, tint]))
	_indices.append_array(PackedInt32Array([offset, offset + 1, offset + 2]))


func _finish(parent: Node3D, title: String, material: Material) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh
	instance.material_override = material
	if material == _glass_material:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()


func _letter(parent: Node3D, text: String, center: Vector3, yaw: float, pixel_size: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = FONT
	label.font_size = 64
	label.pixel_size = pixel_size
	label.modulate = tint
	label.outline_size = 0
	label.position = center
	label.rotation.y = yaw
	parent.add_child(label)


func _audio(stream: AudioStreamWAV, gain: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = gain
	add_child(player)
	return player


static func render_horn() -> AudioStreamWAV:
	return _render_sound(2, 1.65, false)


static func _render_sound(kind: int, duration: float, looping: bool) -> AudioStreamWAV:
	var random := RandomNumberGenerator.new()
	random.seed = 2700 + kind
	var count := roundi(duration * RATE)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var filtered := 0.0
	for index in count:
		var t := float(index) / RATE
		var noise := random.randf_range(-1.0, 1.0)
		filtered = lerpf(filtered, noise, 0.16)
		var value := 0.0
		match kind:
			0:
				var firing := 0.64 + 0.36 * pow(0.5 + 0.5 * sin(TAU * t * 12.0), 4.0)
				value = (sin(TAU * t * 48.0) * 0.38 + sin(TAU * t * 96.0) * 0.1 + filtered * 0.15) * firing
			1:
				for strike: float in [0.03, 0.09, 0.53, 0.59]:
					var age := t - strike
					if age >= 0.0 and age < 0.16:
						value += (noise * 0.42 + sin(TAU * age * 170.0) * 0.5 + sin(TAU * age * 680.0) * 0.12) * exp(-age * 43.0)
			2:
				var envelope := minf(t / 0.11, 1.0) * minf((duration - t) / 0.31, 1.0)
				var breath := 1.0 + sin(TAU * t * 5.0) * 0.018
				for frequency: float in [277.18, 349.23, 415.3]:
					var phase := TAU * frequency * t + 0.015 * sin(TAU * t * 4.0)
					value += (sin(phase) + sin(phase * 2.0) * 0.3 + sin(phase * 3.0) * 0.09) * envelope * breath * 0.21
				value += filtered * envelope * 0.04
			3:
				for strike: float in [0.0, 0.09, 0.19]:
					var age := t - strike
					if age >= 0.0:
						value += (noise * 0.45 + sin(TAU * age * 240.0) * 0.45 + sin(TAU * age * 1170.0) * 0.11) * exp(-age * 39.0)
		var seam := minf(t / 0.003, 1.0) * minf((duration - t) / 0.003, 1.0)
		samples.encode_s16(index * 2, roundi(clampf(value * seam, -0.95, 0.95) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream


func _exit_tree() -> void:
	if _diesel == null:
		return
	for player: AudioStreamPlayer in [_diesel, _joints, _horn, _points]:
		player.stop()
		player.stream = null
