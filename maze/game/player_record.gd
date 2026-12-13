extends RefCounted

const DEFAULT_HEIGHT := 58
const MIN_HEIGHT := 42
const MAX_HEIGHT := 80

var path := "user://maze.cfg"
var height := DEFAULT_HEIGHT
var cleared := 0
var _data := ConfigFile.new()

func read() -> void:
	var error := _data.load(path)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error(error_string(error))
		return
	var saved: Variant = _data.get_value("controls", "height", DEFAULT_HEIGHT)
	if saved is int:
		height = clampi(saved, MIN_HEIGHT, MAX_HEIGHT)

	var wins: Variant = _data.get_value("progress", "cleared", 0)
	if wins is int and wins >= 0:
		cleared = wins

func recent(slot: String) -> Array[int]:
	var seen: Array[int] = []
	for key in ["last", slot]:
		var stamp: Variant = _data.get_value("puzzles", key, -1)
		if stamp is int and stamp >= 0:
			seen.append(stamp)
	return seen

func remember(slot: String, stamp: int) -> void:
	_data.set_value("puzzles", "last", stamp)
	_data.set_value("puzzles", slot, stamp)
	_save()

func complete() -> void:
	cleared += 1
	_data.set_value("progress", "cleared", cleared)
	_save()

func save_height(value: int) -> bool:
	_data.set_value("controls", "height", value)
	if not _save():
		_data.set_value("controls", "height", height)
		return false
	height = value
	return true

func _save() -> bool:
	var error := _data.save(path)
	if error != OK:
		push_error(error_string(error))
		return false
	return true
