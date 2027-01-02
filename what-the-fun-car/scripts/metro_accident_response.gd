extends "res://scripts/metro_police_response.gd"

const Crash = preload("res://scripts/metro_road_crash.gd")
const Recovery = preload("res://scripts/metro_crane_recovery.gd")
const Bodywork = preload("res://assets/cars/vehicle_bodywork.gd")
const HOOKED := 3.25
const CLEARED := 5.35
const DEPARTURE := 6.1
const PATROL_SIZE := Vector3(2.1, 1.75, 3.9)
const CRANE_SIZE := Vector3(3.7, 3.5, 6.5)

var crane := Bodywork.new(Bodywork.Kind.MOBILE_CRANE, Recovery.CRANE_RADIUS, Color("f3a434"))
var tow_target: PhysicsBody3D
var _subject: PhysicsBody3D
var _patrol_stop: Transform3D
var _crane_stop: Transform3D
var _crane_reverse := 0.0
var _beacons: Array[MeshInstance3D]
var _stowed: Vector3
var _sling: Node3D
var _pickup: Vector3
var _lift_eye: Vector3
var _wand: MeshInstance3D
var _also_ticket: bool


func setup_crash(car: ArcadeCar, city: City, crash: Crash, rear_clearance: float, also_ticket: bool) -> void:
	_prepare_scene(car, city, rear_clearance)
	_also_ticket = also_ticket
	for body in crash.involved:
		if body.damage.wrecked:
			tow_target = body
			break
		if tow_target == null and body is City.CityActors.ParkedCar:
			tow_target = body
	_subject = crash.involved[0] if tow_target == null else tow_target
	_pickup = _subject.global_position
	var size: Vector3 = _subject.damage.hull
	var road := MetroCityRoads.distance_to_roads(Vector2(_pickup.x, _pickup.z))
	var tangent := Vector3(road.tangent.x, 0, road.tangent.y)
	if tangent.dot(_origin.basis.z) > 0.0:
		tangent = -tangent
	_patrol_stop = _stage_vehicle(_origin.origin, _origin.basis.z, _patrol_gap, PATROL_SIZE)
	_approach = _arrival_distance(_patrol_stop, PATROL_SIZE)
	_crane_stop = _stage_vehicle(_pickup, tangent, 4.0 + size.z * 0.5, CRANE_SIZE)
	_crane_reverse = _arrival_distance(_crane_stop, CRANE_SIZE)
	_door = _officer_point(_origin, _hull.position.x - 0.72, _car.cockpit_eye.z)
	_wand = Parts.cylinder(_officer.right_arm, Vector3.DOWN * 0.58, 0.055, 0.44, Color("ff6029"), 10)
	_wand.name = "TrafficWand"
	crane.model.name = "AccidentCrane"
	add_child(crane.model)
	_stowed = crane.model.to_local(crane.work_tip.global_position)
	_beacons = Recovery.add_beacons(crane)
	if tow_target != null:
		_lift_eye = Vector3.UP * (size.y + 0.55)
		_sling = Node3D.new()
		_sling.name = "TowSling"
		add_child(_sling)
		var straps := Parts.material(Color("ffbc45"))
		for side: float in [-1, 1]:
			for end: float in [-1, 1]:
				var anchor := size * Vector3(side * 0.42, 0.35, end * 0.28)
				Parts.rail(_sling, anchor, _lift_eye, 0.06, straps)
		_sling.hide()
	_arrive()


func _stage_caption() -> String:
	if not can_skip:
		return "Police and crane arriving"
	if _elapsed < HOOKED:
		return "Officer directing traffic"
	if _elapsed < CLEARED:
		return "Clearing the lane"
	return "Red light ticket  ·  $2" if _also_ticket else "Road reopened"


func _stage_vehicle(center: Vector3, behind: Vector3, radius: float, size: Vector3) -> Transform3D:
	var bounds := AABB(-size * 0.5, size)
	var player_frame := _origin.affine_inverse()
	var patrol := AABB(-PATROL_SIZE * 0.5, PATROL_SIZE)
	var model := crane.model if size == CRANE_SIZE else _patrol.model
	var nearest := Transform3D(Basis.looking_at(-behind), center + behind * radius)
	if _on_skyline:
		var deck := MetroCityRoads.SKYLINE_DECK.grow(-(nearest * bounds).size.z * 0.5 - 0.4)
		nearest.origin.z = clampf(nearest.origin.z, deck.position.y, deck.end.y)
	nearest = _vehicle_pose(nearest, model, 0.04)
	for offset: float in [0, 3, 6]:
		for angle: float in [0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4, PI]:
			var direction := behind.slide(Vector3.UP).normalized().rotated(Vector3.UP, angle)
			var pose := Transform3D(Basis.looking_at(-direction), center + direction * (radius + offset))
			pose = _vehicle_pose(pose, model, 0.04)
			if (player_frame * pose * bounds).intersects(_hull):
				continue
			if size == CRANE_SIZE and (_patrol_stop.affine_inverse() * pose * bounds).intersects(patrol):
				continue
			if _clear(pose, bounds):
				nearest = pose
				if _clear(pose, bounds, direction):
					return pose
	return nearest


func _arrival_distance(pose: Transform3D, size: Vector3) -> float:
	for distance: float in [9, 6, 3, 1]:
		if _clear(pose, AABB(-size * 0.5, size), pose.basis.z * distance):
			return distance
	return 0.0


