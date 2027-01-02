extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Tow = preload("res://scripts/metro_tow_duty.gd")
const Yard = preload("res://scripts/haul_yard.gd")
const CrashSite = preload("res://scripts/metro_crash_site.gd")
const TITLE := "Crane Rescue"
const VARIANTS := Tow.VARIANTS
const CARRY_POSE := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.28, 5.4))
const LIFT_EYE := Vector3.UP * 1.48
const TRANSFER_SECONDS := 2.7

var crash_rescue := false
var _pickup: Node3D
var _bay: Node3D
var _station: Dictionary
var _unload_bay: Rect2
var _coupe: Node3D
var _sling := Node3D.new()
var _roadside: StaticBody3D
var _crane: ArcadeCar
var _stowed_hook: Vector3
var _ground_pose: Transform3D
var _elapsed := 0.0


static func spawn_transform() -> Transform3D:
	return Tow.spawn_transform()


func _call_pose() -> Transform3D:
	if not district.is_empty():
		return ahead_of(incident_pose(), 21.5 if crash_rescue else (shift_seed % VARIANTS.size()) * 3.0)
	var sites := CrashSite.SITES if crash_rescue else VARIANTS
	return roadside_pose(sites[shift_seed % sites.size()])


func order_spawn() -> Transform3D:
	return ahead_of(_call_pose(), 12.0 if crash_rescue else 17.0, City.CityLayout.SPAWN.y)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var pickup_size := CrashSite.BAY_SIZE if crash_rescue else Vector2(5.0, 8.0)
	_pickup = make_bay_at(_call_pose(), "", pickup_size)
	City.Guidance.add_work_direction(_pickup, [2.7, -2.7], LINE_COLOR)
	var city := track as City
	if not district.is_empty():
		_station = facility("repair")
	elif crash_rescue:
		_station = city.crane_recovery_route(_pickup.global_position).site
	else:
		var location: Array = VARIANTS[shift_seed % VARIANTS.size()]
		_station = city.facility_by_id(City.CityLayout.REPAIR_STATIONS[location[2]].id)
	_unload_bay = City.Roads.point_bounds(City.Facilities.polygon(_station.pose, _station.bay))
	var marked_size: Vector2 = CrashSite.BAY_SIZE if crash_rescue else _station.bay.size
	var marked_pose: Transform3D = _station.bay_pose.translated_local(Vector3(0, 0.13, -2.0 if crash_rescue else 0.0))
	_bay = make_bay_at(marked_pose, "", marked_size)
	var arrows: Array[float] = [3.5, -3.0]
	if not crash_rescue:
		arrows.push_front(8.0)
	City.Guidance.add_work_direction(_bay, arrows, LINE_COLOR)
	_bay.hide()

	if crash_rescue:
		var scene := CrashSite.new(city, _pickup, 10.5)
		add_child(scene)
		_coupe = scene.coupe
		_roadside = scene.roadside
	else:
		_coupe = BAY_PARTS.comet(Yard.RED)
		add_child(_coupe)
		_coupe.global_transform = _pickup.global_transform * Transform3D(CARRY_POSE.basis, Vector3(0.0, 0.04, 6.4))
		_roadside = CrashSite.obstacle(_coupe, Tow.COUPE_SIZE)
	_ground_pose = _coupe.global_transform
	_coupe.add_child(_sling)
	var straps := BAY_PARTS.material(LINE_COLOR)
	for x: float in [-0.78, 0.78]:
		for z: float in [-0.98, 0.98]:
			BAY_PARTS.rail(_sling, Vector3(x, 0.38, z), LIFT_EYE, 0.046, straps)
	_sling.hide()
	set_target(_pickup, _pickup_instruction(), "LIFT CAR")
	city.set_activity_destination(Vector2(target_position.x, target_position.z), CrashSite.CAPTION if crash_rescue else "Disabled coupe", LINE_COLOR, [], Rect2(), target_position.y)


func _pickup_instruction() -> String:
	return "Park ahead of the wreck" if crash_rescue else "Park ahead of the disabled coupe"


func describe_work() -> String:
	return "Delivered  ·  %d/1" % work_done


func describe_quality(value: float) -> String:
	return "Lift faults  ·  %d" % roundi(value)


