extends "res://scripts/civic_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const CALL := ["metro_lamp_repair_v1", "Evening Light Repair", "Repair the Old Town and Transit Quarter lamps. Match each height and stow before driving."]
const LAMP_NAMES := ["Old Town Corner", "Transit Crosswalk"]
const LAMP_ASSIGNMENTS := [[0], [1], [0, 1], [1, 0]]
const BAY_SIZE := Vector2(4.8, 10.4)
const PARK_SPEED := 1.0 / 3.6
const PARKING_HINT_RADIUS := 8.0
const BAY_POSES := [
	Transform3D(Basis.IDENTITY, Vector3(-433.2, 0.0, 128.4)),
	Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-349.4, 0.0, -346.2)),
]

var _lamp_order: Array = [0, 1]


static func spawn_transform() -> Transform3D:
	return BAY_POSES[0].translated(Vector3(0.0, 0.76, 18.0))


func _setup_bucket_site() -> void:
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


func _advance_bucket(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if not park_lock:
		var offset := car.global_position - target_position
		if Vector2(offset.x, offset.z).length_squared() <= PARKING_HINT_RADIUS * PARKING_HINT_RADIUS:
			var issue := _bucket_parking_issue(car)
			detail = "Ready to deploy" if issue.is_empty() else issue
		else:
			detail = AppLocale.t("Lamp height") + "  %.1f m" % _bucket_target_height()
		return
	var previous_boom := _boom
	super._advance_bucket(delta, car, brake_input)
	if _repair_done:
		return
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	detail = AppLocale.t("Gas up / Brake down") + "  ·  %.1f / %.1f m" % [height, _bucket_target_height()]
	if not is_equal_approx(_boom, previous_boom):
		objective = "Raise the bucket to the marked height"


func _operate_bucket(car: ArcadeCar) -> void:
	if not park_lock:
		var issue := _bucket_parking_issue(car)
		if not issue.is_empty():
			detail = issue
			return
	var previous_quality := quality
	var previous_detail := detail
	super._operate_bucket(car)
	if quality > previous_quality:
		objective = "Wrong height. Adjust and retry"
		detail = previous_detail
