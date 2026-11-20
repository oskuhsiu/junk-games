extends SceneTree

const EnemyField = preload("res://encounters.gd")
const Campaign = preload("res://campaign.gd")
const Interface = preload("res://interface.gd")
const AUDIO_DRAIN_SECONDS := 1.0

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
	await _test_center_direction()
	_test_rescue(true)
	_test_rescue(false)
	_test_auto_supply()
	_test_final_wall()
	_test_two_wall_strikes()
	game._pause()
	game._activate("lobby")
	_expect(game.state == "lobby" and game.level == 1 and game.profile.data.highest_unlocked == 1, "campaign begins in the first mission lobby")
	_expect(Campaign.LEVEL_NAMES.size() == 20, "campaign contains twenty levels")
	await _test_opening_loadout()
	var full_campaign := OS.get_cmdline_user_args().has("--full-campaign")
	var levels := range(1, Campaign.LEVEL_NAMES.size() + 1) if full_campaign else [1, 3, 10, 20]
	print("Full campaign replay" if full_campaign else "Representative replay from temporary profile checkpoints")
	for level: int in levels:
		if not failed.is_empty():
			break
		if not full_campaign and game.profile.data.highest_unlocked < level:
			game.profile.data.highest_unlocked = level
			game._save_profile()
			game._load_profile()
		var passed: Variant = await _test_campaign(level)
		if passed != true:
			_expect(false, "campaign stopped at C%d" % level)
			break
		if level < Campaign.LEVEL_NAMES.size():
			game._activate("skip")
			game._activate("next")
			_expect(game.state == "lobby" and game.level == level + 1, "C%d result opens the next mission lobby" % level)
	if failed.is_empty():
		_test_talents_and_retry()
	game.queue_free()
	await process_frame
	await create_timer(AUDIO_DRAIN_SECONDS).timeout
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

func _test_opening_loadout() -> void:
	game._activate("start")
	_expect(game.weapon_title() == "嘴吐口水", "the first mission starts with basic spit equipped")
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	if OS.has_feature("mobile"):
		_expect(game.hud.regions.has_all(Interface.WEAPON_FIRE_ACTIONS) and not game.hud.regions.has("fire") and not game.hud.regions.has("switch"), "iPad has three dedicated triggers")
	else:
		_expect(game.hud.regions.has("switch") and game.hud.regions.has("fire") and not game.hud.regions.has("fire_bomb"), "desktop offers fire and cycle")
		var switch_key := InputEventKey.new()
		switch_key.physical_keycode = KEY_Q
		switch_key.pressed = true
		game._input(switch_key)
		game.advance()
		_expect(game.weapon_title() == "彈指鼻屎", "Q equips basic nose before earning points")
		var region: Rect2 = game.hud.regions.switch
		for pressed in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.position = game.frame.position + region.get_center()
			touch.pressed = pressed
			game._input(touch)
		game.advance()
		_expect(game.weapon_title() == "大便炸彈", "touch equips basic bomb before earning points")
		game._input(switch_key)
		game.advance()
		_expect(game.weapon_title() == "嘴吐口水" and game.weapons.score == 0, "Q wraps back to spit without spending a supply")
		game.hud.regions.clear()
		game.hud.circles.clear()
		for slot in Interface.WEAPON_FIRE_ACTIONS.size():
			var center: Vector2 = Interface.CombatHUD.TOUCH_WEAPON_CENTERS[slot]
			var radius: float = Interface.CombatHUD.TOUCH_WEAPON_RADIUS
			game.hud.mark_action(Interface.WEAPON_FIRE_ACTIONS[slot], Rect2(center, Vector2.ZERO).grow(radius), radius)
	_touch_weapon(0, 0, true)
	_touch_weapon(1, 2, true)
	_touch_weapon(1, 2, false)
	_expect(_player_shots(85) == [2] and game.weapons.slot == 2, "a quick bomb tap wins the same tick and held spit does not resume")
	game.weapons.select_card("口水連發")
	_touch_weapon(2, 0, true)
	_expect(_player_shots(4) == [0], "touch starts the upgraded spit burst")
	_touch_weapon(3, 1, true)
	_touch_weapon(2, 0, false)
	_expect(_player_shots(34) == [1, 1, 1], "nose interrupts the remaining spit burst and keeps firing after the old finger lifts")
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = game.frame.position + game.hud.regions.fire_bomb.get_center()
	game._input(drag)
	_expect(_player_shots(20).is_empty(), "leaving the nose button stops fire without triggering its neighbor")
	_touch_weapon(4, 2, true)
	_touch_weapon(4, 2, false, true)
	_expect(_player_shots(20).is_empty(), "a canceled touch before the next tick leaves no shot")
	var swipe_finger := InputEventScreenTouch.new()
	swipe_finger.index = 9
	swipe_finger.position = game.frame.position + game.frame.size * 0.5
	swipe_finger.pressed = true
	game._input(swipe_finger)
	_touch_weapon(5, 2, true)
	var look_drag := InputEventScreenDrag.new()
	look_drag.index = swipe_finger.index
	look_drag.relative = Vector2(30, 60) * game.frame.size / Interface.PAGE
	look_drag.position = swipe_finger.position + look_drag.relative
	var old_aim := Vector2(game.yaw, game.pitch)
	game._input(look_drag)
	_expect(_player_shots(4) == [2], "a fresh press can fire bomb again")
	_expect(Vector2(game.yaw, game.pitch).is_equal_approx(old_aim + Vector2(30, -60) * rad_to_deg(0.004)), "dragging a separate finger aims down and right while firing")
	swipe_finger.pressed = false
	swipe_finger.position = look_drag.position
	game._input(swipe_finger)
	_expect(game.fire_held and game.aim_finger == -1, "releasing the aiming finger does not release the weapon")
	_touch_weapon(6, 0, true)
	_touch_weapon(7, 2, true)
	_expect(_player_shots(20).is_empty() and game.weapons.slot == 2, "the last tap keeps its own cooldown and blocks the earlier trigger")
	_touch_weapon(8, 1, true)
	game._pause()
	game._activate("continue")
	_expect(_player_shots(20).is_empty(), "returning from pause cannot restore an old trigger")
	game._pause()
	game._activate("lobby")

