extends "res://tests/f1_car_circuit.gd"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(track)
	var early := []
	var late := []
	for start in [0, 150]:
		var car := _spawn(-350, 0, 65)
		for frame in 300:
			car.drive(_command(1.0, 0.0, frame >= start and frame < start + 150, false))
			await physics_frame
			if frame in [149, 299]:
				var trace := early if start == 0 else late
				trace.append(car.speed)
				print("boost at ", start, " frame ", frame, " speed ", car.speed, " remaining ", car.energy.charge)
		_check(car.energy.charge < Car.Energy.INITIAL and car.energy.deployed > 0, "deployment")
		car.queue_free()
		await physics_frame
	_check(early[0] > late[0] and late[1] - late[0] > early[1] - early[0], "deployment timing")
	var speeds := []
	var loads := []
	for open in [false, true]:
		var car := _spawn(0, 0, 80)
		for frame in 120:
			car.drive(_command(0.3, 0, false, open))
			await physics_frame
		speeds.append(car.speed)
		loads.append(car.wheels[0].load + car.wheels[2].load)
		car.queue_free()
		await physics_frame
	print("closed/open speed ", speeds, " half-car load ", loads)
	_check(speeds[0] < speeds[1] and loads[0] > loads[1], "aero trade-off")
	var test := _spawn(0, 0, 60)
	test.energy.charge = 0.00005
	for frame in 10:
		test.drive(_command(1.0, 0, true, false))
		await physics_frame
	_check(test.energy.charge == 0 and not test.energy.deploying, "depleted")
	for pressure in [0.0, 0.45, 1.0]:
		var start := test.energy.charge
		for frame in 30:
			test.drive(_command(0, pressure, false, true))
			await physics_frame
			for wheel in test.wheels:
				_check(wheel.force.slide(wheel.normal).length() <= wheel.load * 1.30 * wheel.tyre.grip() + 0.1, "combined traction")
		print("pressure ", pressure, " recovered ", test.energy.charge - start)
		if pressure < 1.0:
			_check(test.energy.charge > start, "harvest")
	test.energy.charge = 0.99999
	for frame in 60:
		test.drive(_command(0, 0.2, false, false))
		await physics_frame
	_check(test.energy.charge == 1.0, "capacity")
	print("F1 energy failures ", failures)
	quit(failures)


func _command(throttle: float, brake: float, boost: bool, wing: bool) -> Dictionary:
	return {"steer": 0, "throttle": throttle, "brake": brake, "automatic": true,
		"shift": 0, "reverse": false, "boost": boost, "wing": wing}
