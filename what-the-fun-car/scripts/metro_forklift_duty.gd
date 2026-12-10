extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Equipment = preload("res://scripts/works_scenery.gd")
const CALL := ["metro_harbor_storage_v1", "Harbor Pallet Storage", "Take pallet A to Rack A Low and B to Rack B High. Back the forks out after each drop."]
const APRON := Rect2(246.0, 241.0, 36.0, 23.0)
const APRON_HEIGHT := 0.10
const FACING := Basis(Vector3.UP, -PI * 0.5)
const PICKUP_X := 253.5
const RACK_X := 272.3
const LANES := [246.5, 257.5]
const PALLET_LABELS := ["Pallet A", "Pallet B"]
const RACK_LABELS := [["Rack A Low", "Rack A High"], ["Rack B Low", "Rack B High"]]
const RECOVERY_LABEL := "Recovery Bay"
const RECOVERY_CENTER := Vector3(RACK_X, APRON_HEIGHT, 252.0)
const HANDOVER_CENTER := Vector3(263.0, APRON_HEIGHT, 252.0)
const HANDOVER_SIZE := Vector2(3.7, 4.9)
const TRAVEL_LIFT := 0.14
const LIFT_RATE := 0.38
const PARK_SPEED := 0.278
const WORK_HINT_DISTANCE := 4.0
const FORK_CENTER_DEPTH := 0.42
const FORK_HALF_SPAN := 0.425
const PALLET_BASE_OFFSET := Equipment.PALLET_DECK_BOTTOM - 0.02
const INSERTION_TOLERANCE := 0.48
const HEIGHT_TOLERANCE := 0.16
const FORK_ALIGNMENT := cos(deg_to_rad(14.0))
const ERROR_COLOR := Color("ff7766")

enum Phase { PICKUP, CARRY, LIFT, RECOVER, WITHDRAW, HANDOVER }

var _phase := Phase.PICKUP
var _fork_height := 0.0
var _rack_index := 0
var _carry_after_withdraw := false
var _withdraw_socket := Transform3D.IDENTITY
var _pickup_bays: Array[Node3D] = []
var _racks: Array[Node3D] = []
var _pallets: Array[Node3D] = []
var _recovery_bay: Node3D
var _handover: Node3D
var _fork_stop: Node3D
var _signs: Dictionary[Label3D, String] = {}
var _pallet_order: Array[int] = [0, 1]
var _rack_levels: Array[int] = [0, 1]
var _pallet_index: int:
	get:
		return _pallet_order[stage]


