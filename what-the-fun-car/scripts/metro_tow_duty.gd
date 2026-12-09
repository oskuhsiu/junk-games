extends "res://scripts/haul_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const CALL := ["metro_roadside_recovery_v1", "Metro Roadside Tow", "Winch the coupe and unload at Midtown Repair."]
const PICKUP := Vector3(-66.0, 0.0, 390.0)
const STATION := Layout.REPAIR_STATIONS[0]
const UNLOAD_BAY := Rect2(STATION.entrance + Vector2(-3.0, 14.0), Vector2(6.0, 18.0))
const SHIFT_RECOVERIES := [
	[Vector2(PICKUP.x, PICKUP.z), Vector2.DOWN, 0],
	[Vector2(275.6634, 145.9134), Vector2(-0.695673, -0.718358), 0],
	[Vector2(-765.6, -239.0), Vector2.LEFT, 1],
	[Vector2(-401.6, -444.0), Vector2.LEFT, 1],
]
const COUPE_SIZE := Vector3(1.62, 0.95, 3.12)
const COUPE_CENTER := Vector3.UP * COUPE_SIZE.y * 0.5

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
		_unload_bay.position = _station.entrance + Vector2(-3.0, 14.0)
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
	_bays.append(make_bay_at(Transform3D(facing_south, Vector3(center.x, 0.12, center.y)), "UNLOAD", _unload_bay.size))


func operate(car: ArcadeCar) -> void:
	super.operate(car)
	if _phase == "winch" and _roadside_collision != null:
		_items[0].remove_child(_roadside_collision)
		_roadside_collision.queue_free()
		_roadside_collision = null


func _tow_alignment_failure(car: ArcadeCar) -> String:
	if not car.grounded or car.linear_velocity.length() * 3.6 >= 1.0:
		return "Stop before operating the winch"
	if stage == 0:
		return super._tow_alignment_failure(car)
	var drop := _tow_drop_pose(car) * AABB(COUPE_CENTER - COUPE_SIZE * 0.5, COUPE_SIZE)
	var coupe := Rect2(drop.position.x, drop.position.z, drop.size.x, drop.size.z)
	if car.global_basis.z.dot(_bays[1].global_basis.z) < 0.94 or not _unload_bay.encloses(car.road_footprint()) or not _unload_bay.encloses(coupe):
		return "Pull fully into the marked unload bay"
	return ""


func _tow_operation_message() -> String:
	return "Winch running" if stage == 0 else "Unloading coupe for handoff"


func _show_tow_order() -> void:
	var city := _track as City
	if stage == 0:
		set_target(_bays[0], "Back up to the disabled coupe", "WINCH")
		city.set_activity_destination(Vector2(_pickup_pose.origin.x, _pickup_pose.origin.z), "Disabled coupe", LINE_COLOR)
	else:
		set_target(_bays[1], "Unload at Midtown Repair" if shift_seed < 0 else "Unload the coupe", "UNLOAD")
		city.set_activity_destination(_unload_bay.get_center(), _station.name, LINE_COLOR)
