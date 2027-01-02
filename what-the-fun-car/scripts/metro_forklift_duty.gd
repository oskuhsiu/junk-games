extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Equipment = preload("res://scripts/works_scenery.gd")
const TITLE := "Harbor Pallet Storage"
const VARIANTS := [[0, 0], [0, 1], [1, 0], [1, 1]]
const APRON := Rect2(246.0, 241.0, 36.0, 23.0)
const APRON_HEIGHT := 0.10
const PALLET_LABELS := ["Pallet A", "Pallet B"]
const RACK_LABELS := [["Rack A Low", "Rack A High"], ["Rack B Low", "Rack B High"]]
const RECOVERY_LABEL := "Recovery Bay"
const HANDOVER_SIZE := Vector2(3.7, 4.9)
const TRAVEL_LIFT := 0.14
const LIFT_RATE := 0.38
const PARK_SPEED := 0.278
const WORK_HINT_DISTANCE := 4.0
const FORK_CENTER_DEPTH := 0.42
const FORK_HALF_SPAN := 0.425
const PALLET_BASE_OFFSET := Equipment.PALLET_DECK_BOTTOM - 0.02
const PARK_TOLERANCE := 1.5
const FORK_ALIGNMENT := cos(deg_to_rad(45.0))
const ERROR_COLOR := Color("ff7766")

enum Phase { PICKUP, CARRY, LIFT, RECOVER, WITHDRAW, HANDOVER }

var _phase := Phase.PICKUP
var _lift := Lift.new()
var _rack_index := 0
var _carry_after_withdraw := false
var _withdraw_socket := Transform3D.IDENTITY
var _racks: Array[Node3D] = []
var _pallets: Array[Node3D] = []
var _recovery_bay: Node3D
var _handover: Node3D
var _fork_stop: Node3D
var _signs: Dictionary[Label3D, String] = {}
var _pallet_order: Array[int] = [0, 1]
var _rack_levels: Array[int] = []
var _apron := APRON
var _floor := APRON_HEIGHT
var _pallet_index: int:
	get:
		return _pallet_order[stage]


static func spawn_transform() -> Transform3D:
	var storage := City.Facilities.by_id("harbor_pallet_storage")
	return storage.pose.translated_local(storage.anchors.pallet_a + Vector3(0, 0.66, 5.5))


func order_spawn() -> Transform3D:
	var warehouse := _storage()
	var pickup: Vector3 = warehouse.anchors.pallet_b if shift_seed & 4 else warehouse.anchors.pallet_a
	return warehouse.pose.translated_local(pickup + Vector3(0, 0.76 if warehouse.outer else 0.66, 5.5))


func _storage() -> Dictionary:
	return City.Facilities.by_id("harbor_pallet_storage") if district.is_empty() else facility("warehouse")


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	if shift_seed & 4:
		_pallet_order.reverse()
	_rack_levels.assign(VARIANTS[shift_seed % VARIANTS.size()])
	var equipment := Equipment.new()
	add_child(equipment)
	var warehouse := _storage()
	var anchors: Dictionary = warehouse.anchors
	var frame: Transform3D = warehouse.pose
	if warehouse.outer:
		frame.origin.y += APRON_HEIGHT
		_floor = frame.origin.y
		_apron = City.Roads.point_bounds(warehouse.footprint)
	else:
		var center := APRON.get_center()
		BAY_PARTS.block(self, Vector3(center.x, 0.04, center.y), Vector3(APRON.size.x, 0.12, APRON.size.y), Color("555d5e"))
		BAY_PARTS.block(self, Vector3(262.0, 0.04, 236.9), Vector3(12.0, 0.12, 8.2), Color("555d5e"))
		for z: float in [243.5, 260.5]:
			BAY_PARTS.block(self, Vector3(264.0, 0.115, z), Vector3(29.0, 0.023, 0.14), LINE_COLOR)
		for x: float in [250.0, 253.0, 256.0, 276.5]:
			BAY_PARTS.block(self, Vector3(x, 0.115, center.y), Vector3(1.5, 0.023, 0.11), Color("bcc8c7"))
	for index in 2:
		var pickup := make_bay_at(frame.translated_local([anchors.pallet_a, anchors.pallet_b][index]), "", Vector2(3.5, 5.3))
		_paint_bay(pickup, PALLET_LABELS[index])
		_pallets.append(equipment.pallet(pickup, index))
		var rack_bay := make_bay_at(frame.translated_local([anchors.rack_a, anchors.rack_b][index]), "", Vector2(3.5, 5.3))
		_paint_bay(rack_bay, RACK_LABELS[index][_rack_levels[index]])
		var rack := Node3D.new()
		rack.position.y = -APRON_HEIGHT
		rack_bay.add_child(rack)
		_racks.append(rack)
		if not warehouse.outer:
			var caption := equipment.rack(rack, index, _rack_levels[index])
			_signs[caption] = RACK_LABELS[index][_rack_levels[index]]
	_recovery_bay = make_bay_at(frame.translated_local(anchors.recovery), "", Vector2(4.3, 5.3))
	_handover = make_bay_at(frame.translated_local(anchors.handover), "", HANDOVER_SIZE)
	if not warehouse.outer:
		_paint_bay(_recovery_bay, RECOVERY_LABEL)
		_paint_bay(_handover, "Handover")
	_fork_stop = Node3D.new()
	add_child(_fork_stop)
	for side: float in [-1.0, 1.0]:
		BAY_PARTS.block(_fork_stop, Vector3(side * 0.86, 0.035, 0), Vector3(0.12, 0.025, 0.92), LINE_COLOR)
	var direction := City.Guidance.add_work_direction(_fork_stop, [0.0], LINE_COLOR)
	direction.scale = Vector3(0.50, 1.0, 0.28)
	_fork_stop.hide()
	for sign: Label3D in _signs:
		sign.font = AppLocale.body_font()
	_localize_signs()
	_show_pickup()


