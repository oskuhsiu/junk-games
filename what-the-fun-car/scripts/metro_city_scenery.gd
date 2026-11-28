extends RefCounted

const Layout = preload("res://scripts/metro_city_layout.gd")
const AlderLayout = preload("res://scripts/port_alder_layout.gd")
const Textures = preload("res://scripts/metro_city_textures.gd")
const BreakableBuilding = preload("res://scripts/breakable_building.gd")
const DestructibleProp = preload("res://scripts/destructible_prop.gd")
const Asphalt = preload("res://scripts/course_asphalt.gdshader")
const SIGN_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")

const INK := Color("1d2d35")
const CHARCOAL := Color("2b353b")
const STEEL := Color("6d7a82")
const CREAM := Color("f3ebd6")
const GOLD := Color("eab43b")
const CORAL := Color("d3513a")
const TEAL := Color("2f827c")
const SAGE := Color("5f8969")
const LEAF := Color("46794f")
const LEAF_LIGHT := Color("62945e")
const WOOD := Color("7d5b42")
const CURB := Color("9f9b90")
const GLASS := Color("335a69")

var _root: Node3D
var _materials: Dictionary[String, StandardMaterial3D] = {}
var _color_batches: Dictionary[String, Dictionary] = {}
var _facade_batches: Array[Dictionary] = []
var _drawing_building: BreakableBuilding
var _box_arrays: Array
var _cyl_arrays: Array
var _crown_arrays: Array


func build(root: Node3D) -> void:
	_root = root
	var box := BoxMesh.new()
	_box_arrays = box.get_mesh_arrays()
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 10
	cyl.rings = 0
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	_cyl_arrays = cyl.get_mesh_arrays()
	var crown := CylinderMesh.new()
	crown.radial_segments = 8
	crown.rings = 0
	crown.top_radius = 0.32
	crown.bottom_radius = 0.50
	crown.height = 1.0
	_crown_arrays = crown.get_mesh_arrays()
	_facade_batches.clear()
	for i in range(6):
		_facade_batches.append(_empty_uv_batch())

	_build_ground_and_roads()
	_build_sidewalks_and_alleys()
	_build_road_markings()
	var building_colors := StandardMaterial3D.new()
	building_colors.vertex_color_use_as_albedo = true
	building_colors.vertex_color_is_srgb = true
	building_colors.roughness = 0.93
	var skybridge := _build_skybridge(building_colors)
	_build_buildings(skybridge, building_colors)
	_build_metro_plaza()
	_build_uptown_park()
	_build_street_furniture()
	_build_alley_details()
	_build_viaduct()
	_build_perimeter_barriers()
	_flush_batches()


func _empty_uv_batch() -> Dictionary:
	return {
		"v": PackedVector3Array(),
		"n": PackedVector3Array(),
		"uv": PackedVector2Array(),
		"idx": PackedInt32Array(),
	}


func _mat(key: String, color: Color, roughness := 0.86, metallic := 0.0, emission := Color.BLACK, emission_energy := 0.0) -> StandardMaterial3D:
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		m.metallic = metallic
		if emission_energy > 0.0:
			m.emission_enabled = true
			m.emission = emission
			m.emission_energy_multiplier = emission_energy
		_materials[key] = m
	return _materials[key]


func _build_ground_and_roads() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(720.0, 720.0)
	var asphalt := ShaderMaterial.new()
	asphalt.shader = Asphalt
	asphalt.set_shader_parameter("asphalt", Color("3a4248"))
	var ground := MeshInstance3D.new()
	ground.name = "MetroCityTerrain"
	ground.mesh = plane
	ground.material_override = asphalt
	_root.add_child(ground)

	var body := StaticBody3D.new()
	body.name = "MetroCityGroundBody"
	body.add_to_group(&"driving_terrain")
	if _root.for_vehicle_flight:
		body.collision_layer |= AlderLayout.FLIGHT_SURFACE_MASK
	var shape := BoxShape3D.new()
	shape.size = Vector3(720.0, 2.0, 720.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, -1.0, 0.0)
	body.add_child(col)
	ground.add_child(body)


func _build_sidewalks_and_alleys() -> void:
	var walk_batch := _empty_uv_batch()
	var cobble_batch := _empty_uv_batch()
	var slate_batch := _empty_uv_batch()
	var curb_h := 0.09

	for block in Layout.inner_blocks():
		var wr: Rect2 = block.walk_rect
		var mx: float = block.mx
		var mz: float = block.mz
		var ah := Layout.ALLEY_HALF
		var quads := [
			Rect2(wr.position.x, wr.position.y, (mx - ah) - wr.position.x, (mz - ah) - wr.position.y),
			Rect2(mx + ah, wr.position.y, wr.end.x - (mx + ah), (mz - ah) - wr.position.y),
			Rect2(wr.position.x, mz + ah, (mx - ah) - wr.position.x, wr.end.y - (mz + ah)),
			Rect2(mx + ah, mz + ah, wr.end.x - (mx + ah), wr.end.y - (mz + ah)),
		]
		for qr: Rect2 in quads:
			_add_top_slab(walk_batch, qr, curb_h, 3.6)
			_add_curb_rim(qr, curb_h)

	var outer_edge := 180.0 + Layout.OUTER_HALF
	var outer_limit := Layout.HALF_EXTENT + 10.0
	var spans := [
		[-outer_limit, -180.0 - Layout.OUTER_HALF],
		[-180.0 + Layout.OUTER_HALF, -60.0 - Layout.BOULEVARD_HALF],
		[-60.0 + Layout.BOULEVARD_HALF, 60.0 - Layout.BOULEVARD_HALF],
		[60.0 + Layout.BOULEVARD_HALF, 180.0 - Layout.OUTER_HALF],
		[180.0 + Layout.OUTER_HALF, outer_limit],
	]
	for span in spans:
		var a: float = span[0]
		var b: float = span[1]
		var len_s := b - a
		var r_n := Rect2(a, -outer_limit, len_s, outer_limit - outer_edge)
		var r_s := Rect2(a, outer_edge, len_s, outer_limit - outer_edge)
		_add_top_slab(walk_batch, r_n, curb_h, 3.6)
		_add_top_slab(walk_batch, r_s, curb_h, 3.6)
		_add_curb_rim(r_n, curb_h)
		_add_curb_rim(r_s, curb_h)
	for span_i in range(1, 4):
		var a: float = spans[span_i][0]
		var b: float = spans[span_i][1]
		var len_s := b - a
		var r_w := Rect2(-outer_limit, a, outer_limit - outer_edge, len_s)
		var r_e := Rect2(outer_edge, a, outer_limit - outer_edge, len_s)
		_add_top_slab(walk_batch, r_w, curb_h, 3.6)
		_add_top_slab(walk_batch, r_e, curb_h, 3.6)
		_add_curb_rim(r_w, curb_h)
		_add_curb_rim(r_e, curb_h)

	for alley in Layout.alleys():
		var rect: Rect2
		if alley.axis == "z":
			rect = Rect2(alley.coord - Layout.ALLEY_HALF, alley.start, Layout.ALLEY_HALF * 2.0, alley.end - alley.start)
		else:
			rect = Rect2(alley.start, alley.coord - Layout.ALLEY_HALF, alley.end - alley.start, Layout.ALLEY_HALF * 2.0)
		var target := cobble_batch if alley.cobble else slate_batch
		_add_top_slab(target, rect, 0.014, 3.2)

	var walk_mat := StandardMaterial3D.new()
	walk_mat.albedo_texture = Textures.sidewalk_tiles()
	walk_mat.roughness = 0.90
	_commit_batch(_root, "CitySidewalks", walk_batch, walk_mat, false)

	var cobble_mat := StandardMaterial3D.new()
	cobble_mat.albedo_texture = Textures.alley_cobble()
	cobble_mat.roughness = 0.92
	_commit_batch(_root, "OldTownAlleys", cobble_batch, cobble_mat, false)

	var slate_mat := _mat("alley_slate", Color("484d52"), 0.93)
	_commit_batch(_root, "ServiceAlleys", slate_batch, slate_mat, false)