static func spawn_transform() -> Transform3D:
	return Transform3D(FACING, Vector3(248.0, 0.76, LANES[0]))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	if shift_seed >= 0:
		if (shift_seed & 1) == 1:
			_pallet_order.reverse()
		_rack_levels[0] = (shift_seed >> 1) & 1
		_rack_levels[1] = (shift_seed >> 2) & 1
	var equipment := Equipment.new()
	add_child(equipment)
	var center := APRON.get_center()
	BAY_PARTS.block(self, Vector3(center.x, 0.04, center.y), Vector3(APRON.size.x, 0.12, APRON.size.y), Color("555d5e"))
	BAY_PARTS.block(self, Vector3(262.0, 0.04, 236.9), Vector3(12.0, 0.12, 8.2), Color("555d5e"))
	for z: float in [243.5, 260.5]:
		BAY_PARTS.block(self, Vector3(264.0, 0.115, z), Vector3(29.0, 0.023, 0.14), LINE_COLOR)
	for x: float in [250.0, 253.0, 256.0, 276.5]:
		BAY_PARTS.block(self, Vector3(x, 0.115, center.y), Vector3(1.5, 0.023, 0.11), Color("bcc8c7"))
	for index in LANES.size():
		var z: float = LANES[index]
		var pickup := make_bay_at(Transform3D(FACING, Vector3(PICKUP_X, APRON_HEIGHT, z)), "", Vector2(3.5, 5.3))
		_paint_bay(pickup, PALLET_LABELS[index])
		_pickup_bays.append(pickup)
		_pallets.append(equipment.pallet(pickup, index))
		var rack_bay := make_bay_at(Transform3D(FACING, Vector3(RACK_X, APRON_HEIGHT, z)), "", Vector2(3.5, 5.3))
		_paint_bay(rack_bay, RACK_LABELS[index][_rack_levels[index]])
		var rack := Node3D.new()
		rack.position.y = -APRON_HEIGHT
		rack_bay.add_child(rack)
		_racks.append(rack)
		var caption := equipment.rack(rack, index, _rack_levels[index])
		_signs[caption] = RACK_LABELS[index][_rack_levels[index]]
	_recovery_bay = make_bay_at(Transform3D(FACING, RECOVERY_CENTER), "", Vector2(4.3, 5.3))
	_paint_bay(_recovery_bay, RECOVERY_LABEL)
	_handover = make_bay_at(Transform3D(FACING, HANDOVER_CENTER), "", HANDOVER_SIZE)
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


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	_fork_stop.visible = _phase == Phase.PICKUP or _phase == Phase.CARRY
	match _phase:
		Phase.PICKUP:
			var socket := _pallets[_pallet_index].global_transform
			_place_fork_stop(car, socket)
			var recovering := action_label == "RE-FORK"
			_fork_hint(car, socket, "Ready to re-fork" if recovering else "Ready to pick up pallet", "Align forks and stop" if recovering else _assignment_detail())
		Phase.CARRY:
			_pose_pallet(car)
			var socket := _rack_socket(_pallet_index, 0)
			_place_fork_stop(car, socket)
			var other := _rack_socket(1 - _pallet_index, 0)
			if car.global_position.distance_squared_to(other.origin) < car.global_position.distance_squared_to(socket.origin):
				socket = other
			_fork_hint(car, socket, "Ready to adjust forks", _assignment_detail())
		Phase.LIFT, Phase.RECOVER:
			var lift_input := throttle_input - brake_input
			_fork_height = clampf(_fork_height + lift_input * delta * LIFT_RATE, 0.0, 1.0)
			car.set_work_pose(_fork_height)
			if _phase == Phase.LIFT:
				_pose_pallet(car)
			var target := _rack_socket(_pallet_index, _rack_levels[_pallet_index]) if _phase == Phase.LIFT else _pallets[_pallet_index].global_transform
			detail = "Gas up / Brake down  ·  %.2f / %.2f m" % [car.work_tip_world().y, target.origin.y + PALLET_BASE_OFFSET]
			if _phase == Phase.RECOVER and _recovery_height_matches(car):
				detail = "Ready to re-fork"
		Phase.WITHDRAW:
			if _carry_after_withdraw:
				_pose_pallet(car)
			var tip := _withdraw_socket.affine_inverse() * car.work_tip_world()
			var nearest_tip := tip.z - FORK_HALF_SPAN * absf(car.global_basis.x.dot(_withdraw_socket.basis.z))
			if nearest_tip > Equipment.PALLET_HALF_DEPTH + 0.08 and car.reverse_gear and car.linear_velocity.dot(_withdraw_socket.basis.z) > 0.1:
				if _carry_after_withdraw:
					_carry_to_rack(car)
				else:
					_finish_placement(car)
		Phase.HANDOVER:
			var offset := car.global_position - HANDOVER_CENTER
			if Vector2(offset.x, offset.z).length_squared() <= WORK_HINT_DISTANCE * WORK_HINT_DISTANCE:
				if not _stopped(car):
					detail = "Stop in handover bay"
				else:
					detail = "Ready to hand over" if _in_handover_bay(car) else "Fit the forklift inside the bay"
			else:
				detail = ""


func operate(car: ArcadeCar) -> void:
	if completed or not _stopped(car):
		return
	match _phase:
		Phase.PICKUP:
			if _fork_alignment_issue(car, _pallets[_pallet_index].global_transform).is_empty():
				_carry_to_rack(car)
				play_tool("fork_pickup", 198, 362, 0.23, 0.10)
		Phase.CARRY:
			for index in _racks.size():
				if _fork_alignment_issue(car, _rack_socket(index, 0)).is_empty():
					_rack_index = index
					_phase = Phase.LIFT
					park_lock = true
					objective = "Set pallet on shelf"
					action_label = "SET DOWN"
					break
		Phase.LIFT:
			_drop_pallet(car)
		Phase.RECOVER:
			if not _recovery_height_matches(car):
				return
			_begin_withdrawal(_pallets[_pallet_index].global_transform, true)
			play_tool("fork_pickup", 198, 362, 0.23, 0.10)
		Phase.HANDOVER:
			if _in_handover_bay(car):
				completed = true
				objective = "Shift complete"
				action_label = ""


func _show_pickup() -> void:
	detail = _assignment_detail()
	_set_city_target(_pickup_bays[_pallet_index], PALLET_LABELS[_pallet_index], "Align forks and stop", "FORK PALLET")


func _carry_to_rack(car: ArcadeCar) -> void:
	_phase = Phase.CARRY
	_fork_height = TRAVEL_LIFT
	car.set_work_pose(_fork_height)
	_pose_pallet(car)
	drive_factor = 0.72
	detail = _assignment_detail()
	_set_city_target(_racks[_pallet_index], RACK_LABELS[_pallet_index][_rack_levels[_pallet_index]], "Carry to the marked rack", "CONTROL FORKS")


func _pose_pallet(car: ArcadeCar) -> void:
	var fork_center := car.work_tip_world() + car.global_basis.z * FORK_CENTER_DEPTH
	_pallets[_pallet_index].global_transform = Transform3D(car.global_basis, fork_center - Vector3.UP * PALLET_BASE_OFFSET)


func _assignment_detail() -> String:
	return "%s  ·  %s" % [PALLET_LABELS[_pallet_index], RACK_LABELS[_pallet_index][_rack_levels[_pallet_index]]]


