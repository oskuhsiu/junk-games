extends "res://scripts/fleet_duty.gd"

const WorksScenery = preload("res://scripts/works_scenery.gd")
const City = preload("res://scripts/metro_city.gd")
const CALL := ["metro_excavation_v1", "Midtown Drain Work", "Clear two blockages on Midtown Boulevard, stow the bucket and hand over."]
const WORK_BAYS := [Vector3(65.5, 0.0, 337.0), Vector3(65.5, 0.0, 305.0)]
const BAY_NAMES := ["Midtown Drain A", "Midtown Drain B"]
const WORK_ASSIGNMENTS := [[0], [1], [0, 1], [1, 0]]
const PARK_CENTER_Z := 0.25
const PARK_HALF_SIZE := Vector2(0.72, 1.02)
const PARK_ALIGNMENT := cos(deg_to_rad(10.0))

enum Closure { CLEARING, STOW, STOWING, HANDOVER }

var bays: Array[Node3D] = []
var _props := WorksScenery.new()
var _pieces: Array[Node3D] = []
var _bins: Array[Node3D] = []
var _load: Node3D
var _spill: Node3D
var _phase_time := 0.0
var _swing := 0.0
var _closure := Closure.CLEARING
var _stow_fraction := 0.0
var _work_sites: Array = [0, 1]


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, WORK_BAYS[0] + Vector3(0.0, 0.76, 26.0))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	add_child(_props)
	_props.set_process(false)
	if shift_seed >= 0:
		_work_sites = WORK_ASSIGNMENTS[shift_seed % WORK_ASSIGNMENTS.size()]
	for index: int in _work_sites:
		var bay := make_bay_at(Transform3D(Basis.IDENTITY, WORK_BAYS[index]), AppLocale.t(BAY_NAMES[index]), Vector2(5.2, 7.8))
		City.Guidance.add_work_direction(bay, [2.5], LINE_COLOR)
		bays.append(bay)
		var parts := _props.drain(bay)
		_pieces.append(parts[0])
		_bins.append(parts[1])
		_bins[-1].get_parent_node_3d().position += Vector3(0.35, 0.0, -0.35)
		for side: float in [-1.0, 1.0]:
			BAY_PARTS.block(bay, Vector3(side * 1.30, 0.052, PARK_CENTER_Z), Vector3(0.13, 0.03, 3.3), LINE_COLOR)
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
	var offset := (car.work_tip_world() - _pieces[stage].global_position).slide(Vector3.UP)
	return absf(point.x) <= PARK_HALF_SIZE.x and absf(point.z - PARK_CENTER_Z) <= PARK_HALF_SIZE.y and car.speed_kph <= 2.0 and offset.length_squared() <= 1.44


func _parked_in(bay: Node3D, car: ArcadeCar) -> bool:
	var offset := (bay.global_position - car.global_position).slide(Vector3.UP)
	return car.grounded and car.linear_velocity.length() * 3.6 < 1.0 and offset.length_squared() <= 2.3 * 2.3


func _over_bin(car: ArcadeCar) -> bool:
	var point := _bins[stage].get_parent_node_3d().to_local(car.work_tip_world())
	return absf(point.x) < 0.92 and absf(point.z) < 0.92 and point.y >= 1.15


func _loaded_deployment() -> float:
	return lerpf(1.0, 0.55, smoothstep(0.0, 0.5, _phase_time))


func _pose_loaded_bucket(car: ArcadeCar) -> void:
	car.set_work_pose(_loaded_deployment(), _swing, 1.0)
	_load.global_position = car.work_tip_world()


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	match _closure:
		Closure.CLEARING:
			if _load.visible:
				if _phase_time < 0.42 and _phase_time + delta >= 0.42:
					play_tool("carriage_swing", 89, 154, 0.37, 0.20, true)
				_phase_time += delta
				_swing = -1.5 * (0.5 - 0.5 * cos(_phase_time * 1.8))
				_pose_loaded_bucket(car)
				detail = "Hopper aligned · tip now" if _over_bin(car) else "Wait for the bucket to swing over yellow"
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
			if _load.visible:
				var caught := _over_bin(car)
				park_lock = false
				_load.hide()
				play_tool("soil_tipping", 142, 61, 0.46, 0.89)
				if caught:
					_bins[stage].show()
					work_done += 1
					stage += 1
					if stage == _pieces.size():
						park_lock = true
						_closure = Closure.STOW
					else:
						car.set_work_pose(0.0)
				else:
					car.set_work_pose(0.0)
					quality += 1.0
					_spill = _props.bucket_load(self)
					_spill.global_position = _load.global_position.slide(Vector3.UP) + Vector3.UP * 0.22
					_pieces[stage].show()
				_show_work()
			elif _digger_ready(car):
				park_lock = true
				if _spill != null:
					_spill.queue_free()
					_spill = null
				_pieces[stage].hide()
				_phase_time = 0.0
				_swing = 0.0
				_load.show()
				_pose_loaded_bucket(car)
				play_tool("digging_teeth", 177, 50, 0.43, 0.72)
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
