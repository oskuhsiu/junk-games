extends RefCounted

const PortAlder = preload("res://scripts/port_alder.gd")
const DestructibleProp = preload("res://scripts/destructible_prop.gd")
const TITLE_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const BODY_FONT = preload("res://assets/type/Barlow-SemiBold.ttf")
const BOOK_PAGES: Texture2D = preload("res://assets/room/book_pages.png")
const CORRUGATED_ARCH: Texture2D = preload("res://assets/room/corrugated_arch.png")
const MAPLE_RULER: Texture2D = preload("res://assets/room/maple_ruler.png")
const PATCHWORK_QUILT: Texture2D = preload("res://assets/room/patchwork_quilt.png")
const STRIPED_RUG: Texture2D = preload("res://assets/room/striped_rug.png")
const WALL_PLASTER: Texture2D = preload("res://assets/room/wall_plaster.png")

const HALF_X := 135.0
const HALF_Z := 115.0
const WALL_H := 92.0
const SILL_Y := 13.8
const SILL_Z_FRONT := -84.0
const SILL_Z_BACK := -114.5
const SILL_X_MIN := -118.0
const SILL_X_MAX := 112.0
const LOOKOUT_POS := Vector3(-18.0, SILL_Y, -94.0)

const MAPLE := Color("dfb578")
const OAK_DARK := Color("7a4d2c")
const OAK_TRIM := Color("9a653c")
const CREAM := Color("f4e6cb")
const CORAL := Color("c94b38")
const TEAL := Color("33736b")
const SAGE := Color("59896b")
const OCHRE := Color("dfa442")
const NAVY := Color("36566e")
const BURGUNDY := Color("8b2d2c")
const TERRACOTTA := Color("c76442")
const LEAF := Color("4f894c")
const LEAF_BRIGHT := Color("70aa59")
const GOLD := Color("e8b948")
const DARK_CABLE := Color("2d2624")

var _root: PortAlder
var _materials: Dictionary[String, StandardMaterial3D] = {}
var _opaque_groups: Dictionary[Array, Array] = {}


func build(root: PortAlder) -> void:
	_root = root
	_build_room_shell()
	_build_windowsill()
	_build_patchwork_quilt()
	_build_carpet_meadow()
	_build_block_canyon()
	_build_book_mountain()
	_build_under_desk_valley()
	_build_south_wall_corner()
	_batch_opaque_meshes()


func _batch_opaque_meshes() -> void:
	for group: Array in _opaque_groups.values():
		var parts := group.filter(func(part: MeshInstance3D) -> bool: return part.get_child_count() == 0)
		if parts.size() < 2:
			continue
		var first: MeshInstance3D = parts[0]
		var parent: Node3D = first.get_parent()
		var batch := MeshInstance3D.new()
		batch.name = "OpaqueDetails"
		batch.material_override = first.material_override
		batch.cast_shadow = first.cast_shadow
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: MeshInstance3D in parts:
			surface.append_from(part.mesh, 0, part.transform)
			parent.remove_child(part)
			part.free()
		batch.mesh = surface.commit()
		parent.add_child(batch, true)
	_opaque_groups.clear()


func _destructible(parent: Node3D, node_name: String, pos: Vector3, footprint: Vector2, strength: float, paint: Color, hit_cue := &"crate_hit", break_cue := &"crate_break") -> DestructibleProp:
	var body := DestructibleProp.new()
	body.name = node_name
	body.position = pos
	body.footprint = footprint
	body.break_strength = strength
	body.hit_cue = hit_cue
	body.break_cue = break_cue
	body.paint = paint
	body.track = _root
	body.add_to_group(&"breakable_buildings")
	body.add_to_group(&"sunlit_room_destructibles")
	parent.add_child(body, true)
	_root.road_objects_reset.connect(body.reset)
	return body


func _mat(key: String, color: Color, roughness := 0.88, metallic := 0.0) -> StandardMaterial3D:
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		m.metallic = metallic
		_materials[key] = m
	return _materials[key]


func _textured_mat(key: String, tex: Texture2D, uv_scale := Vector3.ONE, roughness := 0.88, tint := Color.WHITE) -> StandardMaterial3D:
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = tint
		m.roughness = roughness
		m.uv1_scale = uv_scale
		_materials[key] = m
	return _materials[key]


func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, material: Material, pose: Transform3D, cast_shadow := true) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.material_override = material
	inst.transform = pose
	if not cast_shadow:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	if material is BaseMaterial3D and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and pose.basis.get_scale().is_equal_approx(Vector3.ONE):
		var key := [parent, material, inst.cast_shadow]
		if not _opaque_groups.has(key):
			_opaque_groups[key] = []
		_opaque_groups[key].append(inst)
	return inst


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO, collide := false, terrain := false, cast_shadow := true) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var basis := Basis.from_euler(rot)
	var pose := Transform3D(basis, pos)
	var inst := _add_mesh(parent, node_name, box, material, pose, cast_shadow)
	if collide:
		var shape := BoxShape3D.new()
		shape.size = size
		_add_collision(parent, node_name, shape, pose, terrain)
	return inst


func _add_cylinder(parent: Node3D, node_name: String, r_top: float, r_bottom: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO, segments := 20, collide := false, cast_shadow := true) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bottom
	cyl.height = height
	cyl.radial_segments = segments
	cyl.rings = 0
	var basis := Basis.from_euler(rot)
	var pose := Transform3D(basis, pos)
	var inst := _add_mesh(parent, node_name, cyl, material, pose, cast_shadow)
	if collide:
		var shape := CylinderShape3D.new()
		shape.radius = maxf(r_top, r_bottom)
		shape.height = height
		_add_collision(parent, node_name, shape, pose)
	return inst


func _add_collision(parent: Node3D, node_name: String, shape: Shape3D, pose: Transform3D, terrain := false) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	if parent.get_parent() is DestructibleProp:
		col.transform = pose
		parent.get_parent().add_child(col)
		return
	var body := StaticBody3D.new()
	body.name = node_name + "Body"
	body.transform = pose
	if terrain:
		_mark_driving_terrain(body)
	body.add_child(col)
	parent.add_child(body)


func _mark_driving_terrain(body: StaticBody3D) -> void:
	body.add_to_group(&"driving_terrain")
	if _root.for_vehicle_flight:
		body.collision_layer |= PortAlder.Layout.FLIGHT_SURFACE_MASK


func _add_label(parent: Node3D, text: String, pos: Vector3, rot: Vector3, font_size: int, pixel_size: float, color: Color, use_title := true) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = TITLE_FONT if use_title else BODY_FONT
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_size = 0
	label.shaded = true
	label.transform = Transform3D(Basis.from_euler(rot), pos)
	parent.add_child(label)
	return label


