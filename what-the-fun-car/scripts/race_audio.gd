class_name RaceAudio
extends Node

enum Horn { PASSENGER, LIGHT_UTILITY, HEAVY_UTILITY, AIRCRAFT, LOCOMOTIVE }

const CUE_RATE := 22050
const SILENT_DB := -80.0
const SIRENS := {
	"fire_engine": preload("res://assets/audio/siren_fire.wav"),
	"patrol_car": preload("res://assets/audio/siren_patrol.wav"),
	"ambulance": preload("res://assets/audio/siren_ambulance.wav"),
}
const ROAD_ENGINES := {
	"rally_pickup_v1": preload("res://assets/audio/engine.ogg"),
	"offroad_pickup": preload("res://assets/audio/engine.ogg"),
	"comet_gt_v1": preload("res://assets/audio/world/gt_exhaust.wav"),
	"patrol_car": preload("res://assets/audio/world/gt_exhaust.wav"),
	"delivery_scooter": preload("res://assets/audio/city_hatch_motor.wav"),
	"city_hatch": preload("res://assets/audio/city_hatch_motor.wav"),
	"metro_taxi": preload("res://assets/audio/family_sedan_motor.wav"),
	"family_sedan": preload("res://assets/audio/family_sedan_motor.wav"),
	"family_suv": preload("res://assets/audio/family_suv_motor.wav"),
	"passenger_van": preload("res://assets/audio/passenger_van_motor.wav"),
	"ambulance": preload("res://assets/audio/passenger_van_motor.wav"),
	"mail_van": preload("res://assets/audio/passenger_van_motor.wav"),
	"parade_tank": preload("res://assets/audio/world/track_diesel.wav"),
	"alder_locomotive": preload("res://assets/audio/rail/rail_diesel_surface.wav"),
}
const AIRCRAFT := {
	"airfield_plane": preload("res://assets/audio/world/piston_prop.wav"),
	"biplane": preload("res://assets/audio/world/piston_prop.wav"),
	"twin_turboprop": preload("res://assets/audio/world/twin_prop.wav"),
	"jet_airliner": preload("res://assets/audio/world/fan_jet.wav"),
}
const SHIFTS := [0.0, 32.0, 59.0, 94.0, 138.0, 188.0, 255.0]
const SHIFT_POP_INTERVAL := 10.0
const CUE_GAINS := {
	"click": 0.18, "select": 0.22, "go": 0.32, "stamp": 0.41, "split": 0.4,
	"finish": 0.47, "record": 0.53,
}

var score := DrivingScore.new()
var soundscape := DrivingSoundscape.new()
var market_radio: AudioStreamPlayer
var _horn_streams: Array[AudioStream] = [
	preload("res://assets/audio/drive/horn_passenger.wav"),
	preload("res://assets/audio/drive/horn_utility.wav"),
	preload("res://assets/audio/drive/horn_heavy.wav"),
	preload("res://assets/audio/drive/horn_air.wav"),
	preload("res://assets/audio/rail/rail_horn_diesel.wav"),
]
var _cues: Dictionary[String, AudioStreamPlayer] = {}
var _impacts: Array[AudioStreamPlayer] = []
var _next_impact := 0
var _casing_delays: Array[float] = []
var _engine: AudioStreamPlayer
var _induction: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _air: AudioStreamPlayer
var _propeller: AudioStreamPlayer
var _gravel: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _shift: AudioStreamPlayer
var _suspension: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _siren: AudioStreamPlayer
var _pump: AudioStreamPlayer
var _cannon: AudioStreamPlayer
var _casing: AudioStreamPlayer
var _hit_layer: AudioStreamPlayer
var _kill_layer: AudioStreamPlayer
var _bomb_drop: AudioStreamPlayer
var _gear := 0
var _shift_cooldown := 0.0
var _shift_armed := true
var _rev := 0.55
var _airborne := false
var _aircraft := false
var _heavy := false
var _was_compressed := false
var _variation := RandomNumberGenerator.new()


