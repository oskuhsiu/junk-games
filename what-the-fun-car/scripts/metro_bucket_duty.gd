extends "res://scripts/fleet_duty.gd"

const Worksite = preload("res://scripts/civic_worksite.gd")
const City = preload("res://scripts/metro_city.gd")
const CALL := ["metro_lamp_repair_v1", "Evening Light Repair", "Repair the Old Town and Transit Quarter lamps. Match each height and stow before driving."]
const LAMP_NAMES := ["Old Town Corner", "Transit Crosswalk"]
const LAMP_ASSIGNMENTS := [[0], [1], [0, 1], [1, 0]]
const BAY_SIZE := Vector2(4.8, 10.4)
const PARK_SPEED := 1.0 / 3.6
const PARKING_HINT_RADIUS := 8.0
const REPAIR_TOLERANCE := 0.26
const BAY_POSES := [
	Transform3D(Basis.IDENTITY, Vector3(-433.2, 0.0, 128.4)),
	Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-349.4, 0.0, -346.2)),
]

var site := Worksite.new()
var _boom := 0.0
var _boom_moving := false
var _held_direction := 0.0
var _repair_done := false
var _lamp_order: Array = [0, 1]


static func spawn_transform() -> Transform3D:
	return BAY_POSES[0].translated(Vector3(0.0, 0.76, 18.0))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var camera := get_viewport().get_camera_3d()
	if camera:
		tree_exiting.connect(camera.set_environment.bind(camera.environment), CONNECT_ONE_SHOT)
		camera.environment = site.evening_environment(get_world_3d().environment)
	var city := _track as City
	if shift_seed >= 0:
		_lamp_order = LAMP_ASSIGNMENTS[shift_seed % LAMP_ASSIGNMENTS.size()]
	for index: int in _lamp_order:
		var bay := make_bay_at(BAY_POSES[index], AppLocale.t(LAMP_NAMES[index]), BAY_SIZE)
		City.Guidance.add_work_direction(bay, [3.5], LINE_COLOR)
		site.bays.append(bay)
		site.add_faulty_lamp(city.bucket_lamps[index], self)
	for index in BAY_POSES.size():
		if index not in _lamp_order:
			site.add_faulty_lamp(city.bucket_lamps[index], self)
			site.light_lamp(site.lamps.size() - 1)
			site.lamps.pop_back()
			site.glows.pop_back()
	_show_bucket_target()


func _show_bucket_target() -> void:
	set_target(site.bays[stage], "Stop inside the lamp bay first", "DEPLOY")
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), LAMP_NAMES[_lamp_order[stage]], LINE_COLOR)


func _parked_for_bucket(car: ArcadeCar) -> bool:
	return _bucket_parking_issue(car).is_empty()


func _bucket_parking_issue(car: ArcadeCar) -> String:
	var center := site.bays[stage].global_position
	var size := BAY_SIZE if _lamp_order[stage] == 0 else Vector2(BAY_SIZE.y, BAY_SIZE.x)
	var bay := Rect2(Vector2(center.x, center.z) - size * 0.5, size)
	if not bay.encloses(car.road_footprint()):
		return "Fit the truck inside the bay"
	return "" if car.grounded and car.linear_velocity.length_squared() < PARK_SPEED * PARK_SPEED else "Stop before deploying the bucket"


func _bucket_target_height() -> float:
	return site.lamps[stage].global_position.y - site.bays[stage].global_position.y


func describe_work() -> String:
	return "Lamps lit  ·  %d/%d" % [work_done, site.bays.size()]


func describe_quality(value: float) -> String:
	return "Height errors  ·  %d" % roundi(value)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if completed or _repair_done:
		return
	if not park_lock:
		var offset := car.global_position - target_position
		if Vector2(offset.x, offset.z).length_squared() <= PARKING_HINT_RADIUS * PARKING_HINT_RADIUS:
			var issue := _bucket_parking_issue(car)
			detail = "Ready to deploy" if issue.is_empty() else issue
		else:
			detail = AppLocale.t("Lamp height") + "  %.1f m" % _bucket_target_height()
		return
	var input := throttle_input - brake_input
	var previous := _boom
	var target := _bucket_target_height()
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	if signf(input) != _held_direction:
		_held_direction = 0.0
		var before := height
		_boom = clampf(_boom + input * delta * 0.32, 0, 1)
		car.set_work_pose(_boom)
		height = car.work_tip_world().y - site.bays[stage].global_position.y
		if (before < target and height >= target) or (before > target and height <= target):
			_boom = lerpf(previous, _boom, inverse_lerp(before, height, target))
			car.set_work_pose(_boom)
			height = target
			_held_direction = signf(input)
	var moving := not is_equal_approx(_boom, previous)
	if moving != _boom_moving:
		if moving:
			play_tool("basket_motor", 176, 238, 0.43, 0.10, true)
		else:
			stop_tool()
	_boom_moving = moving
	detail = AppLocale.t("Gas up / Brake down") + "  ·  %.2f / %.2f m" % [height, target]
	if absf(height - target) <= REPAIR_TOLERANCE:
		objective = "Ready to repair"
	elif moving:
		objective = "Raise the bucket to the marked height" if height < target else "Lower the bucket to the marked height"


func operate(car: ArcadeCar) -> void:
	if completed:
		return
	if not park_lock:
		var issue := _bucket_parking_issue(car)
		if not issue.is_empty():
			detail = issue
			return
		park_lock = true
		_held_direction = 0.0
		site.bays[stage].get_node("BaySign").hide()
		action_label = "REPAIR LAMP"
		objective = "Raise the bucket to the marked height"
		play_tool("basket_deploy", 102, 280, 0.36)
		return
	if _repair_done:
		car.set_work_pose(0)
		_boom = 0
		_repair_done = false
		park_lock = false
		stage += 1
		play_tool("basket_stow", 252, 96, 0.42)
		if stage == site.bays.size():
			completed = true
		else:
			_show_bucket_target()
		return
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	if absf(height - _bucket_target_height()) > REPAIR_TOLERANCE:
		quality += 1
		objective = "Wrong height. Adjust and retry"
		return
	site.light_lamp(stage)
	work_done += 1
	_repair_done = true
	_boom_moving = false
	action_label = "STOW BUCKET"
	objective = "Stow the bucket before driving"
	detail = "Lamp restored"
	play_tool("lamp_chime", 680, 1190, 0.48, 0.025)
