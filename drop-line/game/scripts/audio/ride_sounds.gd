extends RefCounted

enum Sound {
	UPRIGHT, TUCK, AIRTIME, FALLING, WHEELS, CARVE, SLIDE, EDGE,
	TAKEOFF, LAND_LIGHT, LAND_MEDIUM, LAND_HARD, EDGE_SLIP, CLIFF_HIT,
	FALL_END, RESPAWN, ROCK_GRAZE, ROCK_VAULT, GATE, FINISH, TAP, WHOOSH, TUCK_POP,
}

const MIX_RATE := 24000
const LOOP_COUNT := 8
const LOOP_SECONDS := 0.98
const CROSSFADE_FRAMES := 960
const SEAM_FRAMES := 16
const LOOP_PEAKS := [0.52, 0.48, 0.46, 0.56, 0.43, 0.45, 0.53, 0.55]
const SHOT_DURATION_PEAK := [
	Vector2(0.23, 0.47), Vector2(0.18, 0.32), Vector2(0.30, 0.51), Vector2(0.45, 0.70),
	Vector2(0.32, 0.59), Vector2(0.33, 0.62), Vector2(0.19, 0.54), Vector2(0.21, 0.47),
	Vector2(0.29, 0.58), Vector2(0.39, 0.70), Vector2(0.50, 0.48), Vector2(0.91, 0.53),
	Vector2(0.10, 0.25), Vector2(0.37, 0.48), Vector2(0.16, 0.37),
]

static func bake_loop(sound: int) -> AudioStreamWAV:
	var frames := roundi(LOOP_SECONDS * MIX_RATE)
	var span := frames + CROSSFADE_FRAMES
	var samples := PackedVector2Array()
	samples.resize(span)
	var rng := RandomNumberGenerator.new()
	rng.seed = 143341 + sound * 9349
	var sub := Vector2.ZERO
	var low := Vector2.ZERO
	var mid := Vector2.ZERO
	var high := Vector2.ZERO
	for frame in range(-512, span):
		var white := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		sub = sub.lerp(white, 0.015)
		low = low.lerp(white, 0.058)
		mid = mid.lerp(white, 0.23)
		high = high.lerp(white, 0.56)
		if frame < 0:
			continue
		var body := mid - low
		var grit := high - mid
		var hiss := white - high
		var t := float(frame) / MIX_RATE
		var sample := Vector2.ZERO
		match sound:
			Sound.UPRIGHT:
				var gust := 0.84 + 0.13 * sin(TAU * 2.2 * t) + 0.12 * sin(TAU * 4.7 * t)
				sample = (sub * 3.9 + low * 1.8 + body * 0.67 + grit * 0.33 + hiss * 0.11) * gust
				sample = sample.lerp(Vector2.ONE * (sample.x + sample.y) * 0.5, 0.44)
			Sound.TUCK:
				var pressure := 0.76 + 0.15 * sin(TAU * 3.5 * t) + 0.09 * sin(TAU * 6.1 * t)
				var jet := 0.10 * sin(TAU * 2480.0 * t + 1.7 * sin(TAU * 7.4 * t))
				sample = (low * 0.16 + body * 0.71 + grit * 1.32 + hiss * 0.52) * pressure + Vector2.ONE * jet
			Sound.AIRTIME:
				var wave := sin(TAU * 1.9 * t)
				var whistle := sin(TAU * 1270.0 * t + 6.0 * wave) * 0.13
				var airy := sin(TAU * 1840.0 * t + 5.0 * sin(TAU * 2.3 * t)) * 0.058
				sample = (body * 0.26 + grit * 0.63 + hiss * 0.20) * (0.73 + 0.18 * wave)
				sample += Vector2(whistle + airy, whistle - airy * 0.31)
			Sound.FALLING:
				var pressure := 0.83 + 0.16 * sin(TAU * 1.73 * t + sin(TAU * 3.1 * t))
				var hollow := sin(TAU * 168.0 * t + 4.0 * sin(TAU * 2.1 * t)) * 0.14
				hollow += sin(TAU * 362.0 * t + 3.0 * sin(TAU * 4.3 * t)) * 0.065
				sample = (sub * 5.7 + (low - sub) * 1.65 + body * 0.45 + grit * 0.14) * pressure
				sample += Vector2.ONE * hollow
			Sound.WHEELS:
				var chatter := pow(0.5 + 0.5 * cos(TAU * 7.6 * t + 1.4 * sin(TAU * 2.9 * t)), 14.0)
				var roll := sin(TAU * 196.0 * t + 0.73 * sin(TAU * 42.0 * t)) * 0.08
				sample = (sub * 0.7 + low * 0.85 + body * 0.70 + grit * 0.51) * (0.46 + 0.64 * chatter)
				sample += Vector2.ONE * roll
			Sound.CARVE:
				var grip := 0.84 + 0.16 * cos(TAU * 31.0 * t + 1.3 * sin(TAU * 7.0 * t))
				var hum := sin(TAU * 366.0 * t + 2.1 * sin(TAU * 32.0 * t)) * 0.082
				sample = (low * 0.42 + body * 1.17 + grit * 0.78) * grip + Vector2.ONE * hum
			Sound.SLIDE:
				var grind := 0.74 + 0.16 * sin(TAU * 33.0 * t) + 0.13 * sin(TAU * 73.0 * t)
				sample = (low * 1.03 + body * 1.25 + grit * 1.11 + hiss * 0.33) * grind
			Sound.EDGE:
				var stone := pow(0.5 + 0.5 * sin(TAU * 28.0 * t + 1.9 * sin(TAU * 6.4 * t)), 12.0)
				var rubble := pow(0.5 + 0.5 * sin(TAU * 19.0 * t), 8.0)
				sample = (low * 1.67 + body * 1.14 + grit * 0.60) * (0.20 + 0.65 * rubble + 0.77 * stone)
		samples[frame] = sample
	for frame in CROSSFADE_FRAMES:
		var blend := smoothstep(0.0, 1.0, float(frame) / (CROSSFADE_FRAMES - 1))
		samples[frame] = samples[frames + frame].lerp(samples[frame], blend)
	samples.resize(frames)
	var seam := (samples[0] + samples[frames - 1]) * 0.5
	for frame in SEAM_FRAMES:
		var blend := 1.0 - smoothstep(0.0, 1.0, float(frame) / (SEAM_FRAMES - 1))
		samples[frame] = samples[frame].lerp(seam, blend)
		var tail := frames - 1 - frame
		samples[tail] = samples[tail].lerp(seam, blend)
	return _encode(samples, LOOP_PEAKS[sound], true)