func _build_room_shell() -> void:
	var shell := Node3D.new()
	shell.name = "RoomShell"
	_root.add_child(shell)
	var wall_mat := _textured_mat("wall_plaster", WALL_PLASTER, Vector3(12, 4, 1), 0.94)
	var wall_short_mat := _textured_mat("wall_plaster_short", WALL_PLASTER, Vector3(10, 4, 1), 0.94)
	var baseboard := _mat("baseboard", OAK_DARK, 0.82)
	var trim := _mat("trim", OAK_TRIM, 0.78)
	var casing := _mat("window_casing", CREAM, 0.84)
	var ceiling_mat := _mat("ceiling", Color("f7ecd6"), 0.95)

	_add_box(shell, "SouthWall", Vector3(HALF_X * 2.0 + 4.0, WALL_H, 2.0), Vector3(0.0, WALL_H * 0.5, HALF_Z + 1.0), wall_mat, Vector3.ZERO, true, false, false)
	_add_box(shell, "WestWall", Vector3(2.0, WALL_H, HALF_Z * 2.0 + 4.0), Vector3(-HALF_X - 1.0, WALL_H * 0.5, 0.0), wall_short_mat, Vector3.ZERO, true, false, false)
	_add_box(shell, "EastWall", Vector3(2.0, WALL_H, HALF_Z * 2.0 + 4.0), Vector3(HALF_X + 1.0, WALL_H * 0.5, 0.0), wall_short_mat, Vector3.ZERO, true, false, false)
	_add_box(shell, "Ceiling", Vector3(HALF_X * 2.0 + 4.0, 2.0, HALF_Z * 2.0 + 4.0), Vector3(0.0, WALL_H + 1.0, 0.0), ceiling_mat, Vector3.ZERO, _root.for_flight, false, false)
	for beam_z: float in [-70.0, -10.0, 50.0]:
		_add_box(shell, "CeilingBeam", Vector3(HALF_X * 2.0, 2.6, 3.2), Vector3(0.0, WALL_H - 1.3, beam_z), _mat("beam_wood", Color("cfa675"), 0.86), Vector3.ZERO, false, false, false)

	_add_box(shell, "NorthWallDado", Vector3(HALF_X * 2.0 + 4.0, 14.0, 2.4), Vector3(0.0, 7.0, -HALF_Z - 1.2), wall_mat, Vector3.ZERO, true, false, true)
	_add_box(shell, "NorthWallHeader", Vector3(HALF_X * 2.0 + 4.0, WALL_H - 76.0, 2.4), Vector3(0.0, 84.0, -HALF_Z - 1.2), wall_mat, Vector3.ZERO, true, false, false)
	var piers := [
		[-136.0, -106.0], [-42.0, -28.0], [36.0, 50.0], [110.0, 136.0]
	]
	for pier: Array in piers:
		var x0: float = pier[0]
		var x1: float = pier[1]
		_add_box(shell, "NorthWallPier", Vector3(x1 - x0, 62.0, 2.4), Vector3((x0 + x1) * 0.5, 45.0, -HALF_Z - 1.2), wall_mat, Vector3.ZERO, true, false, true)

	var north_barrier := StaticBody3D.new()
	north_barrier.name = "NorthWindowBarrier"
	var barrier_shape := BoxShape3D.new()
	barrier_shape.size = Vector3(HALF_X * 2.0, WALL_H, 1.5)
	var barrier_col := CollisionShape3D.new()
	barrier_col.shape = barrier_shape
	barrier_col.position = Vector3(0.0, WALL_H * 0.5, -HALF_Z - 0.5)
	north_barrier.add_child(barrier_col)
	shell.add_child(north_barrier)

	var pane_mat := StandardMaterial3D.new()
	pane_mat.albedo_color = Color(1.0, 0.96, 0.84, 0.14)
	pane_mat.emission_enabled = true
	pane_mat.emission = Color("fff3d4")
	pane_mat.emission_energy_multiplier = 0.45
	pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane_mat.roughness = 0.12

	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.91, 0.68, 0.075)
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var windows := [[-106.0, -42.0], [-28.0, 36.0], [50.0, 110.0]]
	for win: Array in windows:
		var x0: float = win[0]
		var x1: float = win[1]
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		_add_box(shell, "WindowFrameTop", Vector3(w + 2.4, 2.2, 3.6), Vector3(cx, 76.2, -HALF_Z - 0.8), casing, Vector3.ZERO, false, false, false)
		_add_box(shell, "WindowFrameBottom", Vector3(w + 2.4, 1.8, 3.6), Vector3(cx, 14.6, -HALF_Z - 0.8), casing, Vector3.ZERO, false, false, false)
		for side_x: float in [x0, x1]:
			_add_box(shell, "WindowFrameSide", Vector3(2.2, 62.0, 3.6), Vector3(side_x, 45.0, -HALF_Z - 0.8), casing, Vector3.ZERO, false, false, false)
		_add_box(shell, "WindowMullionV", Vector3(1.5, 60.0, 1.8), Vector3(cx, 45.0, -HALF_Z - 0.9), casing, Vector3.ZERO, false, false, false)
		for bar_y: float in [35.0, 56.0]:
			_add_box(shell, "WindowMullionH", Vector3(w, 1.5, 1.8), Vector3(cx, bar_y, -HALF_Z - 0.9), casing, Vector3.ZERO, false, false, false)
		_add_box(shell, "WindowGlass", Vector3(w - 1.0, 60.0, 0.2), Vector3(cx, 45.0, -HALF_Z - 1.6), pane_mat, Vector3.ZERO, false, false, false)
		var shaft := PlaneMesh.new()
		shaft.size = Vector2(w * 0.72, 115.0)
		_add_mesh(shell, "SunShaft", shaft, beam_mat, Transform3D(Basis.from_euler(Vector3(0.98, 0.24, 0.0)), Vector3(cx + 10.0, 34.0, -64.0)), false)

	_add_box(shell, "BaseboardNorth", Vector3(HALF_X * 2.0, 8.8, 1.8), Vector3(0.0, 4.4, -HALF_Z + 0.9), baseboard, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseboardSouth", Vector3(HALF_X * 2.0, 8.8, 1.8), Vector3(0.0, 4.4, HALF_Z - 0.9), baseboard, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseboardWest", Vector3(1.8, 8.8, HALF_Z * 2.0), Vector3(-HALF_X + 0.9, 4.4, 0.0), baseboard, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseboardEast", Vector3(1.8, 8.8, HALF_Z * 2.0), Vector3(HALF_X - 0.9, 4.4, 0.0), baseboard, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseTrimNorth", Vector3(HALF_X * 2.0, 1.2, 2.2), Vector3(0.0, 9.1, -HALF_Z + 1.1), trim, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseTrimSouth", Vector3(HALF_X * 2.0, 1.2, 2.2), Vector3(0.0, 9.1, HALF_Z - 1.1), trim, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseTrimWest", Vector3(2.2, 1.2, HALF_Z * 2.0), Vector3(-HALF_X + 1.1, 9.1, 0.0), trim, Vector3.ZERO, false, false, false)
	_add_box(shell, "BaseTrimEast", Vector3(2.2, 1.2, HALF_Z * 2.0), Vector3(HALF_X - 1.1, 9.1, 0.0), trim, Vector3.ZERO, false, false, false)

	for corner_x: float in [-HALF_X + 3.2, HALF_X - 3.2]:
		for corner_z: float in [-HALF_Z + 3.2, HALF_Z - 3.2]:
			_add_cylinder(shell, "RoomCornerColumn", 3.6, 4.0, WALL_H, Vector3(corner_x, WALL_H * 0.5, corner_z), _mat("corner_wood", Color("a97447"), 0.82), Vector3.ZERO, 16, true, false)

	var frame_wood := _mat("picture_frame", Color("8a5733"), 0.82)
	_add_box(shell, "SouthWallFrame", Vector3(46.0, 30.0, 1.4), Vector3(-28.0, 46.0, HALF_Z - 0.7), frame_wood, Vector3.ZERO, false, false, false)
	_add_box(shell, "SouthWallArt", Vector3(41.0, 25.0, 1.6), Vector3(-28.0, 46.0, HALF_Z - 0.8), _mat("art_sky", Color("b4d6cf"), 0.92), Vector3.ZERO, false, false, false)
	_add_box(shell, "SouthWallArtHill", Vector3(41.0, 9.5, 1.75), Vector3(-28.0, 38.5, HALF_Z - 0.9), _mat("art_hill", Color("7da077"), 0.92), Vector3.ZERO, false, false, false)
	_add_cylinder(shell, "SouthWallArtSun", 3.8, 3.8, 0.4, Vector3(-16.0, 52.0, HALF_Z - 1.5), _mat("art_sun", Color("f4cc6a"), 0.88), Vector3(PI * 0.5, 0.0, 0.0), 16, false, false)

	var outer_foliage := _mat("outdoor_leaf", Color("82a96e"), 0.92)
	for tree: Array in [[-92.0, -142.0, 24.0], [-18.0, -146.0, 28.0], [72.0, -144.0, 25.0]]:
		var sphere := SphereMesh.new()
		sphere.radius = float(tree[2])
		sphere.height = float(tree[2]) * 1.7
		sphere.radial_segments = 14
		sphere.rings = 8
		_add_mesh(shell, "OutdoorCanopy", sphere, outer_foliage, Transform3D(Basis.IDENTITY, Vector3(float(tree[0]), 26.0, float(tree[1]))), false)