func _touch_weapon(finger: int, slot: int, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = game.frame.position + game.hud.regions[Interface.WEAPON_FIRE_ACTIONS[slot]].get_center()
	event.pressed = pressed
	event.canceled = canceled
	game._input(event)

func _player_shots(frames: int) -> Array[int]:
	var slots: Array[int] = []
	for frame in frames:
		game.advance()
		for event in game.last_events:
			if event.kind == "fire" and not event.jump:
				slots.append(event.slot)
	return slots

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
	var neutral: float = game.pitch
	game.queued_aim = Vector2(200, -120)
	game.advance()
	_expect(is_equal_approx(game.yaw, -160.0) and is_equal_approx(game.pitch, neutral - 120.0), "aim can turn around and go past vertical")
	game.queued_aim = Vector2(360, 360)
	game.advance()
	_expect(is_equal_approx(game.yaw, -160.0) and is_equal_approx(game.pitch, neutral - 120.0), "full turns preserve both viewing angles")
	game._activate("recenter")
	game.advance()
	var reticle: Vector2 = Vector2(game.viewport.size) * Interface.RETICLE_POSITION
	_expect(game.camera.project_ray_normal(reticle).is_equal_approx(Vector3.FORWARD), "CENTER aims the actual off-center reticle at the forward horizon")
	var still := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(35.0)) * 9.80665
	var forward_lean := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)) * 9.80665
	var backward_lean := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(47.0)) * 9.80665
	var bias := Vector3.RIGHT * deg_to_rad(0.75)
	for frame in 1800:
		game.apply_motion_sample(still, bias, 1.0 / 60.0)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral), "pitch stays level for thirty seconds of stationary gyro bias")
	game.apply_motion_sample(backward_lean, bias, 1.0 / 60.0)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral + 13.2) and game.camera.project_ray_normal(reticle).y > 0.2, "leaning the iPad back aims above the horizon")
	game.apply_motion_sample(forward_lean, bias, 1.0 / 60.0)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral - 13.2) and game.camera.project_ray_normal(reticle).y < -0.2, "leaning the iPad forward aims below the horizon")
	var held: float = game.pitch
	for frame in 300:
		game.apply_motion_sample(forward_lean, bias, 1.0 / 60.0)
	game.advance()
	_expect(is_equal_approx(game.pitch, held), "holding the lowered posture does not climb back up")
	game._pause()
	game._activate("continue")
	game.apply_motion_sample(still, Vector3.ZERO, 1.0 / 60.0)
	game.advance()
	_expect(is_equal_approx(game.pitch, held), "resume preserves the view even if the iPad moved while paused")
	game._activate("recenter")
	var nearly_flat := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(85.0)) * 9.80665
	game.apply_motion_sample(nearly_flat, bias, 1.0 / 60.0)
	game.advance()
	game.apply_motion_sample(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(95.0)) * 9.80665, bias, 1.0 / 60.0)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral + 11.0), "CENTER in a nearly flat grip allows a continuous tilt through flat")
	game.apply_motion_sample(still, Vector3.ZERO, 0.2)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral + 11.0), "a stale motion sample rebases without jumping")
	game.apply_motion_sample(still, still.normalized() * deg_to_rad(30.0), 0.02)
	game.advance()
	_expect(is_equal_approx(game.yaw, 0.93), "turning around world up works in a tilted grip")
	game._activate("recenter")
	game.apply_motion_sample(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(-179.0)) * 9.80665, Vector3.ZERO, 0.02)
	game.advance()
	game.apply_motion_sample(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(179.0)) * 9.80665, Vector3.ZERO, 0.02)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral - 2.2), "crossing the tilt angle wrap continues through the nearest two degrees")

