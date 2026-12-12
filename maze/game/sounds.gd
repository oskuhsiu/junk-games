extends Node

var step := AudioStreamPlayer.new()
var flip := AudioStreamPlayer.new()
var crunch := AudioStreamPlayer.new()
var tear := AudioStreamPlayer.new()
var rub := AudioStreamPlayer.new()

func _ready() -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = 31
	for player: AudioStreamPlayer in [step, flip, crunch, rub, tear]:
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 22050
		var samples := PackedByteArray()
		samples.resize(13230)
		var rustle := 0.0
		for i in range(samples.size() / 2):
			var t := float(i) / stream.mix_rate
			var grain := noise.randf_range(-1, 1)
			rustle = 0.84 * rustle + 0.16 * grain
			var sample: float
			if player == step:
				sample = (0.12 * sin(TAU * 290 * t) + 0.15 * rustle) * exp(-95 * t)
			elif player == rub:
				sample = (rustle * 0.16 + grain * 0.024) * exp(-820 * (t - 0.065) ** 2)
			elif player == tear:
				sample = (grain - rustle) * (0.14 + 0.27 * absf(sin(TAU * (21 + t * 63) * t))) * exp(-11 * t)
			elif player == flip:
				sample = rustle * 0.5 * exp(-430 * (t - 0.09) ** 2)
			else:
				sample = (grain * 0.55 + 0.2 * sin(TAU * 940 * t)) * exp(-60 * t)
				for crack in [0.052, 0.083, 0.13, 0.146]:
					if t > crack:
						sample += grain * 0.45 * exp(-110 * (t - crack))
			samples.encode_s16(i * 2, int(sample * 32767))
		stream.data = samples
		player.stream = stream
		add_child(player)

func silence() -> void:
	step.stop()
	rub.stop()
	flip.stop()
	tear.stop()
	crunch.stop()
