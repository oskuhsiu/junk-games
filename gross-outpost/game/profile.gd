extends RefCounted

const Campaign = preload("res://campaign.gd")
const PROFILE_PATH := "user://gross-outpost-profile-v1.json"
const SCHEMA_VERSION := 2
const LEGACY_SCHEMA_VERSION := 1
const MAX_TALENT_POINTS := 4
const STARS_PER_POINT := 12
const MAX_STARS_PER_LEVEL := 3
const STAR_WALL_THRESHOLD := 420
const MILESTONE_FLAGS := ["left_kill", "right_kill", "mini_disarmed"]
const LEGACY_KEYS := [
	"schema",
	"highest_unlocked",
	"left_kill",
	"right_kill",
	"mini_disarmed",
	"reduced_motion",
	"auto_supply",
	"talents",
]
const LEGACY_TALENT_REQUIREMENTS := {
	"pierce": "",
	"part_pierce": "pierce",
	"stumble": "",
	"follow_up": "stumble",
}
const TALENT_REQUIREMENTS := {
	"pierce": "",
	"part_pierce": "pierce",
	"stumble": "",
	"follow_up": "stumble",
	"slick_master": "",
	"triple_pile": "slick_master",
	"fast_flip": "",
	"clutch_brace": "fast_flip",
}
const INITIAL_DATA := {
	"schema": 2,
	"highest_unlocked": 1,
	"left_kill": false,
	"right_kill": false,
	"mini_disarmed": false,
	"reduced_motion": false,
	"auto_supply": false,
	"talents": [],
	"level_stars": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	"best_scores": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
}

var data: Dictionary = INITIAL_DATA.duplicate(true)
var _path: String

func _init(path: String = PROFILE_PATH) -> void:
	_path = ProjectSettings.globalize_path(path)

static func skill_target_for(level: int) -> int:
	return 6 if level <= 10 else 9

static func compute_stars(level: int, won: bool, wall_hp: int, skill_count: int) -> int:
	if not won:
		return 0
	return 1 + int(wall_hp >= STAR_WALL_THRESHOLD) + int(skill_count >= skill_target_for(level))

func total_stars(profile: Dictionary = data) -> int:
	var sum := 0
	for star in profile.get("level_stars", []):
		sum += int(star)
	return sum

func earned_points(profile: Dictionary = data) -> int:
	return _earned_points(profile)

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
	if not saved.has("schema") or not _is_whole_number(saved.schema):
		return ERR_INVALID_DATA
	var schema_version := int(saved.schema)
	if schema_version == LEGACY_SCHEMA_VERSION:
		var legacy := saved.duplicate(true)
		if not legacy.has("auto_supply"):
			legacy.auto_supply = INITIAL_DATA.auto_supply
		if not _valid_legacy_v1(legacy):
			return ERR_INVALID_DATA
		var migrated := _migrate_v1_to_v2(legacy)
		if not _valid_profile(migrated):
			return ERR_INVALID_DATA
		data = _normalize_profile(migrated)
		return OK
	if schema_version != SCHEMA_VERSION:
		return ERR_INVALID_DATA
	if not _valid_profile(saved):
		return ERR_INVALID_DATA

	data = _normalize_profile(saved)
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

func finish(level: int, won: bool, flags: Dictionary, wall_hp: int = 0, skill_count: int = 0, run_score: int = 0) -> int:
	var previous_points := _earned_points(data)
	for flag in MILESTONE_FLAGS:
		data[flag] = data[flag] or flags.get(flag, false)
	if won:
		data.highest_unlocked = maxi(data.highest_unlocked, mini(level + 1, Campaign.LEVEL_NAMES.size()))
		var index := level - 1
		if index >= 0 and index < data.level_stars.size():
			var stars := compute_stars(level, true, wall_hp, skill_count)
			data.level_stars[index] = maxi(int(data.level_stars[index]), stars)
			data.best_scores[index] = maxi(int(data.best_scores[index]), maxi(0, run_score))
	return _earned_points(data) - previous_points

func _earned_points(profile: Dictionary) -> int:
	var milestone_points := int(profile.left_kill and profile.right_kill) + int(profile.mini_disarmed)
	var star_points := floori(float(total_stars(profile)) / float(STARS_PER_POINT))
	return mini(MAX_TALENT_POINTS, milestone_points + star_points)

