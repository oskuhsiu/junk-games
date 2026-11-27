extends Node3D

const Parts = preload("res://assets/cars/rally_bodywork.gd")
const Backcountry = preload("res://scripts/backcountry_drive.gd")
const Ridge = preload("res://scripts/alder_ridge.gd")
const GATE_WIDTH := 4.3
const PARK := Rect2(-3.25, -5.0, 6.5, 10.0)
const INK := Color("214e50")
const PAINT := Color("fff1b9")
const FLAG := Color("eb7745")

var title := "Alder Ridge Ascent"
var route_id := "alder_ridge_ascent_v1"
var spawn: Transform3D
var gates: Array[Transform3D] = []
var bay: Transform3D
var stage := 0
var hold := 0.0
var countdown := 3.0
var sector_times: Array[float] = []
var _time_sectors := true
var _footprint := PackedVector3Array()


func setup(area: Node3D, car: ArcadeCar) -> void:
	var path: Array = Ridge.PAVED + Ridge.TURNOUT.slice(1)
	var indices: Array = Ridge.ASCENT_GATES
	var offsets := {}
	if area is Backcountry:
		title = "Pine Meadow Orienteering"
		route_id = "pine_meadow_v1"
		_time_sectors = false
		path = Backcountry.PINE_MEADOW
		offsets = Backcountry.MEADOW_FLAGS
		indices = offsets.keys()
	spawn = _frame(area, path[0], path[1] - path[0])
	spawn.origin.y += 0.76
	car.reset_to(spawn)
	_footprint = car.hull_footprint()
	var inverse := car.global_transform.affine_inverse()
	for part: MeshInstance3D in car.model.find_children("*", "MeshInstance3D", true, false):
		if not part.visible or part.mesh == null:
			continue
		var bounds := part.get_aabb()
		var pose := inverse * part.global_transform
		for corner in 8:
			_footprint.append(pose * bounds.get_endpoint(corner))
	for index: int in indices:
		var gate := _frame(area, path[index], path[index + 1] - path[index - 1])
		if offsets.has(index):
			gate.origin += gate.basis.x * float(offsets[index])
			gate.origin.y = area.ground_height(Vector2(gate.origin.x, gate.origin.z))
		gates.append(gate)
		for side: float in [-1.0, 1.0]:
			var foot := gate * Vector3(side * GATE_WIDTH, 0, 0)
			foot.y = area.ground_height(Vector2(foot.x, foot.z))
			Parts.cylinder(self, foot + Vector3.UP * 0.93, 0.12, 1.86, INK, 10)
			var flag := Parts.block(self, foot + Vector3.UP * 2.25, Vector3(1.30, 1.12, 0.12), FLAG)
			flag.basis = gate.basis
			var number := Label3D.new()
			number.text = str(gates.size())
			number.font = Ridge.SIGN_FONT
			number.font_size = 72
			number.pixel_size = 0.012
			number.modulate = INK
			number.outline_size = 0
			number.position.z = 0.075
			flag.add_child(number)
	bay = _frame(area, path[-1], path[-1] - path[-2])
	var corners := [PARK.position, Vector2(PARK.end.x, PARK.position.y), PARK.end, Vector2(PARK.position.x, PARK.end.y)]
	for index in corners.size():
		var a: Vector2 = corners[index]
		var b: Vector2 = corners[(index + 1) % corners.size()]
		for segment in 4:
			var start := a.lerp(b, segment / 4.0)
			var end := a.lerp(b, (segment + 1) / 4.0)
			var p := bay * Vector3(start.x, 0, start.y)
			var q := bay * Vector3(end.x, 0, end.y)
			p.y = area.ground_height(Vector2(p.x, p.z)) + 0.10
			q.y = area.ground_height(Vector2(q.x, q.z)) + 0.10
			var stripe := Parts.block(self, (p + q) * 0.5, Vector3(0.18, 0.07, p.distance_to(q)), PAINT)
			stripe.basis = Basis.looking_at(q - p)


func _frame(area: Node3D, point: Vector2, direction: Vector2) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(direction.x, 0, direction.y)), Vector3(point.x, area.ground_height(point), point.y))


func target() -> Vector3:
	return gates[stage].origin if stage < gates.size() else bay.origin


func advance(delta: float, elapsed: float, car: ArcadeCar, previous: Vector3) -> bool:
	if stage < gates.size():
		var inverse := gates[stage].affine_inverse()
		var current := inverse * car.global_position
		var last := inverse * previous
		if last.z > 0.0 and current.z <= 0.0 and not car.reverse_gear and car.global_basis.z.dot(gates[stage].basis.z) > 0.0:
			var crossing := last.lerp(current, last.z / (last.z - current.z))
			if absf(crossing.x) <= GATE_WIDTH and absf(crossing.y) < 2.5:
				stage += 1
				if _time_sectors and stage <= 2:
					sector_times.append(elapsed if sector_times.is_empty() else elapsed - sector_times[0])
		return false
	var bounds := ArcadeCar.footprint_bounds(_footprint, bay.affine_inverse() * car.global_transform)
	if car.grounded and car.speed_kph < 2.0 and PARK.encloses(bounds):
		hold += delta
	else:
		hold = 0.0
	return hold >= 1.0
