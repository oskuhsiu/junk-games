extends "res://scripts/fleet_duty.gd"

const WorksScenery = preload("res://scripts/works_scenery.gd")
const City = preload("res://scripts/metro_city.gd")
const TITLE := "Midtown Drain Work"
const WORK_BAYS := [Vector3(62.5, 0.0, 337.0), Vector3(62.5, 0.0, 305.0)]
const BAY_NAMES := ["Midtown Drain A", "Midtown Drain B"]
const VARIANTS := [[0], [1], [0, 1], [1, 0]]
const BAY_SIZE := Vector2(5.2, 7.8)
const PARK_CENTER_Z := 0.25
const PARK_HALF_SIZE := Vector2(1.30, 1.65)
const PARK_ALIGNMENT := cos(deg_to_rad(40.0))
const LIFT_HEIGHT := 2.1
const SLEW_SPEED := 1.8
const CARRY_CURL := -0.32
const TIP_CURL := 1.55

enum Closure { CLEARING, DIGGING, SWING, TIPPING, STOW, STOWING, HANDOVER }

var bays: Array[Node3D] = []
var _props := WorksScenery.new()
var _pieces: Array[Node3D] = []
var _bins: Array[Node3D] = []
var _load: Node3D
var _spill: Node3D
var _phase_time := 0.0
var _swing := 0.0
var _swing_target := 0.0
var _drop_start := Vector3.ZERO
var _caught := false
var _closure := Closure.CLEARING
var _stow_fraction := 0.0
var _work_sites: Array


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, WORK_BAYS[0] + Vector3(0.0, 0.76, 26.0))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	add_child(_props)
	_props.set_process(false)
	_work_sites = VARIANTS[shift_seed % VARIANTS.size()]
	for index: int in _work_sites:
		var bay := make_bay_at(Transform3D(Basis.IDENTITY, WORK_BAYS[index]), AppLocale.t(BAY_NAMES[index]), BAY_SIZE)
		City.Guidance.add_work_direction(bay, [2.5], LINE_COLOR)
		bays.append(bay)
		var parts := _props.drain(bay, 1.0 if index == 0 else -1.0)
		_pieces.append(parts[0])
		_bins.append(parts[1])
		for side: float in [-1.0, 1.0]:
			BAY_PARTS.block(bay, Vector3(side * PARK_HALF_SIZE.x, 0.052, PARK_CENTER_Z), Vector3(0.13, 0.03, PARK_HALF_SIZE.y * 2.0), LINE_COLOR)
			BAY_PARTS.block(bay, Vector3(side * 1.04, 0.052, PARK_CENTER_Z), Vector3(0.50, 0.03, 0.13), LINE_COLOR)
	_load = _props.bucket_load(self)
	_load.hide()
	_show_work()


func describe_work() -> String:
	return "Cleared  ·  %d/%d" % [work_done, _work_sites.size()]


func describe_quality(value: float) -> String:
	return "Spills  ·  %d" % roundi(value)


func _show_work() -> void:
	var bay := bays[mini(stage, bays.size() - 1)]
	detail = ""
	match _closure:
		Closure.CLEARING:
			_set_city_target(bay, BAY_NAMES[_work_sites[stage]], "Park facing the arrow", "DIG")
		Closure.STOW:
			_set_city_target(bay, BAY_NAMES[_work_sites[-1]], "Stow the empty bucket", "STOW")
			detail = "All blockages cleared"
		Closure.STOWING:
			set_target(bay, "Wait for the bucket to retract")
		Closure.HANDOVER:
			set_target(bay, "Hand over at the marked bay", "HAND OVER")
			detail = "Bucket stowed"


func _set_city_target(marker: Node3D, caption: String, instruction: String, action: String) -> void:
	set_target(marker, instruction, action)
	var center := bays[mini(stage, bays.size() - 1)].global_position
	var area := Rect2(Vector2(center.x, center.z) - BAY_SIZE * 0.5, BAY_SIZE)
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, LINE_COLOR, [], area)


func _digger_ready(car: ArcadeCar) -> bool:
	var bay := bays[stage]
	return _parked_in(bay, car) and car.global_basis.z.dot(bay.global_basis.z) >= PARK_ALIGNMENT


func _parked_in(bay: Node3D, car: ArcadeCar) -> bool:
	var point := bay.to_local(car.global_position)
	return car.grounded and car.linear_velocity.length() * 3.6 < 2.5 and absf(point.x) <= PARK_HALF_SIZE.x and absf(point.z - PARK_CENTER_Z) <= PARK_HALF_SIZE.y


func _over_bin(car: ArcadeCar) -> bool:
	var point := _bins[stage].get_parent_node_3d().to_local(car.work_tip_world())
	return absf(point.x) <= WORK_TOLERANCE and absf(point.z) <= WORK_TOLERANCE and point.y >= 1.15


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	var axis := tool_axis(brake_input)
	_phase_time += delta
	match _closure:
		Closure.CLEARING:
			if not _digger_ready(car):
				detail = "Stop in the marked bay"
			elif _spill != null:
				detail = "Spill · dig again"
			else:
				detail = "Ready to dig"
		Closure.DIGGING:
			var soil := _pieces[stage].global_position
			var lift := smoothstep(0.35, 0.80, _phase_time)
			var tip := soil.lerp(Vector3(soil.x, LIFT_HEIGHT, soil.z), lift)
			car.reach_with_excavator(tip, lerpf(0.60, CARRY_CURL, lift), smoothstep(0.0, 0.35, _phase_time))
			if _phase_time >= 0.35:
				_pieces[stage].hide()
				_load.global_position = car.work_tip_world()
				_load.show()
			if lift == 1.0:
				_closure = Closure.SWING
				_set_city_target(_bins[stage].get_parent_node_3d(), "Yellow Hopper", "Swing to the yellow hopper", "TIP")
				var pivot := car.crane_pivot_world()
				_swing_target = (soil - pivot).slide(Vector3.UP).signed_angle_to((target_position - pivot).slide(Vector3.UP), Vector3.UP)
				_swing = 0.0
				detail = "GO to swing right" if _swing_target < 0.0 else "BRAKE to swing left"
		Closure.SWING:
			var step := -axis * delta * SLEW_SPEED
			var direction := signf(_swing_target)
			var next := clampf(_swing + step * direction, -0.6, absf(_swing_target))
			if next != _swing:
				play_tool("carriage_swing")
			else:
				stop_tool()
			_swing = next
			var pivot := car.crane_pivot_world()
			var arm := (_pieces[stage].global_position - pivot).slide(Vector3.UP)
			var reach := (target_position - pivot).slide(Vector3.UP).length()
			var radius := lerpf(arm.length(), reach, smoothstep(0.0, absf(_swing_target), _swing))
			var tip := pivot + arm.normalized().rotated(Vector3.UP, _swing * direction) * radius
			tip.y = LIFT_HEIGHT
			car.reach_with_excavator(tip, CARRY_CURL)
			_load.global_position = car.work_tip_world()
			if _over_bin(car):
				detail = "Hopper aligned · tip now"
			else:
				detail = "GO to swing right" if direction < 0.0 else "BRAKE to swing left"
		Closure.TIPPING:
			var fall := smoothstep(0.12, 0.48, _phase_time)
			var end := _bins[stage].global_position if _caught else Vector3(_drop_start.x, 0.22, _drop_start.z)
			var retract := 0.0 if _caught and stage == bays.size() - 1 else smoothstep(0.32, 0.55, _phase_time)
			car.reach_with_excavator(_drop_start, lerpf(CARRY_CURL, TIP_CURL, smoothstep(0.0, 0.24, _phase_time)), 1.0 - retract)
			_load.global_position = _drop_start.lerp(end, fall)
			if _phase_time >= 0.55:
				_load.hide()
				park_lock = false
				_closure = Closure.CLEARING
				if _caught:
					_bins[stage].show()
					work_done += 1
					stage += 1
					if stage == bays.size():
						park_lock = true
						_closure = Closure.STOW
				else:
					quality += 1.0
					_spill = _props.bucket_load(self)
					_spill.global_position = end
					_pieces[stage].show()
				_show_work()
		Closure.STOWING:
			_stow_fraction = move_toward(_stow_fraction, 0.0, delta / 0.7)
			car.reach_with_excavator(_drop_start, TIP_CURL, _stow_fraction)
			if _stow_fraction == 0.0:
				park_lock = false
				_closure = Closure.HANDOVER
				_show_work()


func _parked_for_work(car: ArcadeCar) -> bool:
	match _closure:
		Closure.CLEARING:
			return _digger_ready(car)
		Closure.HANDOVER:
			return _parked_in(bays[-1], car)
	return false


func vr_tool_active() -> bool:
	return _closure == Closure.SWING or _closure == Closure.STOW


func operate(car: ArcadeCar) -> void:
	match _closure:
		Closure.CLEARING:
			if _digger_ready(car):
				park_lock = true
				if _spill != null:
					_spill.queue_free()
					_spill = null
				_phase_time = 0.0
				_closure = Closure.DIGGING
				detail = ""
				set_target(bays[stage], "Digging")
				play_tool("digging_teeth")
		Closure.SWING:
			_caught = _over_bin(car)
			_drop_start = car.work_tip_world()
			_phase_time = 0.0
			_closure = Closure.TIPPING
			detail = ""
			set_target(_bins[stage].get_parent_node_3d(), "Tipping")
			play_tool("soil_tipping")
		Closure.STOW:
			_closure = Closure.STOWING
			_stow_fraction = 1.0
			_show_work()
		Closure.HANDOVER:
			if _parked_in(bays[-1], car):
				completed = true
				objective = "Shift complete"
				action_label = ""
			else:
				detail = "Stop in the marked bay"