static func bake_event(sound: int, pan: float = 0.0) -> AudioStreamWAV:
	var settings: Vector2 = SHOT_DURATION_PEAK[sound - LOOP_COUNT]
	var duration := settings.x
	var frames := roundi(duration * MIX_RATE)
	var samples := PackedVector2Array()
	samples.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 728431 + sound * 8839
	var bass := Vector2.ZERO
	var body := Vector2.ZERO
	var pan_amount := 0.85 * clampf(pan, -1.0, 1.0)
	var pan_gains := Vector2(sqrt(1.0 - pan_amount), sqrt(1.0 + pan_amount))
	for frame in frames:
		var t := float(frame) / MIX_RATE
		var progress := t / duration
		var noise := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		bass = bass.lerp(noise, 0.071)
		body = body.lerp(noise, 0.32)
		var grit := noise - body
		var sample := Vector2.ZERO
		match sound:
			Sound.TAKEOFF:
				var spring := sin(TAU * (375.0 + 210.0 * t) * t) * exp(-31.0 * t)
				sample = Vector2.ONE * spring * 0.45 + (body * 0.58 + grit * 0.67) * exp(-22.0 * t)
			Sound.LAND_LIGHT, Sound.LAND_MEDIUM, Sound.LAND_HARD:
				var weight := float(sound - Sound.LAND_LIGHT) * 0.5
				var wood := sin(TAU * lerpf(374.0, 128.0, weight) * t) * exp(-lerpf(42.0, 15.0, weight) * t)
				var truck := sin(TAU * lerpf(1510.0, 680.0, weight) * t) * exp(-36.0 * t)
				var thud := sin(TAU * (101.0 - 73.0 * t) * t) * exp(-13.0 * t) * weight
				var catch_t := maxf(0.0, t - 0.034)
				var catch_envelope := smoothstep(0.017, 0.050, t) * exp(-24.0 * catch_t)
				sample = Vector2.ONE * (0.47 * wood + 0.22 * truck + 0.70 * thud)
				sample += (body * 0.64 + grit * 0.33) * (exp(-55.0 * t) + (0.42 + weight * 0.29) * catch_envelope)
			Sound.EDGE_SLIP:
				var flick := sin(TAU * (305.0 - 420.0 * t) * t) * exp(-33.0 * t)
				var suck := smoothstep(0.02, 0.11, t) * exp(-8.5 * t)
				sample = Vector2.ONE * flick * 0.44 + (body * 0.84 + grit * 0.67) * exp(-33.0 * t)
				sample += (bass * 1.20 + body * 0.41) * suck
			Sound.CLIFF_HIT:
				var hit := sin(TAU * (103.0 - 88.0 * t) * t) * exp(-23.0 * t)
				var rubble := 0.66 + 0.34 * sin(TAU * 41.0 * t)
				sample = Vector2.ONE * hit * 0.63 + (bass * 1.7 + body * 0.94 + grit * 0.23) * rubble * exp(-12.0 * t)
			Sound.FALL_END:
				var pressure := sin(TAU * (187.0 - 205.0 * t) * t) * exp(-11.0 * t)
				sample = Vector2.ONE * pressure * 0.56 + (bass * 2.4 + body * 0.35) * exp(-9.0 * t)
			Sound.RESPAWN:
				var settle := sin(TAU * (223.0 - 122.0 * t) * t) * exp(-27.0 * t)
				var wheels := 0.70 + 0.30 * cos(TAU * 48.0 * t)
				sample = Vector2.ONE * settle * 0.46 + (body * 0.8 + grit * 0.26) * wheels * exp(-22.0 * t)
			Sound.ROCK_GRAZE, Sound.ROCK_VAULT:
				var vault := sound == Sound.ROCK_VAULT
				var knock := sin(TAU * ((134.0 if vault else 308.0) - 91.0 * t) * t) * exp(-24.0 * t)
				var chips := sin(TAU * 2380.0 * t) * exp(-43.0 * t)
				var scrape := (0.75 + 0.25 * cos(TAU * 93.0 * t)) * exp(-18.0 * t)
				var jet := smoothstep(0.013, 0.081, t) * exp(-11.0 * t)
				sample = Vector2.ONE * (0.48 * knock + 0.15 * chips)
				sample += (bass * 0.55 + body * 0.73 + grit * 0.77) * scrape
				sample += (body * 0.52 + grit * 0.60) * jet * (1.0 if vault else 0.49)
			Sound.GATE:
				var first := sin(TAU * (523.25 + 120.0 * t) * t)
				var second := sin(TAU * (659.25 + 75.0 * t) * t)
				var third := sin(TAU * 783.99 * t)
				sample = Vector2(0.44 * first + 0.32 * second + 0.24 * third, 0.37 * first + 0.31 * second + 0.32 * third) * exp(-9.7 * t)
			Sound.FINISH:
				var root_tone := sin(TAU * 261.63 * t)
				var third := sin(TAU * 329.63 * t) * smoothstep(0.0, 0.065, t)
				var fifth := sin(TAU * 392.0 * t) * smoothstep(0.04, 0.13, t)
				var octave := sin(TAU * 523.25 * t) * smoothstep(0.09, 0.19, t)
				sample = Vector2(0.46 * root_tone + 0.25 * third + 0.21 * fifth + 0.11 * octave,
					0.42 * root_tone + 0.20 * third + 0.22 * fifth + 0.18 * octave) * exp(-4.0 * t)
			Sound.TAP:
				var click := sin(TAU * (680.0 - 4300.0 * t) * t) * exp(-66.0 * t)
				sample = Vector2.ONE * click + body * 0.22 * exp(-100.0 * t)
			Sound.WHOOSH:
				var approach := smoothstep(0.0, 0.29, progress) * pow(1.0 - smoothstep(0.32, 1.0, progress), 1.6)
				var doppler := sin(TAU * (1560.0 - 640.0 * progress) * t) * 0.19
				sample = (body * 0.75 + grit * 0.35 + bass * 0.91 + Vector2.ONE * doppler) * approach
			Sound.TUCK_POP:
				var squeeze := sin(TAU * (188.0 + 390.0 * t) * t) * exp(-28.0 * t)
				sample = Vector2.ONE * squeeze * 0.39 + (body * 1.04 + grit * 0.73) * exp(-30.0 * t)
		var fade := smoothstep(0.0, 0.003, t) * smoothstep(0.0, 0.027, float(frames - 1 - frame) / MIX_RATE)
		samples[frame] = sample * pan_gains * fade
	return _encode(samples, settings.y, false)

static func _encode(samples: PackedVector2Array, target_peak: float, is_loop: bool) -> AudioStreamWAV:
	var peak := 0.0
	for sample in samples:
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	var scale := target_peak * 32767.0 / maxf(peak, 0.001)
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 4)
	for frame in samples.size():
		var sample := samples[frame] * scale
		pcm.encode_s16(frame * 4, roundi(sample.x))
		pcm.encode_s16(frame * 4 + 2, roundi(sample.y))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = true
	stream.data = pcm
	if is_loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	return stream
