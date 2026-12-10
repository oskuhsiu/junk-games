extends "res://scripts/works_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const CALL := ["metro_excavation_v1", "Midtown Drain Work", "Clear two blockages on Midtown Boulevard, stow the bucket and hand over."]
const WORK_BAYS := [Vector3(65.5, 0.0, 337.0), Vector3(65.5, 0.0, 305.0)]
const BAY_NAMES := ["Midtown Drain A", "Midtown Drain B"]
const WORK_ASSIGNMENTS := [[0], [1], [0, 1], [1, 0]]
const PARK_CENTER_Z := 0.25
const PARK_HALF_SIZE := Vector2(0.72, 1.02)
const PARK_ALIGNMENT := cos(deg_to_rad(10.0))

enum Closure { CLEARING, STOW, STOWING, HANDOVER }

var _closure := Closure.CLEARING
var _stow_fraction := 0.0
var _work_sites: Array = [0, 1]


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, WORK_BAYS[0] + Vector3(0.0, 0.76, 26.0))


func _setup_excavator() -> void:
	if shift_seed >= 0:
		_work_sites = WORK_ASSIGNMENTS[shift_seed % WORK_ASSIGNMENTS.size()]
	for index: int in _work_sites:
		var bay := make_bay_at(Transform3D(Basis.IDENTITY, WORK_BAYS[index]), AppLocale.t(BAY_NAMES[index]), Vector2(5.2, 7.8))
		City.Guidance.add_work_direction(bay, [2.5], LINE_COLOR)
		_add_drain(bay)
		_bins[-1].get_parent_node_3d().position += Vector3(0.35, 0.0, -0.35)
		for side: float in [-1.0, 1.0]:
			BAY_PARTS.block(bay, Vector3(side * 1.30, 0.052, PARK_CENTER_Z), Vector3(0.13, 0.03, 3.3), LINE_COLOR)
			BAY_PARTS.block(bay, Vector3(side * 1.04, 0.052, PARK_CENTER_Z), Vector3(0.50, 0.03, 0.13), LINE_COLOR)


func describe_quality(value: float) -> String:
	return "Spills  ·  %d" % roundi(value)


func _show_work() -> void:
	work_text = "Cleared  ·  %d/%d" % [work_done, _work_sites.size()]
	var bay := bays[mini(stage, bays.size() - 1)]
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
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, LINE_COLOR)


func _digger_ready(car: ArcadeCar) -> bool:
	var bay := bays[stage]
	if not _parked_in(bay, car) or car.global_basis.z.dot(bay.global_basis.z) < PARK_ALIGNMENT:
		return false
	var point := bay.to_local(car.global_position)
	return absf(point.x) <= PARK_HALF_SIZE.x and absf(point.z - PARK_CENTER_Z) <= PARK_HALF_SIZE.y and super._digger_ready(car)


func _parked_in(bay: Node3D, car: ArcadeCar) -> bool:
	return car.grounded and car.linear_velocity.length() * 3.6 < 1.0 and _near(bay, car, 2.3)


func _over_bin(car: ArcadeCar) -> bool:
	var point := _bins[stage].get_parent_node_3d().to_local(car.work_tip_world())
	return absf(point.x) < 0.92 and absf(point.z) < 0.92 and point.y >= 1.15


func _loaded_deployment() -> float:
	return lerpf(1.0, 0.55, smoothstep(0.0, 0.5, _phase_time))


func _on_blockages_cleared(_car: ArcadeCar) -> void:
	park_lock = true
	_closure = Closure.STOW


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	match _closure:
		Closure.CLEARING:
			if _load.visible:
				super.advance(delta, car, brake_input)
			else:
				detail = "Ready to dig" if _digger_ready(car) else "Stop in the marked bay"
		Closure.STOWING:
			_stow_fraction = move_toward(_stow_fraction, 0.0, delta / 0.7)
			car.set_work_pose(_loaded_deployment() * _stow_fraction, _swing * _stow_fraction, _stow_fraction)
			if _stow_fraction == 0.0:
				park_lock = false
				_closure = Closure.HANDOVER
				_show_work()


func operate(car: ArcadeCar) -> void:
	match _closure:
		Closure.CLEARING:
			var was_loaded := _load.visible
			super.operate(car)
			if not was_loaded and _load.visible:
				_set_city_target(_bins[stage].get_parent_node_3d(), "Yellow Hopper", "Tip the loaded bucket over the yellow hopper", "TIP")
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
