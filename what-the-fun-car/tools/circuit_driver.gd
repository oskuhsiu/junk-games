extends RefCounted


static func drive(game: RacingGame, collect_stamps: bool, pace: float = 1.0) -> void:
	var car := game.car
	var track := game.track
	var offset := track.progress_at(car.global_position)
	var speed := car.speed_kph / 3.6
	var lookahead := 7.0 + speed * 0.48
	var target_offset := offset + lookahead
	var aim_frame := track.sample_transform(target_offset)
	var aim := aim_frame.origin
	if collect_stamps:
		for gate_index in range(game.gates.offsets.size()):
			var gate_offset: float = game.gates.offsets[gate_index]
			var distance := absf(target_offset - gate_offset)
			var weight := 1.0 - smoothstep(9.0, 30.0, distance)
			aim += aim_frame.basis.x * game.gates.lane_centres[gate_index] * weight
	var displacement := aim - car.global_position
	displacement.y = 0.0
	var right := car.global_basis.x
	var curvature := 2.0 * displacement.dot(right) / maxf(displacement.length_squared(), 1.0)
	var steering := clampf(curvature * maxf(speed, 4.0) / 1.05, -1.0, 1.0)
	var tightest: float = 0.001
	for distance in range(0, 81, 4):
		var before := -track.sample_transform(offset + distance - 1.0).basis.z
		var after := -track.sample_transform(offset + distance + 1.0).basis.z
		tightest = maxf(tightest, before.angle_to(after) * 0.5)
	var target_speed := clampf(sqrt(7.0 / tightest), 7.5, 29.0) * pace
	var throttle := clampf((target_speed - speed) * 0.6, 0.0, 1.0)
	var brake := clampf((speed - target_speed) * 0.25, 0.0, 0.7)
	Input.action_press("accelerate", throttle)
	Input.action_press("brake", brake)
	Input.action_press("steer_right", maxf(steering, 0.0))
	Input.action_press("steer_left", maxf(-steering, 0.0))


static func release() -> void:
	Input.action_release("accelerate")
	Input.action_release("brake")
	Input.action_release("steer_left")
	Input.action_release("steer_right")
