extends "res://scripts/metro_police_response.gd"

const Bodywork = preload("res://assets/cars/vehicle_bodywork.gd")
const STATION_CUT := 3.6
const PARKED := 4.65

var _driver: Dictionary
var _crane: Bodywork
var _hook_start: Vector3
var _side: float
var _drive_distance: float
var _station: Dictionary


func setup_escort(car: ArcadeCar, city: City, onsite: Bodywork) -> void:
	_prepare_scene(car, city, 0.0)
	var point := Vector2(_origin.origin.x, _origin.origin.z)
	var forward := -Vector2(_origin.basis.z.x, _origin.basis.z.z)
	_station = city.closest_facility("police", point, forward).site
	_crane = onsite
	_crane.model.reparent(self)
	_crane.set_work_pose(0.0)
	_place_crew()
	var coat := Parts.material(Color("f2a044"))
	_driver = city.actors.make_pedestrian_figure(self, "EscortedDriver", Parts.material(Emergency.NAVY),
			coat, Parts.material(Color("db9866")), Parts.material(Color("493735")))
	_board()


func _stage_caption() -> String:
	if _elapsed < ARRIVAL:
		return "Escorting driver"
	return "Heading to the station" if _elapsed < STATION_CUT else _station.name


func _place_crew() -> void:
	var hull := AABB(Vector3(-1.2, 0, -2.0), Vector3(2.4, 1.85, 4))
	var gap := _hull.size.x * 0.5 + 4.4
	for distance: float in [10, 6, 3]:
		for side: float in [-1, 1]:
			var spot := _origin.translated_local(Vector3(gap * side, 0, 0.9))
			if _clear(spot, hull, -spot.basis.z * distance):
				_start = spot
				_side = side
				_drive_distance = distance
				break
		if _drive_distance > 0:
			break
	if _drive_distance == 0:
		_side = -1.0
		_start = _origin.translated_local(Vector3(0, 0, -_hull.size.z * 0.5 - 5.0))
		_drive_distance = 4.0
		if _on_skyline:
			var deck := MetroCityRoads.SKYLINE_DECK.grow(-(_start * hull).size.z * 0.5 - 0.4)
			var travel_z := -_start.basis.z.z * _drive_distance
			_start.origin.z = clampf(_start.origin.z, deck.position.y - minf(0.0, travel_z), deck.end.y - maxf(0.0, travel_z))
	var crane_bounds := AABB(Vector3(-1.85, 0, -3.25), Vector3(3.7, 3.5, 6.5))
	var reach := _hull.end.z + 4.2
	for turn: float in [0, _side * 0.85, _side * 1.57, PI]:
		var pose := _origin.rotated_local(Vector3.UP, turn).translated_local(Vector3.BACK * reach)
		pose = _vehicle_pose(pose, _crane.model, 0.04)
		if _clear(pose, crane_bounds):
			_crane.model.global_transform = pose
			break
	_hook_start = _crane.work_tip.global_position


func advance(delta: float) -> bool:
	_elapsed = minf(FINISH, _elapsed + delta)
	_patrol.set_beacons(_elapsed < PARKED and _city.crash_effect_intensity > 0.0)
	_patrol.update_beacons(delta)
	if _elapsed < STATION_CUT:
		_board()
	else:
		_arrive()
	return _elapsed >= FINISH


func _walk_to_patrol(figure: Dictionary, ahead: float, walk: float) -> void:
	var from := _officer_point(_origin, _side * (_hull.size.x * 0.5 + 0.75), _car.cockpit_eye.z - ahead)
	var to := _officer_point(_start, -_side * 1.05, 0.56 - ahead)
	figure.node.visible = not can_skip
	_city.guidance._pose_transfer_walker(figure, from, to, walk)


func _board() -> void:
	var walk := smoothstep(0.1, ARRIVAL, _elapsed)
	_walk_to_patrol(_driver, 0.0, walk)
	_walk_to_patrol(_officer, 1.0, walk)
	var front := -_start.basis.z
	var depart := maxf(0, inverse_lerp(ARRIVAL, STATION_CUT, _elapsed))
	_set_patrol_pose(_start.translated(front * _drive_distance * depart * depart), _drive_distance * depart * depart)
	var lift := smoothstep(ARRIVAL - 0.1, STATION_CUT - 0.25, _elapsed)
	_car.global_transform = _origin.translated(Vector3.UP * lift * 1.35)
	var eye := _car.global_position + Vector3.UP * (_hull.end.y + 0.12)
	var hook := _hook_start.lerp(eye, smoothstep(0, ARRIVAL - 0.1, _elapsed))
	_crane.reach_with_crane(_crane.model.to_local(hook), smoothstep(0.0, 0.7, _elapsed))


func _arrive() -> void:
	_car.hide()
	_car.global_transform = _origin
	_crane.model.hide()
	var pull_in := smoothstep(STATION_CUT, PARKED, _elapsed)
	var station_pose: Transform3D = _station.pose
	var stop: Vector3 = _station.anchors.escort
	stop.x = _station.door.x - 1.35
	stop.z -= 0.8 + pull_in * 7.0
	var spot := station_pose.translated_local(stop)
	_set_patrol_pose(spot, _drive_distance + pull_in * 7.0)
	_patrol.model.global_position.y = spot.origin.y
	_driver.node.visible = _elapsed >= PARKED
	_officer.node.visible = _elapsed >= PARKED
	var out := smoothstep(PARKED, FINISH, _elapsed)
	var entry: Vector3 = station_pose * _station.door
	var door := spot * Vector3(1.35, 0, 0.56)
	_city.guidance._pose_transfer_walker(_driver, door, entry, out)
	_city.guidance._pose_transfer_walker(_officer, door + spot.basis.x, entry + spot.basis.x, out)


func skip() -> void:
	_elapsed = FINISH
	_patrol.set_beacons(false)
	_arrive()


func frame_camera(camera: Camera3D, reduced_motion: bool) -> void:
	if _elapsed >= STATION_CUT:
		var center: Vector3 = _station.pose * _station.anchors.look
		var eye: Vector3 = _station.pose * _station.anchors.camera
		var viewport := get_viewport().get_visible_rect().size
		var right := eye.direction_to(center).cross(Vector3.UP).normalized()
		camera.fov = 49.0
		var shift := 0.31 * viewport.x / viewport.y * eye.distance_to(center) * tan(deg_to_rad(camera.fov * 0.5))
		camera.global_position = eye
		camera.look_at(center - right * shift)
		return
	var follow := 0.0 if reduced_motion else smoothstep(ARRIVAL, STATION_CUT, _elapsed)
	var actors := _officer.node.global_position.lerp(_driver.node.global_position, 0.5) as Vector3
	var target := actors.lerp(_patrol.model.global_position, follow) + Vector3.UP * 1.0
	var distance := 7.0 if not reduced_motion else _drive_distance + 4.0
	var eye := target + _start.basis.z * distance + Vector3.UP * 4.0
	var sight := PhysicsRayQueryParameters3D.create(target, eye)
	sight.exclude = [_car.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(sight)
	camera.global_position = eye if hit.is_empty() else hit.position + hit.normal * 0.3
	camera.look_at(target)
	camera.fov = 59.0
