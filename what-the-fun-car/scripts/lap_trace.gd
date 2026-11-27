class_name RecordedLap
extends RefCounted

const SAMPLE_RATE := 20
const PHYSICS_VERSION := 1
const FORMAT_VERSION := 1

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


func save_best(path: String) -> Error:
	var samples: Array = []
	for i in times.size():
		var p := positions[i]
		var q := rotations[i]
		samples.append({"time": times[i], "position": [p.x, p.y, p.z], "rotation": [q.x, q.y, q.z, q.w]})
	var data := {"format_version": FORMAT_VERSION, "physics_version": physics_version,
		"route": route_id, "vehicle": vehicle_id, "rules": rules_id, "lap_seconds": times[-1], "samples": samples}
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_string(JSON.stringify(data, "", false, true)):
		return ERR_FILE_CANT_WRITE
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path)


static func load_best(path: String, route: String, vehicle: String, rules: String, best: float) -> RecordedLap:
	if best <= 0.0 or not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if file == null or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	if not is_same(data.get("format_version"), float(FORMAT_VERSION)) or not is_same(data.get("physics_version"), float(PHYSICS_VERSION)):
		return null
	if not is_same(data.get("route"), route) or not is_same(data.get("vehicle"), vehicle) or not is_same(data.get("rules"), rules):
		return null
	if not data.get("lap_seconds") is float or absf(data.lap_seconds - best) > 0.0000001:
		return null
	if not data.get("samples") is Array or data.samples.size() < 2:
		return null
	var trace: RecordedLap
	for i in data.samples.size():
		var sample: Variant = data.samples[i]
		if not sample is Dictionary or not sample.get("time") is float:
			return null
		var t: float = sample.time
		if not is_finite(t) or t < 0.0 or (i > 0 and t <= trace.times[-1]):
			return null
		if i == data.samples.size() - 1:
			if t != data.lap_seconds or t - trace.times[-1] > 1.0 / SAMPLE_RATE + 0.0000001:
				return null
		elif t != float(i) / SAMPLE_RATE:
			return null
		var p: Variant = sample.get("position")
		var q: Variant = sample.get("rotation")
		if not _finite_components(p, 3) or not _finite_components(q, 4):
			return null
		var position := Vector3(p[0], p[1], p[2])
		var rotation := Quaternion(q[0], q[1], q[2], q[3])
		if not position.is_finite() or not rotation.is_normalized():
			return null
		if i == 0:
			trace = RecordedLap.new(route, vehicle, rules, Transform3D(Basis(rotation), position))
		else:
			trace.times.append(t)
			trace.positions.append(position)
			trace.rotations.append(rotation)
	return trace


static func _finite_components(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for component: Variant in value:
		if not component is float or not is_finite(component):
			return false
	return true
