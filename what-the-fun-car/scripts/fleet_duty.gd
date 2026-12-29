@abstract
extends "res://scripts/dispatch_duty.gd"

const BAY_PARTS = preload("res://assets/cars/rally_bodywork.gd")
const MetroMap = preload("res://scripts/metro_city.gd")
const LINE_COLOR := Color("ffd681")
const WORK_TOLERANCE := 1.0

var _tool_player := AudioStreamPlayer.new()
var _tool_samples: Dictionary[String, AudioStreamWAV] = {}
var _brake_overridden := false


class Lift:
	enum Stop { NONE, RAISING, LOWERING, RELEASED }

	var extension := 0.0
	var _stop := Stop.NONE

	func set_extension(car: ArcadeCar, value: float) -> void:
		extension = value
		_stop = Stop.NONE
		car.set_work_pose(extension)

	func move(car: ArcadeCar, step: float, target_y: float) -> void:
		if step == 0.0:
			if _stop != Stop.NONE:
				_stop = Stop.RELEASED
			return
		var direction := Stop.RAISING if step > 0.0 else Stop.LOWERING
		if _stop == direction:
			return
		var can_stop := _stop == Stop.NONE
		var previous := extension
		var before := car.work_tip_world().y
		set_extension(car, clampf(extension + step, 0.0, 1.0))
		var after := car.work_tip_world().y
		if can_stop and ((before < target_y and after >= target_y) or (before > target_y and after <= target_y)):
			set_extension(car, lerpf(previous, extension, inverse_lerp(before, after, target_y)))
			_stop = direction


func tool_axis(brake_input: float) -> float:
	if not park_lock or brake_input == 0.0:
		_brake_overridden = false
	elif throttle_input > 0.0:
		_brake_overridden = true
	return throttle_input if _brake_overridden else throttle_input - brake_input


func inside_bay(car: ArcadeCar, bay: Node3D, size: Vector2) -> bool:
	var offset := bay.to_local(car.global_position)
	return absf(offset.x) <= size.x * 0.5 and absf(offset.z) <= size.y * 0.5


func ready_in_bay(car: ArcadeCar, bay: Node3D, size: Vector2) -> bool:
	return car.grounded and roundi(car.speed_kph) <= 15 and inside_bay(car, bay, size)


func vr_ready(car: ArcadeCar) -> bool:
	return not completed and not locked and _parked_for_work(car)


func _parked_for_work(_car: ArcadeCar) -> bool:
	return false


func vr_tool_active() -> bool:
	return false


func vr_auto_work(_car: ArcadeCar) -> void:
	pass


func setup(_vehicle_id: String, track: RacingTrack) -> void:
	_track = track
	add_child(_tool_player)
	_tool_player.volume_db = -7.5


func make_bay_at(pose: Transform3D, caption: String, size: Vector2) -> Node3D:
	var bay := Node3D.new()
	add_child(bay)
	bay.global_transform = pose
	for side: float in [-1.0, 1.0]:
		BAY_PARTS.block(bay, Vector3(side * size.x * 0.5, 0.045, 0), Vector3(0.14, 0.035, size.y), LINE_COLOR)
		BAY_PARTS.block(bay, Vector3(0, 0.045, side * size.y * 0.5), Vector3(size.x, 0.035, 0.14), LINE_COLOR)
	if not caption.is_empty():
		var sign := Label3D.new()
		sign.name = "BaySign"
		sign.text = caption
		sign.font = AppLocale.body_font()
		sign.pixel_size = 0.019
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color("fff0cc")
		sign.outline_modulate = Color("163842")
		sign.position = Vector3(size.x * 0.5 + 1.4, 2.8, -size.y * 0.35)
		bay.add_child(sign)
	return bay


func set_target(station: Node3D, instruction: String, action: String = "") -> void:
	target_position = station.global_position
	objective = instruction
	action_label = action


func guide_to(station: Node3D, instruction: String, action: String, other_markers: Array[Dictionary] = [], local_area := Rect2()) -> void:
	set_target(station, instruction, action)
	var point := Vector2(target_position.x, target_position.z)
	(_track as MetroMap).set_activity_destination(point, instruction, LINE_COLOR, other_markers, local_area, target_position.y)


func sync_cargo(_car: ArcadeCar) -> void:
	pass


func can_cycle_stop() -> bool:
	return false


func cycle_stop() -> void:
	assert(false, "This assignment has a fixed destination")


func play_tool(key: String) -> void:
	if not _tool_samples.has(key):
		_tool_samples[key] = load("res://assets/audio/work/%s.wav" % key)
	var sample := _tool_samples[key]
	if sample.loop_mode == AudioStreamWAV.LOOP_FORWARD and _tool_player.stream == sample and _tool_player.playing:
		return
	_tool_player.stream = sample
	_tool_player.play()


func stop_tool() -> void:
	_tool_player.stop()


func pause_tool(paused: bool) -> void:
	_tool_player.stream_paused = paused
