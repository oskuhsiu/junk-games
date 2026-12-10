extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const CALL := ["metro_terminal_equipment_v1", "Terminal Equipment Swap", "Park on the arrow at Central Terminal. Set the legs, recycle the old unit, then fit the replacement and stow."]
const APRON := Rect2(-52.5, -373.0, 17.6, 7.0)
const PASSENGER_LANE := Rect2(-52.5, APRON.end.y, 17.6, 4.8)
const APRON_HEIGHT := 0.10
const FACING := Basis(Vector3.UP, -PI * 0.5)
const PARK_CENTER := Vector2(-39.0, -368.35)
const PARK_SIZE := Vector2(7.8, 3.6)
const PARK_OUTLINE := Rect2(PARK_CENTER - PARK_SIZE * 0.5, PARK_SIZE)
const PARK_STOP_SIZE := Vector2(1.20, 0.56)
const PARK_STOP := Rect2(PARK_CENTER - PARK_STOP_SIZE * 0.5, PARK_STOP_SIZE)
const PARK_SPEED := 0.278
const PARK_ALIGNMENT := cos(deg_to_rad(14.0))
const SLOT_SIZE := Vector2(1.78, 1.74)
const UNIT_SIZE := Vector2(0.86, 0.66)
const LIFT_EYE := 1.11
const SLEW_SPEED := 0.90
const LEG_TRAVEL_SECONDS := 0.55
const BASE := Vector2(-37.46, -370.32)
const STAGING := Vector2(-39.30, -371.04)
const RECYCLING := Vector2(-41.14, -370.32)
const PARK_NAME := "Crane bay"
const BASE_NAME := "Equipment base"
const RECYCLING_NAME := "Recycling pad"
const UNIT_NAMES := ["Old unit", "Replacement unit"]
const UNIT_COLORS := [Color("d08b62"), Color("68cdc4")]
const UNIT_ASSIGNMENTS := [[0], [1], [0, 1], [0, 1]]
const LANE_COLOR := Color("aacbd2")

enum Phase { PARK, DEPLOY, LIFT, STOW }

var _phase := Phase.PARK
var _legs := 0.0
var _angle := 0.0
var _carried := -1
var _fault := ""
var _parking: Node3D
var _base: Node3D
var _recycling: Node3D
var _units: Array[Node3D] = []
var _resting: Array[Vector3] = []
var _signs: Dictionary[Label3D, String] = {}
var _unit_kinds: Array = [0, 1]
var _base_point := BASE
var _recycling_point := RECYCLING