func _has_prerequisite(talents: Array, id: String, requirements: Dictionary = TALENT_REQUIREMENTS) -> bool:
	var requirement: String = requirements[id]
	return requirement.is_empty() or talents.has(requirement)

func _is_whole_number(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return not is_nan(value) and not is_inf(value) and value == floor(value)
	return false

func _valid_legacy_v1(profile: Dictionary) -> bool:
	if profile.size() != LEGACY_KEYS.size() or not profile.has_all(LEGACY_KEYS):
		return false
	if not _is_whole_number(profile.schema) or int(profile.schema) != LEGACY_SCHEMA_VERSION:
		return false
	if not _is_whole_number(profile.highest_unlocked):
		return false
	var unlocked := int(profile.highest_unlocked)
	if unlocked < 1 or unlocked > Campaign.LEVEL_NAMES.size():
		return false
	for flag in MILESTONE_FLAGS:
		if not profile[flag] is bool:
			return false
	if not profile.reduced_motion is bool or not profile.auto_supply is bool or not profile.talents is Array:
		return false
	var legacy_points := int(profile.left_kill and profile.right_kill) + int(profile.mini_disarmed)
	var talents: Array = profile.talents
	if talents.size() > legacy_points:
		return false
	for id in talents:
		if not id is String or not LEGACY_TALENT_REQUIREMENTS.has(id):
			return false
		if talents.count(id) != 1 or not _has_prerequisite(talents, id, LEGACY_TALENT_REQUIREMENTS):
			return false
	return true

func _migrate_v1_to_v2(legacy: Dictionary) -> Dictionary:
	var level_count := Campaign.LEVEL_NAMES.size()
	var unlocked := int(legacy.highest_unlocked)
	var stars: Array = []
	var scores: Array = []
	for index in range(level_count):
		stars.append(1 if index < unlocked - 1 else 0)
		scores.append(0)
	return {
		"schema": SCHEMA_VERSION,
		"highest_unlocked": unlocked,
		"left_kill": bool(legacy.left_kill),
		"right_kill": bool(legacy.right_kill),
		"mini_disarmed": bool(legacy.mini_disarmed),
		"reduced_motion": bool(legacy.reduced_motion),
		"auto_supply": bool(legacy.auto_supply),
		"talents": legacy.talents.duplicate(),
		"level_stars": stars,
		"best_scores": scores,
	}

func _valid_profile(profile: Dictionary) -> bool:
	if profile.size() != INITIAL_DATA.size() or not profile.has_all(INITIAL_DATA.keys()):
		return false
	if not _is_whole_number(profile.schema) or int(profile.schema) != SCHEMA_VERSION:
		return false
	if not _is_whole_number(profile.highest_unlocked):
		return false
	var unlocked := int(profile.highest_unlocked)
	var level_count := Campaign.LEVEL_NAMES.size()
	if unlocked < 1 or unlocked > level_count:
		return false
	for flag in MILESTONE_FLAGS:
		if not profile[flag] is bool:
			return false
	if not profile.reduced_motion is bool or not profile.auto_supply is bool:
		return false
	if not profile.talents is Array or not profile.level_stars is Array or not profile.best_scores is Array:
		return false
	var stars: Array = profile.level_stars
	var scores: Array = profile.best_scores
	if stars.size() != level_count or scores.size() != level_count:
		return false
	for star in stars:
		if not _is_whole_number(star):
			return false
		var star_int := int(star)
		if star_int < 0 or star_int > MAX_STARS_PER_LEVEL:
			return false
	for score in scores:
		if not _is_whole_number(score) or int(score) < 0:
			return false
	var talents: Array = profile.talents
	var earned := _earned_points(profile)
	if talents.size() > earned or talents.size() > MAX_TALENT_POINTS:
		return false
	for id in talents:
		if not id is String or not TALENT_REQUIREMENTS.has(id):
			return false
		if talents.count(id) != 1 or not _has_prerequisite(talents, id):
			return false
	return true

func _normalize_profile(saved: Dictionary) -> Dictionary:
	var normalized := saved.duplicate(true)
	normalized.schema = int(normalized.schema)
	normalized.highest_unlocked = int(normalized.highest_unlocked)
	var stars: Array = []
	for star in normalized.level_stars:
		stars.append(int(star))
	normalized.level_stars = stars
	var scores: Array = []
	for score in normalized.best_scores:
		scores.append(int(score))
	normalized.best_scores = scores
	return normalized
