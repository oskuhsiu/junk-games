extends Node3D

const Actors = preload("res://scripts/metro_city_actors.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Scenery = preload("res://scripts/metro_city_scenery.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const SAIL_COLORS := [Color("ef6044"), Color("13b9b6"), Color("ffba32")]
const LANTERN_COLORS := [Color("ff4b36"), Color("ffad28"), Color("ed4672")]


class StreetEvent extends Node3D:
	var radius: float
	var duration: float
	var elapsed := 0.0

	func _init(title: String, center: Vector2, radius_m: float, seconds: float) -> void:
		name = title
		position = Vector3(center.x, 0, center.y)
		radius = radius_m
		duration = seconds
		hide()

	func reset() -> void:
		elapsed = 0.0
		hide()

	func advance(player_pos: Vector3, delta: float) -> bool:
		var distance := player_pos.distance_to(position)
		if distance > radius + 20.0:
			reset()
		elif elapsed > 0.0 or distance <= radius:
			elapsed = minf(duration, elapsed + delta)
			visible = elapsed > 0.0 and elapsed < duration
		return visible


var _regatta := StreetEvent.new("HarborRegatta", Roads.NODE_POSITIONS.harbor_pier, 90.0, 24.0)
var _festival := StreetEvent.new("LanternFestival", Roads.CIVIC_CENTER, 82.0, 22.0)
var _boats: Array[Node3D] = []
var _dancers: Array[Dictionary] = []
var _lanterns: Array[Node3D] = []


func _init(actors: Actors) -> void:
	name = "MetroCityEvents"
	add_child(_regatta)
	_regatta.rotation.y = Roads.COAST_TANGENTS[2].angle_to(Vector2.DOWN)
	for color: Color in SAIL_COLORS:
		_build_boat(color)
	add_child(_festival)
	_build_festival(actors)


func reset() -> void:
	_regatta.reset()
	_festival.reset()


func advance(player_pos: Vector3, delta: float) -> void:
	if _regatta.advance(player_pos, delta):
		_sail(_regatta.elapsed)
	if _festival.advance(player_pos, delta):
		_release_lanterns(_festival.elapsed)


func delivery_event(district: String) -> StringName:
	if district == "Civic Circle" and _festival.elapsed < _festival.duration:
		return &"lantern_festival"
	if district == "Harborfront" and _regatta.elapsed < _regatta.duration:
		return &"harbor_soup"
	return &""


static var _event_mat: StandardMaterial3D


static func _vertex_color_mat() -> StandardMaterial3D:
	if _event_mat == null:
		_event_mat = StandardMaterial3D.new()
		_event_mat.vertex_color_use_as_albedo = true
		_event_mat.vertex_color_is_srgb = true
		_event_mat.roughness = 0.72
	return _event_mat


static func _append_colored(st: SurfaceTool, mesh: Mesh, xform: Transform3D, color: Color) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var sv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var si: Variant = arrays[Mesh.ARRAY_INDEX]
	var n_basis := xform.basis.inverse().transposed()
	st.set_color(color)
	if si != null and not (si as PackedInt32Array).is_empty():
		for index: int in si:
			st.set_normal((n_basis * sn[index]).normalized())
			st.add_vertex(xform * sv[index])
	else:
		for i in sv.size():
			st.set_normal((n_basis * sn[i]).normalized())
			st.add_vertex(xform * sv[i])


static func _commit_prop(parent: Node3D, node_name: String, st: SurfaceTool) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = st.commit()
	inst.material_override = _vertex_color_mat()
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


static func equip_vendor(customer: Node3D) -> void:
	var vendor := Node3D.new()
	vendor.name = "RegattaVendor"
	customer.add_child(vendor)
	var box := BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_colored(st, cyl, Transform3D(Basis.from_scale(Vector3(0.215, 0.125, 0.215)), Vector3.UP * 1.59), Scenery.CREAM)
	_append_colored(st, cyl, Transform3D(Basis.from_scale(Vector3(0.22, 0.06, 0.22)), Vector3.UP * 1.54), SAIL_COLORS[1])
	_append_colored(st, box, Transform3D(Basis.from_scale(Vector3(0.32, 0.035, 0.2)), Vector3(0, 1.515, 0.18)), Scenery.INK)
	_append_colored(st, box, Transform3D(Basis.from_scale(Vector3(0.38, 0.61, 0.032)), Vector3(0, 0.78, 0.14)), Scenery.CREAM)
	_append_colored(st, box, Transform3D(Basis.from_scale(Vector3(0.28, 0.155, 0.025)), Vector3(0, 0.69, 0.16)), SAIL_COLORS[1])
	_append_colored(st, box, Transform3D(Basis.from_scale(Vector3(0.29, 0.044, 0.03)), Vector3(0, 0.77, 0.16)), SAIL_COLORS[0])
	_commit_prop(vendor, "VendorMesh", st)


static func equip_soup(meal: Node3D) -> Node3D:
	var bowl := Node3D.new()
	bowl.name = "SoupBowl"
	bowl.position = Vector3(0, -0.108, 0.12)
	meal.add_child(bowl)
	var box := BoxMesh.new()
	var ceramic := CylinderMesh.new()
	ceramic.top_radius = 0.104
	ceramic.bottom_radius = 0.055
	ceramic.height = 0.108
	ceramic.radial_segments = 12
	ceramic.rings = 0
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_colored(st, ceramic, Transform3D.IDENTITY, Scenery.CREAM)
	_append_colored(st, cyl, Transform3D(Basis.from_scale(Vector3(0.109, 0.017, 0.109)), Vector3.UP * 0.05), SAIL_COLORS[1])
	_append_colored(st, cyl, Transform3D(Basis.from_scale(Vector3(0.095, 0.006, 0.095)), Vector3.UP * 0.059), Color("fa8623"))
	for garnish: Vector3 in [Vector3(-0.042, 0.063, 0.016), Vector3(0.024, 0.063, 0.04)]:
		_append_colored(st, box, Transform3D(Basis(Vector3.UP, 0.55) * Basis.from_scale(Vector3(0.043, 0.009, 0.023)), garnish), Color("488439"))
	_commit_prop(bowl, "BowlMesh", st)
	var stain := Node3D.new()
	stain.name = "SoupStain"
	stain.hide()
	meal.add_child(stain)
	var broth := Color("b53d0c")
	var stain_st := SurfaceTool.new()
	stain_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_append_colored(stain_st, box, Transform3D(Basis.from_scale(Vector3(0.19, 0.045, 0.013)), Vector3(-0.027, -0.104, side * 0.084)), broth)
		for drip: Vector2 in [Vector2(-0.085, 0.143), Vector2(-0.032, 0.075), Vector2(0.042, 0.109)]:
			_append_colored(stain_st, box, Transform3D(Basis.from_scale(Vector3(0.032, drip.y, 0.019)), Vector3(drip.x, -0.115 - drip.y * 0.5, side * 0.084)), broth)
	_commit_prop(stain, "StainMesh", stain_st)
	return stain


static func equip_lantern(customer: Node3D) -> void:
	var arm := customer.get_node("RightArm") as Node3D
	arm.rotation.z = 2.45
	var grip := arm.transform * (Vector3.DOWN * 0.46)
	Parts.block(customer, grip, Vector3(0.135, 0.14, 0.14), Color("ba8166"))
	Parts.cylinder(customer, grip + Vector3.UP * 0.08, 0.029, 0.39, Scenery.INK, 8)
	var lantern := _lantern(customer, "CustomerLantern", Color("f11971"), Color("fffaf4"))
	lantern.position = grip + Vector3.UP * 0.54
	lantern.scale = Vector3.ONE * 0.35
	Parts.cylinder(lantern, Vector3.ZERO, 0.793, 0.17, Color("fffaf4"), 8)


static func _lantern(parent: Node3D, title: String, color: Color, trim: Color) -> Node3D:
	var lantern := Node3D.new()
	lantern.name = title
	parent.add_child(lantern)
	var paper := Parts.cylinder(lantern, Vector3.ZERO, 0.78, 1.6, color, 8)
	var glow := paper.material_override as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = 0.6
	for y: float in [-0.76, 0.76]:
		Parts.cylinder(lantern, Vector3.UP * y, 0.81, 0.11, trim, 8)
	return lantern


func _build_boat(color: Color) -> void:
	var boat := Node3D.new()
	boat.name = "Sailboat%d" % (_boats.size() + 1)
	_regatta.add_child(boat)
	_boats.append(boat)
	for side: float in [-1.0, 1.0]:
		var wake := Parts.block(boat, Vector3(side * 3.4, 0.08, 7.4), Vector3(0.6, 0.06, 16), Color("c6f6ee"))
		wake.rotation.y = side * 0.32
	var hull := CylinderMesh.new()
	hull.bottom_radius = 0.54
	hull.top_radius = 1.0
	hull.height = 2.1
	hull.radial_segments = 12
	hull.rings = 0
	var yacht := Parts.part(boat, Vector3.UP * 0.45, hull, Parts.material(color))
	yacht.scale = Vector3(2.7, 1, 7.8)
	Parts.cylinder(boat, Vector3.UP * 1.52, 1.0, 0.22, Scenery.CREAM, 12).scale = Vector3(2.8, 1, 7.9)
	Parts.block(boat, Vector3(0, 2.0, 2.4), Vector3(3.15, 1.0, 4.4), Scenery.CREAM)
	Parts.block(boat, Vector3(0, 2.13, 2.4), Vector3(3.2, 0.44, 4.45), Scenery.GLASS)
	Parts.cylinder(boat, Vector3(0, 9.6, -1), 0.12, 16.0, Scenery.CREAM, 8)
	var silk := Parts.material(color)
	var stripe := Parts.material(Scenery.CREAM)
	for fabric: StandardMaterial3D in [silk, stripe]:
		fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var tack := Vector3(0, 3.1, -1.0 + side * 0.28)
		var clew := tack + Vector3(-1.3, 0, 7.5) if side > 0 else tack + Vector3(-0.8, 0, -5.6)
		var head := tack + Vector3.UP * (13.2 if side > 0 else 10.7)
		for band in 4:
			var a := band * 0.24
			var b := a + 0.24
			var white := band == 1 if side > 0 else band != 2
			Parts.panel(boat, tack.lerp(head, a), clew.lerp(head, a), clew.lerp(head, b),
				tack.lerp(head, b), Vector3.LEFT, stripe if white else silk)
	Parts.block(boat, Vector3(0, 17.0, 0.42), Vector3(0.08, 1.1, 2.8), color)


func _sail(time: float) -> void:
	for i in _boats.size():
		var boat := _boats[i]
		var swell := sin(time * 1.7 + i * 2.1)
		boat.position = Vector3(86.0 + 11.0 * i + 1.5 * swell, 0, 75 + i * 29 - time * 13.0)
		boat.rotation.z = 0.01 * swell


func _build_festival(actors: Actors) -> void:
	var trousers := Parts.material(Scenery.INK)
	var hair := Parts.material(Scenery.CHARCOAL)
	for i in 12:
		var color: Color = LANTERN_COLORS[i % LANTERN_COLORS.size()]
		var skin := Parts.material(Actors.SKIN_COLORS[i % Actors.SKIN_COLORS.size()])
		var dancer := actors.make_pedestrian_figure(_festival, "Dancer%d" % i, trousers, Parts.material(color), skin, hair)
		_dancers.append(dancer)
		var lantern := _lantern(_festival, "SkyLantern%d" % i, color, Color("ffe295"))
		_lanterns.append(lantern)
		Parts.cylinder(lantern, Vector3.DOWN * 0.93, 0.36, 0.22, Color("ffd359"), 8)


func _release_lanterns(time: float) -> void:
	for i in _dancers.size():
		var dancer := _dancers[i]
		var angle := TAU * i / _dancers.size() + time * 0.085
		var step := sin(7.0 * time + i)
		dancer.node.position = Vector3(cos(angle) * 28.5, 0.13 + absf(step) * 0.08, sin(angle) * 28.5)
		dancer.node.rotation.y = PI - angle
		dancer.left_leg.rotation.x = step * 0.55
		dancer.right_leg.rotation.x = -step * 0.55
		var flight := maxf(0.0, time - 1.5 - i % 4 * 1.6)
		dancer.right_arm.rotation.z = 2.64 + 0.39 * sin(4.0 * flight)
		dancer.left_arm.rotation.z = -dancer.right_arm.rotation.z
		var lantern := _lanterns[i]
		var launch := angle - flight * 0.085
		var wind := sin(flight * 0.8 + i) * minf(2.0, flight)
		lantern.position = Vector3(cos(launch) * 28.5 + wind, 2.65 + flight * 2.4, sin(launch) * 28.5 - flight * 0.6)
		lantern.rotation.z = step * 0.06
		lantern.scale = Vector3.ONE * maxf(0.01, 1.0 - smoothstep(10.0, 15.0, flight))
