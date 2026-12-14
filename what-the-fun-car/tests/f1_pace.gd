extends SceneTree

const Pace = preload("res://f1/pace.gd")
const Track = preload("res://f1/track.gd")
const Car = preload("res://f1/car.gd")

var track := Track.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(track)
	var club := Pace.new(track, false)
	var expert := Pace.new(track, true)
	var reduced := Pace.new(track, true, 0.75)
	var turn := track.entries[0]
	_check(expert.stopping_distance(80) > expert.stopping_distance(60), "speed-dependent preview")
	_check(reduced.stopping_distance(60) > expert.stopping_distance(60), "grip-dependent preview")
	_check(club.target_speed(turn - 100) < expert.target_speed(turn - 100), "earlier Club braking")
	_check(reduced.target_speed(turn - 100) < expert.target_speed(turn - 100), "earlier braking on low grip")
	_check(expert.target_speed(turn + 40) > club.target_speed(turn + 40), "Expert corner speed")
	_check(expert.line(turn - 40) < 0 and expert.line(turn + 40) > 0 and expert.line(turn + 125) < 0, "outside-inside-outside")
	for pace: Pace in [club, expert]:
		_check(absf(pace.target_speed(-0.1) - pace.target_speed(0.1)) < 0.1, "start line continuity")
		var car := Car.new()
		root.add_child(car)
		car.track = track
		car.reset_at(track.grid(0), -10)
		var max_lane := 0.0
		var maximum := 0.0
		var brake := 0.0
		var t := 0
		var right := false
		var left := false
		var exit := false
		for frame in 13000:
			var state := pace.snapshot(car)
			var input := pace.command(state)
			car.drive(input)
			await physics_frame
			t += 1
			max_lane = maxf(max_lane, absf(car.lateral))
			maximum = maxf(maximum, car.speed)
			brake = maxf(brake, input.brake)
			right = right or input.steer > 0.18 and car.distance > turn
			left = left or input.steer < -0.10 and car.distance > turn
			exit = exit or right and absf(input.steer) < 0.05 and input.throttle > 0.7
			if car.distance >= track.track_length or absf(car.lateral) > 12:
				break
		print("Expert=", pace.expert, " max lateral=", max_lane, " peak=", maximum,
			" brake=", brake, " elapsed=", t / 60.0, " distance=", car.distance)
		_check(car.distance >= track.track_length and max_lane < Track.HALF, "clean full lap")
		_check(maximum > 65 and brake > 0.3 and right and left and exit, "accelerate, brake, turn, unwind")
		car.queue_free()
		await physics_frame
	print("F1 pace failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
