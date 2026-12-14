extends SceneTree

const Session = preload("res://f1/session.gd")
const Car = preload("res://f1/car.gd")

var session := Session.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(session)
	await physics_frame
	var early := []
	var late := []
	for start in [0, 150]:
		session.restart()
		var car := session.cars[0]
		_check(car.energy.charge == Car.Energy.INITIAL, "retry")
		car.reset_at(session.track.sample_transform(-350.0), -350)
		car.gear = 5
		car.linear_velocity = Vector3.FORWARD * 65.0
		for wheel in car.wheels:
			wheel.omega = 65.0 / Car.RADIUS
		session.timers[0].reset_sample(car.nose(), car.distance + Car.NOSE, 0.0)
		_touch("gas", 0, true)
		_touch("wing", 1, true)
		for frame in 300:
			if frame == start:
				_touch("boost", 2, true)
			if frame == start + 150:
				_touch("boost", 2, false)
			await physics_frame
			if frame in [149, 299]:
				var trace := early if start == 0 else late
				trace.append(car.speed)
				var text := session.hud.battery.text
				print(start, " @ ", frame, " speed ", car.speed, " charge ", car.energy.charge, " HUD ", text)
				_check(text.contains("%d%%" % roundi(car.energy.charge * 100)), "charge readout")
				_check(car.energy.wing_open and car.energy.deploying == (frame < start + 150 and frame >= start), "active controls")
		_touch("brake", 3, true)
		await physics_frame
		_check(not car.energy.wing_open and not car.energy.deploying, "braking")
		var remaining := car.energy.charge
		session.set_paused(true)
		await process_frame
		await process_frame
		session.set_paused(false)
		session.rescue()
		_check(car.energy.charge == remaining, "pause and rescue")
	_check(early[0] > late[0] and late[1] - late[0] > early[1] - early[0], "power timing")
	var turn := session.track.entries[0] + 20
	session.cars[0].reset_at(session.track.sample_transform(turn), turn)
	session.cars[0].linear_velocity = -session.cars[0].global_basis.z * 24.0
	_touch("wing", 1, true)
	await physics_frame
	_check(not session.cars[0].energy.wing_open, "corner wing")
	print("F1 deployment failures ", failures)
	quit(failures)


func _touch(action: String, finger: int, pressed: bool) -> void:
	var area: Rect2 = session.controls.areas[action]
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(area.get_center().x, area.position.y + 0.5)
	touch.index = finger
	touch.pressed = pressed
	session._input(touch)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
