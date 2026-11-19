extends "res://scripts/port_alder_scenery.gd"

const RUST := Color("a24f35")
const STEEL := Color("404952")
const SIGNAL_YELLOW := Color("e8ae50")
const TIMBER := Color("745544")

func build_destination(track: Node3D) -> void:
	_track = track
	_rng.seed = 1913 if track.pine else 1862
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.94
	if track.pine:
		_ranger_lodge(Vector2(-74, 130))
		_fire_lookout(Vector2(207, -121))
		_route_board(Vector2(-87, 93), "SUMMIT  /  MEADOW", Color("386255"))
	else:
		_scale_house(Vector2(-226, 110))
		_headframe(Vector2(-188, -52))
		_ore_bins(Vector2(137, -51))
		_route_board(Vector2(-240, 46), "RIM  /  PIT FLOOR", RUST)
	_add_cell_meshes(track, material)
	_plant_country(material)


func _country_building(label: String, kind: String, point: Vector2, size: Vector3, paint: Color) -> StaticBody3D:
	_pose = Transform3D(Basis.IDENTITY, Vector3(point.x, _track.ground_height(point), point.y))
	return _building(label, kind, size, paint)


func _ranger_lodge(point: Vector2) -> void:
	var size := Vector3(12, 4.6, 9)
	var body := _country_building("RangerLodge", "lodge", point, size, TIMBER)
	_box_collision(body, size + Vector3.UP, Vector3.UP * (size.y - 1.0) * 0.5)
	_section(0, TIMBER, Vector3.UP * 1.85, Vector3(12, 5.5, 9))
	for layer in range(6):
		_section(0, Color("9b7857"), Vector3(0, 0.42 + layer * 0.74, 0), Vector3(12.12, 0.10, 9.12))
	_gable(size, TIMBER, 3.1)
	for x: float in [-3.9, 3.9]:
		_window(Vector3(x, 2.8, 4.53), Vector2(2.15, 1.55), true)
	_section(0, Color("36524d"), Vector3(0, 1.52, 4.56), Vector3(1.8, 3.04, 0.14))
	_section(0, Color("7f8277"), Vector3(-3.6, 5.7, -1.8), Vector3(1.0, 4.4, 1.1))
	_sign("PINE PASS", Vector3(0, 5.15, 4.57), 4.9, 0.95, Color("355b50"))


func _fire_lookout(point: Vector2) -> void:
	var body := _country_building("SummitLookout", "lookout", point, Vector3(7.4, 18.5, 7.4), TIMBER)
	for x: float in [-2.8, 2.8]:
		for z: float in [-2.8, 2.8]:
			var foot := Vector3(x, -2, z)
			var head := Vector3(x * 0.78, 14, z * 0.78)
			_strut(TIMBER, foot, head, 0.56)
			_box_collision(body, Vector3(0.56, foot.distance_to(head), 0.56), (foot + head) * 0.5, Basis(Quaternion(Vector3.UP, (head - foot).normalized())))
			_strut(TIMBER, Vector3(x, 1.0, z), Vector3(-x * 0.86, 8.0, z * 0.86), 0.22)
			_strut(TIMBER, Vector3(x * 0.86, 8, z * 0.86), Vector3(x * 0.78, 13.7, -z * 0.78), 0.22)
	_section(0, TIMBER, Vector3(0, 14, 0), Vector3(7.4, 0.7, 7.4))
	_section(0, Color("c48e57"), Vector3(0, 15.4, 0), Vector3(5.5, 2.3, 5.5))
	_section(0, WINDOW, Vector3(0, 16.9, 0), Vector3(5.5, 1.3, 5.5))
	for x: float in [-2.76, 0, 2.76]:
		for z: float in [-2.76, 2.76]:
			_section(0, CHALK, Vector3(x, 16.9, z), Vector3(0.15, 1.4, 0.15))
	_section(4, Color("984e3d"), Vector3(0, 18.5, 0), Vector3(9.0, 2.25, 9.0), Basis(Vector3.UP, PI / 8))
	_box_collision(body, Vector3(5.5, 4.0, 5.5), Vector3(0, 16, 0))


