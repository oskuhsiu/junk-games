extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const CrashSite = preload("res://scripts/metro_crash_site.gd")
const TITLE := "Patient Transfer"
const START := Vector3(-332.0, 0.76, 157.6)
const PICKUP := Vector3(-298.0, 0.11, 169.0)
const PICKUP_APRON := Rect2(-316.0, 164.0, 33.0, 12.5)
const PICKUP_APPROACH := Rect2(-318.0, 155.0, 35.0, 21.5)
const PICKUP_NAME := "Old Town Pickup"
const VARIANTS := CrashSite.SITES + [
	[Vector2(PICKUP.x, PICKUP.z), Vector2.RIGHT, PICKUP_NAME],
]
const HOSPITAL := Vector3(-212.0, 0.045, 317.0)
const HOSPITAL_NAME := "Metro Hospital"
const ROUTE_DIRECTIONS := "Short · Market Passage\nWide · Arts Diagonal via Foundry"
const BAY_SIZE := Vector2(5.4, 13.2)
const PARK_SPEED := 1.5 / 3.6
const SCENE_RADIUS := 12.0
const STRETCHER_SPEED := 4.2
const REAR_CLEARANCE := 3.25
const ER_ALIGNMENT := cos(PI / 6.0)
const HARD_BRAKE_INPUT := 0.72
const BRAKE_RELEASE_INPUT := 0.35
const HARD_BRAKE_SPEED_KPH := 24.0
const ROUGH_IMPACT_SPEED := 2.5
const ROUGH_WARNING_SECONDS := 2.0

enum Phase { PICKUP, TRANSFER, DELIVERED }

var crash_rescue := false
var _bay_size := BAY_SIZE
var _pickup_bay: Node3D
var _hospital_bay: Node3D
var _hospital: Dictionary
var _pickup_approach := PICKUP_APPROACH
var _transfer_directions := ROUTE_DIRECTIONS
var _route_signs: Node3D
var _warning_remaining := 0.0
var _hard_brake_held := false
var _rough_merge_remaining := 0.0
var _stretcher_path := Curve3D.new()
var _stretcher_start := Basis.IDENTITY
var _stretcher_end := Basis.IDENTITY
var _stretcher_distance := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), START)


func order_spawn() -> Transform3D:
	var pickup := _pickup_pose()
	return spawn_transform() if pickup.origin.is_equal_approx(PICKUP) else ahead_of(pickup, -17.0, START.y)


func _legacy_location() -> Array:
	var sites := CrashSite.SITES if crash_rescue else VARIANTS
	return sites[shift_seed % sites.size()]


func _pickup_pose() -> Transform3D:
	return roadside_pose(_legacy_location(), PICKUP.y) if district.is_empty() else incident_pose()


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var pickup_pose := _pickup_pose()
	var pickup_name: String
	if district.is_empty():
		pickup_name = _legacy_location()[2]
		_hospital = City.Facilities.by_id("metro_hospital")
	else:
		pickup_name = district + " · Medical tent"
		_hospital = facility("er")
	if crash_rescue:
		pickup_name = CrashSite.CAPTION
		_bay_size.x = CrashSite.BAY_SIZE.x
	var apron := Rect2(-5.0, -15.0, PICKUP_APRON.size.y, PICKUP_APRON.size.x)
	if pickup_name != PICKUP_NAME:
		apron.position = Vector2(-5.5, -16.5)
		var approach := Rect2(-15.0, apron.position.y, 22.0, apron.size.y)
		_pickup_approach = MetroCityRoads.point_bounds(City.Facilities.polygon(pickup_pose, approach))
		_transfer_directions = "Follow the route · " + _hospital.name if _hospital.outer else "Follow the route to Metro Hospital"
	_pickup_bay = make_bay_at(pickup_pose, AppLocale.t(pickup_name), _bay_size)
	if not _hospital.outer:
		if crash_rescue:
			apron.size.x += 3.0
		var apron_center := apron.get_center()
		BAY_PARTS.block(_pickup_bay, Vector3(apron_center.x, -0.025, apron_center.y), Vector3(apron.size.x, 0.05, apron.size.y), Color("4e585d"))
	_hospital_bay = make_bay_at(_hospital.bay_pose, AppLocale.t(_hospital.name), _hospital.bay.size if _hospital.outer else _bay_size)
	if _hospital.outer:
		City.Guidance.add_work_direction(_hospital_bay, [-4.0, 0.0, 4.0], LINE_COLOR).position.y = 0.11
	_world = SCENERY.new()
	add_child(_world)
	var tent_pose := pickup_pose.rotated_local(Vector3.UP, PI)
	if crash_rescue:
		tent_pose.origin += pickup_pose.basis.x * (1.85 if district == "North Heights" else 3.0)
	_world.setup_medical_sites(tent_pose, _hospital)
	_route_signs = Node3D.new()
	add_child(_route_signs)
	if pickup_name == PICKUP_NAME:
		for route: Array in [[Vector3(-239, 3.2, 169), "Short · Market Passage"], [Vector3(-217, 3.2, 155), "Wide · Arts Diagonal"]]:
			var sign := Label3D.new()
			sign.position = route[0]
			sign.text = AppLocale.t(route[1])
			sign.pixel_size = 0.022
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.modulate = LINE_COLOR
			sign.outline_modulate = Color("163842")
			_route_signs.add_child(sign)
	_route_signs.hide()
	if crash_rescue:
		add_child(CrashSite.new(track as City, _pickup_bay))
		wants_siren = true
	_guide_to(_pickup_bay, pickup_name, "Pick up the injured driver" if crash_rescue else "Pick up the patient", "PICK UP")
	detail = "Stop in the marked bay"


func describe_work() -> String:
	return ["Awaiting patient", "Patient aboard", "Patient delivered"][stage]


func describe_quality(value: float) -> String:
	return "Rough events  ·  %d" % roundi(value)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if park_lock:
		_advance_stretcher(delta)
		return
	if stage == Phase.PICKUP:
		var near_pickup := car.global_position.distance_squared_to(_pickup_bay.global_position) < SCENE_RADIUS * SCENE_RADIUS
		detail = _parking_detail(_pickup_bay, car, "Ready to pick up") if near_pickup else "Stop in the marked bay"
		return
	if stage != Phase.TRANSFER:
		return
	_rough_merge_remaining = maxf(0.0, _rough_merge_remaining - delta)
	_warning_remaining = maxf(0.0, _warning_remaining - delta)
	var hard_brake := not _hard_brake_held and brake_input >= HARD_BRAKE_INPUT and car.speed_kph >= HARD_BRAKE_SPEED_KPH
	if hard_brake:
		_hard_brake_held = true
		_warn_rough_event()
	elif brake_input < BRAKE_RELEASE_INPUT:
		_hard_brake_held = false
	var near_hospital := car.global_position.distance_squared_to(_hospital_bay.global_position) < SCENE_RADIUS * SCENE_RADIUS
	wants_siren = not near_hospital
	objective = "Rough ride · " + _hospital.name if _warning_remaining > 0.0 else _hospital.name
	detail = _parking_detail(_hospital_bay, car, "Ready to hand off") if near_hospital else _transfer_directions


func _parked_for_work(car: ArcadeCar) -> bool:
	var bay := _pickup_bay if stage == Phase.PICKUP else _hospital_bay
	return _parking_rejection(bay, car).is_empty()


func operate(car: ArcadeCar) -> void:
	if park_lock or completed or not _parked_for_work(car):
		return
	var picking_up := stage == Phase.PICKUP
	var patient := _world._patient
	var site := patient.global_transform if picking_up else _world._handoff.global_transform
	var rear := car.global_basis.z.slide(Vector3.UP).normalized()
	var behind := car.global_position + rear * REAR_CLEARANCE
	behind.y = site.origin.y
	var side := Vector3.UP.cross(rear)
	var turn := behind + side * signf((site.origin - behind).dot(side)) * 2.6
	if not picking_up and _hospital.outer:
		turn = _hospital.pose * _hospital.anchors.stretcher
		if (turn - behind).dot(rear) < 0.0:
			turn = behind.lerp(site.origin, 0.5)
	var inside := behind - rear * 1.4 + Vector3.UP * 0.28
	var ambulance_pose := Basis.looking_at(rear)
	var path := PackedVector3Array([site.origin, turn, behind, inside])
	if not picking_up:
		path.reverse()
	_stretcher_path.clear_points()
	for point in path:
		_stretcher_path.add_point(point)
	_stretcher_start = site.basis if picking_up else ambulance_pose
	_stretcher_end = ambulance_pose if picking_up else site.basis
	_stretcher_distance = 0.0
	patient.global_transform = Transform3D(_stretcher_start, path[0])
	patient.show()
	park_lock = true
	wants_siren = false
	action_label = ""
	detail = "Loading the patient" if picking_up else "Handing off the patient"


func _advance_stretcher(delta: float) -> void:
	var length := _stretcher_path.get_baked_length()
	_stretcher_distance = minf(length, _stretcher_distance + STRETCHER_SPEED * delta)
	var pose := _stretcher_start.slerp(_stretcher_end, _stretcher_distance / length)
	_world._patient.global_transform = Transform3D(pose, _stretcher_path.sample_baked(_stretcher_distance))
	if _stretcher_distance < length:
		return
	park_lock = false
	if stage == Phase.PICKUP:
		stage = Phase.TRANSFER
		_world._patient.hide()
		_route_signs.visible = _route_signs.get_child_count() > 0
		wants_siren = true
		_guide_to(_hospital_bay, _hospital.name, _hospital.name, "HAND OFF")
		detail = _transfer_directions
	else:
		stage = Phase.DELIVERED
		work_done = 1
		completed = true
		_route_signs.hide()


func register_impact(impact: float) -> void:
	if stage == Phase.TRANSFER and not park_lock and impact > ROUGH_IMPACT_SPEED:
		_warn_rough_event()


func _warn_rough_event() -> void:
	if _rough_merge_remaining > 0.0:
		return
	quality += 1.0
	_warning_remaining = ROUGH_WARNING_SECONDS
	_rough_merge_remaining = ArcadeCar.IMPACT_COOLDOWN


func _parking_detail(bay: Node3D, car: ArcadeCar, ready: String) -> String:
	var rejection := _parking_rejection(bay, car)
	return ready if rejection.is_empty() else rejection


func _parking_rejection(bay: Node3D, car: ArcadeCar) -> String:
	if bay == _hospital_bay and _hospital.outer:
		if not in_facility_bay(_hospital.id, car.global_position):
			return "Pull up by the medical bay"
		if car.global_basis.z.dot(bay.global_basis.z) < ER_ALIGNMENT:
			return "Back up to the ER entrance"
		if (_world._handoff.global_position - car.global_position).dot(car.global_basis.z) < REAR_CLEARANCE:
			return "Move forward a little"
	elif not inside_bay(car, bay, _bay_size):
		return "Pull up by the medical bay"
	if not car.grounded or car.linear_velocity.length_squared() >= PARK_SPEED * PARK_SPEED:
		return "Stop in the marked bay"
	return ""


func _guide_to(bay: Node3D, caption: String, instruction: String, action: String) -> void:
	set_target(bay, instruction, action)
	var city := _track as City
	var point := Vector2(target_position.x, target_position.z)
	var area := _pickup_approach if bay == _pickup_bay else MetroCityRoads.point_bounds(_hospital.footprint)
	city.set_activity_destination(point, caption, LINE_COLOR, [], area, target_position.y)
