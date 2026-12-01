extends Node

signal shutdown_finished

enum Layer { WIND, WHEELS, CARVE, SLIDE, FREEFALL }

const NAMES := [&"Wind", &"Wheels", &"Carve", &"Powerslide", &"Freefall"]
const MIX_RATE := 24000
const LOOP_FRAMES := MIX_RATE * 3
const FILTER_WARMUP := 4096
const MIX_HEADROOM := 0.62
const SILENCE := 0.00002

var _players: Array[AudioStreamPlayer] = []
var _gains := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var _target_gains := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var _target_pitches := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
var _stage_chime: AudioStreamPlayer
var _rock_impact: AudioStreamPlayer
var _audio_enabled := true
var _shutdown_started := false
var _shutdown_complete := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_audio_enabled = AudioServer.get_driver_name() != "Dummy"
	if not _audio_enabled:
		set_process(false)
		return
	for layer in NAMES.size():
		var player := AudioStreamPlayer.new()
		player.name = NAMES[layer]
		player.stream = _bake_loop(layer)
		player.bus = &"Master"
		player.volume_db = linear_to_db(SILENCE)
		add_child(player)
		_players.append(player)
		player.play()
	_stage_chime = AudioStreamPlayer.new()
	_stage_chime.name = &"StageChime"
	_stage_chime.stream = _bake_event(false)
	_stage_chime.bus = &"Master"
	_stage_chime.volume_db = -5.0
	add_child(_stage_chime)
	_rock_impact = AudioStreamPlayer.new()
	_rock_impact.name = &"RockImpact"
	_rock_impact.stream = _bake_event(true)
	_rock_impact.bus = &"Master"
	_rock_impact.volume_db = -2.0
	_rock_impact.max_polyphony = 3
	add_child(_rock_impact)


func play_stage_chime() -> void:
	if _audio_enabled:
		_stage_chime.play()


func play_rock_impact() -> void:
	if _audio_enabled:
		_rock_impact.play()


func shutdown() -> void:
	if _shutdown_started:
		if not _shutdown_complete:
			await shutdown_finished
		return
	_shutdown_started = true
	_audio_enabled = false
	set_process(false)
	var tree := get_tree()
	var streams := _stop_streams()
	while streams.any(func(stream: WeakRef) -> bool: return stream.get_ref() != null):
		await tree.process_frame
	_shutdown_complete = true
	shutdown_finished.emit()


func _exit_tree() -> void:
	_stop_streams()


func _stop_streams() -> Array[WeakRef]:
	var streams: Array[WeakRef] = []
	for player: AudioStreamPlayer in get_children():
		if player.stream != null:
			streams.append(weakref(player.stream))
		player.stop()
		player.stream = null
	_players.clear()
	return streams


func set_motion(speed_mps: float, steer: float, tuck: float, slide: float, grounded: bool, fall_time: float) -> void:
	if not _audio_enabled:
		return
	var pace := clampf(speed_mps / 48.0, 0.0, 1.12)
	var load_amount := smoothstep(0.14, 0.93, absf(steer))
	var contact: float = 1.0 if grounded else 0.0
	var falling := fall_time >= 0.0
	var dive := smoothstep(0.0, 3.2, fall_time)
	var lip := exp(-maxf(fall_time, 0.0) * 4.5)

	_target_gains[Layer.WIND] = (0.018 + 0.59 * pow(pace, 1.65)) * lerpf(1.0, 1.09, tuck)
	_target_gains[Layer.WHEELS] = 0.32 * pow(pace, 0.5) * contact * (1.0 - 0.21 * tuck - 0.37 * slide)
	_target_gains[Layer.CARVE] = 0.37 * load_amount * smoothstep(0.09, 0.91, pace) * contact * (1.0 - slide)
	_target_gains[Layer.SLIDE] = 0.62 * slide * smoothstep(0.04, 0.49, pace) * contact
	_target_gains[Layer.FREEFALL] = 0.33 + 0.39 * dive + 0.13 * lip if falling else 0.0
	if falling:
		_target_gains[Layer.WIND] *= 0.68

	_target_pitches[Layer.WIND] = 0.72 + 0.54 * pace + 0.08 * tuck - 0.10 * dive
	_target_pitches[Layer.WHEELS] = 0.53 + 1.13 * pace
	_target_pitches[Layer.CARVE] = 0.67 + 0.61 * pace + 0.12 * load_amount
	_target_pitches[Layer.SLIDE] = 0.60 + 0.69 * pace - 0.12 * slide
	_target_pitches[Layer.FREEFALL] = 0.78 + 0.57 * dive + 0.17 * pace


func _process(delta: float) -> void:
	var gain_follow := 1.0 - exp(-17.0 * delta)
	var pitch_follow := 1.0 - exp(-10.0 * delta)
	for layer in _players.size():
		var player := _players[layer]
		_gains[layer] = lerpf(_gains[layer], _target_gains[layer], gain_follow)
		player.volume_db = linear_to_db(maxf(_gains[layer] * MIX_HEADROOM, SILENCE))
		player.pitch_scale = lerpf(player.pitch_scale, _target_pitches[layer], pitch_follow)