func _scale_house(point: Vector2) -> void:
	var body := _country_building("QuarryScaleHouse", "scale_house", point, Vector3(12, 5.2, 9), Color("cda279"))
	_box_collision(body, Vector3(12, 6.2, 9), Vector3(0, 2.1, 0))
	_section(0, Color("cda279"), Vector3(0, 2.1, 0), Vector3(12, 6.2, 9))
	_section(0, STEEL, Vector3(0, 5.29, 0), Vector3(12.8, 0.42, 9.8))
	for side: float in [-1, 1]:
		_section(0, WINDOW, Vector3(side * 6.03, 2.75, 0), Vector3(0.09, 1.6, 7.2))
		for z: float in [-2.8, 0, 2.8]:
			_section(0, CHALK, Vector3(side * 6.10, 2.75, z), Vector3(0.11, 1.65, 0.13))
	_sign("COPPER BASIN", Vector3(0, 4.05, 4.61), 9.5, 1.65, RUST)
	_section(0, STEEL, Vector3(-2.1, 1.48, 4.58), Vector3(1.55, 2.96, 0.12))
	_window(Vector3(2.1, 2.0, 4.55), Vector2(3.7, 1.4))


func _headframe(point: Vector2) -> void:
	var body := _country_building("CopperHeadframe", "headframe", point, Vector3(10, 30, 11), RUST)
	for x: float in [-4.4, 4.4]:
		for z: float in [-5.2, 5.2]:
			var foot := Vector3(x, -2.0, z)
			var head := Vector3(x * 0.56, 28.0, 2.0 + z * 0.19)
			_strut(RUST, foot, head, 0.86)
			_box_collision(body, Vector3(0.86, foot.distance_to(head), 0.86), (foot + head) * 0.5, Basis(Quaternion(Vector3.UP, (head - foot).normalized())))
			_strut(STEEL, Vector3(x, 2.0, z), Vector3(-x * 0.82, 12, z * 0.58 + 0.8), 0.34)
			_strut(RUST, Vector3(x * 0.82, 12, z * 0.58 + 0.8), Vector3(x * 0.63, 24, -z * 0.27 + 1.8), 0.35)
	_section(0, SIGNAL_YELLOW, Vector3(0, 26, 1.5), Vector3(9.1, 1.0, 7.0))
	_section(0, STEEL, Vector3(0, 28, 1.5), Vector3(5.6, 2.6, 4.3))
	for x: float in [-2.7, 2.7]:
		_section(1, RUST, Vector3(x, 30.0, 1.5), Vector3(5.9, 0.57, 5.9), Basis(Vector3.BACK, PI / 2))
		_section(1, SIGNAL_YELLOW, Vector3(x * 1.1, 30.0, 1.5), Vector3(1.65, 0.61, 1.65), Basis(Vector3.BACK, PI / 2))
	var low := Vector3(0, 3.0, 47.0)
	var high := Vector3(0, 20.2, 2.0)
	var angle := Basis(Quaternion(Vector3.UP, (high - low).normalized()))
	_section(0, STEEL, (low + high) * 0.5, Vector3(3.4, low.distance_to(high), 1.3), angle)
	_box_collision(body, Vector3(3.4, low.distance_to(high), 1.3), (low + high) * 0.5, angle)
	for i in range(1, 5):
		var deck := low.lerp(high, i / 5.0)
		for side: float in [-1, 1]:
			var foot := Vector3(side * 2.15, -3.0, deck.z)
			_strut(SIGNAL_YELLOW, foot, deck + Vector3.RIGHT * side * 1.45, 0.43)
		_strut(RUST, deck + Vector3(-1.7, 1.1, 0), deck + Vector3(1.7, 1.1, 0), 0.25)


func _ore_bins(point: Vector2) -> void:
	var body := _country_building("OreHoppers", "ore_hoppers", point, Vector3(21.7, 14, 7.1), RUST)
	for x: float in [-7.3, 0, 7.3]:
		for dx: float in [-2.45, 2.45]:
			for z: float in [-2.45, 2.45]:
				var leg := Vector3(x + dx, 3.3, z)
				_section(0, STEEL, leg, Vector3(0.55, 10, 0.55))
				_box_collision(body, Vector3(0.55, 10, 0.55), leg)
		_section(2, RUST, Vector3(x, 8.7, 0), Vector3(7.1, 5.8, 7.1), Basis(Vector3.RIGHT, PI))
		_section(1, RUST, Vector3(x, 12.2, 0), Vector3(7.1, 3.0, 7.1))
		_section(1, SIGNAL_YELLOW, Vector3(x, 13.8, 0), Vector3(7.35, 0.35, 7.35))
		_cylinder_collision(body, 6.1, 7.1, Vector3(x, 10.0, 0))