func is_in_unload_bay(position: Vector3) -> bool:
	return stage == 1 and in_facility_bay(_station.id, position)


func _parking_issue(car: ArcadeCar) -> String:
	if stage == 0:
		var gap := car.to_local(_coupe.global_position)
		if gap.z < 4.8:
			return _pickup_instruction()
		if crash_rescue:
			if not inside_bay(car, _pickup, CrashSite.BAY_SIZE):
				return _pickup_instruction()
		elif gap.length() > 9.0 or absf(gap.x) > 4.0:
			return _pickup_instruction()
	else:
		var truck := ArcadeCar.footprint_bounds(car.hull_footprint(), _station.pose.inverse() * car.global_transform)
		if not is_in_unload_bay(car.global_position) or not _station.bay.encloses(truck) or (crash_rescue and not inside_bay(car, _bay, CrashSite.BAY_SIZE)):
			return "Stop in the marked bay"
		if not _station.bay.encloses(Tow.coupe_bounds(_station, car.global_transform * CARRY_POSE)):
			return "Leave room behind the crane"
	if not car.grounded or car.linear_velocity.length() * 3.6 >= 1.0:
		return "Stop before setting the legs" if stage == 0 else "Stop before unloading"
	return ""


func _parked_for_work(car: ArcadeCar) -> bool:
	return _parking_issue(car).is_empty()


func operate(car: ArcadeCar) -> void:
	if completed or park_lock:
		return
	detail = _parking_issue(car)
	if not detail.is_empty():
		quality += 1.0
		return
	park_lock = true
	action_label = ""
	_elapsed = 0.0
	if stage == 0:
		_crane = car
		_stowed_hook = car.to_local(car.work_tip_world())
		_roadside.queue_free()
		objective = "LIFTING VEHICLE"
	else:
		_coupe.reparent(self)
		_ground_pose = car.global_transform * CARRY_POSE
		_ground_pose.origin.y = _bay.global_position.y
		objective = "UNLOADING VEHICLE"
	play_tool("crane_hydraulics")


func sync_cargo(car: ArcadeCar) -> void:
	if stage == 1 and not park_lock:
		car.reach_with_crane(_coupe.to_global(LIFT_EYE), 0.0)


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	if not park_lock:
		sync_cargo(car)
		if car.global_position.distance_squared_to(target_position) > 18.0 * 18.0:
			detail = ""
		else:
			detail = _parking_issue(car)
			if detail.is_empty():
				detail = "Hook aligned" if stage == 0 else "Ready to unload the coupe"
		return

	_elapsed = minf(_elapsed + delta, TRANSFER_SECONDS)
	var t := _elapsed / TRANSFER_SECONDS
	if stage == 1:
		t = 1.0 - t
	var latch := smoothstep(0.0, 0.32, t)
	var lift := smoothstep(0.32, 0.72, t)
	var swing := smoothstep(0.64, 1.0, t)
	var carried := car.global_transform * CARRY_POSE
	var lifted := _ground_pose
	lifted.origin.y = lerpf(_ground_pose.origin.y, carried.origin.y, lift)
	_coupe.global_transform = lifted.interpolate_with(carried, swing)
	_sling.visible = latch == 1.0
	var hook := _stowed_hook.slerp(car.to_local(_coupe.to_global(LIFT_EYE)), latch)
	car.reach_with_crane(car.to_global(hook), latch * (1.0 - swing))
	if _elapsed < TRANSFER_SECONDS:
		return

	park_lock = false
	stage += 1
	play_tool("hook_latch")
	if stage == 1:
		_coupe.reparent(car)
		_pickup.hide()
		_bay.show()
		drive_factor = 0.73
		set_target(_bay, "Tow the wreck to the repair bay" if crash_rescue else "Tow the coupe to the repair bay", "UNLOAD")
		(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), _station.name, LINE_COLOR, [], _unload_bay, target_position.y)
	else:
		car.set_work_pose(0.0)
		_crane = null
		drive_factor = 1.0
		work_done = 1
		completed = true


func _exit_tree() -> void:
	if is_instance_valid(_crane):
		_crane.set_work_pose(0.0)
		if _coupe.get_parent() == _crane:
			_coupe.queue_free()
