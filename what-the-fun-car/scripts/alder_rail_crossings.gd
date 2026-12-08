class_name AlderRailCrossings
extends Node3D

enum Phase { OPEN, WARNING, CLOSED, REOPENING }

const CREAM := Color("f5eed9")
const INK := Color("263137")
const RED := Color("cf4235")
const AMBER := Color("e3b754")
const RATE := 22050
const RAISED_ANGLE := -PI * 0.46
const STOP_OFFSET := 11.2
const ROAD_HALF_WIDTH := 3.8
const ROAD_TOP := -0.185
const DECK_TOP := -0.05

var crossings: Array[Dictionary] = []
var clock := 0.0
var listener_position := Vector3.INF
var enclosure := 0.0
var _active := true
var _bell: AudioStreamPlayer
var _arms: Array[Node3D] = []
var _geometry: Dictionary[int, Dictionary] = {}
var _primitives: Dictionary[int, Array] = {}
var _material: StandardMaterial3D


func build(network: RefCounted, road_mode := false, connected_roads: Array[String] = []) -> void:
	assert(crossings.is_empty())
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.82
	for definition in network.crossings:
		var frame: Transform3D = network.edge_frame(definition.edge, definition.distance_m)
		var crossing := Node3D.new()
		crossing.name = definition.id.to_pascal_case()
		add_child(crossing)
		crossing.transform = frame
		var state := {"id": definition.id, "definition": definition, "phase": Phase.OPEN, "arm_fraction": 0.0, "world_position": frame.origin, "vehicles": [], "lamps": [], "arms": [], "root": crossing, "clock": 0.0}
		_build_road(crossing, definition)
		if road_mode and definition.id not in connected_roads:
			_build_road_collision(crossing, definition.road_length)
		for index in 2:
			var lamp := StandardMaterial3D.new()
			lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lamp.albedo_color = Color("4a1c1e")
			lamp.emission_enabled = true
			lamp.emission = Color("ff3222")
			lamp.emission_energy_multiplier = 0.0
			state.lamps.append(lamp)
		for side: float in [-1.0, 1.0]:
			_build_gate(crossing, state, side)
		if definition.has_traffic and not road_mode:
			for index in 2:
				_build_vehicle(crossing, state, index, definition.road_length)
		_flush(crossing)
		crossings.append(state)
	_bell = AudioStreamPlayer.new()
	_bell.name = "CrossingBells"
	_bell.bus = &"Master"
	_bell.stream = _render_bell()
	_bell.volume_db = -80.0
	add_child(_bell)
	_primitives.clear()
	reset(network)


func _build_road(parent: Node3D, definition) -> void:
	var gravel: bool = definition.style == "rural"
	var road: Color = Color("9a8b70") if gravel else Color("62686a")
	_box(parent, road.lightened(0.12), Vector3(0, -0.285, 0), Vector3(definition.road_length, 0.10, 9.3))
	_box(parent, road, Vector3(0, ROAD_TOP - 0.035, 0), Vector3(definition.road_length, 0.07, ROAD_HALF_WIDTH * 2.0))
	for stripe in range(-floori(definition.road_length / 14.0), floori(definition.road_length / 14.0) + 1):
		var along := stripe * 7.0
		if absf(along) > 11.0:
			_box(parent, CREAM, Vector3(along, -0.178, 0), Vector3(3.0, 0.014, 0.12))
	for side: float in [-1.0, 1.0]:
		_box(parent, CREAM, Vector3(side * 8.2, -0.172, -side * 1.9), Vector3(0.38, 0.016, 3.55))
		_box(parent, CREAM.darkened(0.08), Vector3(0, -0.177, side * 3.45), Vector3(definition.road_length, 0.013, 0.10))
		for offset: float in [-0.65, 0.0, 0.65]:
			_box(parent, Color("85765f"), Vector3(side * 1.9, -0.13, offset * 3.7), Vector3(1.0, 0.11, 2.15))
	for index in 23:
		var z := -3.6 + index * 0.32
		_box(parent, Color("8b7c64") if index % 3 else Color("a3957b"), Vector3(0, DECK_TOP - 0.042, z), Vector3(1.27, 0.084, 0.28))
		for side: float in [-1.0, 1.0]:
			_box(parent, Color("a99f86"), Vector3(side * 1.18, DECK_TOP - 0.042, z), Vector3(0.50, 0.084, 0.28))
	for side: float in [-1.0, 1.0]:
		_box(parent, Color("919e9d"), Vector3(side * 0.61, -0.066, 0), Vector3(0.045, 0.035, 7.6))


func _build_road_collision(parent: Node3D, length: float) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(road_collision_faces(length))
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.name = "RoadDeck"
	body.add_to_group(&"driving_terrain")
	body.add_child(collider)
	parent.add_child(body)


static func road_collision_faces(length: float) -> PackedVector3Array:
	var profile := PackedVector2Array([Vector2(-length * 0.5, ROAD_TOP)])
	for metres in range(-10, 11):
		var grade := smoothstep(1.5, 10.0, absf(metres))
		profile.append(Vector2(metres, lerpf(DECK_TOP, ROAD_TOP, grade)))
	profile.append(Vector2(length * 0.5, ROAD_TOP))
	var faces := PackedVector3Array()
	for index in range(1, profile.size()):
		var start := profile[index - 1]
		var end := profile[index]
		var a := Vector3(start.x, start.y, -ROAD_HALF_WIDTH)
		var b := Vector3(end.x, end.y, -ROAD_HALF_WIDTH)
		var c := Vector3(end.x, end.y, ROAD_HALF_WIDTH)
		var d := Vector3(start.x, start.y, ROAD_HALF_WIDTH)
		faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
	return faces


func _build_gate(parent: Node3D, state: Dictionary, side: float) -> void:
	var center := Vector3(side * 3.8, -0.22, -side * 4.3)
	_box(parent, Color("ada897"), center + Vector3(0, 0.14, 0), Vector3(1.0, 0.28, 1.0))
	_box(parent, INK, center + Vector3(0, 2.2, 0), Vector3(0.24, 4.4, 0.24))
	for stripe in 9:
		_box(parent, AMBER if stripe % 2 == 0 else INK, center + Vector3(0, 0.48 + stripe * 0.38, 0), Vector3(0.255, 0.28, 0.255))
	for slope: float in [-1.0, 1.0]:
		_box(parent, CREAM, center + Vector3(0, 4.16, 0), Vector3(0.14, 0.25, 2.45), Basis(Vector3.RIGHT, slope * 0.58))
	_box(parent, INK, center + Vector3(side * 0.12, 3.20, 0), Vector3(0.30, 0.76, 2.05))
	for index in 2:
		var light := MeshInstance3D.new()
		var lens := CylinderMesh.new()
		lens.top_radius = 0.255
		lens.bottom_radius = 0.255
		lens.height = 0.09
		lens.radial_segments = 12
		light.mesh = lens
		light.material_override = state.lamps[index]
		light.position = center + Vector3(side * 0.32, 3.20, index - 0.5)
		light.rotation.z = PI * 0.5
		parent.add_child(light)
		_box(parent, INK, center + Vector3(side * 0.41, 3.48, index - 0.5), Vector3(0.44, 0.07, 0.62))
	_box(parent, Color("c1c3b5"), center + Vector3(0, 0.71, 0), Vector3(0.68, 1.15, 0.63))
	_box(parent, INK, center + Vector3(side * 0.35, 0.70, 0), Vector3(0.035, 0.64, 0.41))
	var hinge := Node3D.new()
	hinge.name = "BoomHinge"
	hinge.position = center + Vector3(0, 1.24, 0)
	hinge.rotation.y = side * PI * 0.5
	parent.add_child(hinge)
	var arm := Node3D.new()
	arm.name = "StripedBoom"
	hinge.add_child(arm)
	for stripe in 12:
		_box(arm, CREAM if stripe % 2 == 0 else RED, Vector3(-(stripe + 0.5) * 0.68, 0, 0), Vector3(0.68, 0.18, 0.13))
	for index in 3:
		_box(arm, RED, Vector3(-1.7 - index * 2.3, 0.12, 0), Vector3(0.22, 0.08, 0.17))
	_flush(arm)
	arm.rotation.z = RAISED_ANGLE
	state.arms.append(arm)
	_arms.append(arm)


func _build_vehicle(parent: Node3D, state: Dictionary, index: int, road_length: float) -> void:
	var vehicle := Node3D.new()
	vehicle.name = "RoadVehicle%d" % index
	parent.add_child(vehicle)
	var palette := [Color("c45a43"), Color("548d98"), Color("e2bc5f"), Color("7a9290")]
	var tint: Color = palette[(crossings.size() + index) % palette.size()]
	var van := (crossings.size() + index) % 3 == 0
	_box(vehicle, INK, Vector3(0, 0.38, 0), Vector3(1.74, 0.32, 4.05))
	_box(vehicle, tint, Vector3(0, 0.78, 0), Vector3(1.82, 0.62, 4.16))
	_box(vehicle, tint.lightened(0.1), Vector3(0, 1.28 if van else 1.17, 0.1), Vector3(1.66, 0.84 if van else 0.64, 2.62 if van else 2.18))
	_box(vehicle, Color("354b54"), Vector3(0, 1.29, -1.04 if van else -0.94), Vector3(1.49, 0.50, 0.025), Basis(Vector3.RIGHT, -0.17))
	_box(vehicle, Color("3d5660"), Vector3(0, 1.28, 1.14), Vector3(1.47, 0.47, 0.025))
	for side: float in [-1.0, 1.0]:
		_box(vehicle, Color("3d5660"), Vector3(side * 0.84, 1.30, 0.04), Vector3(0.025, 0.45, 1.88))
		_box(vehicle, tint, Vector3(side * 0.858, 1.28, 0.12), Vector3(0.035, 0.60, 0.10))
		_box(vehicle, CREAM, Vector3(side * 0.58, 0.81, -2.09), Vector3(0.43, 0.22, 0.025))
		_box(vehicle, RED, Vector3(side * 0.63, 0.82, 2.09), Vector3(0.29, 0.23, 0.025))
		for along: float in [-1.30, 1.30]:
			_box(vehicle, Color("292c2b"), Vector3(side * 0.84, 0.36, along), Vector3(0.21, 0.64, 0.64))
			_box(vehicle, Color("bfc4bc"), Vector3(side * 0.96, 0.36, along), Vector3(0.035, 0.31, 0.31))
	_box(vehicle, CREAM, Vector3(0, 0.56, 2.112), Vector3(0.42, 0.13, 0.018))
	_flush(vehicle)
	var direction := 1.0 if index == 0 else -1.0
	var offset := -direction * road_length * (0.38 if index == 0 else 0.46)
	vehicle.rotation.y = -direction * PI * 0.5
	vehicle.position = Vector3(offset, -0.18, direction * 1.85)
	state.vehicles.append({"node": vehicle, "road_offset": offset, "initial_offset": offset, "direction": direction, "speed": 0.0, "cruise_speed": 8.6 + fposmod(crossings.size() * 0.7 + index * 1.3, 2.3), "committed": false})


func update_crossings(delta: float, network: RefCounted, speed_mps: float, reverse: bool, active: bool) -> void:
	set_active(active)
	if not _active:
		return
	clock += delta
	var trigger_dist := maxf(145.0, absf(speed_mps) * 6.5)
	for state in crossings:
		var definition = state.definition
		var triggered: bool = network.crossing_ahead_distance(definition.edge, definition.distance_m, reverse, trigger_dist) <= trigger_dist or network.consist_distance_to(definition.edge, definition.distance_m) <= 32.0
		if triggered:
			if state.phase == Phase.OPEN or state.phase == Phase.REOPENING:
				state.phase = Phase.WARNING
		elif state.phase == Phase.WARNING or state.phase == Phase.CLOSED:
			state.phase = Phase.REOPENING
		if state.phase == Phase.WARNING:
			state.arm_fraction = move_toward(state.arm_fraction, 1.0, delta / 1.35)
			if state.arm_fraction >= 1.0:
				state.phase = Phase.CLOSED
		elif state.phase == Phase.REOPENING:
			state.arm_fraction = move_toward(state.arm_fraction, 0.0, delta / 1.15)
			if state.arm_fraction <= 0.0:
				state.phase = Phase.OPEN
		state.clock += delta
		_apply_signals(state)
		_update_traffic(state, delta)
	_update_bell(delta, network)


func _apply_signals(state: Dictionary) -> void:
	var fraction: float = state.arm_fraction
	var angle := lerpf(RAISED_ANGLE, 0.0, smoothstep(0.0, 1.0, fraction))
	for arm: Node3D in state.arms:
		if not is_equal_approx(arm.rotation.z, angle):
			arm.rotation.z = angle
	var warning: bool = state.phase == Phase.WARNING or state.phase == Phase.CLOSED or (state.phase == Phase.REOPENING and fraction > 0.5)
	for index in 2:
		var illuminated: bool = warning and floori(state.clock / 0.36) % 2 == index
		var lamp: StandardMaterial3D = state.lamps[index]
		var energy := 1.5 if illuminated else 0.0
		if lamp.emission_energy_multiplier != energy:
			lamp.albedo_color = Color("ff3222") if illuminated else Color("4a1c1e")
			lamp.emission_energy_multiplier = energy


func _update_traffic(state: Dictionary, delta: float) -> void:
	var road_length: float = state.definition.road_length
	var end := road_length * 0.5 + 3.0
	for vehicle: Dictionary in state.vehicles:
		var direction: float = vehicle.direction
		var progress: float = vehicle.road_offset * direction
		if progress > -STOP_OFFSET + 0.01:
			vehicle.committed = true
		var waiting: bool = state.phase != Phase.OPEN and not vehicle.committed
		var target: float = vehicle.cruise_speed
		if waiting:
			var gap := maxf(-STOP_OFFSET - progress, 0.0)
			target = minf(target, sqrt(2.0 * 4.5 * gap))
		vehicle.speed = move_toward(vehicle.speed, target, (4.5 if waiting else 3.0) * delta)
		var movement: float = vehicle.speed * delta
		if waiting and progress + movement >= -STOP_OFFSET:
			vehicle.road_offset = -direction * STOP_OFFSET
			vehicle.speed = 0.0
		else:
			vehicle.road_offset += direction * movement
		if vehicle.road_offset * direction > end:
			vehicle.road_offset = -direction * end
			vehicle.committed = false
		vehicle.node.position.x = vehicle.road_offset


func _update_bell(delta: float, network: RefCounted) -> void:
	var listener: Vector3 = network.pose_at().origin if listener_position == Vector3.INF else listener_position
	var nearest := INF
	for state in crossings:
		if state.phase == Phase.WARNING or state.phase == Phase.CLOSED:
			nearest = minf(nearest, listener.distance_to(state.world_position))
	if nearest > 240.0:
		_bell.stop()
		_bell.volume_db = -80.0
		return
	var target := lerpf(-10.0, -52.0, nearest / 240.0) - 28.0 * enclosure
	_bell.volume_db = move_toward(_bell.volume_db, target, delta * 95.0)
	if not _bell.playing:
		_bell.play()


func set_active(active: bool) -> void:
	if _active == active:
		return
	_active = active
	if _bell != null:
		_bell.stream_paused = not active


func reset(network: RefCounted) -> void:
	clock = 0.0
	_bell.stop()
	_bell.volume_db = -80.0
	for state in crossings:
		state.phase = Phase.OPEN
		state.arm_fraction = 0.0
		state.clock = 0.0
		for vehicle: Dictionary in state.vehicles:
			vehicle.road_offset = vehicle.initial_offset
			vehicle.node.position.x = vehicle.road_offset
			vehicle.speed = 0.0
			vehicle.committed = false
		_apply_signals(state)
	update_crossings(0.0, network, 0.0, false, _active)


func _box(parent: Node3D, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	if not _primitives.has(0):
		_primitives[0] = BoxMesh.new().get_mesh_arrays()
	var id := parent.get_instance_id()
	if not _geometry.has(id):
		_geometry[id] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var cell: Dictionary = _geometry[id]
	var vertices: PackedVector3Array = cell.v
	var normals: PackedVector3Array = cell.n
	var colors: PackedColorArray = cell.c
	var indices: PackedInt32Array = cell.i
	var source: Array = _primitives[0]
	var input_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var input_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var input_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var offset := vertices.size()
	var transform := Transform3D(orientation * Basis.from_scale(size), center)
	for index in input_vertices.size():
		vertices.append(transform * input_vertices[index])
		normals.append(orientation * input_normals[index])
		colors.append(tint)
	for index in input_indices:
		indices.append(offset + index)
	cell.v = vertices
	cell.n = normals
	cell.c = colors
	cell.i = indices


func _flush(parent: Node3D) -> void:
	var id := parent.get_instance_id()
	var cell: Dictionary = _geometry[id]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = cell.v
	arrays[Mesh.ARRAY_NORMAL] = cell.n
	arrays[Mesh.ARRAY_COLOR] = cell.c
	arrays[Mesh.ARRAY_INDEX] = cell.i
	var instance := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	instance.mesh = mesh
	instance.material_override = _material
	parent.add_child(instance)
	_geometry.erase(id)


static func _render_bell() -> AudioStreamWAV:
	var count := roundi(0.68 * RATE)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	for index in count:
		var time := float(index) / RATE
		var attack := minf(time / 0.002, 1.0)
		var fundamental := sin(TAU * 842.0 * time) * exp(-time * 6.8)
		var overtone := sin(TAU * 2184.0 * time) * exp(-time * 11.5) * 0.42
		var shimmer := sin(TAU * 3793.0 * time) * exp(-time * 24.0) * 0.12
		var seam := minf((0.68 - time) / 0.02, 1.0)
		samples.encode_s16(index * 2, roundi((fundamental + overtone + shimmer) * attack * seam * 17000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


func _exit_tree() -> void:
	if _bell != null:
		_bell.stop()
		_bell.stream = null
