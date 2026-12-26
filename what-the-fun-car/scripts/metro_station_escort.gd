extends "res://scripts/metro_police_response.gd"

const Patrol = preload("res://scripts/metro_patrol_duty.gd")
const Bodywork = preload("res://assets/cars/vehicle_bodywork.gd")
const STATION_CUT := 3.6
const PARKED := 4.65
const GOLD := Color("ffc553")

var _driver: Dictionary
var _crane: Bodywork
var _hook_start: Vector3
var _station := Node3D.new()
var _sign := Label3D.new()
var _side: float
var _drive_distance: float


func setup_escort(car: ArcadeCar, city: City, onsite: Bodywork) -> void:
	_prepare_scene(car, city, 0.0)
	_crane = onsite
	_crane.model.reparent(self)
	_crane.set_work_pose(0.0)
	_place_crew()
	var coat := Parts.material(Color("f2a044"))
	_driver = city.actors.make_pedestrian_figure(self, "EscortedDriver", Parts.material(Emergency.NAVY),
			coat, Parts.material(Color("db9866")), Parts.material(Color("493735")))
	_build_station()
	_board()


func _stage_caption() -> String:
	if _elapsed < ARRIVAL:
		return "Escorting driver"
	return "Heading to the station" if _elapsed < STATION_CUT else Patrol.STATION_NAME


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
	_door = _origin * Vector3(_side * (_hull.size.x * 0.5 + 0.75), 0, _car.cockpit_eye.z)
	_door.y = 0.04
	var crane_bounds := AABB(Vector3(-1.85, 0, -3.25), Vector3(3.7, 3.5, 6.5))
	var reach := _hull.end.z + 4.2
	for turn: float in [0, _side * 0.85, _side * 1.57, PI]:
		var pose := _origin.rotated_local(Vector3.UP, turn).translated_local(Vector3.BACK * reach)
		pose.origin.y = 0.04
		if _clear(pose, crane_bounds):
			_crane.model.global_transform = pose
			break
	_hook_start = _crane.work_tip.global_position


func _build_station() -> void:
	add_child(_station)
	_station.name = "MetroPoliceStation"
	_station.global_transform = Patrol.station_pose()
	_station.hide()
	Parts.block(_station, Vector3(0, -0.045, 1.8), Vector3(13.8, 0.09, 18.2), Color("516169"))
	Parts.block(_station, Vector3(0, 2.4, -5.5), Vector3(13.4, 4.8, 3.8), Emergency.CREAM)
	Parts.block(_station, Vector3(0, 4.0, -3.4), Vector3(13.6, 1.55, 0.5), Emergency.NAVY)
	Parts.block(_station, Vector3(0, 3.08, -3.0), Vector3(13.8, 0.23, 1.5), Color("287095"))
	Parts.block(_station, Vector3(0, 3.2, -2.34), Vector3(13.8, 0.08, 0.18), GOLD)
	for side: float in [-1, 1]:
		Parts.block(_station, Vector3(side * 0.7, 1.4, -3.48), Vector3(1.32, 2.8, 0.28), Emergency.GLASS)
		Parts.block(_station, Vector3(side * 0.25, 1.1, -3.26), Vector3(0.07, 0.58, 0.1), GOLD)
		Parts.block(_station, Vector3(side * 3.95, 1.64, -3.55), Vector3(3.7, 1.93, 0.22), Color("50849a"))
		for x: float in [1.75, 3.95, 6.0]:
			Parts.block(_station, Vector3(side * x, 1.48, -3.25), Vector3(0.22, 2.96, 0.48), Emergency.NAVY)
		Parts.block(_station, Vector3(side * 2.6, 0.016, 4.0), Vector3(0.11, 0.025, 8.0), Emergency.CREAM)
		for z: float in [-1.4, 0, 1.4]:
			Parts.cylinder(_station, Vector3(side * 4.2, 0.52, z), 0.17, 1.04, Emergency.NAVY, 12)
			Parts.cylinder(_station, Vector3(side * 4.2, 0.88, z), 0.18, 0.16, GOLD, 12)
	_station.add_child(_sign)
	_sign.name = "StationSign"
	_sign.position = Vector3(0, 4.02, -3.08)
	_sign.font = AppLocale.title_font()
	_sign.font_size = 68
	_sign.modulate = GOLD
	_sign.outline_size = 0
	_localize_station()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(_sign) and _sign.is_inside_tree():
		_localize_station()


func _localize_station() -> void:
	_sign.text = AppLocale.t(Patrol.STATION_NAME)
	var size := _sign.font.get_string_size(_sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _sign.font_size)
	_sign.pixel_size = minf(6.9 / size.x, 1.43 / size.y)


func advance(delta: float) -> bool:
	_elapsed = minf(FINISH, _elapsed + delta)
	_patrol.set_beacons(_elapsed < PARKED and _city.crash_effect_intensity > 0.0)
	_patrol.update_beacons(delta)
	if _elapsed < STATION_CUT:
		_board()
	else:
		_arrive()
	return _elapsed >= FINISH


func _board() -> void:
	var walk := smoothstep(0.1, ARRIVAL, _elapsed)
	var driver_door := _start * Vector3(-_side * 1.05, 0, 0.56)
	driver_door.y = 0.04
	var front := -_start.basis.z
	_driver.node.visible = not can_skip
	_officer.node.visible = not can_skip
	_city.guidance._pose_transfer_walker(_driver, _door, driver_door, walk)
	_city.guidance._pose_transfer_walker(_officer, _door + front, driver_door + front, walk)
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
	_station.show()
	var pull_in := smoothstep(STATION_CUT, PARKED, _elapsed)
	var spot := _station.global_transform.translated_local(Vector3(-1.05, 0, 1.2 + (1.0 - pull_in) * 7.0))
	_set_patrol_pose(spot, _drive_distance + pull_in * 7.0)
	_patrol.model.global_position.y = Patrol.BAY_HEIGHT
	_driver.node.visible = _elapsed >= PARKED
	_officer.node.visible = _elapsed >= PARKED
	var out := smoothstep(PARKED, FINISH, _elapsed)
	var entry := _station.to_global(Vector3(0.4, 0, -2.25))
	var door := spot * Vector3(1.35, 0, 0.56)
	_city.guidance._pose_transfer_walker(_driver, door, entry, out)
	_city.guidance._pose_transfer_walker(_officer, door + spot.basis.x, entry + spot.basis.x, out)


func skip() -> void:
	_elapsed = FINISH
	_patrol.set_beacons(false)
	_arrive()


func frame_camera(camera: Camera3D, reduced_motion: bool) -> void:
	if _station.visible:
		var center := _station.to_global(Vector3(0, 2.15, -0.6))
		var eye := _station.to_global(Vector3(3.8, 4.1, 10.3))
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
