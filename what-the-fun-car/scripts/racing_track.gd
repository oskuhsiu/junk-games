class_name RacingTrack
extends Node3D

const CourseScenery = preload("res://scripts/course_scenery.gd")
const RailCrossing := preload("res://scripts/rail_crossing.gd")
const Asphalt = preload("res://scripts/course_asphalt.gdshader")

var course_index: int = 0
var reversed := false
var curve: Curve3D
var track_length: float
var road_width: float = 14.0
var checkpoint_offsets: PackedFloat32Array

var _materials: Dictionary = {}
var road_props: Array[RigidBody3D] = []
var _crossing_rail: Array[GeometryInstance3D] = []
var _prop_starts: Array[Transform3D] = []


func _ready() -> void:
	_build_curve()
	_build_ground()
	_build_road()
	_build_start()
	_build_cones()
	CourseScenery.new().build(self)


func sample_transform(distance: float) -> Transform3D:
	var frame := _local_transform(-distance if reversed else distance)
	if reversed:
		frame = frame.rotated_local(Vector3.UP, PI)
	return global_transform * frame


func _local_transform(distance: float) -> Transform3D:
	var offset := fposmod(distance, track_length)
	var position := curve.sample_baked(offset, true)
	var tangent := curve.sample_baked(fposmod(offset + 0.5, track_length), true) - curve.sample_baked(fposmod(offset - 0.5, track_length), true)
	return Transform3D(Basis.looking_at(tangent.normalized(), Vector3.UP), position)


func get_spawn_transform() -> Transform3D:
	var spawn := sample_transform(0.0)
	spawn.origin.y += 0.75
	return spawn


func progress_at(position: Vector3) -> float:
	var offset := curve.get_closest_offset(to_local(position))
	return fposmod(-offset if reversed else offset, track_length)


func _build_curve() -> void:
	var points: Array[Vector3] = [
		Vector3(110, 0, 100), Vector3(-100, 0, 100), Vector3(-160, 0, 80),
		Vector3(-180, 0, 30), Vector3(-170, 0, -35), Vector3(-130, 0, -75),
		Vector3(-75, 0, -85), Vector3(-20, 0, -60), Vector3(30, 0, -80),
		Vector3(75, 0, -55), Vector3(85, 0, -10), Vector3(45, 0, 5),
		Vector3(10, 0, -5), Vector3(-25, 0, 10), Vector3(-40, 0, 40),
		Vector3(10, 0, 50), Vector3(80, 0, 40), Vector3(145, 0, 20),
		Vector3(180, 0, 45), Vector3(180, 0, 80), Vector3(150, 0, 100)
	]
	if course_index == 0:
		for index in range(points.size()):
			points[index] *= Vector3(0.88, 1.0, 0.9)
	else:
		points = [
			Vector3(-75, 0, 94), Vector3(66, 0, 94), Vector3(139, 0, 69),
			Vector3(168, 0, 15), Vector3(158, 0, -25), Vector3(125, 0, -67),
			Vector3(69, 0, -102), Vector3(-47, 0, -107), Vector3(-90, 0, -91),
			Vector3(-101, 0, -63), Vector3(-84, 0, -45), Vector3(-44, 0, -50),
			Vector3(1, 0, -53), Vector3(30, 0, -31), Vector3(18, 0, 0),
			Vector3(-50, 0, 9), Vector3(-137, 0, 9), Vector3(-171, 0, 40),
			Vector3(-155, 0, 77), Vector3(-113, 0, 91)
		]
		for index in range(points.size()):
			points[index] *= 0.84
	curve = Curve3D.new()
	curve.bake_interval = 0.6
	for at in range(points.size()):
		var incoming := points[at] - points[posmod(at - 1, points.size())]
		var outgoing := points[(at + 1) % points.size()] - points[at]
		var tangent := (incoming.normalized() + outgoing.normalized()).normalized() * minf(incoming.length(), outgoing.length()) * 0.45
		curve.add_point(points[at], -tangent, tangent)
	curve.closed = true
	track_length = curve.get_baked_length()
	checkpoint_offsets = PackedFloat32Array([track_length * 0.2, track_length * 0.4, track_length * 0.6, track_length * 0.8])


func _material(key: String, color: Color) -> StandardMaterial3D:
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.94
		_materials[key] = material
	return _materials[key]