func _test_center_direction() -> void:
	game._start()
	await process_frame
	await process_frame
	var dt := 1.0 / 60.0
	var rest := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(76.0)) * 9.80665
	for roll in range(0, 121, 5):
		game.apply_motion_sample(rest.rotated(Vector3.BACK, deg_to_rad(roll)), Vector3.ZERO, dt)
		game.advance()
	rest = rest.rotated(Vector3.BACK, deg_to_rad(120.0))
	var pitch_axis := Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(120.0))
	var reticle: Vector2 = Vector2(game.viewport.size) * Interface.RETICLE_POSITION
	for press_count in 3:
		if press_count > 0:
			game.queued_aim = Vector2(20, 12)
			game.advance()
			for pressed in [true, false]:
				var touch := InputEventScreenTouch.new()
				touch.index = 7
				touch.position = game.frame.position + game.hud.regions.recenter.get_center()
				touch.pressed = pressed
				game._input(touch)
			if press_count == 2:
				game.apply_motion_sample(Vector3.ZERO, Vector3.ZERO, dt)
				game.advance()
			game.apply_motion_sample(rest, Vector3.ZERO, dt)
			game.advance()
		_expect(game.camera.project_ray_normal(reticle).is_equal_approx(Vector3.FORWARD), "neutral grip aims level after %d CENTER taps" % press_count)
		for tilt in [-6.0, 6.0]:
			game.apply_motion_sample(rest.rotated(pitch_axis, deg_to_rad(tilt)), Vector3.ZERO, dt)
			game.advance()
			var ray: Vector3 = game.camera.project_ray_normal(reticle)
			_expect(absf(rad_to_deg(asin(ray.y)) - tilt * 1.1) < 0.01, "rolled-grip tilt %.0f has the same direction after %d CENTER taps" % [tilt, press_count])
		game.apply_motion_sample(rest, Vector3.ZERO, dt)
		game.advance()

func _charged(id: String, theta: float, due: int) -> Dictionary:
	var field = game.encounters
	field._spawn(id, "D", theta, 4.9, 0)
	var enemy: Dictionary = field.enemies.back()
	field._enter(enemy, "charge", 0, due)
	field._update_pose(enemy, 0)
	return enemy

