extends RefCounted

const PICKUP_PAINT = preload("res://assets/cars/paint.gdshader")

var _meshes: Dictionary[MeshInstance3D, Mesh] = {}
var _poses: Dictionary[Node3D, Transform3D] = {}
var _centre: Vector3
var _floor_y: float
var _depth_axis: Vector3
var _inward: Vector3
var _ridge: Vector3


func fold(model: Node3D, shell: Node3D, wheels: Array[Node3D], hit_side: Vector3, contact: Vector3) -> Vector3:
	var parts := shell.find_children("*", "VisualInstance3D", true, false)
	if shell is MeshInstance3D and shell.mesh != null:
		parts.append(shell)
	var underside := model.get_node_or_null("underside") as MeshInstance3D
	if underside != null:
		parts.append(underside)
	var world_to_model := model.global_transform.affine_inverse()
	var bounds := AABB()
	for part: VisualInstance3D in parts:
		if part is MeshInstance3D and part.mesh != null:
			var box: AABB = (world_to_model * part.global_transform) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_volume() else box
	_centre = bounds.get_center()
	_floor_y = bounds.position.y
	var half := bounds.size * 0.5
	var side := Vector3(hit_side.x, 0.0, hit_side.z)
	var offset := contact - _centre
	if absf(side.x) < 0.18:
		side.x = -0.38 if offset.x < 0.0 else 0.38
	if absf(side.z) < 0.18:
		side.z = -0.38 if offset.z < 0.0 else 0.38
	side /= absf(side.x) + absf(side.z)
	_depth_axis = Vector3(side.x / half.x, 0.0, side.z / half.z)
	_inward = Vector3(-side.x * half.x, 0.0, -side.z * half.z) * 0.70
	_ridge = Vector3.UP * minf(bounds.size.y * 0.47, half.x * 0.74)
	for part: VisualInstance3D in parts:
		var local_to_model := world_to_model * part.global_transform
		if part is MeshInstance3D and part.mesh != null:
			_fold_mesh(part, local_to_model)
		elif part is Label3D:
			_poses[part] = part.transform
			part.transform *= local_to_model.affine_inverse() * _fold_at(local_to_model.origin) * local_to_model
	if not wheels.is_empty():
		var bent := wheels[0]
		for wheel in wheels:
			if wheel.position.dot(_depth_axis) > bent.position.dot(_depth_axis):
				bent = wheel
		for wheel in wheels:
			_poses[wheel] = wheel.transform
			var hub := folded_point(wheel.position)
			wheel.position = Vector3(hub.x, wheel.position.y, hub.z)
		var radius := bent.position.y
		bent.position += Vector3(signf(side.x) * 0.48, -0.12, -signf(side.z) * 0.92) * radius
		bent.basis = Basis(Vector3.UP, signf(side.x * side.z) * 0.48) * Basis(Vector3.BACK, signf(side.x) * 0.94) * bent.basis
	return side.normalized()


func folded_point(point: Vector3) -> Vector3:
	return _fold_at(point) * point


func _fold_at(point: Vector3) -> Transform3D:
	var depth := (point - _centre).dot(_depth_axis)
	var crush := maxf(0.0, depth + 0.30)
	var push := _inward + Vector3.DOWN * (point.y - _floor_y) * 0.53
	var delta := push * crush
	delta += _ridge * (maxf(0.0, depth - 0.02) - 2.85 * maxf(0.0, depth - 0.53))
	var slope := push if depth > -0.30 else Vector3.ZERO
	if depth > 0.02:
		slope += _ridge
	if depth > 0.53:
		slope -= 2.85 * _ridge
	var bend := Basis(Vector3.RIGHT + slope * _depth_axis.x, Vector3.UP * (1.0 - crush * 0.53), Vector3.BACK + slope * _depth_axis.z)
	return Transform3D(bend, point + delta - bend * point)


func _fold_mesh(part: MeshInstance3D, local_to_model: Transform3D) -> void:
	var box := local_to_model * part.get_aabb()
	var centre_depth := (box.get_center() - _centre).dot(_depth_axis)
	var depth_radius := box.size.dot(_depth_axis.abs()) * 0.5
	if centre_depth + depth_radius <= -0.30:
		return
	var to_local := local_to_model.affine_inverse()
	if part.get_child_count() == 0 and depth_radius < 0.14:
		_poses[part] = part.transform
		part.transform *= to_local * _fold_at(box.get_center()) * local_to_model
		return
	var original := part.mesh
	var bent := ArrayMesh.new()
	var painted_pickup: bool = part.material_override is ShaderMaterial and part.material_override.shader == PICKUP_PAINT
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var paint_coords := PackedVector2Array()
		if painted_pickup:
			paint_coords.resize(vertices.size())
		for i in vertices.size():
			var local_vertex := vertices[i]
			var fold_pose := to_local * _fold_at(local_to_model * local_vertex) * local_to_model
			vertices[i] = fold_pose * local_vertex
			normals[i] = (fold_pose.basis.inverse().transposed() * normals[i]).normalized()
			if painted_pickup:
				paint_coords[i] = Vector2(local_vertex.y, local_vertex.z)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		if painted_pickup:
			arrays[Mesh.ARRAY_TEX_UV2] = paint_coords
		bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		bent.surface_set_material(surface, original.surface_get_material(surface))
	_meshes[part] = original
	part.mesh = bent
	if painted_pickup:
		part.material_override.set_shader_parameter("wrecked", true)


func restore() -> void:
	for part in _meshes:
		part.mesh = _meshes[part]
		if part.material_override is ShaderMaterial and part.material_override.shader == PICKUP_PAINT:
			part.material_override.set_shader_parameter("wrecked", false)
	for part in _poses:
		part.transform = _poses[part]
