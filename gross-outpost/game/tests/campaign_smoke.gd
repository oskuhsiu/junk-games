extends SceneTree

const EnemyField = preload("res://encounters.gd")

var game
var failed: Array[String] = []
var profile_path: String
var rescue_contact_tick := -1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	profile_path = OS.get_temp_dir().path_join("gross-outpost-campaign-%d.json" % OS.get_process_id())
	game = load("res://main.tscn").instantiate()
	game.profile = load("res://profile.gd").new(profile_path)
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	_test_bad_profile()
	_test_save_retry()
	_test_aim()
	_test_rescue(true)
	_test_rescue(false)
	_test_auto_supply()
	_test_final_wall()
	_test_two_wall_strikes()
	for level in [1, 2, 3]:
		_test_campaign(level)
	_test_talents_and_retry()
	game.arena.reset()
	await process_frame
	if failed.is_empty():
		print("Campaign smoke passed")
	else:
		for failure in failed:
			push_error(failure)
	if FileAccess.file_exists(profile_path):
		DirAccess.remove_absolute(profile_path)
	quit(0 if failed.is_empty() else 1)

func _expect(predicate: bool, name: String) -> void:
	if not predicate:
		failed.append(name)

func _test_bad_profile() -> void:
	var corrupt := "{corrupt save"
	var file := FileAccess.open(profile_path, FileAccess.WRITE)
	file.store_string(corrupt)
	file.close()
	game._load_profile()
	game._activate("motion")
	_expect(FileAccess.get_file_as_string(profile_path) == corrupt, "settings cannot overwrite an unreadable save")
	_expect(game.profile_error == "進度讀取失敗", "load failure remains available for retry")
	DirAccess.remove_absolute(profile_path)
	game._load_profile()

func _test_save_retry() -> void:
	game._start()
	game._pause()
	var blocked_path := profile_path + ".tmp"
	_expect(DirAccess.make_dir_absolute(blocked_path) == OK, "temporary save path is blocked")
	game._activate("motion")
	_expect(game.write_pending and not game.profile_error.is_empty(), "a failed write opens the retry prompt")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	game._activate("continue")
	_expect(game.state == "pause", "neither Escape nor a stale continue action passes through the retry prompt")
	DirAccess.remove_absolute(blocked_path)
	game._activate("profile_retry")
	game._load_profile()
	_expect(not game.write_pending and game.profile_error.is_empty() and game.profile.data.reduced_motion, "retry persists the pending setting")
	game._activate("motion")
	game._activate("continue")
	_expect(game.state == "battle", "play resumes after the write succeeds")

func _test_aim() -> void:
	game._start()
	game.queued_aim = Vector2(200, -50)
	game.advance()
	_expect(game.yaw == 65.0 and game.pitch == -20.0, "aim clamps both axes")
	game.queued_aim = Vector2(-1, 1)
	game.advance()
	_expect(game.yaw == 64.0 and game.pitch == -19.0, "first reverse delta immediately moves")
	game._activate("recenter")
	game.advance()
	_expect(game.yaw == 0.0 and game.pitch == 0.0, "battle recenter")
	var ray: Vector3 = game.camera.project_ray_normal(Vector2(game.viewport.size) * Vector2(0.5, 0.44))
	_expect(absf(rad_to_deg(asin(ray.y)) - 3.9632) < 0.01 and absf(ray.x) < 0.001, "4:3 off-center real camera ray")
	var gyro: Vector2 = game.gyro_delta(Vector3(deg_to_rad(20.0), deg_to_rad(-40.0), 5.0), 0.02)
	_expect(gyro.is_equal_approx(Vector2(2.0, 0.5)), "orientation-adjusted gyro rate applies independent gains")
	_expect(game.gyro_delta(Vector3.ONE * deg_to_rad(0.34), 0.02) == Vector2.ZERO, "gyro dead zone")
	_expect(game.gyro_delta(Vector3.ONE, 0.101) == Vector2.ZERO, "stale gyro sample ignored")

func _charged(id: String, theta: float, due: int) -> Dictionary:
	var field = game.encounters
	field._spawn(id, "D", theta, 4.9, 0)
	var enemy: Dictionary = field.enemies.back()
	field._enter(enemy, "charge", 0, due)
	field._update_pose(enemy, 0)
	return enemy