func _stopped(car: ArcadeCar) -> bool:
	return car.grounded and car.linear_velocity.length_squared() <= PARK_SPEED * PARK_SPEED


func _in_handover_bay(car: ArcadeCar) -> bool:
	var size := Vector2(HANDOVER_SIZE.y, HANDOVER_SIZE.x)
	var center := Vector2(HANDOVER_CENTER.x, HANDOVER_CENTER.z)
	return Rect2(center - size * 0.5, size).encloses(car.road_footprint())


func _recovery_height_matches(car: ArcadeCar) -> bool:
	var tip := _pallets[_pallet_index].to_local(car.work_tip_world())
	return absf(tip.y - PALLET_BASE_OFFSET) <= HEIGHT_TOLERANCE


func _place_fork_stop(car: ArcadeCar, socket: Transform3D) -> void:
	var reach := -(car.to_local(car.work_tip_world()).z + FORK_CENTER_DEPTH)
	var center := socket.origin + socket.basis.z * reach
	center.y = APRON_HEIGHT
	_fork_stop.global_transform = Transform3D(socket.basis, center)


func _fork_hint(car: ArcadeCar, socket: Transform3D, ready: String, approach: String) -> void:
	var offset := car.global_position - socket.origin
	if Vector2(offset.x, offset.z).length_squared() > WORK_HINT_DISTANCE * WORK_HINT_DISTANCE:
		detail = approach
		return
	var issue := _fork_alignment_issue(car, socket)
	if not issue.is_empty():
		detail = issue
	else:
		detail = ready if _stopped(car) else "Stop before using the forks"


func _fork_alignment_issue(car: ArcadeCar, socket: Transform3D) -> String:
	var fork_center := car.work_tip_world() + car.global_basis.z * FORK_CENTER_DEPTH
	var offset := socket.affine_inverse() * fork_center
	if absf(offset.x) >= 0.30 or car.global_basis.z.dot(socket.basis.z) <= FORK_ALIGNMENT:
		return "Center the forks on the opening"
	if offset.z >= INSERTION_TOLERANCE:
		return "Move forward a little"
	if offset.z <= -INSERTION_TOLERANCE:
		return "Reverse a little"
	return ""


func _rack_socket(index: int, level: int) -> Transform3D:
	return _racks[index].global_transform.translated_local(Equipment.RACK_DECKS[level])


func _drop_pallet(car: ArcadeCar) -> void:
	var base_y := car.work_tip_world().y - PALLET_BASE_OFFSET
	var level := _rack_levels[_pallet_index]
	var socket := _rack_socket(_rack_index, level)
	var correct := _rack_index == _pallet_index and absf(socket.origin.y - base_y) <= HEIGHT_TOLERANCE
	play_tool("pallet_landing", 99, 39, 0.19, 0.60)
	if not correct:
		quality += 1
		level = 1
		while level >= 0 and _rack_socket(_rack_index, level).origin.y > base_y + HEIGHT_TOLERANCE:
			level -= 1
		var first_pallet := _pallet_order[0]
		var occupied := stage == 1 and _rack_index == first_pallet and level == _rack_levels[first_pallet]
		if level < 0 or occupied:
			_pallets[_pallet_index].global_transform = _recovery_bay.global_transform.translated_local(Vector3(0, 0.05, -2.0))
			_phase = Phase.PICKUP
			park_lock = false
			drive_factor = 1.0
			_fork_height = 0.0
			car.set_work_pose(_fork_height)
			detail = "Align forks and stop"
			_set_city_target(_recovery_bay, RECOVERY_LABEL, "Misplaced  ·  " + RECOVERY_LABEL, "RE-FORK", ERROR_COLOR)
			return
		socket = _rack_socket(_rack_index, level)
	_pallets[_pallet_index].global_transform = socket
	if correct:
		_begin_withdrawal(socket, false)
	else:
		_phase = Phase.RECOVER
		var location: String = RACK_LABELS[_rack_index][level]
		_set_city_target(_racks[_rack_index], location, "Misplaced  ·  " + location, "RE-FORK", ERROR_COLOR)


func _begin_withdrawal(socket: Transform3D, carrying: bool) -> void:
	_phase = Phase.WITHDRAW
	_carry_after_withdraw = carrying
	_withdraw_socket = socket
	park_lock = false
	objective = "Reverse to clear forks"
	detail = ""
	action_label = ""


func _finish_placement(car: ArcadeCar) -> void:
	play_tool("pallet_seated", 139, 62, 0.27, 0.50)
	car.set_work_pose(0.0)
	_fork_height = 0.0
	drive_factor = 1.0
	stage += 1
	work_done += 1
	if stage == _pallets.size():
		_phase = Phase.HANDOVER
		_set_city_target(_handover, "Handover", "Stop in handover bay", "HAND OVER")
	else:
		_phase = Phase.PICKUP
		_show_pickup()


func _set_city_target(marker: Node3D, label: String, instruction: String, action: String, color := LINE_COLOR) -> void:
	set_target(marker, instruction, action)
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), label, color, [], APRON, APRON_HEIGHT)
