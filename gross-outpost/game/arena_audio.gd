extends Node

const SAMPLE_RATE := 22050
const CUES := {
	"prepare": [3, 6, 380.0, 235.0, 0.18, 0.06],
	"spit": [2, 6, 340.0, 112.0, 0.38, 0.24],
	"flick": [2, 9, 950.0, 175.0, 0.42, 0.32],
	"throw": [2, 6, 420.0, 130.0, 0.29, 0.26],
	"jump": [2, 6, 275.0, 520.0, 0.25, 0.16],
	"splash": [2, 9, 620.0, 220.0, 0.65, 0.12],
	"hit": [2, 9, 770.0, 270.0, 0.37, 0.21],
	"sticky": [2, 9, 210.0, 490.0, 0.29, 0.19],
	"snap": [2, 9, 640.0, 110.0, 0.44, 0.17],
	"detach": [1, 18, 1080.0, 430.0, 0.32, 0.29],
	"down": [2, 18, 550.0, 124.0, 0.33, 0.27],
	"blast": [2, 24, 106.0, 43.0, 0.63, 0.34],
	"goo_blast": [1, 28, 165.0, 58.0, 0.48, 0.42],
	"slick": [2, 15, 340.0, 880.0, 0.34, 0.30],
	"catapult": [1, 18, 220.0, 640.0, 0.52, 0.32],
	"pop": [1, 10, 1180.0, 260.0, 0.72, 0.34],
	"intercept": [1, 14, 920.0, 1560.0, 0.22, 0.32],
	"bell": [1, 48, 880.0, 874.0, 0.08, 0.36],
	"backlash": [1, 30, 620.0, 145.0, 0.56, 0.40],
	"fever": [1, 30, 523.25, 783.99, 0.08, 0.34],
	"flip": [2, 12, 170.0, 92.0, 0.57, 0.28],
	"save": [1, 12, 530.0, 840.0, 0.12, 0.24],
	"charge": [1, 36, 122.0, 330.0, 0.40, 0.19],
	"weak": [1, 12, 500.0, 860.0, 0.19, 0.23],
	"step": [3, 9, 220.0, 139.0, 0.65, 0.10],
	"part_land": [3, 18, 320.0, 111.0, 0.55, 0.16],
	"wall": [0, 24, 260.0, 66.0, 0.63, 0.39],
	"boss_wall": [0, 24, 123.0, 42.0, 0.55, 0.47],
	"loss": [0, 60, 360.0, 93.0, 0.25, 0.34],
	"win": [0, 90, 392.0, 588.0, 0.07, 0.29]
}
const LIMITS := [2, 4, 8, 4]

var pending: Array[Dictionary] = []
var playing: Array[Dictionary] = []
var samples := {}
var streams := {}
var serial := 0
var music := AudioStreamPlayer.new()
var ambience := AudioStreamPlayer.new()
var duck_music: Array[Dictionary] = []
var duck_ambience: Array[Dictionary] = []
var paused := true

func _ready() -> void:
	add_child(music)
	add_child(ambience)
	music.stream = _bed(false)
	music.volume_linear = 0.20
	ambience.stream = _bed(true)
	ambience.volume_linear = 0.11

func reset() -> void:
	for voice: Dictionary in playing:
		voice.player.queue_free()
	playing.clear()
	pending.clear()
	duck_music.clear()
	duck_ambience.clear()
	music.stop()
	ambience.stop()

func set_paused(value: bool) -> void:
	paused = value
	music.stream_paused = value
	ambience.stream_paused = value
	for voice: Dictionary in playing:
		voice.player.stream_paused = value

func cue(name: String, at := Vector3.ZERO, centered := false) -> void:
	pending.append({"name": name, "position": at, "distance": 0.0 if centered else Vector2(at.x, at.z).length(), "centered": centered, "serial": serial})
	serial += 1

