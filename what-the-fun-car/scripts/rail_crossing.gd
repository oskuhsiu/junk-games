extends Node3D

signal bell

const Parts := preload("res://assets/cars/rally_bodywork.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const OFFSET := 163.0
const WARNING_SECONDS := 4.5
const PASS_SECONDS := 4.8
const CREAM := Color("fff2cb")
const INK := Color("273c40")
const RED := Color("cc342b")

enum Phase { APPROACH, WARNING, PASSING, CLEAR }

var phase := Phase.APPROACH
var elapsed := 0.0
var _zone := Area3D.new()
var _barrier := StaticBody3D.new()
var _arms: Array[Node3D] = []
var _lamps: Array[StandardMaterial3D] = []
var _train := Stock.new()


func setup(track: RacingTrack) -> void:
	transform = track.sample_transform(OFFSET)
	var deck := Parts.block(self, Vector3(0, -0.19, 0), Vector3(53, 0.36, 3.8), Color("887e69"))
	for x in range(-26, 27):
		Parts.block(deck, Vector3(x, 0.201, 0), Vector3(0.21, 0.042, 2.35), Color("796954"))
	for z: float in [-0.82, 0.82]:
		Parts.block(self, Vector3(0, 0.048, z), Vector3(53, 0.04, 0.09), Color("a3b2b4"))
	for index in 2:
		var lamp := Parts.material(Color("501f21"))
		lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lamps.append(lamp)
	for side: float in [1.0, -1.0]:
		var post := Node3D.new()
		add_child(post)
		post.position = Vector3(side * 8.1, 0, side * 4.5)
		post.rotation.y = 0.0 if side > 0 else PI
		Parts.block(post, Vector3(0, 2.2, 0), Vector3(0.24, 4.4, 0.24), INK)
		for slope: float in [-1.0, 1.0]:
			Parts.block(post, Vector3(0, 4.05, 0), Vector3(2.25, 0.3, 0.17), CREAM).rotation.z = slope * 0.52
		Parts.block(post, Vector3(0, 3.18, 0), Vector3(2.02, 0.82, 0.29), INK)
		for index in 2:
			var lens := Parts.cylinder(post, Vector3(index - 0.5, 3.18, 0.2), 0.31, 0.13, RED, 16)
			lens.rotation.x = PI * 0.5
			lens.material_override = _lamps[index]
		Parts.block(post, Vector3(-16.2, 0.65, 0), Vector3(0.46, 1.3, 0.5), INK)
		for half in 2:
			var hinge := Node3D.new()
			post.add_child(hinge)
			hinge.position = Vector3(-half * 16.2, 1.17, 0)
			hinge.rotation.y = half * PI
			var arm := Node3D.new()
			hinge.add_child(arm)
			for stripe in 6:
				Parts.block(arm, Vector3(-(stripe + 0.5) * 1.35, 0, 0), Vector3(1.35, 0.22, 0.18), CREAM if stripe % 2 == 0 else RED)
			arm.rotation.z = -PI * 0.48
			_arms.append(arm)
		Parts.block(self, Vector3(0, 0.05, side * 6.5), Vector3(14, 0.035, 0.36), CREAM)
	_barrier.collision_layer = 0
	add_child(_barrier)
	for side: float in [1.0, -1.0]:
		var gate_shape := CollisionShape3D.new()
		var gate_box := BoxShape3D.new()
		gate_box.size = Vector3(17.4, 3.0, 0.45)
		gate_shape.shape = gate_box
		gate_shape.position = Vector3(0, 1.45, side * 4.5)
		_barrier.add_child(gate_shape)
	_zone.collision_layer = 0
	add_child(_zone)
	var zone_shape := CollisionShape3D.new()
	var zone_box := BoxShape3D.new()
	zone_box.size = Vector3(19.0, 8.0, 12.5)
	zone_shape.shape = zone_box
	zone_shape.position.y = 2.0
	_zone.add_child(zone_shape)
	add_child(_train)
	_train.build_locomotive()
	_train.rotation.y = -PI * 0.5
	_train.position = Vector3(-22.0, 0.09, 0)
	_train.hide()


func advance(delta: float, progress: float, car: ArcadeCar) -> void:
	if phase == Phase.CLEAR:
		return
	if phase == Phase.APPROACH:
		if progress < OFFSET - 143.0 or progress > OFFSET:
			return
		phase = Phase.WARNING
		bell.emit()
	var last_beat := floori(elapsed / 0.72)
	elapsed += delta
	if floori(elapsed / 0.72) != last_beat:
		bell.emit()
	for index in 2:
		_lamps[index].albedo_color = Color("ff3e27") if floori(elapsed / 0.36) % 2 == index else Color("582122")
	if phase == Phase.WARNING:
		if elapsed < WARNING_SECONDS or _zone.overlaps_body(car):
			return
		phase = Phase.PASSING
		elapsed = 0.0
		_barrier.collision_layer = 1
		_train.show()
	if phase == Phase.PASSING:
		_train.position.x = lerpf(-22.0, 22.0, clampf((elapsed - 0.5) / 3.6, 0.0, 1.0))
		_train.set_wheel_angle(-(_train.position.x + 22.0) / Stock.WHEEL_RADIUS)
		var lowered := minf(smoothstep(0.0, 0.46, elapsed), 1.0 - smoothstep(4.12, PASS_SECONDS, elapsed))
		for arm in _arms:
			arm.rotation.z = lerpf(-PI * 0.48, 0.0, lowered)
		if elapsed >= PASS_SECONDS:
			phase = Phase.CLEAR
			_barrier.collision_layer = 0
			_train.hide()
			for lamp in _lamps:
				lamp.albedo_color = Color("501f21")