func _add_top_slab(batch: Dictionary, rect: Rect2, y: float, tile_m: float) -> void:
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var verts: PackedVector3Array = batch.v
	var norms: PackedVector3Array = batch.n
	var uvs: PackedVector2Array = batch.uv
	var indices: PackedInt32Array = batch.idx
	var base := verts.size()
	verts.append_array(PackedVector3Array([
		Vector3(x0, y, z0), Vector3(x1, y, z0),
		Vector3(x1, y, z1), Vector3(x0, y, z1),
	]))
	norms.append_array(PackedVector3Array([
		Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP,
	]))
	var u0 := x0 / tile_m
	var u1 := x1 / tile_m
	var v0 := z0 / tile_m
	var v1 := z1 / tile_m
	uvs.append_array(PackedVector2Array([
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1),
	]))
	indices.append_array(PackedInt32Array([
		base, base + 1, base + 2, base, base + 2, base + 3
	]))
	batch.v = verts
	batch.n = norms
	batch.uv = uvs
	batch.idx = indices


func _add_curb_rim(rect: Rect2, h: float) -> void:
	var t := 0.24
	var cx := rect.get_center().x
	var cz := rect.get_center().y
	_batch_box("curb", CURB, Vector3(cx, h * 0.5, rect.position.y + t * 0.5), Vector3(rect.size.x, h, t))
	_batch_box("curb", CURB, Vector3(cx, h * 0.5, rect.end.y - t * 0.5), Vector3(rect.size.x, h, t))
	_batch_box("curb", CURB, Vector3(rect.position.x + t * 0.5, h * 0.5, cz), Vector3(t, h, rect.size.y))
	_batch_box("curb", CURB, Vector3(rect.end.x - t * 0.5, h * 0.5, cz), Vector3(t, h, rect.size.y))


func _build_road_markings() -> void:
	var y := 0.022
	var h := 0.012
	var coords := Layout.AVENUE_COORDS

	for ax in coords:
		var hw := Layout.avenue_half(ax)
		var segs := [[-Layout.BARRIER_LIMIT + 4.0, coords[0]], [coords[0], coords[1]], [coords[1], coords[2]], [coords[2], coords[3]], [coords[3], Layout.BARRIER_LIMIT - 4.0]]
		for s in segs:
			var a: float = s[0] + (16.5 if s[0] in coords else 0.0)
			var b: float = s[1] - (16.5 if s[1] in coords else 0.0)
			if b <= a + 2.0:
				continue
			var mid := (a + b) * 0.5
			var length := b - a
			for side: float in [-1.0, 1.0]:
				_batch_box("gold_paint", GOLD, Vector3(ax + side * 0.20, y, mid), Vector3(0.14, h, length))
				if hw > 10.0:
					var z := a + 3.0
					while z < b - 3.0:
						_batch_box("cream_paint", CREAM, Vector3(ax + side * 4.0, y, z), Vector3(0.13, h, 3.6))
						z += 8.5
				var p_edge := hw - 3.0
				_batch_box("cream_paint", CREAM, Vector3(ax + side * p_edge, y, mid), Vector3(0.11, h, length))

	for az in coords:
		var hd := Layout.avenue_half(az)
		var segs := [[-Layout.BARRIER_LIMIT + 4.0, coords[0]], [coords[0], coords[1]], [coords[1], coords[2]], [coords[2], coords[3]], [coords[3], Layout.BARRIER_LIMIT - 4.0]]
		for s in segs:
			var a: float = s[0] + (16.5 if s[0] in coords else 0.0)
			var b: float = s[1] - (16.5 if s[1] in coords else 0.0)
			if b <= a + 2.0:
				continue
			var mid := (a + b) * 0.5
			var length := b - a
			for side: float in [-1.0, 1.0]:
				_batch_box("gold_paint", GOLD, Vector3(mid, y, az + side * 0.20), Vector3(length, h, 0.14))
				if hd > 10.0:
					var x := a + 3.0
					while x < b - 3.0:
						_batch_box("cream_paint", CREAM, Vector3(x, y, az + side * 4.0), Vector3(3.6, h, 0.13))
						x += 8.5
				var p_edge := hd - 3.0
				_batch_box("cream_paint", CREAM, Vector3(mid, y, az + side * p_edge), Vector3(length, h, 0.11))

	for cx in coords:
		var hw := Layout.avenue_half(cx)
		for cz in coords:
			var hd := Layout.avenue_half(cz)
			for side: float in [-1.0, 1.0]:
				var z_cross := cz + side * (hd + 2.0)
				var stripes_x := int((hw * 2.0 - 1.6) / 1.45)
				for i in range(stripes_x):
					var sx := cx + (float(i) - (stripes_x - 1) * 0.5) * 1.45
					_batch_box("cream_paint", CREAM, Vector3(sx, y, z_cross), Vector3(0.68, h, 3.2))
				var stop_z := cz + side * (hd + 4.35)
				var stop_x := cx + (hw * 0.44 if side > 0.0 else -hw * 0.44)
				_batch_box("cream_paint", CREAM, Vector3(stop_x, y, stop_z), Vector3(hw * 0.78, h, 0.44))

				var x_cross := cx + side * (hw + 2.0)
				var stripes_z := int((hd * 2.0 - 1.6) / 1.45)
				for i in range(stripes_z):
					var sz := cz + (float(i) - (stripes_z - 1) * 0.5) * 1.45
					_batch_box("cream_paint", CREAM, Vector3(x_cross, y, sz), Vector3(3.2, h, 0.68))
				var stop_x2 := cx + side * (hw + 4.35)
				var stop_z2 := cz + (-hd * 0.44 if side > 0.0 else hd * 0.44)
				_batch_box("cream_paint", CREAM, Vector3(stop_x2, y, stop_z2), Vector3(0.44, h, hd * 0.78))

	for alley in Layout.alleys():
		for end_val: float in [alley.start + 0.8, alley.end - 0.8]:
			if alley.axis == "z":
				_batch_box("gold_paint", GOLD, Vector3(alley.coord, y + 0.004, end_val), Vector3(6.6, h, 0.32))
			else:
				_batch_box("gold_paint", GOLD, Vector3(end_val, y + 0.004, alley.coord), Vector3(0.32, h, 6.6))