func _test_rescue(shoot: bool) -> void:
	game._start()
	game.encounters._spawn_index = 6
	game.weapons.score = 90
	var fifth := _charged("fixture-05", 45.0, 18)
	fifth.scored_hit = true
	var sixth := _charged("fixture-06", -40.0, 45)
	_aim(fifth.weak_center)
	game.fire_tap = shoot
	var rescued := false
	for i in range(20):
		game.advance()
		for event in game.last_events:
			if event.kind == "save" and float(event.theta) > 0:
				rescued = true
				rescue_contact_tick = game.tick - 1
	if shoot:
		_expect(game.wall == EnemyField.WALL_MAX_HP and game.weapons.score == 100 and rescued, "fifth falls before due with one +10 and a right-wing save")
		_expect(game.state == "battle" and game.upgrade_available() and game.tick == 20, "manual mode keeps time running after reaching 100")
		game._activate("upgrade")
		_expect(game.state == "supply" and game.card_options == ["口水連發", "彈指鼻屎", "大便炸彈"], "side upgrade opens first choices on request")
		var frozen_tick: int = game.tick
		var frozen_camera: Vector3 = game.camera.rotation
		game._pause_on_system_interruption(2)
		game.advance()
		_expect(game.tick == frozen_tick and int(sixth.impact_tick) == 45, "system pause preserves supply and other threat")
		game._activate("continue")
		var center := Vector2(48, 48)
		game.hud.regions = {"card_0": Rect2(Vector2.ZERO, center * 2.0)}
		game.hud.circles.clear()
		game.hud.drawn_revision = game.ui_revision
		for finger in [1, 2]:
			game._point(finger, game.frame.position + center, true)
			game._point(finger, game.frame.position + center, false)
		_expect(game.thresholds == [200], "stale same-frame tap cannot spend a second supply")
		_expect(game.state == "battle" and game.tick == frozen_tick, "selecting a card returns immediately without extra input")
		_expect(game.camera.rotation == frozen_camera and not game.fire_held, "card selection preserves view and releases fire")
		game.advance()
		_expect(game.tick == frozen_tick + 1, "resume advances next combat tick")
	else:
		_expect(game.wall == EnemyField.WALL_MAX_HP - fifth.attack_damage and game.weapons.score == 90 and not rescued, "omitting only the shot incurs a numeric strike and keeps 90")

func _test_auto_supply() -> void:
	game._activate("supply_mode")
	_expect(game.profile.data.auto_supply, "player can turn on auto cards")
	game._start()
	game.weapons.score = 100
	game.advance()
	_expect(game.state == "supply", "auto mode opens cards as soon as threshold is reached")
	var old_tick: int = game.tick
	game.advance()
	_expect(game.tick == old_tick, "auto cards pause the battle")
	game._activate("card_1")
	_expect(game.state == "battle" and game.weapons.slot == 1, "auto card selection equips and returns immediately")
	game.advance()
	_expect(game.tick == old_tick + 1, "auto card selection restarts the battle clock")
	game._activate("supply_mode")

func _test_final_wall() -> void:
	game._start()
	game.encounters._spawn_index = 16
	game.wall = 1
	game.weapons.score = 90
	var target := _charged("last-right", 45.0, rescue_contact_tick)
	target.scored_hit = true
	_charged("last-left", -45.0, rescue_contact_tick)
	_aim(target.weak_center)
	game.fire_tap = true
	for i in range(20):
		game.advance()
	_expect(game.state == "result" and not game.won and game.wall == 0 and game.weapons.score == 100, "unhandled opposite strike wins over supply")

func _test_two_wall_strikes() -> void:
	game._start()
	game.encounters._spawn_index = 16
	var left := _charged("double-left", -45.0, 18)
	var right := _charged("double-right", 45.0, 18)
	_aim(right.weak_center)
	game.advance()
	var arrows: Dictionary = game.threat_arrows()
	_expect(arrows.has("left") and arrows.left.charging, "opposite wing warning is visible while aiming right")
	for i in range(18):
		game.advance()
	_expect(game.wall == EnemyField.WALL_MAX_HP - left.attack_damage - right.attack_damage and game.state == "battle", "both same-tick wing impacts are applied")
	_expect(game.wall_alerts[-1].damage == left.attack_damage and game.wall_alerts[1].damage == right.attack_damage, "same-tick hits are both announced with distinct sides")

