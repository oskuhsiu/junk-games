extends "res://scripts/port_alder.gd"

signal relic_collected(count: int, total: int, relic_name: String)
signal zone_entered(zone_name: String, visited_count: int, total_zones: int)

const Props = preload("res://scripts/sunlit_room_props.gd")
const FloorShader = preload("res://scripts/sunlit_floor.gdshader")

const SPAWN := Vector3(8.0, 0.76, 68.0)
const AIRFIELD_SPAWN := Vector3(8.0, 0.76, 86.0)
const BOUNDS := Rect2(-Props.HALF_X, -Props.HALF_Z, Props.HALF_X * 2.0, Props.HALF_Z * 2.0)
const TOTAL_ZONES := 5
const RELIC_RADIUS := 4.8
const LOOKOUT_RADIUS := 12.5
const DUST_COUNT := 140

const RELIC_SPECS := [
	{"name": "Corner Button", "pos": Vector3(-66.0, 1.4, 24.0)},
	{"name": "Lucky Bookmark", "pos": Vector3(-102.0, 1.4, -26.0)},
	{"name": "Paperclip Badge", "pos": Vector3(94.0, 1.4, 26.0)},
	{"name": "Paper Crystal", "pos": Vector3(12.0, 5.9, -40.0)},
	{"name": "Windowsill Dew", "pos": Vector3(-52.0, Props.SILL_Y + 1.3, -92.0)},
	{"name": "Sunlit Lamp Box", "pos": Vector3(74.0, 5.9, -38.0)},
	{"name": "Maple Block Key", "pos": Vector3(-6.0, 1.4, 4.0)},
	{"name": "Prism Pencil", "pos": Vector3(46.0, 1.4, 34.0)},
	{"name": "Atlas Compass", "pos": Vector3(-42.0, 8.9, -34.0)},
	{"name": "Golden Spool", "pos": Vector3(-92.0, 1.4, 34.0)},
]

const FLOOR_AVENUE := [
	Vector2(8.0, 74.0), Vector2(8.0, 40.0), Vector2(-66.0, 40.0),
	Vector2(-66.0, -34.0), Vector2(-94.0, -56.0), Vector2(-94.0, -74.0),
	Vector2(48.0, -74.0), Vector2(96.0, -68.0), Vector2(96.0, 46.0),
	Vector2(56.0, 62.0), Vector2(8.0, 62.0)
]
const BOOK_CLIMB_LINE := [
	Vector2(14.0, 38.0), Vector2(14.0, -40.0), Vector2(-34.0, -40.0),
	Vector2(-34.0, -94.0)
]
const WINDOWSILL_LINE := [
	Vector2(-106.0, -96.0), Vector2(98.0, -96.0)
]
const DESK_RAMP_LINE := [
	Vector2(74.0, 12.0), Vector2(74.0, -50.0)
]

var relics_collected := 0
var visited_zones: Dictionary[String, bool] = {}
var _current_zone := "Block Canyon"
var _relic_nodes: Array[Node3D] = []
var _relic_taken: Array[bool] = []
var _loose_toys: Array[RigidBody3D] = []
var _loose_toy_starts: Array[Transform3D] = []
var _dust: MultiMeshInstance3D
var _dust_anchors: PackedVector3Array = PackedVector3Array()
var _dust_phases: PackedFloat32Array = PackedFloat32Array()
var _elapsed := 0.0


func _ready() -> void:
	road_width = 16.0
	_build_floor()
	Props.new().build(self)
	_build_relics()
	_build_dust_motes()
	_build_loose_toys()
	var cargo: Array[Dictionary] = [
		{"kind": "cone", "point": Vector2(16.0, 46.0), "yaw": 0.0},
		{"kind": "crate", "point": Vector2(-34.0, 46.0), "yaw": 0.3},
		{"kind": "cone", "point": Vector2(-54.0, 36.0), "yaw": 0.2},
		{"kind": "cone", "point": Vector2(68.0, 34.0), "yaw": 0.6},
		{"kind": "crate", "point": Vector2(66.0, 20.0), "yaw": -0.4},
		{"kind": "crate", "point": Vector2(-84.0, -56.0), "yaw": 0.5},
	]
	_build_road_objects(cargo)