func _paint_bay(bay: Node3D, caption: String) -> void:
	var sign := Label3D.new()
	sign.font_size = 52
	sign.pixel_size = 0.012
	sign.outline_size = 0
	sign.modulate = LINE_COLOR
	sign.position = Vector3(0, 0.035, 1.62)
	sign.rotation.x = -PI * 0.5
	bay.add_child(sign)
	_signs[sign] = caption


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_localize_signs()


func _localize_signs() -> void:
	for sign: Label3D in _signs:
		sign.text = AppLocale.t(_signs[sign])


func describe_work() -> String:
	return "Stored  ·  %d/2" % work_done


func describe_quality(value: float) -> String:
	return "Wrong drops  ·  %d" % roundi(value)


func sync_cargo(car: ArcadeCar) -> void:
	if _phase == Phase.CARRY or (_phase == Phase.WITHDRAW and _carry_after_withdraw):
		_pose_pallet(car)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	var axis := tool_axis(brake_input)
	_fork_stop.visible = _phase == Phase.PICKUP or _phase == Phase.CARRY
	match _phase:
		Phase.PICKUP:
			var socket := _pallets[_pallet_index].global_transform
			var recovering := action_label == "RE-FORK"
			_fork_hint(car, socket, "Ready to re-fork" if recovering else "Ready to pick up pallet", "Align forks and stop" if recovering else _assignment_detail())
		Phase.CARRY:
			_pose_pallet(car)
			var socket := _rack_socket(_pallet_index, 0)
			var other := _rack_socket(1 - _pallet_index, 0)
			if car.global_position.distance_squared_to(other.origin) < car.global_position.distance_squared_to(socket.origin):
				_fork_hint(car, other, "Wrong rack", _assignment_detail())
			else:
				_fork_hint(car, socket, "Ready to adjust forks", _assignment_detail())
		Phase.LIFT, Phase.RECOVER:
			var target := _rack_socket(_pallet_index, _rack_levels[_pallet_index]) if _phase == Phase.LIFT else _pallets[_pallet_index].global_transform
			var target_y := target.origin.y + PALLET_BASE_OFFSET
			_lift.move(car, axis * delta * LIFT_RATE, target_y)
			var ground := _floor - APRON_HEIGHT
			detail = "Gas up / Brake down  ·  %.1f / %.1f m" % [car.work_tip_world().y - ground, target_y - ground]
			if _phase == Phase.LIFT:
				_pose_pallet(car)
				var level := _drop_level(car)
				action_label = "SET DOWN" if level >= 0 else "CANCEL"
				if _rack_index != _pallet_index:
					objective = "Wrong rack"
				elif level == _rack_levels[_pallet_index]:
					objective = "Ready to set down"
				else:
					objective = "Hold GO to raise forks" if car.work_tip_world().y < target_y else "Brake to lower forks"
			elif _recovery_height_matches(car):
				detail = "Ready to re-fork"
		Phase.WITHDRAW:
			if park_lock:
				if throttle_input > 0.0:
					return
				park_lock = false
				detail = ""
			if _carry_after_withdraw:
				_pose_pallet(car)
			var tip := _withdraw_socket.affine_inverse() * car.work_tip_world()
			var nearest_tip := tip.z - FORK_HALF_SPAN * absf(car.global_basis.x.dot(_withdraw_socket.basis.z))
			if nearest_tip > Equipment.PALLET_HALF_DEPTH and car.reverse_gear:
				if _carry_after_withdraw:
					_carry_to_rack(car)
				else:
					_finish_placement(car)
		Phase.HANDOVER:
			detail = "Ready to hand over" if _stopped(car) and inside_bay(car, _handover, HANDOVER_SIZE) else ""