func _test_rescue(shoot: bool) -> void:
	game._start()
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
		_expect(game.state == "supply" and game.card_options == ["口水連發", "黏著鼻屎", "加厚大便"], "side upgrade opens first choices on request")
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
	_expect(game.state == "battle" and game.weapon_title() == "黏著鼻屎", "auto card selection equips the upgraded weapon and returns immediately")
	game.advance()
	_expect(game.tick == old_tick + 1, "auto card selection restarts the battle clock")
	game._activate("supply_mode")

func _test_final_wall() -> void:
	game._start()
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

func _aim_at_threat() -> void:
	var target: Dictionary = {}
	for enemy in game.encounters.enemies:
		if not enemy.alive:
			continue
		if enemy.kind in ["mini", "king"]:
			if not str(enemy.weak).is_empty():
				target = enemy
				break
		elif target.is_empty() or enemy.r < target.r:
			target = enemy
	game.fire_held = not target.is_empty()
	if target.is_empty():
		return
	if not str(target.weak).is_empty():
		_aim(target.weak_center)
		return
	var point := EnemyField.world_point(target.r, target.theta, target.y + 1.47)
	if target.shield_closed:
		var theta := deg_to_rad(float(target.theta))
		point += Vector3(cos(theta), 0.0, sin(theta)) * 0.27
	_aim(point)

func _test_campaign(level: int) -> bool:
	var initial_failures := failed.size()
	var field = game.encounters
	var expected_boss: String = {10: "mini", 20: "king"}.get(level, "")
	var tick_rate := Engine.physics_ticks_per_second
	game._activate("start")
	_expect(game.state == "battle" and game.level == level and game.tick == 0, "C%d starts from its selected lobby" % level)
	_expect(game.thresholds == [100, 200] and field.flip_available == (level >= Campaign.FLIP_LEVEL), "C%d initializes supply and flip" % level)
	var waves := 0
	var spawned := 0
	var bosses := 0
	var kills := 0
	var saves := 0
	var first_minion := -1
	var last_minion := -1
	var last_minion_kill := -1
	var minion_ticks := 0
	var boss_parts: Array[String] = []
	var interrupts := {}
	for iteration in range(10 * 60 * tick_rate):
		if game.state == "result":
			break
		if game.state != "battle":
			_expect(false, "C%d replay interrupted by %s" % [level, game.state])
			return false
		if level != 10 and game.upgrade_available():
			game._activate("upgrade")
			_expect(game.state == "supply", "C%d opens earned supply" % level)
			game._activate("card_0")
		if level == Campaign.FLIP_LEVEL and iteration == 0:
			game._activate("flip_left")
		_aim_at_threat()
		var tick: int = game.tick
		game.advance()
		if level == Campaign.FLIP_LEVEL and iteration == 0:
			_expect(not field.flip_available, "the first authorized flip is consumed")
		var minion_present := false
		for enemy in field.enemies:
			var ordinary: bool = enemy.kind not in ["mini", "king"]
			if ordinary and (enemy.alive or enemy.death_tick == tick):
				minion_present = true
			if enemy.spawn_tick != tick:
				continue
			spawned += 1
			if ordinary:
				if field.wave_number != waves:
					_expect(field.wave_number == waves + 1, "C%d wave sequence skips after wave %d" % [level, waves])
					waves = field.wave_number
				if first_minion == -1:
					first_minion = tick
				last_minion = tick
				if field.boss_started:
					_expect(false, "C%d minion spawned during the boss fight at tick %d" % [level, tick])
			else:
				bosses += 1
				_expect(enemy.kind == expected_boss and field.boss_started and field.boss_tick == tick, "C%d spawns the scheduled boss" % level)
				_expect(tick >= 180 * tick_rate and last_minion_kill >= 0 and last_minion_kill < tick, "C%d boss follows three combat minutes and cleared minions" % level)
				_expect(not field.flip_available, "C%d disables the available flip on boss entry" % level)
		if minion_present:
			minion_ticks += 1
			if field.boss_tick == tick:
				_expect(false, "C%d has a live minion at boss entry" % level)
		for event in game.last_events:
			match event.kind:
				"save":
					saves += 1
				"kill":
					kills += 1
					if event.enemy.kind in ["mini", "king"]:
						boss_parts.append(event.part)
					else:
						last_minion_kill = tick
				"interrupt":
					if event.enemy.kind in ["mini", "king"]:
						interrupts[event.part] = int(interrupts.get(event.part, 0)) + 1
				"detach":
					if event.enemy.kind in ["mini", "king"]:
						boss_parts.append(event.part)
		if iteration % 60 == 0:
			await process_frame
	print("C%d tick=%d wall=%d score=%d state=%s waves=%d spawned=%d kills=%d saves=%d first_minion=%d last_minion=%d last_minion_kill=%d minion_ticks=%d boss_tick=%d interrupts=%s boss_parts=%s" % [
		level, game.tick, game.wall, game.weapons.score, game.state, waves, spawned, kills, saves,
		first_minion, last_minion, last_minion_kill, minion_ticks, field.boss_tick, str(interrupts), str(boss_parts)])
	_expect(game.state == "result" and game.won and game.wall > 0, "C%d survives through real aimed projectiles" % level)
	_expect(kills == spawned and spawned == field.total_enemies and game.weapons.score == 20 * kills, "C%d kills and scores the full roster once" % level)
	_expect(Campaign.wave_count(level) >= 2 and waves == Campaign.wave_count(level), "C%d finishes all scheduled waves" % level)
	_expect(bosses == int(not expected_boss.is_empty()) and field.boss_started == (bosses == 1), "C%d expected boss count" % level)
	if expected_boss == "mini":
		_expect(interrupts == {"elbow": 2}, "two elbow interrupts precede mini disarm")
		_expect(boss_parts == ["elbow", "chest"] and game.thresholds == [100, 200], "waiting to spend upgrades permits the full mini boss fight and victory")
	elif expected_boss == "king":
		_expect(interrupts == {"left_shoulder": 1, "right_shoulder": 1}, "king interrupts each shoulder before it detaches")
		_expect(boss_parts.size() == 3 and boss_parts.has("left_shoulder") and boss_parts.has("right_shoulder") and boss_parts.back() == "pendulum", "king loses both shoulders before its pendulum")
	else:
		_expect(field.boss_tick == -1, "C%d finishes as a normal battle" % level)
	game._load_profile()
	_expect(game.profile_error.is_empty() and game.profile.data.highest_unlocked == mini(Campaign.LEVEL_NAMES.size(), level + 1), "C%d persists exactly the next unlock" % level)
	return failed.size() == initial_failures

