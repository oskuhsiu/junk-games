extends Node

signal shutdown_finished

const Sounds := preload("res://scripts/audio/ride_sounds.gd")
const Rider := preload("res://scripts/rider/rider.gd")
const Sound := Sounds.Sound

enum Voice { AIR, PASS, LANDING, CONTACT, COURSE, UI }

const LOOP_NAMES: Array[StringName] = [&"Upright", &"Tuck", &"Airtime", &"Falling", &"Wheels", &"Carve", &"SlideBrake", &"Shoulder"]
const VOICE_NAMES: Array[StringName] = [&"AirCue", &"PassBy", &"Landing", &"Contact", &"CourseCue", &"TouchCue"]
const VOICE_BUSES: Array[StringName] = [&"Wind", &"Wind", &"Impact", &"Impact", &"Cue", &"Cue"]
const FIRST_CLIPS := [Sound.TAKEOFF, Sound.WHOOSH, Sound.LAND_LIGHT, Sound.ROCK_VAULT, Sound.GATE, Sound.TAP]
const HEADROOM := 0.50
const SILENT := 0.0001
const UPRIGHT_CUTOFF_HZ := 7200.0
const PASS_MIN_SPEED_MPS := 24.0
const FALL_TAIL_START_S := Rider.FALL_DURATION - 0.22

var _loops: Array[AudioStreamPlayer] = []
var _voices: Array[AudioStreamPlayer] = []
var _clips: Dictionary[int, AudioStreamWAV] = {}
var _pass_clips: Array[AudioStreamWAV] = []
var _levels := PackedFloat32Array()
var _gains := PackedFloat32Array()
var _pitches := PackedFloat32Array()
var _event_counts := PackedInt32Array()
var _event_gains := PackedFloat32Array()
var _voice_events := PackedInt32Array()
var _wind_filter: AudioEffectLowPassFilter
var _wind_bus: int
var _surface_bus: int
var _cutoff_hz := UPRIGHT_CUTOFF_HZ
var _duck_gain := 1.0
var _duck_depth := 0.0
var _duck_remaining := 0.0
var _pass_remaining := 0.0
var _wall_remaining := 0.0
var _haptic_remaining := 0.0
var _pass_side := 0.0
var _tucked := false
var _fall_ending := false
var _paused := false
var _shutdown_started := false
var _shutdown_complete := false
var _bake_usec := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_levels.resize(Sounds.LOOP_COUNT)
	_gains.resize(Sounds.LOOP_COUNT)
	_pitches.resize(Sounds.LOOP_COUNT)
	_event_counts.resize(Sound.size())
	_event_gains.resize(Sound.size())
	_voice_events.resize(VOICE_NAMES.size())
	_wind_bus = AudioServer.get_bus_index(&"Wind")
	_surface_bus = AudioServer.get_bus_index(&"Surface")
	_wind_filter = AudioServer.get_bus_effect(_wind_bus, 0) as AudioEffectLowPassFilter
	if AudioServer.get_driver_name() == "Dummy" and OS.get_cmdline_user_args().has("--camera-only"):
		set_process(false)
		return

	var started := Time.get_ticks_usec()
	for sound in Sounds.LOOP_COUNT:
		var bus: StringName = &"Wind" if sound < Sound.WHEELS else &"Surface"
		_loops.append(_new_player(LOOP_NAMES[sound], bus, Sounds.bake_loop(sound)))
	for sound in range(Sounds.LOOP_COUNT, Sound.size()):
		_clips[sound] = Sounds.bake_event(sound)
	_pass_clips = [Sounds.bake_event(Sound.WHOOSH, -1.0), _clips[Sound.WHOOSH], Sounds.bake_event(Sound.WHOOSH, 1.0)]
	for slot in VOICE_NAMES.size():
		_voices.append(_new_player(VOICE_NAMES[slot], VOICE_BUSES[slot], _clips[FIRST_CLIPS[slot]]))
	_bake_usec = Time.get_ticks_usec() - started
	reset_feedback()

