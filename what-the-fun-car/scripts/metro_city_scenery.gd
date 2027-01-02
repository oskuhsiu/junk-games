extends RefCounted

const Facilities = preload("res://scripts/metro_city_facilities.gd")
const Police = preload("res://scripts/metro_police_station.gd")
const Dispatch = preload("res://scripts/dispatch_scenery.gd")
const Works = preload("res://scripts/works_scenery.gd")
const Yard = preload("res://scripts/haul_yard.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Transit = preload("res://scripts/metro_city_transit.gd")
const CivicWorksite = preload("res://scripts/civic_worksite.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const AlderLayout = preload("res://scripts/port_alder_layout.gd")
const Textures = preload("res://scripts/metro_city_textures.gd")
const BreakableBuilding = preload("res://scripts/breakable_building.gd")
const DestructibleProp = preload("res://scripts/destructible_prop.gd")
const Asphalt = preload("res://scripts/course_asphalt.gdshader")
const SIGN_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")

const GROUND_HALF := Layout.HALF_EXTENT + 200.0
const CIVIC_ISLAND_RADIUS := Roads.CIVIC_RADIUS - 13.0
const BOTANICAL_LAWN_RADII := Roads.PARK_RADII - Vector2(17.0, 17.0)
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
const CURB_STONE := Color("c4bba9")
const GLASS := Color("335a69")
const BUCKET_LAMP_EDGES := ["ring_w_old__ring_w_civic", "transit_outer_w__transit_park"]
const BUCKET_LAMP_SAMPLES := [0, 2]
const BUCKET_LAMP_REACH := 4.6
const SCENERY_CELL_SIZE := 256.0
const BUS_SHELTER_OFFSET := 2.5

var bucket_lamps: Array[MeshInstance3D] = []
var _root: Node3D
var _materials: Dictionary[String, StandardMaterial3D] = {}
var _color_batches: Dictionary[Vector2i, Dictionary] = {}
var _facade_batches: Array[Dictionary] = []
var _drawing_building: BreakableBuilding
var _building_frame := Transform3D.IDENTITY
var _facility_compound: StaticBody3D
var _box_arrays: Array
var _cyl_arrays: Array
var _crown_arrays: Array
var _localized_signs: Dictionary[Label3D, String]


func build(root: Node3D, bucket_lamp_work := false) -> Dictionary[Label3D, String]:
	_root = root
	if bucket_lamp_work:
		bucket_lamps.resize(BUCKET_LAMP_EDGES.size() + Layout.WORK_STREETS.size() * 2)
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
	_build_sidewalks()
	_build_road_markings()
	var building_colors := StandardMaterial3D.new()
	building_colors.vertex_color_use_as_albedo = true
	building_colors.vertex_color_is_srgb = true
	building_colors.roughness = 0.93
	var skybridge := _build_skybridge(building_colors)
	_build_buildings(skybridge, building_colors)
	_build_metro_plaza()
	_build_uptown_park()
	_build_civic_circle()
	_build_harborfront()
	_build_arts_museum()
	_build_skyline_drive()
	_build_outer_districts()
	_build_facilities()
	_build_street_furniture()
	_build_alley_details()
	_build_viaduct()
	_build_perimeter_barriers()
	_flush_batches()
	return _localized_signs


static func delivery_site_open(city: Node3D, id: StringName) -> bool:
	if id in Layout.PUBLIC_ENTRANCES:
		return city.has_node(NodePath(id))
	var building := city.get_node("CityBuildings/" + String(id)) as BreakableBuilding
	return building.damage_stage < 2


static func localize_signs(signs: Dictionary[Label3D, String]) -> void:
	for sign: Label3D in signs:
		sign.text = AppLocale.t(signs[sign], sign.name == &"StopName")
		var dimensions := sign.font.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size)
		match sign.name:
			&"StopName", &"RouteCodes":
				sign.pixel_size = minf(0.011, minf(3.15 / dimensions.x, 0.43 / dimensions.y))
			&"BusGroundMarking":
				sign.pixel_size = minf(0.009, 2.8 / dimensions.x)
			&"RepairStationName":
				sign.pixel_size = minf(14.0 / dimensions.x, 1.18 / dimensions.y)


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
	var asphalt_batch := _empty_uv_batch()
	var cobble_batch := _empty_uv_batch()
	var slate_batch := _empty_uv_batch()
	var pavement := Roads.pavement_polygons()
	for edge in Roads.edges():
		var batch := asphalt_batch
		if edge.road_class == "alley":
			batch = cobble_batch if edge.cobble else slate_batch
		for polygon: PackedVector2Array in pavement[edge.id]:
			_add_ground_polygon(batch, polygon, 0.0, 3.2)

	var shore := Roads.coastline()
	var limit := Roads.HALF_EXTENT
	var apron := [
		Rect2(-GROUND_HALF, -GROUND_HALF, GROUND_HALF * 2.0, GROUND_HALF - limit),
		Rect2(-GROUND_HALF, -limit, GROUND_HALF - limit, GROUND_HALF + limit),
		Rect2(-limit, limit, shore[-1].x + limit, GROUND_HALF - limit),
		Rect2(limit, -limit, GROUND_HALF - limit, shore[0].y + limit),
	]
	for slab: Rect2 in apron:
		_add_ground_polygon(asphalt_batch, PackedVector2Array([
			slab.position, Vector2(slab.end.x, slab.position.y), slab.end, Vector2(slab.position.x, slab.end.y),
		]), 0.0, 3.2)

	var asphalt := ShaderMaterial.new()
	asphalt.shader = Asphalt
	asphalt.set_shader_parameter("asphalt", Color("3a4248"))
	var ground := _commit_batch(_root, "MetroCityTerrain", asphalt_batch, asphalt, false)

	var body := StaticBody3D.new()
	body.name = "MetroCityGroundBody"
	body.add_to_group(&"driving_terrain")
	if _root.for_vehicle_flight:
		body.collision_layer |= AlderLayout.FLIGHT_SURFACE_MASK
	var shape := BoxShape3D.new()
	shape.size = Vector3(GROUND_HALF * 2.0, 2.0, GROUND_HALF * 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, -1.0, 0.0)
	body.add_child(col)
	ground.add_child(body)

	var cobble_mat := StandardMaterial3D.new()
	cobble_mat.albedo_texture = Textures.alley_cobble()
	cobble_mat.roughness = 0.92
	_commit_batch(_root, "OldTownAlleys", cobble_batch, cobble_mat, false)
	_commit_batch(_root, "ServiceAlleys", slate_batch, _mat("alley_slate", Color("484d52"), 0.93), false)


func _build_sidewalks() -> void:
	var walk_batch := _empty_uv_batch()
	var curb_batch := _empty_uv_batch()
	var lawn := _ellipse(Roads.PARK_CENTER, BOTANICAL_LAWN_RADII)
	var civic := _ellipse(Roads.CIVIC_CENTER, Vector2.ONE * CIVIC_ISLAND_RADIUS)
	for polygon: PackedVector2Array in Roads.land_polygons():
		var pavement: Array[PackedVector2Array] = [polygon]
		if Geometry2D.is_point_in_polygon(Roads.PARK_CENTER, polygon):
			pavement = _around_inset(polygon, lawn, Roads.PARK_CENTER.x)
		elif Geometry2D.is_point_in_polygon(Roads.CIVIC_CENTER, polygon):
			pavement = _around_inset(polygon, civic, Roads.CIVIC_CENTER.x)
		for patch in pavement:
			_add_ground_polygon(walk_batch, patch, 0.09, 3.6)
		for i in range(polygon.size()):
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			var midpoint := (a + b) * 0.5
			var road := Roads.distance_to_roads(midpoint)
			if absf(float(road.dist_asphalt)) < 0.45:
				var normal := Roads.right_of(a.direction_to(b))
				if normal.dot(road.closest_point - midpoint) < 0.0:
					var start := a
					a = b
					b = start
					normal = -normal
				_append_uv_quad(curb_batch, Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y),
					Vector3(b.x, 0.09, b.y), Vector3(a.x, 0.09, a.y), Vector3(normal.x, 0.0, normal.y), 1.0, 1.0)
	var walk_mat := StandardMaterial3D.new()
	walk_mat.albedo_texture = Textures.sidewalk_tiles()
	walk_mat.albedo_color = Color("aaa69b")
	walk_mat.roughness = 0.90
	_commit_batch(_root, "CitySidewalks", walk_batch, walk_mat, false)
	_commit_batch(_root, "CityCurbs", curb_batch, _mat("road_curb", CURB), false)