func _test_talents_and_retry() -> void:
	game._activate("skip")
	game._activate("next")
	_expect(game.state == "result" and game.level == Campaign.LEVEL_NAMES.size(), "final victory has no next level")
	game._activate("retry")
	_expect(game.state == "battle" and game.level == Campaign.LEVEL_NAMES.size() and game.wall == EnemyField.WALL_MAX_HP and game.weapons.score == 0, "final retry starts fresh on the same level")
	_expect(game.thresholds == [100, 200] and game.weapon_title() == "嘴吐口水" and game.encounters.flip_available, "retry restores supplies, loadout and the opening flip")
	for title in ["彈指鼻屎", "大便炸彈", "嘴吐口水"]:
		game._activate("switch")
		game.advance()
		_expect(game.weapon_title() == title, "retry makes %s available at its base level" % title)
	game._pause()
	game._activate("lobby")
	game._activate("talents")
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
	game._activate("back")
	game._activate("settings")
	game._activate("motion")
	game._load_profile()
	_expect(game.profile.data.talents == ["stumble", "follow_up"] and game.profile.data.reduced_motion, "control branch and low motion survive reload")
	game._activate("back")
	game._activate("start")
	_expect(game.weapons._talents == ["stumble", "follow_up"], "new run snapshots saved allocation")

func _aim(point: Vector3) -> void:
	var difference: Vector3 = point - game.camera.position
	game.yaw = rad_to_deg(atan2(difference.x, -difference.z))
	game.pitch = rad_to_deg(atan2(difference.y, Vector2(difference.x, difference.z).length())) - rad_to_deg(atan(0.12 * tan(PI / 6.0)))
	game._set_view()