func _build_buildings(skybridge: DestructibleProp, wreck_material: StandardMaterial3D) -> void:
	var buildings_root := Node3D.new()
	buildings_root.name = "CityBuildings"
	_root.add_child(buildings_root)
	var destructible: bool = not _root.for_flight or _root.for_vehicle_flight

	var list := Layout.buildings()
	for i in range(list.size()):
		var b := list[i]
		var center: Vector2 = b.center
		var size: Vector3 = b.size
		var style: int = b.style
		var is_backdrop: bool = b.get("backdrop", false)
		var podium_h := 0.0 if is_backdrop else 4.8
		var body: StaticBody3D

		if not is_backdrop:
			var base_tint: Color = [CHARCOAL, Color("c4b396"), Color("783a30"), Color("8e8e88"), Color("b88b4c"), Color("1e282e")][style]
			if destructible:
				_drawing_building = BreakableBuilding.new()
				_drawing_building.owner_track = _root
				_drawing_building.wreck_material = wreck_material
				_drawing_building.kind = "city_low" if size.y < 35.0 else ("city_mid" if size.y < 59.0 else "city_tower")
				_drawing_building.size = size
				_drawing_building.paint = base_tint
				_drawing_building.add_to_group(&"breakable_buildings")
				_root.road_objects_reset.connect(_drawing_building.reset)
				if b.hero:
					_drawing_building.collapsed.connect(func() -> void:
						skybridge.apply_crash_impact(skybridge.break_strength, Vector3.DOWN, skybridge.global_position))
				body = _drawing_building
			else:
				body = StaticBody3D.new()
			body.name = "CityBuilding_%03d" % i
			body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
			body.add_to_group(&"metro_city_buildings")
			body.set_meta(&"impact_sound_cue", &"wall_hit")
			body.position = Vector3(center.x, 0.0, center.y)
			var hull_size := size + Vector3.UP * 0.5
			_add_building_hull(body, hull_size, hull_size.y * 0.5)
			buildings_root.add_child(body)

			_batch_box("podium_%d" % style, base_tint, Vector3(center.x, podium_h * 0.5, center.y), Vector3(size.x + 0.14, podium_h, size.z + 0.14))
			_batch_box("cornice", Color("c4bba8"), Vector3(center.x, podium_h, center.y), Vector3(size.x + 0.42, 0.34, size.z + 0.42))
			_add_storefront_windows(center, size, podium_h, b)

		var facade_batch := _facade_batches[style]
		var first_vertex: int = facade_batch.v.size()
		var first_index: int = facade_batch.idx.size()
		_add_textured_tower(facade_batch, center, size.x, size.z, podium_h, size.y)
		_batch_box("roof_cap", Color("576066"), Vector3(center.x, size.y + 0.25, center.y), Vector3(size.x + 0.36, 0.50, size.z + 0.36))

		var roof_top := size.y + 0.5
		if b.setback:
			var top_w := size.x * 0.68
			var top_d := size.z * 0.68
			var top_h := clampf(size.y * 0.22, 7.0, 16.0)
			_add_textured_tower(facade_batch, center, top_w, top_d, size.y, size.y + top_h)
			_batch_box("roof_cap", Color("576066"), Vector3(center.x, size.y + top_h + 0.25, center.y), Vector3(top_w + 0.36, 0.50, top_d + 0.36))
			if not is_backdrop:
				_add_building_hull(body, Vector3(top_w, top_h, top_d), roof_top + top_h * 0.5)
			roof_top = size.y + top_h + 0.5
		_record_building_span(facade_batch, style, first_vertex, first_index)

		if b.spire:
			_batch_cyl("steel", STEEL, Vector3(center.x, roof_top + 6.5, center.y), Vector3(0.45, 13.0, 0.45))
			_batch_box("beacon_red", CORAL, Vector3(center.x, roof_top + 13.3, center.y), Vector3(0.75, 0.75, 0.75), true)
			if not is_backdrop:
				_add_building_hull(body, Vector3(0.45, 13.0, 0.45), roof_top + 6.5)
		elif b.helipad:
			_batch_cyl("helipad_pad", CHARCOAL, Vector3(center.x, roof_top + 0.2, center.y), Vector3(minf(size.x, size.z) * 0.48, 0.36, minf(size.x, size.z) * 0.48))
			_batch_box("cream_paint", CREAM, Vector3(center.x - 1.5, roof_top + 0.42, center.y), Vector3(0.55, 0.08, 4.2))
			_batch_box("cream_paint", CREAM, Vector3(center.x + 1.5, roof_top + 0.42, center.y), Vector3(0.55, 0.08, 4.2))
			_batch_box("cream_paint", CREAM, Vector3(center.x, roof_top + 0.42, center.y), Vector3(3.0, 0.08, 0.55))
		elif b.water_tank:
			var tx := center.x + size.x * 0.22
			var tz := center.y - size.z * 0.20
			_batch_box("steel", STEEL, Vector3(tx, roof_top + 1.1, tz), Vector3(2.4, 2.2, 2.4))
			_batch_cyl("wood", WOOD, Vector3(tx, roof_top + 3.8, tz), Vector3(3.1, 3.2, 3.1))
			_batch_cyl("roof_cap", Color("576066"), Vector3(tx, roof_top + 5.7, tz), Vector3(3.4, 0.65, 3.4))
		elif not is_backdrop:
			_batch_box("steel", STEEL, Vector3(center.x - size.x * 0.18, roof_top + 1.1, center.y + size.z * 0.14), Vector3(3.6, 2.2, 2.8))
			_batch_box("charcoal", CHARCOAL, Vector3(center.x + size.x * 0.20, roof_top + 0.85, center.y - size.z * 0.18), Vector3(2.4, 1.7, 2.4))

		if not is_backdrop and not String(b.sign).is_empty():
			_place_store_sign(body, center, size, int(b.sign_face), String(b.sign), style, bool(b.hero))
		if not is_backdrop and not String(b.alley_sign).is_empty() and int(b.alley_face) >= 0:
			_place_alley_neon_sign(body, center, size, int(b.alley_face), String(b.alley_sign), i)
		_drawing_building = null

	for style in range(6):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = Textures.facade(style)
		mat.roughness = 0.42 if style in [0, 5] else 0.86
		mat.metallic = 0.22 if style in [0, 5] else 0.0
		_commit_batch(_root, "CityFacadeStyle_%d" % style, _facade_batches[style], mat, true)


