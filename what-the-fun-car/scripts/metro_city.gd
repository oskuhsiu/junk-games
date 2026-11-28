extends "res://scripts/port_alder.gd"

const CityLayout = preload("res://scripts/metro_city_layout.gd")
const CityScenery = preload("res://scripts/metro_city_scenery.gd")
const CityActors = preload("res://scripts/metro_city_actors.gd")

const LOOKOUT_RADIUS := 13.0

var actors: CityActors


func _ready() -> void:
	road_width = 22.0
	CityScenery.new().build(self)
	actors = CityActors.new()
	add_child(actors)
	var cargo: Array[Dictionary] = [
		{"kind": "cone", "point": Vector2(68.2, 86.0), "yaw": 0.0},
		{"kind": "cone", "point": Vector2(68.2, 82.0), "yaw": 0.2},
		{"kind": "sign", "point": Vector2(69.0, 78.0), "yaw": 0.0},
		{"kind": "crate", "point": Vector2(3.1, 22.0), "yaw": 0.3},
		{"kind": "cone", "point": Vector2(-3.1, -18.0), "yaw": 0.0},
		{"kind": "drum", "point": Vector2(118.2, 32.0), "yaw": 0.4},
		{"kind": "crate", "point": Vector2(-118.2, 86.0), "yaw": -0.2},
		{"kind": "tire", "point": Vector2(-124.2, -24.0), "yaw": 0.5},
		{"kind": "cone", "point": Vector2(-53.5, 102.0), "yaw": 0.1},
		{"kind": "drum", "point": Vector2(32.0, -51.5), "yaw": 0.0},
	]
	_build_road_objects(cargo)


func destination_lines() -> Array:
	return CityLayout.minimap_lines()


func destination_shore() -> Array:
	return CityLayout.shore_outline()


func destination_bounds() -> Rect2:
	return CityLayout.BOUNDS


func flight_start_position() -> Vector3:
	return Vector3(60.0, 88.0, 205.0)


func flight_bounds() -> Rect2:
	return CityLayout.BOUNDS.grow(110.0)


func flight_landmark_altitude() -> float:
	return 132.0


func district_at(point: Vector2) -> String:
	return CityLayout.district_at(point)


func get_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, CityLayout.SPAWN)


func get_airfield_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, CityLayout.AIRFIELD_SPAWN)


func ground_height(_point: Vector2) -> float:
	return 0.0


func near_plaza_lookout(car_pos: Vector3) -> bool:
	return Vector2(car_pos.x, car_pos.z).distance_to(Vector2(CityLayout.PLAZA_LOOKOUT.x, CityLayout.PLAZA_LOOKOUT.z)) <= LOOKOUT_RADIUS


func update_city(player_pos: Vector3, delta: float) -> void:
	if actors != null:
		actors.step_city(delta, player_pos)


func reset_road_props() -> void:
	super.reset_road_props()
	if actors != null:
		actors.reset_actors()
