extends SceneTree

const Car = preload("res://f1/car.gd")

class FlatRoad:
	var hole := false

	func surface(point: Vector3, _previous: float) -> Dictionary:
		var height := -1.0 if hole and point.x < 0 and point.z < 0 else 0.0
		return {"normal": Vector3.UP, "material": "asphalt", "grip": 1.0, "height": height,
			"distance": -point.z, "lateral": point.x}


var car := Car.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(car)
	car.track = FlatRoad.new()
	car.energy.enabled = false
	_start(0.0)
	for frame in 60:
		_drive(0, 1, 1)
		await physics_frame
	_check(car.global_basis.is_equal_approx(Basis.IDENTITY) and car.speed == 0.0, "steering at rest")
	car.track.hole = true
	_drive(0, 0, 0)
	_check(car.wheels[0].force == Vector3.ZERO and car.wheels[1].load > 0.0, "one wheel airborne")
	car.track.hole = false
	await physics_frame
	_start(30.0)
	car.gear = 2
	car.wheels[2].omega = 32.0 / Car.RADIUS
	car.wheels[3].omega = 32.0 / Car.RADIUS
	_drive(0, 0, 0, -1)
	_check(car.gear == 2, "reject over-rev from actual rear shaft")
	await physics_frame
	_start(0.0)
	car.linear_velocity = Vector3.RIGHT * 7
	_drive(0, 0, 0, 0, true)
	_check(car.gear == 1, "reject reverse in a lateral slide")
	await physics_frame
	for request in [1, -1]:
		_start(25.0)
		car.gear = 1 if request == 1 else 2
		_drive(0, 0, 0, request)
		_check(car.gear == (2 if request == 1 else 1), "manual shift")
		await physics_frame
	var tops := []
	var cornering := []
	for setting in [1.0, 0.0]:
		car.wing_setting = setting
		_start(0.0)
		var gears := {}
		for frame in 1800:
			_drive(1, 0, 0)
			await physics_frame
			if not gears.has(car.gear):
				gears[car.gear] = snappedf(frame / 60.0, 0.01)
		print("gear arrival (s) ", gears)
		_check(gears.size() == 8 and car.speed > 312 / 3.6, "eight gears at speed")
		tops.append(car.speed)
		_drive(0, 0, 0, -1)
		await physics_frame
		_check(car.gear == 8, "over-rev rejection")
		_start(75.0)
		for frame in 30:
			_drive(0, 0, 0.15)
			await physics_frame
		cornering.append(car.wheels[0].force.dot(car.global_basis.x))
	print("high/low wing top speeds (m/s) ", tops, " high-speed outside front lateral force (N) ", cornering)
	_check(tops[1] > tops[0] and cornering[0] > cornering[1], "wing trade-off")
	car.wing_setting = 1.0
	for hard in [true, false]:
		_start(312 / 3.6)
		var peak := 0.0
		var lock := 0
		var t := 0
		var gears := {}
		while car.speed > 115 / 3.6 and t < 600:
			var v := car.speed
			var pressure := (0.353 + 0.000071 * v * v) * minf(1.0, (t + 5) / 10.0)
			_drive(0, 1.0 if hard else pressure, 0)
			await physics_frame
			gears[car.gear] = true
			peak = maxf(peak, (v - car.speed) * 60)
			if car.wheels.any(func(w: Car.Wheel) -> bool: return w.slip < -0.8):
				lock += 1
			t += 1
		print("312-115 hard=", hard, " ", -car.global_position.z, "m ", t / 60.0, "s ", peak, "m/s² lock frames ", lock)
		_check(t < 600 and (lock > 0) == hard, "brake release prevents lock")
		var stopped: Vector3
		for frame in 300:
			_drive(0, 1, 0)
			await physics_frame
			gears[car.gear] = true
			if frame == 240:
				stopped = car.global_position
		_check(gears.size() == 8 and stopped.distance_to(car.global_position) < 0.001 and absf(car.speed) < 0.001, "downshifts and stable stop")
		_drive(0, 0, 0, 0, true)
		await physics_frame
		for frame in 30:
			_drive(0.5, 0, 0)
			await physics_frame
		_check(car.speed < -0.5 and car.gear == -1, "reverse")
	var differences := []
	for sudden in [true, false, true]:
		_start(16.0)
		for frame in 60:
			_drive(1.0 if sudden else frame / 90.0, 0, 0.4)
			await physics_frame
		differences.append(absf(car.wheels[2].omega - car.wheels[3].omega))
	print("abrupt/progressive/replay rear speed differences (rad/s) ", differences)
	_check(differences[0] > differences[1] and is_equal_approx(differences[0], differences[2]), "repeatable acceleration")
	print("F1 car failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func _start(speed: float) -> void:
	car.reset_at(Transform3D.IDENTITY, 0.0)
	car.fit_tyres()
	car.linear_velocity = Vector3.FORWARD * speed
	for wheel in car.wheels:
		wheel.omega = speed / Car.RADIUS
	while speed > Car.GEARS[car.gear]:
		car.gear += 1


func _drive(throttle: float, brake: float, steer: float, shift := 0, reverse := false) -> void:
	car.drive({"steer": steer, "throttle": throttle, "brake": brake,
		"automatic": shift == 0, "shift": shift, "reverse": reverse, "boost": false, "wing": false})
