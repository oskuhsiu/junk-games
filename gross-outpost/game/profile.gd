extends RefCounted

const Campaign = preload("res://campaign.gd")
const PROFILE_PATH := "user://gross-outpost-profile-v1.json"
const MILESTONE_FLAGS := ["left_kill", "right_kill", "mini_disarmed"]
const TALENT_REQUIREMENTS := {
	"pierce": "",
	"part_pierce": "pierce",
	"stumble": "",
	"follow_up": "stumble",
}
const INITIAL_DATA := {
	"schema": 1,
	"highest_unlocked": 1,
	"left_kill": false,
	"right_kill": false,
	"mini_disarmed": false,
	"reduced_motion": false,
	"auto_supply": false,
	"talents": [],
}

var data: Dictionary = INITIAL_DATA.duplicate(true)
var _path: String

func _init(path: String = PROFILE_PATH) -> void:
	_path = ProjectSettings.globalize_path(path)

func load_profile() -> Error:
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null:
		var open_error := FileAccess.get_open_error()
		if open_error == ERR_FILE_NOT_FOUND:
			data = INITIAL_DATA.duplicate(true)
			return OK
		return open_error

	var contents := file.get_as_text()
	var read_error := file.get_error()
	file.close()
	if read_error != OK:
		return read_error
	var json := JSON.new()
	var parse_error := json.parse(contents)
	if parse_error != OK:
		return parse_error
	if not json.data is Dictionary:
		return ERR_INVALID_DATA
	var saved: Dictionary = json.data
	if not saved.has("auto_supply"):
		saved.auto_supply = INITIAL_DATA.auto_supply
	if not _valid_profile(saved):
		return ERR_INVALID_DATA

	data = saved
	data.schema = int(data.schema)
	data.highest_unlocked = int(data.highest_unlocked)
	return OK

func save_profile() -> Error:
	var temporary_path := _path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	var contents := JSON.stringify(data)
	var written := file.store_string(contents)
	file.close()
	if not written or FileAccess.get_file_as_string(temporary_path) != contents:
		DirAccess.remove_absolute(temporary_path)
		return ERR_FILE_CANT_WRITE
	var replace_error := DirAccess.rename_absolute(temporary_path, _path)
	if replace_error != OK:
		DirAccess.remove_absolute(temporary_path)
	return replace_error

func available_points() -> int:
	return _earned_points(data) - data.talents.size()

func can_set_talent(id: String, enabled: bool) -> bool:
	var talents: Array = data.talents
	if not TALENT_REQUIREMENTS.has(id) or talents.has(id) == enabled:
		return false
	if enabled:
		return available_points() > 0 and _has_prerequisite(talents, id)
	for talent in talents:
		if TALENT_REQUIREMENTS[talent] == id:
			return false
	return true

func set_talent(id: String, enabled: bool) -> bool:
	if not can_set_talent(id, enabled):
		return false
	if enabled:
		data.talents.append(id)
	else:
		data.talents.erase(id)
	return true

func finish(level: int, won: bool, flags: Dictionary) -> int:
	var previous_points := _earned_points(data)
	for flag in MILESTONE_FLAGS:
		data[flag] = data[flag] or flags.get(flag, false)
	if won:
		data.highest_unlocked = maxi(data.highest_unlocked, mini(level + 1, Campaign.LEVEL_NAMES.size()))
	return _earned_points(data) - previous_points

func _earned_points(profile: Dictionary) -> int:
	return int(profile.left_kill and profile.right_kill) + int(profile.mini_disarmed)

func _has_prerequisite(talents: Array, id: String) -> bool:
	var requirement: String = TALENT_REQUIREMENTS[id]
	return requirement.is_empty() or talents.has(requirement)

func _valid_profile(profile: Dictionary) -> bool:
	if profile.size() != INITIAL_DATA.size() or not profile.has_all(INITIAL_DATA.keys()):
		return false
	var schema: Variant = profile.schema
	var unlocked: Variant = profile.highest_unlocked
	if not (schema is int or schema is float) or schema != INITIAL_DATA.schema:
		return false
	if not (unlocked is int or unlocked is float):
		return false
	if unlocked < 1 or unlocked > Campaign.LEVEL_NAMES.size() or unlocked != floor(unlocked):
		return false
	for flag in MILESTONE_FLAGS:
		if not profile[flag] is bool:
			return false
	if not profile.reduced_motion is bool or not profile.auto_supply is bool or not profile.talents is Array:
		return false
	var talents: Array = profile.talents
	if talents.size() > _earned_points(profile):
		return false
	for id in talents:
		if not id is String or not TALENT_REQUIREMENTS.has(id):
			return false
		if talents.count(id) != 1 or not _has_prerequisite(talents, id):
			return false
	return true
