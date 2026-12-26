extends SceneTree

const District := preload("res://scripts/zhushan.gd")
const OUTPUT := "res://assets/zhushan.scn"

var district := District.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the extended Zhushan directory after --")
		quit(1)
		return
	var directory := DirAccess.create_temp("zhushan")
	var path := directory.get_current_dir().path_join("district.json")
	var log := []
	var status := OS.execute("python3", ["-B", ProjectSettings.globalize_path("res://tools/zhushan.py"), args[0], path], log, true)
	print("".join(log))
	if status != 0:
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	district.name = "ZhushanStreets"
	for point: Array in data.boundary:
		district.boundary.append(Vector2(point[0], point[1]))
	for way: Dictionary in data.streets:
		var line := []
		for point: Array in way.points:
			line.append(Vector2(point[0], point[1]))
		district.roads.append(line)
		district.names_zh.append(way.name)
		district.names_en.append(way.english)
	district.spawn = Transform3D(Basis(Vector3.UP, data.spawn[2]), Vector3(data.spawn[0], 0.76, data.spawn[1]))
	for key: String in data.materials:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.95
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if key == "plain":
			material.uv1_triplanar = true
			material.uv1_world_triplanar = true
			material.uv1_scale = Vector3(0.18, 0.18, 0.18)
		if key == "sign":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		if key == "paint":
			material.use_z_clip_scale = true
			material.z_clip_scale = 1.0 - 8.0 / 16777216.0
		if data.materials[key]:
			district.textures[material] = Marshalls.base64_to_raw(data.materials[key])
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		district.materials[key] = material
	var group := []
	var vertices := 0
	var file := directory.get_current_dir().path_join("geometry")
	for block: Dictionary in data.blocks:
		var layers := []
		var finishes := PackedStringArray()
		for surface: Dictionary in block.surfaces:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = Marshalls.base64_to_raw(surface.steps).to_vector3_array()
			arrays[Mesh.ARRAY_NORMAL] = Marshalls.base64_to_raw(surface.normal).to_vector3_array()
			arrays[Mesh.ARRAY_COLOR] = Marshalls.base64_to_raw(surface.color).to_color_array()
			arrays[Mesh.ARRAY_INDEX] = Marshalls.base64_to_raw(surface.references).to_int32_array()
			if surface.has("uv"):
				arrays[Mesh.ARRAY_TEX_UV] = Marshalls.base64_to_raw(surface.uv).to_vector2_array()
			layers.append(arrays)
			finishes.append(surface.kind)
			vertices += arrays[Mesh.ARRAY_VERTEX].size()
		var groves: Array[PackedVector4Array] = []
		for grove: String in block.groups:
			groves.append(Marshalls.base64_to_raw(grove).to_vector4_array())
		group.append({"name": block.name, "range": block.distance, "materials": finishes, "groves": groves, "layers": layers})
		if vertices >= 140_000 or is_same(block, data.blocks.back()):
			var raw := var_to_bytes(group)
			var stream := FileAccess.open(file, FileAccess.WRITE)
			stream.store_buffer(raw)
			stream.close()
			log.clear()
			status = OS.execute("zstd", ["-q", "-18", "-f", file], log, true)
			if status != OK:
				push_error("Could not compress the geometry. " + "".join(log))
				quit(1)
				return
			district.geometry.append({"size": raw.size(), "bytes": FileAccess.get_file_as_bytes(file + ".zst")})
			group.clear()
			vertices = 0
	var slab := BoxShape3D.new()
	var bounds := district.destination_bounds()
	var center := bounds.get_center()
	slab.size = Vector3(bounds.size.x, 2, bounds.size.y)
	_body("Ground", slab, Vector3(center.x, -1, center.y)).add_to_group(&"driving_terrain", true)
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(Marshalls.base64_to_raw(data.collision).to_vector3_array())
	_body("Roadside", solid, Vector3.ZERO)
	var scene := PackedScene.new()
	var error := scene.pack(district)
	if error == OK:
		error = ResourceSaver.save(scene, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error(error_string(error))
	else:
		print("Saved %s (%d bytes)" % [OUTPUT, FileAccess.get_file_as_bytes(OUTPUT).size()])
	district.free()
	quit(0 if error == OK else 1)


func _body(label: String, shape: Shape3D, center: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.position = center
	district.add_child(body)
	body.owner = district
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	collider.owner = district
	return body
