extends RefCounted

const Actors = preload("res://scripts/metro_city_actors.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const CAMERA_IDS := [
	"core_w_n", "fin_e_n", "mid_e", "transit_w", "transit_arts",
	"west_civic_inner", "north_terminal_inner", "east_mid_inner", "south_financial_inner",
]
const NOTICE_DISTANCE := 60.0
const GRACE := 2.0
const FINE := 2
const POST_DELAY := 20.0
const PHASE_ENDS := [Actors.GREEN_SECONDS, Actors.GREEN_SECONDS + Actors.AMBER_SECONDS, Actors.CYCLE_SECONDS]

enum Crossing { APPROACH, RED_BUFFER, PASSED }

var location := ""
var approach: Dictionary
var camera: bool:
	get:
		return location in CAMERA_IDS
var color := -1
var seconds := 0
var waiting := false
var _intersection: Dictionary
var _stage := Crossing.APPROACH
var _front_z := 0.0
var _last_front := Vector2.INF
var _last_clock := 0.0
var _push_seconds := 0.0


func _init(car: ArcadeCar) -> void:
	for shape in car.get_children():
		if shape is CollisionShape3D:
			if shape.shape is BoxShape3D:
				_front_z = minf(_front_z, shape.position.z - shape.shape.size.z * 0.5)
			elif shape.shape is ConvexPolygonShape3D:
				for vertex: Vector3 in shape.shape.points:
					_front_z = minf(_front_z, (shape.transform * vertex).z)


func front_position(car: ArcadeCar) -> Vector2:
	var point := car.to_global(Vector3(0.0, 0.0, _front_z))
	return Vector2(point.x, point.z)


func reset_approach() -> void:
	location = ""
	approach = {}
	_intersection = {}
	_last_front = Vector2.INF
	_push_seconds = 0.0
	_stage = Crossing.APPROACH
	color = -1
	waiting = false


func defer_after_push() -> void:
	_push_seconds = 1.0


func advance(car: ArcadeCar, actors: Actors, delta: float, siren_on: bool) -> bool:
	var front := front_position(car)
	var heading := -Vector2(car.global_basis.z.x, car.global_basis.z.z).normalized()
	if _last_front.is_finite() and front.distance_to(_last_front) > car.linear_velocity.length() * delta + 1.0:
		reset_approach()
	_push_seconds = maxf(0.0, _push_seconds - delta)
	return sample(front, heading, car.speed_kph, actors, siren_on)


func sample(front: Vector2, heading: Vector2, speed_kph: float, actors: Actors, siren_on := false) -> bool:
	var previous := _last_front
	var before := _last_clock
	_last_front = front
	_last_clock = actors.elapsed
	color = -1
	waiting = false
	if _stage == Crossing.PASSED:
		if front.distance_to(_intersection.pos) < 32.0:
			return false
		reset_approach()
	if approach.is_empty():
		_find_approach(front, heading)
		if approach.is_empty():
			return false
		previous = front
		_last_front = front
	var outward: Vector2 = approach.dir
	var distance := (front - Vector2(approach.stop_pos)).dot(outward)
	var prior_distance := (previous - Vector2(approach.stop_pos)).dot(outward)
	var group: int = _intersection.signal_group
	var axis: int = approach.axis
	if distance >= 0.0:
		_stage = Crossing.APPROACH
		if distance > NOTICE_DISTANCE or not _in_lane(front):
			reset_approach()
			return false
	elif siren_on:
		_stage = Crossing.PASSED
		return false
	else:
		if _stage == Crossing.APPROACH:
			var crossing := inverse_lerp(prior_distance, distance, 0.0)
			var time := lerpf(before, actors.elapsed, crossing)
			var entered := _in_lane(previous.lerp(front, crossing)) and heading.dot(front - previous) > 0.0
			if not entered or _push_seconds > 0.0 or not _red_at(actors, time):
				_stage = Crossing.PASSED
				return false
			_stage = Crossing.RED_BUFFER
		if distance < -GRACE - 0.0001:
			_stage = Crossing.PASSED
			var fraction := inverse_lerp(prior_distance, distance, -GRACE)
			return _push_seconds <= 0.0 and _red_at(actors, lerpf(before, actors.elapsed, fraction))
		if actors.signal_state(group, axis) != Actors.SignalColor.RED or _push_seconds > 0.0:
			_stage = Crossing.PASSED
			return false
	color = actors.signal_state(group, axis)
	var phase := actors.signal_phase(group, axis)
	seconds = ceili(PHASE_ENDS[color] - phase)
	waiting = color == Actors.SignalColor.RED and distance <= 20.0 and speed_kph <= 5.0
	return false


func _find_approach(front: Vector2, heading: Vector2) -> void:
	var nearest := INF
	for intersection in Roads.signal_intersections():
		if front.distance_squared_to(intersection.pos) > 100.0 * 100.0:
			continue
		for lane: Dictionary in intersection.approaches:
			var distance := Roads.stop_line_distance(lane, front, heading)
			if distance >= 0.0 and distance <= NOTICE_DISTANCE and distance < nearest:
				nearest = distance
				_intersection = intersection
				approach = lane
				location = intersection.id


func _in_lane(point: Vector2) -> bool:
	return is_finite(Roads.stop_line_distance(approach, point, -approach.dir))


func _red_at(actors: Actors, time: float) -> bool:
	var phase := actors.signal_phase(_intersection.signal_group, approach.axis, time)
	return phase > Actors.GREEN_SECONDS + Actors.AMBER_SECONDS