func _ready() -> void:
	add_child(score)
	add_child(soundscape)
	_engine = _player(null)
	_induction = _player(preload("res://assets/audio/drive/induction.wav"))
	_air = _player(preload("res://assets/audio/drive/airflow.wav"))
	_propeller = _player(preload("res://assets/audio/world/piston_prop.wav"))
	_wind = _player(preload("res://assets/audio/sedan_tire.wav"))
	_gravel = _player(preload("res://assets/audio/drive/grit.wav"))
	_skid = _player(preload("res://assets/audio/skid.ogg"))
	_shift = _player(preload("res://assets/audio/drive/shift.wav"), 0.135)
	_suspension = _player(preload("res://assets/audio/suv_rebound.wav"), 0.32)
	_horn = _player(null, 0.55)
	_siren = _player(null, 0.42)
	_siren.bus = &"Siren"
	_pump = _player(preload("res://assets/audio/fire_pump.wav"), 0.38)
	_cannon = _player(preload("res://assets/audio/drive/burst.wav"), 0.64)
	_casing = _player(preload("res://assets/audio/drive/case.wav"), 0.28)
	_bomb_drop = _player(preload("res://assets/audio/drive/fall.wav"), 0.42)
	_hit_layer = _player(preload("res://assets/audio/drive/snap.wav"))
	_kill_layer = _player(preload("res://assets/audio/drive/shatter.wav"))
	market_radio = _player(preload("res://assets/audio/drive/market.wav"), 0.48)
	for key: String in CUE_GAINS:
		_cues[key] = _player(load("res://assets/audio/drive/%s.wav" % key), CUE_GAINS[key])
	_cues["camera"] = _player(preload("res://assets/audio/work/press_camera.wav"), 0.55)
	for i in 6:
		_impacts.append(_player(null))