func _arrive() -> void:
	var fraction := 1.0 - clampf(_elapsed / ARRIVAL, 0, 1)
	var remaining := fraction * fraction
	_set_patrol_pose(_patrol_stop.translated_local(Vector3.BACK * _approach * remaining), _approach * (1.0 - remaining))
	var retreat := smoothstep(HANDOFF + 0.5, DEPARTURE, _elapsed) if tow_target != null else 0.0
	var pose := _crane_stop.translated_local(Vector3.BACK * _crane_reverse * (remaining + retreat))
	crane.model.global_transform = _vehicle_pose(pose, crane.model, 0.04)
	var roll := _crane_reverse * (remaining - 1.0) / Recovery.CRANE_RADIUS
	for wheel: String in Parts.WHEEL_NAMES:
		crane.model.get_node(wheel).rotation.x = roll


func advance(delta: float) -> bool:
	_elapsed += delta
	_patrol.set_beacons(_city.crash_effect_intensity > 0.0)
	_patrol.update_beacons(delta)
	for i in _beacons.size():
		var lit := _city.crash_effect_intensity > 0 and int(_elapsed * 5.0) % 2 == i
		(_beacons[i].material_override as StandardMaterial3D).emission_energy_multiplier = 2.7 if lit else 0.18
	_arrive()
	if can_skip:
		_direct_traffic()
		_clear_lane()
	if _elapsed < DEPARTURE:
		return false
	skip()
	return true


func _direct_traffic() -> void:
	var officer: Node3D = _officer.node
	officer.show()
	var start := _officer_point(_patrol_stop, -1.4, 0)
	var stand := _officer_point(_patrol_stop, -1.65, -1.85)
	var walk := smoothstep(ARRIVAL, HOOKED, _elapsed)
	var hand := smoothstep(CLEARED - 0.35, CLEARED + 0.2, _elapsed) if _also_ticket else 0.0
	if _also_ticket and _elapsed >= HANDOFF:
		_city.guidance._pose_transfer_walker(_officer, stand, _door, smoothstep(HANDOFF, CLEARED, _elapsed))
		officer.rotation.y = lerp_angle(officer.rotation.y, _origin.basis.get_euler().y - PI * 0.5, hand)
		_officer.right_arm.rotation.z = 0.0
	else:
		_city.guidance._pose_transfer_walker(_officer, start, stand, walk)
		officer.rotation.y = lerp_angle(officer.rotation.y, _patrol_stop.basis.get_euler().y + PI, walk)
		_officer.right_arm.rotation.z = walk * (1.65 + 0.94 * sin(_elapsed * 5.8))
		_officer.left_arm.rotation.x = walk * 1.2
	_wand.visible = hand == 0.0
	_ticket.visible = hand > 0.0
	_officer.right_arm.rotation.x += hand * 1.48
	_ticket.rotation.x = -hand * 1.36


func _clear_lane() -> void:
	var deploy := smoothstep(ARRIVAL, HOOKED, _elapsed)
	if tow_target == null:
		crane.set_work_pose(deploy * (1.0 - smoothstep(HANDOFF, CLEARED, _elapsed)))
		return
	if _elapsed >= HOOKED:
		if not _sling.visible:
			_city.actors.take_for_towing(tow_target)
			_sling.show()
		var lifted := smoothstep(HOOKED, HANDOFF + 0.5, _elapsed)
		var shift := crane.model.global_position - _crane_stop.origin
		tow_target.global_position = _pickup + Vector3.UP * (1.6 * lifted) + shift
		_sling.global_transform = tow_target.global_transform
	var target := crane.model.to_local(tow_target.to_global(_lift_eye))
	crane.reach_with_crane(_stowed.lerp(target, deploy), deploy * (1.0 - smoothstep(HANDOFF, HANDOFF + 0.5, _elapsed)))


func skip() -> void:
	_elapsed = DEPARTURE
	crane.set_work_pose(0.0)
	if tow_target != null:
		_sling.hide()
		_query.exclude = [_car.get_rid(), tow_target.get_rid()]
	if not _clear(_origin, _hull):
		var stop := _roadside_stop()
		_car.global_transform = stop
		PhysicsServer3D.body_set_state(_car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, stop)


func frame_camera(camera: Camera3D, reduced_motion: bool) -> void:
	var patrol := _patrol.model.global_position
	var truck := crane.model.global_position
	var center := patrol.lerp(truck, 0.5) + Vector3.UP * 1.5
	var close := 0.0 if reduced_motion else smoothstep(ARRIVAL, HOOKED, _elapsed)
	var subject := _subject.global_position.lerp(truck, 0.65 if tow_target == null else 0.33) + Vector3.UP * 1.4
	if _also_ticket:
		subject = subject.lerp(_door + Vector3.UP * 1.25, smoothstep(HANDOFF + 0.35, CLEARED, _elapsed))
	var target := center.lerp(subject, close)
	var side := (truck - patrol).slide(Vector3.UP).normalized().cross(Vector3.UP)
	if side.dot(_origin.basis.x) > 0.0:
		side = -side
	var distance := lerpf(patrol.distance_to(truck) * 0.57 + 5.0, 7.0, close)
	var height := Vector3.UP * minf(7.0, distance * 0.65)
	var sight := PhysicsRayQueryParameters3D.create(target, target + side * distance + height)
	sight.exclude = [_car.get_rid(), _subject.get_rid()]
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(sight)
	if not hit.is_empty() and target.distance_to(hit.position) < distance:
		sight.to = target - side * distance + height
		var other := space.intersect_ray(sight)
		if other.is_empty() or target.distance_squared_to(other.position) > target.distance_squared_to(hit.position):
			hit = other
	camera.global_position = sight.to if hit.is_empty() else hit.position + hit.normal * 0.35
	camera.look_at(target)
	camera.fov = 60.0
