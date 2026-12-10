extends "res://scripts/haul_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const CALL := ["metro_roadside_recovery_v1", "Metro Roadside Tow", "Winch the coupe and unload at Midtown Repair."]
const PICKUP := Vector3(-66.0, 0.0, 390.0)
const STATION := Layout.REPAIR_STATIONS[0]
const UNLOAD_BAY := Rect2(STATION.entrance + Layout.REPAIR_BAY.position, Layout.REPAIR_BAY.size)
const SHIFT_RECOVERIES := [
	[Vector2(PICKUP.x, PICKUP.z), Vector2.DOWN, 0],
	[Vector2(275.6634, 145.9134), Vector2(-0.695673, -0.718358), 0],
	[Vector2(-765.6, -239.0), Vector2.LEFT, 1],
	[Vector2(-401.6, -444.0), Vector2.LEFT, 1],
]
const COUPE_SIZE := Vector3(1.62, 0.95, 3.12)
const COUPE_CENTER := Vector3.UP * COUPE_SIZE.y * 0.5
const WINCH_HALF_WIDTH := 1.6
const WINCH_REACH := 4.5
const BED_ALIGNMENT := cos(deg_to_rad(30.0))

var _roadside_collision: StaticBody3D
var _pickup_pose := Transform3D(Basis(Vector3.UP, PI), PICKUP)
var _station := STATION
var _unload_bay := UNLOAD_BAY


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), PICKUP + Vector3(0.0, 0.76, 27.0))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	if shift_seed >= 0:
		var location: Array = SHIFT_RECOVERIES[shift_seed % SHIFT_RECOVERIES.size()]
		var point: Vector2 = location[0]
		var direction: Vector2 = location[1]
		_pickup_pose = Transform3D(Basis.looking_at(Vector3(direction.x, 0.0, direction.y)), Vector3(point.x, 0.0, point.y))
		_station = Layout.REPAIR_STATIONS[location[2]]
		_unload_bay.position = _station.entrance + Layout.REPAIR_BAY.position
	super.setup(vehicle_id, track)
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
	var facing_south := Basis(Vector3.UP, PI)
	_bays.append(make_bay_at(_pickup_pose, "DISABLED COUPE", Vector2(3.7, 10.0)))
	var center := _unload_bay.get_center()
	var bay := make_bay_at(Transform3D(facing_south, Vector3(center.x, 0.12, center.y)), AppLocale.t("UNLOAD"), _unload_bay.size)
	_bays.append(bay)
	City.Guidance.add_work_direction(bay, [8.0, 3.5, -3.0], LINE_COLOR)
	City.Guidance.add_work_direction(_bays[0], [-4.2], LINE_COLOR)
	bay.hide()


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	super.advance(delta, car, brake_input)
	if stage == 1 and _phase.is_empty() and _unload_bay.grow(3.0).has_point(Vector2(car.global_position.x, car.global_position.z)):
		var issue := _tow_alignment_failure(car)
		detail = "Ready to unload the coupe" if issue.is_empty() else issue


func operate(car: ArcadeCar) -> void:
	super.operate(car)
	if _phase == "winch" and _roadside_collision != null:
		_items[0].remove_child(_roadside_collision)
		_roadside_collision.queue_free()
		_roadside_collision = null


func is_in_unload_bay(position: Vector3) -> bool:
	return stage == 1 and _unload_bay.has_point(Vector2(position.x, position.z))


func _tow_alignment_failure(car: ArcadeCar) -> String:
	if not car.grounded or car.linear_velocity.length() * 3.6 >= 1.0:
		return "Stop before unloading" if stage == 1 else "Stop before operating the winch"
	if stage == 0:
		var nose := _items[0].to_global(Vector3(0, 0.35, 1.53))
		var gap := car.to_local(nose) - car.to_local(car.work_tip_world())
		if car.global_basis.z.dot(_pickup_pose.basis.z) < BED_ALIGNMENT or absf(gap.x) > WINCH_HALF_WIDTH \
			or gap.z < 0.0 or gap.z > WINCH_REACH:
			return "Align the rear of the bed inside the marked bay"
		return ""
	if not is_in_unload_bay(car.global_position) or absf(car.global_basis.z.dot(_bays[1].global_basis.z)) < BED_ALIGNMENT:
		return "Align with the unload arrows"
	var drop := _tow_drop_pose(car) * AABB(COUPE_CENTER - COUPE_SIZE * 0.5, COUPE_SIZE)
	var coupe := Rect2(drop.position.x, drop.position.z, drop.size.x, drop.size.z)
	var apron := Rect2(Vector2(_unload_bay.position.x, _station.entrance.y), Vector2(_unload_bay.size.x, Layout.REPAIR_BAY.end.y))
	return "" if apron.encloses(car.road_footprint().merge(coupe)) else "Leave room behind the truck"


func _tow_operation_message() -> String:
	return "Winch running" if stage == 0 else "Unloading coupe for handoff"


func _show_tow_order() -> void:
	var city := _track as City
	if stage == 0:
		set_target(_bays[0], "Back up to the disabled coupe", "WINCH")
		city.set_activity_destination(Vector2(_pickup_pose.origin.x, _pickup_pose.origin.z), "Disabled coupe", LINE_COLOR)
	else:
		_bays[1].show()
		set_target(_bays[1], "Unload at Midtown Repair" if shift_seed < 0 else "Unload the coupe", "UNLOAD")
		city.set_activity_destination(_unload_bay.get_center(), _station.name, LINE_COLOR)
