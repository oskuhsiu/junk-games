extends RefCounted

const CAR := "open_wheel"
const TRACK := "circuit"
const PHYSICS_VERSION := 1
const RULES_VERSION := 1
const ENERGY_RULES := 2
const ENDURANCE_RULES := 3
const ENDURANCE_ENERGY_RULES := 4

var _record: ConfigFile
var _save: Callable
var _section: String
var _race: bool


func _init(record: ConfigFile, save: Callable, automatic: bool, laps := 0, opponents := 0, difficulty := "", rules := RULES_VERSION) -> void:
	_record = record
	_save = save
	_race = opponents > 0
	var mode := "race/%d/%d/%s" % [laps, opponents, difficulty] if _race else "practice"
	_section = "f1/%s/%s/physics%d/rules%d/%s/%s" % [
		CAR, TRACK, PHYSICS_VERSION, rules, mode, "auto" if automatic else "manual"
	]


func best_lap() -> float:
	return _record.get_value(_section, "best_lap_seconds", 0.0)


func best_total() -> float:
	return _record.get_value(_section, "best_total_seconds", 0.0)


func sectors() -> PackedFloat64Array:
	var reference: PackedFloat64Array = _record.get_value(_section, "sector_seconds", PackedFloat64Array())
	return reference.duplicate()


func record_practice(lap: Dictionary) -> bool:
	assert(not _race)
	if not _update_lap(lap):
		return false
	_save.call()
	return true


func record_race(is_final: bool, finished: bool, raw_time: float, penalty: float, laps: Array[Dictionary]) -> bool:
	assert(_race)
	if not is_final or not finished:
		return false
	var total := raw_time + penalty
	var previous := best_total()
	var improved := previous == 0.0 or total < previous
	if improved:
		_record.set_value(_section, "best_total_seconds", total)
	for lap in laps:
		if _update_lap(lap):
			improved = true
	if improved:
		_save.call()
	return improved


func _update_lap(lap: Dictionary) -> bool:
	var previous := best_lap()
	if not lap.valid or (previous > 0.0 and lap.time >= previous):
		return false
	_record.set_value(_section, "best_lap_seconds", lap.time)
	_record.set_value(_section, "sector_seconds", lap.sectors.duplicate())
	return true