func sync(tick: int, camera: Camera3D) -> void:
	if not music.playing:
		music.play()
		ambience.play()
		music.stream_paused = paused
		ambience.stream_paused = paused
	for i in range(playing.size() - 1, -1, -1):
		if playing[i].end <= tick:
			playing[i].player.queue_free()
			playing.remove_at(i)
	pending.sort_custom(func(a, b): return a.serial < b.serial if is_equal_approx(a.distance, b.distance) else a.distance < b.distance)
	var counts := [0, 0, 0, 0]
	for voice: Dictionary in playing:
		counts[voice.priority] += 1
	for event: Dictionary in pending:
		var data: Array = CUES[event.name]
		var priority := int(data[0])
		if counts[priority] >= LIMITS[priority]:
			continue
		var player := AudioStreamPlayer.new()
		var angle := 0.0
		if not event.centered and is_instance_valid(camera):
			var source := camera.to_local(event.position)
			angle = rad_to_deg(atan2(source.x, -source.z))
		var pan := roundi(clampf(angle / 60.0, -1.0, 1.0) * 4.0)
		player.stream = _stream(event.name, pan)
		player.volume_linear = lerpf(1.0, 0.35, clampf((event.distance - 4.0) / 16.0, 0.0, 1.0))
		add_child(player)
		player.play()
		player.stream_paused = paused
		playing.append({"player": player, "end": tick + int(data[1]), "priority": priority})
		counts[priority] += 1
		if priority <= 1:
			duck_music.append({"start": tick, "end": tick + (60 if priority == 0 else 36), "hold": 36 if priority == 0 else 18, "low": 0.40 if priority == 0 else 0.65})
		if priority == 0:
			duck_ambience.append({"start": tick, "end": tick + 60, "hold": 36, "low": 0.30})
	pending.clear()
	music.volume_linear = 0.20 * _duck_level(duck_music, tick)
	ambience.volume_linear = 0.11 * _duck_level(duck_ambience, tick)

func _duck_level(envelopes: Array[Dictionary], tick: int) -> float:
	var gain := 1.0
	for i in range(envelopes.size() - 1, -1, -1):
		var envelope := envelopes[i]
		if tick >= envelope.end:
			envelopes.remove_at(i)
			continue
		var elapsed := float(tick - envelope.start)
		var amount := lerpf(1.0, envelope.low, minf(1.0, elapsed / 3.0))
		if elapsed > envelope.hold:
			amount = lerpf(envelope.low, 1.0, (elapsed - envelope.hold) / float(envelope.end - envelope.start - envelope.hold))
		gain = minf(gain, amount)
	return gain

