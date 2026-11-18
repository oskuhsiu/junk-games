class_name RaceAudio
extends Node

var _engine: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _impact: AudioStreamPlayer


func _ready() -> void:
	_engine = _loop(preload("res://assets/audio/engine.ogg"))
	_skid = _loop(preload("res://assets/audio/skid.ogg"))
	var noise := AudioStreamWAV.new()
	noise.format = AudioStreamWAV.FORMAT_16_BITS
	noise.mix_rate = 22050
	noise.loop_mode = AudioStreamWAV.LOOP_FORWARD
	noise.loop_end = 22050
	var samples := PackedByteArray()
	samples.resize(44100)
	var random := RandomNumberGenerator.new()
	random.seed = 36
	var value: float = 0.0
	for index in range(22050):
		value = lerpf(value, random.randf_range(-1.0, 1.0), 0.18)
		samples.encode_s16(index * 2, int(value * 15000.0))
	noise.data = samples
	_wind = _loop(noise)
	_impact = AudioStreamPlayer.new()
	_impact.stream = preload("res://assets/audio/impact.ogg")
	_impact.max_polyphony = 4
	add_child(_impact)


func _loop(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)
	player.finished.connect(player.play)
	player.play()
	return player


func update_car(speed_kph: float, load: float, drift: float, active: bool, delta: float) -> void:
	var amount := 1.0 - exp(-10.0 * delta)
	var speed := clampf(speed_kph / 145.0, 0.0, 1.0)
	var engine_target := -80.0
	var skid_target := -80.0
	var wind_target := -80.0
	if active:
		engine_target = -24.0 + load * 9.0 + speed * 4.0
		wind_target = -55.0 + speed * 35.0
		if drift > 0.08 and speed_kph > 15.0:
			skid_target = -30.0 + drift * 19.0
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.65 + speed * 1.8 + load * 0.15, amount)
	_engine.volume_db = lerpf(_engine.volume_db, engine_target, amount)
	_skid.pitch_scale = 0.9 + speed * 0.3
	_skid.volume_db = lerpf(_skid.volume_db, skid_target, amount)
	_wind.volume_db = lerpf(_wind.volume_db, wind_target, amount)


func play_impact(strength: float) -> void:
	_impact.volume_db = lerpf(-23.0, -4.0, clampf(strength / 18.0, 0.0, 1.0))
	_impact.pitch_scale = lerpf(1.25, 0.8, clampf(strength / 18.0, 0.0, 1.0))
	_impact.play()


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_engine, _skid, _wind, _impact]:
		player.stop()
		player.stream = null