func _build_windowsill() -> void:
	var sill := Node3D.new()
	sill.name = "SunlitWindowsill"
	_root.add_child(sill)
	var sill_w := SILL_X_MAX - SILL_X_MIN
	var sill_d := SILL_Z_FRONT - SILL_Z_BACK
	var sill_cx := (SILL_X_MIN + SILL_X_MAX) * 0.5
	var sill_cz := (SILL_Z_BACK + SILL_Z_FRONT) * 0.5
	var sill_mat := _mat("sill_maple", Color("d7a76c"), 0.78)
	var sill_edge := _mat("sill_edge", Color("b98449"), 0.80)

	_add_box(sill, "WindowsillDeck", Vector3(sill_w, 2.4, sill_d), Vector3(sill_cx, SILL_Y - 1.2, sill_cz), sill_mat, Vector3.ZERO, true, true, true)
	_add_box(sill, "WindowsillFrontLip", Vector3(sill_w + 1.0, 0.7, 1.2), Vector3(sill_cx, SILL_Y - 0.35, SILL_Z_FRONT + 0.4), sill_edge, Vector3.ZERO, false, false, true)
	for corbel_x: float in [-102.0, -64.0, -24.0, 16.0, 56.0, 96.0]:
		_add_box(sill, "WindowsillCorbel", Vector3(3.2, 9.0, 16.0), Vector3(corbel_x, SILL_Y - 6.8, -104.0), _mat("corbel_wood", Color("a97445"), 0.84), Vector3.ZERO, true, false, true)
	for stop_x: float in [SILL_X_MIN - 1.0, SILL_X_MAX + 1.0]:
		_add_box(sill, "WindowsillStop", Vector3(2.0, 4.2, sill_d), Vector3(stop_x, SILL_Y + 2.1, sill_cz), sill_edge, Vector3.ZERO, true, false, false)

	_build_flowerpot(sill, Vector3(16.0, SILL_Y, -101.0), 1.0)
	_build_flowerpot(sill, Vector3(76.0, SILL_Y, -103.0), 0.68)
	_build_water_glass(sill, Vector3(-62.0, SILL_Y, -101.0))
	_build_lookout_landmark(sill, LOOKOUT_POS)
	_build_pencil(sill, Vector3(-92.0, SILL_Y + 1.15, -100.0), Vector3(0.0, 0.42, PI * 0.5), 24.0, 1.15, CORAL)
	var pink := Color("e4938c")
	var eraser := _destructible(sill, "WindowsillEraser", Vector3(-84.0, SILL_Y + 1.2, -92.0), Vector2(8.0, 4.6), 8500.0, pink)
	_add_box(eraser.intact_visual, "EraserCore", Vector3(8.0, 2.4, 4.6), Vector3.ZERO, _mat("eraser_pink", pink, 0.90), Vector3(0.0, -0.35, 0.0), true)
	_add_box(eraser.intact_visual, "WindowsillEraserSleeve", Vector3(4.2, 2.52, 4.75), Vector3(1.5, 0.0, -0.6), _mat("eraser_sleeve", Color("3d6c82"), 0.86), Vector3(0.0, -0.35, 0.0), true, false, false)


func _build_flowerpot(parent: Node3D, base_pos: Vector3, s: float) -> void:
	var pot := _destructible(parent, "TerracottaPot", base_pos, Vector2.ONE * 16.0 * s, 20000.0, TERRACOTTA).intact_visual
	var clay := _mat("terracotta", TERRACOTTA, 0.88)
	var clay_rim := _mat("terracotta_rim", Color("d4714b"), 0.86)
	var soil := _mat("soil", Color("4d3625"), 0.96)
	_add_cylinder(pot, "PotBody", 7.8 * s, 5.6 * s, 11.4 * s, Vector3(0.0, 5.7 * s, 0.0), clay, Vector3.ZERO, 24, true, true)
	_add_cylinder(pot, "PotRim", 8.6 * s, 8.3 * s, 2.4 * s, Vector3(0.0, 11.2 * s, 0.0), clay_rim, Vector3.ZERO, 24, true, true)
	_add_cylinder(pot, "PotSoil", 7.4 * s, 7.4 * s, 0.5 * s, Vector3(0.0, 11.9 * s, 0.0), soil, Vector3.ZERO, 18, false, false)
	var stem_mat := _mat("plant_stem", Color("3f703d"), 0.86)
	var leaf_a := _mat("plant_leaf_a", LEAF, 0.80)
	var leaf_b := _mat("plant_leaf_b", LEAF_BRIGHT, 0.78)
	for i in range(10):
		var angle := TAU * float(i) / 10.0 + 0.25
		var lean := 0.34 if i % 2 == 0 else 0.56
		var height := (18.0 if i % 2 == 0 else 13.5) * s
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var stem_top := dir * sin(lean) * height + Vector3.UP * (11.8 * s + cos(lean) * height)
		var stem_mid := (Vector3(0.0, 11.8 * s, 0.0) + stem_top) * 0.5
		var rot := Basis(Quaternion(Vector3.UP, (stem_top - Vector3(0.0, 11.8 * s, 0.0)).normalized()))
		var stem := CylinderMesh.new()
		stem.top_radius = 0.28 * s
		stem.bottom_radius = 0.48 * s
		stem.height = height
		stem.radial_segments = 8
		_add_mesh(pot, "PlantStem", stem, stem_mat, Transform3D(rot, stem_mid), false)
		var leaf := SphereMesh.new()
		leaf.radius = (3.4 if i % 2 == 0 else 2.8) * s
		leaf.height = 1.1 * s
		leaf.radial_segments = 12
		leaf.rings = 6
		var leaf_basis := Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, -0.45) * Basis.from_scale(Vector3(1.65, 0.45, 0.95))
		_add_mesh(pot, "PlantLeaf", leaf, leaf_a if i % 2 == 0 else leaf_b, Transform3D(leaf_basis, stem_top + dir * 2.2 * s), true)


func _build_water_glass(parent: Node3D, base_pos: Vector3) -> void:
	var glass := _destructible(parent, "WaterGlass", base_pos, Vector2(11.6, 11.6), 8000.0, Color("acd8dd")).intact_visual
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.92, 0.97, 0.99, 0.26)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.12
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.76, 0.92, 0.96, 0.34)
	water_mat.emission_enabled = true
	water_mat.emission = Color("d8f3f6")
	water_mat.emission_energy_multiplier = 0.20
	water_mat.roughness = 0.10
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.98, 0.99, 1.0, 0.58)
	rim_mat.roughness = 0.08
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.65)
	bubble_mat.emission_enabled = true
	bubble_mat.emission = Color("ffffff")
	bubble_mat.emission_energy_multiplier = 0.55
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_add_cylinder(glass, "GlassBase", 4.9, 4.7, 1.2, Vector3(0.0, 0.6, 0.0), rim_mat, Vector3.ZERO, 24, true, false)
	_add_cylinder(glass, "GlassWall", 5.8, 4.8, 18.4, Vector3(0.0, 9.2, 0.0), glass_mat, Vector3.ZERO, 28, true, false)
	_add_cylinder(glass, "WaterBody", 5.3, 4.5, 13.8, Vector3(0.0, 8.0, 0.0), water_mat, Vector3.ZERO, 24, false, false)
	var rim := TorusMesh.new()
	rim.inner_radius = 5.6
	rim.outer_radius = 5.95
	rim.rings = 24
	rim.ring_segments = 8
	_add_mesh(glass, "GlassTopRim", rim, rim_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 18.4, 0.0)), false)
	var water_ring := TorusMesh.new()
	water_ring.inner_radius = 5.15
	water_ring.outer_radius = 5.38
	water_ring.rings = 24
	water_ring.ring_segments = 6
	_add_mesh(glass, "WaterMeniscus", water_ring, rim_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 14.9, 0.0)), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4088
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.34
	bubble_mesh.height = 0.68
	bubble_mesh.radial_segments = 8
	bubble_mesh.rings = 4
	for i in range(22):
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(0.6, 4.3)
		var y := rng.randf_range(2.2, 13.8)
		var bs := rng.randf_range(0.45, 1.35)
		_add_mesh(glass, "WaterBubble", bubble_mesh, bubble_mat, Transform3D(Basis.from_scale(Vector3.ONE * bs), Vector3(cos(angle) * radius, y, sin(angle) * radius)), false)


func _build_lookout_landmark(parent: Node3D, pos: Vector3) -> void:
	var beacon := Node3D.new()
	beacon.name = "WindowsillLookout"
	beacon.position = pos
	parent.add_child(beacon)
	var brass := _mat("lookout_brass", GOLD, 0.28, 0.65)
	brass.emission_enabled = true
	brass.emission = Color("f6c858")
	brass.emission_energy_multiplier = 0.22
	var glow_ring := StandardMaterial3D.new()
	glow_ring.albedo_color = Color(1.0, 0.96, 0.84, 0.88)
	glow_ring.emission_enabled = true
	glow_ring.emission = Color("fff2c6")
	glow_ring.emission_energy_multiplier = 0.85
	glow_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add_cylinder(beacon, "LookoutCone", 0.38, 1.55, 3.8, Vector3(0.0, 1.9, 0.0), brass, Vector3.ZERO, 20, true, true)
	_add_cylinder(beacon, "LookoutLens", 0.42, 0.56, 1.9, Vector3(0.0, 3.65, 0.45), _mat("lookout_dark", Color("664522"), 0.4, 0.4), Vector3(1.18, 0.0, 0.0), 14, false, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 4.2
	ring.outer_radius = 4.65
	ring.rings = 32
	ring.ring_segments = 8
	_add_mesh(beacon, "LookoutRing", ring, glow_ring, Transform3D(Basis.from_scale(Vector3(1.0, 0.16, 1.0)), Vector3(0.0, 0.08, 0.0)), false)


func _build_patchwork_quilt() -> void:
	var quilt := Node3D.new()
	quilt.name = "PatchworkQuilt"
	_root.add_child(quilt)
	var quilt_mat := _textured_mat("quilt_wall", PATCHWORK_QUILT, Vector3(4.5, 2.2, 1.0), 0.93)
	var roll_mat := _textured_mat("quilt_roll", PATCHWORK_QUILT, Vector3(5.0, 1.2, 1.0), 0.92)
	_add_box(quilt, "QuiltWallDrape", Vector3(1.8, 68.0, 154.0), Vector3(-HALF_X + 1.4, 42.0, 0.0), quilt_mat, Vector3.ZERO, false, false, false)
	_add_cylinder(quilt, "QuiltBolster", 4.6, 4.6, 154.0, Vector3(-HALF_X + 5.6, 4.6, 0.0), roll_mat, Vector3(PI * 0.5, 0.0, 0.0), 24, true, true)
	var spiral_mat := _mat("quilt_end", Color("ebd9b7"), 0.92)
	for end_z: float in [-77.1, 77.1]:
		_add_cylinder(quilt, "QuiltRollCap", 4.2, 4.2, 0.3, Vector3(-HALF_X + 5.6, 4.6, end_z), spiral_mat, Vector3(PI * 0.5, 0.0, 0.0), 20, false, false)


func _build_carpet_meadow() -> void:
	var meadow := Node3D.new()
	meadow.name = "CarpetMeadow"
	_root.add_child(meadow)
	var rug_mat := _textured_mat("striped_rug", STRIPED_RUG, Vector3(1.0, 1.0, 1.0), 0.96)
	_add_box(meadow, "StripedRug", Vector3(92.0, 0.07, 98.0), Vector3(-74.0, 0.035, 5.0), rug_mat, Vector3.ZERO, false, false, false)

	_build_arch_tunnel(meadow, Vector3(-66.0, 0.0, 8.0), 17.6, 8.8, 22.0)

	_build_giant_button(meadow, Vector3(-44.0, 0.0, 26.0), 4.6, CORAL)
	_build_giant_button(meadow, Vector3(-84.0, 0.0, -34.0), 3.4, TEAL)
	_build_thread_spool(meadow, Vector3(-98.0, 0.0, 14.0), 5.2, 11.4, CORAL)
	_build_thread_spool(meadow, Vector3(-112.0, 0.0, -14.0), 4.4, 9.4, TEAL)

	var block := _destructible(meadow, "CarpetToyBlockRed", Vector3(-96.0, 0.0, -42.0), Vector2(15.4, 9.9), 20000.0, CORAL)
	block.rotation.y = 0.14
	_add_box(block.intact_visual, "BlockCore", Vector3(15.0, 9.5, 9.5), Vector3(0.0, 4.75, 0.0), _mat("block_red", CORAL, 0.85), Vector3.ZERO, true)
	_add_box(block.intact_visual, "CarpetToyBlockTrim", Vector3(15.4, 2.2, 9.9), Vector3(0.0, 8.2, 0.0), _mat("block_cream", CREAM, 0.86), Vector3.ZERO, true, false, false)

	var cone_trees := [
		[Vector3(-51.0, 0.0, 24.0), 4.2, SAGE],
		[Vector3(-47.0, 0.0, 17.0), 3.1, TEAL],
		[Vector3(-81.0, 0.0, 24.0), 4.6, TEAL],
		[Vector3(-85.0, 0.0, 15.0), 3.2, CORAL],
		[Vector3(-83.0, 0.0, -8.0), 4.1, SAGE],
		[Vector3(-50.0, 0.0, -12.0), 3.8, TEAL],
		[Vector3(-42.0, 0.0, -26.0), 4.4, SAGE],
		[Vector3(-90.0, 0.0, 39.0), 3.7, OCHRE],
		[Vector3(-56.0, 0.0, 42.0), 3.4, CORAL],
	]
	for entry: Array in cone_trees:
		_build_cone_tree(meadow, entry[0], float(entry[1]), entry[2])


func _build_arch_tunnel(parent: Node3D, center: Vector3, span: float, height: float, length: float) -> void:
	var tunnel := _destructible(parent, "CardboardArchTunnel", center, Vector2(span, length), 18000.0, Color("b98654"), &"wall_hit", &"wall_collapse").intact_visual
	var outer_mat := _textured_mat("arch_outer", CORRUGATED_ARCH, Vector3(1.0, 1.8, 1.0), 0.90)
	var segments := 16
	var thickness := 0.85
	var rx := span * 0.5
	var ry := height
	for i in range(segments):
		var a0 := PI * float(i) / float(segments)
		var a1 := PI * float(i + 1) / float(segments)
		var p0 := Vector2(cos(a0) * rx, sin(a0) * ry)
		var p1 := Vector2(cos(a1) * rx, sin(a1) * ry)
		var seg_len := p0.distance_to(p1) + 0.14
		var mid := (p0 + p1) * 0.5
		var tangent := (p1 - p0).normalized()
		var angle := atan2(tangent.y, tangent.x)
		var pose := Transform3D(Basis(Vector3.BACK, angle), Vector3(mid.x, mid.y, 0.0))
		var plank := BoxMesh.new()
		plank.size = Vector3(seg_len, thickness, length)
		_add_mesh(tunnel, "ArchSeg", plank, outer_mat, pose, true)
		var shape := BoxShape3D.new()
		shape.size = Vector3(seg_len, thickness, length)
		_add_collision(tunnel, "ArchSeg", shape, pose)
		if i == 0 or i == segments - 1:
			var foot_x := rx if i == 0 else -rx
			_add_box(tunnel, "ArchFoot", Vector3(1.4, 0.5, length + 0.4), Vector3(foot_x, 0.25, 0.0), _mat("arch_foot", OAK_TRIM, 0.86), Vector3.ZERO, false, false, false)


func _build_giant_button(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var btn := Node3D.new()
	btn.name = "GiantButton"
	btn.position = pos
	parent.add_child(btn)
	var mat := _mat("button_" + color.to_html(), color, 0.42)
	var rim_mat := _mat("button_rim_" + color.to_html(), color.lightened(0.10), 0.38)
	var hole_mat := _mat("button_hole", OAK_DARK.darkened(0.35), 0.95)
	_add_cylinder(btn, "ButtonDisc", radius, radius * 1.03, 0.34, Vector3(0.0, 0.17, 0.0), mat, Vector3.ZERO, 24, false, true)
	var rim := TorusMesh.new()
	rim.inner_radius = radius * 0.80
	rim.outer_radius = radius * 1.02
	rim.rings = 24
	rim.ring_segments = 8
	_add_mesh(btn, "ButtonRim", rim, rim_mat, Transform3D(Basis.from_scale(Vector3(1.0, 0.34, 1.0)), Vector3(0.0, 0.36, 0.0)), true)
	for hx: float in [-1.0, 1.0]:
		for hz: float in [-1.0, 1.0]:
			_add_cylinder(btn, "ButtonHole", radius * 0.13, radius * 0.13, 0.40, Vector3(hx * radius * 0.24, 0.19, hz * radius * 0.24), hole_mat, Vector3.ZERO, 10, false, false)


func _build_thread_spool(parent: Node3D, pos: Vector3, radius: float, height: float, thread_color: Color) -> void:
	var spool := _destructible(parent, "ThreadSpool", pos, Vector2.ONE * radius * 2.0, 18000.0, thread_color).intact_visual
	var wood := _mat("spool_wood", MAPLE, 0.80)
	var thread := _mat("spool_thread_" + thread_color.to_html(), thread_color, 0.90)
	_add_cylinder(spool, "SpoolBottom", radius, radius, 1.2, Vector3(0.0, 0.6, 0.0), wood, Vector3.ZERO, 20, true, true)
	_add_cylinder(spool, "SpoolCore", radius * 0.80, radius * 0.80, height - 2.4, Vector3(0.0, height * 0.5, 0.0), thread, Vector3.ZERO, 20, true, true)
	_add_cylinder(spool, "SpoolTop", radius, radius, 1.2, Vector3(0.0, height - 0.6, 0.0), wood, Vector3.ZERO, 20, true, true)
	_add_cylinder(spool, "SpoolBore", radius * 0.28, radius * 0.28, 0.3, Vector3(0.0, height + 0.04, 0.0), _mat("spool_bore", OAK_DARK, 0.92), Vector3.ZERO, 14, false, false)


func _build_cone_tree(parent: Node3D, pos: Vector3, height: float, color: Color) -> void:
	var tree := _destructible(parent, "ToyConeTree", pos, Vector2.ONE * height * 0.68, 7000.0, color, &"trunk_hit", &"trunk_break").intact_visual
	_add_cylinder(tree, "Trunk", 0.34, 0.42, height * 0.28, Vector3(0.0, height * 0.14, 0.0), _mat("toy_trunk", OAK_TRIM, 0.84), Vector3.ZERO, 10, true, true)
	var canopy := _add_cylinder(tree, "Canopy", 0.06, height * 0.34, height * 0.82, Vector3(0.0, height * 0.62, 0.0), _mat("cone_tree_" + color.to_html(), color, 0.80), Vector3.ZERO, 14, false, true)
	_add_collision(tree, "Canopy", canopy.mesh.create_convex_shape(), canopy.transform)


func _build_block_canyon() -> void:
	var canyon := Node3D.new()
	canyon.name = "BlockCanyon"
	_root.add_child(canyon)
	var s := 8.2
	var blocks := [
		[Vector3(-19.5, 0.0, 22.0), "W", TEAL, 0.05],
		[Vector3(-11.0, 0.0, 22.0), "W", SAGE, -0.03],
		[Vector3(-15.5, 0.0, 12.2), "A", CORAL, 0.08],
		[Vector3(-20.0, 0.0, 2.4), "T", TEAL, -0.06],
		[Vector3(-15.2, s, 22.0), "M", SAGE, 0.02],
		[Vector3(-15.5, s, 12.2), "B", OCHRE, -0.04],
		[Vector3(28.0, 0.0, 24.0), "A", CORAL, -0.04],
		[Vector3(36.5, 0.0, 24.0), "T", TEAL, 0.03],
		[Vector3(45.0, 0.0, 24.0), "I", OCHRE, -0.05],
		[Vector3(29.5, 0.0, 13.8), "C", SAGE, 0.06],
		[Vector3(38.0, 0.0, 13.8), "E", TEAL, -0.02],
		[Vector3(46.5, 0.0, 13.8), "E", NAVY, 0.04],
		[Vector3(33.5, 0.0, 3.8), "S", CORAL, -0.07],
		[Vector3(42.2, 0.0, 3.8), "D", OCHRE, 0.05],
		[Vector3(32.2, s, 24.0), "B", CORAL, 0.02],
		[Vector3(40.7, s, 24.0), "B", OCHRE, -0.03],
		[Vector3(35.8, s, 13.8), "M", TEAL, 0.05],
		[Vector3(44.2, s, 13.8), "S", SAGE, -0.04],
		[Vector3(36.4, s * 2.0, 24.0), "W", OCHRE, 0.03],
	]
	var bodies: Array[DestructibleProp] = []
	for b: Array in blocks:
		bodies.append(_build_alphabet_block(canyon, b[0], s, b[1], b[2], float(b[3])))
	var supports := {4: [0, 1], 5: [2], 14: [6, 7], 15: [7, 8], 16: [9, 10], 17: [10, 11], 18: [14, 15]}
	for upper: int in supports:
		for lower: int in supports[upper]:
			bodies[lower].dependents.append(bodies[upper])
	bodies[4].dependents.append(_build_roof_prism(canyon, Vector3(-15.2, s * 2.0, 22.0), s * 1.06, 5.4, CORAL, 0.02))
	bodies[18].dependents.append(_build_roof_prism(canyon, Vector3(36.4, s * 3.0, 24.0), s * 1.06, 5.6, CORAL, 0.03))
	bodies[17].dependents.append(_build_roof_prism(canyon, Vector3(44.2, s * 2.0, 13.8), s * 1.02, 5.2, CORAL, -0.04))

	_build_pencil(canyon, Vector3(-25.0, 17.5, 13.0), Vector3(0.08, 0.0, -0.06), 35.0, 1.35, OCHRE)
	_build_pencil(canyon, Vector3(51.5, 18.5, 19.0), Vector3(-0.07, 0.0, 0.05), 37.0, 1.4, CORAL)
	_build_pencil(canyon, Vector3(25.5, 15.0, 6.0), Vector3(0.05, 0.0, 0.07), 30.0, 1.25, TEAL)
	_build_pencil(canyon, Vector3(38.0, 1.15, 36.5), Vector3(0.0, 0.48, PI * 0.5), 24.0, 1.15, CORAL)
	_build_pencil(canyon, Vector3(-24.0, 1.1, 34.0), Vector3(0.0, -0.58, PI * 0.5), 22.0, 1.1, SAGE)

	_build_giant_button(canyon, Vector3(20.0, 0.0, 28.0), 3.6, TEAL)
	var static_marbles := [
		[Vector3(-5.0, 1.65, 29.0), 1.65, Color("b82c25")],
		[Vector3(23.5, 1.45, 19.5), 1.45, Color("2e7e4f")],
		[Vector3(-12.5, 1.35, -3.5), 1.35, Color("e3a033")],
	]
	for m: Array in static_marbles:
		var sphere := SphereMesh.new()
		sphere.radius = float(m[1])
		sphere.height = float(m[1]) * 2.0
		sphere.radial_segments = 18
		sphere.rings = 10
		var marble_mat := _mat("marble_" + (m[2] as Color).to_html(), m[2], 0.14, 0.15)
		_add_mesh(canyon, "GiantMarble", sphere, marble_mat, Transform3D(Basis.IDENTITY, m[0]), true)


func _build_alphabet_block(parent: Node3D, base_pos: Vector3, size: float, letter: String, accent: Color, yaw: float) -> DestructibleProp:
	var body := _destructible(parent, "AlphabetBlock_" + letter, base_pos + Vector3.UP * size * 0.5, Vector2.ONE * size, 18000.0, accent)
	body.rotation.y = yaw
	var block := body.intact_visual
	var wood := _mat("block_maple", MAPLE, 0.80)
	var panel := _mat("block_panel_" + accent.to_html(), accent, 0.84)
	_add_box(block, "BlockCore", Vector3(size, size, size), Vector3.ZERO, wood, Vector3.ZERO, true, false, true)
	var inset := size * 0.78
	_add_box(block, "PanelFB", Vector3(inset, inset, size + 0.08), Vector3.ZERO, panel, Vector3.ZERO, false, false, false)
	_add_box(block, "PanelLR", Vector3(size + 0.08, inset, inset), Vector3.ZERO, panel, Vector3.ZERO, false, false, false)
	_add_box(block, "PanelTop", Vector3(inset, 0.08, inset), Vector3(0.0, size * 0.5 + 0.02, 0.0), panel, Vector3.ZERO, false, false, false)
	var face_dist := size * 0.5 + 0.07
	var pixel := size * 0.0085
	_add_label(block, letter, Vector3(0.0, 0.0, face_dist), Vector3.ZERO, 96, pixel, CREAM)
	_add_label(block, letter, Vector3(0.0, 0.0, -face_dist), Vector3(0.0, PI, 0.0), 96, pixel, CREAM)
	_add_label(block, letter, Vector3(face_dist, 0.0, 0.0), Vector3(0.0, PI * 0.5, 0.0), 96, pixel, CREAM)
	_add_label(block, letter, Vector3(-face_dist, 0.0, 0.0), Vector3(0.0, -PI * 0.5, 0.0), 96, pixel, CREAM)
	return body


func _build_roof_prism(parent: Node3D, base_pos: Vector3, width: float, height: float, color: Color, yaw: float) -> DestructibleProp:
	var body := _destructible(parent, "RoofPrism", base_pos + Vector3.UP * height * 0.5, Vector2.ONE * width, 11000.0, color)
	body.rotation.y = yaw
	var prism := PrismMesh.new()
	prism.size = Vector3(width, height, width)
	_add_mesh(body.intact_visual, "Roof", prism, _mat("roof_" + color.to_html(), color, 0.84), Transform3D.IDENTITY)
	_add_collision(body.intact_visual, "Roof", prism.create_convex_shape(), Transform3D.IDENTITY)
	return body


func _build_pencil(parent: Node3D, pos: Vector3, rot: Vector3, length: float, radius: float, color: Color) -> void:
	var footprint := Vector2(length, radius * 2.0) if absf(rot.z) > 1.0 else Vector2.ONE * radius * 2.0
	var body := _destructible(parent, "ColoredPencil", pos, footprint, 8500.0, color, &"trunk_hit", &"trunk_break")
	body.rotation = rot
	var pencil := body.intact_visual
	var body_len := length * 0.78
	var cone_len := length * 0.16
	var tip_len := length * 0.06
	var barrel_mat := _mat("pencil_" + color.to_html(), color, 0.68)
	var wood_mat := _mat("pencil_wood", Color("e8c796"), 0.82)
	var ferrule_mat := _mat("pencil_brass", Color("d2b163"), 0.35, 0.55)
	var eraser_mat := _mat("pencil_eraser", Color("e5968e"), 0.88)
	_add_cylinder(pencil, "Barrel", radius, radius, body_len, Vector3.ZERO, barrel_mat, Vector3.ZERO, 6, true, true)
	_add_cylinder(pencil, "WoodCone", radius * 0.28, radius, cone_len, Vector3(0.0, (body_len + cone_len) * 0.5, 0.0), wood_mat, Vector3.ZERO, 12, true, true)
	_add_cylinder(pencil, "LeadTip", 0.04, radius * 0.28, tip_len, Vector3(0.0, body_len * 0.5 + cone_len + tip_len * 0.5, 0.0), barrel_mat, Vector3.ZERO, 10, true, false)
	_add_cylinder(pencil, "Ferrule", radius * 1.03, radius * 1.03, 1.4, Vector3(0.0, -body_len * 0.5 - 0.7, 0.0), ferrule_mat, Vector3.ZERO, 12, true, false)
	_add_cylinder(pencil, "Eraser", radius * 0.96, radius * 0.96, 1.8, Vector3(0.0, -body_len * 0.5 - 2.2, 0.0), eraser_mat, Vector3.ZERO, 12, true, false)


func _build_book_mountain() -> void:
	var mountain := Node3D.new()
	mountain.name = "BookMountainRuins"
	_root.add_child(mountain)

	_build_giant_book(mountain, "RedBookPlateau", Vector3(18.0, 0.0, -38.0), Vector3(36.0, 4.6, 32.0), CORAL, "WONDER TALES", 0.0, true)
	var note := _add_box(mountain, "FoldedPaperNote", Vector3(7.5, 0.16, 5.4), Vector3(25.0, 4.68, -44.0), _mat("paper_note", Color("fbf5e6"), 0.92), Vector3(0.0, 0.36, 0.0), false, false, false)
	_add_box(note, "FoldedPaperWing", Vector3(7.5, 0.14, 2.8), Vector3(0.0, 0.95, -2.2), _mat("paper_note", Color("fbf5e6"), 0.92), Vector3(0.68, 0.0, 0.0), false, false, false)
	_add_box(mountain, "RedBookRibbon", Vector3(2.4, 0.10, 9.0), Vector3(34.8, 4.65, -34.0), _mat("ribbon_gold", GOLD, 0.76), Vector3(0.0, 0.25, 0.0), false, false, false)
	_add_box(mountain, "RedBookRibbonDrop", Vector3(2.4, 4.5, 0.12), Vector3(36.05, 2.35, -34.0), _mat("ribbon_gold", GOLD, 0.76), Vector3(0.0, PI * 0.5, 0.0), false, false, false)

	_build_giant_book(mountain, "BotanyBaseBook", Vector3(-35.0, 0.0, -40.0), Vector3(40.0, 3.8, 38.0), OCHRE, "BOTANY", 0.0, true)
	_build_giant_book(mountain, "StarAtlasBook", Vector3(-35.0, 3.8, -40.0), Vector3(38.0, 3.8, 36.0), TEAL, "STAR ATLAS", 0.0, true)

	var cliff_base := _build_giant_book(mountain, "CliffBookBase", Vector3(38.0, 0.0, -70.0), Vector3(30.0, 4.8, 22.0), NAVY, "SEA STORIES", 0.10, false) as DestructibleProp
	var cliff_mid := _build_giant_book(mountain, "CliffBookMid", Vector3(37.0, 4.8, -71.0), Vector3(27.0, 4.4, 20.0), OCHRE, "ATLAS", -0.06, false) as DestructibleProp
	var cliff_top := _build_giant_book(mountain, "CliffBookTop", Vector3(38.5, 9.2, -71.5), Vector3(24.0, 4.2, 18.0), BURGUNDY, "FAIRY TALES", 0.14, false) as DestructibleProp
	cliff_base.dependents.append(cliff_mid)
	cliff_mid.dependents.append(cliff_top)

	_build_ruler_ramp(mountain, "RulerRamp1", Vector3(14.0, 0.0, 2.0), Vector3(14.0, 4.6, -22.0), 10.8, "NO. 12 MAPLE")
	_build_ruler_ramp(mountain, "BookBridgeRamp", Vector3(0.0, 4.6, -40.0), Vector3(-16.0, 7.6, -40.0), 11.2, "WORKSHOP RULER")
	_build_ruler_ramp(mountain, "RulerRamp2", Vector3(-34.0, 7.6, -56.0), Vector3(-34.0, SILL_Y, SILL_Z_FRONT), 10.8, "BORROWED WORKSHOP RULER - NO. 12 MAPLE")


func _build_giant_book(parent: Node3D, node_name: String, base_pos: Vector3, size: Vector3, cover_color: Color, title: String, yaw: float, drivable: bool) -> Node3D:
	var holder: Node3D
	var book: Node3D
	if drivable:
		holder = Node3D.new()
		holder.name = node_name
		holder.position = base_pos
		parent.add_child(holder)
		book = holder
	else:
		var prop := _destructible(parent, node_name, base_pos, Vector2(size.x, size.z), 40000.0, cover_color, &"wall_hit", &"wall_collapse")
		holder = prop
		book = prop.intact_visual
	holder.rotation.y = yaw
	var cover := _mat("book_" + cover_color.to_html(), cover_color, 0.80)
	var gold_inlay := _mat("book_gold", GOLD, 0.45, 0.35)
	var pages := _textured_mat("book_pages", BOOK_PAGES, Vector3(1.0, 2.0, 1.0), 0.92)
	var board_t := 0.38
	var spine_w := 1.4

	_add_box(book, "BottomBoard", Vector3(size.x, board_t, size.z), Vector3(0.0, board_t * 0.5, 0.0), cover, Vector3.ZERO, false, false, true)
	_add_box(book, "TopBoard", Vector3(size.x, board_t, size.z), Vector3(0.0, size.y - board_t * 0.5, 0.0), cover, Vector3.ZERO, false, false, true)
	_add_box(book, "Pages", Vector3(size.x - 1.6, size.y - board_t * 2.0, size.z - 1.6), Vector3(0.5, size.y * 0.5, 0.0), pages, Vector3.ZERO, false, false, true)
	_add_box(book, "Spine", Vector3(spine_w, size.y, size.z), Vector3(-size.x * 0.5 + spine_w * 0.5, size.y * 0.5, 0.0), cover.duplicate(), Vector3.ZERO, false, false, true)
	for band_z: float in [-size.z * 0.36, -size.z * 0.12, size.z * 0.12, size.z * 0.36]:
		_add_box(book, "SpineBand", Vector3(spine_w + 0.18, size.y + 0.04, 0.65), Vector3(-size.x * 0.5 + spine_w * 0.46, size.y * 0.5, band_z), gold_inlay, Vector3.ZERO, false, false, false)

	for edge_x: float in [-size.x * 0.42, size.x * 0.42]:
		_add_box(book, "InlayV", Vector3(0.35, 0.05, size.z * 0.82), Vector3(edge_x, size.y + 0.025, 0.0), gold_inlay, Vector3.ZERO, false, false, false)
	for edge_z: float in [-size.z * 0.41, size.z * 0.41]:
		_add_box(book, "InlayH", Vector3(size.x * 0.84, 0.05, 0.35), Vector3(0.0, size.y + 0.025, edge_z), gold_inlay, Vector3.ZERO, false, false, false)
	_add_label(book, title, Vector3(0.5, size.y + 0.06, -size.z * 0.14), Vector3(-PI * 0.5, 0.0, 0.0), 112, 0.042, Color("f6e0a2"))

	var shape := BoxShape3D.new()
	shape.size = size
	_add_collision(book, node_name, shape, Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5), drivable)
	return holder


func _build_ruler_ramp(parent: Node3D, node_name: String, bottom_edge: Vector3, top_edge: Vector3, width: float, inscription: String) -> void:
	var ramp := Node3D.new()
	ramp.name = node_name
	parent.add_child(ramp)
	var span := top_edge - bottom_edge
	var horiz := Vector3(span.x, 0.0, span.z)
	var run := horiz.length()
	var rise := span.y
	var length := sqrt(run * run + rise * rise)
	var forward := horiz.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var slope_dir := span.normalized()
	var up := right.cross(slope_dir).normalized()
	var ramp_basis := Basis(right, up, -slope_dir)
	var thickness := 0.58
	var mid := (bottom_edge + top_edge) * 0.5 - up * (thickness * 0.5)
	var pose := Transform3D(ramp_basis, mid)
	var shifted_pose := pose * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.45))

	var ruler_mat := _textured_mat("maple_ruler", MAPLE_RULER, Vector3(1.0, 1.0, 1.0), 0.88)
	var body_mat := _mat("ruler_body", Color("d5a764"), 0.88)
	var rail_mat := _mat("ruler_rail", Color("b86f3c"), 0.72)
	var post_mat := _mat("ruler_post", OAK_DARK, 0.78)

	var deck := BoxMesh.new()
	deck.size = Vector3(width, thickness, length + 0.9)
	_add_mesh(ramp, "RulerDeck", deck, body_mat, shifted_pose, true)
	var face := PlaneMesh.new()
	face.size = Vector2(width - 0.12, length + 0.4)
	_add_mesh(ramp, "RulerFace", face, ruler_mat, pose * Transform3D(Basis.IDENTITY, Vector3(0.0, thickness * 0.5 + 0.014, 0.2)), false)

	var body := StaticBody3D.new()
	body.name = node_name + "Body"
	_mark_driving_terrain(body)
	body.transform = shifted_pose
	var col_shape := BoxShape3D.new()
	col_shape.size = Vector3(width, thickness, length + 0.9)
	var col := CollisionShape3D.new()
	col.shape = col_shape
	body.add_child(col)
	ramp.add_child(body)

	var label := Label3D.new()
	label.text = inscription
	label.font = BODY_FONT
	label.font_size = 72
	label.pixel_size = 0.020
	label.modulate = Color("3b2210")
	label.outline_size = 0
	label.shaded = true
	label.transform = Transform3D(ramp_basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), mid + up * (thickness * 0.5 + 0.035))
	ramp.add_child(label)

	var marks := 6
	for idx in range(marks):
		var t := (float(idx) + 0.5) / float(marks)
		var mark_pos := bottom_edge.lerp(top_edge, t) + up * 0.04 - right * (width * 0.27)
		var num := Label3D.new()
		num.text = str(12 + idx)
		num.font = BODY_FONT
		num.font_size = 64
		num.pixel_size = 0.017
		num.modulate = Color("2f1b0c")
		num.outline_size = 0
		num.shaded = true
		num.transform = Transform3D(ramp_basis * Basis(Vector3.RIGHT, -PI * 0.5), mark_pos)
		ramp.add_child(num)

	var rail_body := StaticBody3D.new()
	rail_body.name = node_name + "Rails"
	rail_body.transform = pose
	ramp.add_child(rail_body)
	for side: float in [-1.0, 1.0]:
		var rail_x := side * (width * 0.5 - 0.16)
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.24, 0.24, length)
		_add_mesh(ramp, "GuardRail", rail_mesh, rail_mat, pose * Transform3D(Basis.IDENTITY, Vector3(rail_x, thickness * 0.5 + 0.56, 0.0)), false)
		var curb_shape := BoxShape3D.new()
		curb_shape.size = Vector3(0.32, 0.62, length)
		var curb_col := CollisionShape3D.new()
		curb_col.shape = curb_shape
		curb_col.position = Vector3(rail_x, thickness * 0.5 + 0.31, 0.0)
		rail_body.add_child(curb_col)
		for p in range(5):
			var pz := lerpf(-length * 0.44, length * 0.44, float(p) / 4.0)
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.22, 0.62, 0.22)
			_add_mesh(ramp, "RailPost", post_mesh, post_mat, pose * Transform3D(Basis.IDENTITY, Vector3(rail_x, thickness * 0.5 + 0.31, pz)), false)


