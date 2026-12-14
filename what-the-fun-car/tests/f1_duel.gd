extends SceneTree

const Energy = preload("res://f1/energy.gd")
const Records = preload("res://f1/records.gd")

class Pursuer extends "res://tests/f1_race_driver.gd":
	var begin := -350.0

	func player_command(delta: float) -> Dictionary:
		var input := super.player_command(delta)
		if race and race.countdown == 0.0 and not snapshots[0].is_empty():
			var state := snapshots[0]
			if state.distance < 500:
				input.boost = state.distance > begin and state.distance < begin + 300
				input.wing = true
		return input


var session := Pursuer.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("f1-duel")
	var path := storage.get_current_dir().path_join("record.cfg")
	session.save_record = session.record.save.bind(path)
	root.add_child(session)
	session.race_setup()
	session._toggle_energy()
	var comparisons := []
	for begin in [-350, -40]:
		session.begin = begin
		session.start_race(1, true, 1)
		var defended := 0
		var follow := 0
		var samples := []
		while session.race.countdown > 0:
			await physics_frame
		for id in 2:
			var at := -500.0 + 15.0 * id
			var car := session.cars[id]
			car.reset_at(session.track.sample_transform(at), at)
			car.linear_velocity = -car.global_basis.z * 29
			for wheel in car.wheels:
				wheel.omega = 29 / car.RADIUS
			car.gear = 2
			car.energy.charge = Energy.INITIAL
			session.timers[id].reset_sample(car.nose(), at + car.NOSE, session.elapsed)
			session.traffic[id] = session.Traffic.new(session.pace, id)
		var finish := {}
		for frame in 15000:
			await physics_frame
			var player := session.cars[0]
			var rival := session.cars[1]
			if session.traffic[1].defending and rival.energy.deploying:
				defended += 1
			if session.traffic[1].action == "follow":
				follow += 1
				_check(not rival.energy.deploying, "save charge following")
			if samples.size() < 2 and player.distance > [-40, 300][samples.size()]:
				samples.append(Vector3(player.speed, player.energy.charge, rival.distance - player.distance))
			for id in 2:
				var energy := session.cars[id].energy
				if session.race.finished(id):
					if not finish.has(id):
						finish[id] = energy.charge
					_check(energy.charge == finish[id], "finished charge frozen")
			if session.race.done:
				break
		print("deployment ", begin, " speed/charge/gap ", samples, " defense ticks ", defended, " follow ticks ", follow)
		print("classification ", session.race.results())
		comparisons.append(samples)
		_check(defended > 0 and finish.size() == 2, "defense and finishes")
		for car in session.cars:
			var energy := car.energy
			print("used ", energy.deployed, " recovered ", energy.recovered, " remaining ", energy.charge)
			_check(energy.deployed > 0 and energy.recovered > 0, "per-lap energy")
			_check(absf(Energy.INITIAL + (energy.recovered - energy.deployed) / Energy.CAPACITY - energy.charge) < 0.00001, "energy conservation")
	_check(comparisons[0][0].y < comparisons[1][0].y and comparisons[0][0].x != comparisons[1][0].x, "different deployment")
	var disk := ConfigFile.new()
	_check(disk.load(path) == OK, "read back")
	var saved := Records.new(disk, session.save_record, true, 1, 1, "Expert", Records.ENERGY_RULES)
	print("disk ", disk.get_sections(), " best ", saved.best_total(), " live ", session.records.best_total())
	_check(saved.best_total() > 0 and absf(saved.best_total() - session.records.best_total()) < 0.0001, "energy rule")
	_check(Records.new(disk, session.save_record, true, 1, 1, "Expert").best_total() == 0, "standard isolated")
	session.restart()
	for car in session.cars:
		_check(car.energy.charge == Energy.INITIAL, "restart")
	var following := 0
	for frame in 900:
		await physics_frame
		if session.traffic[1].action == "follow":
			following += 1
			_check(not session.cars[1].energy.deploying, "no following boost")
	print("following ticks ", following)
	_check(following > 0, "observed following")
	session.set_paused(true)
	var before := session.cars.map(func(c): return c.energy.charge)
	await process_frame
	session.set_paused(false)
	for id in 2:
		session.rescue(id)
		_check(session.cars[id].energy.charge == before[id], "rescue")
	session.energy_mode = false
	session.start_race(1, true)
	_check(session.race.laps == 3 and not session.cars[0].energy.enabled and not session.cars[1].energy.enabled, "standard three laps")
	session.sound.stop()
	session.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("F1 duel failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
