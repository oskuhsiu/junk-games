extends Node3D

const Layout = preload("res://scripts/metro_city_layout.gd")

enum SignalColor { GREEN, AMBER, RED }

const CYCLE_SECONDS := 22.0
const GREEN_SECONDS := 8.0
const AMBER_SECONDS := 2.0
const CLEAR_SECONDS := 1.0
const HALF_CYCLE := 11.0

const INK := Color("1c2930")
const CHARCOAL := Color("273138")
const CREAM := Color("f4ecd8")
const TAXI_YELLOW := Color("f3be34")
const GLASS := Color("294856")
const CAR_COLORS := [
	Color("f3be34"), Color("d9583b"), Color("2f8c86"), Color("f0e5c8"),
	Color("31506b"), Color("6c8e74"), Color("943c3f"), Color("b7c0c4")
]
const COAT_COLORS := [
	Color("d9583b"), Color("2f8c86"), Color("e8b241"), Color("2f4b66"),
	Color("8f3f4a"), Color("638a67"), Color("e8dec6"), Color("c87642")
]
const SKIN_COLORS := [Color("f0c7a4"), Color("d8a47f"), Color("b47c58"), Color("f5d7bc")]

var elapsed := 0.0
var signal_root: Node3D
var parked_root: Node3D
var traffic_root: Node3D
var pedestrians_root: Node3D
var train_root: Node3D

var traffic_cars: Array[Dictionary] = []
var pedestrians: Array[Dictionary] = []
var parked_bodies: Array[StaticBody3D] = []

var _bulb_mats: Array = []
var _ped_walk_mats: Array = []
var _ped_stop_mats: Array = []
var _wheel_mesh: CylinderMesh
var _wheel_mat: StandardMaterial3D
var _brake_mat: StandardMaterial3D
var _headlight_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _car_materials: Array[StandardMaterial3D] = []
var _ped_part_meshes: Dictionary = {}
var _train_x := -180.0
var _train_dir := 1.0
var _train_dwell := 0.0


func _ready() -> void:
	name = "MetroCityActors"
	_init_shared_resources()
	_build_traffic_signals()
	_build_parked_cars()
	_build_traffic_cars()
	_build_pedestrians()
	_build_elevated_train()
	_update_signal_materials()


func reset_actors() -> void:
	elapsed = 0.0
	_update_signal_materials()
	for car in traffic_cars:
		car.dist = car.start_dist
		car.speed = car.cruise_speed * 0.6
		car.hold = 0.0
		car.wheel_angle = 0.0
		_place_traffic_car(car, 0.0)
	for ped in pedestrians:
		ped.dist = ped.start_dist
		ped.forward_dir = ped.start_dir
		ped.dodge = Vector2.ZERO
		ped.hop = 0.0
		ped.stride = 0.0
		_place_pedestrian(ped, 0.0, Vector3(9999.0, 0.0, 9999.0))
	_train_x = -180.0
	_train_dir = 1.0
	_train_dwell = 0.0
	if train_root != null:
		train_root.position = Vector3(_train_x, Layout.VIADUCT_Y + 0.72, Layout.VIADUCT_Z)


func signal_state(ix: int, iz: int, axis: String) -> SignalColor:
	var group := (ix + iz) % 2
	var phase := fposmod(elapsed + (HALF_CYCLE if group == 1 else 0.0), CYCLE_SECONDS)
	var ns_window := phase < HALF_CYCLE
	var local_t := phase if ns_window else (phase - HALF_CYCLE)
	var active := (axis == "z" and ns_window) or (axis == "x" and not ns_window)
	if not active:
		return SignalColor.RED
	if local_t < GREEN_SECONDS:
		return SignalColor.GREEN
	if local_t < GREEN_SECONDS + AMBER_SECONDS:
		return SignalColor.AMBER
	return SignalColor.RED


func step_city(delta: float, player_pos: Vector3) -> void:
	elapsed += delta
	_update_signal_materials()
	_update_pedestrians(delta, player_pos)
	_update_traffic(delta, player_pos)
	_update_train(delta)