func _aligned_rack(car: ArcadeCar) -> int:
	for index in _racks.size():
		if _fork_alignment_issue(car, _rack_socket(index, 0)).is_empty():
			return index
	return -1


func _parked_for_work(car: ArcadeCar) -> bool:
	if not _stopped(car):
		return false
	match _phase:
		Phase.PICKUP:
			return _fork_alignment_issue(car, _pallets[_pallet_index].global_transform).is_empty()
		Phase.CARRY:
			return _aligned_rack(car) >= 0
		Phase.HANDOVER:
			return inside_bay(car, _handover, HANDOVER_SIZE)
	return false


func vr_tool_active() -> bool:
	return _phase == Phase.LIFT or _phase == Phase.RECOVER


func operate(car: ArcadeCar) -> void:
	if completed or not _stopped(car):
		return
	match _phase:
		Phase.PICKUP:
			if _fork_alignment_issue(car, _pallets[_pallet_index].global_transform).is_empty():
				_carry_to_rack(car)
				play_tool("fork_pickup")
		Phase.CARRY:
			var index := _aligned_rack(car)
			if index < 0:
				return
			var stop := _fork_stop_pose(_rack_socket(index, 0))
			stop.origin.y = car.global_position.y
			car.global_transform = stop
			_rack_index = index
			_phase = Phase.LIFT
			park_lock = true
			objective = "Hold GO to raise forks"
			action_label = "CANCEL"
		Phase.LIFT:
			var level := _drop_level(car)
			if level < 0:
				park_lock = false
				_carry_to_rack(car)
			else:
				_drop_pallet(car, level)
		Phase.RECOVER:
			if not _recovery_height_matches(car):
				return
			_begin_withdrawal(_pallets[_pallet_index].global_transform, true)
			play_tool("fork_pickup")
		Phase.HANDOVER:
			if inside_bay(car, _handover, HANDOVER_SIZE):
				completed = true
				objective = "Shift complete"
				action_label = ""


func _show_pickup() -> void:
	detail = _assignment_detail()
	_set_fork_target(_pallets[_pallet_index].global_transform, PALLET_LABELS[_pallet_index], "Align forks and stop", "FORK PALLET")


func _carry_to_rack(car: ArcadeCar) -> void:
	_phase = Phase.CARRY
	_lift.set_extension(car, TRAVEL_LIFT)
	_pose_pallet(car)
	drive_factor = 0.72
	detail = _assignment_detail()
	_set_fork_target(_rack_socket(_pallet_index, 0), RACK_LABELS[_pallet_index][_rack_levels[_pallet_index]], "Carry to the marked rack", "CONTROL FORKS")


func _pose_pallet(car: ArcadeCar) -> void:
	var fork_center := car.work_tip_world() + car.global_basis.z * FORK_CENTER_DEPTH
	_pallets[_pallet_index].global_transform = Transform3D(car.global_basis, fork_center - Vector3.UP * PALLET_BASE_OFFSET)


func _assignment_detail() -> String:
	return "%s  ·  %s" % [PALLET_LABELS[_pallet_index], RACK_LABELS[_pallet_index][_rack_levels[_pallet_index]]]


func _stopped(car: ArcadeCar) -> bool:
	return car.grounded and car.linear_velocity.length_squared() <= PARK_SPEED * PARK_SPEED


func _recovery_height_matches(car: ArcadeCar) -> bool:
	var tip := _pallets[_pallet_index].to_local(car.work_tip_world())
	return absf(tip.y - PALLET_BASE_OFFSET) <= WORK_TOLERANCE