func _quad(vertices: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	vertices.append_array(PackedVector3Array([a, c, b, a, d, c]))
	for index in range(6):
		normals.append(normal)


func _mesh(name_value: String, vertices: PackedVector3Array, normals: PackedVector3Array, material: Material, collision: bool = false) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = name_value
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	if collision:
		instance.create_trimesh_collision()
	return instance


func _build_ground() -> void:
	var ground := _box("GroundCollision", Vector3(560, 0.4, 380), Vector3(0, -0.24, 0), _material("sand", Color("e3b477")))
	ground.visible = course_index == 1
	ground.create_trimesh_collision()

func _build_road() -> void:
	var road_vertices := PackedVector3Array()
	var road_normals := PackedVector3Array()
	var red_vertices := PackedVector3Array()
	var red_normals := PackedVector3Array()
	var white_vertices := PackedVector3Array()
	var white_normals := PackedVector3Array()
	var line_vertices := PackedVector3Array()
	var line_normals := PackedVector3Array()
	var wall_vertices := PackedVector3Array()
	var wall_normals := PackedVector3Array()
	var rail_vertices := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var rail_normals := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var posts: Array[Transform3D] = []
	var crossing_posts: Array[Transform3D] = []
	var count := ceili(track_length / 1.5)
	for index in range(count):
		var distance_a := track_length * float(index) / count
		var distance_b := track_length * float(index + 1) / count
		var frame_a := _local_transform(distance_a)
		var frame_b := _local_transform(distance_b)
		_quad(road_vertices, road_normals, frame_a * Vector3(-7, 0, 0), frame_a * Vector3(7, 0, 0), frame_b * Vector3(7, 0, 0), frame_b * Vector3(-7, 0, 0))
		for side: float in [-1.0, 1.0]:
			var kerb_vertices := red_vertices if index % 4 < 2 else white_vertices
			var kerb_normals := red_normals if index % 4 < 2 else white_normals
			var inner := side * 7.0
			var outer := side * 7.9
			_quad(kerb_vertices, kerb_normals, frame_a * Vector3(minf(inner, outer), 0.025, 0), frame_a * Vector3(maxf(inner, outer), 0.025, 0), frame_b * Vector3(maxf(inner, outer), 0.025, 0), frame_b * Vector3(minf(inner, outer), 0.025, 0))
			var line_x := side * 6.5
			_quad(line_vertices, line_normals, frame_a * Vector3(line_x - 0.065, 0.03, 0), frame_a * Vector3(line_x + 0.065, 0.03, 0), frame_b * Vector3(line_x + 0.065, 0.03, 0), frame_b * Vector3(line_x - 0.065, 0.03, 0))
			var left := side * 9.0 - 0.3
			var right := side * 9.0 + 0.3
			var a := frame_a * Vector3(left, 0, 0)
			var b := frame_a * Vector3(right, 0, 0)
			var c := frame_b * Vector3(right, 0, 0)
			var d := frame_b * Vector3(left, 0, 0)
			var up := Vector3.UP * 1.15
			_quad(wall_vertices, wall_normals, a + up, b + up, c + up, d + up)
			_quad(wall_vertices, wall_normals, a, a + up, d + up, d)
			_quad(wall_vertices, wall_normals, c, c + up, b + up, b)
			var at_crossing := course_index == 0 and absf(distance_a - RailCrossing.OFFSET) < 2.8
			var stripe := int(index / 4.0) % 2 + (2 if at_crossing else 0)
			var upper := Vector3.UP * 1.05
			var lower := Vector3.UP * 0.69
			_quad(rail_vertices[stripe], rail_normals[stripe], a + upper, b + upper, c + upper, d + upper)
			_quad(rail_vertices[stripe], rail_normals[stripe], a + lower, a + upper, d + upper, d + lower)
			_quad(rail_vertices[stripe], rail_normals[stripe], c + lower, c + upper, b + upper, b + lower)
			if index % 4 == 0:
				(crossing_posts if at_crossing else posts).append(frame_a * Transform3D(Basis.IDENTITY, Vector3(side * 9, 0.52, 0)))
	var asphalt_material := ShaderMaterial.new()
	asphalt_material.shader = Asphalt
	_mesh("Asphalt", road_vertices, road_normals, asphalt_material, true)
	_mesh("RedKerbs", red_vertices, red_normals, _material("red", Color("e94c34")))
	_mesh("WhiteKerbs", white_vertices, white_normals, _material("white", Color("fff1cf")))
	_mesh("EdgeLines", line_vertices, line_normals, _material("paint", Color("e3dfcb")))
	var collision := _mesh("ContinuousBarriers", wall_vertices, wall_normals, _material("dark", Color("182d35")), true)
	collision.visible = false
	_mesh("CreamRail", rail_vertices[0], rail_normals[0], _material("white", Color("fff1cf")))
	_mesh("StripedRail", rail_vertices[1], rail_normals[1], _material("rail", Color("2e8490" if course_index == 0 else "bd583b")))
	var post := BoxMesh.new()
	post.size = Vector3(0.30, 1.04, 0.28)
	_multimesh("BarrierPosts", post, posts, _material("dark", Color("182d35")))
	if course_index == 0:
		for index in [2, 3]:
			if rail_vertices[index].size() > 0:
				var tint := "white" if index == 2 else "rail"
				var section := _mesh("CrossingRail%d" % index, rail_vertices[index], rail_normals[index], _materials[tint])
				_crossing_rail.append(section)
		if not crossing_posts.is_empty():
			_multimesh("CrossingPosts", post, crossing_posts, _materials["dark"])
			_crossing_rail.append(get_node("CrossingPosts"))


func set_crossing_opening(open: bool) -> void:
	for segment in _crossing_rail:
		segment.visible = not open


func _box(name_value: String, size: Vector3, position_value: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name_value
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.position = position_value
	instance.material_override = material
	add_child(instance)
	return instance


func _build_start() -> void:
	var frame := _local_transform(0)
	var white := _material("white", Color("fff1cf"))
	var dark := _material("dark", Color("182d35"))
	for row in range(2):
		for column in range(14):
			var tile := _box("FinishTile", Vector3(1, 0.035, 0.8), frame * Vector3(column - 6.5, 0.025, row * 0.8 - 0.4), white if (row + column) % 2 == 0 else dark)
			tile.basis = frame.basis
	for side: float in [-1.0, 1.0]:
		var post := _box("StartGantryPost", Vector3(0.65, 6, 0.7), frame * Vector3(side * 8.2, 3, 0), dark)
		post.basis = frame.basis
		post.create_trimesh_collision()
	var beam := _box("StartGantry", Vector3(17.1, 1.25, 0.8), frame * Vector3(0, 5.55, 0), dark)
	beam.basis = frame.basis
	var label := Label3D.new()
	label.text = "BREAKWATER BAY" if course_index == 0 else "RED MESA"
	label.font_size = 80
	label.pixel_size = 0.006
	label.position = frame * Vector3(0, 5.55, 0.43)
	label.basis = frame.basis
	label.modulate = Color("fff1cf")
	label.outline_size = 0
	add_child(label)
	for side: float in [-1.0, 1.0]:
		var cap := _box("GantryHerald", Vector3(2.35, 1.48, 0.92), frame * Vector3(side * 7.2, 5.55, 0), _material("red", Color("e94c34")))
		cap.basis = frame.basis
		var trim := _box("GantryTrim", Vector3(1.7, 0.13, 0.94), frame * Vector3(side * 7.2, 5.58, 0), white)
		trim.basis = frame.basis
	for index in range(5):
		var grid_frame := _local_transform(track_length - 5.0 - index * 6.0)
		for side: float in [-1.0, 1.0]:
			var mark := _box("GridMark", Vector3(2, 0.02, 0.12), grid_frame * Vector3(side * 3, 0.035, 0), white)
			mark.basis = grid_frame.basis


func _multimesh(name_value: String, mesh: Mesh, transforms: Array[Transform3D], material: Material) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for index in range(transforms.size()):
		instances.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = name_value
	instance.multimesh = instances
	instance.material_override = material
	add_child(instance)


func reset_road_props() -> void:
	for index in range(road_props.size()):
		var prop := road_props[index]
		var start := global_transform * _prop_starts[index]
		PhysicsServer3D.body_set_state(prop.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, start)
		prop.global_transform = start
		prop.reset_physics_interpolation()
		prop.linear_velocity = Vector3.ZERO
		prop.angular_velocity = Vector3.ZERO
		prop.sleeping = true


func _build_cones() -> void:
	var base := BoxMesh.new()
	base.size = Vector3(0.79, 0.09, 0.79)
	base.material = _material("cone_rubber", Color("2c3438"))
	var orange := _material("cone_orange", Color("ff7838"))
	var ivory := _material("white", Color("fff1cf"))
	var meshes: Array[Mesh] = [base]
	var sleeve_edges := PackedFloat32Array([0.09, 0.43, 0.68, 0.97])
	var heights := PackedFloat32Array([base.size.y * 0.5])
	var radii := PackedFloat32Array([0.35, 0.222, 0.157, 0.096])
	for index in range(3):
		var sleeve := CylinderMesh.new()
		sleeve.bottom_radius = radii[index]
		sleeve.top_radius = radii[index + 1]
		sleeve.height = sleeve_edges[index + 1] - sleeve_edges[index]
		sleeve.radial_segments = 10
		sleeve.material = ivory if index == 1 else orange
		meshes.append(sleeve)
		heights.append((sleeve_edges[index + 1] + sleeve_edges[index]) * 0.5)
	var shape := CylinderShape3D.new()
	shape.radius = 0.38
	shape.height = 1.0
	var first := 35.0
	var lane := 5.8
	var stride := 10.0
	var count := 8
	if course_index == 1:
		var hairpin := curve.get_closest_offset(curve.get_point_position(9))
		first = hairpin - 14.0
		var before := _local_transform(hairpin - 7)
		var after := _local_transform(hairpin + 7)
		lane = -5.8 * signf(before.basis.x.dot(-after.basis.z))
		stride = 5.0
		count = 4
	for index in range(count):
		var pose := _local_transform(first + index * stride).translated_local(Vector3(lane, 0.0, 0))
		var cone := RigidBody3D.new()
		cone.name = "TrafficCone%d" % (index + 1)
		cone.mass = 4.5
		cone.continuous_cd = true
		cone.transform = pose
		add_child(cone)
		for part in range(meshes.size()):
			var instance := MeshInstance3D.new()
			instance.mesh = meshes[part]
			instance.position.y = heights[part]
			cone.add_child(instance)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = 0.5
		cone.add_child(collider)
		road_props.append(cone)
		_prop_starts.append(pose)
	reset_road_props()
