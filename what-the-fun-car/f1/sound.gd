extends Node3D

const Car = preload("res://f1/car.gd")
const BASE_RPM := 9000.0

var _engine: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _kerb: AudioStreamPlayer
var _listener := AudioListener3D.new()
var _rivals: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	var noise := RaceAudio.road_noise()
	_engine = RaceAudio.loop(self, _engine_note())
	_skid = RaceAudio.loop(self, preload("res://assets/audio/skid.ogg"))
	_wind = RaceAudio.loop(self, noise[0])
	_kerb = RaceAudio.loop(self, noise[1])
	add_child(_listener)
	_listener.make_current()
	for index in 3:
		var rival := AudioStreamPlayer3D.new()
		rival.stream = _engine.stream
		rival.unit_size = 4.0
		rival.max_distance = 60.0
		rival.panning_strength = 1.6
		add_child(rival)
		_rivals.append(rival)


func _engine_note() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RaceAudio.CUE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = stream.mix_rate
	var samples := PackedByteArray()
	samples.resize(stream.mix_rate * 2)
	for i in stream.mix_rate:
		var time := float(i) / stream.mix_rate
		var crank := TAU * BASE_RPM / 60.0 * time + 0.036 * sin(TAU * 19.0 * time)
		var firing := crank * 3.0
		var exhaust := sin(firing) + 0.48 * sin(firing * 2.0) + 0.25 * sin(firing * 4.0)
		var intake := 0.62 * sin(crank) + 0.19 * sin(1.5 * crank) + 0.11 * sin(8.0 * crank)
		samples.encode_s16(i * 2, roundi((exhaust + intake) * 11600.0))
	stream.data = samples
	return stream


func mix(cars: Array[Car], delta: float) -> void:
	var car := cars[0]
	var speed := car.linear_velocity.length()
	var slip := 0.0
	var tyre_pitch := 1.0
	var kerb := false
	for wheel in car.wheels:
		if wheel.load <= 0.0:
			continue
		kerb = kerb or wheel.material == "kerb"
		var strain := Vector2(wheel.slip, wheel.slip_angle).length()
		if strain > slip:
			slip = strain
			tyre_pitch = 1.0 + 0.38 * clampf(wheel.slip, -1.0, 1.0)
	var amount := 1.0 - exp(-32.0 * delta)
	var skid_db := lerpf(-25.0, -7.0, smoothstep(0.08, 0.55, slip)) if slip > 0.08 else RaceAudio.SILENT_DB
	var wind_db := lerpf(-45.0, -7.0, clampf(speed / 95.0, 0.0, 1.0)) if speed > 1.0 else RaceAudio.SILENT_DB
	var kerb_db := -5.0 if kerb and speed > 1.0 else RaceAudio.SILENT_DB
	RaceAudio.mix_loop(_engine, -21.0 + car.engine_load * 11.0, car.rpm / BASE_RPM, 1.0)
	RaceAudio.mix_loop(_wind, wind_db, 0.7 + speed * 0.008, amount)
	RaceAudio.mix_loop(_skid, skid_db, tyre_pitch, amount)
	RaceAudio.mix_loop(_kerb, kerb_db, 0.5 + speed * 0.02, amount)
	_listener.global_transform = car.global_transform
	for i in _rivals.size():
		var player := _rivals[i]
		if i + 1 >= cars.size() or not cars[i + 1].visible:
			player.stop()
			continue
		var other := cars[i + 1]
		player.global_position = other.global_position
		player.pitch_scale = other.rpm / BASE_RPM
		player.volume_db = -22.0 + other.engine_load * 9.0
		if not player.playing:
			player.play()


func stop() -> void:
	for player: AudioStreamPlayer in [_engine, _wind, _skid, _kerb]:
		player.stop()
		player.volume_db = RaceAudio.SILENT_DB
	for rival in _rivals:
		rival.stop()