func destination_lines() -> Array:
	return [
		PackedVector2Array(FLOOR_AVENUE),
		PackedVector2Array(BOOK_CLIMB_LINE),
		PackedVector2Array(WINDOWSILL_LINE),
		PackedVector2Array(DESK_RAMP_LINE),
	]


func destination_shore() -> Array:
	return [
		Vector2(-Props.HALF_X, -Props.HALF_Z),
		Vector2(Props.HALF_X, -Props.HALF_Z),
		Vector2(Props.HALF_X, Props.HALF_Z),
		Vector2(-Props.HALF_X, Props.HALF_Z),
	]


func destination_bounds() -> Rect2:
	return BOUNDS


func flight_start_position() -> Vector3:
	return Vector3(0.0, 48.0, 82.0)


func flight_bounds() -> Rect2:
	return BOUNDS


func flight_wrap_bounds() -> bool:
	return false


func flight_show_landmarks() -> bool:
	return false


func flight_airspeed(is_bird: bool) -> float:
	return 16.0 if is_bird else 29.0


func district_at(point: Vector2) -> String:
	if point.y < -82.0:
		return "Sunlit Windowsill"
	if point.x > 52.0 and point.y < 62.0:
		return "Under-Desk Valley"
	if point.y < -20.0 and point.x >= -56.0 and point.x <= 52.0:
		return "Book Mountain Ruins"
	if point.x < -25.0 and point.y > -50.0 and point.y < 58.0:
		return "Carpet Meadow"
	return "Block Canyon"


func get_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, SPAWN)


func get_airfield_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, AIRFIELD_SPAWN)


func ground_height(point: Vector2) -> float:
	if point.y <= Props.SILL_Z_FRONT and point.x >= Props.SILL_X_MIN and point.x <= Props.SILL_X_MAX:
		return Props.SILL_Y
	if absf(point.x + 34.0) <= 5.4 and point.y <= -56.0 and point.y >= Props.SILL_Z_FRONT:
		var t := clampf((-56.0 - point.y) / (-56.0 - Props.SILL_Z_FRONT), 0.0, 1.0)
		return lerpf(7.6, Props.SILL_Y, t)
	if point.x >= -54.0 and point.x <= -16.0 and point.y >= -58.0 and point.y <= -22.0:
		return 7.6
	if absf(point.y + 40.0) <= 5.6 and point.x <= 0.0 and point.x >= -16.0:
		var t := clampf(-point.x / 16.0, 0.0, 1.0)
		return lerpf(4.6, 7.6, t)
	if point.x >= 0.0 and point.x <= 36.0 and point.y >= -54.0 and point.y <= -22.0:
		return 4.6
	if absf(point.x - 14.0) <= 5.4 and point.y <= 2.0 and point.y >= -22.0:
		var t := clampf((2.0 - point.y) / 24.0, 0.0, 1.0)
		return lerpf(0.0, 4.6, t)
	if point.x >= 56.0 and point.x <= 88.0 and point.y >= -64.0 and point.y <= -36.0:
		return 4.6
	if absf(point.x - 74.0) <= 5.2 and point.y <= -12.0 and point.y >= -36.0:
		var t := clampf((-12.0 - point.y) / 24.0, 0.0, 1.0)
		return lerpf(0.0, 4.6, t)
	return 0.0


func near_lookout(car_pos: Vector3) -> bool:
	return car_pos.y > Props.SILL_Y - 1.5 and car_pos.distance_to(Props.LOOKOUT_POS) <= LOOKOUT_RADIUS


func update_exploration(car_pos: Vector3) -> void:
	var zone := district_at(Vector2(car_pos.x, car_pos.z))
	if zone != _current_zone:
		_current_zone = zone
		visited_zones[zone] = true
		zone_entered.emit(zone, visited_zones.size(), TOTAL_ZONES)
	for i in range(RELIC_SPECS.size()):
		if _relic_taken[i]:
			continue
		var pos: Vector3 = RELIC_SPECS[i].pos
		if car_pos.distance_to(pos) <= RELIC_RADIUS:
			_relic_taken[i] = true
			_relic_nodes[i].visible = false
			relics_collected += 1
			spawn_crash_debris(pos, Vector3.UP, Props.GOLD, 0.34)
			relic_collected.emit(relics_collected, RELIC_SPECS.size(), RELIC_SPECS[i].name)


