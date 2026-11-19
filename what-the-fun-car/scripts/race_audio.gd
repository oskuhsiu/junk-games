class_name RaceAudio
extends Node

const CUE_RATE := 22050
const SIREN_GAIN := -8.0
const SILENT_DB := -80.0
const IMPACT_SOUNDS := {
	&"": preload("res://assets/audio/impact.ogg"),
	&"crate_hit": preload("res://assets/audio/impacts/crate_hit.wav"),
	&"crate_break": preload("res://assets/audio/impacts/crate_break.wav"),
	&"drum_hit": preload("res://assets/audio/impacts/drum_hit.wav"),
	&"drum_break": preload("res://assets/audio/impacts/drum_break.wav"),
	&"cone_hit": preload("res://assets/audio/impacts/cone_hit.wav"),
	&"cone_break": preload("res://assets/audio/impacts/cone_break.wav"),
	&"tire_hit": preload("res://assets/audio/impacts/tire_hit.wav"),
	&"tire_break": preload("res://assets/audio/impacts/tire_break.wav"),
	&"sign_hit": preload("res://assets/audio/impacts/sign_hit.wav"),
	&"sign_break": preload("res://assets/audio/impacts/sign_break.wav"),
	&"trunk_hit": preload("res://assets/audio/impacts/trunk_hit.wav"),
	&"trunk_break": preload("res://assets/audio/impacts/trunk_break.wav"),
	&"wall_hit": preload("res://assets/audio/impacts/wall_hit.wav"),
	&"wall_collapse": preload("res://assets/audio/impacts/wall_collapse.wav"),
}
const SIRENS := {
	"patrol_car": preload("res://assets/audio/siren_patrol.wav"),
	"fire_engine": preload("res://assets/audio/siren_fire.wav"),
	"ambulance": preload("res://assets/audio/siren_ambulance.wav"),
}
const ROAD_ENGINES := {
	"passenger_van": preload("res://assets/audio/passenger_van_motor.wav"),
	"family_suv": preload("res://assets/audio/family_suv_motor.wav"),
	"city_hatch": preload("res://assets/audio/city_hatch_motor.wav"),
	"family_sedan": preload("res://assets/audio/family_sedan_motor.wav"),
}
const CUE_NOTES := {
	"stamp": [Vector3(0.00, 72, 0.20), Vector3(0.085, 79, 0.26)],
	"miss": [Vector3(0.00, 67, 0.14), Vector3(0.075, 63, 0.20)],
	"split": [Vector3(0.00, 76, 0.17), Vector3(0.07, 72, 0.24)],
	"finish": [Vector3(0.00, 67, 0.19), Vector3(0.10, 72, 0.20), Vector3(0.19, 76, 0.20),
		Vector3(0.31, 72, 0.42), Vector3(0.31, 79, 0.43), Vector3(0.31, 60, 0.37)],
	"record": [Vector3(0.00, 72, 0.18), Vector3(0.09, 76, 0.20), Vector3(0.18, 79, 0.21),
		Vector3(0.30, 84, 0.53), Vector3(0.30, 76, 0.47), Vector3(0.30, 65, 0.51),
		Vector3(0.45, 88, 0.39)],
}

var _engine: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _curb: AudioStreamPlayer
var _impacts: Array[AudioStreamPlayer] = []
var _next_impact := 0
var _siren: AudioStreamPlayer
var _pump: AudioStreamPlayer
var _road_vehicle := ""
var _road_effect: AudioStreamPlayer
var _wind_stream: AudioStream
var _van_locked := false
var _suspension_peak := 0.0
var _rebound_delay := 0.0
var _cues: Dictionary[String, AudioStreamPlayer] = {}
var score := DrivingScore.new()
var soundscape := DrivingSoundscape.new()


