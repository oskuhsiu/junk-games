extends Node3D

const Bodywork = preload("res://assets/cars/vehicle_bodywork.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const CRANE_RADIUS := 0.52
const CARRY_HEIGHT := 1.55
const ROAD_SPEED := 19.0
const ALIGN_SECONDS := 1.6

enum Phase { APPROACHING, LIFTING, TRANSPORTING, BACKING_IN, UNLOADING }
const CAPTIONS := ["CRANE ARRIVING", "LIFTING VEHICLE", "TOWING TO REPAIR", "ENTERING REPAIR BAY", "UNLOADING VEHICLE"]

var phase := Phase.APPROACHING
var station_name: String
var car: ArcadeCar
var _crane: Bodywork
var _route := Curve2D.new()
var _route_length: float
var _route_end_direction: Vector2
var _road_bay_entry: Vector2
var _unload: Vector2
var _span: float
var _roof: float
var _wheel_spin := 0.0
var _offset: float
var _pickup_offset: float
var _stage_time := 0.0
var _beacon_time := 0.0
var _wreck_pose: Transform3D
var _alignment_pose: Transform3D
var _alignment_direction: Vector2
var _stowed_hook: Vector3
var _beacons: Array[MeshInstance3D] = []
var _from_accident := false
var _car_layer: int
var _car_mask: int


static func add_beacons(truck: Bodywork) -> Array[MeshInstance3D]:
	var lights: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		var light := Parts.block(truck.body, Vector3(side * 0.76, 2.40, 1.74), Vector3(0.26, 0.19, 0.27), Color("ffbb42"))
		light.name = "CraneBeaconL" if side < 0 else "CraneBeaconR"
		var finish := light.material_override as StandardMaterial3D
		finish.emission_enabled = true
		finish.emission = Color("ff9926")
		lights.append(light)
	return lights


func setup(vehicle: ArcadeCar, dispatch: Dictionary, onsite: Bodywork = null) -> void:
	car = vehicle
	station_name = dispatch.site.name
	if onsite == null:
		_crane = Bodywork.new(Bodywork.Kind.MOBILE_CRANE, CRANE_RADIUS, Color("f3a434"))
		add_child(_crane.model)
		_beacons = add_beacons(_crane)
	else:
		_crane = onsite
		_from_accident = true
		_crane.model.reparent(self, false)
		_crane.model.transform = Transform3D.IDENTITY
		_crane.set_work_pose(0.0)
		_beacons.append(_crane.body.get_node("CraneBeaconL"))
		_beacons.append(_crane.body.get_node("CraneBeaconR"))
		phase = Phase.LIFTING
	_stowed_hook = to_local(_crane.work_tip.global_position)
	var hull := car._road_hull.shape as BoxShape3D
	_span = 3.65 + hull.size.z * 0.5 + absf(car._road_hull.position.z)
	_roof = car._road_hull.position.y + hull.size.y * 0.5
	_wreck_pose = car.global_transform
	_car_layer = car.collision_layer
	_car_mask = car.collision_mask
	car.collision_layer = 0
	car.collision_mask = 0
	car.freeze = true
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.speed_kph = 0.0
	car.set_controls(0.0, 0.0, 1.0)
	car.set_physics_process(false)
	var points: PackedVector2Array = dispatch.path
	_road_bay_entry = points[-1]
	var unload: Vector3 = dispatch.site.pose * dispatch.site.anchors.unload
	_unload = Vector2(unload.x, unload.z)
	_route_end_direction = points[-2].direction_to(points[-1])
	_route.add_point(points[0])
	for i in range(1, points.size() - 1):
		var point := points[i]
		var before := point.move_toward(points[i - 1], minf(5.0, point.distance_to(points[i - 1]) * 0.36))
		var after := point.move_toward(points[i + 1], minf(5.0, point.distance_to(points[i + 1]) * 0.36))
		_route.add_point(before, Vector2.ZERO, (point - before) * (2.0 / 3.0))
		_route.add_point(after, (point - after) * (2.0 / 3.0))
	_route.add_point(_road_bay_entry)
	_route_length = _route.get_baked_length()
	_pickup_offset = minf(_span, _route_length - 1.0)
	_offset = _pickup_offset + (26.0 if phase == Phase.APPROACHING else 0.0)
	global_transform = _road_pose(_offset, 0.04, true)
	refresh_beacons()


func refresh_beacons() -> void:
	var flash: bool = not _from_accident or get_parent().crash_effect_intensity > 0.0
	for i in _beacons.size():
		var finish := _beacons[i].material_override as StandardMaterial3D
		finish.emission_energy_multiplier = 2.7 if flash and int(_beacon_time * 5.0) % 2 == i else 0.18


func advance(delta: float) -> bool:
	_stage_time += delta
	_beacon_time += delta
	refresh_beacons()
	var last_position := global_position
	match phase:
		Phase.APPROACHING:
			_offset = move_toward(_offset, _pickup_offset, delta * 9.0)
			global_transform = _road_pose(_offset, 0.04, true)
			if _offset == _pickup_offset:
				phase = Phase.LIFTING
				_stage_time = 0.0
		Phase.LIFTING:
			var gain := smoothstep(0.68, 2.05, _stage_time)
			var to_road := smoothstep(1.75, 3.25, _stage_time)
			var carried := _road_pose(_offset - _span, CARRY_HEIGHT)
			var lifted := _wreck_pose
			lifted.origin.y += maxf(carried.origin.y - _wreck_pose.origin.y, 1.05) * gain
			car.global_transform = lifted.interpolate_with(carried, to_road)
			var stowed := global_transform * _stowed_hook
			var hook := stowed.lerp(_car_hook(), smoothstep(0.0, 0.68, _stage_time))
			_crane.reach_with_crane(to_local(hook), smoothstep(0.0, 0.65, _stage_time) * (1.0 - to_road))
			if _stage_time >= 3.25:
				phase = Phase.TRANSPORTING
				_stage_time = 0.0
		Phase.TRANSPORTING:
			var speed := minf(lerpf(4.2, ROAD_SPEED, smoothstep(2.0, 27.0, _offset - _pickup_offset)), lerpf(4.2, ROAD_SPEED, smoothstep(2.0, 27.0, _route_length - _offset)))
			_offset = move_toward(_offset, _route_length, speed * delta)
			global_transform = _road_pose(_offset, 0.04, true)
			car.global_transform = _road_pose(_offset - _span, CARRY_HEIGHT)
			_crane.reach_with_crane(to_local(_car_hook()), 0.0)
			if _offset == _route_length:
				_alignment_pose = car.global_transform
				_alignment_direction = _route_end_direction
				phase = Phase.BACKING_IN
				_stage_time = 0.0
		Phase.BACKING_IN:
			var align := smoothstep(0.0, ALIGN_SECONDS, _stage_time)
			var backward := _road_bay_entry.direction_to(_unload)
			var stop := _unload - backward * _span
			var approach := clampf((_stage_time - ALIGN_SECONDS) * 4.2, 0.0, _road_bay_entry.distance_to(stop))
			var forward := _alignment_direction.rotated(_alignment_direction.angle_to(-backward) * align)
			global_transform = _pose(_road_bay_entry + backward * approach, forward, 0.04, true)
			var carried := _pose(Vector2(position.x, position.z) - forward * _span, forward, CARRY_HEIGHT)
			var aligned := _pose(_road_bay_entry - _alignment_direction * _span, _alignment_direction, CARRY_HEIGHT)
			car.global_transform = carried
			car.global_position += (_alignment_pose.origin - aligned.origin) * (1.0 - align)
			_crane.reach_with_crane(to_local(_car_hook()), 0.0)
			if Vector2(position.x, position.z).is_equal_approx(stop):
				phase = Phase.UNLOADING
				_stage_time = 0.0
		Phase.UNLOADING:
			car.global_position.y = Roads.ground_height(_unload) + lerpf(CARRY_HEIGHT, Layout.SPAWN.y, smoothstep(0.0, 1.56, _stage_time))
			var retract := smoothstep(1.56, 2.42, _stage_time)
			_crane.reach_with_crane(to_local(_car_hook()).lerp(_stowed_hook, retract), 0.0)
			if _stage_time >= 2.42:
				return true
	if phase != Phase.APPROACHING:
		PhysicsServer3D.body_set_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, car.global_transform)
	var rolled := (global_position - last_position).dot(global_basis.z)
	_wheel_spin = fposmod(_wheel_spin + rolled / CRANE_RADIUS, TAU)
	for wheel_name: String in Parts.WHEEL_NAMES:
		(_crane.model.get_node(wheel_name) as Node3D).rotation.x = _wheel_spin
	_crane.update_motion(rolled)
	return false


func release_car() -> void:
	car.collision_layer = _car_layer
	car.collision_mask = _car_mask


func _road_pose(offset: float, height: float, crane := false) -> Transform3D:
	var sample := _sample_road(offset)
	var ahead := _sample_road(offset + 0.7)
	var behind := _sample_road(offset - 0.7)
	var rise := Roads.ground_height(ahead) - Roads.ground_height(behind)
	var direction := Vector3(ahead.x - behind.x, rise, ahead.y - behind.y)
	var origin := Vector3(sample.x, Roads.ground_height(sample) + height, sample.y)
	return Transform3D(Basis.looking_at(direction, Vector3.UP, crane), origin)


func _sample_road(offset: float) -> Vector2:
	if offset < 0.0:
		return _route.get_point_position(0) + _route.sample_baked(0.7).direction_to(_route.get_point_position(0)) * -offset
	if offset > _route_length:
		return _road_bay_entry + _route_end_direction * (offset - _route_length)
	return _route.sample_baked(offset)


func _pose(point: Vector2, heading: Vector2, height: float, crane := false) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(heading.x, 0.0, heading.y), Vector3.UP, crane), Vector3(point.x, Roads.ground_height(point) + height, point.y))


func _car_hook() -> Vector3:
	return car.global_position + Vector3.UP * (_roof + 0.14)
