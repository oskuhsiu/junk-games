extends "res://scripts/road_trial.gd"

const CENTER := Vector3(224, 4, -16)
const HALF := Vector2(31, 25)
const STATIONS := [Vector3(-15, 0, -12), Vector3(5, 0, -12), Vector3(15, 0, 6), Vector3(-15, 0, 12)]

var remaining := 90.0
var perimeter := Curve3D.new()
var action_label := ""
var _pennant: Node3D
var _beacons: Array[MeshInstance3D] = []


func setup(vehicle_id: String, _course: RacingTrack, _car: ArcadeCar) -> void:
	var route: Array = ROUTES[vehicle_id]
	title = route[0]
	brief = route[2]
	record_section = "road_trial/%s/%s" % [vehicle_id, route[3]]
	_objectives.assign(["Collect the orange flag below 5 km/h", "Carry the flag through Gate 1", "Carry the flag through Gate 2", "Stop on BASE and deliver the flag"])
	var pad := Parts.block(self, CENTER - Vector3.UP * 0.25, Vector3(HALF.x * 2, 0.5, HALF.y * 2), Color("55666b"))
	pad.create_trimesh_collision()
	for side: float in [-1, 1]:
		Parts.block(self, CENTER + Vector3(side * HALF.x, 0.7, 0), Vector3(0.6, 1.4, HALF.y * 2), TEAL).create_trimesh_collision()
		Parts.block(self, CENTER + Vector3(0, 0.7, side * HALF.y), Vector3(HALF.x * 2, 1.4, 0.6), TEAL).create_trimesh_collision()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		perimeter.add_point(CENTER + Vector3(corner.x * HALF.x, 0, corner.y * HALF.y))
	perimeter.closed = true
	for index in STATIONS.size():
		var marker := Node3D.new()
		add_child(marker)
		marker.position = CENTER + STATIONS[index]
		_markers.append(marker)
		if index == 1 or index == 2:
			marker.basis = Basis.looking_at(Vector3.RIGHT if index == 1 else Vector3.BACK)
			for side: float in [-1, 1]:
				Parts.block(marker, Vector3(side * 4.2, 1.6, 0), Vector3(0.32, 3.2, 0.4), PAINT)
			var beam := Parts.block(marker, Vector3(0, 3.25, 0), Vector3(8.72, 0.65, 0.4), TEAL)
			_sign(beam, str(index), Vector3(0, 0, 0.24))
		else:
			Parts.block(marker, Vector3(0, 0.02, 0), Vector3(8, 0.04, 8), CORAL if index == 0 else TEAL)
			var board := Parts.block(marker, Vector3(-4.3, 1.8, 0), Vector3(3.0, 1.2, 0.2), TEAL)
			_sign(board, "FLAG" if index == 0 else "BASE", Vector3(0, 0, 0.12))
		var beacon := Parts.cylinder(marker, Vector3(-4.4, 3.8, 0), 0.42, 0.8, CORAL, 12)
		beacon.visible = index == 0
		_beacons.append(beacon)
	_pennant = Node3D.new()
	add_child(_pennant)
	_pennant.position = _markers[0].position
	Parts.cylinder(_pennant, Vector3.UP * 1.15, 0.07, 2.3, PAINT, 8)
	Parts.block(_pennant, Vector3(0.55, 1.95, 0), Vector3(1.1, 0.62, 0.07), CORAL)
	spawn = Transform3D(Basis.IDENTITY, _markers[3].position + Vector3.UP * 0.75)
	_previous_position = spawn.origin
	detail = "90 s remaining"


func _sign(board: Node3D, caption: String, offset: Vector3) -> void:
	var signboard := Label3D.new()
	signboard.text = caption
	signboard.font_size = 80
	signboard.pixel_size = 0.01
	signboard.double_sided = true
	board.add_child(signboard)
	signboard.position = offset


func advance(car: ArcadeCar, _controls: MotionControls) -> void:
	if completed:
		return
	remaining = maxf(0.0, remaining - get_physics_process_delta_time())
	detail = "%d s remaining" % ceili(remaining)
	if remaining <= 0.00001:
		failure = "Time expired."
		return
	var marker := _markers[stage]
	var local := marker.to_local(car.position)
	var close := absf(local.x) < 4 and absf(local.z) < 4
	if stage == 0 and close and car.speed_kph < 5:
		_next()
	elif stage == 1 or stage == 2:
		var previous := marker.to_local(_previous_position)
		if previous.z > 0 and local.z <= 0:
			var crossing := previous.lerp(local, previous.z / (previous.z - local.z))
			if absf(crossing.x) < 4:
				_next()
	if stage > 0:
		_pennant.global_transform = car.global_transform.translated_local(Vector3(0.45, 0.8, 1.0))
	for index in _beacons.size():
		_beacons[index].visible = index == stage
	action_label = "DELIVER FLAG" if stage == 3 else ""
	_previous_position = car.position


func deliver(car: ArcadeCar) -> void:
	if stage != 3 or completed or remaining <= 0 or car.speed_kph >= 2:
		return
	var local := _markers[3].to_local(car.position)
	if absf(local.x) >= 4 or absf(local.z) >= 4:
		return
	measurements.remaining_seconds = remaining
	summary = "%.1f s remaining" % remaining
	_next()