func _test_campaign(level: int) -> void:
	game.level = level
	game._start()
	var saves := 0
	for iteration in range(3200):
		if level != 2 and game.state == "battle" and game.upgrade_available():
			game._activate("upgrade")
		if game.state == "supply":
			var threshold: int = game.thresholds.front()
			if threshold == 100:
				game._select("彈指鼻屎")
				game.weapons.request_switch()
			else:
				game._select("彈跳鼻屎")
		if game.state == "result":
			break
		var target: Dictionary = {}
		for enemy in game.encounters.enemies:
			if not enemy.alive:
				continue
			var priority: bool = enemy.kind in ["mini", "king"] and not str(enemy.weak).is_empty()
			var ordinary: bool = enemy.kind not in ["mini", "king"]
			if priority or (ordinary and (target.is_empty() or (target.kind not in ["mini", "king"] and enemy.r < target.r))):
				target = enemy
		game.fire_held = not target.is_empty()
		if game.fire_held:
			var theta := deg_to_rad(float(target.theta))
			var xy := Vector3(sin(theta) * target.r, float(target.y) + 1.47, -cos(theta) * target.r)
			if not str(target.weak).is_empty():
				xy = target.weak_center
			elif target.shield_closed:
				xy += Vector3(cos(theta), 0.0, sin(theta)) * 0.27
			_aim(xy)
		game.advance()
		for event in game.last_events:
			if event.kind == "save":
				saves += 1
	print("C%d tick=%d wall=%d score=%d state=%s saves=%d" % [level, game.tick, game.wall, game.weapons.score, game.state, saves])
	_expect(game.state == "result" and game.won and game.wall == EnemyField.WALL_MAX_HP, "C%d clears with full wall through real aimed projectiles" % level)
	if level == 2:
		_expect(game.thresholds == [100, 200] and game.encounters.boss_started, "waiting to spend upgrades cannot block boss arrival or victory")
	_expect(game.weapons.score == (320 if level == 1 else 240), "C%d scores full enemy roster once" % level)
	_expect(game.profile.data.highest_unlocked >= mini(3, level + 1), "C%d completes and unlocks next level" % level)

func _test_talents_and_retry() -> void:
	game._load_profile()
	_expect(game.profile.available_points() == 2, "both distinct milestones persist after the campaigns")
	game._activate("talent_pierce")
	game._activate("talent_part_pierce")
	_expect(game.profile.data.talents == ["pierce", "part_pierce"], "both penetration talents can be picked")
	game._activate("talent_part_pierce")
	game._activate("talent_stumble")
	_expect(game.profile.data.talents == ["pierce", "stumble"], "refunded point can make a mixed allocation")
	game._activate("talent_pierce")
	game._activate("talent_follow_up")
	game._activate("motion")
	game._load_profile()
	_expect(game.profile.data.talents == ["stumble", "follow_up"] and game.profile.data.reduced_motion, "control branch and low motion survive reload")
	game._activate("skip")
	game._activate("retry")
	_expect(game.state == "battle" and game.level == 3 and game.wall == EnemyField.WALL_MAX_HP and game.weapons.score == 0, "skip and retry starts fresh on the same unlocked level")
	_expect(game.thresholds == [100, 200] and game.weapons.slot == 0 and not game.encounters.flip_available, "new run resets supplies, loadout, and flip authorization")
	_expect(game.weapons._talents == ["stumble", "follow_up"], "new run snapshots saved allocation")

func _aim(point: Vector3) -> void:
	var difference: Vector3 = point - game.camera.position
	game.yaw = rad_to_deg(atan2(difference.x, -difference.z))
	game.pitch = rad_to_deg(atan2(difference.y, Vector2(difference.x, difference.z).length())) - rad_to_deg(atan(0.12 * tan(PI / 6.0)))
	game._set_view()
