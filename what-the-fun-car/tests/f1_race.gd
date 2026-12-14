extends SceneTree

const Race = preload("res://f1/race.gd")

var failures := 0


func _initialize() -> void:
	var race := Race.new(3)
	var sequence := []
	for i in 209:
		_check(not race.tick(1.0 / 60.0) and race.elapsed == 0, "hold despite preloaded controls")
		if not sequence.has(race.lights):
			sequence.append(race.lights)
	race.paused = true
	_check(not race.tick(20) and race.lights == 5 and race.elapsed == 0, "paused grid")
	race.paused = false
	_check(sequence == [0, 1, 2, 3, 4, 5] and race.tick(1.0 / 60) and race.lights == 0 and race.elapsed > 0, "lights out")
	race.tick(12)
	race.update([_state(0, 60, false, 0, 1, 10), _state(1, 50, false, 0, 1, 10.5),
		_state(2, 55, false, 0, 1, 11), _state(3, 70)])
	_check(race.order == [0, 2, 1, 3] and race.gap(1, 0) == 0.5, "gate before distance and gap")
	race.update([_state(1, 75, true, 0, 1)])
	race.update([_state(1, 75, false, 0, 1)])
	_check(race.return_position[1], "two places owed")
	race.paused = true
	race.tick(99)
	race.update([_state(1, 10, false, 0, 1)])
	_check(race.return_position[1] and race.elapsed < 13, "paused return")
	race.paused = false
	for frame in 600:
		race.tick(1.0 / 60)
		if frame < 599:
			race.update([])
	race.update([_state(1, 50, false, 0, 1)])
	_check(not race.return_position[1] and race.penalty[1] == 0, "on-time return")
	race.update([_state(1, 75, true, 0, 1)])
	race.update([_state(1, 75, false, 0, 1)])
	race.tick(10.01)
	race.update([_state(1, 75, false, 0, 1)])
	race.update([_state(1, 75, false, 0, 1)])
	_check(race.penalty[1] == 5 and not race.return_position[1], "one sanction per outing")
	race.tick(268)
	race.update([_state(1, 12000, false, 3, 0, 300)])
	_check(not race.done and race.finished(1) and not race.results()[1].dnf, "provisional")
	race.paused = true
	var remaining := race.grace_left
	race.tick(200)
	_check(remaining == race.grace_left, "paused grace")
	race.paused = false
	race.tick(5)
	race.update([_state(0, 12000, false, 3, 0, 305)])
	race.tick(100)
	race.update([])
	_check(race.done and race.order == [1, 0, 2, 3] and race.results()[2].dnf, "raw time tie-break and ordered DNF")
	for player_first in [true, false]:
		race = Race.new(1)
		race.tick(3.5)
		race.tick(290)
		race.update([_state(0, 11980, false, 2, 9), _state(1, 11990, false, 2, 9)])
		race.tick(7)
		if player_first:
			race.update([_state(0, 12000, true, 3, 0, 300)])
			_check(race.penalty[0] == 5 and not race.done, "finish before return")
			race.tick(1)
			race.update([_state(1, 12000, false, 3, 0, 301)])
			_check(race.done and race.order == [1, 0], "adjusted winner")
		else:
			race.update([_state(1, 12000, false, 3, 0, 300)])
			race.tick(90)
			race.update([_state(0, 12000, false, 3, 0, 390.001)])
			_check(race.done and race.results()[1].dnf, "player timeout")
	print("F1 race failures ", failures)
	quit(failures)


func _state(id: int, metres: float, outside := false, lap := 0, gate := 0, time := -1.0) -> Dictionary:
	var events := []
	if time >= 0.0:
		events.append({"id": id, "lap": lap, "gate": gate, "time": time, "valid": not outside})
	return {"id": id, "lap": lap, "gate": gate, "distance": metres,
		"outside": outside, "valid": not outside, "events": events}


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