func _ellipse(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(64):
		points.append(center + Vector2.from_angle(TAU * i / 64.0) * radii)
	return points


func _around_inset(outer: PackedVector2Array, inset: PackedVector2Array, split_x: float) -> Array[PackedVector2Array]:
	var border: Array[PackedVector2Array] = []
	for side: float in [-1.0, 1.0]:
		var x := side * GROUND_HALF
		var half := PackedVector2Array([
			Vector2(split_x, -GROUND_HALF), Vector2(x, -GROUND_HALF),
			Vector2(x, GROUND_HALF), Vector2(split_x, GROUND_HALF),
		])
		var inner := Geometry2D.intersect_polygons(inset, half)
		for patch in Geometry2D.intersect_polygons(outer, half):
			border.append_array(Geometry2D.clip_polygons(patch, inner[0]))
	return border


func _add_ground_polygon(batch: Dictionary, polygon: PackedVector2Array, y: float, tile_m: float) -> void:
	var triangles := Geometry2D.triangulate_polygon(polygon)
	var verts: PackedVector3Array = batch.v
	var norms: PackedVector3Array = batch.n
	var uvs: PackedVector2Array = batch.uv
	var indices: PackedInt32Array = batch.idx
	var base := verts.size()
	for point in polygon:
		verts.append(Vector3(point.x, y, point.y))
		norms.append(Vector3.UP)
		uvs.append(point / tile_m)
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		if (polygon[b] - polygon[a]).cross(polygon[c] - polygon[a]) > 0.0:
			indices.append_array(PackedInt32Array([base + a, base + b, base + c]))
		else:
			indices.append_array(PackedInt32Array([base + a, base + c, base + b]))
	batch.v = verts
	batch.n = norms
	batch.uv = uvs
	batch.idx = indices


func _batch_line(key: String, color: Color, a: Vector2, b: Vector2, y: float, width: float, height := 0.012) -> void:
	var direction := b - a
	var center := (a + b) * 0.5
	var orientation := Basis(Vector3.UP, atan2(direction.x, direction.y))
	_batch_box(key, color, Vector3(center.x, y, center.y), Vector3(width, height, direction.length()), false, orientation)


func _build_road_markings() -> void:
	var gold := _empty_uv_batch()
	var cream := _empty_uv_batch()
	for edge in Roads.edges():
		var begin := Roads.junction_clearance(edge, true)
		var end := float(edge.length) - Roads.junction_clearance(edge, false)
		var half := float(edge.width) * 0.5
		if end - begin < 0.2:
			continue
		if edge.road_class == "alley":
			if end - begin > 6.0:
				for distance: float in [begin + 1.4, end - 1.4]:
					var sample := Roads.sample_edge(edge, distance)
					var across: Vector2 = sample.right * (half - 0.5)
					_paint_stroke(gold, PackedVector2Array([sample.pos - across, sample.pos + across]), 0.0, 0.24)
			continue
		var centerline := _edge_section(edge, begin, end)
		for side: float in [-1.0, 1.0]:
			_paint_stroke(cream, centerline, side * (half - 0.85), 0.11)
			if not edge.one_way:
				_paint_stroke(gold, centerline, side * 0.2, 0.14)
		if edge.one_way or edge.width >= 18.0:
			var distance := begin + 1.5
			while distance + 3.8 < end:
				var dash := _edge_section(edge, distance, distance + 3.8)
				if edge.one_way:
					_paint_stroke(cream, dash, 0.0, 0.14)
				else:
					for side: float in [-1.0, 1.0]:
						_paint_stroke(cream, dash, side * half * 0.46, 0.13)
				distance += 8.5
		if edge.one_way:
			var sample := Roads.sample_edge(edge, float(edge.length) * 0.5)
			for lane: float in [-3.0, 3.0]:
				var nose: Vector2 = sample.pos + sample.right * lane
				var tail: Vector2 = nose - sample.dir * 2.6
				var side: Vector2 = sample.right * 0.95
				_paint_stroke(cream, PackedVector2Array([tail - side, nose, tail + side]), 0.0, 0.28)
	for intersection in Roads.signal_intersections():
		for approach: Dictionary in intersection.approaches:
			var direction: Vector2 = approach.dir
			var across := Roads.right_of(direction)
			var half: float = approach.half_width
			var crossing: Vector2 = approach.cross_pos
			var stripes := int((half * 2.0 - 1.4) / 1.45)
			for i in range(stripes):
				var stripe := crossing + across * ((float(i) - float(stripes - 1) * 0.5) * 1.45)
				_paint_stroke(cream, PackedVector2Array([stripe - direction * 1.6, stripe + direction * 1.6]), 0.0, 0.68)
			var stop: Vector2 = approach.stop_pos
			_paint_stroke(cream, PackedVector2Array([stop - across * (half - 0.65), stop - across * 0.5]), 0.0, 0.44)
	_commit_batch(_root, "CityCenterlines", gold, _mat("centerline_paint", GOLD), false)
	_commit_batch(_root, "CityLaneMarkings", cream, _mat("lane_paint", CREAM), false)


func _edge_section(edge: Dictionary, start: float, finish: float) -> PackedVector2Array:
	var points := PackedVector2Array([Roads.sample_edge(edge, start).pos])
	var distances: PackedFloat32Array = edge.distances
	for i in range(distances.bsearch(start + 0.001), distances.bsearch(finish - 0.001)):
		points.append(edge.points[i])
	points.append(Roads.sample_edge(edge, finish).pos)
	return points


func _paint_stroke(batch: Dictionary, points: PackedVector2Array, offset: float, width: float) -> void:
	var near_side := Roads.offset_points(points, offset - width * 0.5)
	var far_side := Roads.offset_points(points, offset + width * 0.5)
	far_side.reverse()
	near_side.append_array(far_side)
	_add_ground_polygon(batch, near_side, 0.024, 1.0)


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
		var center_3d := Vector3(center.x, 0.0, center.y)
		var orientation := Basis(Vector3.UP, float(b.yaw))
		_building_frame = Transform3D(orientation, center_3d - orientation * center_3d)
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
			body.name = Layout.building_id(i)
			body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
			body.add_to_group(&"metro_city_buildings")
			body.set_meta(&"impact_sound_cue", &"wall_hit")
			body.position = center_3d
			body.rotation.y = b.yaw
			var hull_size := size + Vector3.UP * 0.5
			_add_building_hull(body, hull_size, hull_size.y * 0.5)
			buildings_root.add_child(body)
			var volume := BoxOccluder3D.new()
			volume.size = size * 0.98
			var occluder := OccluderInstance3D.new()
			occluder.occluder = volume
			occluder.position = Vector3.UP * size.y * 0.5
			body.add_child(occluder)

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
		_building_frame = Transform3D.IDENTITY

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
	label.visibility_range_end_margin = 15.0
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
		label.visibility_range_end_margin = 12.0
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
	verts.append_array(PackedVector3Array([_building_frame * a, _building_frame * b, _building_frame * c, _building_frame * d]))
	var transformed_normal := _building_frame.basis * normal
	norms.append_array(PackedVector3Array([transformed_normal, transformed_normal, transformed_normal, transformed_normal]))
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
	_batch_cyl("curb", CURB_STONE, Vector3(c.x, 0.45, c.z), Vector3(9.4, 0.72, 9.4))
	_batch_cyl("fountain_water", Color("3f9da8"), Vector3(c.x, 0.74, c.z), Vector3(8.0, 0.24, 8.0))
	_batch_cyl("curb", CURB_STONE, Vector3(c.x, 1.65, c.z), Vector3(2.8, 2.2, 2.8))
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


func _pedestrian_entrance(parent: Node3D) -> void:
	var gate: Dictionary = Layout.PUBLIC_ENTRANCES[parent.name]
	var entrance := Node3D.new()
	entrance.name = "PedestrianEntrance"
	entrance.position = Vector3(gate.point.x, 0.09, gate.point.y)
	entrance.rotation.y = atan2(gate.normal.x, gate.normal.y)
	parent.add_child(entrance)
	var frame := entrance.transform
	for side: float in [-1.0, 1.0]:
		_batch_box("steel", STEEL, frame * Vector3(side * 2.05, 1.5, 0), Vector3(0.18, 3.0, 0.22))
	_batch_box("sign", INK, frame * Vector3(0, 2.93, 0), Vector3(4.35, 0.75, 0.32))
	_batch_box("rim", GOLD, frame * Vector3(0, 3.34, 0), Vector3(4.54, 0.1, 0.52))
	location_sign(entrance, "EntranceName", gate.name.to_upper(), Vector3(0, 2.93, 0.17), 0.007, 130.0)


func _build_uptown_park() -> void:
	var park := Node3D.new()
	park.name = "UptownBotanicalPark"
	_root.add_child(park)
	_pedestrian_entrance(park)
	var center: Vector2 = Roads.PARK_CENTER
	var lawn_outline := _ellipse(center, BOTANICAL_LAWN_RADII)
	var path_outer := _ellipse(center, Layout.PARK_WALK_RADII + Vector2.ONE * 1.7)
	var path_inner := _ellipse(center, Layout.PARK_WALK_RADII - Vector2.ONE * 1.7)
	var pond_center := center + Vector2(-18.0, -7.0)
	var pond_outline := _ellipse(pond_center, Vector2(23.0, 16.0))
	var lawn := _empty_uv_batch()
	for patch in _around_inset(lawn_outline, path_outer, center.x) + _around_inset(path_inner, pond_outline, pond_center.x):
		_add_ground_polygon(lawn, patch, 0.09, 8.0)
	_commit_batch(park, "BotanicalLawn", lawn, _mat("park_grass", Color("5b8754")), false)
	var trail := _empty_uv_batch()
	for patch in _around_inset(path_outer, path_inner, center.x):
		_add_ground_polygon(trail, patch, 0.09, 3.6)
	_commit_batch(park, "BotanicalTrail", trail, _mat("park_path", Color("c1b396")), false)
	var pond := _empty_uv_batch()
	_add_ground_polygon(pond, pond_outline, 0.09, 5.0)
	_commit_batch(park, "BotanicalPond", pond, _mat("park_water", Color("378a9e"), 0.18, 0.22), false)
	var gazebo := center + Vector2(31.0, 9.0)
	_batch_cyl("plaza_tile", Color("b8b0a0"), Vector3(gazebo.x, 0.20, gazebo.y), Vector3(12.5, 0.22, 12.5))
	_batch_cyl("teal_roof", TEAL, Vector3(gazebo.x, 4.6, gazebo.y), Vector3(10.8, 1.2, 10.8))
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var support := gazebo + Vector2(cos(angle), sin(angle)) * 4.5
		_batch_cyl("cream_paint", CREAM, Vector3(support.x, 2.2, support.y), Vector3(0.35, 4.2, 0.35))
	var gazebo_body := StaticBody3D.new()
	gazebo_body.name = "UptownParkGazebo"
	gazebo_body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	gazebo_body.position = Vector3(gazebo.x, 2.0, gazebo.y)
	var gazebo_shape := CylinderShape3D.new()
	gazebo_shape.radius = 4.9
	gazebo_shape.height = 4.0
	var gazebo_collider := CollisionShape3D.new()
	gazebo_collider.shape = gazebo_shape
	gazebo_body.add_child(gazebo_collider)
	park.add_child(gazebo_body)
	for i in range(34):
		var angle := TAU * float(i) / 34.0
		var point := center + Vector2(cos(angle), sin(angle)) * (Roads.PARK_RADII - Vector2(22.0, 21.0))
		if float(Roads.distance_to_roads(point).dist_asphalt) > 3.5:
			_place_tree(point, 1.0 + float(i % 4) * 0.13)
	for i in range(6):
		var point := center + Vector2(-7.0 + float(i) * 3.0, 26.0)
		_batch_box("botanical_bed", Color("4f734a"), Vector3(point.x, 0.25, point.y), Vector3(2.0, 0.3, 6.0))
		for offset: float in [-1.8, 0.0, 1.8]:
			_batch_cyl("garden_flower", CORAL, Vector3(point.x, 0.58, point.y + offset), Vector3(0.8, 0.6, 0.8))


func _build_civic_circle() -> void:
	var center: Vector2 = Roads.CIVIC_CENTER
	var monument := Node3D.new()
	monument.name = "CivicCircleMonument"
	_root.add_child(monument)
	var island := _empty_uv_batch()
	var outline := _ellipse(center, Vector2.ONE * CIVIC_ISLAND_RADIUS)
	_add_ground_polygon(island, outline, 0.13, 5.0)
	_commit_batch(monument, "CivicIslandPlaza", island, _mat("civic_stone", Color("b6af9e")), false)
	for i in range(outline.size()):
		_batch_line("curb", CURB_STONE, outline[i], outline[(i + 1) % outline.size()], 0.16, 0.42, 0.22)
	var origin := Vector3(center.x, 0.0, center.y)
	_batch_cyl("civic_stone", Color("d5ccba"), origin + Vector3.UP * 0.5, Vector3(20.0, 0.85, 20.0))
	_batch_cyl("fountain_water", Color("3f9da8"), origin + Vector3.UP * 0.97, Vector3(17.8, 0.13, 17.8))
	_batch_cyl("civic_stone", Color("d5ccba"), origin + Vector3.UP * 1.8, Vector3(8.0, 2.4, 8.0))
	_batch_cyl("fountain_water", Color("3f9da8"), origin + Vector3.UP * 3.05, Vector3(7.0, 0.14, 7.0))
	_solid_box(monument, "CivicObeliskBase", origin + Vector3.UP * 3.0, Vector3(5.5, 6.0, 5.5), "civic_stone", Color("d5ccba"))
	_solid_box(monument, "CivicObelisk", origin + Vector3.UP * 12.5, Vector3(2.4, 15.0, 2.4), "civic_stone", Color("d5ccba"))
	_batch_cyl("civic_gold", GOLD, origin + Vector3.UP * 21.0, Vector3(3.4, 2.6, 3.4), true)
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var point := center + Vector2(cos(angle), sin(angle)) * 24.0
		_place_tree(point, 1.10)
		var jet := center + Vector2(cos(angle), sin(angle)) * 8.0
		_batch_cyl("fountain_jet", Color("a8eef2"), Vector3(jet.x, 1.9, jet.y), Vector3(0.17, 2.0, 0.17), true)


func _build_harborfront() -> void:
	var bay := Node3D.new()
	bay.name = "HarborfrontBay"
	_root.add_child(bay)
	var coastline := Roads.coastline()
	var water_outline := PackedVector2Array(coastline)
	water_outline.append_array(PackedVector2Array([Vector2(coastline[-1].x, GROUND_HALF), Vector2(GROUND_HALF, GROUND_HALF), Vector2(GROUND_HALF, coastline[0].y)]))
	var water := _empty_uv_batch()
	_add_ground_polygon(water, water_outline, 0.0, 14.0)
	var water_shader := Shader.new()
	water_shader.code = """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec2 water_position;
void vertex() {
	water_position = VERTEX.xz;
}
void fragment() {
	float swell = sin(dot(water_position, vec2(0.19, 0.13)) + TIME * 0.72 + sin(water_position.y * 0.21) * 1.4);
	float ripple = sin(dot(water_position, vec2(0.49, -0.39)) - TIME * 0.91 + sin(water_position.x * 0.17) * 1.2);
	float sparkle = smoothstep(0.8, 1.0, swell * 0.72 + ripple * 0.28);
	ALBEDO = mix(vec3(0.08, 0.24, 0.31), vec3(0.16, 0.41, 0.47), swell * 0.34 + ripple * 0.16 + 0.5);
	ALBEDO += vec3(0.15, 0.21, 0.19) * sparkle * sparkle;
	ROUGHNESS = 0.22;
	METALLIC = 0.15;
}
"""
	var water_material := ShaderMaterial.new()
	water_material.shader = water_shader
	_commit_batch(bay, "HarborWater", water, water_material, false)
	var road_point: Vector2 = Roads.node_by_id("harbor_pier").pos
	var closest := coastline[0]
	var tangent := Vector2.DOWN
	var best_distance := INF
	for i in range(coastline.size() - 1):
		var point := Geometry2D.get_closest_point_to_segment(road_point, coastline[i], coastline[i + 1])
		var distance := road_point.distance_squared_to(point)
		if distance < best_distance:
			best_distance = distance
			closest = point
			tangent = (coastline[i + 1] - coastline[i]).normalized()
	var seawall := Node3D.new()
	seawall.name = "HarborSeawall"
	bay.add_child(seawall)
	var seawall_body := _compound_body(seawall, "SeawallBody")
	var wall := Roads.offset_points(coastline, -2.6)
	var rail := Roads.offset_points(coastline, -2.15)
	for i in range(coastline.size() - 1):
		var a := coastline[i]
		var b := coastline[i + 1]
		var direction := (b - a).normalized()
		var outward := Vector2(direction.y, -direction.x)
		var center := (a + b) * 0.5
		_batch_line("harbor_boardwalk", Color("967451"), a - outward * 1.0, b - outward * 1.0, 0.16, 6.0, 0.10)
		var start := (a - closest).dot(tangent)
		var end := (b - closest).dot(tangent)
		var spans: Array[Vector2] = [Vector2(0.0, 1.0)]
		if start < 8.75 and end > -8.75 and closest.distance_to(Geometry2D.get_closest_point_to_segment(closest, a, b)) < 9.0:
			spans = [Vector2(0.0, clampf(inverse_lerp(start, end, -8.75), 0.0, 1.0)),
				Vector2(clampf(inverse_lerp(start, end, 8.75), 0.0, 1.0), 1.0)]
		for span in spans:
			var wall_start := wall[i].lerp(wall[i + 1], span.x)
			var wall_end := wall[i].lerp(wall[i + 1], span.y)
			var length := wall_start.distance_to(wall_end)
			if length < 0.01:
				continue
			var wall_center := (wall_start + wall_end) * 0.5
			var wall_direction := wall_start.direction_to(wall_end)
			var rotation := Basis(Vector3.UP, atan2(wall_direction.x, wall_direction.y))
			_solid_part(seawall_body, Vector3(wall_center.x, 0.46, wall_center.y),
				Vector3(0.9, 0.9, length + 0.12), "harbor_seawall", Color("b0b2a7"), rotation)
			var rail_start := rail[i].lerp(rail[i + 1], span.x)
			var rail_end := rail[i].lerp(rail[i + 1], span.y)
			_batch_line("steel", STEEL, rail_start, rail_end, 1.2, 0.12, 0.12)
			for post: Vector2 in [rail_start, (rail_start + rail_end) * 0.5]:
				_batch_box("steel", STEEL, Vector3(post.x, 0.72, post.y), Vector3(0.13, 1.3, 0.13))
		var glint := center + outward * (12.0 + float(i % 5) * 5.0)
		_batch_line("water_glint", Color("83c6cc"), glint - direction * 1.5, glint + direction * 1.5, 0.025, 0.17)
	var pier := Node3D.new()
	pier.name = "HarborPier"
	bay.add_child(pier)
	var outward := Vector2(tangent.y, -tangent.x)
	var pier_rotation := Basis(Vector3.UP, atan2(outward.x, outward.y))
	var pier_center := closest + outward * 22.0
	_batch_box("harbor_boardwalk", Color("967451"), Vector3(pier_center.x, 0.11, pier_center.y), Vector3(18.0, 0.21, 52.0), false, pier_rotation)
	var pier_end := closest + outward * 47.0
	_solid_box(pier, "PierEndRail", Vector3(pier_end.x, 0.8, pier_end.y), Vector3(17.4, 0.8, 0.18), "pier_rail", CREAM, pier_rotation)
	for side: float in [-1.0, 1.0]:
		var edge_a := closest - outward * 3.0 + tangent * side * 8.5
		var edge_b := pier_end + tangent * side * 8.5
		var edge_center := (edge_a + edge_b) * 0.5
		_solid_box(pier, "PierSideRail_%d" % int(side), Vector3(edge_center.x, 0.8, edge_center.y),
			Vector3(0.18, 0.8, 50.0), "pier_rail", CREAM, pier_rotation)
		for j in range(10):
			var point := edge_a.lerp(edge_b, float(j) / 9.0)
			_batch_box("wood", WOOD, Vector3(point.x, 0.68, point.y), Vector3(0.25, 1.3, 0.25))
	var beacon := closest + outward * 42.0
	var lighthouse := StaticBody3D.new()
	lighthouse.name = "HarborBeacon"
	lighthouse.position = Vector3(beacon.x, 6.0, beacon.y)
	lighthouse.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	var beacon_shape := CylinderShape3D.new()
	beacon_shape.radius = 2.5
	beacon_shape.height = 12.0
	var beacon_collider := CollisionShape3D.new()
	beacon_collider.shape = beacon_shape
	lighthouse.add_child(beacon_collider)
	pier.add_child(lighthouse)
	_batch_cyl("cream_paint", CREAM, Vector3(beacon.x, 6.0, beacon.y), Vector3(5.0, 12.0, 5.0))
	for height: float in [3.0, 8.0]:
		_batch_cyl("harbor_beacon_red", CORAL, Vector3(beacon.x, height, beacon.y), Vector3(5.08, 1.8, 5.08))
	_batch_cyl("charcoal", CHARCOAL, Vector3(beacon.x, 12.3, beacon.y), Vector3(6.5, 0.55, 6.5))
	_batch_cyl("beacon_glow", Color("ffedb7"), Vector3(beacon.x, 13.6, beacon.y), Vector3(3.4, 2.2, 3.4), true)
	_batch_cyl("harbor_beacon_red", CORAL, Vector3(beacon.x, 15.0, beacon.y), Vector3(5.0, 0.65, 5.0))
	var boats := Node3D.new()
	boats.name = "HarborBoats"
	bay.add_child(boats)
	for i in range(5):
		var point := closest + outward * (18.0 + float(i % 2) * 15.0) + tangent * (22.0 + float(i) * 13.0)
		var boat := Node3D.new()
		boat.name = "MooredBoat_%02d" % i
		boat.position = Vector3(point.x, 0.0, point.y)
		boats.add_child(boat)
		_batch_cyl("boat_hull", Color("dce0d2"), Vector3(point.x, 0.65, point.y), Vector3(5.0, 1.2, 12.0), false, pier_rotation)
		_batch_box("boat_trim", CORAL, Vector3(point.x, 1.2, point.y), Vector3(4.5, 0.45, 10.0), false, pier_rotation)
		_batch_box("cream_paint", CREAM, Vector3(point.x, 2.0, point.y), Vector3(3.2, 1.5, 4.5), false, pier_rotation)
		_batch_box("boat_window", GLASS, Vector3(point.x, 2.35, point.y), Vector3(3.24, 0.75, 3.4), false, pier_rotation)
		_batch_cyl("steel", STEEL, Vector3(point.x, 5.4, point.y), Vector3(0.16, 7.0, 0.16))


func _build_arts_museum() -> void:
	var plaza := Node3D.new()
	plaza.name = "ArtsMuseumPlaza"
	_root.add_child(plaza)
	var center: Vector2 = Roads.MUSEUM_CENTER
	var base := Vector3(center.x, 0.0, center.y)
	_batch_box("museum_stone", Color("d9d4c4"), base + Vector3.UP * 0.15, Vector3(76.0, 0.12, 62.0))
	_solid_box(plaza, "MuseumLowerHall", base + Vector3(0.0, 5.3, -10.0), Vector3(58.0, 10.4, 27.0), "museum_white", Color("eee9d9"))
	_solid_box(plaza, "MuseumTerrace", base + Vector3(4.0, 12.2, -12.0), Vector3(43.0, 4.0, 21.0), "museum_white", Color("eee9d9"))
	_solid_box(plaza, "MuseumUpperHall", base + Vector3(8.0, 16.5, -14.0), Vector3(28.0, 5.0, 15.0), "museum_white", Color("eee9d9"))
	_batch_box("museum_glass", Color("497b89"), base + Vector3(0.0, 4.5, 3.62), Vector3(45.0, 6.0, 0.15))
	for i in range(8):
		_batch_box("museum_white", Color("eee9d9"), base + Vector3(float(i) * 6.0 - 21.0, 4.8, 4.0), Vector3(0.8, 8.6, 1.0))
	for i in range(5):
		_batch_box("museum_stone", Color("d9d4c4"), base + Vector3(0.0, 0.20 + float(i) * 0.15, 8.0 + float(4 - i) * 1.1), Vector3(48.0, 0.22, 1.15))
	for offset: Vector2 in [Vector2(-24.0, 20.0), Vector2(24.0, 20.0)]:
		var sculpture := base + Vector3(offset.x, 1.0, offset.y)
		_solid_box(plaza, "SculpturePlinth", sculpture, Vector3(5.2, 1.6, 5.2), "museum_white", Color("eee9d9"))
		_batch_box("sculpture_gold", GOLD, sculpture + Vector3.UP * 4.3, Vector3(1.2, 7.0, 1.2), false, Basis(Vector3.FORWARD, 0.42))
		_batch_box("sculpture_teal", TEAL, sculpture + Vector3.UP * 4.3, Vector3(5.8, 1.1, 1.1), false, Basis(Vector3.FORWARD, -0.42))
	for offset: Vector2 in [Vector2(-33.0, 18.0), Vector2(-33.0, -20.0), Vector2(33.0, 18.0), Vector2(33.0, -20.0)]:
		_place_tree(center + offset, 1.25)


func _build_skyline_drive() -> void:
	var heights := Node3D.new()
	heights.name = "SkylineDrive"
	_root.add_child(heights)
	var retaining := _compound_body(heights, "RetainingWalls")
	var surface := _empty_uv_batch()
	var across := Vector3.BACK * Roads.SKYLINE_DECK.size.y * 0.5
	for i in range(1, Roads.SKYLINE_PROFILE.size()):
		var start: Vector2 = Roads.SKYLINE_PROFILE[i - 1]
		var finish: Vector2 = Roads.SKYLINE_PROFILE[i]
		var a := Vector3(start.x, start.y, Roads.SKYLINE_Z)
		var b := Vector3(finish.x, finish.y, Roads.SKYLINE_Z)
		var center := (a + b) * 0.5
		var grade := Basis(Vector3.BACK, (finish - start).angle())
		var length := a.distance_to(b)
		_append_uv_quad(surface, a + across, b + across, b - across, a - across, grade.y, length / 3.2, Roads.SKYLINE_DECK.size.y / 3.2)
		for side: float in [-1.0, 1.0]:
			var edge := center + across * side
			_solid_part(retaining, edge - Vector3.UP * 6.0, Vector3(length, 13.4, 0.55), "concrete", Color("4b636b"), grade)
			_batch_box("fascia", TEAL, edge + Vector3(0, -0.52, side * 0.33), Vector3(length, 1.6, 0.25), false, grade)
			_batch_box("rim", GOLD, edge + Vector3.UP * 0.56, Vector3(length, 0.17, 0.64), false, grade)
			_batch_box("steel", STEEL, edge + Vector3.UP * 1.1, Vector3(length, 0.11, 0.16), false, grade)
			_batch_box("edge_paint", CREAM, center + Vector3(0, 0.026, side * 8.15), Vector3(length, 0.012, 0.11), false, grade)
			_batch_box("center_paint", GOLD, center + Vector3(0, 0.026, side * 0.2), Vector3(length, 0.012, 0.14), false, grade)
			for j in range(0, int(b.x - a.x), 5):
				var post := edge + (b - a) * (float(j) / (b.x - a.x) - 0.5)
				_batch_box("steel", STEEL, post + Vector3.UP * 0.9, Vector3(0.14, 0.48, 0.14))
				_batch_box("amber", GOLD, post + Vector3.UP * 1.18, Vector3(0.22, 0.14, 0.15), true)
				if j % 10 == 0:
					_batch_box("lane_paint", CREAM, post + Vector3(0, 0.026, -side * 4.86) + grade.x * 2.0, Vector3(3.8, 0.012, 0.13), false, grade)
	var asphalt := _root.get_node("MetroCityTerrain") as MeshInstance3D
	var deck := _commit_batch(heights, "RoadDeck", surface, asphalt.material_override, true)
	var body := StaticBody3D.new()
	body.add_to_group(&"driving_terrain")
	if _root.for_vehicle_flight:
		body.collision_layer |= AlderLayout.FLIGHT_SURFACE_MASK
	var collider := CollisionShape3D.new()
	collider.shape = deck.mesh.create_trimesh_shape()
	body.add_child(collider)
	deck.add_child(body)
	var lamp_body := _compound_body(heights, "SkylineLamps")
	for side: float in [-1.0, 1.0]:
		for x in range(-250, 201, 40):
			var lamp := Vector3(x, Roads.ground_height(Vector2(x, Roads.SKYLINE_Z)) + 0.65, Roads.SKYLINE_Z + side * 9.0)
			var work_index := -1
			if not bucket_lamps.is_empty() and side < 0.0:
				var street: Dictionary = Layout.WORK_STREETS["North Heights"]
				var offset := x - int(Roads.NODE_POSITIONS.heights_west.x)
				if offset in street.bays:
					work_index = Layout.lamp_index("North Heights", street.bays.find(offset))
			_place_streetlamp(lamp, 0, -side, heights, work_index, lamp_body)
			var flag := lamp + Vector3(0, 4.1, side * 0.96)
			_batch_box("pennant", CORAL, flag, Vector3(0.12, 2.6, 1.92))
			_batch_box("border", GOLD, flag - Vector3.UP * 1.04, Vector3(0.16, 0.22, 1.92))
		var sign_x := -30.0 - side * 120.0
		var sign := Vector3(sign_x, Roads.ground_height(Vector2(sign_x, Roads.SKYLINE_Z)) + 4.0, Roads.SKYLINE_Z + side * 12.5)
		_batch_box("steel", STEEL, Vector3(sign.x, sign.y * 0.5, sign.z), Vector3(0.25, sign.y, 0.25))
		_batch_box("sign", INK, sign, Vector3(0.26, 1.8, 6.8))
		_batch_box("rim", GOLD, sign + Vector3.UP * 0.84, Vector3(0.3, 0.14, 6.8))
		var caption := location_sign(heights, "HeightsName", "NORTH HEIGHTS", sign - Vector3.RIGHT * side * 0.14, 0.013)
		caption.rotation.y = -side * PI * 0.5
	_build_heights_park(heights)


func _build_heights_park(heights: Node3D) -> void:
	var terraces := _compound_body(heights, "Terraces")
	for side: float in [-1.0, 1.0]:
		var grass_z := Roads.SKYLINE_Z + side * 45.0
		_batch_box("park_grass", SAGE, Vector3(-30, 0.07, grass_z), Vector3(500, 0.1, 18))
		for x in range(-255, 196, 30):
			var rise := Roads.ground_height(Vector2(x, Roads.SKYLINE_Z))
			for tier in 2:
				var z := Roads.SKYLINE_Z + side * (16.0 + tier * 12.0)
				var height := 0.65 + rise * (0.65 - tier * 0.35)
				var bed := Vector3(x, height * 0.5, z)
				_solid_part(terraces, bed, Vector3(30, height, 12), "garden_wall", Color("bda88a"))
				_batch_box("park_grass", LEAF_LIGHT if tier == 0 else SAGE, Vector3(x, height, z), Vector3(30, 0.3, 12))
				_place_tree(Vector2(x - 6, z), 1.3 + 0.2 * tier, height)
				_place_tree(Vector2(x + 7, z), 1.65 - 0.2 * tier, height)
			_place_tree(Vector2(x, grass_z), 1.85)
			_batch_box("flower_bed", CORAL if x % 4 == 1 else GOLD, Vector3(x, 0.42, grass_z - side * 6), Vector3(22, 0.65, 1.25))
	for block in 3:
		var x := -190.0 + block * 160.0
		var center := Vector3(x, 0.075, -958)
		_batch_box("park_grass", Color("6c995b"), center, Vector3(149, 0.1, 101))
		_batch_box("trail", Color("decda9"), center + Vector3.UP * 0.055, Vector3(6, 0.08, 101))
		for side: float in [-1.0, 1.0]:
			var plot := center + Vector3(side * 37, 0, 0)
			if block == 1:
				_batch_cyl("basin", CURB_STONE, plot, Vector3(51, 0.21, 72))
				_batch_cyl("water", Color("389ba6"), plot + Vector3.UP * 0.04, Vector3(46, 0.2, 67))
			else:
				_batch_box("trail", CURB_STONE, plot, Vector3(48, 0.23, 72))
				_batch_box("lawn", LEAF, plot + Vector3.UP * 0.04, Vector3(40, 0.2, 64))
				for row in range(-1, 2):
					for column in range(-2, 3):
						_place_tree(Vector2(plot.x + row * 12, plot.z + column * 12), 1.45 + 0.25 * sin(row + column))
			for j in range(-2, 3):
				_place_tree(Vector2(x + side * 67, center.z + j * 20), 1.5 + 0.3 * cos(j))
				if abs(j) == 2:
					_place_tree(Vector2(x + side * 24, center.z + j * 21), 1.5)


func _build_outer_districts() -> void:
	var foundry := Node3D.new()
	foundry.name = "FoundryRow"
	_root.add_child(foundry)
	var mills := _compound_body(foundry, "BrickMills")
	for hall in 4:
		var center := Vector3(Layout.FOUNDRY.get_center().x, 0, Layout.FOUNDRY.position.y + 27 + hall * 60)
		_solid_part(mills, center + Vector3.UP * 5.0, Vector3(56, 10, 46), "mill_brick", Color("9f4e37"))
		for bay in 5:
			var module := center + Vector3(0, 0, (bay - 2) * 9.0)
			_batch_box("roof", CHARCOAL, module + Vector3.UP * 11.4, Vector3(57, 0.42, 9.6), false, Basis(Vector3.RIGHT, -0.29))
			_batch_box("skylight", GLASS, module + Vector3(0, 11.3, 4.42), Vector3(56, 2.6, 0.18))
			_batch_box("skylight", GLASS, module + Vector3(-28.01, 10.57, 2.25), Vector3(0.16, 1.13, 4.4))
			_batch_box("shutter", STEEL, module + Vector3(-28.05, 2.6, 0), Vector3(0.16, 5.2, 6.6))
			_batch_box("canopy", TEAL, module + Vector3(-29, 5.4, 0), Vector3(2.5, 0.3, 7))
			for pane in 4:
				_batch_box("mill_glass", GLASS, module + Vector3(-28.1, 8, (pane - 1.5) * 1.9), Vector3(0.22, 2.1, 1.6))
		var stack := center + Vector3(18, 0, -12)
		_batch_cyl("brick", Color("a25340"), stack + Vector3.UP * 19, Vector3(4.5, 38, 4.5))
		for band in 3:
			_batch_cyl("stack_band", CREAM, stack + Vector3.UP * (28 + band * 4), Vector3(4.6, 1.2, 4.6))
	var quay := Node3D.new()
	quay.name = "Quayside"
	_root.add_child(quay)
	var containers := _compound_body(quay, "Containers")
	var cranes := _compound_body(quay, "GantryCranes")
	var paints := [TEAL, CORAL, GOLD, GLASS]
	for row in 6:
		for bay in 3:
			var base := Vector3(Layout.QUAY_YARD.position.x + 8 + bay * 17, 0, Layout.QUAY_YARD.position.y + 14 + row * 33)
			for level in range(1 + (row + bay * 2) % 3):
				var at := base + Vector3.UP * (1.5 + level * 3)
				var paint: Color = paints[(row + bay + level) % paints.size()]
				_solid_part(containers, at, Vector3(12, 3, 3.2), "container", paint)
				for rib in 7:
					_batch_box("rail", paint.darkened(0.15), at + Vector3(6.04, 0, (rib - 3) * 0.44), Vector3(0.16, 2.8, 0.12))
		if row % 2 == 0:
			var crane := Vector3(Layout.QUAY_YARD.get_center().x, 0, Layout.QUAY_YARD.position.y + 21 + row * 33)
			for side: float in [-1.0, 1.0]:
				_solid_part(cranes, crane + Vector3(26 * side, 10, 0), Vector3(1.6, 20, 2), "gantry", GOLD)
			_solid_part(cranes, crane + Vector3.UP * 20, Vector3(62, 2, 2.5), "gantry", GOLD)
			_batch_box("cab", GLASS, crane + Vector3(22, 17.5, 0), Vector3(4, 3, 3))
			for side: float in [-1.0, 1.0]:
				_batch_box("cable", INK, crane + Vector3(3 * side, 14, 0), Vector3(0.1, 10, 0.1))
			_batch_box("spreader", CORAL, crane + Vector3.UP * 9.0, Vector3(8, 0.7, 1.6))
	var gardens := Node3D.new()
	gardens.name = "SouthGardens"
	_root.add_child(gardens)
	var garden_walls := _compound_body(gardens, "GardenWalls")
	for i in 7:
		var terrace := Vector3(Layout.GARDENS.position.x + 28 + i * 58, 0, Layout.GARDENS.get_center().y)
		for tier in 3:
			var width := 46.0 - tier * 10.0
			var center := terrace + Vector3.UP * (tier * 2.1 + 1.05)
			_solid_part(garden_walls, center, Vector3(width, 2.1, width), "stone", CURB_STONE)
			_batch_box("lawn", SAGE, center + Vector3.UP * 1.1, Vector3(width + 0.4, 0.18, width + 0.4))
			for side: float in [-1.0, 1.0]:
				_batch_box("blooms", Color("d96076") if tier % 2 == 0 else GOLD, center + Vector3(0, 1.42, (width * 0.5 - 1.0) * side), Vector3(width - 2, 0.7, 1.1))
		for side: float in [-1.0, 1.0]:
			_place_tree(Vector2(terrace.x, terrace.z + side * 30), 1.5)


func _build_facilities() -> void:
	var driveways := _empty_uv_batch()
	var pavement := Color("59656a")
	var repairs := Node3D.new()
	repairs.name = "RepairStations"
	_root.add_child(repairs)
	var district_sites := Node3D.new()
	district_sites.name = "DistrictFacilities"
	_root.add_child(district_sites)
	for site in Facilities.sites():
		if not site.outer and site.kind != "repair":
			continue
		var station := Node3D.new()
		station.name = site.id
		station.transform = site.pose
		var parent := repairs if site.kind == "repair" else district_sites
		parent.add_child(station)
		_building_frame = site.pose
		_facility_compound = null
		var size: Vector2 = site.size
		var deck := Vector3(size.x - 0.5, 0.035, size.y)
		box(station, Vector3(0, 0.09, -size.y * 0.5), deck, pavement)
		if not site.driveway.is_empty():
			_add_ground_polygon(driveways, site.driveway, site.pose.origin.y + 0.09 + deck.y * 0.5, 3.6)
		mark_bay(station, site.bay, GOLD)
		match site.kind:
			"police":
				station.add_child(Police.new(site))
			"er":
				Dispatch.build_clinic(station, site, self)
			"repair":
				_build_repair(station, site)
			"transit":
				Works.build_terminal(station, site, self)
			"warehouse":
				Yard.build_warehouse(station, site, self)
			"transfer":
				Works.build_transfer(station, site, self)
	_facility_compound = null
	_building_frame = Transform3D.IDENTITY
	_commit_batch(_root, "FacilityDriveways", driveways, _mat("facility_driveways", pavement), false)


func box(parent: Node3D, center: Vector3, size: Vector3, color: Color, solid_name := "", orientation := Basis.IDENTITY) -> void:
	if solid_name.is_empty():
		_batch_box("facility", color, center, size, false, orientation)
	elif solid_name == "+" and _facility_compound != null:
		_batch_box("facility", color, center, size, false, orientation)
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = _facility_compound.transform.affine_inverse() * Transform3D(orientation, center)
		_facility_compound.add_child(collider)
	else:
		var body := _solid_box(parent, solid_name, center, size, "facility", color, orientation)
		if _facility_compound == null:
			_facility_compound = body


func mark_bay(parent: Node3D, bay: Rect2, color: Color) -> void:
	var center := bay.get_center()
	for side: float in [-1, 1]:
		box(parent, Vector3(center.x + side * (bay.size.x * 0.5 - 0.08), 0.135, center.y), Vector3(0.16, 0.015, bay.size.y), color)
		box(parent, Vector3(center.x, 0.135, center.y + side * (bay.size.y * 0.5 - 0.08)), Vector3(bay.size.x - 0.32, 0.015, 0.16), color)


func _build_repair(station: Node3D, site: Dictionary) -> void:
	var bay: Rect2 = site.bay
	var z := bay.get_center().y
	var height := Layout.REPAIR_CLEARANCE
	box(station, Vector3(0, 0.117, z), Vector3(bay.size.x, 0.018, bay.size.y), CHARCOAL)
	box(station, Vector3(0, height + 0.74, z), Vector3(bay.size.x + 2, 1.48, bay.size.y + 1.3), site.roof, "Canopy")
	box(station, Vector3(0, height * 0.5, bay.position.y - 0.4), Vector3(bay.size.x, height, 0.8), site.facade, "BackWall")
	box(station, Vector3(0, height + 0.75, bay.end.y + 0.66), Vector3(17.9, 1.44, 0.08), INK)
	for side: float in [-1, 1]:
		var x := (bay.size.x * 0.5 + 0.4) * side
		var wall_name := "WestWall" if side > 0 else "EastWall"
		box(station, Vector3(x, height * 0.5, z), Vector3(0.8, height, bay.size.y + 0.8), site.facade, wall_name)
		box(station, Vector3(4.9 * side, 0.12, bay.end.y * 0.5), Vector3(0.24, 0.014, -bay.end.y), GOLD)
		box(station, Vector3(x, height * 0.5, bay.end.y - 0.25), Vector3(0.8, height, 1.3), TEAL)
		_batch_box("repair_lights", CREAM, Vector3(4 * side, height + 0.04, z), Vector3(0.3, 0.075, 9), true)
		var blade := location_sign(station, "RepairBlade", "REPAIR", Vector3(side * (bay.size.x * 0.5 + 1.02), height + 0.76, bay.end.y - 1.75), 0.020, 140.0)
		blade.rotation.y = side * PI * 0.5
		for jaw: float in [-1, 1]:
			box(station, Vector3(side * 7.98 + jaw * 0.19, height + 1.05, bay.end.y + 0.73), Vector3(0.16, 0.48, 0.06), CREAM, "", Basis(Vector3.BACK, -jaw * 0.36))
		box(station, Vector3(side * 7.98, height + 0.53, bay.end.y + 0.73), Vector3(0.18, 0.72, 0.06), CREAM)
	location_sign(station, "RepairStationName", site.name.to_upper(), Vector3(0, height + 0.75, bay.end.y + 0.73), 0.024, 180.0)


func _compound_body(parent: Node3D, node_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	body.set_meta(&"impact_sound_cue", &"wall_hit")
	parent.add_child(body)
	return body


func _solid_part(body: StaticBody3D, center: Vector3, size: Vector3, key: String, color: Color, orientation := Basis.IDENTITY) -> void:
	_batch_box(key, color, center, size, false, orientation)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(orientation, center)
	body.add_child(collider)


func _solid_box(parent: Node3D, node_name: String, center: Vector3, size: Vector3, key: String, color: Color, orientation := Basis.IDENTITY) -> StaticBody3D:
	_batch_box(key, color, center, size, false, orientation)
	var body := StaticBody3D.new()
	body.name = node_name
	body.transform = Transform3D(orientation, center)
	body.collision_layer |= Layout.WRECK_OBSTACLE_MASK
	body.set_meta(&"impact_sound_cue", &"wall_hit")
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body


func _build_street_furniture() -> void:
	var furniture := Node3D.new()
	furniture.name = "StreetFurniture"
	_root.add_child(furniture)
	var colliders := _compound_body(furniture, "StreetFurnitureColliders")
	var service_poles: Array[Vector2] = []
	if not bucket_lamps.is_empty():
		for district: String in Layout.WORK_STREETS:
			if district == "North Heights":
				continue
			var street: Dictionary = Layout.WORK_STREETS[district]
			var edge := Roads.edge_by_id(street.edge)
			for i in 2:
				var sample := Roads.sample_edge(edge, street.bays[i])
				var inward: Vector2 = -sample.right * street.side
				var point: Vector2 = sample.pos - inward * (edge.width * 0.5 + 3.1)
				service_poles.append(point)
				_place_streetlamp(Vector3(point.x, 0.09, point.y), inward.x, inward.y, furniture, Layout.lamp_index(district, i), colliders)
	for item in Layout.street_furniture():
		var point: Vector2 = item.point
		if service_poles.any(func(pole: Vector2) -> bool: return pole.distance_squared_to(point) < 36.0):
			continue
		if item.index % 2 == 0:
			var lamp_work := BUCKET_LAMP_EDGES.find(item.edge_id) if not bucket_lamps.is_empty() else -1
			var work_index := lamp_work if lamp_work >= 0 and item.index == BUCKET_LAMP_SAMPLES[lamp_work] and item.side > 0.0 else -1
			_place_streetlamp(Vector3(point.x, 0.09, point.y), item.inward.x, item.inward.y, furniture, work_index, colliders)
		else:
			_place_tree(point, 1.0)
	var bay_paint := _empty_uv_batch()
	for anchor: Dictionary in Roads.bus_stop_anchors():
		var direction: Vector2 = anchor.dir
		var point: Vector2 = anchor.curb_pos + Roads.right_of(direction) * BUS_SHELTER_OFFSET
		var shelter := Node3D.new()
		shelter.name = "BusShelter_" + String(anchor.id)
		shelter.set_meta(&"edge_id", anchor.edge_id)
		shelter.set_meta(&"curb_pos", anchor.curb_pos)
		furniture.add_child(shelter)
		var shelter_body := _compound_body(shelter, "ShelterBody")
		_place_bus_stop(Vector3(point.x, Roads.ground_height(point) + 0.09, point.y), atan2(direction.y, -direction.x), shelter_body)
		_place_bus_bay(anchor, shelter, bay_paint)
		_place_bus_sign(anchor, shelter, shelter_body)
	var bays := _commit_batch(furniture, "CityBusStopBays", bay_paint, _mat("bus_bay_paint", Color("ffd349"), 0.78, 0.0, GOLD, 0.18), false)
	if bays != null:
		bays.visibility_range_end = 360.0 + bays.mesh.get_aabb().size.length() * 0.5
		bays.visibility_range_end_margin = 20.0


func _place_bus_bay(anchor: Dictionary, parent: Node3D, paint: Dictionary) -> void:
	var center: Vector2 = anchor.pos
	var direction: Vector2 = anchor.dir
	var right := Roads.right_of(direction)
	var half := Transit.BAY_SIZE * 0.5 - Vector2.ONE * 0.09
	var corners := PackedVector2Array([
		center - direction * half.y - right * half.x,
		center + direction * half.y - right * half.x,
		center + direction * half.y + right * half.x,
		center - direction * half.y + right * half.x,
	])
	var first_vertex: int = (paint.v as PackedVector3Array).size()
	for index in corners.size():
		_paint_stroke(paint, PackedVector2Array([corners[index], corners[(index + 1) % corners.size()]]), 0.0, 0.18)
	for index in range(8):
		var along := -5.2 + float(index) * 1.4
		_paint_stroke(paint, PackedVector2Array([
			center + direction * along + right * 1.30,
			center + direction * (along + 0.65) + right * (half.x - 0.12),
		]), 0.0, 0.12)
	var vertices: PackedVector3Array = paint.v
	for i in range(first_vertex, vertices.size()):
		vertices[i].y = Roads.ground_height(Vector2(vertices[i].x, vertices[i].z)) + 0.030
	paint.v = vertices
	var bay := MeshInstance3D.new()
	bay.name = "DesignatedStopBay"
	bay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bay.set_meta(&"stop_id", anchor.id)
	bay.set_meta(&"center", center)
	bay.set_meta(&"size", Transit.BAY_SIZE)
	parent.add_child(bay)
	var marking := Label3D.new()
	marking.name = "BusGroundMarking"
	marking.text = "BUS STOP"
	marking.font = AppLocale.title_font()
	marking.font_size = 96
	marking.modulate = Color("ffd349")
	marking.outline_size = 0
	marking.visibility_range_end = 120.0
	marking.visibility_range_end_margin = 12.0
	marking.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pose := Roads.road_pose(center - right * 0.35, direction, 0.5)
	marking.transform = pose.translated(Vector3.UP * 0.036).rotated_local(Vector3.RIGHT, -PI * 0.5)
	parent.add_child(marking)
	_localized_signs[marking] = marking.text


func _place_bus_sign(anchor: Dictionary, parent: Node3D, colliders: StaticBody3D) -> void:
	var direction: Vector2 = anchor.dir
	var right := Roads.right_of(direction)
	var point: Vector2 = anchor.curb_pos + right * BUS_SHELTER_OFFSET + direction * 3.6
	var origin := Vector3(point.x, Roads.ground_height(point) + 0.09, point.y)
	var facing := Basis(Vector3.UP, atan2(-right.x, -right.y))
	var sign := Node3D.new()
	sign.name = "IlluminatedBusStopSign"
	sign.position = origin
	parent.add_child(sign)
	_batch_cyl("steel", STEEL, origin + Vector3.UP * 2.05, Vector3(0.22, 4.1, 0.22))
	_batch_box("bus_sign_board", INK, origin + Vector3.UP * 4.25, Vector3(3.65, 1.34, 0.20), false, facing)
	_batch_box("bus_sign_glow", CREAM, origin + Vector3.UP * 4.25 + facing.z * 0.115, Vector3(3.43, 1.12, 0.035), true, facing)
	_batch_box("bus_sign_gold", Color("ffd349"), origin + Vector3.UP * 4.96, Vector3(3.65, 0.10, 0.26), true, facing)
	var routes: PackedStringArray = []
	for route: Dictionary in Transit.BusService.ROUTES.values():
		if anchor.id in route.stops:
			routes.append(route.code)
	for line: Dictionary in [
		{"name": "StopName", "text": String(anchor.name).to_upper(), "y": 4.47, "color": INK},
		{"name": "RouteCodes", "text": " · ".join(routes), "y": 4.00, "color": TEAL},
	]:
		var label := Label3D.new()
		label.name = line.name
		label.text = line.text
		label.font = AppLocale.title_font()
		label.font_size = 64
		label.modulate = line.color
		label.outline_size = 0
		label.visibility_range_end = 150.0
		label.visibility_range_end_margin = 15.0
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.transform = Transform3D(facing, Vector3.UP * float(line.y) + facing.z * 0.15)
		sign.add_child(label)
		_localized_signs[label] = label.text
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.14
	shape.height = 4.1
	collider.shape = shape
	collider.position = origin + Vector3.UP * 2.05
	colliders.add_child(collider)


func _place_streetlamp(pos: Vector3, arm_x: float, arm_z: float, parent: Node3D, work_index: int, colliders: StaticBody3D) -> void:
	var arm := Vector3(arm_x, 0.0, arm_z)
	var rotation := Basis(Vector3.UP, atan2(arm_x, arm_z))
	var height := 6.95
	var reach := 2.1
	if work_index >= 0:
		var on_deck := pos.y > 1.0
		height = CivicWorksite.LAMP_HEIGHTS[work_index % 2] - (0.65 if on_deck else pos.y)
		reach = 2.3 if on_deck else BUCKET_LAMP_REACH
	var pole_height := height + 0.25
	_batch_cyl("charcoal", CHARCOAL, pos + Vector3.UP * pole_height * 0.5, Vector3(0.22, pole_height, 0.22))
	_batch_box("charcoal", CHARCOAL, pos + Vector3.UP * (height + 0.2) + arm * (reach * 0.5 + 0.05), Vector3(0.18, 0.18, reach + 0.2), false, rotation)
	var lens_pos := pos + Vector3.UP * height + arm * reach
	var lens_size := Vector3(0.68, 0.18, 0.42)
	if work_index >= 0:
		var lens := Parts.block(parent, lens_pos, lens_size, Color("5a625b"))
		lens.name = "ServiceLamp%d" % (work_index + 1)
		lens.basis = rotation
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		CivicWorksite.illuminate(lens)
		if work_index >= BUCKET_LAMP_EDGES.size():
			CivicWorksite.lamp_glow(lens, lens)
		bucket_lamps[work_index] = lens
	else:
		_batch_box("lamp_glow", Color("fff1c4"), lens_pos, lens_size, true, rotation)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.18
	shape.height = 3.6
	col.shape = shape
	col.position = pos + Vector3.UP * 1.8
	colliders.add_child(col)


func _place_bus_stop(pos: Vector3, yaw: float, colliders: StaticBody3D) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_batch_box("charcoal", CHARCOAL, pos + rot * Vector3(0.0, 2.85, 0.0), Vector3(4.8, 0.20, 2.0), false, rot)
	_batch_box("teal_glass", Color("45969c"), pos + rot * Vector3(0.0, 1.5, -0.82), Vector3(4.4, 2.4, 0.10), false, rot)
	for sx: float in [-2.15, 2.15]:
		_batch_box("charcoal", CHARCOAL, pos + rot * Vector3(sx, 1.4, -0.82), Vector3(0.16, 2.8, 0.16), false, rot)
	_batch_box("wood", WOOD, pos + rot * Vector3(0.0, 0.52, -0.35), Vector3(3.2, 0.14, 0.56), false, rot)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.6, 2.8, 0.9)
	col.shape = shape
	col.transform = Transform3D(rot, pos + rot * Vector3(0.0, 1.4, -0.5))
	colliders.add_child(col)


func _place_tree(pt: Vector2, scale_f: float, elevation := 0.0) -> void:
	if Layout.district_reserved(pt, 1.8 * scale_f):
		return
	var h := 4.2 * scale_f
	var base := Vector3(pt.x, elevation, pt.y)
	_batch_box("charcoal", CHARCOAL, base + Vector3.UP * 0.12, Vector3(1.8, 0.06, 1.8))
	_batch_cyl("wood", WOOD, base + Vector3.UP * h * 0.42, Vector3(0.36 * scale_f, h * 0.84, 0.36 * scale_f))
	_append_prim("leaf_dark", LEAF, _crown_arrays, Transform3D(Basis.from_scale(Vector3(3.6 * scale_f, 2.6 * scale_f, 3.6 * scale_f)), base + Vector3.UP * (h + 0.55 * scale_f)), false)
	_append_prim("leaf_light", LEAF_LIGHT, _crown_arrays, Transform3D(Basis.from_scale(Vector3(2.5 * scale_f, 2.1 * scale_f, 2.5 * scale_f)), base + Vector3(0.38 * scale_f, h + 1.45 * scale_f, -0.25 * scale_f)), false)


func _build_alley_details() -> void:
	var details := Node3D.new()
	details.name = "AlleyDetails"
	_root.add_child(details)
	for edge: Dictionary in Roads.edges():
		if edge.road_class != "alley":
			continue
		var distance := maxf(12.0, Roads.junction_clearance(edge, true) + 5.0)
		var end := float(edge.length) - maxf(12.0, Roads.junction_clearance(edge, false) + 5.0)
		var index := 0
		while distance < end:
			var sample := Roads.sample_edge(edge, distance)
			var side := -1.0 if index % 2 == 0 else 1.0
			var point: Vector2 = sample.pos + sample.right * side * (float(edge.width) * 0.5 + 0.85)
			var direction: Vector2 = sample.dir
			var rotation := Basis(Vector3.UP, atan2(direction.x, direction.y))
			if not Layout.curb_reserved(point, 1.5) and float(Roads.distance_to_roads(point).dist_asphalt) > 0.65:
				var origin := Vector3(point.x, 0.09, point.y)
				if index % 3 == 0:
					_batch_box("dumpster", Color("2d5247"), origin + Vector3.UP * 0.68, Vector3(1.05, 1.25, 2.1), false, rotation)
					_batch_box("charcoal", CHARCOAL, origin + Vector3.UP * 1.34, Vector3(1.10, 0.12, 2.15), false, rotation)
				elif index % 3 == 1:
					_batch_box("alley_vending", CORAL, origin + Vector3.UP * 1.05, Vector3(0.85, 2.05, 1.15), false, rotation)
					_batch_box("vending_glow", Color("fff4d4"), origin + rotation * Vector3(-side * 0.44, 1.25, 0.0), Vector3(0.08, 1.05, 0.82), true, rotation)
				if edge.cobble:
					var span: Vector2 = sample.right * (float(edge.width) * 0.5 + 0.5)
					_batch_line("charcoal", CHARCOAL, sample.pos - span, sample.pos + span, 6.25, 0.06, 0.06)
					for lamp in range(-2, 3):
						var point_on_wire: Vector2 = sample.pos + sample.right * float(lamp) * 1.4
						var height := 5.7 + float(lamp * lamp) * 0.10
						_batch_box("lantern_glow", Color("ffcf6e"), Vector3(point_on_wire.x, height, point_on_wire.y), Vector3(0.36, 0.46, 0.36), true)
			index += 1
			distance += 17.5


func _build_viaduct() -> void:
	var vz := Layout.VIADUCT_Z
	var vy := Layout.VIADUCT_Y
	var rail_y := Layout.TRACK_Y
	var length := Layout.VIADUCT_EAST - Layout.VIADUCT_WEST
	var midpoint := (Layout.VIADUCT_WEST + Layout.VIADUCT_EAST) * 0.5
	var viaduct := Node3D.new()
	viaduct.name = "MetroViaduct"
	_root.add_child(viaduct)
	_solid_box(viaduct, "Deck", Vector3(midpoint, vy, vz), Vector3(length, 1.35, 8.6), "viaduct_deck", Color("9a9c99"))
	for x in range(int(Layout.VIADUCT_WEST) + 1, int(Layout.VIADUCT_EAST), 2):
		_batch_box("viaduct_sleeper", CHARCOAL, Vector3(x, rail_y - 0.14, vz), Vector3(0.26, 0.09, 2.28))
	for side: float in [-1.0, 1.0]:
		_batch_box("steel", STEEL, Vector3(midpoint, vy + 1.05, vz + side * 4.1), Vector3(length, 0.85, 0.32))
		_batch_box("viaduct_rail", Color("a3adae"), Vector3(midpoint, rail_y - 0.065, vz + side * 0.7175), Vector3(length, 0.13, 0.11))
	for station: Array in Layout.RAIL_STATIONS:
		_build_rail_platform(viaduct, station[0], station[1], station[2])
	var piers := Node3D.new()
	piers.name = "MetroViaductPiers"
	_root.add_child(piers)
	var piers_body := _compound_body(piers, "ViaductPiersBody")
	for point in Layout.viaduct_piers():
		var side := signf(point.y - vz)
		_solid_part(piers_body, Vector3(point.x, vy * 0.5, point.y), Vector3(2.8, vy, 2.8), "viaduct_deck", Color("9a9c99"))
		_batch_box("viaduct_deck", Color("9a9c99"), Vector3(point.x, vy - 1.0, vz + side * 8.0), Vector3(3.0, 1.3, 15.5))

	var terminal := Node3D.new()
	terminal.name = "CentralTerminal"
	_root.add_child(terminal)
	_pedestrian_entrance(terminal)
	_solid_box(terminal, "TerminalConcourse", Vector3(0.0, 5.0, -390.0), Vector3(54.0, 10.0, 22.0), "terminal_white", Color("dbd9cb"))
	_batch_box("terminal_glass", GLASS, Vector3(0.0, 4.4, -378.85), Vector3(45.0, 6.0, 0.15))
	_batch_box("teal_roof", TEAL, Vector3(0.0, 10.5, -390.0), Vector3(59.0, 0.6, 25.0))
	_batch_box("terminal_white", Color("dbd9cb"), Vector3(0.0, rail_y + 0.72, -371.0), Vector3(6.6, 0.52, 24.0))
	for side: float in [-1.0, 1.0]:
		_batch_box("terminal_glass", GLASS, Vector3(side * 3.22, rail_y + 1.5, -371.0), Vector3(0.16, 1.45, 24.0))
	var entry := Layout.RAIL_ENTRY
	var bay := entry.get_center()
	_batch_box("metro_entry_pavement", CHARCOAL, Vector3(bay.x, 0.097, bay.y), Vector3(entry.size.x, 0.014, entry.size.y))
	for side: float in [-1.0, 1.0]:
		_batch_box("metro_entry_gold", GOLD, Vector3(bay.x + side * (entry.size.x * 0.5 - 0.1), 0.113, bay.y), Vector3(0.18, 0.015, entry.size.y))
		_batch_box("metro_entry_gold", GOLD, Vector3(bay.x, 0.113, bay.y + side * (entry.size.y * 0.5 - 0.1)), Vector3(entry.size.x, 0.015, 0.18))
	location_sign(terminal, "TerminalName", "CENTRAL TERMINAL", Vector3(0.0, 8.4, -378.6), 0.035)
	_batch_box("terminal_driver_entry", TEAL, Vector3(0.0, 4.75, -378.5), Vector3(18.0, 2.15, 0.32))
	location_sign(terminal, "MetroDriverEntry", "METRO DRIVER ENTRY", Vector3(0.0, 4.75, -378.31), 0.021)


func _build_rail_platform(parent: Node3D, id: String, label: String, x: float) -> void:
	var station := Node3D.new()
	station.name = id.to_pascal_case() + "Platforms"
	parent.add_child(station)
	var floor_y := Layout.TRACK_Y + Layout.PLATFORM_HEIGHT
	var vz := Layout.VIADUCT_Z
	var length := Layout.PLATFORM_LENGTH
	var width := Layout.PLATFORM_WIDTH
	var edge := Layout.PLATFORM_EDGE
	for side: float in [-1.0, 1.0]:
		var platform_z := vz + side * (edge + width * 0.5)
		var outbound := x + Layout.TRAIN_STOP_OFFSET + 6.0
		var inbound := x + Layout.TRAIN_STOP_OFFSET - 42.5
		_solid_box(station, "PlatformNorth" if side < 0.0 else "PlatformSouth", Vector3(x, floor_y - 0.31, platform_z), Vector3(length, 0.62, width), "terminal_platform", CREAM)
		_batch_box("platform_safety_edge", GOLD, Vector3(x, floor_y + 0.012, vz + side * (edge + 0.2)), Vector3(length, 0.025, 0.36))
		for mark: float in [inbound, outbound]:
			_batch_box("platform_stop_line", TEAL, Vector3(mark, floor_y + 0.018, platform_z), Vector3(0.26, 0.03, width - 0.85))
		var outer_z := vz + side * (edge + width - 0.22)
		_batch_box("rail_platform_wall", STEEL, Vector3(x, floor_y + 0.53, outer_z), Vector3(length, 1.06, 0.15))
		_batch_box("teal_roof", TEAL, Vector3(x, floor_y + 3.95, platform_z + side * 0.32), Vector3(64.0, 0.4, width - 0.25))
		for offset: float in [-30.0, -15.0, 15.0, 30.0]:
			_batch_box("steel", STEEL, Vector3(x + offset, floor_y + 1.85, outer_z), Vector3(0.34, 3.7, 0.34))
		_batch_box("rail_platform_sign", INK, Vector3(x, floor_y + 2.75, outer_z), Vector3(17.0, 1.32, 0.18))
		for face: float in [-1.0, 1.0]:
			var sign := location_sign(station, "StationName", label.to_upper(), Vector3(x, floor_y + 2.75, outer_z + face * 0.11), 0.015)
			if face < 0.0:
				sign.rotation.y = PI


func location_sign(parent: Node3D, sign_name: String, caption: String, at: Vector3, pixel_size: float, range_end := 180.0) -> Label3D:
	var sign := Label3D.new()
	sign.name = sign_name
	sign.text = caption
	sign.font = AppLocale.title_font()
	sign.font_size = 68
	sign.pixel_size = pixel_size
	sign.position = at
	sign.modulate = GOLD
	sign.outline_size = 0
	sign.visibility_range_end = range_end
	sign.visibility_range_end_margin = 15.0
	parent.add_child(sign, true)
	_localized_signs[sign] = caption
	return sign


func _build_perimeter_barriers() -> void:
	var barriers := Node3D.new()
	barriers.name = "CityPerimeterBarriers"
	_root.add_child(barriers)
	var limit := Layout.BARRIER_LIMIT
	var south_end := limit
	var east_end := limit
	var coast := Roads.coastline()
	for i in range(coast.size() - 1):
		var south: Variant = Geometry2D.segment_intersects_segment(coast[i], coast[i + 1], Vector2(-limit, limit), Vector2(limit, limit))
		if south != null:
			south_end = south.x
		var east: Variant = Geometry2D.segment_intersects_segment(coast[i], coast[i + 1], Vector2(limit, -limit), Vector2(limit, limit))
		if east != null:
			east_end = east.y
	_add_road_barrier(barriers, Vector3(0.0, 0.65, -limit), Vector3(limit * 2.0, 1.3, 1.2))
	_add_road_barrier(barriers, Vector3(-limit, 0.65, 0.0), Vector3(1.2, 1.3, limit * 2.0))
	_add_road_barrier(barriers, Vector3((south_end + 5.0 - limit) * 0.5, 0.65, limit), Vector3(south_end + 5.0 + limit, 1.3, 1.2))
	_add_road_barrier(barriers, Vector3(limit, 0.65, (east_end + 5.0 - limit) * 0.5), Vector3(1.2, 1.3, east_end + 5.0 + limit))


func _add_road_barrier(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	_batch_box("curb", CURB_STONE, pos, size)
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
	xform = _building_frame * xform
	var cast_shadow := not (key.ends_with("_paint") or key == "curb" or emissive or key == "plaza_tile" or key == "park_grass")
	var batch_key := "emissive" if emissive else ("opaque" if cast_shadow else "paint")
	var center := _drawing_building.position if _drawing_building != null else xform.origin
	var cell := Vector2i(floori(center.x / SCENERY_CELL_SIZE), floori(center.z / SCENERY_CELL_SIZE))
	if not _color_batches.has(cell):
		_color_batches[cell] = {}
	var batches: Dictionary = _color_batches[cell]
	if not batches.has(batch_key):
		batches[batch_key] = {
			"v": PackedVector3Array(),
			"n": PackedVector3Array(),
			"idx": PackedInt32Array(),
			"colors": PackedColorArray(),
			"emissive": emissive,
			"cast_shadow": cast_shadow,
		}
	var b: Dictionary = batches[batch_key]
	var verts: PackedVector3Array = b.v
	var norms: PackedVector3Array = b.n
	var indices: PackedInt32Array = b.idx
	var colors: PackedColorArray = b.colors
	var offset := verts.size()
	var first_index := indices.size()
	var sv: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var si: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var n_basis := xform.basis.inverse().transposed()
	for i in range(sv.size()):
		verts.append(xform * sv[i])
		norms.append((n_basis * sn[i]).normalized())
		colors.append(color)
	for idx in si:
		indices.append(offset + idx)
	b.v = verts
	b.n = norms
	b.idx = indices
	b.colors = colors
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
	var emissive_mat := StandardMaterial3D.new()
	emissive_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emissive_mat.vertex_color_use_as_albedo = true
	emissive_mat.vertex_color_is_srgb = true
	var lit_mat := _mat("batch_opaque", Color.WHITE, 0.84)
	lit_mat.vertex_color_use_as_albedo = true
	lit_mat.vertex_color_is_srgb = true
	for cell in _color_batches:
		var batches := _color_batches[cell]
		for key: String in batches:
			var b: Dictionary = batches[key]
			var mat := emissive_mat if b.emissive else lit_mat
			var inst := _commit_batch(static_root, "Batch_%s_%d_%d" % [key, cell.x, cell.y], b, mat, b.cast_shadow)
			if inst != null and (key == "paint" or key == "emissive"):
				var radius := inst.mesh.get_aabb().size.length() * 0.5
				inst.visibility_range_end = (340.0 if key == "paint" else 420.0) + radius
				inst.visibility_range_end_margin = 20.0
	_color_batches.clear()


func _commit_batch(parent: Node3D, node_name: String, batch: Dictionary, material: Material, cast_shadow: bool) -> MeshInstance3D:
	if (batch.v as PackedVector3Array).is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = batch.v
	arrays[Mesh.ARRAY_NORMAL] = batch.n
	if batch.has("colors") and not batch.colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = batch.colors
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
	return inst
