extends RefCounted

const DEFAULT_HEIGHT := 58
const MIN_HEIGHT := 42
const MAX_HEIGHT := 80

var path := "user://maze.cfg"
var height := DEFAULT_HEIGHT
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

func save_height(value: int) -> bool:
	_data.set_value("controls", "height", value)
	var error := _data.save(path)
	if error != OK:
		push_error(error_string(error))
		return false
	height = value
	return true