func _bake_loop(layer: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 143341 + layer * 9349
	var noise := PackedVector2Array()
	noise.resize(LOOP_FRAMES)
	for frame in LOOP_FRAMES:
		noise[frame] = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))

	var pcm := PackedByteArray()
	pcm.resize(LOOP_FRAMES * 4)
	var sub := Vector2.ZERO
	var low := Vector2.ZERO
	var mid := Vector2.ZERO
	var high := Vector2.ZERO
	for frame in range(-FILTER_WARMUP, LOOP_FRAMES):
		var white := noise[posmod(frame, LOOP_FRAMES)]
		sub = sub.lerp(white, 0.0047)
		low = low.lerp(white, 0.025)
		mid = mid.lerp(white, 0.126)
		high = high.lerp(white, 0.48)
		if frame < 0:
			continue

		var bass := low - sub
		var body := mid - low
		var grit := high - mid
		var hiss := white - high
		var phase := TAU * float(frame) / float(LOOP_FRAMES)
		var sample := Vector2.ZERO
		match layer:
			Layer.WIND:
				var gust := 0.88 + 0.14 * sin(phase * 5.0 + sin(phase * 3.0))
				var shear := 0.16 * cos(phase * 4.0 + sin(phase * 7.0))
				var air := bass * 3.2 + body * 1.55 + grit * 0.75 + hiss * 0.19
				var center := Vector2.ONE * (air.x + air.y) * 0.5
				sample = air.lerp(center, 0.33) * Vector2(gust + shear, gust - shear)
			Layer.WHEELS:
				var chatter := 0.82 + 0.13 * cos(phase * 88.0 + sin(phase * 29.0))
				var roll := sin(phase * 273.0 + sin(phase * 27.0)) * 0.035
				var road := bass * 0.9 + body * 1.14 + grit * 0.64 + hiss * 0.11
				var center := Vector2.ONE * (road.x + road.y) * 0.5
				sample = road.lerp(center, 0.70) * chatter + Vector2.ONE * roll
			Layer.CARVE:
				var bite := 0.82 + 0.14 * sin(phase * 21.0 + sin(phase * 9.0))
				sample = (body * 0.35 + grit * 0.97 + hiss * 0.36) * bite
			Layer.SLIDE:
				var skid := 0.80 + 0.18 * sin(phase * 41.0 + 1.2 * sin(phase * 8.0))
				var scrape := bass * 0.7 + body * 1.03 + grit * 1.30 + hiss * 0.45
				var center := Vector2.ONE * (scrape.x + scrape.y) * 0.5
				sample = scrape.lerp(center, 0.28) * skid
			Layer.FREEFALL:
				var vortex := 0.86 + 0.15 * sin(phase * 3.0 + sin(phase * 2.0))
				var crosswind := 0.15 * sin(phase * 2.0 + sin(phase * 5.0))
				var pressure := bass * 3.55 + body * 1.67 + grit * 0.97 + hiss * 0.25
				var center := Vector2.ONE * (pressure.x + pressure.y) * 0.5
				sample = pressure.lerp(center, 0.16) * Vector2(vortex + crosswind, vortex - crosswind)

		pcm.encode_s16(frame * 4, roundi(clampf(sample.x, -0.94, 0.94) * 32767.0))
		pcm.encode_s16(frame * 4 + 2, roundi(clampf(sample.y, -0.94, 0.94) * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = true
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = LOOP_FRAMES
	stream.data = pcm
	return stream


func _bake_event(impact: bool) -> AudioStreamWAV:
	var duration := 0.34 if impact else 0.88
	var frames := roundi(MIX_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(frames * 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 841935
	var low := Vector2.ZERO
	var previous := Vector2.ZERO
	for frame in frames:
		var t := float(frame) / MIX_RATE
		var sample := Vector2.ZERO
		if impact:
			var white := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			low = low.lerp(white, 0.14)
			var grit := white - low
			var attack := minf(t * 1600.0, 1.0)
			var scrape := exp(-t * 19.0) * (0.68 + 0.22 * sin(t * 780.0 + sin(t * 130.0)))
			var knock := sin(TAU * (126.0 * t - 110.0 * t * t)) * exp(-t * 31.0)
			var chips := sin(TAU * 2380.0 * t) * exp(-t * 53.0)
			previous = previous.lerp(grit * scrape * 0.58 + low * exp(-t * 27.0) * 1.16, 0.78)
			sample = (previous + Vector2.ONE * (knock * 0.33 + chips * 0.09)) * attack
		else:
			for note in 3:
				var age := t - note * 0.115
				if age >= 0.0:
					var hz := [659.255, 830.609, 1318.51][note] as float
					var strike := minf(age * 1000.0, 1.0) * exp(-age * (6.0 + note * 0.8))
					var tone := sin(TAU * hz * age) + 0.23 * sin(TAU * hz * 2.003 * age) * exp(-age * 10.0)
					sample += Vector2(0.98 - note * 0.10, 0.78 + note * 0.10) * tone * strike * 0.26
		var release := smoothstep(0.0, 0.025, duration - t)
		pcm.encode_s16(frame * 4, roundi(clampf(sample.x * release, -0.94, 0.94) * 32767.0))
		pcm.encode_s16(frame * 4 + 2, roundi(clampf(sample.y * release, -0.94, 0.94) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = true
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream
