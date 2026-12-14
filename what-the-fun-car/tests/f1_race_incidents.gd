extends SceneTree

class Leader extends "res://f1/traffic.gd":
	func command(states: Array, delta: float) -> Dictionary:
		var state: Dictionary = states[id]
		if state.distance > pace.track.track_length - 390:
			return pace.command(state, 1.5, 26)
		return super.command(states, delta)


class Challenger extends "res://tests/f1_race_driver.gd":
	var give_back := false
	var passed := false
	var lane := -1.0

	func player_command(delta: float) -> Dictionary:
		if race and race.countdown == 0 and not snapshots[0].is_empty() and not waiting:
			var state := snapshots[0]
			if state.distance > track.track_length - 400:
				if race.return_position[0]:
					passed = true
				var yield_place := passed and give_back
				lane = move_toward(lane, -4.0 if yield_place else -10.6, delta * 3.5)
				return pace.command(state, lane, 16.0 if yield_place else 41.0)
		return super.player_command(delta)


var session := Challenger.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	session.save_record = func(): pass
	root.add_child(session)
	for scenario in ["keep", "return", "timeout"]:
		session.start_race(1, false, 1)
		session.give_back = scenario == "return"
		session.passed = false
		session.lane = -1.0
		session.traffic[1] = Leader.new(session.pace, 1)
		session.waiting = true
		var before := session.records.best_total()
		var provisional := []
		var order := []
		for frame in 16000:
			await physics_frame
			if session.elapsed > 2.1 and scenario != "timeout":
				session.waiting = false
			if session.race.done:
				break
			if order.is_empty() or order.back() != session.race.order[0]:
				order.append(session.race.order[0])
				print(scenario, " change ", order, " time ", session.elapsed, " s, player ", session.cars[0].distance, " m lateral ", session.cars[0].lateral)
			if is_finite(session.race.grace_left) and provisional.is_empty():
				provisional = session.race.order.duplicate()
				_check(session.race.results().all(func(row): return not row.dnf), "provisional")
			if session.cars[1].distance > 3700 and frame % 60 == 0 and scenario != "timeout":
				print(scenario, " ", session.cars[0].distance, " ", session.cars[0].lateral, " v ", session.cars[0].speed, " rival ", session.cars[1].distance, " owed ", session.race.return_position[0])
		var final := session.race.results()
		print(scenario, " provisional=", provisional, " final=", final, " best=", session.records.best_total())
		_check(session.race.done and session.screen == "final" and final[0].id == 1, "classification")
		_check(order.size() >= 2 and order[0] == 0 and order[1] == 1, "pass stopped player")
		match scenario:
			"keep":
				_check(provisional == [0, 1] and final[1].penalty == 5 and final[1].time < final[0].time, "penalty reversal")
			"return":
				_check(session.passed and provisional == [1, 0] and final[1].penalty == 0 and not final[1].dnf, "returned in time")
			"timeout":
				_check(provisional == [1, 0] and final[1].dnf and not is_finite(final[1].total), "timeout")
				_check(before > 0 and before == session.records.best_total(), "DNF excluded from record")
	session.waiting = false
	session.start_race(1, true)
	while session.timers[1].gate < 0:
		await physics_frame
	for id in 2:
		var car := session.cars[id]
		car.reset_at(session.track.sample_transform(730).translated_local(Vector3(-2 if id == 0 else 2, 0, 0)), 730)
		car.linear_velocity = -car.global_basis.z * 24
		for wheel in car.wheels:
			wheel.omega = 24 / car.RADIUS
		session.timers[id].reset_sample(car.nose(), 730 + car.NOSE, session.elapsed)
		session.traffic[id] = session.Traffic.new(session.pace, id)
	var separation := INF
	for frame in 270:
		await physics_frame
		separation = minf(separation, session.cars[1].lateral - session.cars[0].lateral)
	_check(separation > 2 and session.cars[0].distance > 800, "side by side corner")
	var legal := session.timers[0].distance
	var clock := session.elapsed
	session.request_rescue()
	await physics_frame
	_check(session.timers[0].distance < legal and session.elapsed > clock, "rescue")
	print("corner separation ", separation, " rescue from ", legal, " to ", session.timers[0].distance)
	session.set_paused(true)
	session.queue_free()
	OS.delay_msec(120)
	await process_frame
	await process_frame
	print("F1 incident failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
