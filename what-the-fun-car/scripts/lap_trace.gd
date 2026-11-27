extends RefCounted

const SAMPLE_RATE := 20
const PHYSICS_VERSION := 1

var route_id: String
var vehicle_id: String
var rules_id: String
var physics_version := PHYSICS_VERSION
var times := PackedFloat64Array()
var positions := PackedVector3Array()
var rotations: Array[Quaternion] = []
var _tick_pose: Transform3D
var _tick_time := 0.0


func _init(route: String, vehicle: String, rules: String, start: Transform3D) -> void:
	route_id = route
	vehicle_id = vehicle
	rules_id = rules
	_tick_pose = start
	_append(0.0, start)


func record_tick(time: float, pose: Transform3D, finish_fraction: float = 1.0, finished: bool = false) -> void:
	if finished:
		pose = _tick_pose.interpolate_with(pose, finish_fraction)
	var sample_time := float(times.size()) / SAMPLE_RATE
	while sample_time < time:
		var weight := (sample_time - _tick_time) / (time - _tick_time)
		_append(sample_time, _tick_pose.interpolate_with(pose, weight))
		sample_time = float(times.size()) / SAMPLE_RATE
	if finished or sample_time == time:
		_append(time, pose)
	_tick_time = time
	_tick_pose = pose


func _append(time: float, pose: Transform3D) -> void:
	times.append(time)
	positions.append(pose.origin)
	rotations.append(pose.basis.get_rotation_quaternion())


func pose_at(time: float) -> Transform3D:
	var right := mini(times.bsearch(time), times.size() - 1)
	if right == 0 or time >= times[right]:
		return Transform3D(Basis(rotations[right]), positions[right])
	var left := right - 1
	var weight := inverse_lerp(times[left], times[right], time)
	return Transform3D(Basis(rotations[left].slerp(rotations[right], weight)), positions[left].lerp(positions[right], weight))
