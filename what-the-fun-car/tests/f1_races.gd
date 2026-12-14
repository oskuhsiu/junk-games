extends SceneTree

const Driver = preload("res://tests/f1_race_driver.gd")

var session := Driver.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	session.save_record = func(): pass
	root.add_child(session)
	for count in [1, 2, 3]:
		var club_time := INF
		for advanced in [false, true]:
			session.start_race(count, advanced)
			var provisional := []
			var widest := 0.0
			var missed := false
			for frame in 30000:
				await physics_frame
				for id in session.cars.size():
					widest = maxf(widest, absf(session.cars[id].lateral))
					missed = missed or session.timers[id].missed
				if frame % 1800 == 0:
					var positions := []
					for car in session.cars:
						positions.append(Vector3(car.distance, car.lateral, car.speed))
					print(count, " expert=", advanced, " t=", session.elapsed, " distance/lateral/speed ", positions)
				if session.race.done:
					break
				if provisional.is_empty() and is_finite(session.race.grace_left):
					provisional = session.race.order.duplicate()
			var results := session.race.results()
			print("grid ", count, " expert=", advanced, " max lateral=", widest, " missed=", missed,
				" rescues=", session.rescues, " provisional=", provisional, " final=", session.race.order)
			_check(session.race.done and session.screen == "final" and not provisional.is_empty(), "provisional to final")
			_check(widest < 18 and not missed and session.rescues == 0, "clean distance")
			for row in results:
				var laps := session.timers[row.id].laps
				print("result ", row, " laps ", laps)
				_check(not row.dnf and laps.size() == 3, "three laps")
				var total := 0.0
				for lap in laps:
					_check(lap.sectors.size() == 3 and absf(lap.sectors[0] + lap.sectors[1] + lap.sectors[2] - lap.time) < 0.0001, "sector sum")
					total += lap.time
				_check(absf(row.total - total - row.penalty) < 0.0001, "classified total")
			if advanced:
				_check(results[0].total < club_time, "Expert beats Club")
			else:
				club_time = results[0].total
	session.queue_free()
	await process_frame
	print("F1 six grids failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