func _new_player(player_name: StringName, bus: StringName, stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = bus
	player.stream = stream
	player.volume_db = linear_to_db(SILENT)
	add_child(player)
	return player

func set_motion(speed_mps: float, steer: float, tuck: float, slide: float, phase: int, vertical_speed_mps: float, fall_time_s: float, edge_amount: float) -> void:
	if _loops.is_empty() or _paused:
		return
	var pace := clampf(speed_mps / 48.0, 0.0, 1.12)
	var carve := smoothstep(0.14, 0.90, absf(steer))
	var contact := 1.0 if phase == Rider.Phase.ROAD or phase == Rider.Phase.FINISH else 0.0
	var tucked := smoothstep(0.14, 0.86, tuck)
	var air := 1.0 if phase == Rider.Phase.CREST else 0.0
	var falling := phase == Rider.Phase.FREEFALL
	var descent := smoothstep(1.0, 32.0, -vertical_speed_mps)
	var fall_age := smoothstep(0.0, FALL_TAIL_START_S, fall_time_s)
	var wind := (0.025 + 0.60 * pow(pace, 1.50)) * HEADROOM
	_gains[Sound.UPRIGHT] = wind * (1.0 - tucked) * contact
	_gains[Sound.TUCK] = wind * 0.94 * tucked * contact
	_gains[Sound.AIRTIME] = (0.26 + 0.36 * pace + 0.10 * descent) * air * HEADROOM
	var fall_envelope := 1.0 - 0.94 * smoothstep(FALL_TAIL_START_S, Rider.FALL_DURATION, fall_time_s)
	_gains[Sound.FALLING] = (0.35 + 0.51 * descent + 0.14 * fall_age) * fall_envelope * HEADROOM if falling else 0.0
	_gains[Sound.WHEELS] = 0.36 * sqrt(pace) * (1.0 - 0.20 * tuck - 0.34 * slide) * contact * HEADROOM
	_gains[Sound.CARVE] = 0.43 * carve * smoothstep(0.08, 0.88, pace) * (1.0 - 0.58 * slide) * contact * HEADROOM
	_gains[Sound.SLIDE] = 0.58 * slide * smoothstep(0.03, 0.51, pace) * contact * HEADROOM
	_gains[Sound.EDGE] = 0.70 * edge_amount * smoothstep(0.04, 0.54, pace) * contact * HEADROOM
	_pitches[Sound.UPRIGHT] = 0.74 + 0.57 * pace
	_pitches[Sound.TUCK] = 0.85 + 0.57 * pace
	_pitches[Sound.AIRTIME] = 0.93 + 0.30 * pace + 0.07 * descent
	_pitches[Sound.FALLING] = 1.21 - 0.54 * maxf(fall_age, descent)
	_pitches[Sound.WHEELS] = 0.48 + 1.08 * pace
	_pitches[Sound.CARVE] = 0.72 + 0.53 * pace + 0.13 * carve
	_pitches[Sound.SLIDE] = 0.67 + 0.74 * pace - 0.16 * slide
	_pitches[Sound.EDGE] = 0.68 + 0.49 * pace

	_cutoff_hz = lerpf(5200.0, 7700.0, minf(pace, 1.0)) + 1500.0 * tucked
	if air > 0.0:
		_cutoff_hz = 10100.0
	elif falling:
		_cutoff_hz = lerpf(4600.0, 2350.0, maxf(fall_age, descent))
	if tuck >= 0.66 and not _tucked:
		_tucked = true
		if contact > 0.0 and pace > 0.36:
			_play(Voice.AIR, Sound.TUCK_POP, 0.22 + 0.13 * pace)
	elif tuck <= 0.43:
		_tucked = false
	if falling and fall_time_s >= FALL_TAIL_START_S and not _fall_ending:
		_fall_ending = true
		_play(Voice.AIR, Sound.FALL_END, 0.64)

func play_takeoff() -> void:
	_play(Voice.AIR, Sound.TAKEOFF, 0.65)

func play_landing(_drop_m: float, downward_speed_mps: float, strength: float) -> void:
	var sound: int = Sound.LAND_LIGHT
	if strength >= 0.65:
		sound = Sound.LAND_HARD
		_duck(0.50 * strength, lerpf(0.16, 0.25, strength))
	elif strength >= 0.16:
		sound = Sound.LAND_MEDIUM
	var pitch := lerpf(1.06, 0.92, strength) - 0.025 * smoothstep(16.0, 36.0, downward_speed_mps)
	_play(Voice.LANDING, sound, lerpf(0.39, 1.10, strength), pitch)
	_pulse(lerpf(0.13, 1.0, strength))

func play_edge_slip() -> void:
	_fall_ending = false
	_play(Voice.AIR, Sound.EDGE_SLIP, 0.76)

func play_cliff_hit(strength: float) -> void:
	if _wall_remaining > 0.0 or _paused or _voices.is_empty():
		return
	_wall_remaining = 0.41
	_play(Voice.CONTACT, Sound.CLIFF_HIT, lerpf(0.45, 0.94, strength), lerpf(1.03, 0.82, strength))
	_pulse(strength)

func play_respawn() -> void:
	_play(Voice.UI, Sound.RESPAWN, 0.59)

func play_rock_impact(strength: float) -> void:
	var sound: int = Sound.ROCK_VAULT if strength >= 0.70 else Sound.ROCK_GRAZE
	_play(Voice.CONTACT, sound, lerpf(0.45, 1.06, strength))
	_duck(lerpf(0.21, 0.43, strength), lerpf(0.12, 0.20, strength))
	_pulse(strength)

func play_gate(speed_mps: float) -> void:
	if _voices.is_empty() or _paused:
		return
	_play(Voice.COURSE, Sound.GATE, 0.58)
	_play_whoosh(speed_mps, 0.0)

func play_finish() -> void:
	_play(Voice.COURSE, Sound.FINISH, 0.72)

func play_tap() -> void:
	_play(Voice.UI, Sound.TAP, 0.35)

func play_pass_by(speed_mps: float, side: float) -> bool:
	if speed_mps < PASS_MIN_SPEED_MPS or _pass_remaining > 0.0 or _paused or _voices.is_empty():
		return false
	_play_whoosh(speed_mps, signf(side))
	return true

func _play_whoosh(speed_mps: float, side: float) -> void:
	_pass_remaining = 0.78
	_pass_side = side
	var pace := clampf((speed_mps - PASS_MIN_SPEED_MPS) / (54.0 - PASS_MIN_SPEED_MPS), 0.0, 1.0)
	var clip := _pass_clips[roundi(side) + 1]
	_play(Voice.PASS, Sound.WHOOSH, lerpf(0.34, 0.62, pace), lerpf(0.87, 1.11, pace), clip)

func _play(slot: int, sound: int, gain: float, pitch: float = 1.0, variant: AudioStreamWAV = null) -> void:
	if _paused or _voices.is_empty():
		return
	var player := _voices[slot]
	var stream := _clips[sound] if variant == null else variant
	if player.stream != stream:
		player.stream = stream
	player.volume_db = linear_to_db(gain * HEADROOM)
	player.pitch_scale = pitch
	player.play()
	_event_counts[sound] += 1
	_event_gains[sound] = gain * HEADROOM
	_voice_events[slot] = sound

func _duck(depth: float, duration: float) -> void:
	if _paused or _loops.is_empty():
		return
	_duck_depth = maxf(_duck_depth, depth)
	_duck_remaining = maxf(_duck_remaining, duration)

func _pulse(strength: float) -> void:
	if not OS.has_feature("mobile") or _paused or strength < 0.12 or _haptic_remaining > 0.0:
		return
	_haptic_remaining = 0.26
	Input.vibrate_handheld(roundi(lerpf(11.0, 37.0, strength)), lerpf(0.22, 0.78, strength))

func _process(delta: float) -> void:
	_pass_remaining = maxf(0.0, _pass_remaining - delta)
	_wall_remaining = maxf(0.0, _wall_remaining - delta)
	_haptic_remaining = maxf(0.0, _haptic_remaining - delta)
	_duck_remaining = maxf(0.0, _duck_remaining - delta)
	var duck_target := 1.0 - _duck_depth * smoothstep(0.0, 0.105, _duck_remaining)
	var follow := 24.0 if duck_target > _duck_gain else 100.0
	var next_duck := lerpf(_duck_gain, duck_target, 1.0 - exp(-follow * delta))
	if is_equal_approx(next_duck, duck_target):
		next_duck = duck_target
	if next_duck != _duck_gain:
		_duck_gain = next_duck
		_apply_duck(_duck_gain)
	if _duck_remaining <= 0.0:
		_duck_depth = 0.0
	_wind_filter.cutoff_hz = lerpf(_wind_filter.cutoff_hz, _cutoff_hz, 1.0 - exp(-14.0 * delta))
	var gain_follow := 1.0 - exp(-19.0 * delta)
	var fast_mute := 1.0 - exp(-190.0 * delta)
	var pitch_follow := 1.0 - exp(-11.0 * delta)
	for sound in _loops.size():
		var player := _loops[sound]
		var target := _gains[sound]
		_levels[sound] = lerpf(_levels[sound], target, fast_mute if sound >= Sound.WHEELS and target == 0.0 else gain_follow)
		player.volume_db = linear_to_db(maxf(SILENT, _levels[sound]))
		player.pitch_scale = lerpf(player.pitch_scale, _pitches[sound], pitch_follow)
		if not player.playing and target > SILENT:
			player.play()
		elif player.playing and _levels[sound] < SILENT and target <= SILENT:
			player.stop()

func _apply_duck(gain: float) -> void:
	var volume_db := linear_to_db(gain)
	AudioServer.set_bus_volume_db(_wind_bus, volume_db)
	AudioServer.set_bus_volume_db(_surface_bus, volume_db)

func set_paused(paused: bool) -> void:
	if _paused != paused:
		_paused = paused
		reset_feedback()

func reset_feedback() -> void:
	if _loops.is_empty():
		return
	for player in _loops:
		player.stop()
		player.pitch_scale = 1.0
		player.volume_db = linear_to_db(SILENT)
	for player in _voices:
		player.stop()
	_levels.fill(0.0)
	_gains.fill(0.0)
	_pitches.fill(1.0)
	_voice_events.fill(-1)
	_cutoff_hz = UPRIGHT_CUTOFF_HZ
	_wind_filter.cutoff_hz = _cutoff_hz
	_duck_gain = 1.0
	_duck_depth = 0.0
	_duck_remaining = 0.0
	_pass_remaining = 0.0
	_wall_remaining = 0.0
	_pass_side = 0.0
	_tucked = false
	_fall_ending = false
	_apply_duck(_duck_gain)

func feedback_state() -> Dictionary:
	var active_events: Array[int] = []
	for slot in _voices.size():
		if _voices[slot].playing:
			active_events.append(_voice_events[slot])
	return {
		"gains": _gains.duplicate(), "pitches": _pitches.duplicate(), "cutoff_hz": _cutoff_hz,
		"event_counts": _event_counts.duplicate(), "event_gains": _event_gains.duplicate(),
		"active_events": active_events, "pass_side": _pass_side, "duck_gain": _duck_gain,
		"paused": _paused, "bake_usec": _bake_usec, "pool_size": _loops.size() + _voices.size()
	}

func shutdown() -> void:
	if _shutdown_started:
		if not _shutdown_complete:
			await shutdown_finished
		return
	_shutdown_started = true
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
	reset_feedback()
	for player: AudioStreamPlayer in get_children():
		if player.stream != null:
			streams.append(weakref(player.stream))
		player.stream = null
	for clip in _clips.values():
		streams.append(weakref(clip))
	for clip in _pass_clips:
		streams.append(weakref(clip))
	_clips.clear()
	_pass_clips.clear()
	_loops.clear()
	_voices.clear()
	return streams
