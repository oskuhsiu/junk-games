extends "res://scripts/fleet_duty.gd"

const Worksite = preload("res://scripts/civic_worksite.gd")
const City = preload("res://scripts/metro_city.gd")
const TITLE := "Evening Light Repair"
const LAMP_NAMES := ["Old Town Corner", "Transit Crosswalk"]
const VARIANTS := [[0], [1], [0, 1], [1, 0]]
const BAY_SIZE := Vector2(4.8, 10.4)
const PARK_SPEED := 1.0 / 3.6
const PARKING_HINT_RADIUS := 8.0
const BAY_POSES := [
	Transform3D(Basis.IDENTITY, Vector3(-433.2, 0.0, 128.4)),
	Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-349.4, 0.0, -346.2)),
]

var site := Worksite.new()
var _lift := Lift.new()
var _boom_moving := false
var _repair_done := false
var _lamp_order: Array


static func spawn_transform() -> Transform3D:
	return BAY_POSES[0].translated(Vector3(0.0, 0.76, 18.0))


func order_spawn() -> Transform3D:
	if district.is_empty():
		return spawn_transform()
	return roadworks_pose(VARIANTS[shift_seed % VARIANTS.size()][0], 16.0, 0.76, 4.7)


func _lamp_name(index: int) -> String:
	return LAMP_NAMES[index] if district.is_empty() else district + (" · A" if index == 0 else " · B")


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var city := _track as City
	var camera := get_viewport().get_camera_3d()
	if camera:
		tree_exiting.connect(camera.set_environment.bind(camera.environment), CONNECT_ONE_SHOT)
		if city.bucket_evening == null:
			city.bucket_evening = site.evening_environment(get_world_3d().environment)
		camera.environment = city.bucket_evening
	_lamp_order = VARIANTS[shift_seed % VARIANTS.size()]
	if not district.is_empty() and _lamp_order.size() == 1:
		_lamp_order = [_lamp_order[0], 1 - _lamp_order[0]]
	for index: int in _lamp_order:
		var pose: Transform3D = BAY_POSES[index] if district.is_empty() else roadworks_pose(index, 0.0, 0.0, 2.7)
		var bay := make_bay_at(pose, AppLocale.t(_lamp_name(index)), BAY_SIZE)
		City.Guidance.add_work_direction(bay, [3.5], LINE_COLOR)
		site.bays.append(bay)
		var lens := city.bucket_lamps[City.CityLayout.lamp_index(district, index)]
		var glow := Worksite.lamp_glow(lens, self) if district.is_empty() else lens.get_node("Glow") as OmniLight3D
		site.add_faulty_lamp(lens, glow)
	if _lamp_order.size() == 1:
		Worksite.lamp_glow(city.bucket_lamps[1 - _lamp_order[0]], self)
	_show_bucket_target()


func _exit_tree() -> void:
	for index in site.lamps.size():
		site.light_lamp(index)


func _show_bucket_target() -> void:
	set_target(site.bays[stage], "Stop inside the lamp bay first", "DEPLOY")
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), _lamp_name(_lamp_order[stage]), LINE_COLOR, [], Rect2(), target_position.y)


func _parked_for_work(car: ArcadeCar) -> bool:
	return _parked_for_bucket(car)


func _parked_for_bucket(car: ArcadeCar) -> bool:
	return _bucket_parking_issue(car).is_empty()


func vr_tool_active() -> bool:
	return park_lock


func _bucket_parking_issue(car: ArcadeCar) -> String:
	if not inside_bay(car, site.bays[stage], BAY_SIZE):
		return "Stop in the marked bay"
	return "" if car.grounded and car.linear_velocity.length_squared() < PARK_SPEED * PARK_SPEED else "Stop before deploying the bucket"


func _bucket_target_height() -> float:
	return site.lamps[stage].global_position.y - site.bays[stage].global_position.y


func describe_work() -> String:
	return "Lamps lit  ·  %d/%d" % [work_done, site.bays.size()]


func describe_quality(value: float) -> String:
	return "Height errors  ·  %d" % roundi(value)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	var axis := tool_axis(brake_input)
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
	var previous := _lift.extension
	var target := _bucket_target_height()
	_lift.move(car, axis * delta * 0.32, site.lamps[stage].global_position.y)
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	var moving := not is_equal_approx(_lift.extension, previous)
	if moving != _boom_moving:
		if moving:
			play_tool("basket_motor")
		else:
			stop_tool()
	_boom_moving = moving
	detail = AppLocale.t("Gas up / Brake down") + "  ·  %.2f / %.2f m" % [height, target]
	if absf(height - target) <= WORK_TOLERANCE:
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
		site.bays[stage].get_node("BaySign").hide()
		action_label = "REPAIR LAMP"
		objective = "Raise the bucket to the marked height"
		play_tool("basket_deploy")
		return
	if _repair_done:
		_lift.set_extension(car, 0.0)
		_repair_done = false
		park_lock = false
		stage += 1
		play_tool("basket_stow")
		if stage == site.bays.size():
			completed = true
		else:
			_show_bucket_target()
		return
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	if absf(height - _bucket_target_height()) > WORK_TOLERANCE:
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
	play_tool("lamp_chime")