func _build_under_desk_valley() -> void:
	var valley := Node3D.new()
	valley.name = "UnderDeskValley"
	_root.add_child(valley)
	var desk_wood := _mat("desk_wood", Color("6f4729"), 0.82)
	var desk_dark := _mat("desk_dark", Color("57351e"), 0.85)
	var desk_y := 32.0

	_add_box(valley, "DeskTabletop", Vector3(82.0, 4.0, 140.0), Vector3(93.0, desk_y + 2.0, -12.0), desk_wood, Vector3.ZERO, true, false, true)
	_add_box(valley, "DeskApronWest", Vector3(2.2, 4.8, 136.0), Vector3(55.0, desk_y - 2.4, -12.0), desk_dark, Vector3.ZERO, false, false, true)
	_add_box(valley, "DeskApronSouth", Vector3(78.0, 4.8, 2.2), Vector3(93.0, desk_y - 2.4, 54.0), desk_dark, Vector3.ZERO, false, false, true)
	_add_box(valley, "DeskApronNorth", Vector3(78.0, 4.8, 2.2), Vector3(93.0, desk_y - 2.4, -78.0), desk_dark, Vector3.ZERO, false, false, true)

	for leg_pos: Vector2 in [Vector2(62.0, -72.0), Vector2(62.0, 48.0), Vector2(124.0, -72.0), Vector2(124.0, 48.0)]:
		_build_desk_leg(valley, Vector3(leg_pos.x, 0.0, leg_pos.y), desk_y)

	_build_catenary_cable(valley, Vector3(62.0, 29.0, -72.0), Vector3(124.0, 29.0, -32.0), 11.5, 0.55)
	_build_catenary_cable(valley, Vector3(62.0, 29.0, 48.0), Vector3(124.0, 29.0, 10.0), 13.0, 0.62)
	_build_catenary_cable(valley, Vector3(62.0, 28.5, -18.0), Vector3(124.0, 28.5, 48.0), 12.2, 0.52)
	_build_catenary_cable(valley, Vector3(94.0, 29.5, -72.0), Vector3(92.0, 29.5, 48.0), 14.0, 0.48)

	_build_giant_book(valley, "BlueBookPlateau", Vector3(72.0, 0.0, -50.0), Vector3(32.0, 4.6, 28.0), Color("2f7d86"), "NIGHT SKY", 0.0, true)
	_build_ruler_ramp(valley, "RulerRamp3", Vector3(74.0, 0.0, -12.0), Vector3(74.0, 4.6, -36.0), 10.4, "NO. 12 MAPLE")

	_build_glowing_lamp(valley, Vector3(93.0, 0.0, -18.0))
	_build_stationery_box(valley, Vector3(88.0, 0.0, 8.0))
	_build_paperclip(valley, Vector3(104.0, 0.34, 24.0))

	var wonders := Node3D.new()
	wonders.name = "WondersBookLeaning"
	wonders.position = Vector3(119.0, 9.6, 28.0)
	wonders.rotation = Vector3(0.0, -0.32, 0.42)
	valley.add_child(wonders)
	var wonders_book := _build_giant_book(wonders, "WondersBook", Vector3(0.0, -9.0, 0.0), Vector3(5.2, 22.0, 26.0), BURGUNDY, "WONDERS", 0.0, false) as DestructibleProp
	_add_label(wonders_book.intact_visual, "WONDERS", Vector3(-2.75, 11.5, 0.0), Vector3(0.0, -PI * 0.5, 0.0), 104, 0.04, Color("f6e0a2"))

	var s := 7.6
	var block_o := _build_alphabet_block(valley, Vector3(114.0, 0.0, -4.0), s, "O", CORAL, -0.18)
	var block_p := _build_alphabet_block(valley, Vector3(114.5, 0.0, -13.0), s, "P", OCHRE, 0.12)
	var block_m := _build_alphabet_block(valley, Vector3(113.5, s, -8.5), s, "M", TEAL, -0.06)
	block_o.dependents.append(block_m)
	block_p.dependents.append(block_m)
	_build_alphabet_block(valley, Vector3(105.0, 0.0, -56.0), s, "S", SAGE, 0.24)