func _route_board(point: Vector2, caption: String, paint_color: Color) -> void:
	_drawing_building = null
	_pose = Transform3D(Basis.IDENTITY, Vector3(point.x, _track.ground_height(point), point.y))
	var body := StaticBody3D.new()
	body.name = "RouteMarker"
	body.transform = _pose
	_track.add_child(body)
	for x: float in [-2.4, 2.4]:
		_section(0, TIMBER, Vector3(x, 1.7, 0), Vector3(0.21, 4.6, 0.21))
		_box_collision(body, Vector3(0.21, 4.6, 0.21), Vector3(x, 1.7, 0))
	_sign(caption, Vector3(0, 3.18, 0.15), 6.3, 1.35, paint_color)
	_box_collision(body, Vector3(6.3, 1.35, 0.12), Vector3(0, 3.18, 0.15))


func _plant_country(material: StandardMaterial3D) -> void:
	const TreeBody = preload("res://scripts/fellable_tree.gd")
	var stand := TreeBody.Stand.new(_track, 128.0)
	var pine: bool = _track.pine
	var flora := SurfaceTool.new()
	flora.begin(Mesh.PRIMITIVE_TRIANGLES)
	flora.set_material(material)
	var stem := CylinderMesh.new()
	stem.radial_segments = 7
	stem.rings = 0
	stem.bottom_radius = 0.5
	stem.top_radius = 0.38
	stem.height = 1
	if pine:
		_track._prop_geometry(flora, stem, Transform3D(Basis.from_scale(Vector3(0.075, 0.70, 0.075)), Vector3.UP * 0.33), TIMBER)
		var needles := CylinderMesh.new()
		needles.radial_segments = 7
		needles.rings = 0
		needles.top_radius = 0.0
		needles.bottom_radius = 0.5
		needles.height = 1
		for tier in range(3):
			var span := 0.42 - 0.078 * tier
			var shape := Basis(Vector3.UP, tier * 0.63).scaled_local(Vector3(span, 0.42, span))
			var tint: Color = [Color("264b43"), Color("37634f"), Color("497858")][tier]
			_track._prop_geometry(flora, needles, Transform3D(shape, Vector3.UP * (0.41 + tier * 0.19)), tint)
	else:
		var skin := Color("557955")
		_track._prop_geometry(flora, stem, Transform3D(Basis.from_scale(Vector3(0.16, 1.0, 0.16)), Vector3.UP * 0.5), skin)
		for side: float in [-1, 1]:
			var rise := 0.40 if side > 0 else 0.61
			_track._prop_geometry(flora, stem, Transform3D(Basis(Vector3.BACK, -side * 0.99).scaled_local(Vector3(0.11, 0.28, 0.11)), Vector3(side * 0.105, rise, 0)), skin)
			_track._prop_geometry(flora, stem, Transform3D(Basis.from_scale(Vector3(0.11, 0.31, 0.11)), Vector3(side * 0.214, rise + 0.198, 0)), Color("678764"))
	flora.index()
	var art := flora.commit()
	for i in range(1150 if pine else 405):
		var point := Vector2(_rng.randf_range(-405, 405), _rng.randf_range(-405, 405))
		var clear: float = _track.shoulder_distance(point)
		if clear < 13.0 or (point.distance_to(Vector2(-104, 189) if pine else Vector2(-256, 170)) < 88.0):
			continue
		var h: float = _track.ground_height(point)
		if pine:
			var grove := sin(point.x / 39.0) + 0.73 * cos(point.y / 48.0) + 0.55 * sin((point.x + point.y) / 24.0)
			if h > 79 or grove < -0.84 or point.distance_to(Vector2(15, 16)) < 85.0 or point.distance_to(Vector2(207, -121)) < 19:
				continue
		elif point.distance_to(Vector2(-188, -29)) < 39 or point.distance_to(Vector2(137, -51)) < 23 or point.length() < 106:
			continue
		var size := _rng.randf_range(8.0, 15.0) if pine else _rng.randf_range(2.3, 4.7)
		var pose := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3.ONE * size), Vector3(point.x, h, point.y))
		var tree := TreeBody.new()
		tree.name = ("Spruce" if pine else "Saguaro") + str(i)
		var threshold := 32000.0 + (size - 8.0) * 3800.0 if pine else 5200.0 + (size - 2.3) * 2100.0
		tree.plant(_track, &"spruce" if pine else &"saguaro", pose.origin, size * (0.068 if pine else 0.145), size * (0.68 if pine else 1.0), threshold)
		stand.add_art(tree, art, Transform3D(pose.basis, Vector3.ZERO))
	stand.finish()