func reset_road_props() -> void:
	super.reset_road_props()
	for i in range(_loose_toys.size()):
		var toy := _loose_toys[i]
		var start := global_transform * _loose_toy_starts[i]
		PhysicsServer3D.body_set_state(toy.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, start)
		toy.global_transform = start
		toy.reset_physics_interpolation()
		toy.linear_velocity = Vector3.ZERO
		toy.angular_velocity = Vector3.ZERO
		toy.sleeping = true
	relics_collected = 0
	visited_zones.clear()
	visited_zones["Block Canyon"] = true
	_current_zone = "Block Canyon"
	for i in range(_relic_nodes.size()):
		_relic_taken[i] = false
		_relic_nodes[i].visible = true


func _build_floor() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(Props.HALF_X * 2.0 + 4.0, Props.HALF_Z * 2.0 + 4.0)
	floor_mesh.subdivide_width = 1
	floor_mesh.subdivide_depth = 1
	var material := ShaderMaterial.new()
	material.shader = FloorShader
	var land := MeshInstance3D.new()
	land.name = "SunlitRoomTerrain"
	land.mesh = floor_mesh
	land.material_override = material
	add_child(land)
	var body := StaticBody3D.new()
	body.name = "RoomFloorBody"
	body.add_to_group(&"driving_terrain")
	if for_vehicle_flight:
		body.collision_layer |= Layout.FLIGHT_SURFACE_MASK
	var shape := BoxShape3D.new()
	shape.size = Vector3(Props.HALF_X * 2.0 + 8.0, 2.0, Props.HALF_Z * 2.0 + 8.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, -1.0, 0.0)
	body.add_child(col)
	land.add_child(body)


func _build_relics() -> void:
	var container := Node3D.new()
	container.name = "GoldenRelics"
	add_child(container)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("ffd45a")
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("ffbf38")
	gold_mat.emission_energy_multiplier = 1.25
	gold_mat.metallic = 0.72
	gold_mat.roughness = 0.22
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color("fff6c8")
	core_mat.emission_enabled = true
	core_mat.emission = Color("ffe690")
	core_mat.emission_energy_multiplier = 1.8
	core_mat.roughness = 0.16

	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.32
	ring.rings = 24
	ring.ring_segments = 8
	var gem := BoxMesh.new()
	gem.size = Vector3(0.95, 0.95, 0.95)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.88, 0.45, 0.26)
	halo_mat.emission_enabled = true
	halo_mat.emission = Color("ffd86b")
	halo_mat.emission_energy_multiplier = 0.9
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo := SphereMesh.new()
	halo.radius = 1.7
	halo.height = 3.4
	halo.radial_segments = 14
	halo.rings = 8

	for i in range(RELIC_SPECS.size()):
		var holder := Node3D.new()
		holder.name = "Relic_%02d" % (i + 1)
		holder.position = RELIC_SPECS[i].pos
		container.add_child(holder)
		var ring_inst := MeshInstance3D.new()
		ring_inst.mesh = ring
		ring_inst.material_override = gold_mat
		ring_inst.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ring_inst)
		var gem_inst := MeshInstance3D.new()
		gem_inst.mesh = gem
		gem_inst.material_override = core_mat
		gem_inst.rotation = Vector3(0.65, 0.78, 0.42)
		gem_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(gem_inst)
		var halo_inst := MeshInstance3D.new()
		halo_inst.mesh = halo
		halo_inst.material_override = halo_mat
		halo_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(halo_inst)
		_relic_nodes.append(holder)
		_relic_taken.append(false)


func _build_dust_motes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9412
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.16
	mote_mesh.height = 0.32
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 4
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color(1.0, 0.95, 0.78, 0.62)
	mote_mat.emission_enabled = true
	mote_mat.emission = Color("fff0c0")
	mote_mat.emission_energy_multiplier = 1.1
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mesh.material = mote_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mote_mesh
	mm.instance_count = DUST_COUNT
	mm.custom_aabb = AABB(Vector3(-Props.HALF_X, 0.0, -Props.HALF_Z), Vector3(Props.HALF_X * 2.0, 56.0, Props.HALF_Z * 2.0))
	for i in range(DUST_COUNT):
		var anchor := Vector3(
			rng.randf_range(-Props.HALF_X + 12.0, Props.HALF_X - 12.0),
			rng.randf_range(2.0, 44.0),
			rng.randf_range(-Props.HALF_Z + 12.0, Props.HALF_Z - 12.0)
		)
		_dust_anchors.append(anchor)
		_dust_phases.append(rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, anchor))
	_dust = MultiMeshInstance3D.new()
	_dust.name = "SunlitDustMotes"
	_dust.multimesh = mm
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)