func _ready() -> void:
	add_child(score)
	add_child(soundscape)
	_engine = _loop(preload("res://assets/audio/engine.ogg"))
	_skid = _loop(preload("res://assets/audio/skid.ogg"))
	var noise := AudioStreamWAV.new()
	noise.format = AudioStreamWAV.FORMAT_16_BITS
	noise.mix_rate = 22050
	noise.loop_mode = AudioStreamWAV.LOOP_FORWARD
	noise.loop_end = 22050
	var samples := PackedByteArray()
	samples.resize(44100)
	var curb_samples := PackedByteArray()
	curb_samples.resize(44100)
	var random := RandomNumberGenerator.new()
	random.seed = 36
	var value: float = 0.0
	for index in range(22050):
		value = lerpf(value, random.randf_range(-1.0, 1.0), 0.18)
		samples.encode_s16(index * 2, int(value * 15000.0))
		var pulse := pow(0.5 + 0.5 * cos(TAU * 18.0 * index / noise.mix_rate), 3.0)
		curb_samples.encode_s16(index * 2, int(value * pulse * 19000.0))
	noise.data = samples
	_wind_stream = noise
	_wind = _loop(noise)
	_road_effect = AudioStreamPlayer.new()
	add_child(_road_effect)
	var curb_noise := noise.duplicate() as AudioStreamWAV
	curb_noise.data = curb_samples
	_curb = _loop(curb_noise)
	for index in 4:
		var impact := AudioStreamPlayer.new()
		add_child(impact)
		_impacts.append(impact)
	_siren = AudioStreamPlayer.new()
	_siren.bus = &"Siren"
	_siren.volume_db = SIREN_GAIN
	add_child(_siren)
	_pump = AudioStreamPlayer.new()
	_pump.stream = preload("res://assets/audio/fire_pump.wav")
	_pump.volume_db = -5.0
	add_child(_pump)
	for cue: String in CUE_NOTES:
		var player := AudioStreamPlayer.new()
		player.stream = _render_cue(CUE_NOTES[cue])
		player.volume_db = -11.0 if cue == "miss" else -8.0
		add_child(player)
		_cues[cue] = player


