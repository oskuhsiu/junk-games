@abstract
extends "res://scripts/fleet_duty.gd"

const Yard = preload("res://scripts/haul_yard.gd")
const HALF_WIDTH := 4.5
const PATCH_LENGTH := 4.0
const PATCH_REACH := PATCH_LENGTH * 0.5 + WORK_TOLERANCE

var _pending: Array[Node3D] = []
var _strips: Dictionary[Node3D, Vector2] = {}
var _vr_strip: Node3D
var _deployed := false
var _deploy_action: String
var _stow_action: String
var _instruction: String
var _navigation_area := Rect2()
var _contact_time := 0.0


@abstract func _build_patch(patch: Node3D) -> void
@abstract func _work_patch(patch: Node3D, car: ArcadeCar) -> void


static func street_pose(edge_id: String, distance: float, offset: float) -> Transform3D:
	var sample := MetroCityRoads.sample_edge(MetroCityRoads.edge_by_id(edge_id), distance)
	var point: Vector2 = sample.pos + sample.right * offset
	return Transform3D(Basis.looking_at(Vector3(sample.dir.x, 0, sample.dir.y)), Vector3(point.x, 0.012, point.y))


func add_strip(pose: Transform3D, count: int) -> Node3D:
	var size := Vector2(HALF_WIDTH * 2.0, count * PATCH_LENGTH)
	var bay := make_bay_at(pose, "", size)
	_strips[bay] = size + Vector2.DOWN * (2.0 * WORK_TOLERANCE)
	for i in count:
		var patch := Yard.group(bay, Vector3(0, 0, ((count - 1) * 0.5 - i) * PATCH_LENGTH))
		_build_patch(patch)
		_pending.append(patch)
	return bay


func start_work(title: String, deploy: String, stow: String, instruction: String) -> void:
	_deploy_action = deploy
	_stow_action = stow
	_instruction = instruction
	detail = deploy
	guide_to(_pending[0], title, deploy, [], _navigation_area)


func vr_auto_work(car: ArcadeCar) -> void:
	if completed:
		return
	var strip: Node3D
	if car.grounded and not _pending.is_empty():
		for bay: Node3D in _strips:
			if inside_bay(car, bay, _strips[bay]):
				strip = bay
				break
	if strip == _vr_strip:
		return
	if _deployed:
		operate(car)
	_vr_strip = strip
	if strip != null:
		operate(car)


func operate(car: ArcadeCar) -> void:
	_deployed = not _deployed
	_contact_time = 0.0
	car.set_work_pose(float(_deployed))
	action_label = _stow_action if _deployed else _deploy_action
	detail = _instruction if _deployed else _deploy_action
	if not _deployed:
		stop_tool()


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if _contact_time > 0.0:
		_contact_time = maxf(0.0, _contact_time - delta)
		if _contact_time == 0.0:
			stop_tool()
	if not _deployed or not car.grounded or _pending.is_empty():
		return
	var before := work_done
	var nearest: Node3D
	var distance := INF
	for i in range(_pending.size() - 1, -1, -1):
		var patch := _pending[i]
		var offset := patch.to_local(car.global_position)
		if absf(offset.x) <= HALF_WIDTH and absf(offset.z) <= PATCH_REACH:
			_work_patch(patch, car)
			_pending.remove_at(i)
			work_done += 1
		elif offset.length_squared() < distance:
			nearest = patch
			distance = offset.length_squared()
	if work_done == before:
		return
	_contact_time = 0.6
	if _pending.is_empty():
		_finish_surface(car)
		return
	if nearest.global_position != target_position:
		guide_to(nearest, objective, action_label, [], _navigation_area)


func _finish_surface(car: ArcadeCar) -> void:
	stop_tool()
	car.set_work_pose(0)
	_deployed = false
	completed = true
	action_label = ""


func register_impact(impact: float) -> void:
	if _deployed and impact > 3.0:
		quality += 1.0


func describe_quality(value: float) -> String:
	return "Rough events  ·  %d" % roundi(value)
