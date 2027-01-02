extends "res://scripts/haul_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const TITLE := "Metro Roadside Tow"
const PICKUP := Vector3(-66.0, 0.0, 390.0)
const STATION := Layout.REPAIR_STATIONS[0]
const UNLOAD_BAY := Rect2(STATION.entrance + Layout.REPAIR_BAY.position, Layout.REPAIR_BAY.size)
const WEST_END_CALL := [Vector2(-765.6, -239.0), Vector2.LEFT, 1]
const VARIANTS := [
	[Vector2(PICKUP.x, PICKUP.z), Vector2.DOWN, 0],
	[Vector2(275.6634, 145.9134), Vector2(-0.695673, -0.718358), 0],
	WEST_END_CALL,
	[Vector2(-401.6, -444.0), Vector2.LEFT, 1],
]
const COUPE_SIZE := Vector3(1.62, 0.95, 3.12)
const COUPE_CENTER := Vector3.UP * COUPE_SIZE.y * 0.5
const WINCH_HALF_WIDTH := 1.6
const WINCH_REACH := 4.5
const BED_ALIGNMENT := cos(deg_to_rad(30.0))

var _tow_car: ArcadeCar
var _unloaded_com := Vector3.ZERO
var _unloaded_mode := RigidBody3D.CENTER_OF_MASS_MODE_AUTO
var _roadside_collision: StaticBody3D
var _pickup_pose: Transform3D
var _station: Dictionary


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), PICKUP + Vector3(0.0, 0.76, 27.0))


static func coupe_bounds(station: Dictionary, pose: Transform3D) -> Rect2:
	var drop: AABB = station.pose.inverse() * pose * AABB(COUPE_CENTER - COUPE_SIZE * 0.5, COUPE_SIZE)
	return Rect2(drop.position.x, drop.position.z, drop.size.x, drop.size.z)


func _call_pose() -> Transform3D:
	var variant := shift_seed % VARIANTS.size()
	if district.is_empty():
		return roadside_pose(VARIANTS[variant])
	var roadside := roadside_pose(WEST_END_CALL) if district == "West End" else incident_pose()
	return ahead_of(roadside, variant * 3.0)


func order_spawn() -> Transform3D:
	return ahead_of(_call_pose(), 27.0 if district.is_empty() else 17.0, Layout.SPAWN.y)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	_pickup_pose = _call_pose()
	if district.is_empty():
		var location: Array = VARIANTS[shift_seed % VARIANTS.size()]
		_station = City.Facilities.by_id(Layout.REPAIR_STATIONS[location[2]].id)
	else:
		_station = facility("repair")
	_setup_flatbed()
	var coupe := BAY_PARTS.comet(Yard.RED)
	_bays[0].add_child(coupe)
	coupe.position = Vector3(0, 0.04, 4.55)
	coupe.rotation.y = PI
	_items.append(coupe)
	_show_tow_order()
	_roadside_collision = StaticBody3D.new()
	_roadside_collision.collision_mask = 0
	_items[0].add_child(_roadside_collision)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = COUPE_SIZE
	collider.shape = shape
	collider.position = COUPE_CENTER
	_roadside_collision.add_child(collider)


func _setup_flatbed() -> void:
	_bays.append(make_bay_at(_pickup_pose, AppLocale.t("DISABLED COUPE"), Vector2(3.7, 10.0)))
	var bay := make_bay_at(_station.bay_pose.translated(Vector3.UP * 0.12), AppLocale.t("UNLOAD"), _station.bay.size)
	_bays.append(bay)
	City.Guidance.add_work_direction(bay, [8.0, 3.5, -3.0], LINE_COLOR)
	City.Guidance.add_work_direction(_bays[0], [-4.2], LINE_COLOR)
	bay.hide()


func describe_work() -> String:
	return AppLocale.t("%d/1 vehicle") % work_done


func describe_quality(value: float) -> String:
	return AppLocale.t("%d recovery fault" if value == 1 else "%d recovery faults") % roundi(value)


func sync_cargo(car: ArcadeCar) -> void:
	if _load == 1 and _phase.is_empty():
		_items[0].global_transform = _bed_pose(car)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	sync_cargo(car)
	super.advance(delta, car, brake_input)
	if not _phase.is_empty() or completed:
		return
	if stage == 0 and car.global_position.distance_squared_to(target_position) < 9.0 * 9.0:
		var issue := _tow_alignment_failure(car)
		detail = "Ready to winch" if issue.is_empty() else issue
	elif stage == 1 and in_facility_bay(_station.id, car.global_position, 3.0):
		var issue := _tow_alignment_failure(car)
		detail = "Ready to unload the coupe" if issue.is_empty() else issue


