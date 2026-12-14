extends "res://tests/f1_car_circuit.gd"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(track)
	var turns := []
	for state in [Vector2(35, 0), Vector2(90, 0), Vector2(150, 0), Vector2(90, 1)]:
		var car := _spawn(0, 0, 28)
		car.fit_tyres("medium", state.x, state.y)
		for frame in 45:
			car.drive({"throttle": 0.0, "brake": 0.0, "steer": 0.42, "automatic": true, "shift": 0, "reverse": false, "boost": false, "wing": false})
			await physics_frame
		turns.append(car.global_position.x)
		car.queue_free()
		await physics_frame
	print("cold/warm/hot/worn corner displacement (m) ", turns)
	_check(turns[1] > maxf(turns[0], maxf(turns[2], turns[3])), "working range")
	var heating := []
	var loss := []
	for compound in ["soft", "medium", "hard"]:
		var tyre := Car.Tyre.new(compound, 35, 0)
		for frame in 3600:
			tyre.roll(Car.STEP, 2800, 45, 3500)
		heating.append(tyre.temperature)
		loss.append(tyre.wear)
	print("soft/medium/hard after 60s °C ", heating, " wear ", loss)
	_check(heating[0] > heating[1] and heating[1] > heating[2], "warm-up")
	_check(loss[0] > loss[1] and loss[1] > loss[2], "wear")
	var temperatures := []
	var erosion := []
	for action in ["coast", "spin", "lock"]:
		var car := _spawn(0, 0, 22)
		for frame in 45:
			car.drive({"throttle": 1.0 if action == "spin" else 0.0, "brake": 1.0 if action == "lock" else 0.0,
				"steer": 0.35 if action == "spin" else 0.0, "automatic": true, "shift": 0, "reverse": false, "boost": false, "wing": false})
			await physics_frame
		var tyre := car.wheels[2 if action == "spin" else 0].tyre
		temperatures.append(tyre.temperature)
		erosion.append(tyre.wear)
		paused = true
		await process_frame
		paused = false
		car.reset_at(track.grid(0), -10)
		_check(tyre.temperature == temperatures[-1] and tyre.wear == erosion[-1] and car.wheels[2 if action == "spin" else 0].tyre == tyre, "pause and rescue")
		car.fit_tyres("hard", 65.0)
		_check(car.wheels.all(func(w: Car.Wheel) -> bool: return w.tyre.temperature == 65 and w.tyre.wear == 0 and w.tyre.compound == "hard"), "restart")
		car.queue_free()
		await physics_frame
	print("coast/spin/lock °C ", temperatures, " wear ", erosion)
	_check(minf(temperatures[1], temperatures[2]) > temperatures[0] and minf(erosion[1], erosion[2]) > erosion[0], "slip energy")
	print("F1 tyre failures ", failures)
	quit(failures)
