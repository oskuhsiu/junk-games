class_name RacingTrack
extends Node3D

const Asphalt = preload("res://scripts/course_asphalt.gdshader")

var curve: Curve3D
var track_length: float
var road_width: float = 14.0
var checkpoint_offsets: PackedFloat32Array

var _materials: Dictionary = {}
var road_props: Array[RigidBody3D] = []
var _prop_starts: Array[Transform3D] = []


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