func _build_desk_leg(parent: Node3D, base_pos: Vector3, height: float) -> void:
	var leg := Node3D.new()
	leg.name = "DeskLeg"
	leg.position = base_pos
	parent.add_child(leg)
	var wood := _mat("desk_leg", Color("7a4c2b"), 0.80)
	var ring := _mat("desk_leg_ring", Color("5c371d"), 0.84)
	_add_cylinder(leg, "LegShaft", 4.1, 4.3, height, Vector3(0.0, height * 0.5, 0.0), wood, Vector3.ZERO, 20, true, true)
	for ry: float in [2.2, 5.2, 16.0, height - 3.0]:
		_add_cylinder(leg, "LegRing", 4.8, 4.8, 1.5, Vector3(0.0, ry, 0.0), ring, Vector3.ZERO, 20, false, false)


func _build_catenary_cable(parent: Node3D, a: Vector3, b: Vector3, sag: float, radius: float) -> void:
	var mat := _mat("cable_dark", DARK_CABLE, 0.65)
	var steps := 14
	var prev := a
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var next := a.lerp(b, t)
		next.y -= sin(t * PI) * sag
		var seg := next - prev
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = seg.length() + radius * 0.6
		cyl.radial_segments = 8
		cyl.rings = 0
		var rot := Basis(Quaternion(Vector3.UP, seg.normalized()))
		_add_mesh(parent, "CableSeg", cyl, mat, Transform3D(rot, (prev + next) * 0.5), false)
		prev = next