func _add_building_hull(body: StaticBody3D, size: Vector3, y: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = y
	body.add_child(col)


func _add_storefront_windows(center: Vector2, size: Vector3, podium_h: float, b: Dictionary) -> void:
	var face: int = b.sign_face
	var normal := _face_normal(face)
	var tangent := Vector2(-normal.y, normal.x)
	var span := size.x if absf(normal.y) > 0.5 else size.z
	var depth := size.z if absf(normal.y) > 0.5 else size.x
	var front_2d := center + normal * (depth * 0.5 + 0.12)
	var panes := maxi(2, int(span / 4.2))
	var pane_w := (span - 2.4) / float(panes) - 0.55
	var yaw := atan2(normal.x, normal.y)
	var rot := Basis(Vector3.UP, yaw)
	for p in range(panes):
		var off := -span * 0.5 + 1.2 + (float(p) + 0.5) * ((span - 2.4) / float(panes))
		var pos_2d := front_2d + tangent * off
		_batch_box("shop_glass", Color("3c6673"), Vector3(pos_2d.x, 1.9, pos_2d.y), Vector3(pane_w, 2.6, 0.16), false, rot)
		_batch_box("shop_warm", Color("e6c88a"), Vector3(pos_2d.x, 2.65, pos_2d.y), Vector3(pane_w - 0.35, 0.52, 0.18), false, rot)
	if b.awning:
		var awn_2d := center + normal * (depth * 0.5 + 0.85)
		var awn_color: Color = [TEAL, CORAL, GOLD, Color("3c6b5e"), CORAL, TEAL][int(b.style)]
		_batch_box("awning_%d" % int(b.style), awn_color, Vector3(awn_2d.x, podium_h - 1.15, awn_2d.y), Vector3(span - 1.4, 0.26, 1.55), false, rot)


func _place_store_sign(parent: Node3D, center: Vector2, size: Vector3, face: int, text: String, style: int, hero: bool) -> void:
	var normal := _face_normal(face)
	var span := size.x if absf(normal.y) > 0.5 else size.z
	var depth := size.z if absf(normal.y) > 0.5 else size.x
	var yaw := atan2(normal.x, normal.y)
	var rot := Basis(Vector3.UP, yaw)
	var board_w := minf(span * 0.72, 11.5 if hero else 7.8)
	var board_h := 1.45 if hero else 1.05
	var y := 6.0 if hero else 4.35
	var pos_2d := center + normal * (depth * 0.5 + 0.28)
	var board_key := "sign_board_teal" if style % 2 == 0 else "sign_board_ink"
	var board_col := TEAL if style % 2 == 0 else INK
	_batch_box(board_key, board_col, Vector3(pos_2d.x, y, pos_2d.y), Vector3(board_w, board_h, 0.18), false, rot)
	var label := Label3D.new()
	label.text = text
	label.font = SIGN_FONT
	label.font_size = 68
	label.pixel_size = minf(board_h * 0.68 / 68.0, board_w / maxf(float(text.length()) * 39.0, 1.0))
	label.modulate = GOLD if hero else CREAM
	label.outline_size = 0
	label.visibility_range_end = 175.0
	label.transform = Transform3D(rot, Vector3(pos_2d.x + normal.x * 0.12, y, pos_2d.y + normal.y * 0.12) - parent.position)
	parent.add_child(label)


func _place_alley_neon_sign(parent: Node3D, center: Vector2, size: Vector3, face: int, text: String, seed_i: int) -> void:
	var normal := _face_normal(face)
	var depth := size.z if absf(normal.y) > 0.5 else size.x
	var yaw := atan2(normal.x, normal.y) + PI * 0.5
	var rot := Basis(Vector3.UP, yaw)
	var pos_2d := center + normal * (depth * 0.5 + 0.75)
	var palette := [CORAL, Color("dfa238"), Color("2f9c92"), Color("d87434")]
	var col: Color = palette[seed_i % palette.size()]
	_batch_box("neon_%d" % (seed_i % 4), col, Vector3(pos_2d.x, 5.4, pos_2d.y), Vector3(1.25, 2.4, 0.22), true, rot)
	for side: float in [-1.0, 1.0]:
		var side_rot := Basis(Vector3.UP, yaw + (0.0 if side > 0.0 else PI))
		var label := Label3D.new()
		label.text = text
		label.font = SIGN_FONT
		label.font_size = 48
		label.pixel_size = 0.011
		label.modulate = INK if seed_i % 4 in [1, 3] else CREAM
		label.outline_size = 0
		label.visibility_range_end = 120.0
		var n_side := side_rot.z
		label.transform = Transform3D(side_rot, Vector3(pos_2d.x + n_side.x * 0.13, 5.4, pos_2d.y + n_side.z * 0.13) - parent.position)
		parent.add_child(label)


func _face_normal(face: int) -> Vector2:
	match face:
		0: return Vector2(0.0, -1.0)
		1: return Vector2(1.0, 0.0)
		2: return Vector2(0.0, 1.0)
		_: return Vector2(-1.0, 0.0)


func _add_textured_tower(batch: Dictionary, center: Vector2, w: float, d: float, y0: float, y1: float) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	var x0 := center.x - hx
	var x1 := center.x + hx
	var z0 := center.y - hz
	var z1 := center.y + hz
	var h := y1 - y0
	var tile_w := 14.0
	var tile_h := 28.0
	var u_x := maxf(1.0, roundf(w / tile_w))
	var u_z := maxf(1.0, roundf(d / tile_w))
	var v_h := maxf(0.5, h / tile_h)
	_append_uv_quad(batch, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.BACK, u_x, v_h)
	_append_uv_quad(batch, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3.FORWARD, u_x, v_h)
	_append_uv_quad(batch, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3.RIGHT, u_z, v_h)
	_append_uv_quad(batch, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT, u_z, v_h)


func _append_uv_quad(batch: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, u_max: float, v_max: float) -> void:
	var verts: PackedVector3Array = batch.v
	var norms: PackedVector3Array = batch.n
	var uvs: PackedVector2Array = batch.uv
	var indices: PackedInt32Array = batch.idx
	var base := verts.size()
	verts.append_array(PackedVector3Array([a, b, c, d]))
	norms.append_array(PackedVector3Array([normal, normal, normal, normal]))
	uvs.append_array(PackedVector2Array([
		Vector2(0.0, v_max), Vector2(u_max, v_max), Vector2(u_max, 0.0), Vector2(0.0, 0.0)
	]))
	indices.append_array(PackedInt32Array([
		base, base + 2, base + 1, base, base + 3, base + 2
	]))
	batch.v = verts
	batch.n = norms
	batch.uv = uvs
	batch.idx = indices


func _build_skybridge(material: StandardMaterial3D) -> DestructibleProp:
	var bridge := DestructibleProp.new()
	bridge.name = "Skybridge"
	bridge.position = Vector3(0.0, 19.0, -24.5)
	bridge.track = _root
	bridge.footprint = Vector2(13.2, 5.2)
	bridge.break_strength = 36000.0
	bridge.paint = Color("7ab3bf")
	bridge.hit_cue = &"wall_hit"
	bridge.break_cue = &"wall_collapse"
	bridge.add_to_group(&"breakable_buildings")
	bridge.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	_add_building_hull(bridge, Vector3(13.2, 4.45, 5.2), -0.025)
	var art := SurfaceTool.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	art.set_material(material)
	_root._prop_part(art, "box", Vector3(13.2, 0.65, 5.2), Vector3.DOWN * 1.9, STEEL)
	_root._prop_part(art, "box", Vector3(13.2, 0.55, 5.2), Vector3.UP * 1.9, STEEL)
	_root._prop_part(art, "box", Vector3(12.6, 3.2, 4.6), Vector3.ZERO, bridge.paint)
	for i in range(-2, 3):
		for side: float in [-1.0, 1.0]:
			_root._prop_part(art, "box", Vector3(0.22, 3.8, 0.22), Vector3(i * 2.5, 0.0, side * 2.38), CHARCOAL)
	var visual := MeshInstance3D.new()
	visual.mesh = art.commit()
	bridge.intact_visual.add_child(visual)
	_root.add_child(bridge)
	_root.road_objects_reset.connect(bridge.reset)
	return bridge


func _build_metro_plaza() -> void:
	var c := Layout.PLAZA_LOOKOUT
	_batch_box("plaza_tile", Color("b8b0a0"), Vector3(c.x, 0.11, c.z), Vector3(36.0, 0.06, 36.0))
	_batch_cyl("curb", Color("c4bba9"), Vector3(c.x, 0.45, c.z), Vector3(9.4, 0.72, 9.4))
	_batch_cyl("fountain_water", Color("3f9da8"), Vector3(c.x, 0.74, c.z), Vector3(8.0, 0.24, 8.0))
	_batch_cyl("curb", Color("d2c9b8"), Vector3(c.x, 1.65, c.z), Vector3(2.8, 2.2, 2.8))
	_batch_cyl("fountain_jet", Color("a8eef2"), Vector3(c.x, 3.2, c.z), Vector3(0.65, 2.6, 0.65), true)

	var body := StaticBody3D.new()
	body.name = "MetroPlazaFountain"
	body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	body.set_meta(&"impact_sound_cue", &"wall_hit")
	body.position = Vector3(c.x, 0.55, c.z)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 4.7
	shape.height = 1.1
	col.shape = shape
	body.add_child(col)
	_root.add_child(body)

	var ring := TorusMesh.new()
	ring.inner_radius = 5.4
	ring.outer_radius = 5.9
	ring.rings = 28
	ring.ring_segments = 8
	var ring_inst := MeshInstance3D.new()
	ring_inst.name = "PlazaLookoutRing"
	ring_inst.mesh = ring
	ring_inst.material_override = _mat("lookout_gold", GOLD, 0.35, 0.3, GOLD, 0.75)
	ring_inst.position = Vector3(c.x, 0.18, c.z)
	ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(ring_inst)

	for corner in [Vector2(-12, -12), Vector2(12, -12), Vector2(-12, 12), Vector2(12, 12)]:
		_place_tree(Vector2(c.x + corner.x, c.z + corner.y), 1.15)
	for side: float in [-1.0, 1.0]:
		_batch_box("wood", WOOD, Vector3(c.x + side * 8.2, 0.52, c.z), Vector3(0.75, 0.52, 2.8))
		_batch_box("wood", WOOD, Vector3(c.x, 0.52, c.z + side * 8.2), Vector3(2.8, 0.52, 0.75))
	for umbrella: Vector2 in [Vector2(-13.5, -5.0), Vector2(-13.5, 2.0), Vector2(13.5, 0.0)]:
		var ux := c.x + umbrella.x
		var uz := c.z + umbrella.y
		_batch_cyl("steel", STEEL, Vector3(ux, 1.35, uz), Vector3(0.14, 2.6, 0.14))
		_batch_cyl("coral_umbrella", CORAL, Vector3(ux, 2.65, uz), Vector3(2.9, 0.42, 2.9))


func _build_uptown_park() -> void:
	var pc := Vector2(-96.0, -96.0)
	_batch_box("park_grass", Color("5f8c54"), Vector3(pc.x, 0.11, pc.y), Vector3(36.0, 0.06, 36.0))
	_batch_box("plaza_tile", Color("b8b0a0"), Vector3(pc.x, 0.13, pc.y), Vector3(36.0, 0.05, 4.4))
	_batch_box("plaza_tile", Color("b8b0a0"), Vector3(pc.x, 0.13, pc.y), Vector3(4.4, 0.05, 36.0))
	_batch_cyl("plaza_tile", Color("b8b0a0"), Vector3(pc.x, 0.20, pc.y), Vector3(11.0, 0.22, 11.0))
	_batch_cyl("teal_roof", TEAL, Vector3(pc.x, 4.1, pc.y), Vector3(8.8, 1.1, 8.8))
	for idx in range(6):
		var a := TAU * float(idx) / 6.0
		_batch_cyl("cream_paint", CREAM, Vector3(pc.x + cos(a) * 3.6, 2.0, pc.y + sin(a) * 3.6), Vector3(0.32, 3.8, 0.32))
	var gazebo_body := StaticBody3D.new()
	gazebo_body.name = "UptownParkGazebo"
	gazebo_body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	gazebo_body.position = Vector3(pc.x, 1.8, pc.y)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 3.9
	shape.height = 3.6
	col.shape = shape
	gazebo_body.add_child(col)
	_root.add_child(gazebo_body)

	for pt in [
		Vector2(-12, -12), Vector2(-12, -5), Vector2(-5, -12),
		Vector2(12, -12), Vector2(12, -5), Vector2(5, -12),
		Vector2(-12, 12), Vector2(-5, 12),
		Vector2(12, 12), Vector2(5, 12),
	]:
		_place_tree(pc + pt, 1.05 + fmod(absf(pt.x + pt.y), 0.35))


func _build_street_furniture() -> void:
	var furniture := Node3D.new()
	furniture.name = "StreetFurniture"
	_root.add_child(furniture)

	for ax in Layout.AVENUE_COORDS:
		var hw := Layout.avenue_half(ax)
		for seg in range(3):
			var z0 := Layout.AVENUE_COORDS[seg] + 24.0
			var z1 := Layout.AVENUE_COORDS[seg + 1] - 24.0
			var mid := Layout.BLOCK_MIDS[seg]
			for side: float in [-1.0, 1.0]:
				var lx := ax + side * (hw + 1.15)
				var z := z0 + 2.0
				var toggle := 0
				while z <= z1 - 2.0:
					if absf(z - mid) > 9.0:
						if toggle % 2 == 0:
							_place_streetlamp(Vector3(lx, 0.09, z), -side, 0.0, furniture)
						else:
							_place_tree(Vector2(ax + side * (hw + 2.5), z), 0.92)
						toggle += 1
					z += 16.0
				_batch_cyl("hydrant", CORAL, Vector3(ax + side * (hw + 1.25), 0.50, z0 - 2.0), Vector3(0.36, 0.82, 0.36))
				_batch_cyl("hydrant_cap", CREAM, Vector3(ax + side * (hw + 1.25), 0.94, z0 - 2.0), Vector3(0.42, 0.14, 0.42))

	for az in Layout.AVENUE_COORDS:
		var hd := Layout.avenue_half(az)
		for seg in range(3):
			var x0 := Layout.AVENUE_COORDS[seg] + 24.0
			var x1 := Layout.AVENUE_COORDS[seg + 1] - 24.0
			var mid := Layout.BLOCK_MIDS[seg]
			for side: float in [-1.0, 1.0]:
				var lz := az + side * (hd + 1.15)
				var x := x0 + 4.0
				var toggle := 0
				while x <= x1 - 4.0:
					if absf(x - mid) > 9.0:
						if toggle % 2 == 0:
							_place_streetlamp(Vector3(x, 0.09, lz), 0.0, -side, furniture)
						else:
							_place_tree(Vector2(x, az + side * (hd + 2.5)), 0.92)
						toggle += 1
					x += 18.0

	var bus_stops := [
		[Vector3(60.0 + 13.8, 0.09, 26.0), -PI * 0.5],
		[Vector3(60.0 - 13.8, 0.09, -26.0), PI * 0.5],
		[Vector3(-60.0 + 13.8, 0.09, -92.0), -PI * 0.5],
		[Vector3(-60.0 - 13.8, 0.09, 92.0), PI * 0.5],
		[Vector3(26.0, 0.09, 60.0 + 13.8), PI],
		[Vector3(-26.0, 0.09, -60.0 - 13.8), 0.0],
	]
	for stop in bus_stops:
		_place_bus_stop(stop[0], stop[1], furniture)


func _place_streetlamp(pos: Vector3, arm_x: float, arm_z: float, parent: Node3D) -> void:
	_batch_cyl("charcoal", CHARCOAL, pos + Vector3(0.0, 3.6, 0.0), Vector3(0.22, 7.2, 0.22))
	_batch_box("charcoal", CHARCOAL, pos + Vector3(arm_x * 1.1, 7.15, arm_z * 1.1), Vector3(2.3 if arm_x != 0.0 else 0.18, 0.18, 2.3 if arm_z != 0.0 else 0.18))
	_batch_box("lamp_glow", Color("fff1c4"), pos + Vector3(arm_x * 2.1, 6.95, arm_z * 2.1), Vector3(0.68, 0.18, 0.42), true)
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0.0, 1.8, 0.0)
	body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.18
	shape.height = 3.6
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _place_bus_stop(pos: Vector3, yaw: float, parent: Node3D) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_batch_box("charcoal", CHARCOAL, pos + rot * Vector3(0.0, 2.85, 0.0), Vector3(4.8, 0.20, 2.0), false, rot)
	_batch_box("teal_glass", Color("45969c"), pos + rot * Vector3(0.0, 1.5, -0.82), Vector3(4.4, 2.4, 0.10), false, rot)
	for sx: float in [-2.15, 2.15]:
		_batch_box("charcoal", CHARCOAL, pos + rot * Vector3(sx, 1.4, -0.82), Vector3(0.16, 2.8, 0.16), false, rot)
	_batch_box("wood", WOOD, pos + rot * Vector3(0.0, 0.52, -0.35), Vector3(3.2, 0.14, 0.56), false, rot)
	_batch_box("gold_paint", GOLD, pos + rot * Vector3(2.55, 2.65, 0.5), Vector3(0.85, 0.55, 0.12), true, rot)
	var body := StaticBody3D.new()
	body.position = pos + rot * Vector3(0.0, 1.4, -0.5)
	body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	body.basis = rot
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.6, 2.8, 0.9)
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _place_tree(pt: Vector2, scale_f: float) -> void:
	var h := 4.2 * scale_f
	_batch_box("charcoal", CHARCOAL, Vector3(pt.x, 0.12, pt.y), Vector3(1.8, 0.06, 1.8))
	_batch_cyl("wood", WOOD, Vector3(pt.x, h * 0.42, pt.y), Vector3(0.36 * scale_f, h * 0.84, 0.36 * scale_f))
	_append_prim("leaf_dark", LEAF, _crown_arrays, Transform3D(Basis.from_scale(Vector3(3.6 * scale_f, 2.6 * scale_f, 3.6 * scale_f)), Vector3(pt.x, h + 0.55 * scale_f, pt.y)), false)
	_append_prim("leaf_light", LEAF_LIGHT, _crown_arrays, Transform3D(Basis.from_scale(Vector3(2.5 * scale_f, 2.1 * scale_f, 2.5 * scale_f)), Vector3(pt.x + 0.38 * scale_f, h + 1.45 * scale_f, pt.y - 0.25 * scale_f)), false)