func _build_loose_toys() -> void:
	var toys := Node3D.new()
	toys.name = "LooseToys"
	add_child(toys)
	var phys := PhysicsMaterial.new()
	phys.friction = 0.45
	phys.bounce = 0.28

	var marbles := [
		[Vector3(-2.0, 1.05, 48.0), 1.05, Color("d43f35")],
		[Vector3(24.0, 1.05, 42.0), 1.05, Color("2e8a5c")],
		[Vector3(-40.0, 1.05, 10.0), 1.05, Color("e8ad3a")],
		[Vector3(64.0, 1.05, -2.0), 1.05, Color("3c76a8")],
		[Vector3(-26.0, 8.65, -34.0), 1.05, Color("d43f35")],
		[Vector3(2.0, Props.SILL_Y + 0.95, -94.0), 0.95, Color("2e8a5c")],
	]
	for i in range(marbles.size()):
		var entry: Array = marbles[i]
		var r: float = entry[1]
		var body := RigidBody3D.new()
		body.name = "RollingMarble%d" % (i + 1)
		body.mass = 12.0
		body.linear_damp = 0.22
		body.angular_damp = 0.35
		body.continuous_cd = true
		body.sleeping = true
		body.physics_material_override = phys
		body.transform = Transform3D(Basis.IDENTITY, entry[0])
		var mesh := SphereMesh.new()
		mesh.radius = r
		mesh.height = r * 2.0
		mesh.radial_segments = 16
		mesh.rings = 10
		var mat := StandardMaterial3D.new()
		mat.albedo_color = entry[2]
		mat.roughness = 0.14
		mat.metallic = 0.15
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = mat
		body.add_child(visual)
		var shape := SphereShape3D.new()
		shape.radius = r
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		toys.add_child(body)
		_loose_toys.append(body)
		_loose_toy_starts.append(body.transform)

	var domino_colors := [Props.CORAL, Props.OCHRE, Props.TEAL, Props.SAGE, Props.NAVY]
	for idx in range(5):
		var body := RigidBody3D.new()
		body.name = "ToyDomino%d" % (idx + 1)
		body.mass = 16.0
		body.linear_damp = 0.25
		body.angular_damp = 0.55
		body.continuous_cd = true
		body.sleeping = true
		body.physics_material_override = phys
		body.transform = Transform3D(Basis(Vector3.UP, 0.2), Vector3(-28.0 + float(idx) * 3.4, 1.5, 58.0))
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 3.0, 2.2)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = domino_colors[idx % domino_colors.size()]
		mat.roughness = 0.80
		var visual := MeshInstance3D.new()
		visual.mesh = box
		visual.material_override = mat
		body.add_child(visual)
		var shape := BoxShape3D.new()
		shape.size = box.size
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		toys.add_child(body)
		_loose_toys.append(body)
		_loose_toy_starts.append(body.transform)


func _process(delta: float) -> void:
	_elapsed += delta
	for i in range(_relic_nodes.size()):
		if _relic_taken[i]:
			continue
		var node := _relic_nodes[i]
		var base: Vector3 = RELIC_SPECS[i].pos
		node.position.y = base.y + sin(_elapsed * 2.6 + float(i) * 0.9) * 0.32
		node.rotation.y = _elapsed * 1.9 + float(i) * 0.7
	if _dust != null:
		var mm := _dust.multimesh
		for i in range(DUST_COUNT):
			var a := _dust_anchors[i]
			var p := _dust_phases[i]
			var pos := Vector3(
				a.x + sin(_elapsed * 0.35 + p) * 2.2,
				2.0 + fposmod(a.y + _elapsed * 0.45, 44.0),
				a.z + cos(_elapsed * 0.28 + p * 1.3) * 2.2
			)
			var pulse := 0.75 + 0.35 * sin(_elapsed * 1.5 + p)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * pulse), pos))