func _stream(cue_name: String, pan: int) -> AudioStreamWAV:
	var key := "%s/%d" % [cue_name, pan]
	if streams.has(key):
		return streams[key]
	if not samples.has(cue_name):
		var recipe: Array = CUES[cue_name]
		var count := roundi(float(recipe[1]) * SAMPLE_RATE / 60.0)
		var mono := PackedFloat32Array()
		mono.resize(count)
		var rng := RandomNumberGenerator.new()
		rng.seed = cue_name.hash()
		var phase := 0.0
		var noise := 0.0
		for i in count:
			var fraction := float(i) / count
			var frequency := lerpf(recipe[2], recipe[3], fraction)
			if cue_name == "win":
				frequency = [392.0, 493.88, 587.33, 783.99][mini(3, floori(fraction * 4.0))]
			elif cue_name == "slick":
				frequency = lerpf(recipe[2], recipe[3], sin(fraction * PI * 0.85))
			elif cue_name == "goo_blast":
				frequency = lerpf(recipe[2], recipe[3], fraction) * (1.0 + 0.22 * sin(fraction * TAU * 6.0))
			elif cue_name == "backlash":
				frequency = lerpf(recipe[2], recipe[3], pow(fraction, 0.72)) * (1.0 + 0.14 * sin(fraction * TAU * 9.0))
			elif cue_name == "fever":
				if fraction < 0.28:
					frequency = 523.25
				elif fraction < 0.56:
					frequency = 659.25
				else:
					frequency = lerpf(783.99, 792.0, (fraction - 0.56) / 0.44)
			phase += TAU * frequency / SAMPLE_RATE
			noise = lerpf(rng.randf_range(-1.0, 1.0), noise, 0.65)
			var envelope := minf(1.0, fraction * 90.0) * pow(1.0 - fraction, 1.8)
			var partials := 0.63 * sin(phase) + 0.24 * sin(phase * 1.99) + 0.13 * sin(phase * 3.13)
			if cue_name == "bell":
				envelope = minf(1.0, fraction * 140.0) * pow(1.0 - fraction, 2.2)
				partials = 0.52 * sin(phase) + 0.24 * sin(phase * 2.0) + 0.15 * sin(phase * 2.76) + 0.09 * sin(phase * 4.07)
			elif cue_name == "fever":
				var note_u := fraction / 0.28 if fraction < 0.28 else ((fraction - 0.28) / 0.28 if fraction < 0.56 else (fraction - 0.56) / 0.44)
				var attack := minf(1.0, note_u * 14.0)
				var sustain := 1.0 - 0.25 * note_u if fraction < 0.56 else pow(maxf(0.0, 1.0 - note_u), 1.35)
				envelope = attack * sustain
				partials = 0.48 * sin(phase) + 0.28 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0) + 0.09 * sin(phase * 4.0)
			var ratchet := 1.0
			if cue_name in ["charge", "detach", "down", "flip"]:
				ratchet = 0.47 + 0.53 * pow(maxf(0.0, sin(fraction * TAU * 6.0)), 2.0)
			elif cue_name == "goo_blast":
				ratchet = 0.62 + 0.38 * pow(maxf(0.0, sin(fraction * TAU * 7.0)), 2.0)
			elif cue_name == "backlash":
				ratchet = 0.58 + 0.42 * pow(maxf(0.0, sin(fraction * TAU * 10.0)), 2.0)
			mono[i] = clampf(envelope * ratchet * (partials * float(recipe[5]) + noise * float(recipe[4]) * 0.38), -1.0, 1.0)
		samples[cue_name] = mono
	var mono: PackedFloat32Array = samples[cue_name]
	var data := PackedByteArray()
	data.resize(mono.size() * 4)
	var left := 1.0 - maxf(0.0, float(pan) * 0.1875)
	var right := 1.0 + minf(0.0, float(pan) * 0.1875)
	for i in mono.size():
		data.encode_s16(i * 4, roundi(mono[i] * left * 32767.0))
		data.encode_s16(i * 4 + 2, roundi(mono[i] * right * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = true
	wav.data = data
	streams[key] = wav
	return wav

func _bed(wind: bool) -> AudioStreamWAV:
	var rate := 11025
	var duration := 8.0
	var count := floori(duration * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var tune := [220.0, 0.0, 329.63, 293.66, 261.63, 0.0, 392.0, 329.63, 196.0, 0.0, 293.66, 349.23, 261.63, 0.0, 293.66, 196.0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 716
	var noise := 0.0
	for i in count:
		var seconds := float(i) / rate
		var value := 0.0
		if wind:
			noise = lerpf(rng.randf_range(-1.0, 1.0), noise, 0.982)
			value = noise * sin(PI * seconds / duration) * (0.72 + 0.24 * sin(TAU * seconds / duration))
		else:
			var beat := floori(seconds * 2.0)
			var beat_time := fmod(seconds, 0.5)
			var note: float = tune[beat]
			if note > 0.0:
				var phase := TAU * note * beat_time
				value = (0.18 * sin(phase) + 0.07 * sin(phase * 2.77) + 0.03 * sin(phase * 4.1)) * minf(1.0, beat_time * 170.0) * pow(1.0 - beat_time * 2.0, 3.0)
			var phrase_time := fmod(seconds, 2.0)
			var bass: float = tune[beat - beat % 4] * 0.5
			value += 0.18 * sin(TAU * bass * phrase_time) * minf(1.0, phrase_time * 80.0) * pow(1.0 - phrase_time / 2.0, 3.0)
		data.encode_s16(i * 2, roundi(value * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav
