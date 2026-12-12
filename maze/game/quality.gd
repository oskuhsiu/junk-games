extends RefCounted

signal changed
signal sampled(p95_ms: float)
signal over_budget(p95_ms: float)

const AUTO := Vector3i(-1, -1, -1)
var locks := AUTO
var levels := Vector3i.ONE
var _ceiling := Vector3i(2, 2, 2)
var _trial := -1
var _last := -1
var _cooldown := 0
var _elapsed := 0
var _slow := 0
var _fast := 0
var _frames := PackedInt64Array()

func new_game() -> void:
	_ceiling = Vector3i(2, 2, 2)
	levels = Vector3i.ONE
	_reset(0)

func configure(next: Vector3i) -> void:
	if next == locks:
		return
	locks = next
	_reset(5000000)

func _reset(delay: int) -> void:
	for axis in 3:
		if locks[axis] >= 0:
			levels[axis] = locks[axis]
		else:
			levels[axis] = mini(levels[axis], _ceiling[axis])
	_trial = -1
	_last = -1
	_cooldown = delay
	_elapsed = 0
	_frames.clear()
	_slow = 0
	_fast = 0
	changed.emit()

func update(playing: bool, now := Time.get_ticks_usec()) -> void:
	var before := _last
	_last = now if playing else -1
	if not playing or before < 0:
		return
	var duration := now - before
	if _cooldown > 0:
		_cooldown -= duration
		return
	_elapsed += duration
	_frames.append(duration)
	if _elapsed < 2000000:
		return
	_frames.sort()
	var p95 := _frames[ceili(_frames.size() * 0.95) - 1] / 1000.0
	_elapsed = 0
	_frames.clear()
	sampled.emit(p95)
	_slow = _slow + 1 if p95 > 20.0 else 0
	_fast = _fast + 1 if p95 <= 17.5 else 0
	if _slow < 3 and _fast < 10:
		return
	var promote := _fast == 10
	var axis := -1
	if not promote and _trial >= 0:
		axis = _trial
		_ceiling[axis] = levels[axis] - 1
	else:
		for i in [0, 1, 2] if promote else [2, 1, 0]:
			if locks[i] >= 0:
				continue
			if promote and levels[i] < _ceiling[i] and (axis < 0 or levels[i] < levels[axis]):
				axis = i
			if not promote and levels[i] > 0 and (axis < 0 or levels[i] > levels[axis]):
				axis = i
	_slow = 0
	_fast = 0
	if axis < 0:
		if not promote:
			over_budget.emit(p95)
		return
	levels[axis] += 1 if promote else -1
	_trial = axis if promote else -1
	_cooldown = 5000000
	print("Quality at ", now / 1000000.0, " s, P95 ", p95, " ms, UI/material/model ", levels)
	changed.emit()
