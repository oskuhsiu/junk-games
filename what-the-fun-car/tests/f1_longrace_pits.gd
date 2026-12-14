extends SceneTree

const Driver = preload("res://tests/f1_race_driver.gd")
const Pit = preload("res://f1/pit_lane.gd")

var session := Driver.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	session.save_record = func(): pass
	root.add_child(session)
	session.start_race(1, true, 6)
	while session.race.countdown > 0:
		await physics_frame
	for id in 2:
		var at := -410.0 - 12.0 * id
		var car := session.cars[id]
		car.reset_at(session.track.sample_transform(at), at)
		car.linear_velocity = Vector3.FORWARD * 36.0
		car.gear = 2
		for wheel in car.wheels:
			wheel.omega = 36.0 / car.RADIUS
		car.fit_tyres("medium", 92, 0.35)
		session.timers[id].reset_sample(car.nose(), at + car.NOSE, session.elapsed)
		session.pits[id].compound = "hard"
	var concurrent := 0
	var gap := INF
	var peak := 0.0
	var services := [0.0, 0.0]
	for frame in 4600:
		await physics_frame
		for id in 2:
			var car := session.cars[id]
			var stop := session.pits[id]
			if car.distance >= Pit.LIMIT_IN and car.distance < Pit.LIMIT_OUT:
				peak = maxf(peak, car.speed)
			if stop.active and stop.waiting < stop.SERVICE and not stop.serviced:
				services[id] += car.STEP
				_check(car.wheels[0].tyre.compound == "medium" and car.wheels[0].tyre.wear >= 0.35, "tyre retained until service")
		if session.pits[0].active and session.pits[1].active:
			concurrent += 1
			var a := session.cars[0]
			var b := session.cars[1]
			gap = minf(gap, a.global_position.distance_to(b.global_position))
			_check(absf(a.lateral - b.lateral) >= 2 or absf(a.distance - b.distance) >= 5.5, "car overlap")
		if session.cars[0].distance > Pit.EXIT and session.cars[1].distance > Pit.EXIT:
			break
	print("both active ticks ", concurrent, " nearest centers ", gap, " peak ", peak, " service ", services,
		" stops ", session.pits.map(func(stop): return stop.stops), " exit ", session.cars.map(func(c): return c.distance))
	_check(peak <= Pit.LIMIT and concurrent > 1000 and session.rescues == 0, "shared limiter")
	for id in 2:
		var car := session.cars[id]
		_check(absf(services[id] - 2.8) < 0.04 and session.pits[id].stops == 1 and car.distance >= Pit.EXIT, "complete service")
		_check(car.wheels[0].tyre.compound == "hard" and car.wheels[0].tyre.wear < 0.03, "fresh hard set")
	while session.timers[0].laps.is_empty() and session.elapsed < 190:
		await physics_frame
	_check(session.race.penalty == [0.0, 0.0], "legal changes in pit lane")
	var lap := session.timers[0].laps.size()
	session.race.penalty[0] = 5.0
	var tyre := session.cars[0].wheels[0].tyre
	var before := Vector2(tyre.temperature, tyre.wear)
	var at := session.timers[0].distance
	session.rescue()
	print("rescue lap ", lap, " penalty ", session.race.penalty[0], " before ", before, " after ", Vector2(tyre.temperature, tyre.wear))
	_check(session.cars[0].wheels[0].tyre == tyre and before == Vector2(tyre.temperature, tyre.wear), "rescue tyre state")
	_check(lap > 0 and session.timers[0].laps.size() == lap and session.race.penalty[0] == 5.0 and session.timers[0].distance < at, "rescue progress")
	session.sound.stop()
	session.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("F1 concurrent stop failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