func _build_glowing_lamp(parent: Node3D, base_pos: Vector3) -> void:
	var body := _destructible(parent, "GlowingLampOrb", base_pos, Vector2.ONE * 9.6, 18000.0, Color("ffc65c"))
	var lamp := body.intact_visual
	_add_cylinder(lamp, "LampBase", 4.0, 4.8, 1.4, Vector3(0.0, 0.7, 0.0), _mat("lamp_base", Color("5e3d24"), 0.75), Vector3.ZERO, 20, true, true)
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color("ffe7a3")
	orb_mat.emission_enabled = true
	orb_mat.emission = Color("ffc65c")
	orb_mat.emission_energy_multiplier = 1.05
	orb_mat.roughness = 0.35
	var orb := SphereMesh.new()
	orb.radius = 4.6
	orb.height = 9.2
	orb.radial_segments = 24
	orb.rings = 14
	_add_mesh(lamp, "LampOrb", orb, orb_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.4, 0.0)), false)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.84, 0.44, 0.22)
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var halo := SphereMesh.new()
	halo.radius = 5.6
	halo.height = 11.2
	halo.radial_segments = 18
	halo.rings = 10
	_add_mesh(lamp, "LampHalo", halo, glow_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.4, 0.0)), false)
	var shape := SphereShape3D.new()
	shape.radius = 4.6
	_add_collision(lamp, "LampOrb", shape, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.4, 0.0)))
	var light := OmniLight3D.new()
	light.name = "LampGlow"
	light.position = Vector3(0.0, 6.4, 0.0)
	light.light_color = Color("ffcf78")
	light.light_energy = 1.9
	light.omni_range = 48.0
	light.omni_attenuation = 1.1
	lamp.add_child(light)
	body.light = light


