extends SceneTree

const Driver = preload("res://tests/f1_race_driver.gd")
const Pit = preload("res://f1/pit_lane.gd")
const Records = preload("res://f1/records.gd")

var session := Driver.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("f1-six-laps")
	var path := storage.get_current_dir().path_join("record.cfg")
	session.save_record = session.record.save.bind(path)
	root.add_child(session)
	session.start_race(1, false)
	session.records.record_race(true, true, 333, 0, [])
	session.race_setup()
	session._toggle_length()
	_check(session.laps_required == 6, "race setup")
	for lap in [2, 4]:
		session.start_race(1, false, 6)
		_check(session.pit_button.visible and session.pits[0].stops == 0, "pit available")
		var selected := false
		var paused_once := false
		var entered := [false, false]
		var changed := [false, false]
		var exited := [false, false]
		var peak := 0.0
		for frame in 52000:
			await physics_frame
			if not selected and session.timers[0].laps.size() == lap - 1:
				session.cycle_pit()
				if lap == 2:
					session.cycle_pit()
				selected = true
			for id in 2:
				var stop := session.pits[id]
				var car := session.cars[id]
				var tyre := car.wheels[2].tyre
				if stop.active and not entered[id]:
					print("box ", id, " lap ", session.timers[id].laps.size() + 1, " wear ", tyre.wear, " grip ", tyre.grip(), " request ", stop.compound)
					entered[id] = true
				if stop.active:
					var at := Pit.offset(car.distance, session.track.track_length)
					if at >= Pit.LIMIT_IN and at < Pit.LIMIT_OUT:
						peak = maxf(peak, car.speed)
					if stop.waiting > 0 and stop.waiting < 1 and not paused_once:
						var saved := stop.waiting
						session.set_paused(true)
						await process_frame
						await process_frame
						_check(saved == stop.waiting and not stop.serviced, "paused service")
						session.set_paused(false)
						paused_once = true
					if stop.serviced and not changed[id]:
						_check(tyre.compound == stop.compound and tyre.wear < 0.0001, "new tyres")
						changed[id] = true
				elif entered[id] and not exited[id]:
					exited[id] = true
					print("merge ", id, " gap metres ", session.cars[1 - id].distance - car.distance, " grip ", tyre.grip(), " wear ", tyre.wear)
			if frame % 6000 == 0:
				print("lap ", lap, " t ", session.elapsed, " progress ", session.cars.map(func(c): return c.distance))
			if session.race.done:
				break
		var results := session.race.results()
		print("strategy lap ", lap, " results ", results, " peak ", peak, " rescues ", session.rescues)
		for timer in session.timers:
			print("laps ", timer.laps.map(func(l): return l.time))
		_check(peak <= Pit.LIMIT and changed == [true, true] and exited == [true, true], "completed limited stops")
		_check(session.race.done and results.all(func(r): return r.lap == 6 and not r.dnf), "all classified")
		_check(paused_once and session.rescues == 0, "no stalls")
		var timer := session.timers[0]
		_check(timer.laps.size() == 6, "player laps")
	var disk := ConfigFile.new()
	_check(disk.load(path) == OK, "reload")
	var six := Records.new(disk, session.save_record, true, 6, 1, "Club", Records.ENDURANCE_RULES)
	var short := Records.new(disk, session.save_record, true, 3, 1, "Club")
	print("stored ", disk.get_sections(), " short ", short.best_total(), " long ", six.best_total())
	_check(six.best_total() > 0 and short.best_total() == 333, "versioned records")
	session.restart()
	_check(session.pits[0].stops == 0 and session.race.countdown > 0 and session.cars[0].wheels[0].tyre.wear == 0.0, "restart")
	session.sound.stop()
	session.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("F1 long race failures ", failures)
	quit(failures)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
