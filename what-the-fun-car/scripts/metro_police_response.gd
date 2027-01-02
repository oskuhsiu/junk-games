extends Node3D

const City = preload("res://scripts/metro_city.gd")
const Emergency = preload("res://assets/cars/emergency_bodywork.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const ARRIVAL := 2.1
const HANDOFF := 4.0
const FINISH := 5.5
const WHEEL_RADIUS := 0.364

var can_skip: bool:
	get:
		return _elapsed >= ARRIVAL
var caption: String:
	get:
		return _stage_caption()

var _city: City
var _car: ArcadeCar
var _patrol := Emergency.new(2, WHEEL_RADIUS, Color("ffb938"))
var _officer: Dictionary
var _ticket: Node3D
var _elapsed := 0.0
var _origin: Transform3D
var _on_skyline: bool
var _start: Transform3D
var _stop: Transform3D
var _hull := AABB()
var _query := PhysicsShapeQueryParameters3D.new()
var _patrol_gap: float
var _approach: float
var _door: Vector3


func _stage_caption() -> String:
	if _elapsed < ARRIVAL:
		return "Patrol approaching"
	return "Officer approaching" if _elapsed < HANDOFF else "Red light ticket  ·  $2"


func setup(car: ArcadeCar, city: City, rear_clearance := 0.0) -> void:
	_prepare_scene(car, city, rear_clearance)
	_stop = _roadside_stop()
	_plan_approach()
	_door = _stop * Vector3(_hull.position.x - 0.65, 0.0, car.cockpit_eye.z)
	_door.y = 0.04
	_place_cars()


func _prepare_scene(car: ArcadeCar, city: City, rear_clearance: float) -> void:
	_city = city
	_car = car
	_origin = car.global_transform
	var surface := city.ground_height(Vector2(_origin.origin.x, _origin.origin.z))
	_on_skyline = surface > 0.0 and _origin.origin.y >= surface
	_query.shape = BoxShape3D.new()
	_query.collision_mask = car.collision_mask
	_query.exclude = [car.get_rid()]
	for child in car.get_children():
		if child is CollisionShape3D:
			if child.shape is BoxShape3D:
				var size: Vector3 = child.shape.size
				_hull = _hull.merge(child.transform * AABB(-size * 0.5, size))
			elif child.shape is ConvexPolygonShape3D:
				for point: Vector3 in child.shape.points:
					_hull = _hull.expand(child.transform * point)
	_hull.size.z += rear_clearance
	_patrol_gap = _hull.end.z + 3.5
	_patrol.model.name = "PatrolResponder"
	add_child(_patrol.model)
	_patrol.set_beacons(city.crash_effect_intensity > 0.0)
	for side: float in [-1.0, 1.0]:
		Parts.block(_patrol.model, Vector3(side * 0.22, 2.4, 0), Vector3(0.6, 0.14, 0.16), Color("ffbf42")).rotation.z = side * 0.56
	var navy := Parts.material(Color("203448"))
	_officer = city.actors.make_pedestrian_figure(self, "TicketOfficer", navy, Parts.material(Color("2f6897")), Parts.material(Color("ba8166")), navy)
	Parts.block(_officer.node, Vector3(0, 1.18, -0.16), Vector3(0.40, 0.066, 0.03), Color("ffda62"))
	_ticket = Parts.block(_officer.right_arm, Vector3(0, -0.49, 0), Vector3(0.29, 0.36, 0.018), Color("fff2d8"))
	_ticket.name = "TrafficTicket"
	Parts.block(_ticket, Vector3(0, 0.12, 0), Vector3(0.29, 0.075, 0.024), Color("d44035"))
	for i in 3:
		Parts.block(_ticket, Vector3(0, 0.02 - 0.052 * i, 0), Vector3(0.19, 0.015, 0.022), Emergency.NAVY)
	_officer.node.hide()
	_ticket.hide()


func _patrol_bounds() -> AABB:
	return AABB(Vector3(-1.05, -0.675, _patrol_gap - 1.95), Vector3(2.1, 1.7, 3.9))


func _road_height(point: Vector3) -> float:
	return _city.ground_height(Vector2(point.x, point.z)) if _on_skyline else 0.0


func _officer_point(vehicle: Transform3D, side: float, along: float) -> Vector3:
	var point := vehicle * Vector3(side, 0, along)
	if _on_skyline:
		var deck := MetroCityRoads.SKYLINE_DECK.grow(-0.65)
		if point.z < deck.position.y or point.z > deck.end.y:
			point = vehicle * Vector3(-side, 0, along)
		point.z = clampf(point.z, deck.position.y, deck.end.y)
	point.y = _road_height(point) + 0.04
	return point


func _vehicle_pose(pose: Transform3D, model: Node3D, clearance: float) -> Transform3D:
	if _on_skyline:
		var front: Node3D = model.get_node(Parts.WHEEL_NAMES[0])
		var rear: Node3D = model.get_node(Parts.WHEEL_NAMES[2])
		var direction := -Vector2(pose.basis.z.x, pose.basis.z.z).normalized()
		pose = MetroCityRoads.road_pose(Vector2(pose.origin.x, pose.origin.z), direction, absf(front.position.z - rear.position.z) * 0.5)
	else:
		pose.origin.y = 0.0
	pose.origin.y += clearance
	return pose


func _plan_approach() -> void:
	var shift := _origin.origin - _stop.origin
	for distance: float in [maxf(0, shift.dot(_stop.basis.z)), 8, 4, 0]:
		var approach := _stop.basis.z * distance
		if distance > 8 and _origin.basis.z.dot(_stop.basis.z) > 0.99:
			approach = shift
		if not _clear(_stop, _hull, approach):
			continue
		for gap: float in [8, 4, 2]:
			if _clear(_stop, _patrol_bounds(), approach + _stop.basis.z * gap):
				_start = _stop.translated(approach)
				_approach = gap
				return
	_start = _stop


func _clear(pose: Transform3D, bounds: AABB, motion := Vector3.ZERO) -> bool:
	if _on_skyline:
		for point: Vector3 in [pose.origin, pose.origin + motion]:
			if not MetroCityRoads.SKYLINE_DECK.has_point(Vector2(point.x, point.z)):
				return false
	var box := _query.shape as BoxShape3D
	box.size = bounds.size + Vector3(0.32, 0, 0.32)
	_query.transform = pose.translated_local(bounds.get_center())
	var height := _road_height(_query.transform.origin)
	_query.transform.origin.y = height + box.size.y * 0.5 + 0.06
	_query.motion = Vector3.ZERO
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(_query, 1).is_empty():
		return false
	_query.motion = Vector3(motion.x, _road_height(_query.transform.origin + motion) - height, motion.z)
	return _query.motion.is_zero_approx() or space.cast_motion(_query)[0] == 1.0


func _roadside_stop() -> Transform3D:
	var heading := -Vector2(_origin.basis.z.x, _origin.basis.z.z).normalized()
	var origin := Vector2(_origin.origin.x, _origin.origin.z)
	for junction in MetroCityRoads.signal_intersections():
		if origin.distance_to(junction.pos) > 36.0:
			continue
		var forward := heading
		var best := -1.0
		for lane: Dictionary in junction.approaches:
			var match_direction := forward.dot(lane.dir)
			if match_direction > best:
				best = match_direction
				heading = lane.dir
		origin = junction.pos
		break
	var scene := _hull.merge(_patrol_bounds()).expand(_hull.position + Vector3.LEFT * 1.05)
	scene.size.z += 2.0
	for distance: float in [26, 32, 38, 44, 50, -26, -32, -38, -44, -50]:
		var road := MetroCityRoads.distance_to_roads(origin + heading * distance)
		var edge: Dictionary = road.edge
		var along: Vector2 = road.tangent
		if along.dot(heading) < 0.0:
			along = -along
		if along.dot(heading) < 0.6 or road.dist_asphalt > 0.0:
			continue
		var center: Vector2 = road.closest_point
		var margin := maxf(scene.end.z, -scene.position.z)
		if center.distance_to(edge.points[0]) < MetroCityRoads.junction_clearance(edge, true) + margin \
				or center.distance_to(edge.points[-1]) < MetroCityRoads.junction_clearance(edge, false) + margin:
			continue
		var side := MetroCityRoads.right_of(along)
		var curb := maxf(0, edge.width * 0.5 - _hull.end.x - 0.6)
		for inset: float in [0, 2, 4, 6]:
			var point: Vector2 = center + side * maxf(0, curb - inset)
			var pose := Transform3D(Basis.looking_at(Vector3(along.x, 0, along.y)), Vector3(point.x, _origin.origin.y, point.y))
			if _on_skyline:
				pose = MetroCityRoads.road_pose(point, along, _hull.size.z * 0.5)
				pose.origin.y += _origin.origin.y - _road_height(_origin.origin)
			if not _reserved(point) and _clear(pose, scene):
				return pose
			if inset >= curb:
				break
	return _origin


func _reserved(point: Vector2) -> bool:
	if not _city.nav_target_name.is_empty() and point.distance_to(_city.nav_target_pos) < 10.0:
		return true
	for stop in MetroCityRoads.bus_stop_anchors():
		if point.distance_to(stop.pos) < 12.0:
			return true
	for stop in MetroCityRoads.taxi_poi_anchors():
		if point.distance_to(stop.pos) < 7.0:
			return true
	return false


func _place_cars() -> void:
	var t := clampf(_elapsed / ARRIVAL, 0, 1)
	var pose := _start.interpolate_with(_stop, t * (2 - t))
	_car.global_transform = pose
	PhysicsServer3D.body_set_state(_car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, pose)
	var offset := _patrol_gap + _approach * (1.0 - t) * (1.0 - t)
	var travel := pose.origin.distance_to(_start.origin) + _patrol_gap + _approach - offset
	_set_patrol_pose(pose.translated_local(Vector3.BACK * offset), travel)


func _set_patrol_pose(pose: Transform3D, travel: float) -> void:
	_patrol.model.global_transform = _vehicle_pose(pose.rotated_local(Vector3.UP, PI), _patrol.model, 0.02)
	for wheel: String in Parts.WHEEL_NAMES:
		_patrol.model.get_node(wheel).rotation.x = travel / WHEEL_RADIUS


func advance(delta: float) -> bool:
	_elapsed += delta
	_patrol.set_beacons(_city.crash_effect_intensity > 0.0)
	_patrol.update_beacons(delta)
	if _elapsed < FINISH:
		_place_cars()
		if can_skip:
			_approach_window()
		return false
	skip()
	return true


func _approach_window() -> void:
	var person: Node3D = _officer.node
	person.show()
	var from := _door + _stop.basis.z * (_patrol_gap - _car.cockpit_eye.z)
	var t := clampf(inverse_lerp(ARRIVAL, HANDOFF, _elapsed), 0, 1)
	_city.guidance._pose_transfer_walker(_officer, from, _door, t)
	var hand := smoothstep(HANDOFF - 0.3, HANDOFF + 0.24, _elapsed)
	person.rotation.y -= hand * PI * 0.5
	_officer.right_arm.rotation.x += hand * 1.48
	_ticket.visible = hand > 0.0
	_ticket.rotation.x = -hand * 1.36


func skip() -> void:
	_elapsed = FINISH
	if not _clear(_stop, _hull):
		_stop = _roadside_stop()
	_place_cars()


func frame_camera(camera: Camera3D, reduced_motion: bool) -> void:
	var close := 0.0 if reduced_motion else smoothstep(ARRIVAL, HANDOFF, _elapsed)
	var patrol := _patrol.model.global_position
	var player := _car.global_position
	var target := player.lerp(patrol, 0.5).lerp(_door, close) + Vector3.UP * (0.7 + close * 0.6)
	var distance := lerpf(maxf(7, patrol.distance_to(player) * 0.95 + _hull.size.x * 0.5), 3.4, close)
	var offset := (-_stop.basis.x + Vector3.UP * 0.54 + _stop.basis.z * 0.33) * distance
	var sight := PhysicsRayQueryParameters3D.create(target, target + offset)
	sight.exclude = [_car.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(sight)
	camera.global_position = target + offset if hit.is_empty() else hit.position + hit.normal * 0.2
	camera.look_at(target)
	camera.fov = 60.0