func _loop(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = SILENT_DB
	add_child(player)
	player.finished.connect(player.play)
	return player


func set_road_vehicle(vehicle_id: String) -> void:
	_road_vehicle = vehicle_id
	_engine.stop()
	var engine_stream := DrivingSoundscape.engine_for(vehicle_id)
	_engine.stream = engine_stream if engine_stream != null else ROAD_ENGINES.get(vehicle_id, preload("res://assets/audio/engine.ogg"))
	_engine.volume_db = -80.0
	_wind.stop()
	_wind.pitch_scale = 1.0
	_wind.stream = preload("res://assets/audio/sedan_tire.wav") if vehicle_id == "family_sedan" else _wind_stream
	_wind.volume_db = -80.0
	reset_vehicle_effects()


func reset_vehicle_effects() -> void:
	_road_effect.stop()
	_van_locked = false
	_suspension_peak = 0.0
	_rebound_delay = 0.0


func update_vehicle_effects(car: ArcadeCar, active: bool, delta: float) -> void:
	if not active:
		_road_effect.stop()
		return
	match _road_vehicle:
		"passenger_van":
			if not _van_locked and car.speed_kph >= 6.0:
				_van_locked = true
				_road_effect.stream = preload("res://assets/audio/van_slide_lock.wav")
				_road_effect.volume_db = -9.0
				_road_effect.play()
		"family_suv":
			_rebound_delay = maxf(0.0, _rebound_delay - delta)
			_suspension_peak = maxf(car.suspension_compression, _suspension_peak)
			if _suspension_peak - car.suspension_compression > 0.016:
				if _rebound_delay <= 0.0 and car.speed_kph > 4.0:
					_road_effect.stream = preload("res://assets/audio/suv_rebound.wav")
					_road_effect.volume_db = -13.0 + minf(_suspension_peak * 34.0, 7.0)
					_road_effect.play()
					_rebound_delay = 0.35
				_suspension_peak = car.suspension_compression


func update_car(speed_kph: float, load: float, drift: float, active: bool, delta: float, motorized: bool = true, roughness: float = 0.0) -> void:
	if not active:
		if _wind.playing:
			_stop_loops()
		return
	var amount := 1.0 - exp(-10.0 * delta)
	var speed := clampf(speed_kph / 145.0, 0.0, 1.0)
	var wind_target := -55.0 + speed * 35.0
	var wind_pitch := 1.0
	var pitch := DrivingSoundscape.engine_pitch(_road_vehicle, speed, load)
	if pitch <= 0.0:
		pitch = 0.65 + speed * 1.8 + load * 0.15
	match _road_vehicle:
		"passenger_van":
			pitch = 0.74 + speed * 0.80 + load * 0.24
		"family_suv":
			pitch = 0.82 + speed * 1.04 + load * 0.23
		"city_hatch":
			pitch = 0.80 + speed * 1.70 + load * 0.46
		"family_sedan":
			pitch = 0.80 + speed * 1.09 + load * 0.23
			wind_pitch = 0.65 + speed * 0.73
			wind_target = -60.0 + sqrt(speed) * 47.0
	var engine_target := -24.0 + load * 9.0 + speed * 4.0 if motorized else SILENT_DB
	var skid_target := -30.0 + drift * 19.0 if drift > 0.08 and speed_kph > 15.0 else SILENT_DB
	var curb_target := lerpf(-46.0, -17.0, roughness) if roughness > 0.0 else SILENT_DB
	_mix_loop(_engine, engine_target, pitch, amount)
	_mix_loop(_skid, skid_target, 0.9 + speed * 0.3, amount)
	_mix_loop(_wind, wind_target, wind_pitch, amount)
	_mix_loop(_curb, curb_target, 0.75 + speed * 0.8, amount)


func _mix_loop(player: AudioStreamPlayer, target_db: float, pitch: float, amount: float) -> void:
	player.pitch_scale = lerpf(player.pitch_scale, pitch, amount)
	player.volume_db = lerpf(player.volume_db, target_db, amount)
	if target_db > SILENT_DB and not player.playing:
		player.play()
	elif target_db == SILENT_DB and player.playing and player.volume_db < -78.0:
		player.stop()


func _stop_loops() -> void:
	for player: AudioStreamPlayer in [_engine, _skid, _wind, _curb]:
		player.stop()
		player.volume_db = SILENT_DB


func stop_driving_feedback() -> void:
	_stop_loops()
	_road_effect.stop()
	for impact in _impacts:
		impact.stop()
	for cue: AudioStreamPlayer in _cues.values():
		cue.stop()


func set_volume(level: float) -> void:
	var master := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(master, level == 0.0)
	if level > 0.0:
		AudioServer.set_bus_volume_linear(master, level)


func play_impact(strength: float, cue: StringName = &"") -> void:
	var player := _impacts[_next_impact]
	_next_impact = (_next_impact + 1) % _impacts.size()
	var force := clampf(strength / 18.0, 0.0, 1.0)
	player.stream = IMPACT_SOUNDS[cue]
	player.volume_db = lerpf(-23.0, -4.0, force) if cue == &"" else lerpf(-11.0, -3.0, force)
	player.pitch_scale = lerpf(1.25, 0.8, force) if cue == &"" else lerpf(1.04, 0.94, force)
	player.play()


func set_responder_audio(vehicle_id: String, siren_active: bool, pump_active: bool) -> void:
	var siren_stream: AudioStream = SIRENS.get(vehicle_id) if siren_active else null
	if _siren.stream != siren_stream:
		_siren.stop()
		_siren.stream = siren_stream
		if siren_stream != null:
			_siren.play()
	if vehicle_id == "fire_engine" and pump_active:
		if not _pump.playing:
			_pump.play()
	elif _pump.playing:
		_pump.stop()


func set_siren_mix(level: float, muted: bool) -> void:
	var gain := clampf(level, 0.0, 1.0)
	var bus := AudioServer.get_bus_index(&"Siren")
	AudioServer.set_bus_mute(bus, muted or gain == 0.0)
	if gain > 0.0:
		AudioServer.set_bus_volume_linear(bus, gain)


func play_cue(cue: String) -> void:
	_cues[cue].play()


func _render_cue(notes: Array) -> AudioStreamWAV:
	var duration := 0.0
	for note: Vector3 in notes:
		duration = maxf(duration, note.x + note.z)
	var buffer := PackedFloat32Array()
	buffer.resize(ceili(duration * CUE_RATE) + 1)
	for note: Vector3 in notes:
		var start := roundi(note.x * CUE_RATE)
		var frequency := 440.0 * pow(2.0, (note.y - 69.0) / 12.0)
		for sample in range(floori(note.z * CUE_RATE)):
			var time := float(sample) / CUE_RATE
			var phase := TAU * frequency * time
			var tone := sin(phase) + 0.22 * sin(phase * 2.0) + 0.08 * sin(phase * 3.0)
			var envelope := minf(time / 0.012, 1.0) * pow(1.0 - time / note.z, 2.1)
			buffer[start + sample] += tone * envelope * 0.18
	var samples := PackedByteArray()
	samples.resize(buffer.size() * 2)
	for index in range(buffer.size()):
		samples.encode_s16(index * 2, roundi(buffer[index] * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = CUE_RATE
	stream.data = samples
	return stream


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_engine, _skid, _wind, _curb, _siren, _pump, _road_effect]:
		player.stop()
		player.stream = null
	for player in _impacts:
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer in _cues.values():
		player.stop()
		player.stream = null