func _fork_stop_pose(socket: Transform3D) -> Transform3D:
	var stop := socket.translated_local(Vector3.BACK * (ArcadeCar.VEHICLE_BODYWORK.FORK_TIP_REACH - FORK_CENTER_DEPTH))
	stop.origin.y = _floor
	return stop


func _fork_hint(car: ArcadeCar, socket: Transform3D, ready: String, approach: String) -> void:
	var offset := car.global_position - _fork_stop_pose(socket).origin
	if Vector2(offset.x, offset.z).length_squared() > WORK_HINT_DISTANCE * WORK_HINT_DISTANCE:
		detail = approach
		return
	var issue := _fork_alignment_issue(car, socket)
	if not issue.is_empty():
		detail = issue
	else:
		detail = ready if _stopped(car) else "Stop before using the forks"


func _fork_alignment_issue(car: ArcadeCar, socket: Transform3D) -> String:
	var offset := _fork_stop_pose(socket).affine_inverse() * car.global_position
	if car.global_basis.z.dot(socket.basis.z) < FORK_ALIGNMENT:
		return "Park facing the arrow"
	if absf(offset.x) > PARK_TOLERANCE:
		return "Center the forks on the opening"
	if offset.z > PARK_TOLERANCE:
		return "Move forward a little"
	if offset.z < -PARK_TOLERANCE:
		return "Reverse a little"
	return ""


func _rack_socket(index: int, level: int) -> Transform3D:
	return _racks[index].global_transform.translated_local(Equipment.RACK_DECKS[level])


func _drop_level(car: ArcadeCar) -> int:
	if _lift.extension <= TRAVEL_LIFT:
		return -1
	var base_y := car.work_tip_world().y - PALLET_BASE_OFFSET
	var assigned := _rack_levels[_pallet_index]
	if absf(_rack_socket(_rack_index, assigned).origin.y - base_y) <= WORK_TOLERANCE:
		return assigned
	return 1 - assigned


func _drop_pallet(car: ArcadeCar, level: int) -> void:
	var correct := _rack_index == _pallet_index and level == _rack_levels[_pallet_index]
	play_tool("pallet_landing")
	if not correct:
		quality += 1
		var first_pallet := _pallet_order[0]
		var occupied := stage == 1 and _rack_index == first_pallet and level == _rack_levels[first_pallet]
		if occupied:
			_pallets[_pallet_index].global_transform = _recovery_bay.global_transform.translated_local(Vector3(0, 0.05, -2.0))
			_phase = Phase.PICKUP
			park_lock = false
			drive_factor = 1.0
			_lift.set_extension(car, 0.0)
			detail = "Align forks and stop"
			_set_fork_target(_pallets[_pallet_index].global_transform, RECOVERY_LABEL, "Misplaced  ·  " + RECOVERY_LABEL, "RE-FORK", ERROR_COLOR)
			return
	var socket := _rack_socket(_rack_index, level)
	_pallets[_pallet_index].global_transform = socket
	if correct:
		_begin_withdrawal(socket, false)
	else:
		_phase = Phase.RECOVER
		var location: String = RACK_LABELS[_rack_index][level]
		_set_fork_target(socket, location, "Misplaced  ·  " + location, "RE-FORK", ERROR_COLOR)


func _begin_withdrawal(socket: Transform3D, carrying: bool) -> void:
	_phase = Phase.WITHDRAW
	_carry_after_withdraw = carrying
	_withdraw_socket = socket
	park_lock = throttle_input > 0.0
	objective = "Reverse to clear forks"
	detail = "Release pedals" if park_lock else ""
	action_label = ""


func _finish_placement(car: ArcadeCar) -> void:
	play_tool("pallet_seated")
	_lift.set_extension(car, 0.0)
	drive_factor = 1.0
	stage += 1
	work_done += 1
	if stage == _pallets.size():
		_phase = Phase.HANDOVER
		_set_city_target(_handover, "Handover", "Stop in handover bay", "HAND OVER")
	else:
		_phase = Phase.PICKUP
		_show_pickup()


func _set_fork_target(socket: Transform3D, label: String, instruction: String, action: String, color := LINE_COLOR) -> void:
	_fork_stop.global_transform = _fork_stop_pose(socket)
	_set_city_target(_fork_stop, label, instruction, action, color)


func _set_city_target(marker: Node3D, label: String, instruction: String, action: String, color := LINE_COLOR) -> void:
	set_target(marker, instruction, action)
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), label, color, [], _apron, _floor)
