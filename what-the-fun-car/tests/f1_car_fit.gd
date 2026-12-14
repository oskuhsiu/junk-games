extends "res://tests/f1_car_circuit.gd"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(track)
	var car := _spawn(-410, 0, 31)
	var target := 312 / 3.6
	var samples := {}
	for frame in 1320:
		var before := car.speed
		_drive(car, 1, 0, 0)
		await physics_frame
		for velocity in [40, 60, 80]:
			if before <= velocity and car.speed > velocity and not samples.has(velocity):
				samples[velocity] = snappedf((car.speed - before) / Car.STEP, 0.01)
		if car.speed >= target:
			break
	print("straight at ", car.distance, " m speed ", car.speed, " m/s acceleration ", samples)
	_check(car.speed >= target and car.distance < track.entries[0] - 175, "reach speed before braking zone")
	var start := car.global_position
	var peak := 0.0
	var seconds := 0.0
	var locks := 0
	while car.speed > 115 / 3.6 and seconds < 5:
		var before := car.speed
		_drive(car, 0, 0.353 + 0.000071 * before * before, 0)
		await physics_frame
		peak = maxf(peak, (before - car.speed) / Car.STEP)
		if car.wheels.any(func(w: Car.Wheel) -> bool: return w.slip < -0.8):
			locks += 1
		seconds += Car.STEP
	var distance := start.distance_to(car.global_position)
	print("312-115 ", distance, " m ", seconds, " s peak ", peak, " m/s² lock ticks ", locks)
	_check(distance >= 140 and distance <= 175 and seconds >= 2.6 and seconds <= 3.3 and locks == 0, "warm dry release")
	car.queue_free()
	await physics_frame
	var trajectories := []
	for mode in ["full", "trail", "release"]:
		car = _spawn(track.entries[0] - 15, 0, 33)
		var path := PackedVector2Array()
		for frame in 84:
			var pressure := 1.0
			if mode == "trail":
				pressure = 0.32 * maxf(0, 1 - frame / 78.0)
			if mode == "release":
				pressure = 0.32 * maxf(0, 1 - frame / 30.0)
			_drive(car, 0, pressure, 0.20 if frame >= 24 else 0.0)
			await physics_frame
			if frame % 21 == 20:
				path.append(Vector2(car.distance, car.lateral))
		print(mode, " (m, lateral m) ", path)
		trajectories.append(path[-1])
		car.queue_free()
		await physics_frame
	_check(trajectories[0].y < minf(trajectories[1].y, trajectories[2].y), "sustained lock pushes wider")
	_check(trajectories[0].x < trajectories[1].x and trajectories[1].x < trajectories[2].x, "distance through turn")
	var slips := []
	for sudden in [true, false]:
		car = _spawn(track.entries[1] + 10, 0, 16)
		var spin := 0.0
		for frame in 60:
			_drive(car, 1.0 if sudden else frame / 90.0, 0, 0.4)
			await physics_frame
			spin = maxf(spin, maxf(car.wheels[2].slip, car.wheels[3].slip))
		slips.append(spin)
		car.queue_free()
		await physics_frame
	print("rear slip abrupt/gradual ", slips)
	_check(slips[0] > slips[1], "power oversteer")
	var pace := Pace.new(track, true)
	car = _spawn(track.entries[1] - 50, 0, 24)
	var worst := 0.0
	for frame in 780:
		car.drive(pace.command(pace.snapshot(car)))
		await physics_frame
		worst = maxf(worst, absf(car.lateral))
		if car.distance > track.entries[2] + 90:
			break
	print("hairpin exit ", car.distance, " max lateral ", worst)
	_check(car.distance > track.entries[2] + 90 and worst < Track.HALF, "hairpin")
	car.queue_free()
	await physics_frame
	car = _spawn(450, 6.9, 19)
	var rise := 0.0
	var gap := INF
	for frame in 60:
		_drive(car, 0.1, 0, 0.11 if frame < 30 else -0.11)
		await physics_frame
		if car.wheels[1].material == "kerb" and car.wheels[0].material == "asphalt":
			rise = maxf(rise, car.global_position.y - Car.HEIGHT)
		for wheel in car.wheels:
			gap = minf(gap, car.global_position.y - 0.2 - wheel.contact.y)
	print("kerb rise ", rise, " m chassis gap ", gap, " m")
	_check(rise > 0.005 and gap > 0, "kerb")
	print("F1 vehicle fit failures ", failures)
	quit(failures)


func _drive(car: Car, throttle: float, brake: float, steer: float) -> void:
	car.drive({"throttle": throttle, "brake": brake, "steer": steer, "automatic": true,
		"shift": 0, "reverse": false, "boost": false, "wing": false})