static func spawn_transform() -> Transform3D:
	return Transform3D(FACING, Vector3(-43.10, 0.76, PARK_CENTER.y))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	if shift_seed >= 0:
		var assignment := shift_seed % UNIT_ASSIGNMENTS.size()
		_unit_kinds = UNIT_ASSIGNMENTS[assignment]
		if assignment == 3:
			_base_point = RECYCLING
			_recycling_point = BASE
	var apron := APRON.get_center()
	BAY_PARTS.block(self, Vector3(apron.x, 0.052, apron.y), Vector3(APRON.size.x, 0.096, APRON.size.y), Color("545b5b"))
	var lane := PASSENGER_LANE.get_center()
	BAY_PARTS.block(self, Vector3(lane.x, 0.018, PASSENGER_LANE.position.y + 0.08), Vector3(PASSENGER_LANE.size.x, 0.012, 0.13), LANE_COLOR)
	var lane_sign := _sign(self, Vector3(lane.x - 2.0, 0.03, lane.y), "PASSENGER DROP-OFF", LANE_COLOR, 0.013)
	lane_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lane_sign.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	lane_sign.outline_size = 0
	_parking = make_bay_at(Transform3D(FACING, _world_point(PARK_CENTER)), "", Vector2(PARK_SIZE.y, PARK_SIZE.x))
	City.Guidance.add_work_direction(_parking, [2.5, -1.6], LINE_COLOR)
	for side: float in [-1.0, 1.0]:
		BAY_PARTS.block(_parking, Vector3(side * PARK_SIZE.y * 0.5, 0.052, 0.0), Vector3(0.55, 0.035, PARK_STOP_SIZE.x), LINE_COLOR)
	BAY_PARTS.block(_parking, Vector3(0.0, 0.052, -3.25), Vector3(PARK_SIZE.y, 0.035, 0.14), LINE_COLOR)
	_base = make_bay_at(Transform3D(Basis.IDENTITY, _world_point(_base_point)), "", SLOT_SIZE)
	_recycling = make_bay_at(Transform3D(Basis.IDENTITY, _world_point(_recycling_point)), "", SLOT_SIZE)
	BAY_PARTS.block(_base, Vector3(0.0, 0.12, 0.0), Vector3(1.46, 0.24, 1.38), Color("a2a6a0"))
	BAY_PARTS.block(_recycling, Vector3(0.0, 0.040, 0.0), Vector3(1.59, 0.08, 1.55), Color("825b4b"))
	_sign(_base, Vector3(0.0, 0.78, -1.20), BASE_NAME, LINE_COLOR)
	_sign(_recycling, Vector3(0.0, 0.78, -1.20), RECYCLING_NAME, LINE_COLOR)
	_resting = [_world_point(_base_point, APRON_HEIGHT + 0.24), _world_point(STAGING)]
	for index: int in _unit_kinds:
		var unit := Node3D.new()
		unit.name = ["OldUnit", "ReplacementUnit"][index]
		add_child(unit)
		unit.global_position = _resting[index]
		BAY_PARTS.block(unit, Vector3(0.0, 0.47, 0.0), Vector3(UNIT_SIZE.x, 0.94, UNIT_SIZE.y), UNIT_COLORS[index])
		BAY_PARTS.block(unit, Vector3(0.0, 0.055, 0.0), Vector3(UNIT_SIZE.x, 0.11, UNIT_SIZE.y), Color("333f46"))
		for vent in 4:
			BAY_PARTS.block(unit, Vector3(0.0, 0.34 + vent * 0.11, UNIT_SIZE.y * 0.5), Vector3(0.56, 0.038, 0.026), Color("394850"))
		BAY_PARTS.block(unit, Vector3(0.0, 0.97, 0.0), Vector3(0.31, 0.055, 0.17), Color("394850"))
		BAY_PARTS.block(unit, Vector3(0.0, 1.064, 0.0), Vector3(0.12, 0.092, 0.11), Color("e9e1c8"))
		_sign(unit, Vector3.UP * 1.39, UNIT_NAMES[index], UNIT_COLORS[index])
		_units.append(unit)
	_set_city_target(_parking, PARK_NAME, "Park facing the arrow", "DEPLOY LEGS")


func _sign(parent: Node3D, at: Vector3, label: String, color: Color, pixel_size := 0.006) -> Label3D:
	var sign := Label3D.new()
	sign.text = AppLocale.t(label)
	sign.font = AppLocale.body_font()
	sign.font_size = 48
	sign.pixel_size = pixel_size
	sign.modulate = color
	sign.outline_modulate = Color("243039")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = at
	parent.add_child(sign)
	_signs[sign] = label
	return sign


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for sign: Label3D in _signs:
			sign.text = AppLocale.t(_signs[sign])


func describe_work() -> String:
	return "Units placed  ·  %d/%d" % [work_done, _units.size()]


func describe_quality(value: float) -> String:
	return "Lift faults  ·  %d" % roundi(value)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	match _phase:
		Phase.PARK:
			if PARK_OUTLINE.grow(2.0).has_point(_planar(car.global_position)):
				var issue := _parking_issue(car)
				detail = "Ready to set the legs" if issue.is_empty() else issue
			else:
				detail = ""
		Phase.DEPLOY, Phase.STOW:
			var deploying := _phase == Phase.DEPLOY
			_legs = move_toward(_legs, 1.0 if deploying else 0.0, delta / LEG_TRAVEL_SECONDS)
			car.set_work_pose(_legs, _angle * _legs)
			if deploying and _legs == 1.0:
				_phase = Phase.LIFT
				_show_pickup(0)
			elif _legs == 0.0:
				park_lock = false
				completed = true
		Phase.LIFT:
			if work_done == _units.size():
				return
			var swing := brake_input - throttle_input
			if not is_zero_approx(swing):
				_angle = wrapf(_angle + SLEW_SPEED * swing * delta, -PI, PI)
				car.set_work_pose(1.0, _angle)
			var tip := car.work_tip_world()
			if _carried >= 0:
				_units[_carried].global_position = tip - Vector3.UP * LIFT_EYE
			if not _fault.is_empty():
				detail = _fault
			elif _carried < 0 and _pickup_at(tip) >= 0:
				detail = "Hook aligned"
			elif _carried >= 0 and _drop_fault(_carried, tip).is_empty():
				detail = "Drop aligned"
			else:
				detail = "Gas / Brake to swing"


func _parking_issue(car: ArcadeCar) -> String:
	if not car.grounded or car.linear_velocity.length_squared() > PARK_SPEED * PARK_SPEED:
		return "Stop before setting the legs"
	if not PARK_OUTLINE.encloses(car.road_footprint()) or car.global_basis.z.dot(FACING.z) < PARK_ALIGNMENT:
		return "Center the crane on the arrow"
	if not PARK_STOP.has_point(_planar(car.global_position)):
		return "Move closer to the center mark"
	return ""


func operate(car: ArcadeCar) -> void:
	match _phase:
		Phase.PARK:
			detail = _parking_issue(car)
			if not detail.is_empty():
				return
			park_lock = true
			_phase = Phase.DEPLOY
			_angle = 1.15
			objective = "Setting the legs"
			action_label = ""
			play_tool("set_legs", 114, 166, LEG_TRAVEL_SECONDS, 0.19)
		Phase.LIFT:
			if work_done == _units.size():
				_phase = Phase.STOW
				objective = "Stowing the legs"
				action_label = ""
				play_tool("stow_legs", 166, 114, LEG_TRAVEL_SECONDS, 0.19)
			elif _carried < 0:
				_hook(car.work_tip_world())
			else:
				_drop(car.work_tip_world())


func _pickup_at(tip: Vector3) -> int:
	for index in range(work_done, _units.size()):
		var point := _units[index].global_position
		var hook_area := Rect2(_planar(point) - UNIT_SIZE * 0.5, UNIT_SIZE)
		if hook_area.grow(0.18).has_point(_planar(tip)) and tip.y >= point.y + LIFT_EYE:
			return index
	return -1


func _hook(tip: Vector3) -> void:
	var index := _pickup_at(tip)
	if index < 0:
		return
	_carried = index
	_units[index].global_position = tip - Vector3.UP * LIFT_EYE
	_fault = ""
	detail = "Gas / Brake to swing"
	if _unit_kinds[index] == 0:
		_set_city_target(_recycling, RECYCLING_NAME, "Lower the old unit on the recycling pad", "LOWER UNIT")
	else:
		_set_city_target(_base, BASE_NAME, "Lower the replacement on the base", "LOWER UNIT")
	play_tool("hook_latch", 760, 142, 0.19, 0.47)


func _drop_fault(index: int, tip: Vector3) -> String:
	var point := _planar(tip)
	var footprint := Rect2(point - UNIT_SIZE * 0.5, UNIT_SIZE)
	var old_unit: bool = _unit_kinds[index] == 0
	var slot := _recycling_point if old_unit else _base_point
	var outline := Rect2(slot - SLOT_SIZE * 0.5, SLOT_SIZE)
	if PASSENGER_LANE.intersects(footprint):
		return "Passenger drop-off lane is open"
	if not old_unit and _unit_kinds.size() == 2 and work_done == 0 and outline.intersects(footprint):
		return "Old unit still on the base"
	return "" if outline.encloses(footprint) else "Outside the drop outline"


func _drop(tip: Vector3) -> void:
	var index := _carried
	_carried = -1
	_fault = _drop_fault(index, tip)
	if _fault.is_empty():
		var old_unit: bool = _unit_kinds[index] == 0
		var slot := _recycling_point if old_unit else _base_point
		_units[index].global_position = _world_point(slot, APRON_HEIGHT + (0.08 if old_unit else 0.24))
		work_done += 1
		stage += 1
		play_tool("unit_landing", 146, 46, 0.32, 0.40)
		if work_done == _units.size():
			_set_city_target(_parking, PARK_NAME, "Retract the outriggers", "STOW SUPPORTS")
			detail = ""
		else:
			_show_pickup(work_done)
		return
	quality += 1.0
	_units[index].global_position = _resting[_unit_kinds[index]]
	_show_pickup(work_done)
	detail = _fault
	play_tool("missed_lift", 212, 86, 0.24, 0.25)


func _show_pickup(index: int) -> void:
	var kind: int = _unit_kinds[index]
	var instruction := "Hook the old unit" if kind == 0 else "Hook the replacement unit"
	var action := "LIFT UNIT" if _fault.is_empty() else "REHOOK"
	_set_city_target(_units[index], UNIT_NAMES[kind], instruction, action)


func _set_city_target(marker: Node3D, label: String, instruction: String, action: String) -> void:
	set_target(marker, instruction, action)
	var other: Array[Dictionary] = []
	for point: Vector2 in [_base_point, _recycling_point]:
		if point != _planar(target_position):
			other.append({"pos": point, "color": LINE_COLOR, "kind": "site"})
	(_track as City).set_activity_destination(_planar(target_position), label, LINE_COLOR, other, APRON, APRON_HEIGHT)


func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _world_point(point: Vector2, height := APRON_HEIGHT) -> Vector3:
	return Vector3(point.x, height, point.y)
