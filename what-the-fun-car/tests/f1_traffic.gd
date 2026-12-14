extends "res://tests/f1_car_circuit.gd"

const Traffic = preload("res://f1/traffic.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(track)
	var club_time := INF
	for advanced in [false, true]:
		var planner := Pace.new(track, advanced)
		var traffic := Traffic.new(planner, 0)
		var car := _spawn(-10, -3, 0)
		var elapsed := 0.0
		var worst := 0.0
		while car.distance < 3 * track.track_length and elapsed < 420:
			car.drive(traffic.command([planner.snapshot(car)], Car.STEP))
			await physics_frame
			elapsed += Car.STEP
			worst = maxf(worst, absf(car.lateral))
			if traffic.rescue:
				break
		print("Expert=", advanced, " seconds=", elapsed, " distance=", car.distance, " max lateral=", worst)
		_check(worst < 7.0 and car.distance >= 3 * track.track_length, "solo three laps")
		if advanced:
			_check(elapsed < club_time, "Expert faster")
		else:
			club_time = elapsed
		car.queue_free()
		await physics_frame
	var pace := Pace.new(track, true)
	for speed: float in [10, 0]:
		var car := _spawn(0, 0, 35)
		var other := _spawn(85, 0, speed)
		var driver := Traffic.new(pace, 0)
		var clearance := INF
		for frame in 300:
			var states := [pace.snapshot(car), pace.snapshot(other)]
			car.drive(driver.command(states, Car.STEP))
			var lead := pace.command(states[1], 0, speed)
			if speed == 0.0:
				lead.throttle = 0.0
				lead.brake = 1.0
			other.drive(lead)
			await physics_frame
			if absf(other.distance - car.distance) < 5.5:
				clearance = minf(clearance, absf(other.lateral - car.lateral))
		print("pass ", speed, " gap ", car.distance - other.distance, " clearance ", clearance)
		_check(car.distance > other.distance and clearance > Car.WIDTH and is_finite(clearance), "clear pass")
		car.queue_free()
		other.queue_free()
		await physics_frame
	for scenario in [Vector3(30, 70, 300), Vector3(80, 350, 600)]:
		var blocked_car := _spawn(0, 0, scenario.x)
		var follower := Traffic.new(pace, 0)
		var queue := [_spawn(scenario.y, 0, 0), _spawn(scenario.y, -3.2, 0), _spawn(scenario.y, 3.2, 0)]
		for frame in int(scenario.z):
			var states := [pace.snapshot(blocked_car)]
			for stopped: Car in queue:
				states.append(pace.snapshot(stopped))
				stopped.drive({"steer": 0.0, "throttle": 0.0, "brake": 1.0, "automatic": true, "reverse": false, "shift": 0, "boost": false, "wing": false})
			blocked_car.drive(follower.command(states, Car.STEP))
			_check(queue[0].speed < 0.01 and blocked_car.distance < scenario.y - 5.5, "no impact while stopping")
			await physics_frame
		print("blocked speed ", blocked_car.speed, " gap ", scenario.y - blocked_car.distance)
		_check(blocked_car.speed < 1.0 and blocked_car.distance < scenario.y - 5.5, "stop behind full-width obstruction")
		for stopped: Car in queue:
			stopped.queue_free()
		blocked_car.queue_free()
		await physics_frame
	var a := _spawn(730, -2, 24)
	var b := _spawn(730, 2, 24)
	var left := Traffic.new(pace, 0)
	var right := Traffic.new(pace, 1)
	var space := INF
	for frame in 270:
		var states := [pace.snapshot(a), pace.snapshot(b)]
		a.drive(left.command(states, Car.STEP))
		b.drive(right.command(states, Car.STEP))
		await physics_frame
		space = minf(space, b.lateral - a.lateral)
	print("corner separation ", space, " distances ", a.distance, " ", b.distance)
	_check(space >= Car.WIDTH and a.distance > 800 and b.distance > 800, "corner overlap")
	var sample := pace.snapshot(a)
	var obstacle := pace.snapshot(b)
	sample.merge({"speed": 30.0, "distance": 0.0, "lateral": 0.0}, true)
	obstacle.merge({"speed": 0.0, "distance": 10.0, "lateral": 0.0}, true)
	var blocked := [sample, obstacle]
	for lane in [-3.2, 3.2]:
		var neighbour := obstacle.duplicate()
		neighbour.lateral = lane
		blocked.append(neighbour)
	_check(left.command(blocked, Car.STEP).brake > 0.3, "blocked")
	_check(left.command([sample, {}], Car.STEP).brake < 0.01, "finished excluded")
	sample.lateral = 10
	sample.speed = 0
	obstacle.speed = 40
	obstacle.distance = -30
	_check(left.command([sample, obstacle], Car.STEP).brake > 0.5, "wait to merge")
	_check(left.command([sample, {}], Car.STEP).throttle > 0, "merge on clear")
	for frame in 220:
		left.command([sample, {}], Car.STEP)
	_check(left.rescue, "stalled")
	a.reset_at(track.sample_transform(0), 0)
	b.reset_at(track.sample_transform(7), 7)
	a.linear_velocity = Vector3.FORWARD * 15
	for frame in 15:
		await physics_frame
	_check(b.speed > 1, "Jolt car contact")
	print("F1 traffic failures ", failures)
	quit(failures)
