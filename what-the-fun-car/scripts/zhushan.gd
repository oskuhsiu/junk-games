extends "res://scripts/port_alder.gd"

const CELL := 64.0
const LABEL_RANGE := 15.0

@export_storage var spawn: Transform3D
@export_storage var boundary: PackedVector2Array
@export_storage var roads: Array[Array]
@export_storage var names_zh: PackedStringArray
@export_storage var names_en: PackedStringArray
@export_storage var geometry: Array[Dictionary]
@export_storage var materials: Dictionary[String, StandardMaterial3D]
@export_storage var textures: Dictionary[StandardMaterial3D, PackedByteArray]

var _nearby: Dictionary[Vector2i, PackedInt32Array]


func _ready() -> void:
	for material in textures:
		var image := Image.new()
		var error := image.load_webp_from_buffer(textures[material])
		if error != OK:
			push_error(error_string(error))
			return
		image.generate_mipmaps()
		material.albedo_texture = ImageTexture.create_from_image(image)
	for group in geometry:
		var bytes: PackedByteArray = group.bytes
		var blocks: Array = bytes_to_var(bytes.decompress(group.size, FileAccess.COMPRESSION_ZSTD))
		for block: Dictionary in blocks:
			_add_block(block)
	for index in roads.size():
		var line := roads[index]
		for i in range(1, line.size()):
			var bounds := Rect2(line[i - 1], Vector2.ZERO).expand(line[i]).grow(LABEL_RANGE)
			var first := Vector2i((bounds.position / CELL).floor())
			var last := Vector2i((bounds.end / CELL).floor())
			for x in range(first.x, last.x + 1):
				for z in range(first.y, last.y + 1):
					var cell := Vector2i(x, z)
					if not _nearby.has(cell):
						_nearby[cell] = PackedInt32Array()
					_nearby[cell].append(index)
					_nearby[cell].append(i)


func _add_block(block: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	for index in block.layers.size():
		var arrays: Array = block.layers[index]
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(1, positions.size()):
			positions[i] += positions[i - 1]
		for i in range(1, indices.size()):
			indices[i] += indices[i - 1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(index, materials[block.materials[index]])
	if block.groves.is_empty():
		var instance := MeshInstance3D.new()
		instance.name = block.name
		instance.mesh = mesh
		instance.visibility_range_end = block.range
		instance.visibility_range_end_margin = 16
		add_child(instance)
	else:
		for group: PackedVector4Array in block.groves:
			var trees := MultiMesh.new()
			trees.transform_format = MultiMesh.TRANSFORM_3D
			trees.mesh = mesh
			trees.instance_count = group.size()
			for i in group.size():
				var tree := group[i]
				var basis := Basis(Vector3.UP, tree.w).scaled(Vector3.ONE * tree.z)
				trees.set_instance_transform(i, Transform3D(basis, Vector3(tree.x, 0, tree.y)))
			var grove := MultiMeshInstance3D.new()
			grove.multimesh = trees
			grove.visibility_range_end = block.range
			grove.visibility_range_end_margin = 20
			add_child(grove)


func get_spawn_transform() -> Transform3D:
	return global_transform * spawn


func get_airfield_spawn_transform() -> Transform3D:
	return get_spawn_transform()


func ground_height(_point: Vector2) -> float:
	return 0.0


func destination_lines() -> Array:
	return roads


func destination_shore() -> Array:
	return Array(boundary)


func destination_bounds() -> Rect2:
	var bounds := Rect2(boundary[0], Vector2.ZERO)
	for point in boundary:
		bounds = bounds.expand(point)
	return bounds


func district_at(point: Vector2) -> String:
	var segments: PackedInt32Array = _nearby.get(Vector2i((point / CELL).floor()), PackedInt32Array())
	var best := LABEL_RANGE * LABEL_RANGE
	var nearest := -1
	for offset in range(0, segments.size(), 2):
		var index := segments[offset]
		var i := segments[offset + 1]
		var line := roads[index]
		var on_road := Geometry2D.get_closest_point_to_segment(point, line[i - 1], line[i])
		var distance := point.distance_squared_to(on_road)
		if distance < best:
			nearest = index
			best = distance
	if nearest < 0 or names_zh[nearest].is_empty():
		return "Zhushan Streets"
	return names_zh[nearest] if AppLocale.is_zh() else names_en[nearest]
