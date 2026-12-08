extends "res://scripts/haul_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const CALL := ["metro_roadside_recovery_v1", "Metro Roadside Tow", "Winch the coupe and unload at Midtown Repair."]
const PICKUP := Vector3(-66.0, 0.0, 390.0)
const STATION := Layout.REPAIR_STATIONS[0]
const UNLOAD_BAY := Rect2(STATION.entrance + Vector2(-3.0, 14.0), Vector2(6.0, 18.0))
const COUPE_SIZE := Vector3(1.62, 0.95, 3.12)
const COUPE_CENTER := Vector3.UP * COUPE_SIZE.y * 0.5

var _roadside_collision: StaticBody3D


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), PICKUP + Vector3(0.0, 0.76, 27.0))


func setup(vehicle_id: String, track: RacingTrack) -> void:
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
	_bays.append(make_bay_at(Transform3D(facing_south, PICKUP), "DISABLED COUPE", Vector2(3.7, 10.0)))
	var center := UNLOAD_BAY.get_center()
	_bays.append(make_bay_at(Transform3D(facing_south, Vector3(center.x, 0.12, center.y)), "UNLOAD", UNLOAD_BAY.size))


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
	if car.global_basis.z.dot(_bays[1].global_basis.z) < 0.94 or not UNLOAD_BAY.encloses(car.road_footprint()) or not UNLOAD_BAY.encloses(coupe):
		return "Pull fully into the marked unload bay"
	return ""


func _tow_operation_message() -> String:
	return "Winch running" if stage == 0 else "Unloading coupe for handoff"


func _show_tow_order() -> void:
	var city := _track as City
	if stage == 0:
		set_target(_bays[0], "Back up to the disabled coupe", "WINCH")
		city.set_activity_destination(Vector2(PICKUP.x, PICKUP.z), "Disabled coupe", LINE_COLOR)
	else:
		set_target(_bays[1], "Unload at Midtown Repair", "UNLOAD")
		city.set_activity_destination(STATION.entrance, STATION.name, LINE_COLOR)
