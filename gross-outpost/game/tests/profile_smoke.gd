extends SceneTree

const Profile := preload("res://profile.gd")
const Campaign := preload("res://campaign.gd")

var _failures: Array[String] = []

func _initialize() -> void:
	var directory := OS.get_temp_dir().path_join("gross-outpost-profile-%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(directory) != OK:
		printerr("Could not create profile test directory")
		quit(1)
		return
	var path := directory.path_join("profile.json")
	var profile := Profile.new(path)

	_check(profile.load_profile() == OK, "missing profile loads")
	_check(profile.data.highest_unlocked == 1 and profile.available_points() == 0, "initial progress")
	_check(profile.data.get("auto_supply") == false, "side prompt is the default")
	_check(not profile.set_talent("pierce", true), "no talent before a milestone")
	_check(profile.finish(1, false, {"left_kill": true}) == 0, "partial milestone on loss")
	_check(profile.data.highest_unlocked == 1, "loss keeps level locked")
	_check(profile.save_profile() == OK, "save partial milestone")

	var legacy_data := profile.data.duplicate(true)
	legacy_data.erase("auto_supply")
	var legacy_content := JSON.stringify(legacy_data)
	var legacy_file := FileAccess.open(path, FileAccess.WRITE)
	_check(legacy_file.store_string(legacy_content), "write older schema 1 profile")
	legacy_file.close()
	profile = Profile.new(path)
	_check(profile.load_profile() == OK and profile.data.left_kill, "saved progress from an older profile loads")
	_check(profile.data.get("auto_supply") == false, "older profile defaults to side prompt")
	_check(FileAccess.get_file_as_string(path) == legacy_content, "loading an older profile preserves its file")
	_check(profile.finish(1, true, {"right_kill": true}) == 1, "other wing completes milestone")
	_check(profile.data.highest_unlocked == 2, "win unlocks next level")
	_check(profile.finish(2, false, {}) == 0 and profile.data.highest_unlocked == 2, "second loss keeps third level locked")
	profile.finish(2, true, {})
	_check(profile.save_profile() == OK, "save progress at the original campaign limit")
	profile = Profile.new(path)
	_check(profile.load_profile() == OK and profile.data.highest_unlocked == 3, "existing third-level progress loads")
	for level in range(3, 10):
		profile.finish(level, true, {})
		_check(profile.data.highest_unlocked == level + 1, "winning stage %d unlocks the next stage" % level)
	_check(profile.finish(10, false, {"mini_disarmed": true}) == 1 and profile.data.highest_unlocked == 10, "disarming the drum major on a loss grants a point and keeps stage eleven locked")
	_check(profile.finish(10, true, {"mini_disarmed": true}) == 0, "milestone awards only once")
	for level in range(11, Campaign.LEVEL_NAMES.size() + 1):
		profile.finish(level, true, {})
	_check(profile.data.highest_unlocked == Campaign.LEVEL_NAMES.size(), "final win caps unlock")
	profile.finish(1, true, {})
	_check(profile.data.highest_unlocked == Campaign.LEVEL_NAMES.size(), "replaying an early stage retains final-stage access")
	_check(not profile.set_talent("follow_up", true), "child needs prerequisite")
	_check(profile.set_talent("stumble", true) and profile.set_talent("follow_up", true), "allocate both tiers")
	_check(not profile.set_talent("stumble", false), "refund child before prerequisite")
	_check(not profile.set_talent("pierce", true), "points cap")
	_check(profile.set_talent("follow_up", false) and profile.available_points() == 1, "refunded point reused")
	_check(profile.set_talent("pierce", true), "mixed allocation")
	profile.data.reduced_motion = true
	profile.data.auto_supply = true

	var previous_save := FileAccess.get_file_as_string(path)
	var temporary_path := path + ".tmp"
	_check(DirAccess.make_dir_absolute(temporary_path) == OK, "block temporary file")
	_check(profile.save_profile() != OK, "write failure reported")
	_check(FileAccess.get_file_as_string(path) == previous_save, "write failure preserves prior save")
	_check(profile.data.reduced_motion and profile.available_points() == 0, "write failure preserves pending changes")
	_check(DirAccess.remove_absolute(temporary_path) == OK, "unblock temporary file")
	_check(profile.save_profile() == OK, "retry saves pending changes")
	_check(not FileAccess.file_exists(temporary_path), "successful write consumes temporary file")

	var expected := profile.data.duplicate(true)
	profile = Profile.new(path)
	_check(profile.load_profile() == OK and profile.data == expected, "all settings and progress round trip")
	_check(profile.data.get("auto_supply") == true, "automatic card opening survives reload")
	_check(profile.data.schema is int and profile.data.highest_unlocked is int, "numeric fields restored as integers")

	var future := expected.duplicate(true)
	future.schema = 2
	_reject_save(profile, path, JSON.stringify(future), expected)
	var invalid := expected.duplicate(true)
	invalid.talents = ["follow_up"]
	_reject_save(profile, path, JSON.stringify(invalid), expected)
	invalid = expected.duplicate(true)
	invalid.auto_supply = "true"
	_reject_save(profile, path, JSON.stringify(invalid), expected)
	invalid = expected.duplicate(true)
	invalid.highest_unlocked = Campaign.LEVEL_NAMES.size() + 1
	_reject_save(profile, path, JSON.stringify(invalid), expected)
	_reject_save(profile, path, "{\"schema\":", expected)

	_check(profile.save_profile() == OK and profile.load_profile() == OK, "load retry after file repair")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(directory)
	if _failures.is_empty():
		print("Profile smoke passed")
	else:
		for failure in _failures:
			printerr(failure)
	quit(0 if _failures.is_empty() else 1)

func _reject_save(profile: RefCounted, path: String, content: String, expected: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_failures.append("Could not write invalid profile fixture")
		return
	_check(file.store_string(content), "write invalid profile fixture")
	file.close()
	_check(profile.load_profile() != OK, "reject invalid profile: " + content)
	_check(profile.data == expected, "retain prior state on failed read")
	_check(FileAccess.get_file_as_string(path) == content, "preserve invalid file on failed read")

func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures.append(description)
