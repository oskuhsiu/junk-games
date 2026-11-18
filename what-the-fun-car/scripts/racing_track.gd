class_name RacingTrack
extends Node3D

var curve: Curve3D
var track_length: float
var road_width: float = 14.0
var checkpoint_offsets: PackedFloat32Array

var _materials: Dictionary = {}


func _ready() -> void:
	_build_curve()
	_build_ground()
	_build_road()
	_build_start()
	_build_scenery()


func sample_transform(distance: float) -> Transform3D:
	return global_transform * _local_transform(distance)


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
	return fposmod(curve.get_closest_offset(to_local(position)), track_length)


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
	curve = Curve3D.new()
	curve.bake_interval = 0.6
	for index in range(points.size()):
		points[index] *= Vector3(0.88, 1.0, 0.9)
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
		material.albedo_color = color.srgb_to_linear()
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
	var ground := _box("Meadow", Vector3(560, 0.4, 380), Vector3(0, -0.24, 0), _material("grass", Color("729b56")))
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
	_mesh("Asphalt", road_vertices, road_normals, _material("asphalt", Color("343e48")), true)
	_mesh("RedKerbs", red_vertices, red_normals, _material("red", Color("e45445")))
	_mesh("WhiteKerbs", white_vertices, white_normals, _material("white", Color("f1e9d8")))
	_mesh("EdgeLines", line_vertices, line_normals, _material("paint", Color("e3dfcb")))
	_mesh("ContinuousBarriers", wall_vertices, wall_normals, _material("barrier", Color("ddd5b8")), true)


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
	var white := _material("white", Color("f1e9d8"))
	var dark := _material("dark", Color("192e43"))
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
	label.text = "WHAT THE FUN CAR"
	label.font_size = 80
	label.pixel_size = 0.006
	label.position = frame * Vector3(0, 5.55, 0.43)
	label.basis = frame.basis
	label.modulate = Color("ffdd76")
	label.outline_size = 0
	add_child(label)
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


func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4027
	var trunk_transforms: Array[Transform3D] = []
	var crown_transforms: Array[Transform3D] = []
	for index in range(165):
		var point := Vector3(rng.randf_range(-245, 245), 0, rng.randf_range(-155, 155))
		if point.distance_to(curve.get_closest_point(point)) < 19.0:
			continue
		var scale_value := rng.randf_range(0.7, 1.45)
		trunk_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_value), point + Vector3.UP * 1.8 * scale_value))
		crown_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_value), point + Vector3.UP * 6.3 * scale_value))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.45
	trunk.bottom_radius = 0.65
	trunk.height = 3.6
	trunk.radial_segments = 5
	_multimesh("TreeTrunks", trunk, trunk_transforms, _material("bark", Color("785b43")))
	var crown := CylinderMesh.new()
	crown.top_radius = 0
	crown.bottom_radius = 3.5
	crown.height = 9.0
	crown.radial_segments = 6
	_multimesh("TreeCrowns", crown, crown_transforms, _material("pine", Color("315f49")))
	for index in range(9):
		var hill := MeshInstance3D.new()
		var hill_mesh := SphereMesh.new()
		hill_mesh.radius = rng.randf_range(22, 42)
		hill_mesh.height = hill_mesh.radius * 2
		hill_mesh.radial_segments = 9
		hill_mesh.rings = 4
		hill.mesh = hill_mesh
		hill.position = Vector3(-225 + index * 57, -10, -167 if index % 2 == 0 else 167)
		hill.scale.y = rng.randf_range(0.55, 0.9)
		hill.material_override = _material("hill", Color("628b51"))
		add_child(hill)
	var navy := _material("dark", Color("192e43"))
	var gold := _material("gold", Color("f7bf55"))
	for index in range(3):
		var stand_frame := _local_transform(70 + index * 37)
		for tier in range(4):
			var stand := _box("Grandstand", Vector3(2.5, 0.8 + tier * 0.75, 23), stand_frame * Vector3(-15 - tier * 2.3, 0.4 + tier * 0.375, 0), navy if tier % 2 == 0 else gold)
			stand.basis = stand_frame.basis
	for index in range(18):
		var frame := _local_transform(track_length * index / 18.0 + 25)
		var marker := _box("DistancePost", Vector3(0.25, 2.2, 0.25), frame * Vector3(10.2, 1.1, 0), navy)
		marker.basis = frame.basis
		var sign_board := _box("DirectionMarker", Vector3(1.4, 0.8, 0.14), frame * Vector3(10.2, 2.0, 0), gold)
		sign_board.basis = frame.basis
	for index in range(8):
		var frame := _local_transform(35.0 + index * 10)
		var body := StaticBody3D.new()
		body.name = "TrafficCone"
		body.transform = frame * Transform3D(Basis.IDENTITY, Vector3(5.8, 0, 0))
		add_child(body)
		var cone_mesh := CylinderMesh.new()
		cone_mesh.top_radius = 0.09
		cone_mesh.bottom_radius = 0.38
		cone_mesh.height = 1.0
		cone_mesh.radial_segments = 7
		var cone := MeshInstance3D.new()
		cone.mesh = cone_mesh
		cone.position.y = 0.5
		cone.material_override = _material("cone", Color("ff783b"))
		body.add_child(cone)
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 0.38
		cylinder.height = 1.0
		shape.shape = cylinder
		shape.position.y = 0.5
		body.add_child(shape)
