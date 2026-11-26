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

	# 1. Missing profile initializes Schema v2 defaults
	_check(profile.load_profile() == OK, "missing profile loads")
	_check(profile.data.schema == 2 and profile.data.schema is int, "new profile starts on schema 2 int")
	_check(profile.data.highest_unlocked == 1 and profile.available_points() == 0, "initial progress")
	_check(profile.data.get("auto_supply") == false, "side prompt is the default")
	_check(profile.data.level_stars.size() == 20 and profile.data.best_scores.size() == 20, "schema 2 initializes 20-element star and score arrays")
	_check(profile.total_stars() == 0, "initial total stars is 0")
	_check(not profile.set_talent("pierce", true), "no talent before earning points")
	_check(profile.finish(1, false, {"left_kill": true}, 1000, 20, 999) == 0, "partial milestone on loss grants 0 points")
	_check(profile.data.highest_unlocked == 1 and profile.data.level_stars[0] == 0 and profile.data.best_scores[0] == 0, "loss keeps level locked and records 0 stars/score")
	_check(profile.save_profile() == OK, "save partial milestone")

	# 2. Lossless v1 -> v2 migration without auto_supply and with progress + talents (never mutates disk file)
	var legacy_v1_no_auto := {
		"schema": 1,
		"highest_unlocked": 6,
		"left_kill": true,
		"right_kill": true,
		"mini_disarmed": false,
		"reduced_motion": true,
		"talents": ["pierce"],
	}
	var legacy_content := JSON.stringify(legacy_v1_no_auto)
	_write_raw(path, legacy_content)
	profile = Profile.new(path)
	_check(profile.load_profile() == OK, "legacy schema 1 without auto_supply migrates cleanly")
	_check(FileAccess.get_file_as_string(path) == legacy_content, "loading legacy schema 1 never modifies disk file")
	_check(profile.data.schema == 2 and profile.data.schema is int, "migrated schema is int 2")
	_check(profile.data.highest_unlocked == 6 and profile.data.highest_unlocked is int, "migrated highest_unlocked preserved as int")
	_check(profile.data.left_kill and profile.data.right_kill and not profile.data.mini_disarmed, "migrated milestones preserved")
	_check(profile.data.reduced_motion and profile.data.auto_supply == false, "migrated reduced_motion preserved and omitted auto_supply defaults false")
	_check(profile.data.talents == ["pierce"], "migrated legacy talents preserved")
	var expected_migrated_stars := [1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var expected_zero_scores := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	_check(profile.data.level_stars == expected_migrated_stars and profile.total_stars() == 5, "migrated v1 grants 1 star to cleared prior stages 1..5")
	_check(profile.data.best_scores == expected_zero_scores, "migrated v1 initializes best_scores to 20 zeros")
	_check(_all_ints(profile.data.level_stars) and _all_ints(profile.data.best_scores), "migrated arrays normalized to int")
	_check(profile.save_profile() == OK, "saving migrated profile upgrades disk file to schema 2")
	var saved_text := FileAccess.get_file_as_string(path)
	_check(saved_text != legacy_content and "\"schema\":2" in saved_text, "disk file upgrades to schema 2 only after save_profile()")

	# Legacy v1 with explicit auto_supply = true and highest_unlocked = 1
	var legacy_v1_with_auto := {
		"schema": 1,
		"highest_unlocked": 1,
		"left_kill": true,
		"right_kill": false,
		"mini_disarmed": false,
		"reduced_motion": false,
		"auto_supply": true,
		"talents": [],
	}
	var legacy_content_2 := JSON.stringify(legacy_v1_with_auto)
	_write_raw(path, legacy_content_2)
	profile = Profile.new(path)
	_check(profile.load_profile() == OK, "legacy schema 1 with auto_supply=true loads")
	_check(FileAccess.get_file_as_string(path) == legacy_content_2, "loading second legacy file preserves disk file")
	_check(profile.data.auto_supply == true and profile.total_stars() == 0, "auto_supply=true preserved and highest_unlocked=1 yields 0 migrated stars")

	# Strict rejection of invalid schema 1 payloads
	var expected_before_reject := profile.data.duplicate(true)
	var bad_v1 := legacy_v1_with_auto.duplicate(true)
	bad_v1.talents = ["slick_master"]
	bad_v1.right_kill = true
	_reject_save(profile, path, JSON.stringify(bad_v1), expected_before_reject)
	bad_v1 = legacy_v1_with_auto.duplicate(true)
	bad_v1["extra_key"] = 123
	_reject_save(profile, path, JSON.stringify(bad_v1), expected_before_reject)
	bad_v1 = legacy_v1_with_auto.duplicate(true)
	bad_v1.talents = ["pierce"]
	_reject_save(profile, path, JSON.stringify(bad_v1), expected_before_reject)

	# 3. Star calculation (0/1/2/3 stars and Lv1-10 target 6 vs Lv11-20 target 9)
	_check(Profile.skill_target_for(1) == 6 and Profile.skill_target_for(10) == 6, "Lv1-10 skill target is 6")
	_check(Profile.skill_target_for(11) == 9 and Profile.skill_target_for(20) == 9, "Lv11-20 skill target is 9")
	_check(Profile.compute_stars(1, false, 600, 30) == 0, "loss always yields 0 stars")
	_check(Profile.compute_stars(1, true, 419, 5) == 1, "Lv1 clear below wall and skill threshold yields 1 star")
	_check(Profile.compute_stars(1, true, 420, 5) == 2, "Lv1 clear with wall >= 420 yields 2 stars")
	_check(Profile.compute_stars(1, true, 419, 6) == 2, "Lv1 clear with skills >= 6 yields 2 stars")
	_check(Profile.compute_stars(1, true, 420, 6) == 3, "Lv1 clear meeting both thresholds yields 3 stars")
	_check(Profile.compute_stars(11, true, 420, 8) == 2, "Lv11 with 8 skills yields 2 stars (requires 9)")
	_check(Profile.compute_stars(11, true, 420, 9) == 3, "Lv11 with wall >= 420 and 9 skills yields 3 stars")

	# 4. Finish progression, non-regression on replay, and zero-waste talent point formula
	profile = Profile.new(path)
	profile.data = Profile.INITIAL_DATA.duplicate(true)
	_check(profile.finish(1, true, {"left_kill": true, "right_kill": true}, 520, 8, 1500) == 1, "wing milestone grants +1 point")
	_check(profile.data.highest_unlocked == 2 and profile.data.level_stars[0] == 3 and profile.data.best_scores[0] == 1500, "Lv1 3-star win saves stars and best score")
	_check(profile.finish(1, true, {}, 300, 2, 600) == 0, "lower replay win grants 0 extra points")
	_check(profile.data.level_stars[0] == 3 and profile.data.best_scores[0] == 1500, "replaying Lv1 with worse result never downgrades stars or best score")
	_check(profile.finish(1, false, {}, 0, 0, 9999) == 0, "loss never overwrites best score or stars")
	_check(profile.data.level_stars[0] == 3 and profile.data.best_scores[0] == 1500, "Lv1 retains 3 stars and 1500 best score after loss")
	_check(profile.finish(1, true, {}, 550, 9, 2200) == 0 and profile.data.best_scores[0] == 2200, "higher win score updates best_scores")

	# Reach 12 stars (levels 2, 3, 4 at 3 stars each -> 12 stars total) -> +1 point (total 2)
	_check(profile.finish(2, true, {}, 550, 8, 1600) == 0, "6 total stars gives 0 star points")
	_check(profile.finish(3, true, {}, 550, 8, 1700) == 0, "9 total stars gives 0 star points")
	_check(profile.finish(4, true, {}, 550, 8, 1800) == 1, "12 total stars grants +1 talent point (total 2)")
	_check(profile.total_stars() == 12 and profile.earned_points() == 2, "12 stars + wing kill = 2 points")

	# Disarm drum major on loss -> +1 point (total 3), does not unlock next level
	for lv in range(5, 10):
		profile.finish(lv, true, {}, 350, 0, 500)
	_check(profile.data.highest_unlocked == 10 and profile.total_stars() == 17 and profile.earned_points() == 2, "Lv5-9 1-star clears reach 17 stars (still 2 points)")
	_check(profile.finish(10, false, {"mini_disarmed": true}, 0, 3, 400) == 1 and profile.data.highest_unlocked == 10, "mini_disarmed on loss grants +1 point without unlocking Lv11")
	_check(profile.finish(10, true, {"mini_disarmed": true}, 350, 0, 800) == 0 and profile.data.highest_unlocked == 11, "mini_disarmed awards only once; Lv10 win unlocks Lv11")

	# Reach 24 stars -> +1 point (total 4, cap reached)
	profile.finish(11, true, {}, 500, 10, 2500)
	_check(profile.total_stars() == 21 and profile.earned_points() == 3, "21 stars keeps 3 points")
	_check(profile.finish(12, true, {}, 500, 10, 2600) == 1 and profile.total_stars() == 24 and profile.earned_points() == 4, "24 total stars grants 4th talent point")

	# Earn all 60 stars -> strictly capped at 4 points
	for lv in range(1, Campaign.LEVEL_NAMES.size() + 1):
		profile.finish(lv, true, {}, 1000, 25, 3000 + lv)
	_check(profile.data.highest_unlocked == 20 and profile.total_stars() == 60 and profile.earned_points() == 4, "60 total stars + all milestones strictly caps earned points at 4")

	# 5. All 8 talent nodes, prerequisites, refund order, 4-point cap, mixed allocations
	for pair in [["pierce", "part_pierce"], ["stumble", "follow_up"], ["slick_master", "triple_pile"], ["fast_flip", "clutch_brace"]]:
		_check(not profile.set_talent(pair[1], true), "tier-2 talent %s requires prerequisite %s" % [pair[1], pair[0]])
	_check(profile.set_talent("slick_master", true) and profile.set_talent("triple_pile", true), "allocate poop branch")
	_check(profile.set_talent("fast_flip", true) and profile.set_talent("clutch_brace", true), "allocate flip/wall branch")
	_check(profile.available_points() == 0, "4 talents consume all 4 available points")
	_check(not profile.set_talent("pierce", true), "5th talent blocked by 4-point cap")
	_check(not profile.set_talent("slick_master", false), "cannot refund slick_master before triple_pile")
	_check(not profile.set_talent("fast_flip", false), "cannot refund fast_flip before clutch_brace")
	_check(profile.set_talent("triple_pile", false) and profile.set_talent("clutch_brace", false) and profile.available_points() == 2, "refunding tier-2 talents restores 2 points")
	_check(profile.set_talent("pierce", true) and profile.set_talent("stumble", true) and profile.available_points() == 0, "mixed 4-branch tier-1 allocation works")
	_check(profile.set_talent("slick_master", false) and profile.set_talent("fast_flip", false), "tier-1 talents refund cleanly when children unequipped")
	_check(profile.set_talent("part_pierce", true) and profile.set_talent("follow_up", true) and profile.available_points() == 0, "2-branch full allocation works")

	profile.data.reduced_motion = true
	profile.data.auto_supply = true

	# 6. Write failure retry protection contract
	_check(profile.save_profile() == OK, "save baseline v2 profile")
	var previous_save := FileAccess.get_file_as_string(path)
	profile.data.reduced_motion = false
	var temporary_path := path + ".tmp"
	_check(DirAccess.make_dir_absolute(temporary_path) == OK, "block temporary file")
	_check(profile.save_profile() != OK, "write failure reported")
	_check(FileAccess.get_file_as_string(path) == previous_save, "write failure preserves prior save")
	_check(not profile.data.reduced_motion and profile.available_points() == 0, "write failure preserves pending changes")
	_check(DirAccess.remove_absolute(temporary_path) == OK, "unblock temporary file")
	_check(profile.save_profile() == OK, "retry saves pending changes")
	_check(not FileAccess.file_exists(temporary_path), "successful write consumes temporary file")

	# 7. Round-trip reload & int normalization
	var expected := profile.data.duplicate(true)
	profile = Profile.new(path)
	_check(profile.load_profile() == OK and profile.data == expected, "all v2 settings, stars, scores, and 8-node talents round trip")
	_check(profile.data.schema is int and profile.data.highest_unlocked is int, "schema and highest_unlocked restored as integers")
	_check(_all_ints(profile.data.level_stars) and _all_ints(profile.data.best_scores), "level_stars and best_scores restored as integers")

	# 8. Strict rejection of corrupt/future/invalid v2 profiles
	var bad_cases: Array[Dictionary] = []
	var c := expected.duplicate(true); c.schema = 3; bad_cases.append(c)
	c = expected.duplicate(true); c.schema = 0; bad_cases.append(c)
	c = expected.duplicate(true); c.schema = 2.5; bad_cases.append(c)
	c = expected.duplicate(true); c.level_stars.pop_back(); bad_cases.append(c)
	c = expected.duplicate(true); c.level_stars.append(0); bad_cases.append(c)
	c = expected.duplicate(true); c.level_stars[0] = 4; bad_cases.append(c)
	c = expected.duplicate(true); c.level_stars[0] = -1; bad_cases.append(c)
	c = expected.duplicate(true); c.level_stars[0] = 1.5; bad_cases.append(c)
	c = expected.duplicate(true); c.best_scores.pop_back(); bad_cases.append(c)
	c = expected.duplicate(true); c.best_scores[0] = -5; bad_cases.append(c)
	c = expected.duplicate(true); c.best_scores[0] = 12.5; bad_cases.append(c)
	c = expected.duplicate(true); c.talents = ["triple_pile"]; bad_cases.append(c)
	c = expected.duplicate(true); c.talents = ["unknown_talent"]; bad_cases.append(c)
	c = expected.duplicate(true); c.talents = ["pierce", "pierce"]; bad_cases.append(c)
	c = expected.duplicate(true); c.talents = ["pierce", "part_pierce", "stumble", "follow_up", "fast_flip"]; bad_cases.append(c)
	c = expected.duplicate(true); c.left_kill = false; c.mini_disarmed = false; c.level_stars = expected_zero_scores.duplicate(); c.talents = ["pierce"]; bad_cases.append(c)
	c = expected.duplicate(true); c.auto_supply = "true"; bad_cases.append(c)
	c = expected.duplicate(true); c.highest_unlocked = Campaign.LEVEL_NAMES.size() + 1; bad_cases.append(c)
	c = expected.duplicate(true); c["unknown_field"] = true; bad_cases.append(c)
	for bad in bad_cases:
		_reject_save(profile, path, JSON.stringify(bad), expected)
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

func _write_raw(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_failures.append("Could not write test profile fixture")
		return
	_check(file.store_string(content), "write test profile fixture")
	file.close()

func _all_ints(items: Array) -> bool:
	for item in items:
		if not item is int:
			return false
	return true

func _reject_save(profile: RefCounted, path: String, content: String, expected: Dictionary) -> void:
	_write_raw(path, content)
	_check(profile.load_profile() != OK, "reject invalid profile: " + content)
	_check(profile.data == expected, "retain prior state on failed read")
	_check(FileAccess.get_file_as_string(path) == content, "preserve invalid file on failed read")

func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures.append(description)
