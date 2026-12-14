extends RefCounted

const FOOTPRINT_HALF := 0.18

var id: int
var race: bool
var gates: Array[Dictionary]
var length: float
var half_width: float
var laps: Array[Dictionary] = []
var sectors := PackedFloat64Array()
var gate := -1
var distance := 0.0
var valid := true
var missed := false
var lap_start := -1.0
var _sector_start := 0.0
var _lap_origin := 0.0
var _last_nose: Vector3
var _last_time: float


func _init(number: int, circuit, competition: bool) -> void:
	id = number
	race = competition
	gates = circuit.gates
	length = circuit.track_length
	half_width = circuit.road_width / 2.0
	if race:
		lap_start = 0.0


func reset_sample(nose: Vector3, metres: float, time: float) -> void:
	_last_nose = nose
	_last_time = time
	distance = metres
	missed = false
	if not race:
		lap_start = -1
		gate = -1
		sectors.clear()
		valid = true


func update(nose: Vector3, metres: float, contacts: PackedFloat32Array, time: float) -> Dictionary:
	var outside := true
	for x in contacts:
		if absf(x) <= half_width + FOOTPRINT_HALF + 0.000001:
			outside = false
			break
	if outside and lap_start >= 0:
		valid = false
	var events: Array[Dictionary] = []
	var next := (gate + 1) % gates.size()
	var target: float = _lap_origin + (length if next == 0 and gate >= 0 else gates[next].distance)
	var stamp := _crossing(gates[next], nose, time)
	if gate >= 0 or race:
		if metres > target + 3.0:
			missed = true
			valid = false
		if absf(metres - target) > 10.0:
			stamp = -1.0
	if missed and not race and stamp < 0:
		var restart := _crossing(gates[0], nose, time)
		if restart >= 0.0:
			stamp = restart
			next = 0
			sectors.clear()
	if stamp >= 0:
		missed = false
		gate = next
		if gate == 0:
			if sectors.size() == 2:
				sectors.append(stamp - _sector_start)
				laps.append({"time": stamp - lap_start, "sectors": sectors, "valid": valid})
				lap_start = stamp
			elif not race:
				lap_start = stamp
			_lap_origin = roundf(metres / length) * length
			sectors = PackedFloat64Array()
			_sector_start = lap_start
		elif gates[gate].sector > 0:
			sectors.append(stamp - _sector_start)
			_sector_start = stamp
		events.append({"id": id, "lap": laps.size(), "gate": gate, "time": stamp, "valid": valid})
		if gate == 0 and (not race or not laps.is_empty()):
			valid = not outside
		distance = metres
	elif not missed and metres <= target:
		distance = metres
	_last_nose = nose
	_last_time = time
	return {"id": id, "lap": laps.size(), "gate": gate, "distance": distance,
		"outside": outside, "valid": valid, "events": events}


func _crossing(line: Dictionary, nose: Vector3, time: float) -> float:
	var frame: Transform3D = line.frame
	var before := frame.basis.z.dot(_last_nose - frame.origin)
	var after := frame.basis.z.dot(nose - frame.origin)
	if before <= 0 or after > 0:
		return -1.0
	var fraction := before / (before - after)
	var hit := _last_nose.lerp(nose, fraction) - frame.origin
	if absf(frame.basis.x.dot(hit)) > line.half_width:
		return -1.0
	return lerpf(_last_time, time, fraction)