func _init_shared_resources() -> void:
	_wheel_mesh = CylinderMesh.new()
	_wheel_mesh.top_radius = 0.36
	_wheel_mesh.bottom_radius = 0.36
	_wheel_mesh.height = 0.28
	_wheel_mesh.radial_segments = 12
	_wheel_mesh.rings = 0

	_wheel_mat = _simple_mat(Color("22272a"), 0.90)
	_trim_mat = _simple_mat(CHARCOAL, 0.75)
	_glass_mat = _simple_mat(GLASS, 0.25, 0.15)
	_headlight_mat = _simple_mat(Color("fff6d4"), 0.25, 0.0, Color("fff0ba"), 1.1)
	_brake_mat = _simple_mat(Color("ff3b2f"), 0.25, 0.0, Color("ff3b2f"), 1.65)

	for col in CAR_COLORS:
		_car_materials.append(_simple_mat(col, 0.42, 0.08))

	for g in range(2):
		var group_arr := []
		var walk_arr := []
		var stop_arr := []
		for axis_i in range(2):
			var bulbs := [
				_simple_mat(Color("283439"), 0.45),
				_simple_mat(Color("283439"), 0.45),
				_simple_mat(Color("283439"), 0.45),
			]
			group_arr.append(bulbs)
			walk_arr.append(_simple_mat(Color("223035"), 0.45))
			stop_arr.append(_simple_mat(Color("223035"), 0.45))
		_bulb_mats.append(group_arr)
		_ped_walk_mats.append(walk_arr)
		_ped_stop_mats.append(stop_arr)

	var leg := BoxMesh.new()
	leg.size = Vector3(0.15, 0.58, 0.17)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.13, 0.48, 0.14)
	var torso := BoxMesh.new()
	torso.size = Vector3(0.46, 0.58, 0.26)
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	head.radial_segments = 10
	head.rings = 6
	var hat := CylinderMesh.new()
	hat.top_radius = 0.18
	hat.bottom_radius = 0.19
	hat.height = 0.09
	hat.radial_segments = 10
	_ped_part_meshes = {"leg": leg, "arm": arm, "torso": torso, "head": head, "hat": hat}


func _simple_mat(color: Color, roughness := 0.8, metallic := 0.0, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _build_traffic_signals() -> void:
	signal_root = Node3D.new()
	signal_root.name = "TrafficSignals"
	add_child(signal_root)

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.13
	pole_mesh.bottom_radius = 0.16
	pole_mesh.height = 7.0
	pole_mesh.radial_segments = 8
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(5.0, 0.20, 0.20)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.68, 1.88, 0.38)
	var bulb_mesh := CylinderMesh.new()
	bulb_mesh.top_radius = 0.20
	bulb_mesh.bottom_radius = 0.20
	bulb_mesh.height = 0.10
	bulb_mesh.radial_segments = 12
	var ped_box := BoxMesh.new()
	ped_box.size = Vector3(0.42, 0.68, 0.26)
	var ped_lens := BoxMesh.new()
	ped_lens.size = Vector3(0.28, 0.24, 0.06)

	var housing_mat := _simple_mat(Color("192329"), 0.65)
	var pole_mat := _simple_mat(Color("34434a"), 0.65, 0.2)

	for ix in range(4):
		var cx := Layout.AVENUE_COORDS[ix]
		var hw := Layout.avenue_half(cx)
		for iz in range(4):
			var cz := Layout.AVENUE_COORDS[iz]
			var hd := Layout.avenue_half(cz)
			var group := (ix + iz) % 2
			var corners := [
				{"pos": Vector3(cx + hw + 1.45, 0.09, cz + hd + 1.45), "yaw": 0.0, "axis_i": 0},
				{"pos": Vector3(cx - hw - 1.45, 0.09, cz - hd - 1.45), "yaw": PI, "axis_i": 0},
				{"pos": Vector3(cx + hw + 1.45, 0.09, cz - hd - 1.45), "yaw": PI * 0.5, "axis_i": 1},
				{"pos": Vector3(cx - hw - 1.45, 0.09, cz + hd + 1.45), "yaw": -PI * 0.5, "axis_i": 1},
			]
			for c_idx in range(corners.size()):
				var c: Dictionary = corners[c_idx]
				var post := StaticBody3D.new()
				post.name = "Signal_%d_%d_%d" % [ix, iz, c_idx]
				post.position = c.pos
				post.rotation.y = c.yaw
				signal_root.add_child(post)

				var col := CollisionShape3D.new()
				var shape := CylinderShape3D.new()
				shape.radius = 0.20
				shape.height = 3.5
				col.shape = shape
				col.position.y = 1.75
				post.add_child(col)

				var pole := MeshInstance3D.new()
				pole.mesh = pole_mesh
				pole.material_override = pole_mat
				pole.position.y = 3.5
				post.add_child(pole)

				var arm := MeshInstance3D.new()
				arm.mesh = arm_mesh
				arm.material_override = pole_mat
				arm.position = Vector3(-2.5, 6.85, 0.0)
				post.add_child(arm)

				var head := MeshInstance3D.new()
				head.mesh = head_mesh
				head.material_override = housing_mat
				head.position = Vector3(-4.35, 6.15, 0.0)
				post.add_child(head)

				var axis_i: int = c.axis_i
				var bulbs: Array = _bulb_mats[group][axis_i]
				for b_i in range(3):
					var lens := MeshInstance3D.new()
					lens.mesh = bulb_mesh
					lens.material_override = bulbs[b_i]
					lens.rotation.x = PI * 0.5
					lens.position = Vector3(-4.35, 6.72 - float(b_i) * 0.57, 0.20)
					lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					post.add_child(lens)

				var ped_head := MeshInstance3D.new()
				ped_head.mesh = ped_box
				ped_head.material_override = housing_mat
				ped_head.position = Vector3(-0.32, 2.95, 0.0)
				post.add_child(ped_head)

				var p_stop := MeshInstance3D.new()
				p_stop.mesh = ped_lens
				p_stop.material_override = _ped_stop_mats[group][axis_i]
				p_stop.position = Vector3(-0.32, 3.12, 0.14)
				p_stop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				post.add_child(p_stop)

				var p_walk := MeshInstance3D.new()
				p_walk.mesh = ped_lens
				p_walk.material_override = _ped_walk_mats[group][axis_i]
				p_walk.position = Vector3(-0.32, 2.78, 0.14)
				p_walk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				post.add_child(p_walk)