func _player(stream: AudioStream, gain := 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_linear = gain
	add_child(player)
	return player


static func road_noise() -> Array[AudioStreamWAV]:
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
	var curb_noise := noise.duplicate() as AudioStreamWAV
	curb_noise.data = curb_samples
	return [noise, curb_noise]


static func loop(parent: Node, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = SILENT_DB
	parent.add_child(player)
	player.finished.connect(player.play)
	return player


static func mix_loop(player: AudioStreamPlayer, target_db: float, pitch: float, amount: float) -> void:
	player.pitch_scale = lerpf(player.pitch_scale, pitch, amount)
	player.volume_db = lerpf(player.volume_db, target_db, amount)
	if target_db > SILENT_DB and not player.playing:
		player.play()
	elif target_db == SILENT_DB and player.playing and player.volume_db < -78.0:
		player.stop()


static func set_volume(volume: float) -> void:
	AudioServer.set_bus_mute(0, volume == 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))


func set_siren_mix(volume: float, muted: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Siren")
	AudioServer.set_bus_mute(bus, muted or volume == 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))


func set_road_vehicle(id: String) -> void:
	reset_vehicle_effects()
	_aircraft = AIRCRAFT.has(id)
	_heavy = false
	var horn := Horn.PASSENGER
	if _aircraft:
		_engine.stream = AIRCRAFT[id]
		horn = Horn.AIRCRAFT
	elif ROAD_ENGINES.has(id):
		_engine.stream = ROAD_ENGINES[id]
		if id == "alder_locomotive":
			horn = Horn.LOCOMOTIVE
		elif id == "parade_tank":
			horn = Horn.HEAVY_UTILITY
		elif id in ["passenger_van", "ambulance", "mail_van", "offroad_pickup", "rally_pickup_v1"]:
			horn = Horn.LIGHT_UTILITY
	elif id in ["baggage_tug", "forklift", "street_sweeper"]:
		_engine.stream = preload("res://assets/audio/world/utility_motor.wav")
		horn = Horn.LIGHT_UTILITY
	else:
		horn = Horn.HEAVY_UTILITY
		if id in ["road_roller", "excavator", "mobile_crane", "farm_tractor", "concrete_mixer"]:
			_engine.stream = preload("res://assets/audio/world/plant_diesel.wav")
		else:
			_engine.stream = DrivingSoundscape.TRUCK
	_heavy = horn == Horn.HEAVY_UTILITY or horn == Horn.LOCOMOTIVE
	_horn.stream = _horn_streams[horn]
	_shift.stream = preload("res://assets/audio/van_slide_lock.wav") if id in ["mail_van", "passenger_van"] else preload("res://assets/audio/drive/shift.wav")


func _mix_loop(player: AudioStreamPlayer, gain: float, pitch: float, delta: float) -> void:
	if gain <= 0.001 and not player.playing:
		return
	player.volume_linear = move_toward(player.volume_linear, gain, delta * 2.8)
	player.pitch_scale = pitch
	if player.volume_linear <= 0.001:
		player.stop()
	elif not player.playing:
		player.play()


func update_vehicle_effects(car: ArcadeCar, moving: bool, delta: float) -> void:
	_airborne = not moving or not car.grounded
	var compressed := moving and car.suspension_compression > 0.075
	if compressed and not _was_compressed and not _suspension.playing:
		_suspension.pitch_scale = 0.8 if _heavy else 1.08
		_suspension.play()
	_was_compressed = compressed
	for i in range(_casing_delays.size() - 1, -1, -1):
		_casing_delays[i] -= delta
		if _casing_delays[i] <= 0.0:
			_casing_delays.remove_at(i)
			_casing.pitch_scale = _variation.randf_range(0.86, 1.12)
			_casing.play()


func update_car(speed: float, power: float, drift: float, active: bool, delta: float, motor: bool, roughness := 0.0) -> void:
	if not active:
		stop_driving_feedback()
		return
	var pace := smoothstep(0.0, 125.0, speed)
	var target: float
	if _aircraft or _airborne:
		target = 0.68 + 0.45 * power + 0.29 * pace
	else:
		var road_speed := speed * (1.5 if _heavy else 1.0)
		_shift_cooldown = maxf(0.0, _shift_cooldown - delta)
		if power < 0.45:
			_shift_armed = true
		var previous := _gear
		while _gear < SHIFTS.size() - 2 and road_speed > SHIFTS[_gear + 1]:
			_gear += 1
		while _gear > 0 and road_speed < SHIFTS[_gear] - 6.0:
			_gear -= 1
		var hard_upshift := motor and power >= 0.8 and _gear >= 2 and _gear == previous + 1
		if hard_upshift and _shift_armed and _shift_cooldown == 0.0:
			_shift.pitch_scale = 0.93 + 0.04 * _gear
			_shift.play()
			_shift_armed = false
			_shift_cooldown = SHIFT_POP_INTERVAL
		var cycle := clampf(inverse_lerp(SHIFTS[_gear], SHIFTS[_gear + 1], road_speed), 0.0, 1.0)
		target = 0.54 + 0.45 * power + 0.36 * cycle + 0.07 * drift
	_rev = lerpf(_rev, target, 1.0 - exp(-delta * 5.0))
	var motor_gain := (0.11 + 0.16 * power + 0.04 * pace) if motor else 0.0
	_mix_loop(_engine, motor_gain, _rev, delta)
	_mix_loop(_induction, motor_gain * power * 0.48 if not _aircraft else 0.0, _rev * 1.041, delta)
	var roll := 0.0 if _airborne else smoothstep(1.0, 40.0, speed)
	_mix_loop(_wind, roll * (0.10 + 0.07 * pace), 0.68 + pace * 0.73, delta)
	_mix_loop(_gravel, roll * roughness * 0.34, 0.7 + pace, delta)
	_mix_loop(_air, (0.31 if _airborne else 0.17) * smoothstep(8.0, 115.0, speed), 0.76 + pace * 0.47, delta)
	_mix_loop(_skid, 0.35 * smoothstep(0.055, 0.86, drift) * roll, 0.83 + drift * 0.32 + pace * 0.06, delta)


func set_responder_audio(id: String, active: bool, pump_on: bool) -> void:
	if active:
		if _siren.stream != SIRENS[id]:
			_siren.stream = SIRENS[id]
		if not _siren.playing:
			_siren.play()
	else:
		_siren.stop()
	if pump_on:
		if not _pump.playing:
			_pump.play()
	else:
		_pump.stop()


func play_impact(speed: float, cue: StringName = &"") -> void:
	var voice := _impacts[_next_impact]
	_next_impact = (_next_impact + 1) % _impacts.size()
	voice.stream = preload("res://assets/audio/impact.ogg") if cue == &"" else load("res://assets/audio/impacts/%s.wav" % cue)
	voice.pitch_scale = _variation.randf_range(0.89, 1.08)
	voice.volume_linear = 0.28 + 0.42 * smoothstep(1.0, 18.0, speed)
	voice.play()
	var detail := _kill_layer if cue.ends_with("_break") or cue == &"wall_collapse" else _hit_layer
	detail.volume_linear = voice.volume_linear * 0.4
	detail.pitch_scale = _variation.randf_range(0.9, 1.17)
	detail.play()


func play_cue(key: String) -> void:
	_cues[key].play()


func play_horn() -> void:
	_horn.play()


func play_cannon() -> void:
	_cannon.pitch_scale = _variation.randf_range(0.9, 1.12)
	_cannon.play()
	_casing_delays.append(0.125)


func play_bomb_drop() -> void:
	_bomb_drop.play()


func stop_driving_feedback() -> void:
	for player: AudioStreamPlayer in [_engine, _induction, _wind, _gravel, _skid, _air, _propeller]:
		if player.playing:
			player.stop()
			player.volume_linear = 0.0


func reset_vehicle_effects() -> void:
	stop_driving_feedback()
	_gear = 0
	_shift_cooldown = 0.0
	_shift_armed = true
	_rev = 0.55
	_was_compressed = false
	_casing_delays.clear()
	for player: AudioStreamPlayer in [_siren, _pump, _horn, _shift, _suspension, _cannon, _casing, _bomb_drop, _hit_layer, _kill_layer]:
		player.stop()
	for voice in _impacts:
		voice.stop()


func update_vr_flight(plane: bool, paused: bool, delta: float) -> void:
	if paused:
		stop_driving_feedback()
		return
	_mix_loop(_air, 0.18 if plane else 0.24, 1.02 if plane else 0.82, delta)
	_mix_loop(_propeller, 0.2 if plane else 0.0, 0.94, delta)