func _build_stationery_box(parent: Node3D, base_pos: Vector3) -> void:
	var teal := Color("458686")
	var box := _destructible(parent, "StationeryBox", base_pos, Vector2(12.9, 10.7), 18000.0, teal).intact_visual
	_add_box(box, "BoxCore", Vector3(12.4, 4.6, 10.2), Vector3(0.0, 2.3, 0.0), _mat("stat_teal", teal, 0.72), Vector3.ZERO, true)
	var lid := _mat("stat_lid", Color("f4efe3"), 0.35)
	lid.emission_enabled = true
	lid.emission = Color("fff6dc")
	lid.emission_energy_multiplier = 0.24
	_add_box(box, "BoxLid", Vector3(12.9, 0.85, 10.7), Vector3(0.0, 4.95, 0.0), lid, Vector3.ZERO, true)


func _build_paperclip(parent: Node3D, center: Vector3) -> void:
	var clip := Node3D.new()
	clip.name = "GiantPaperclip"
	clip.position = center
	clip.rotation.y = 0.22
	parent.add_child(clip)
	var silver := _mat("paperclip_silver", Color("d2d8de"), 0.20, 0.88)
	var r := 0.34
	var segments := [
		[Vector3(-7.0, 0.0, -2.6), Vector3(6.8, 0.0, -2.6)],
		[Vector3(-7.0, 0.0, 2.6), Vector3(7.4, 0.0, 2.6)],
		[Vector3(-5.0, 0.0, -1.2), Vector3(6.8, 0.0, -1.2)],
		[Vector3(-5.0, 0.0, 1.2), Vector3(4.2, 0.0, 1.2)],
	]
	for seg: Array in segments:
		var p0: Vector3 = seg[0]
		var p1: Vector3 = seg[1]
		var dir := p1 - p0
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = dir.length()
		cyl.radial_segments = 10
		_add_mesh(clip, "ClipWire", cyl, silver, Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), (p0 + p1) * 0.5), true)
	_build_paperclip_arc(clip, Vector3(6.8, 0.0, 0.0), 2.6, -PI * 0.5, PI * 0.5, r, silver)
	_build_paperclip_arc(clip, Vector3(-7.0, 0.0, 0.0), 2.6, PI * 0.5, PI * 1.5, r, silver)
	_build_paperclip_arc(clip, Vector3(-5.0, 0.0, 0.0), 1.2, PI * 0.5, PI * 1.5, r, silver)
	_build_paperclip_arc(clip, Vector3(6.8, 0.0, -1.9), 0.7, -PI * 0.5, PI * 0.5, r, silver)


func _build_paperclip_arc(parent: Node3D, center: Vector3, arc_r: float, start_a: float, end_a: float, wire_r: float, mat: Material) -> void:
	var steps := 8
	for i in range(steps):
		var a0 := lerpf(start_a, end_a, float(i) / float(steps))
		var a1 := lerpf(start_a, end_a, float(i + 1) / float(steps))
		var p0 := center + Vector3(cos(a0) * arc_r, 0.0, sin(a0) * arc_r)
		var p1 := center + Vector3(cos(a1) * arc_r, 0.0, sin(a1) * arc_r)
		var dir := p1 - p0
		var cyl := CylinderMesh.new()
		cyl.top_radius = wire_r
		cyl.bottom_radius = wire_r
		cyl.height = dir.length() + wire_r * 0.6
		cyl.radial_segments = 8
		_add_mesh(parent, "ClipArc", cyl, mat, Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), (p0 + p1) * 0.5), true)


func _build_south_wall_corner() -> void:
	var corner := Node3D.new()
	corner.name = "SouthWallToys"
	_root.add_child(corner)
	var s := 8.0
	_build_alphabet_block(corner, Vector3(-36.0, 0.0, 104.0), s, "F", TEAL, 0.08)
	var block_u := _build_alphabet_block(corner, Vector3(-27.2, 0.0, 104.0), s, "U", CORAL, -0.05)
	_build_alphabet_block(corner, Vector3(-18.4, 0.0, 104.0), s, "N", OCHRE, 0.04)
	var block_c := _build_alphabet_block(corner, Vector3(-27.2, s, 104.0), s, "C", SAGE, 0.02)
	block_u.dependents.append(block_c)
	block_c.dependents.append(_build_roof_prism(corner, Vector3(-27.2, s * 2.0, 104.0), s * 1.05, 5.2, CORAL, 0.02))
	var story_base := _build_giant_book(corner, "SouthStoryBookBase", Vector3(-68.0, 0.0, 98.0), Vector3(32.0, 4.4, 22.0), NAVY, "TALES", -0.08, false) as DestructibleProp
	var story_top := _build_giant_book(corner, "SouthStoryBookTop", Vector3(-69.0, 4.4, 98.5), Vector3(28.0, 4.0, 20.0), BURGUNDY, "ATLAS", 0.06, false) as DestructibleProp
	story_base.dependents.append(story_top)
	_build_pencil(corner, Vector3(-12.0, 15.0, 105.0), Vector3(-0.08, 0.0, 0.06), 30.0, 1.25, OCHRE)
	_build_thread_spool(corner, Vector3(-48.0, 0.0, 103.0), 4.6, 10.0, TEAL)