func _build_alley_details() -> void:
	var props_root := Node3D.new()
	props_root.name = "AlleyDetails"
	_root.add_child(props_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6612

	for alley in Layout.alleys():
		var along_z: bool = alley.axis == "z"
		var start_v: float = alley.start + 9.0
		var end_v: float = alley.end - 9.0
		var v := start_v
		var step_i := 0
		while v <= end_v:
			if absf(v - (Layout.BLOCK_MIDS[alley.bz + 1] if along_z else Layout.BLOCK_MIDS[alley.bx + 1])) > 8.5:
				var side := -1.0 if step_i % 2 == 0 else 1.0
				var edge := Layout.ALLEY_HALF + 0.62
				var pos := Vector3(alley.coord + side * edge, 0.09, v) if along_z else Vector3(v, 0.09, alley.coord + side * edge)
				var rot := Basis(Vector3.UP, 0.0 if along_z else PI * 0.5)
				if step_i % 3 == 0:
					_batch_box("dumpster", Color("2d5247"), pos + Vector3(0.0, 0.68, 0.0), Vector3(1.05, 1.25, 2.1), false, rot)
					_batch_box("charcoal", CHARCOAL, pos + Vector3(0.0, 1.34, 0.0), Vector3(1.10, 0.12, 2.15), false, rot)
				elif step_i % 3 == 1:
					var vcol := CORAL if rng.randf() < 0.5 else TEAL
					_batch_box("vending_%d" % (step_i % 2), vcol, pos + Vector3(0.0, 1.05, 0.0), Vector3(0.85, 2.05, 1.15), false, rot)
					_batch_box("vending_glow", Color("fff4d4"), pos + rot * Vector3(-side * 0.44, 1.25, 0.0), Vector3(0.08, 1.05, 0.82), true, rot)
				else:
					_batch_box("steel", STEEL, pos + Vector3(0.0, 3.2, 0.0), Vector3(0.75, 0.85, 1.15), false, rot)
				if alley.lanterns and step_i % 2 == 0:
					for lamp_i in range(-2, 3):
						var frac := float(lamp_i) * 1.8
						var sag := 0.55 - 0.055 * frac * frac
						var lp := Vector3(alley.coord + frac, 6.2 - sag, v) if along_z else Vector3(v, 6.2 - sag, alley.coord + frac)
						_batch_box("lantern_glow", Color("ffcf6e") if (lamp_i + step_i) % 2 == 0 else Color("ff7854"), lp, Vector3(0.36, 0.46, 0.36), true)
					var wire_pos := Vector3(alley.coord, 6.25, v) if along_z else Vector3(v, 6.25, alley.coord)
					var wire_size := Vector3(10.0, 0.07, 0.07) if along_z else Vector3(0.07, 0.07, 10.0)
					_batch_box("charcoal", CHARCOAL, wire_pos, wire_size)
				step_i += 1
			v += 11.5


func _build_viaduct() -> void:
	var vz := Layout.VIADUCT_Z
	var vy := Layout.VIADUCT_Y
	_batch_box("viaduct_deck", Color("9a9c99"), Vector3(0.0, vy, vz), Vector3(530.0, 1.35, 8.6))
	for side: float in [-1.0, 1.0]:
		_batch_box("steel", STEEL, Vector3(0.0, vy + 1.05, vz + side * 4.1), Vector3(530.0, 0.85, 0.32))
		_batch_box("charcoal", CHARCOAL, Vector3(0.0, vy + 0.78, vz + side * 1.15), Vector3(530.0, 0.14, 0.16))
	_batch_box("teal_roof", TEAL, Vector3(0.0, vy + 5.8, vz), Vector3(44.0, 0.45, 11.5))
	for sx in [-20.0, 0.0, 20.0]:
		for side: float in [-1.0, 1.0]:
			_batch_box("steel", STEEL, Vector3(sx, vy + 3.2, vz + side * 4.6), Vector3(0.45, 5.2, 0.45))

	var piers_root := Node3D.new()
	piers_root.name = "MetroViaductPiers"
	_root.add_child(piers_root)
	for px: float in [-214.0, -148.0, -96.0, -28.0, 28.0, 96.0, 148.0, 214.0]:
		_batch_box("viaduct_deck", Color("8f918d"), Vector3(px, vy * 0.5, vz), Vector3(2.8, vy, 3.6))
		_batch_box("curb", CURB, Vector3(px, vy - 0.8, vz), Vector3(3.8, 0.9, 7.6))
		var body := StaticBody3D.new()
		body.position = Vector3(px, vy * 0.5, vz)
		body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.8, vy, 3.6)
		col.shape = shape
		body.add_child(col)
		piers_root.add_child(body)


