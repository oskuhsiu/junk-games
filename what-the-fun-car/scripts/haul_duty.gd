@abstract
extends "res://scripts/fleet_duty.gd"

const Yard = preload("res://scripts/haul_yard.gd")

var _bays: Array[Node3D] = []
var _items: Array[Node3D] = []
var _phase := ""
var _elapsed := 0.0
var _second_sound := false
var _duration := 0.0
var _load := 0
var _hint_time := 0.0


@abstract func _move_equipment(car: ArcadeCar, t: float, stroke: float) -> void
@abstract func _finish_operation(car: ArcadeCar) -> void


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	if _phase.is_empty():
		_hint_time = maxf(0.0, _hint_time - delta)
		if _hint_time == 0:
			detail = _idle_detail(roundi(car.global_position.distance_to(target_position)))
		return
	_elapsed = minf(_elapsed + delta, _duration)
	var sound_at := 0.82 if _phase == "winch" or _phase == "unload tow" else 0.45
	if not _second_sound and _elapsed >= _duration * sound_at:
		_second_sound = true
		match _phase:
			"winch":
				play_tool("winch_lock", 550, 86, 0.22, 0.49)
			"unload tow":
				play_tool("winch_release", 470, 98, 0.24, 0.45)
			"lift bin":
				play_tool("bin_compact", 122, 41, 0.43, 0.56)
	var t := _elapsed / _duration
	var stroke := minf(minf(t * 4, 1), (1.0 - t) * 4)
	_move_equipment(car, t, stroke)
	if t >= 1.0:
		park_lock = false
		_finish_operation(car)
		_phase = ""


func _idle_detail(distance: int) -> String:
	return "%d m to marker" % distance


func _feedback(message: String) -> void:
	detail = message
	_hint_time = 2.0


func _begin(operation: String, duration: float, message: String) -> void:
	_phase = operation
	_elapsed = 0
	_second_sound = false
	_duration = duration
	park_lock = true
	detail = message
	action_label = ""