func _update_signal_materials() -> void:
	var dark := Color("1f2a2f")
	var lit_colors := [Color("ff2f24"), Color("ffab12"), Color("22e66b")]
	for g in range(2):
		for axis_i in range(2):
			var axis_name := "z" if axis_i == 0 else "x"
			var st := signal_state(g, 0, axis_name)
			var active_idx := 2 if st == SignalColor.GREEN else (1 if st == SignalColor.AMBER else 0)
			var bulbs: Array = _bulb_mats[g][axis_i]
			for b_i in range(3):
				var m: StandardMaterial3D = bulbs[b_i]
				if b_i == active_idx:
					m.albedo_color = lit_colors[b_i]
					m.emission_enabled = true
					m.emission = lit_colors[b_i]
					m.emission_energy_multiplier = 1.35
				else:
					m.albedo_color = dark
					m.emission_enabled = false
			var walk_m: StandardMaterial3D = _ped_walk_mats[g][axis_i]
			var stop_m: StandardMaterial3D = _ped_stop_mats[g][axis_i]
			var walk_on := st == SignalColor.GREEN
			walk_m.albedo_color = Color("2ae87b") if walk_on else dark
			walk_m.emission_enabled = walk_on
			walk_m.emission = Color("2ae87b")
			walk_m.emission_energy_multiplier = 1.25
			stop_m.albedo_color = Color("ff3d2e") if not walk_on else dark
			stop_m.emission_enabled = not walk_on
			stop_m.emission = Color("ff3d2e")
			stop_m.emission_energy_multiplier = 1.25


func _build_parked_cars() -> void:
	parked_root = Node3D.new()
	parked_root.name = "ParkedCars"
	add_child(parked_root)
	var spots := Layout.parked_spots()
	for i in range(spots.size()):
		var spot := spots[i]
		var body := StaticBody3D.new()
		body.name = "ParkedCar_%02d" % i
		body.add_to_group(&"metro_city_parked_cars")
		body.position = spot.pos
		body.rotation.y = spot.yaw
		parked_root.add_child(body)
		var kind: int = spot.kind
		var col_idx: int = 0 if kind == 1 else spot.color_idx
		var info := _populate_vehicle_visual(body, kind, _car_materials[col_idx], false)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = info.hull
		col.shape = shape
		col.position.y = info.hull.y * 0.5 + 0.14
		body.add_child(col)
		parked_bodies.append(body)


