extends RefCounted

var laps: int
var countdown := 3.5
var lights := 0
var elapsed := 0.0
var paused := false
var done := false
var grace_left: float:
	get:
		return maxf(0.0, _deadline - elapsed)
var order: Array[int] = []
var penalty: Array[float] = []
var return_position: Array[bool] = []
var _deadline := INF
var _times: Array[float] = []
var _progress: Array[Dictionary] = []
var _splits: Array[Dictionary] = []
var _excursions: Array[Array] = []


func _init(opponents: int, required_laps := 3) -> void:
	laps = required_laps
	for id in opponents + 1:
		order.append(id)
		penalty.append(0.0)
		return_position.append(false)
		_times.append(INF)
		_progress.append({"lap": 0, "gate": -1, "distance": -10.0 - 8.0 * id, "outside": false})
		_splits.append({})
		_excursions.append([])


func tick(delta: float) -> bool:
	if done or paused:
		return false
	if countdown > 0.0:
		countdown = maxf(0.0, countdown - delta)
		if countdown > 0.000001:
			lights = mini(5, floori((3.5 - countdown + 0.000001) * 2))
			return false
		countdown = 0.0
		lights = 0
	elapsed += delta
	return true


func update(states: Array) -> void:
	if paused or done or countdown > 0:
		return
	var before := order.duplicate()
	for state: Dictionary in states:
		if state.is_empty() or finished(state.id):
			continue
		var id: int = state.id
		if state.events.any(func(event: Dictionary) -> bool: return event.time > _deadline):
			continue
		if state.outside and not _progress[id].outside:
			_excursions[id].append({"until": INF, "owed": []})
		for event: Dictionary in state.events:
			_splits[id][Vector2i(event.lap, event.gate)] = event.time
			if event.lap == laps and event.gate == 0:
				_times[id] = event.time
				_deadline = minf(_deadline, event.time + 90.0)
		_progress[id] = state.duplicate()
	order.sort_custom(_ahead)
	for id in order:
		var outings := _excursions[id]
		for i in range(outings.size() - 1, -1, -1):
			var trip: Dictionary = outings[i]
			var owed: Array = trip.owed
			if is_inf(trip.until):
				for other in before:
					if other == id:
						break
					if _ahead(id, other) and not owed.has(other):
						owed.append(other)
				if not _progress[id].outside:
					trip.until = elapsed + 10.0
			var expired: bool = minf(elapsed, _times[id]) > trip.until + 0.000001
			if not expired:
				for other in owed.duplicate():
					if _ahead(other, id):
						owed.erase(other)
			if finished(id) or expired:
				if not owed.is_empty():
					penalty[id] += 5.0
				outings.remove_at(i)
			elif owed.is_empty() and not is_inf(trip.until):
				outings.remove_at(i)
		return_position[id] = outings.any(func(trip: Dictionary) -> bool: return not trip.owed.is_empty())
	done = elapsed >= _deadline or order.all(finished)
	if done:
		order.sort_custom(_classified_ahead)


func finished(id: int) -> bool:
	return is_finite(_times[id])


func _ahead(a: int, b: int) -> bool:
	if _times[a] != _times[b]:
		return _times[a] < _times[b]
	var first := _progress[a]
	var second := _progress[b]
	if first.lap != second.lap:
		return first.lap > second.lap
	if first.gate != second.gate:
		return first.gate > second.gate
	if first.distance != second.distance:
		return first.distance > second.distance
	return a < b


func _classified_ahead(a: int, b: int) -> bool:
	var first := _times[a] + penalty[a]
	var second := _times[b] + penalty[b]
	return first < second if first != second else _ahead(a, b)


func gap(id: int, other: int) -> float:
	var keys := _splits[id].keys()
	for i in range(keys.size() - 1, -1, -1):
		if _splits[other].has(keys[i]):
			return _splits[id][keys[i]] - _splits[other][keys[i]]
	return NAN


func results() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id in order:
		rows.append({"id": id, "position": rows.size() + 1, "time": _times[id], "penalty": penalty[id],
			"total": _times[id] + penalty[id], "dnf": done and not finished(id), "lap": _progress[id].lap})
	return rows