func _parked_for_work(car: ArcadeCar) -> bool:
	return _tow_alignment_failure(car).is_empty()


func operate(car: ArcadeCar) -> void:
	if completed or not _phase.is_empty():
		return
	var issue := _tow_alignment_failure(car)
	if not issue.is_empty():
		quality += 1
		_feedback(issue)
		return
	var message := "Winch running" if stage == 0 else "Unloading coupe for handoff"
	_begin("winch" if stage == 0 else "unload tow", 1.65, message)
	play_tool("flatbed_winch")
	if stage == 0:
		_items[0].remove_child(_roadside_collision)
		_roadside_collision.queue_free()
		_roadside_collision = null


func is_in_unload_bay(position: Vector3) -> bool:
	return stage == 1 and in_facility_bay(_station.id, position)


func _tow_alignment_failure(car: ArcadeCar) -> String:
	if not car.grounded or car.linear_velocity.length() * 3.6 >= 1.0:
		return "Stop before unloading" if stage == 1 else "Stop before operating the winch"
	if stage == 0:
		var nose := _items[0].to_global(Vector3(0, 0.35, 1.53))
		var gap := car.to_local(nose) - car.to_local(car.work_tip_world())
		if car.global_basis.z.dot(_pickup_pose.basis.z) < BED_ALIGNMENT or absf(gap.x) > WINCH_HALF_WIDTH or absf(gap.y) > City.CityActors.LAYER_CLEARANCE \
			or gap.z < 0.0 or gap.z > WINCH_REACH:
			return "Align the rear of the bed inside the marked bay"
		return ""
	if not is_in_unload_bay(car.global_position) or absf(car.global_basis.z.dot(_bays[1].global_basis.z)) < BED_ALIGNMENT:
		return "Align with the unload arrows"
	var coupe := coupe_bounds(_station, _tow_drop_pose(car))
	var truck := ArcadeCar.footprint_bounds(car.hull_footprint(), _station.pose.inverse() * car.global_transform)
	var apron: Rect2 = _station.bay.expand(Vector2.ZERO)
	return "" if apron.encloses(truck.merge(coupe)) else "Leave room behind the truck"


func _bed_pose(car: ArcadeCar) -> Transform3D:
	return car.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.34, 0.90))


func _tow_drop_pose(car: ArcadeCar) -> Transform3D:
	var rear := car.to_global(Vector3(0, 0, 4.95))
	rear.y = _bays[1].global_position.y + 0.04
	return Transform3D(Basis(Vector3.UP, car.global_rotation.y + PI), rear)


func _move_equipment(car: ArcadeCar, t: float, stroke: float) -> void:
	car.set_work_pose(stroke)
	var parked := _bays[0].global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.04, 4.55)) if stage == 0 else _tow_drop_pose(car)
	var p := smoothstep(0.16, 0.83, t)
	_items[0].global_transform = parked.interpolate_with(_bed_pose(car), p if stage == 0 else 1.0 - p)


func _finish_operation(car: ArcadeCar) -> void:
	stage += 1
	if stage == 1:
		_tow_car = car
		_unloaded_mode = car.center_of_mass_mode
		_unloaded_com = car.center_of_mass
		car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		car.center_of_mass = _unloaded_com + Vector3(0, 0, 0.48)
		_load = 1
		drive_factor = 0.73
		_show_tow_order()
	else:
		_restore_tow()
		work_done = 1
		completed = true
		action_label = ""
		objective = "Shift complete"


func _show_tow_order() -> void:
	var city := _track as City
	if stage == 0:
		set_target(_bays[0], "Back up to the disabled coupe", "WINCH")
		city.set_activity_destination(Vector2(target_position.x, target_position.z), "Disabled coupe", LINE_COLOR, [], Rect2(), target_position.y)
	else:
		_bays[0].get_node("BaySign").hide()
		_bays[0].get_node("WorkDirection").hide()
		_bays[1].show()
		set_target(_bays[1], "Unload the coupe", "UNLOAD")
		var area := City.Roads.point_bounds(City.Facilities.polygon(_station.pose, _station.bay))
		city.set_activity_destination(Vector2(target_position.x, target_position.z), _station.name, LINE_COLOR, [], area, target_position.y)


func _restore_tow() -> void:
	if is_instance_valid(_tow_car):
		_tow_car.center_of_mass = _unloaded_com
		_tow_car.center_of_mass_mode = _unloaded_mode
	_tow_car = null
	_load = 0
	drive_factor = 1


func _exit_tree() -> void:
	if _tow_car != null:
		_restore_tow()