func _build_perimeter_barriers() -> void:
	var barriers := Node3D.new()
	barriers.name = "CityPerimeterBarriers"
	_root.add_child(barriers)
	var lim := Layout.BARRIER_LIMIT
	for coord in Layout.AVENUE_COORDS:
		var hw := Layout.avenue_half(coord)
		for side: float in [-1.0, 1.0]:
			_add_road_barrier(barriers, Vector3(coord, 0.65, side * lim), Vector3(hw * 2.0 + 4.0, 1.3, 1.2))
			_add_road_barrier(barriers, Vector3(side * lim, 0.65, coord), Vector3(1.2, 1.3, hw * 2.0 + 4.0))


func _add_road_barrier(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	_batch_box("curb", CURB, pos, size)
	var stripes := maxi(4, int(maxf(size.x, size.z) / 2.2))
	var along_x := size.x > size.z
	for i in range(stripes):
		var frac := (float(i) + 0.5) / float(stripes) - 0.5
		var off := Vector3(frac * size.x, 0.32, 0.0) if along_x else Vector3(0.0, 0.32, frac * size.z)
		var s := Vector3(size.x / float(stripes) - 0.1, 0.42, size.z + 0.08) if along_x else Vector3(size.x + 0.08, 0.42, size.z / float(stripes) - 0.1)
		_batch_box("barrier_coral" if i % 2 == 0 else "cream_paint", CORAL if i % 2 == 0 else CREAM, pos + off, s)
	var body := StaticBody3D.new()
	body.set_meta(&"impact_sound_cue", &"wall_hit")
	body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _batch_box(key: String, color: Color, center: Vector3, size: Vector3, emissive := false, orientation := Basis.IDENTITY) -> void:
	_append_prim(key, color, _box_arrays, Transform3D(orientation * Basis.from_scale(size), center), emissive)


func _batch_cyl(key: String, color: Color, center: Vector3, size: Vector3, emissive := false, orientation := Basis.IDENTITY) -> void:
	_append_prim(key, color, _cyl_arrays, Transform3D(orientation * Basis.from_scale(size), center), emissive)


func _append_prim(key: String, color: Color, source: Array, xform: Transform3D, emissive: bool) -> void:
	var batch_key := key + ("_em" if emissive else "")
	if not _color_batches.has(batch_key):
		_color_batches[batch_key] = {
			"v": PackedVector3Array(),
			"n": PackedVector3Array(),
			"idx": PackedInt32Array(),
			"color": color,
			"emissive": emissive,
		}
	var b: Dictionary = _color_batches[batch_key]
	var verts: PackedVector3Array = b.v
	var norms: PackedVector3Array = b.n
	var indices: PackedInt32Array = b.idx
	var offset := verts.size()
	var first_index := indices.size()
	var sv: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var si: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var n_basis := xform.basis.inverse().transposed()
	for i in range(sv.size()):
		verts.append(xform * sv[i])
		norms.append((n_basis * sn[i]).normalized())
	for idx in si:
		indices.append(offset + idx)
	b.v = verts
	b.n = norms
	b.idx = indices
	_record_building_span(b, batch_key, offset, first_index)


func _record_building_span(batch: Dictionary, key: Variant, first_vertex: int, first_index: int) -> void:
	if _drawing_building == null:
		return
	var span: BreakableBuilding.BatchSpan = _drawing_building.spans.get(key)
	if span == null:
		span = BreakableBuilding.BatchSpan.new()
		span.first_vertex = first_vertex
		span.first_index = first_index
		_drawing_building.spans[key] = span
		if not batch.has("spans"):
			batch.spans = []
		batch.spans.append(span)
	span.end_vertex = batch.v.size()
	span.end_index = batch.idx.size()


func _flush_batches() -> void:
	var static_root := Node3D.new()
	static_root.name = "CityBatchedGeometry"
	_root.add_child(static_root)
	for key: String in _color_batches:
		var b: Dictionary = _color_batches[key]
		var em_energy := 0.55 if key.begins_with("neon_") else (1.10 if b.emissive else 0.0)
		var mat := _mat("batch_" + key, b.color, 0.84, 0.08 if key == "steel" else 0.0, b.color if b.emissive else Color.BLACK, em_energy)
		var cast_shadow: bool = not (key.ends_with("_paint") or key == "curb" or b.emissive or key == "plaza_tile" or key == "park_grass")
		_commit_batch(static_root, "Batch_" + key, b, mat, cast_shadow)
	_color_batches.clear()


func _commit_batch(parent: Node3D, node_name: String, batch: Dictionary, material: Material, cast_shadow: bool) -> void:
	if (batch.v as PackedVector3Array).is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = batch.v
	arrays[Mesh.ARRAY_NORMAL] = batch.n
	arrays[Mesh.ARRAY_TEX_UV] = batch.get("uv")
	arrays[Mesh.ARRAY_INDEX] = batch.idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if batch.has("spans") else 0)
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.material_override = material
	if not cast_shadow:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	for span: BreakableBuilding.BatchSpan in batch.get("spans", []):
		span.batch = inst
		span.arrays = arrays
