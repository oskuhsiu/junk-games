extends SceneTree

const Records = preload("res://f1/records.gd")

var failures := 0


func _initialize() -> void:
	var storage := DirAccess.create_temp("f1-records")
	var path := storage.get_current_dir().path_join("record.cfg")
	var record := ConfigFile.new()
	record.set_value("driving", "steering_sensitivity", 110)
	record.set_value("circuit_01", "best_lap_seconds", 94.5)
	_check(record.save(path) == OK, "seed records")
	record.clear()
	_check(record.load(path) == OK, "load existing records")
	var save := record.save.bind(path)
	var practice := Records.new(record, save, true)
	var fast := {"time": 81.5, "sectors": PackedFloat64Array([21.5, 30, 30]), "valid": true}
	var slow := {"time": 85.0, "sectors": PackedFloat64Array([20, 33, 32]), "valid": true}
	var cut := {"time": 78.0, "sectors": PackedFloat64Array([20, 28, 30]), "valid": false}
	_check(practice.record_practice(slow) and practice.record_practice(fast), "practice improves")
	var disk := ConfigFile.new()
	_check(disk.load(path) == OK, "immediate save")
	var restarted := Records.new(disk, disk.save.bind(path), true)
	_check(restarted.best_lap() == fast.time and restarted.sectors() == fast.sectors, "same-lap sectors")
	_check(not restarted.record_practice(cut) and not restarted.record_practice(slow), "invalid and slower laps")
	_check(Records.new(disk, disk.save.bind(path), false).best_lap() == 0.0, "manual practice isolated")
	var race := Records.new(disk, disk.save.bind(path), true, 3, 2, "Club")
	_check(race.best_lap() == 0.0, "race isolated from practice")
	_check(race.record_race(true, true, 248.0, 5.0, [slow, cut, slow]), "final race")
	_check(race.best_total() == 253.0 and race.best_lap() == slow.time, "penalty and invalid lap")
	_check(not race.record_race(false, true, 244.5, 0.0, [fast, fast, fast]), "provisional")
	_check(not race.record_race(true, false, 81.5, 0.0, [fast]), "DNF")
	_check(race.best_total() == 253.0 and race.best_lap() == slow.time, "unfinished results ignored")
	_check(race.record_race(true, true, 251.5, 5.0, [slow, fast, slow]), "faster lap despite slower adjusted total")
	record.clear()
	_check(record.load(path) == OK, "reload race")
	var saved := Records.new(record, save, true, 3, 2, "Club")
	_check(saved.best_total() == 253.0 and saved.best_lap() == fast.time, "independent race records")
	for other in [
		Records.new(record, save, true, 3, 2, "Expert"),
		Records.new(record, save, true, 3, 1, "Club"),
		Records.new(record, save, true, 4, 2, "Club"),
		Records.new(record, save, false, 3, 2, "Club")
	]:
		_check(other.best_total() == 0.0 and other.best_lap() == 0.0, "race group isolated")
	_check(practice.best_lap() == fast.time and practice.sectors() == fast.sectors, "practice retained")
	_check(record.get_value("driving", "steering_sensitivity") == 110, "settings retained")
	_check(record.get_value("circuit_01", "best_lap_seconds") == 94.5, "road record retained")
	print("F1 records failures: %d" % failures)
	quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