func _build_traffic_cars() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "CityTraffic"
	add_child(traffic_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 51923
	var car_id := 0
	for loop_spec in Layout.traffic_loops():
		var pts: PackedVector2Array = loop_spec.points
		var seg_lens := PackedFloat32Array()
		var total := 0.0
		for i in range(pts.size()):
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var d := a.distance_to(b)
			seg_lens.append(d)
			total += d
		var count: int = loop_spec.count
		for j in range(count):
			var start_d := fposmod((float(j) + 0.35) * (total / float(count)), total)
			var is_bus := bool(loop_spec.bus) and j == 0
			var kind := 5 if is_bus else (1 if rng.randf() < 0.28 else (rng.randi() % 5))
			var col_idx := 2 if is_bus else (0 if kind == 1 else rng.randi() % CAR_COLORS.size())
			var body := AnimatableBody3D.new()
			body.name = "TrafficCar_%02d" % car_id
			body.sync_to_physics = false
			body.add_to_group(&"metro_city_traffic")
			traffic_root.add_child(body)
			var info := _populate_vehicle_visual(body, kind, _car_materials[col_idx], true)
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = info.hull
			col.shape = shape
			col.position.y = info.hull.y * 0.5 + 0.14
			body.add_child(col)
			var cruise := 9.2 if is_bus else rng.randf_range(11.0, 13.8)
			var entry := {
				"body": body,
				"pts": pts,
				"segs": seg_lens,
				"total": total,
				"dist": start_d,
				"start_dist": start_d,
				"speed": cruise * 0.6,
				"cruise_speed": cruise,
				"half_len": info.hull.z * 0.5,
				"wheels": info.wheels,
				"brake_lights": info.brake_lights,
				"wheel_angle": 0.0,
				"pos": Vector3.ZERO,
				"forward": Vector3.FORWARD,
				"hold": 0.0,
				"braking": false,
			}
			_place_traffic_car(entry, 0.0)
			traffic_cars.append(entry)
			car_id += 1


func _populate_vehicle_visual(parent: Node3D, kind: int, paint: StandardMaterial3D, active_lights: bool) -> Dictionary:
	var body_size := Vector3(1.94, 0.68, 4.35)
	var cabin_size := Vector3(1.66, 0.60, 2.05)
	var cabin_off := Vector3(0.0, 1.12, 0.16)
	var wheel_x := 0.88
	var wheel_z := 1.32
	var hull := Vector3(1.98, 1.48, 4.40)

	match kind:
		2:
			body_size = Vector3(1.76, 0.66, 3.40)
			cabin_size = Vector3(1.56, 0.62, 1.85)
			cabin_off = Vector3(0.0, 1.10, 0.22)
			wheel_x = 0.80
			wheel_z = 1.05
			hull = Vector3(1.80, 1.46, 3.46)
		3:
			body_size = Vector3(2.04, 0.80, 4.55)
			cabin_size = Vector3(1.82, 0.72, 2.55)
			cabin_off = Vector3(0.0, 1.28, 0.25)
			wheel_x = 0.94
			wheel_z = 1.40
			hull = Vector3(2.08, 1.76, 4.60)
		4:
			body_size = Vector3(2.06, 1.45, 4.75)
			cabin_size = Vector3(1.90, 0.56, 1.45)
			cabin_off = Vector3(0.0, 1.42, -1.45)
			wheel_x = 0.95
			wheel_z = 1.46
			hull = Vector3(2.10, 2.05, 4.80)
		5:
			body_size = Vector3(2.42, 2.25, 8.60)
			cabin_size = Vector3(2.36, 0.92, 7.90)
			cabin_off = Vector3(0.0, 1.88, 0.0)
			wheel_x = 1.12
			wheel_z = 2.65
			hull = Vector3(2.46, 2.65, 8.65)

	_v_box(parent, body_size, Vector3(0.0, 0.28 + body_size.y * 0.5, 0.0), paint)
	if kind == 4:
		_v_box(parent, Vector3(1.98, 0.72, 3.15), Vector3(0.0, 1.56, 0.74), _simple_mat(CREAM, 0.65))
		_v_box(parent, Vector3(1.80, 0.56, 0.14), Vector3(0.0, 1.44, -2.35), _glass_mat)
	elif kind == 5:
		_v_box(parent, Vector3(2.46, 0.82, 8.64), Vector3(0.0, 1.98, 0.0), _simple_mat(CREAM, 0.55))
		_v_box(parent, Vector3(2.48, 0.70, 7.80), Vector3(0.0, 1.96, -0.08), _glass_mat)
		_v_box(parent, Vector3(2.12, 0.86, 0.12), Vector3(0.0, 1.95, -4.30), _glass_mat)
		_v_box(parent, Vector3(1.55, 0.28, 0.12), Vector3(0.0, 2.52, -4.32), _simple_mat(TAXI_YELLOW, 0.3, 0.0, TAXI_YELLOW, 0.9))
	else:
		_v_box(parent, cabin_size, cabin_off, paint)
		_v_box(parent, Vector3(cabin_size.x + 0.06, cabin_size.y * 0.70, cabin_size.z - 0.22), cabin_off + Vector3(0.0, -0.02, 0.0), _glass_mat)
		_v_box(parent, Vector3(cabin_size.x - 0.18, cabin_size.y * 0.70, cabin_size.z + 0.06), cabin_off + Vector3(0.0, -0.02, 0.0), _glass_mat)
		if kind == 1:
			_v_box(parent, Vector3(0.62, 0.22, 0.34), cabin_off + Vector3(0.0, cabin_size.y * 0.5 + 0.11, -0.15), _simple_mat(CREAM, 0.3, 0.0, TAXI_YELLOW, 1.1))

	var bumper_z := body_size.z * 0.5 + 0.03
	_v_box(parent, Vector3(body_size.x * 0.92, 0.20, 0.14), Vector3(0.0, 0.38, -bumper_z), _trim_mat)
	_v_box(parent, Vector3(body_size.x * 0.92, 0.20, 0.14), Vector3(0.0, 0.38, bumper_z), _trim_mat)

	var hl_y := 0.72 if kind < 5 else 0.88
	var hl_x := body_size.x * 0.34
	for side: float in [-1.0, 1.0]:
		_v_box(parent, Vector3(0.32, 0.16, 0.08), Vector3(side * hl_x, hl_y, -bumper_z - 0.02), _headlight_mat if active_lights else _simple_mat(CREAM, 0.3))

	var brake_node := Node3D.new()
	parent.add_child(brake_node)
	for side: float in [-1.0, 1.0]:
		_v_box(parent, Vector3(0.34, 0.15, 0.08), Vector3(side * hl_x, hl_y, bumper_z + 0.02), _simple_mat(Color("8a2420"), 0.4))
		if active_lights:
			_v_box(brake_node, Vector3(0.38, 0.18, 0.10), Vector3(side * hl_x, hl_y, bumper_z + 0.04), _brake_mat)
	brake_node.visible = false

	var wheels: Array[MeshInstance3D] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = _wheel_mesh
			w.material_override = _wheel_mat
			w.rotation.z = PI * 0.5
			w.position = Vector3(sx * wheel_x, 0.36, sz * wheel_z)
			parent.add_child(w)
			wheels.append(w)

	return {"hull": hull, "wheels": wheels, "brake_lights": brake_node}


func _v_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _update_traffic(delta: float, player_pos: Vector3) -> void:
	for i in range(traffic_cars.size()):
		var car := traffic_cars[i]
		var target_speed: float = car.cruise_speed
		var pos: Vector3 = car.pos
		var fwd: Vector3 = car.forward
		var half_len: float = car.half_len

		if car.hold > 0.0:
			car.hold = maxf(0.0, car.hold - delta)
			target_speed = 0.0

		var stop_speed := _signal_speed_limit(pos, fwd, half_len, car.cruise_speed)
		target_speed = minf(target_speed, stop_speed)

		var rel_player := player_pos - pos
		rel_player.y = 0.0
		var p_fwd := rel_player.dot(fwd)
		var p_lat := absf(rel_player.x * fwd.z - rel_player.z * fwd.x)
		if p_fwd > -1.0 and p_fwd < half_len + 15.0 and p_lat < 3.1:
			var gap := p_fwd - half_len - 2.6
			if gap <= 2.4:
				target_speed = 0.0
				if p_fwd < half_len + 3.2:
					car.hold = maxf(car.hold, 0.8)
			else:
				target_speed = minf(target_speed, car.cruise_speed * clampf((gap - 2.4) / 10.0, 0.0, 1.0))

		for j in range(traffic_cars.size()):
			if i == j:
				continue
			var other := traffic_cars[j]
			var rel: Vector3 = other.pos - pos
			rel.y = 0.0
			if rel.length_squared() > 360.0:
				continue
			var o_fwd := rel.dot(fwd)
			var o_lat := absf(rel.x * fwd.z - rel.z * fwd.x)
			var other_fwd: Vector3 = other.forward
			var other_half: float = other.half_len
			var align := fwd.dot(other_fwd)
			var lat_lim := 2.4 if align > 0.5 else 3.2
			if o_fwd > 0.2 and o_fwd < half_len + other_half + 13.0 and o_lat < lat_lim:
				var gap: float = o_fwd - half_len - other_half
				if gap <= 3.2:
					target_speed = 0.0
				else:
					target_speed = minf(target_speed, float(car.cruise_speed) * clampf((gap - 3.2) / 9.5, 0.0, 1.0))

		for ped in pedestrians:
			if ped.kind != "crosswalk":
				continue
			var ppos: Vector3 = ped.node.position
			var rel := ppos - pos
			rel.y = 0.0
			var pf := rel.dot(fwd)
			var pl := absf(rel.x * fwd.z - rel.z * fwd.x)
			if pf > 0.5 and pf < half_len + 10.5 and pl < 3.0:
				target_speed = 0.0
				break

		var rate := 13.5 if target_speed < car.speed else 5.2
		car.braking = target_speed + 0.35 < car.speed or target_speed < 0.5
		car.speed = move_toward(car.speed, target_speed, rate * delta)
		car.dist = fposmod(car.dist + car.speed * delta, car.total)
		_place_traffic_car(car, delta)


func _signal_speed_limit(pos: Vector3, fwd: Vector3, half_len: float, cruise: float) -> float:
	var along_z := absf(fwd.z) > 0.82
	var along_x := absf(fwd.x) > 0.82
	if not along_z and not along_x:
		return cruise
	var axis := "z" if along_z else "x"
	var best_limit := cruise
	for ix in range(4):
		var cx := Layout.AVENUE_COORDS[ix]
		if along_z and absf(pos.x - cx) > 12.0:
			continue
		for iz in range(4):
			var cz := Layout.AVENUE_COORDS[iz]
			if along_x and absf(pos.z - cz) > 12.0:
				continue
			var forward_dist := (cz - pos.z) * signf(fwd.z) if along_z else (cx - pos.x) * signf(fwd.x)
			var stop_offset := Layout.avenue_half(cz if along_z else cx) + 4.4
			var dist_to_line := forward_dist - stop_offset - half_len
			if dist_to_line > -0.4 and dist_to_line < 22.0:
				var state := signal_state(ix, iz, axis)
				if state != SignalColor.GREEN:
					if dist_to_line <= 1.2:
						return 0.0
					best_limit = minf(best_limit, cruise * clampf((dist_to_line - 1.2) / 16.0, 0.0, 1.0))
	return best_limit


func _place_traffic_car(car: Dictionary, delta: float) -> void:
	var sample := _sample_closed_loop(car.pts, car.segs, car.dist)
	var look := _sample_closed_loop(car.pts, car.segs, fposmod(car.dist + 2.6, car.total))
	var dir := look - sample
	if dir.length_squared() < 0.0001:
		dir = Vector2(0.0, -1.0)
	dir = dir.normalized()
	var pos := Vector3(sample.x, 0.0, sample.y)
	var fwd := Vector3(dir.x, 0.0, dir.y)
	var yaw := atan2(-dir.x, -dir.y)
	var body: AnimatableBody3D = car.body
	body.position = pos
	body.rotation.y = yaw
	car.pos = pos
	car.forward = fwd
	car.brake_lights.visible = car.braking
	if delta > 0.0:
		car.wheel_angle = fposmod(car.wheel_angle - car.speed * delta / 0.36, TAU)
		for w: MeshInstance3D in car.wheels:
			w.rotation.x = car.wheel_angle


func _sample_closed_loop(pts: PackedVector2Array, segs: PackedFloat32Array, d: float) -> Vector2:
	var rem := d
	for i in range(segs.size()):
		var slen := segs[i]
		if rem <= slen or i == segs.size() - 1:
			var t := clampf(rem / maxf(slen, 0.001), 0.0, 1.0)
			return pts[i].lerp(pts[(i + 1) % pts.size()], t)
		rem -= slen
	return pts[0]


func _build_pedestrians() -> void:
	pedestrians_root = Node3D.new()
	pedestrians_root.name = "CityPedestrians"
	add_child(pedestrians_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 77341
	var ped_id := 0
	for path in Layout.pedestrian_paths():
		var kind: String = path.kind
		var count: int = path.count
		if kind == "crosswalk":
			var a: Vector2 = path.a
			var b: Vector2 = path.b
			var total := a.distance_to(b)
			for j in range(count):
				var entry := _make_pedestrian_node(ped_id, rng)
				entry.kind = "crosswalk"
				entry.a = a
				entry.b = b
				entry.total = total
				entry.ix = path.ix
				entry.iz = path.iz
				entry.walk_axis = path.walk_axis
				entry.dist = 0.0 if ped_id % 2 == 0 else total
				entry.start_dist = entry.dist
				entry.forward_dir = 1.0 if ped_id % 2 == 0 else -1.0
				entry.start_dir = entry.forward_dir
				entry.walk_speed = rng.randf_range(1.65, 2.05)
				_place_pedestrian(entry, 0.0, Vector3(9999.0, 0.0, 9999.0))
				pedestrians.append(entry)
				ped_id += 1
		else:
			var pts: PackedVector2Array = path.points
			var segs := PackedFloat32Array()
			var total := 0.0
			for i in range(pts.size()):
				var d := pts[i].distance_to(pts[(i + 1) % pts.size()])
				segs.append(d)
				total += d
			for j in range(count):
				var entry := _make_pedestrian_node(ped_id, rng)
				entry.kind = kind
				entry.pts = pts
				entry.segs = segs
				entry.total = total
				entry.dist = fposmod(float(j) * (total / float(count)) + rng.randf_range(0.0, 6.0), total)
				entry.start_dist = entry.dist
				entry.forward_dir = 1.0 if (ped_id % 2 == 0) else -1.0
				entry.start_dir = entry.forward_dir
				entry.walk_speed = rng.randf_range(1.35, 1.85)
				_place_pedestrian(entry, 0.0, Vector3(9999.0, 0.0, 9999.0))
				pedestrians.append(entry)
				ped_id += 1


func _make_pedestrian_node(ped_id: int, rng: RandomNumberGenerator) -> Dictionary:
	var root := Node3D.new()
	root.name = "Pedestrian_%02d" % ped_id
	pedestrians_root.add_child(root)

	var pants_mat := _simple_mat(INK if ped_id % 2 == 0 else Color("33444e"), 0.88)
	var coat_mat := _simple_mat(COAT_COLORS[ped_id % COAT_COLORS.size()], 0.82)
	var skin_mat := _simple_mat(SKIN_COLORS[ped_id % SKIN_COLORS.size()], 0.78)
	var hair_mat := _simple_mat(Color("262220") if ped_id % 3 != 0 else Color("6c462e"), 0.85)

	var left_leg := Node3D.new()
	left_leg.position = Vector3(-0.12, 0.58, 0.0)
	root.add_child(left_leg)
	_ped_mesh(left_leg, _ped_part_meshes.leg, pants_mat, Vector3(0.0, -0.29, 0.0))

	var right_leg := Node3D.new()
	right_leg.position = Vector3(0.12, 0.58, 0.0)
	root.add_child(right_leg)
	_ped_mesh(right_leg, _ped_part_meshes.leg, pants_mat, Vector3(0.0, -0.29, 0.0))

	_ped_mesh(root, _ped_part_meshes.torso, coat_mat, Vector3(0.0, 0.87, 0.0))

	var left_arm := Node3D.new()
	left_arm.position = Vector3(-0.30, 1.12, 0.0)
	root.add_child(left_arm)
	_ped_mesh(left_arm, _ped_part_meshes.arm, coat_mat, Vector3(0.0, -0.22, 0.0))

	var right_arm := Node3D.new()
	right_arm.position = Vector3(0.30, 1.12, 0.0)
	root.add_child(right_arm)
	_ped_mesh(right_arm, _ped_part_meshes.arm, coat_mat, Vector3(0.0, -0.22, 0.0))

	_ped_mesh(root, _ped_part_meshes.head, skin_mat, Vector3(0.0, 1.35, 0.0))
	if rng.randf() < 0.65:
		_ped_mesh(root, _ped_part_meshes.hat, hair_mat, Vector3(0.0, 1.50, 0.0))

	return {
		"node": root,
		"left_leg": left_leg,
		"right_leg": right_leg,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"stride": rng.randf() * TAU,
		"dodge": Vector2.ZERO,
		"hop": 0.0,
		"moving": true,
	}


func _ped_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)


func _update_pedestrians(delta: float, player_pos: Vector3) -> void:
	for ped in pedestrians:
		_place_pedestrian(ped, delta, player_pos)


func _place_pedestrian(ped: Dictionary, delta: float, player_pos: Vector3) -> void:
	var base_2d := Vector2.ZERO
	var dir_2d := Vector2.UP
	var moving := true

	if ped.kind == "crosswalk":
		var a: Vector2 = ped.a
		var b: Vector2 = ped.b
		var total: float = ped.total
		var at_start: bool = ped.dist <= 0.15 and ped.forward_dir > 0.0
		var at_end: bool = ped.dist >= total - 0.15 and ped.forward_dir < 0.0
		var can_walk := signal_state(ped.ix, ped.iz, ped.walk_axis) == SignalColor.GREEN
		if (at_start or at_end) and not can_walk:
			moving = false
		else:
			ped.dist += ped.forward_dir * ped.walk_speed * delta
			if ped.dist >= total:
				ped.dist = total
				ped.forward_dir = -1.0
				moving = false
			elif ped.dist <= 0.0:
				ped.dist = 0.0
				ped.forward_dir = 1.0
				moving = false
		var t := clampf(ped.dist / maxf(total, 0.001), 0.0, 1.0)
		base_2d = a.lerp(b, t)
		dir_2d = ((b - a) * ped.forward_dir).normalized()
	else:
		ped.dist = fposmod(ped.dist + ped.forward_dir * ped.walk_speed * delta, ped.total)
		base_2d = _sample_closed_loop(ped.pts, ped.segs, ped.dist)
		var ahead := _sample_closed_loop(ped.pts, ped.segs, fposmod(ped.dist + ped.forward_dir * 0.8, ped.total))
		var diff := ahead - base_2d
		if diff.length_squared() > 0.0001:
			dir_2d = diff.normalized()

	var p2 := Vector2(player_pos.x, player_pos.z)
	var dodge_vec: Vector2 = ped.dodge
	var away: Vector2 = base_2d + dodge_vec - p2
	var dist_to_player := away.length()
	var target_dodge := Vector2.ZERO
	if dist_to_player < 5.0 and dist_to_player > 0.01:
		target_dodge = away.normalized() * clampf(5.0 - dist_to_player, 0.0, 2.2)
		if float(ped.hop) <= 0.01:
			ped.hop = 1.0
	ped.dodge = dodge_vec.lerp(target_dodge, 1.0 - exp(-9.0 * delta)) if delta > 0.0 else Vector2.ZERO
	if float(ped.hop) > 0.0 and delta > 0.0:
		ped.hop = maxf(0.0, float(ped.hop) - delta * 2.8)

	var final_2d: Vector2 = base_2d + (ped.dodge as Vector2)
	var ped_dist: float = ped.dist
	var ped_total: float = ped.total
	var on_road := String(ped.kind) == "crosswalk" and ped_dist > 1.8 and ped_dist < ped_total - 1.8
	var ground_y := 0.02 if on_road else 0.09
	var hop_y := sin(float(ped.hop) * PI) * 0.34
	var node: Node3D = ped.node
	node.position = Vector3(final_2d.x, ground_y + hop_y, final_2d.y)
	node.rotation.y = atan2(-dir_2d.x, -dir_2d.y)
	ped.moving = moving

	if moving:
		ped.stride += delta * ped.walk_speed * 4.4
		var swing := sin(ped.stride) * 0.55
		ped.left_leg.rotation.x = swing
		ped.right_leg.rotation.x = -swing
		ped.left_arm.rotation.x = -swing * 0.65
		ped.right_arm.rotation.x = swing * 0.65
	else:
		ped.left_leg.rotation.x = 0.0
		ped.right_leg.rotation.x = 0.0
		ped.left_arm.rotation.x = 0.0
		ped.right_arm.rotation.x = 0.0


func _build_elevated_train() -> void:
	train_root = Node3D.new()
	train_root.name = "ElevatedMetroTrain"
	train_root.position = Vector3(_train_x, Layout.VIADUCT_Y + 0.72, Layout.VIADUCT_Z)
	add_child(train_root)

	var silver := _simple_mat(Color("e6ecec"), 0.42, 0.18)
	var teal_stripe := _simple_mat(Color("24847e"), 0.45, 0.1)
	var win_glow := _simple_mat(Color("ffe8b0"), 0.25, 0.0, Color("ffe29c"), 0.85)
	for car_i in range(4):
		var x := (float(car_i) - 1.5) * 14.8
		_v_box(train_root, Vector3(13.8, 3.1, 3.1), Vector3(x, 1.85, 0.0), silver)
		_v_box(train_root, Vector3(13.9, 0.75, 3.16), Vector3(x, 1.15, 0.0), teal_stripe)
		_v_box(train_root, Vector3(12.2, 0.92, 3.18), Vector3(x, 2.25, 0.0), win_glow)
		_v_box(train_root, Vector3(13.2, 0.35, 2.4), Vector3(x, 3.55, 0.0), _trim_mat)
		_v_box(train_root, Vector3(11.6, 0.50, 2.3), Vector3(x, 0.35, 0.0), _trim_mat)
	for end_s: float in [-1.0, 1.0]:
		var ex := end_s * 29.2
		_v_box(train_root, Vector3(0.14, 0.45, 2.2), Vector3(ex, 1.1, 0.0), _headlight_mat if end_s > 0.0 else _brake_mat)


func _update_train(delta: float) -> void:
	if train_root == null:
		return
	if _train_dwell > 0.0:
		_train_dwell -= delta
		return
	var prev_x := _train_x
	_train_x += _train_dir * 22.0 * delta
	if (prev_x < 0.0 and _train_x >= 0.0) or (prev_x > 0.0 and _train_x <= 0.0):
		_train_x = 0.0
		_train_dwell = 2.4
	if _train_x > 225.0:
		_train_x = 225.0
		_train_dir = -1.0
		_train_dwell = 1.2
	elif _train_x < -225.0:
		_train_x = -225.0
		_train_dir = 1.0
		_train_dwell = 1.2
	train_root.position.x = _train_x
