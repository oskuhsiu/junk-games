@abstract
extends "res://scripts/dispatch_duty.gd"

const BAY_PARTS = preload("res://assets/cars/rally_bodywork.gd")
const LINE_COLOR := Color("ffd681")

var _tool_player := AudioStreamPlayer.new()
var _tool_samples: Dictionary[String, AudioStreamWAV] = {}


func setup(_vehicle_id: String, track: RacingTrack) -> void:
	_track = track
	add_child(_tool_player)
	_tool_player.volume_db = -12.0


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


func can_cycle_stop() -> bool:
	return false


func cycle_stop() -> void:
	assert(false, "This assignment has a fixed destination")


func play_tool(key: String, from_hz: float, to_hz: float, seconds: float, noise: float = 0.15, looping: bool = false) -> void:
	if not _tool_samples.has(key):
		var sample_rate := 22050
		var frames := maxi(1, roundi(seconds * sample_rate))
		var data := PackedByteArray()
		data.resize(frames * 2)
		var random := RandomNumberGenerator.new()
		random.seed = key.hash()
		var phase := 0.0
		var rumble := 0.0
		for i in frames:
			var progress := float(i) / frames
			phase += TAU * lerpf(from_hz, to_hz, progress) / sample_rate
			rumble = lerpf(rumble, random.randf_range(-1.0, 1.0), 0.58)
			var tone := (sin(phase) + 0.23 * sin(phase * 2.0)) * 0.75
			var envelope := minf(1.0, minf(i, frames - i - 1) / 90.0)
			if not looping:
				envelope *= 1.0 - 0.72 * progress
			data.encode_s16(i * 2, roundi(lerpf(tone, rumble, noise) * envelope * 26000))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = sample_rate
		stream.data = data
		if looping:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = frames
		_tool_samples[key] = stream
	var sample := _tool_samples[key]
	if looping and _tool_player.stream == sample and _tool_player.playing:
		return
	_tool_player.stream = sample
	_tool_player.play()


func stop_tool() -> void:
	_tool_player.stop()


func pause_tool(paused: bool) -> void:
	_tool_player.stream_paused = paused
