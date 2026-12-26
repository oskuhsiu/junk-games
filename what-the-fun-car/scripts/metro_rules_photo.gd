extends SubViewport


func capture(model: Node3D) -> void:
	size = Vector2i(196, 130)
	world_3d = World3D.new()
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color("375d68")
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color("e1eaff")
	studio.ambient_light_energy = 0.8
	world_3d.environment = studio
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, 135, 0)
	add_child(key)
	var subject := model.duplicate(0) as Node3D
	add_child(subject)
	subject.show()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.basis = Basis.looking_at(Vector3(-1.4, -0.68, 1))
	add_child(camera)
	var bounds := AABB()
	for part: VisualInstance3D in subject.find_children("*", "VisualInstance3D", true, false):
		if (part is MeshInstance3D or part is MultiMeshInstance3D) and part.is_visible_in_tree():
			var box := (camera.global_transform.affine_inverse() * part.global_transform) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	camera.size = maxf(bounds.size.y, bounds.size.x * size.y / size.x) * 1.16
	camera.position = camera.basis * (bounds.get_center() + Vector3.BACK * (bounds.size.z + 1.0))
