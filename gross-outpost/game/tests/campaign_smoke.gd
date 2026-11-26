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
	await _test_save_window_and_brace()
	await _test_auto_supply()
	await _test_four_stage_supply_and_tactics()
	_test_final_wall()
	_test_two_wall_strikes()
	game._pause()
	game._activate("lobby")
	_expect(game.state == "lobby" and game.level == 1 and game.profile.data.highest_unlocked == 1, "campaign begins in the first mission lobby")
	_expect(Campaign.LEVEL_NAMES.size() == 20, "campaign contains twenty levels")
	await _test_opening_loadout()
	_test_bomb_preview()
	_test_gross_combos()
	_test_v30_slapstick_sandbox()
	_expect(_test_weapon_presentation_and_shake() == true, "weapon presentation and shake test completes without runtime error")
	await _test_aerial_and_mortar()
	_test_bugler_bell_and_elites()
	await _test_boss_revamp_and_t0_clear()
	await _test_combo_and_fever()
	await _test_v210_talents_stars_and_ui()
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
	_expect(_player_shots(40) == [1, 1, 1], "nose interrupts the remaining spit burst and keeps firing after the old finger lifts")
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

func _test_bomb_preview() -> void:
	game._activate("start")
	_aim(EnemyField.world_point(15.0, 0.0, 0.0))
	game.advance()
	_expect(not game.bomb_preview.get("valid", false) and not game.arena.bomb_preview_ring.root.visible, "bomb preview stays hidden when spit is equipped")
	game.weapons.request_equip(2, true)
	game.advance()
	var ring: Dictionary = game.arena.bomb_preview_ring
	_expect(game.bomb_preview.get("valid", false) and is_equal_approx(float(game.bomb_preview.get("radius", 0.0)), 1.4), "equipping bomb computes a valid ground preview with T0 barricade radius")
	_expect(ring.root.visible and is_equal_approx(ring.root.position.y, 0.03) and is_equal_approx(ring.root.scale.x, 1.4), "3D bomb preview ring sits at y=0.03 with matching radius")
	game.weapons.select_card("加厚大便")
	game.advance()
	_expect(game.bomb_preview.get("valid", false) and is_equal_approx(float(game.bomb_preview.get("radius", 0.0)), 1.8) and is_equal_approx(ring.root.scale.x, 1.8), "upgraded bomb preview radius expands to 1.8 m")
	game.arena.set_reduced_motion(true)
	game.advance()
	var static_scale: Vector3 = ring.outer.scale
	var static_color: Color = ring.outer_material.albedo_color
	for i in 12:
		game.advance()
	_expect(ring.root.visible and not ring.fill.visible and ring.outer.scale == static_scale and ring.outer_material.albedo_color == static_color, "reduced motion keeps a static thin bomb preview ring without pulsing")
	game.arena.set_reduced_motion(false)
	_aim(EnemyField.world_point(4.15, 0.0, 0.8))
	game.advance()
	_expect(not game.bomb_preview.get("valid", false) and not ring.root.visible, "aiming bomb at the parapet hides the preview ring")
	game._pause()
	game._activate("lobby")

func _test_gross_combos() -> void:
	var saved_unlock: int = game.profile.data.highest_unlocked
	game.profile.data.highest_unlocked = maxi(saved_unlock, 3)
	game.level = 3
	game._activate("start")
	game.encounters.place_barricade(501, EnemyField.world_point(7.5, 0.0, 0.0), 1.4, 300, 0)
	game.advance()
	_expect(game.arena.barricade_states.get(501, "") == "solid", "arena renders a fresh barricade as solid")
	_aim(EnemyField.world_point(8.4, 0.0, 0.62))
	game.fire_tap = true
	var saw_mud_slick := false
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "mud_slick":
				saw_mud_slick = true
	_expect(saw_mud_slick and game.arena.barricade_states.get(501, "") == "slick", "mouth shot turns solid barricade into slick in main loop and arena")
	game.encounters._spawn("combo_slip", "H", 0.0, 7.5, game.tick)
	var slip_enemy: Dictionary = game.encounters.enemies.back()
	slip_enemy.wall_strikes = 2
	game.advance()
	_expect(slip_enemy.state == "slip" and not slip_enemy.shield_closed and slip_enemy.wall_strikes == 0, "entering enemy slips, resets wall_strikes, and exposes weak point inside main.advance()")
	game.encounters._spawn("combo_cat", "H", 0.0, 13.0, game.tick)
	var cat_target: Dictionary = game.encounters.enemies.back()
	cat_target.hp = 8
	cat_target.sticky_until = game.tick + 200
	game._activate("flip_left")
	var saw_catapult := false
	var saw_goo := false
	for i in range(130):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "poop_catapult":
				saw_catapult = true
			elif ev.kind == "goo_blast":
				saw_goo = true
	_expect(saw_catapult and saw_goo and game.encounters.barricades.is_empty() and game.encounters.flip_charge >= 15, "main.advance() wires flip catapult into weapons, triggers goo_blast at r=13.0 without leaving a new barricade, and feeds flip_charge")
	game._pause()
	game._activate("lobby")
	game.level = 1
	game.profile.data.highest_unlocked = saved_unlock

func _test_v30_slapstick_sandbox() -> void:
	game.level = 3
	var saved_unlock: int = game.profile.data.highest_unlocked
	game.profile.data.highest_unlocked = maxi(saved_unlock, 3)
	game._activate("start")
	game.encounters._schedule.clear()
	game.encounters.enemies.clear()
	game.encounters.complete = false
	game.encounters.flip_charge = 0
	game.encounters.flip_available = false
	var barrel: Dictionary = game.encounters.add_barrel(-16.0, 8.8)
	game.encounters._spawn("v30_snap_a", "D", -10.0, 7.5, game.tick)
	var snap_a: Dictionary = game.encounters.enemies.back()
	game.encounters._spawn("v30_snap_b", "H", 8.0, 7.5, game.tick)
	var snap_b: Dictionary = game.encounters.enemies.back()
	game.advance()
	_expect(game.arena.barrel_models.has(barrel.id), "arena spawns 3D volatile paint barrel model")

	# 1. Booger Tether Snap through main.advance() + arena presentation
	game.weapons.request_equip(1, true)
	_aim(EnemyField.world_point(snap_a.r, snap_a.theta, 1.2))
	game.fire_tap = true
	for i in range(20):
		game.advance()
	_aim(EnemyField.world_point(snap_b.r, snap_b.theta, 1.2))
	game.fire_tap = true
	var saw_snap := false
	for i in range(22):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "booger_snap":
				saw_snap = true
	_expect(saw_snap and not snap_a.alive and snap_b.alive and not snap_b.shield_closed and snap_b.weak == "shoulder", "booger_snap kills D, cracks open H shield, and exposes H shoulder in main loop")
	_expect(game.encounters.flip_charge >= 15 and game.skill_events >= 1, "booger_snap feeds flip_charge (+15) and skill_events (+1)")

	# 2. Shooting volatile paint barrel triggers barrel_blast, clears barrel model, and finishes H
	_aim(barrel.position)
	game.fire_tap = true
	var saw_barrel_blast := false
	for i in range(24):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "barrel_blast":
				saw_barrel_blast = true
	_expect(saw_barrel_blast and not game.arena.barrel_models.has(barrel.id), "shooting paint barrel triggers barrel_blast and removes 3D barrel model")
	game._pause()
	game._activate("lobby")
	game.level = 1
	game.profile.data.highest_unlocked = saved_unlock

func _test_weapon_presentation_and_shake() -> bool:
	game._activate("start")
	game.encounters._schedule.assign([{"tick": 999999, "wave": 1, "kind": "D", "theta": 0.0}])
	game.encounters._spawn_index = 0
	game.encounters.enemies.clear()
	game.arena.set_reduced_motion(false)
	var reticle: Vector2 = Vector2(game.viewport.size) * Interface.RETICLE_POSITION
	_aim(EnemyField.world_point(12.0, 18.0, 1.4))
	game.advance()

	game.weapons.request_equip(0, true)
	game.fire_held = true
	var max_cheek_scale := 0.0
	var saw_spit_fire := false
	var spit_fire_tick := -1
	var spit_kick_peak := 0.0
	var spit_lip_z := 0.0
	var saw_mouth_mist := false
	var spit_zero_roll := true
	for i in range(40):
		game.advance()
		if game.arena.camera_roll_deg != 0.0 or game.camera.rotation.z != 0.0:
			spit_zero_roll = false
		if not game.arena.cheeks.is_empty():
			max_cheek_scale = maxf(max_cheek_scale, game.arena.cheeks[0].scale.x)
		for ev in game.last_events:
			if ev.kind == "fire" and int(ev.slot) == 0 and not bool(ev.jump) and not saw_spit_fire:
				saw_spit_fire = true
				spit_fire_tick = game.tick - 1
				spit_kick_peak = game.reticle_kick_offset()
				spit_lip_z = game.arena.upper_lip.position.z
				saw_mouth_mist = game.arena.effects.any(func(e): return e.kind == "mouth_mist")
				game.fire_held = false
		if saw_spit_fire and game.tick - 1 == spit_fire_tick + 4:
			_expect(is_zero_approx(game.reticle_kick_offset()), "spit reticle kick recovers to 0 within 4 ticks")
		if saw_spit_fire and game.tick - 1 == spit_fire_tick + 6:
			_expect(is_zero_approx(game.arena.upper_lip.position.z), "spit upper_lip thrust recovers within 6 ticks")
			_expect(not game.arena.effects.any(func(e): return e.kind == "mouth_mist"), "mouth mist dissipates after 6 ticks")
	_expect(spit_zero_roll, "continuous spit fire produces strictly zero camera roll")
	_expect(saw_spit_fire and is_equal_approx(max_cheek_scale, 0.093 * 1.18), "spit preparation puffs cheeks by 18%")
	_expect(is_equal_approx(spit_kick_peak, 2.5) and is_equal_approx(spit_lip_z, -0.032) and saw_mouth_mist, "spit fire triggers +2.5px reticle kick, 0.032m lip thrust, and mouth mist")

	game.encounters._spawn("v205_nose_target", "D", 18.0, 8.5, game.tick)
	var nose_target: Dictionary = game.encounters.enemies.back()
	_aim(EnemyField.world_point(nose_target.r, nose_target.theta, 1.45))
	game.weapons.request_equip(1, true)
	game.fire_held = true
	var saw_nose_fire := false
	var nose_fire_tick := -1
	var nose_kick_peak := 0.0
	var finger_ring_start_r := 0.0
	var finger_ring_end_r := 0.0
	var saw_sticky := false
	var sticky_tick := -1
	var saw_jelly_deform := false
	var jelly_peak_x := 1.0
	var jelly_peak_y := 1.0
	var jelly_restored := false
	var nose_zero_roll := true
	for i in range(45):
		game.advance()
		if game.arena.camera_roll_deg != 0.0 or game.camera.rotation.z != 0.0:
			nose_zero_roll = false
		for ev in game.last_events:
			if ev.kind == "fire" and int(ev.slot) == 1 and not bool(ev.jump) and not saw_nose_fire:
				saw_nose_fire = true
				nose_fire_tick = game.tick - 1
				nose_kick_peak = game.reticle_kick_offset()
				for eff in game.arena.effects:
					if eff.kind == "finger_ring":
						finger_ring_start_r = eff.ring.scale.x
				game.fire_held = false
			elif ev.kind == "sticky" and not saw_sticky:
				saw_sticky = true
				sticky_tick = game.tick - 1
		if saw_nose_fire and game.tick - 1 == nose_fire_tick + 4:
			for eff in game.arena.effects:
				if eff.kind == "finger_ring":
					finger_ring_end_r = eff.ring.scale.x
		if saw_nose_fire and game.tick - 1 == nose_fire_tick + 5:
			_expect(is_zero_approx(game.reticle_kick_offset()), "nose reticle kick rebounds to 0 within 5 ticks")
			_expect(not game.arena.effects.any(func(e): return e.kind == "finger_ring"), "finger snap ring dissipates after 5 ticks")
		if saw_sticky and game.arena.enemies_seen.has("v205_nose_target"):
			var body_scale: Vector3 = game.arena.enemies_seen["v205_nose_target"].body.scale
			var sticky_age: int = (game.tick - 1) - sticky_tick
			if sticky_age == 0:
				jelly_peak_x = body_scale.x
				jelly_peak_y = body_scale.y
			if sticky_age >= 0 and sticky_age < 6 and body_scale != Vector3.ONE:
				saw_jelly_deform = true
			if sticky_age == 6:
				jelly_restored = body_scale == Vector3.ONE
	_expect(nose_zero_roll, "nose fire produces strictly zero camera roll")
	_expect(saw_nose_fire and is_equal_approx(nose_kick_peak, -2.5), "nose fire triggers -2.5px inward reticle kick")
	_expect(is_equal_approx(finger_ring_start_r, 0.015) and is_equal_approx(finger_ring_end_r, 0.075), "nose fire expands bright-green finger ring from 0.015m to 0.075m")
	_expect(saw_sticky and saw_jelly_deform and is_equal_approx(jelly_peak_x, 1.10) and is_equal_approx(jelly_peak_y, 0.90) and jelly_restored, "sticky hit plays +-10% anti-phase jelly squash for 6 ticks and restores Vector3.ONE")
	game.encounters.enemies.clear()

	_aim(EnemyField.world_point(11.0, -22.0, 1.8))
	game.advance()
	var ray0: Vector3 = game.camera.project_ray_normal(reticle)
	var static_point: Vector3 = game.camera.position + ray0 * 10.5
	var uv0: Vector2 = game.camera.unproject_position(static_point)
	var logical_basis0: Basis = game.camera.basis

	var near_tick: int = game.tick - 1
	game.arena.present([{"kind": "blast", "position": EnemyField.world_point(5.0, 12.0, 0.0), "radius": 1.8}], near_tick)
	game.arena.sync(game.encounters, [], near_tick)
	game.arena.apply_camera_shake(game.camera, Vector2(game.viewport.size), Interface.RETICLE_POSITION)
	var near_peak: float = absf(game.arena.camera_roll_deg)
	var uv_during_near: Vector2 = game.camera.unproject_position(static_point)
	_expect(near_peak > 0.2 and near_peak <= 0.9 + 0.001, "near bomb blast triggers coaxial roll within 0.9 deg")
	_expect(uv_during_near.distance_to(uv0) < 0.01, "coaxial roll produces zero screen pixel drift for reticle-aligned 3D target")
	_expect(game.camera.project_ray_normal(reticle).is_equal_approx(ray0), "coaxial roll preserves reticle world ray")
	game.weapons.request_equip(0, true)
	game.fire_tap = true
	var shot_dir_after_shake := Vector3.ZERO
	for step_idx in range(1, 13):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "fire" and not bool(ev.jump):
				shot_dir_after_shake = ev.direction
	_expect(shot_dir_after_shake.is_equal_approx(ray0), "next-tick weapon raycast is completely unpolluted by previous tick camera roll")
	_expect(is_zero_approx(game.arena.camera_roll_deg), "normal bomb blast roll settles to 0 after 12 ticks")

	var far_tick: int = game.tick - 1
	game.arena.present([{"kind": "blast", "position": EnemyField.world_point(15.5, 12.0, 0.0), "radius": 1.8}], far_tick)
	game.arena.sync(game.encounters, [], far_tick)
	game.arena.apply_camera_shake(game.camera, Vector2(game.viewport.size), Interface.RETICLE_POSITION)
	var far_peak: float = absf(game.arena.camera_roll_deg)
	_expect(far_peak > 0.2 and far_peak < near_peak, "far bomb blast has smaller coaxial roll amplitude than near wall blast")
	for i in range(12):
		game.advance()

	var boss_stub := {"id": "boss_stub", "kind": "mini"}
	var heavy_tick: int = game.tick - 1
	game.arena.present([
		{"kind": "blast", "position": EnemyField.world_point(4.8, 8.0, 0.0), "radius": 1.8},
		{"kind": "goo_blast", "position": EnemyField.world_point(5.0, 8.0, 0.0), "radius": 2.4},
		{"kind": "wall_hit", "theta": 8.0, "enemy": boss_stub, "position": EnemyField.world_point(4.5, 8.0, 1.05)},
	], heavy_tick)
	game.arena.sync(game.encounters, [], heavy_tick)
	game.arena.apply_camera_shake(game.camera, Vector2(game.viewport.size), Interface.RETICLE_POSITION)
	var overlap_peak: float = absf(game.arena.camera_roll_deg)
	var uv_during_goo: Vector2 = game.camera.unproject_position(static_point)
	_expect(is_equal_approx(overlap_peak, 1.4), "overlapping blast + goo_blast + boss slam takes max single peak (1.4 deg) without stacking")
	_expect(uv_during_goo.distance_to(uv0) < 0.01, "1.4 deg heavy coaxial roll still keeps reticle target pixel drift < 0.01 px")
	var active_at_15 := false
	for step_idx in range(1, 17):
		game.advance()
		if step_idx == 15:
			active_at_15 = absf(game.arena.camera_roll_deg) > 0.001
	_expect(active_at_15 and is_zero_approx(game.arena.camera_roll_deg), "heavy goo_blast/boss slam shake lasts 16 ticks then settles strictly to 0")

	_aim(EnemyField.world_point(10.0, 0.0, 0.0))
	game.advance()
	var bomb_ray0: Vector3 = game.camera.project_ray_normal(reticle)
	var bomb_point: Vector3 = game.camera.position + bomb_ray0 * 9.0
	var bomb_uv0: Vector2 = game.camera.unproject_position(bomb_point)
	game.weapons.request_equip(2, true)
	game.fire_tap = true
	var saw_real_bomb_roll := false
	var real_bomb_drift := 999.0
	for i in range(45):
		game.advance()
		if absf(game.arena.camera_roll_deg) > 0.2 and not saw_real_bomb_roll:
			saw_real_bomb_roll = true
			real_bomb_drift = game.camera.unproject_position(bomb_point).distance_to(bomb_uv0)
	_expect(saw_real_bomb_roll and real_bomb_drift < 0.01, "real fired bomb triggers coaxial roll through main.advance() with < 0.01px drift")

	game.arena.set_reduced_motion(true)
	game.advance()
	logical_basis0 = game.camera.basis
	var rm_tick: int = game.tick - 1
	game.arena.present([
		{"kind": "blast", "position": EnemyField.world_point(4.8, 0.0, 0.0), "radius": 1.8},
		{"kind": "goo_blast", "position": EnemyField.world_point(4.8, 0.0, 0.0), "radius": 2.4},
		{"kind": "wall_hit", "theta": 0.0, "enemy": boss_stub, "position": EnemyField.world_point(4.5, 0.0, 1.05)},
	], rm_tick)
	game.arena.sync(game.encounters, [], rm_tick)
	game.arena.apply_camera_shake(game.camera, Vector2(game.viewport.size), Interface.RETICLE_POSITION)
	_expect(game.arena.camera_roll_deg == 0.0 and game.camera.basis == logical_basis0, "reduced_motion strictly zeroes camera roll and keeps exact logical basis")
	for i in range(16):
		game.advance()

	game.weapons.request_equip(0, true)
	game.fire_tap = true
	var rm_spit_fired := false
	var rm_lip_z := 0.0
	var rm_kick := 0.0
	var rm_mist := false
	for i in range(16):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "fire" and int(ev.slot) == 0 and not bool(ev.jump):
				rm_spit_fired = true
				rm_lip_z = game.arena.upper_lip.position.z
				rm_kick = game.reticle_kick_offset()
				rm_mist = game.arena.effects.any(func(e): return e.kind == "mouth_mist")
	_expect(rm_spit_fired and is_equal_approx(rm_lip_z, -0.016) and not rm_mist and is_equal_approx(rm_kick, 2.5), "reduced_motion halves spit lip thrust, removes mouth mist, and keeps +2.5px reticle kick")

	var hv_target := _charged("v205_hv", 0.0, game.tick + 120)
	_aim(hv_target.weak_center)
	game.fire_tap = true
	var saw_hv_kill := false
	var hv_tick := -1
	var hv_expand_peak := 0.0
	var saw_brass_spark := false
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "kill" and bool(ev.get("weak", false)):
				saw_hv_kill = true
				hv_tick = game.tick - 1
				hv_expand_peak = game.reticle_high_value_expand()
				saw_brass_spark = game.arena.effects.any(func(e): return e.kind == "brass_spark")
		if saw_hv_kill and game.tick - 1 == hv_tick + 5:
			_expect(game.reticle_high_value_active() and not game.arena.effects.any(func(e): return e.kind == "brass_spark"), "brass spark ring dissipates at 5 ticks while gold reticle flash persists through tick 6")
		if saw_hv_kill and game.tick - 1 == hv_tick + 6:
			_expect(not game.reticle_high_value_active() and is_zero_approx(game.reticle_high_value_expand()), "high-value warm-gold reticle expand ends after 6 ticks")
	_expect(saw_hv_kill and is_equal_approx(hv_expand_peak, 6.0) and saw_brass_spark, "weak-point hit triggers +6px warm-gold reticle expand and brass spark ring even in reduced_motion")

	game.arena.present([{"kind": "intercept", "position": EnemyField.world_point(7.0, 0.0, 2.2), "source": "player"}], game.tick)
	game.arena.sync(game.encounters, [], game.tick)
	_expect(game.arena.effects.any(func(e): return e.kind == "brass_spark"), "aerial intercept triggers brass spark ring in reduced_motion")

	game.arena.set_reduced_motion(false)
	game._pause()
	game._activate("lobby")
	return true

func _test_aerial_and_mortar() -> void:
	var saved_unlock: int = game.profile.data.highest_unlocked
	game.profile.data.highest_unlocked = maxi(saved_unlock, 3)
	game.level = 3
	game._activate("start")
	game.encounters._schedule.clear()
	game.encounters.enemies.clear()
	game.encounters.complete = false
	game.encounters.flip_charge = 0
	game.encounters.flip_available = false
	game.encounters._spawn("v06_b", "B", 0.0, 5.5, game.tick)
	var balloon: Dictionary = game.encounters.enemies.back()
	game.encounters._spawn("v06_d", "D", 0.0, 5.5, game.tick)
	var ground_d: Dictionary = game.encounters.enemies.back()
	game.encounters._spawn("v06_anchor", "D", 50.0, 16.0, game.tick)
	var anchor_d: Dictionary = game.encounters.enemies.back()
	game._center_aim()
	game._set_view()
	var arrows_air: Dictionary = game.threat_arrows()
	_expect(arrows_air.has("up"), "airborne balloon at y=3.4 lights up the upper threat arrow when aiming level")
	var saw_pop := false
	var saw_drop := false
	var saw_pop_high_value := false
	for i in range(60):
		ground_d.r = balloon.r
		if balloon.alive and balloon.state != "falling":
			_aim(balloon.weak_center)
			game.fire_held = true
		else:
			game.fire_held = false
		game.advance()
		for ev in game.last_events:
			if ev.kind == "pop":
				saw_pop = true
				saw_pop_high_value = game.reticle_high_value_active()
			elif ev.kind == "balloon_drop":
				saw_drop = true
		if saw_drop:
			break
	game.fire_held = false
	_expect(saw_pop and saw_pop_high_value and saw_drop and not balloon.alive and not ground_d.alive, "main loop pops balloon (with high-value reticle) and resolves 18-tick balloon_drop crushing ground D")
	_expect(game.encounters.flip_charge == 15 and game.weapons.score == 40, "balloon_drop grants +15 flip charge and 40 total enemy score")

	game.encounters._spawn("v06_c", "C", 0.0, 11.5, game.tick)
	var mortar: Dictionary = game.encounters.enemies.back()
	var paintball: Dictionary = {}
	for i in range(70):
		game.advance()
		if not game.encounters.enemy_projectiles.is_empty():
			paintball = game.encounters.enemy_projectiles.back()
			break
	_expect(not paintball.is_empty() and paintball.alive, "mortar C fires a flying paintball inside main.advance()")
	game._center_aim()
	game._set_view()
	for i in range(70):
		game.advance()
	var arrows_proj: Dictionary = game.threat_arrows()
	_expect(arrows_proj.has("up") and arrows_proj.up.charging, "high arcing paintball lights up urgent upper threat arrow")

	game.encounters.complete = true
	game.encounters.hit(anchor_d, "body", 100, game.tick)
	game.encounters.hit(mortar, "body", 100, game.tick)
	game.advance()
	_expect(not mortar.alive and game.state == "battle" and game.encounters.has_active_enemy_projectiles(), "active flying paintball prevents premature victory after mortar dies")

	game.weapons.request_equip(1, true)
	var score_before_intercept: int = game.weapons.score
	var charge_before_intercept: int = game.encounters.flip_charge
	var saw_intercept := false
	for i in range(45):
		if paintball.alive:
			var dist: float = game.camera.position.distance_to(paintball.position)
			var lead_tick: int = game.tick + 3 + roundi(dist / (40.0 / 60.0))
			var dur := maxi(1, int(paintball.land_tick) - int(paintball.born))
			var lt := clampf(float(lead_tick - int(paintball.born)) / float(dur), 0.0, 1.0)
			var lead_pos: Vector3 = paintball.origin.lerp(paintball.target, lt) + Vector3.UP * float(paintball.arc_height) * sin(PI * lt)
			_aim(lead_pos)
			game.fire_held = true
		else:
			game.fire_held = false
		game.advance()
		for ev in game.last_events:
			if ev.kind == "intercept":
				saw_intercept = true
		if game.state == "result":
			break
	game.fire_held = false
	_expect(saw_intercept and not paintball.alive and game.wall == EnemyField.WALL_MAX_HP, "T0 nose intercepts flying paintball in main loop and prevents wall damage")
	_expect(game.weapons.score == score_before_intercept + 20 and game.encounters.flip_charge == charge_before_intercept + 15, "intercept awards +20 score and +15 flip charge")
	_expect(game.state == "result" and game.won, "victory triggers immediately once last active enemy projectile is intercepted")

	game._start()
	game.encounters._schedule.clear()
	game.encounters.enemies.clear()
	game.encounters.complete = false
	game.encounters._spawn("keep_alive", "D", 45.0, 16.0, game.tick)
	var splat_origin := EnemyField.world_point(9.0, 15.0, 2.5)
	var splat_target := EnemyField.world_point(4.5, 15.0, 1.05)
	game.encounters.spawn_enemy_projectile("paintball", splat_origin, splat_target, 15.0, 20, 40, 0.28, game.tick)
	var saw_splat_event := false
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "paint_splat":
				saw_splat_event = true
	_expect(saw_splat_event and game.wall == EnemyField.WALL_MAX_HP - 40 and game.paint_splats.size() == 1, "unintercepted paintball deducts 40 wall HP and creates a 120-tick corner paint splat")
	var min_clearance: float = Interface.CombatHUD.paint_splat_min_clearance()
	_expect(min_clearance >= Interface.PAGE.x * 0.35, "every corner paint splat stays strictly >= 35%% screen width from reticle (got %.1f px)" % min_clearance)
	_expect(game.hud.combat.paint_splat_mode(game) == "corner_splat", "normal motion renders corner paint splats")
	game.hud.queue_redraw()
	await process_frame
	game.profile.data.reduced_motion = true
	_expect(game.hud.combat.paint_splat_mode(game) == "text_alert", "reduced_motion suppresses corner splats and uses compact top text alert")
	game.hud.queue_redraw()
	await process_frame
	game.profile.data.reduced_motion = false
	for i in range(122):
		game.advance()
	_expect(game.paint_splats.is_empty() and game.hud.combat.paint_splat_mode(game).is_empty(), "corner paint splat fades out and clears after 120 ticks")
	game._pause()
	game._activate("lobby")
	game.level = 1
	game.profile.data.highest_unlocked = saved_unlock

func _test_bugler_bell_and_elites() -> void:
	var saved_unlock: int = game.profile.data.highest_unlocked
	game.profile.data.highest_unlocked = maxi(saved_unlock, 15)
	var hold_schedule: Array[Dictionary] = [{"tick": 999999, "kind": "D", "theta": 55.0, "wave": 1, "elite": false}]
	game.level = 6
	game._activate("start")
	game.encounters._schedule = hold_schedule.duplicate(true)
	game.encounters.enemies.clear()
	game.advance()
	_expect(game.encounters.bells.size() == 1 and game.arena.bell_models.size() == 1 and bool(game.arena.bell_models[0].is_ready), "level 6 renders a ready resonance bell pillar in the 3D arena")
	var bell: Dictionary = game.encounters.bells[0]
	game.encounters._spawn("bell_guard", "H", float(bell.theta), 10.5, game.tick)
	var bell_guard: Dictionary = game.encounters.enemies.back()
	_aim(bell.position)
	game.fire_tap = true
	var saw_bell := false
	for i in range(35):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "bell_ring":
				saw_bell = true
	_expect(saw_bell and not bool(game.arena.bell_models[0].is_ready) and bell_guard.hp == 7 and not bell_guard.shield_closed and bell_guard.weak == "shoulder", "main.advance() rings resonance bell, dims bell visual into cooldown, and opens H shield with 0 damage")
	_aim(bell_guard.weak_center)
	game.fire_tap = true
	var saw_detach := false
	for i in range(30):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "detach":
				saw_detach = true
	_expect(saw_detach and not bell_guard.shielded, "player can detach bell-exposed H shield inside main.advance()")

	game.encounters._spawn("bugler_live", "W", 0.0, 9.5, game.tick)
	var bugler_live: Dictionary = game.encounters.enemies.back()
	game.encounters._spawn("bugler_ally", "D", 0.0, 12.0, game.tick)
	var bugler_ally: Dictionary = game.encounters.enemies.back()
	bugler_ally.slow_until = game.tick + 400
	bugler_ally.slow_factor = 0.6
	game.advance()
	game.advance()
	var w_model: Dictionary = game.arena.enemies_seen.get("bugler_live", {})
	_expect(bugler_live.state == "bugle" and not w_model.is_empty() and is_instance_valid(w_model.horn) and w_model.horn_glow.visible, "bugler enters bugle at r=9.5 and illuminates its 3D brass horn")
	var saw_buff := false
	for i in range(80):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "bugler_buff":
				saw_buff = true
	_expect(saw_buff and bugler_ally.haste_until > game.tick and is_equal_approx(bugler_ally.slow_factor, 1.0), "completed bugle emits bugler_buff through main.advance(), hastes ally, and clears slow")

	game.encounters._spawn("bugler_snipe", "W", -12.0, 9.0, game.tick)
	var bugler_snipe: Dictionary = game.encounters.enemies.back()
	game.encounters._spawn("bugler_charger", "D", 0.0, 6.0, game.tick)
	var bugler_charger: Dictionary = game.encounters.enemies.back()
	game.encounters._enter(bugler_charger, "charge", game.tick, 60)
	game.encounters._update_pose(bugler_charger, game.tick)
	game.advance()
	game.advance()
	_aim(bugler_snipe.weak_center)
	game.fire_tap = true
	var saw_backlash := false
	for i in range(30):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "bugler_backlash":
				saw_backlash = true
	_expect(saw_backlash and not bugler_snipe.alive and bugler_charger.stun_until > game.tick and bugler_charger.impact_tick == -1, "sniping W horn triggers bugler_backlash through main.advance(), kills W, and stuns charging ally")

	game.level = 5
	game._activate("start")
	game.encounters._schedule = hold_schedule.duplicate(true)
	game.encounters.enemies.clear()
	game.encounters._spawn("lv5_captain", "H", 0.0, 8.0, game.tick, 6, true)
	var captain: Dictionary = game.encounters.enemies.back()
	game.advance()
	var cap_model: Dictionary = game.arena.enemies_seen.get("lv5_captain", {})
	_expect(captain.elite and captain.hp == 14 and captain.shoulder_fasteners == 2 and not cap_model.is_empty() and is_instance_valid(cap_model.crown) and cap_model.rig.scale.is_equal_approx(Vector3.ONE * 1.3), "Lv5 Brass Heavy Shield Captain renders at 1.3x scale with brass crown and 2 shoulder fasteners")
	game._pause()
	game._activate("lobby")
	game.level = 1
	game.profile.data.highest_unlocked = saved_unlock

func _settle_events(items: Array) -> void:
	var typed: Array[Dictionary] = []
	typed.assign(items)
	game._settle_combat_events(typed)

func _test_combo_and_fever() -> void:
	game.level = 1
	game._activate("start")
	var hold_schedule: Array[Dictionary] = [{"tick": 999999, "kind": "D", "theta": 55.0, "wave": 1, "elite": false}]
	game.encounters._schedule = hold_schedule.duplicate(true)
	game.encounters.enemies.clear()
	game.advance()

	# Verify HUD layout: no overlap between SCORE_RECT and pause / upgrade buttons, and zero new buttons added
	var score_rect: Rect2 = Interface.CombatHUD.SCORE_RECT
	var pause_rect := Rect2(893, 19, 111, 56)
	var upgrade_rect := Rect2(831, 133, 173, 60)
	_expect(not score_rect.intersects(pause_rect) and not score_rect.intersects(upgrade_rect), "score+fever HUD panel never overlaps pause or upgrade buttons")
	game.hud.queue_redraw()
	await process_frame
	var regions_before_fever: Array = game.hud.regions.keys()
	regions_before_fever.sort()
	_expect(game.hud.combat.fever_border_mode(game).is_empty(), "fever border is inactive before Prank Fever triggers")

	# 1. Verify all skill events increment combo, skill_events, and fever; combo >= 5 gives 1.25x fever gain
	_settle_events([{"kind": "kill", "weak": false, "source": "player"}])
	_expect(game.combo == 0 and game.skill_events == 0 and is_zero_approx(game.fever) and game.last_kill_tick == game.tick, "non-weak kill updates last_kill_tick without adding combo/skill_events/fever")
	_settle_events([{"kind": "kill", "weak": true, "source": "player"}])
	_expect(game.combo == 1 and game.skill_events == 1 and is_equal_approx(game.fever, 12.0), "weak kill grants +1 combo, +1 skill_events, +12 fever")
	_settle_events([{"kind": "detach", "source": "player"}])
	_expect(game.combo == 2 and game.skill_events == 2 and is_equal_approx(game.fever, 24.0), "detach grants +1 combo, +1 skill_events, +12 fever")
	_settle_events([{"kind": "slip", "first_slip": false}, {"kind": "slip", "first_slip": true}])
	_expect(game.combo == 3 and game.skill_events == 3 and is_equal_approx(game.fever, 36.0), "only first_slip grants +1 combo, +1 skill_events, +12 fever")
	_settle_events([{"kind": "poop_catapult", "source": "player"}])
	_expect(game.combo == 4 and game.skill_events == 4 and is_equal_approx(game.fever, 51.0), "poop_catapult grants +1 combo, +1 skill_events, +15 fever")
	# 5th skill event brings combo to 5 -> 1.25x multiplier applies to this gain!
	_settle_events([{"kind": "intercept", "source": "player"}])
	_expect(game.combo == 5 and game.skill_events == 5 and is_equal_approx(game.fever, 51.0 + 15.0 * 1.25), "reaching combo 5 multiplies intercept fever gain by 1.25x (+18.75)")
	_settle_events([{"kind": "balloon_drop"}])
	_expect(game.combo == 6 and game.skill_events == 6 and is_equal_approx(game.fever, 51.0 + 37.5), "balloon_drop at combo >= 5 grants +18.75 fever")

	# 2. Wall damage resets combo to 0 immediately while preserving fever and skill_events
	var wall_striker := _charged("fever_wall_d", 0.0, game.tick + 1)
	game.advance()
	game.advance()
	_expect(game.wall < EnemyField.WALL_MAX_HP and game.combo == 0 and game.skill_events == 6 and is_equal_approx(game.fever, 88.5), "wall damage resets combo to 0 while keeping fever and skill_events")
	game.encounters.enemies.clear()

	# 3. 480 ticks without kill resets combo to 0
	game.fever = 0.0
	var kill_target := _charged("timeout_d", 0.0, game.tick + 120)
	_aim(kill_target.weak_center)
	game.fire_tap = true
	var killed_tick := -1
	for i in range(25):
		game.advance()
		if not kill_target.alive and killed_tick < 0:
			killed_tick = game.last_kill_tick
			break
	_expect(killed_tick >= 0 and game.combo == 1 and is_equal_approx(game.fever, 12.0), "real weak kill sets combo=1, last_kill_tick, and +12 fever")
	while game.tick < killed_tick + 480:
		game.advance()
	_expect(game.combo == 1, "combo persists at 479 ticks after last kill")
	game.advance()
	_expect(game.combo == 0, "combo resets to 0 once 480 ticks pass without a kill")

	# 4. Verify bugler_backlash (+15), goo_blast (+18), save (+15) and automatic 360t Prank Fever trigger at 100
	_settle_events([
		{"kind": "bugler_backlash"},
		{"kind": "goo_blast"},
		{"kind": "save", "theta": 0.0},
	])
	_expect(game.combo == 3 and is_equal_approx(game.fever, 60.0), "bugler_backlash (+15), goo_blast (+18), save (+15) advance combo and fever")
	game.fever = 90.0
	game.combo = 4
	var trigger_d := _charged("fever_trigger_d", 0.0, game.tick + 120)
	_aim(trigger_d.weak_center)
	game.fire_tap = true
	var fever_start_tick := -1
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "fever_start":
				fever_start_tick = int(ev.tick)
		if fever_start_tick >= 0:
			break
	_expect(fever_start_tick >= 0 and game.is_fever_active() and game.weapons.fever_active and game.fever_until == fever_start_tick + 360, "reaching 100 fever auto-triggers 360-tick Prank Fever with fever_start event")
	_expect(game.fever_progress() > 0.95 and game.fever_progress() <= 1.0, "fever_progress() reflects remaining duration fraction during active fever")
	_expect(game.arena.sound.CUES.has("fever") and game.arena.sound._stream("fever", 0) != null, "fever brass fanfare cue is registered and synthesizes cleanly")

	# Verify HUD fever border modes (pulsing vs reduced_motion static) and zero added buttons
	game.profile.data.reduced_motion = false
	_expect(game.hud.combat.fever_border_mode(game) == "pulsing", "normal motion renders pulsing warm-gold fever border")
	game.hud.queue_redraw()
	await process_frame
	var regions_during_fever: Array = game.hud.regions.keys()
	regions_during_fever.sort()
	_expect(regions_during_fever == regions_before_fever, "Prank Fever adds zero new touch or desktop buttons")
	game.profile.data.reduced_motion = true
	_expect(game.hud.combat.fever_border_mode(game) == "static", "reduced_motion switches fever border to static non-flickering gold frame")
	game.hud.queue_redraw()
	await process_frame
	game.profile.data.reduced_motion = false

	# Verify golden bomb in arena + doubled save & kill score during active fever
	game.weapons.request_equip(0, true)
	while not game.current_weapon_ready():
		game.advance()
	var score_before_fever_save: int = game.weapons.score
	var fever_save_d := _charged("fever_save_d", 25.0, game.tick + rescue_contact_tick + 12)
	_aim(fever_save_d.weak_center)
	game.fire_tap = true
	var saw_fever_save := false
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "save":
				saw_fever_save = true
	_expect(saw_fever_save and game.weapons.score == score_before_fever_save + 90, "during fever weak-point save awards 2x score ((20 + 25) * 2 = 90)")

	_aim(EnemyField.world_point(10.0, 0.0, 0.0))
	game.weapons.request_equip(2, true)
	game.fire_tap = true
	var saw_golden_flight := false
	var saw_golden_blast_event := false
	var saw_golden_blast_effect := false
	for i in range(45):
		game.advance()
		for flight: Dictionary in game.arena.flights.values():
			if bool(flight.get("golden", false)):
				saw_golden_flight = true
		for ev in game.last_events:
			if ev.kind == "blast" and bool(ev.get("golden", false)) and is_equal_approx(float(ev.radius), 2.4):
				saw_golden_blast_event = true
		for eff: Dictionary in game.arena.effects:
			if eff.kind == "blast" and bool(eff.get("golden", false)):
				saw_golden_blast_effect = true
	_expect(saw_golden_flight and saw_golden_blast_event and saw_golden_blast_effect, "bomb thrown during fever renders golden projectile, golden blast effect, and 2.4m T0 radius")

	# Verify skill events during active fever keep combo/skill_events rising without extending fever_until
	var skill_before_mid: int = game.skill_events
	var until_before_mid: int = game.fever_until
	_settle_events([{"kind": "goo_blast"}])
	_expect(game.skill_events == skill_before_mid + 1 and game.fever_until == until_before_mid, "skill events during fever increment skill_events without extending fever_until")

	# 5. Advance to exact 360-tick expiry -> fever_end, zeroed fever, 180-tick cooldown
	var fever_end_tick := -1
	while game.tick <= fever_start_tick + 365:
		game.advance()
		for ev in game.last_events:
			if ev.kind == "fever_end":
				fever_end_tick = int(ev.tick)
		if fever_end_tick >= 0:
			break
	_expect(fever_end_tick == fever_start_tick + 360, "Prank Fever ends after exactly 360 ticks with fever_end event")
	_expect(not game.is_fever_active() and not game.weapons.fever_active and is_zero_approx(game.fever) and game.fever_until == -1 and game.fever_cooldown_until == fever_end_tick + 180, "fever expiry clears active state, zeroes fever, and sets 180-tick cooldown")
	_expect(game.hud.combat.fever_border_mode(game).is_empty(), "fever border clears immediately when fever ends")

	# 6. No fever gain during 180t cooldown; resumes once cooldown finishes
	var skill_during_cd: int = game.skill_events
	_settle_events([{"kind": "goo_blast"}])
	_expect(game.skill_events == skill_during_cd + 1 and is_zero_approx(game.fever), "skill events during 180t cooldown do not accumulate fever")
	while game.tick < fever_end_tick + 180:
		game.advance()
	_settle_events([{"kind": "goo_blast"}])
	_expect(game.fever > 0.0, "fever accumulation resumes once 180-tick cooldown expires")

	# 7. Retry (_start) and returning to lobby clear combo, fever, cooldown, skill_events, and active fever
	game.fever = 80.0
	game.combo = 7
	game.fever_until = game.tick + 200
	game.fever_cooldown_until = game.tick + 400
	game.weapons.fever_active = true
	game._start()
	_expect(game.combo == 0 and is_zero_approx(game.fever) and game.fever_until == -1 and game.fever_cooldown_until == -1 and game.last_kill_tick == -1 and game.skill_events == 0 and not game.is_fever_active() and not game.weapons.fever_active, "restarting battle resets all combo, fever, cooldown, and skill_events state")
	game.fever = 55.0
	game.combo = 4
	game.fever_until = game.tick + 120
	game.fever_cooldown_until = game.tick + 300
	game.skill_events = 9
	game.weapons.fever_active = true
	game._pause()
	game._activate("lobby")
	_expect(game.combo == 0 and is_zero_approx(game.fever) and game.fever_until == -1 and game.fever_cooldown_until == -1 and game.last_kill_tick == -1 and game.skill_events == 0 and not game.is_fever_active() and not game.weapons.fever_active, "returning to lobby clears all combo, fever, cooldown, and skill_events state")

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
	var forward_lean := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(47.0)) * 9.80665
	var backward_lean := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)) * 9.80665
	var bias := Vector3.RIGHT * deg_to_rad(0.75)
	for frame in 1800:
		game.apply_motion_sample(still, bias, 1.0 / 60.0, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral), "pitch stays level for thirty seconds of stationary gyro bias")
	game.apply_motion_sample(backward_lean, bias, 1.0 / 60.0, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral + 13.2) and game.camera.project_ray_normal(reticle).y > 0.2, "leaning the iPad back aims above the horizon")
	game.apply_motion_sample(forward_lean, bias, 1.0 / 60.0, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral - 13.2) and game.camera.project_ray_normal(reticle).y < -0.2, "leaning the iPad forward aims below the horizon")
	var held: float = game.pitch
	for frame in 300:
		game.apply_motion_sample(forward_lean, bias, 1.0 / 60.0, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, held), "holding the lowered posture does not climb back up")
	game._pause()
	game._activate("continue")
	game.apply_motion_sample(still, Vector3.ZERO, 1.0 / 60.0, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, held), "resume preserves the view even if the iPad moved while paused")
	game._activate("recenter")
	var nearly_flat := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(85.0)) * 9.80665
	game.apply_motion_sample(nearly_flat, bias, 1.0 / 60.0, false)
	game.advance()
	game.apply_motion_sample(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(95.0)) * 9.80665, bias, 1.0 / 60.0, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral - 11.0), "CENTER in a nearly flat grip allows a continuous forward tilt through flat")
	game.apply_motion_sample(still, Vector3.ZERO, 0.2, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral - 11.0), "a stale motion sample rebases without jumping")
	game.apply_motion_sample(still, still.normalized() * deg_to_rad(30.0), 0.02, false)
	game.advance()
	_expect(is_equal_approx(game.yaw, 0.93), "turning around world up works in a tilted grip")
	game._activate("recenter")
	game.apply_motion_sample(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(-179.0)) * 9.80665, Vector3.ZERO, 0.02, false)
	game.advance()
	game.apply_motion_sample(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(179.0)) * 9.80665, Vector3.ZERO, 0.02, false)
	game.advance()
	_expect(is_equal_approx(game.pitch, neutral + 2.2), "crossing the tilt angle wrap continues through the nearest two degrees")

func _to_ios_portrait_sensor(screen_vector: Vector3, landscape_sign: float) -> Vector3:
	return Vector3(landscape_sign * screen_vector.y, -landscape_sign * screen_vector.x, screen_vector.z)

func _test_center_direction() -> void:
	game._start()
	await process_frame
	await process_frame
	var dt := 1.0 / 60.0
	var reticle: Vector2 = Vector2(game.viewport.size) * Interface.RETICLE_POSITION
	for landscape_sign in [1.0, -1.0]:
		for wrist_roll in [-18.0, 18.0]:
			game.ios_landscape_known = false
			game._activate("recenter")
			var base_screen := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(38.0)).rotated(Vector3.BACK, deg_to_rad(wrist_roll)) * 9.80665
			var pitch_axis := Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(wrist_roll))
			game.apply_motion_sample(_to_ios_portrait_sensor(base_screen, landscape_sign), Vector3.ZERO, dt, true)
			game.advance()
			_expect(game.camera.project_ray_normal(reticle).is_equal_approx(Vector3.FORWARD), "iOS portrait sensor (sign %.0f, roll %.0f) aims level after CENTER" % [landscape_sign, wrist_roll])
			var tilt_down_screen := base_screen.rotated(pitch_axis, deg_to_rad(10.0))
			game.apply_motion_sample(_to_ios_portrait_sensor(tilt_down_screen, landscape_sign), Vector3.ZERO, dt, true)
			game.advance()
			_expect(game.camera.project_ray_normal(reticle).y < -0.15, "iOS portrait sensor (sign %.0f, roll %.0f) aims down when tilting forward/down" % [landscape_sign, wrist_roll])
			var tilt_up_screen := base_screen.rotated(pitch_axis, deg_to_rad(-10.0))
			game.apply_motion_sample(_to_ios_portrait_sensor(tilt_up_screen, landscape_sign), Vector3.ZERO, dt, true)
			game.advance()
			_expect(game.camera.project_ray_normal(reticle).y > 0.15, "iOS portrait sensor (sign %.0f, roll %.0f) aims up when tilting back/up" % [landscape_sign, wrist_roll])

	# Near-flat lap grip dipping through 90 deg while pressing CENTER must never invert vertical pitch
	game.ios_landscape_known = false
	var upright_right := _to_ios_portrait_sensor(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(35.0)) * 9.80665, 1.0)
	game.apply_motion_sample(upright_right, Vector3.ZERO, dt, true)
	game.advance()
	var lap_rest := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(84.0)).rotated(Vector3.BACK, deg_to_rad(-12.0)) * 9.80665
	var lap_dip := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(94.0)).rotated(Vector3.BACK, deg_to_rad(14.0)) * 9.80665
	game.apply_motion_sample(_to_ios_portrait_sensor(lap_rest, 1.0), Vector3.ZERO, dt, true)
	game.advance()
	for press_count in 3:
		for pressed in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.index = 7
			touch.position = game.frame.position + game.hud.regions.recenter.get_center()
			touch.pressed = pressed
			game._input(touch)
		game.apply_motion_sample(_to_ios_portrait_sensor(lap_dip, 1.0), Vector3.ZERO, dt, true)
		game.advance()
		_expect(game.camera.project_ray_normal(reticle).is_equal_approx(Vector3.FORWARD), "lap-grip CENTER tap %d aims level" % press_count)
		var lap_down := lap_dip.rotated(Vector3.RIGHT, deg_to_rad(8.0))
		game.apply_motion_sample(_to_ios_portrait_sensor(lap_down, 1.0), Vector3.ZERO, dt, true)
		game.advance()
		_expect(game.camera.project_ray_normal(reticle).y < -0.1, "lap-grip forward tilt still aims down after CENTER tap %d" % press_count)
		var lap_up := lap_dip.rotated(Vector3.RIGHT, deg_to_rad(-8.0))
		game.apply_motion_sample(_to_ios_portrait_sensor(lap_up, 1.0), Vector3.ZERO, dt, true)
		game.advance()
		_expect(game.camera.project_ray_normal(reticle).y > 0.1, "lap-grip backward tilt still aims up after CENTER tap %d" % press_count)

	# Verify reticle-aimed T0 nose kills an ordinary soldier through main.advance()
	game.encounters._schedule.clear()
	game.encounters.enemies.clear()
	game.encounters.complete = false
	game.encounters._spawn("reticle_nose_d", "D", 0.0, 8.5, game.tick)
	var nose_victim: Dictionary = game.encounters.enemies.back()
	game.weapons.request_equip(1, true)
	for step_idx in range(70):
		if not nose_victim.alive:
			break
		_aim(EnemyField.world_point(nose_victim.r, nose_victim.theta, 0.85))
		game.fire_held = true
		game.advance()
	game.fire_held = false
	_expect(not nose_victim.alive, "reticle-aimed T0 nose at y=0.85 defeats drum soldier in main.advance()")

func _charged(id: String, theta: float, due: int) -> Dictionary:
	var field = game.encounters
	field._spawn(id, "D", theta, 4.9, 0)
	var enemy: Dictionary = field.enemies.back()
	field._enter(enemy, "charge", 0, due)
	field._update_pose(enemy, 0)
	return enemy

func _test_rescue(shoot: bool) -> void:
	game._start()
	game.weapons.score = 55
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
		_expect(game.wall == EnemyField.WALL_MAX_HP and game.weapons.score == 90 and rescued and game.wall_brace_ready == 0, "fifth falls before due with +10 kill, +25 save, and no wasted brace cooldown at full HP")
		_expect(game.state == "battle" and game.upgrade_available() and game.tick == 20, "manual mode keeps time running after reaching 80")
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
		_expect(game.thresholds == [200, 360, 560], "stale same-frame tap cannot spend a second supply")
		_expect(game.state == "battle" and game.tick == frozen_tick, "selecting a card returns immediately without extra input")
		_expect(game.camera.rotation == frozen_camera and not game.fire_held, "card selection preserves view and releases fire")
		game.advance()
		_expect(game.tick == frozen_tick + 1, "resume advances next combat tick")
	else:
		_expect(game.wall == EnemyField.WALL_MAX_HP - fifth.attack_damage and fifth.attack_damage == 35 and game.weapons.score == 55 and not rescued, "omitting only the shot incurs a 35-damage strike and keeps 55")

func _test_save_window_and_brace() -> void:
	game.level = Campaign.FLIP_LEVEL
	game._start()
	_expect(game.encounters.flip_charge == EnemyField.FLIP_CHARGE_MAX and game.encounters.flip_available and game.arena.sections[0].board.visible, "level 3 starts with full flip charge and visible 3D flip boards")
	game._activate("flip_left")
	game.advance()
	_expect(not game.encounters.flip_available and game.encounters.flip_charge == 0 and game.arena.sections[0].board.visible, "consuming flip empties charge while keeping 3D flip boards visible")
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	_expect(not game.hud.regions.has("flip_left") and not game.hud.regions.has("flip_right"), "recharging HUD hides flip buttons and shows charge meter")
	game.encounters._schedule.clear()
	game.encounters.enemies.clear()
	while game.tick <= 151:
		game.advance()
	_expect(not game.encounters.flip_available and game.encounters.flip_charge == 0, "after flip animation ends at 0 charge, flip stays locked")
	game.wall = 500
	game.weapons.score = 0
	var first_start: int = game.tick
	var first_target := _charged("brace-1", 45.0, first_start + rescue_contact_tick + EnemyField.SAVE_WINDOW_TICKS)
	_aim(first_target.weak_center)
	game.fire_tap = true
	var first_save: Dictionary = {}
	for i in range(20):
		game.advance()
		for event in game.last_events:
			if event.kind == "save":
				first_save = event
	_expect(not first_save.is_empty() and int(first_save.get("brace_healed", -1)) == 15, "24-tick save heals +15 wall HP on first trigger")
	_expect(game.wall == 515 and game.weapons.score == 45 and game.encounters.flip_charge == 32, "weak-point save awards +20 kill/hit, +25 save score, +15 HP, and +32 flip charge")
	var brace_ready_tick: int = game.wall_brace_ready
	_expect(brace_ready_tick == int(first_save.tick) + 180, "emergency brace sets 180-tick cooldown")
	var second_start: int = game.tick
	var second_target := _charged("brace-2", -45.0, second_start + rescue_contact_tick + 12)
	_aim(second_target.weak_center)
	game.fire_tap = true
	var second_save: Dictionary = {}
	for i in range(20):
		game.advance()
		for event in game.last_events:
			if event.kind == "save":
				second_save = event
	_expect(not second_save.is_empty() and int(second_save.get("brace_healed", -1)) == 0 and game.wall == 515, "save during 180-tick cooldown cannot farm extra wall HP")
	_expect(game.weapons.score == 90 and game.encounters.flip_charge == 64, "save during brace cooldown still awards +25 score and flip charge")
	while game.tick < brace_ready_tick:
		game.advance()
	var third_start: int = game.tick
	var third_target := _charged("brace-3", 30.0, third_start + rescue_contact_tick + 10)
	_aim(third_target.weak_center)
	game.fire_tap = true
	var third_save: Dictionary = {}
	for i in range(20):
		game.advance()
		for event in game.last_events:
			if event.kind == "save":
				third_save = event
	_expect(not third_save.is_empty() and int(third_save.get("brace_healed", -1)) == 15 and game.wall == 530, "brace heals +15 HP again once 180-tick cooldown elapses")
	_expect(game.encounters.flip_charge == 96, "three weak saves accumulate 96 flip charge")
	var combo_finish: Array[Dictionary] = [{"kind": "goo_blast"}]
	game._settle_combat_events(combo_finish)
	_expect(game.encounters.flip_charge == 100 and game.encounters.flip_available, "reserved combo hook completes flip recharge to 100 and unlocks second flip")
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	_expect(game.hud.regions.has("flip_left") and game.hud.regions.has("flip_right"), "recharged flip restores left/right HUD buttons")
	game._activate("flip_right")
	game.advance()
	_expect(not game.encounters.flip_available and game.encounters.flip_charge == 0, "second flip activation succeeds and drains charge")
	var hook_events: Array[Dictionary] = [
		{"kind": "goo_blast"},
		{"kind": "slip", "first_slip": false},
		{"kind": "slip", "first_slip": true},
		{"kind": "intercept"},
		{"kind": "balloon_drop"},
	]
	game._settle_combat_events(hook_events)
	_expect(game.encounters.flip_charge == 55, "reserved event hooks grant +15 goo_blast, +10 first_slip, +15 intercept, +15 balloon_drop")
	game.level = 1
	game._start()

func _test_auto_supply() -> void:
	game._activate("supply_mode")
	_expect(game.profile.data.auto_supply, "player can turn on auto cards")
	game._start()
	game.weapons.score = 80
	game.advance()
	_expect(game.state == "supply", "auto mode opens cards as soon as 80 threshold is reached")
	game.hud.queue_redraw()
	await process_frame
	var old_tick: int = game.tick
	game.advance()
	_expect(game.tick == old_tick, "auto cards pause the battle")
	game._activate("card_1")
	_expect(game.state == "battle" and game.weapon_title() == "黏著鼻屎" and game.thresholds == [200, 360, 560], "auto card selection equips the upgraded weapon and returns immediately")
	game.advance()
	_expect(game.tick == old_tick + 1, "auto card selection restarts the battle clock")

	game.weapons.score = 600
	game.advance()
	_expect(game.state == "supply" and game.thresholds == [200, 360, 560], "auto mode opens 200 supply first on multi-threshold jump")
	var auto_picked: Array[String] = ["黏著鼻屎"]
	for expected_t in [200, 360, 560]:
		_expect(game.state == "supply" and game.thresholds.front() == expected_t and game.card_options.size() == 3, "auto sequential supply shows 3 cards at %d" % expected_t)
		game.hud.queue_redraw()
		await process_frame
		for c in game.card_options:
			_expect(c not in auto_picked, "auto sequential supply at %d never repeats %s" % [expected_t, c])
		var pick: String = game.card_options[2] if expected_t == 360 and game.card_options[2] != "守翼合約" else game.card_options[0]
		auto_picked.append(pick)
		game._activate("card_2" if pick == game.card_options[2] else "card_0")
	_expect(game.state == "battle" and game.thresholds.is_empty() and auto_picked.size() == 4, "auto mode finishes all 4 sequential supplies and returns to battle")
	game._activate("supply_mode")

func _test_four_stage_supply_and_tactics() -> void:
	game.level = 1
	game._start()
	game.weapons.score = 250
	game.advance()
	_expect(game.state == "battle" and game.upgrade_available() and game.thresholds == [80, 200, 360, 560], "manual mode stays in battle with upgrade button available after crossing 80 and 200")
	game._activate("upgrade")
	_expect(game.state == "supply" and game.thresholds.front() == 80, "manual first claim opens 80 supply")
	game._activate("card_0")
	_expect(game.state == "battle" and game.thresholds == [200, 360, 560] and game.upgrade_available(), "manual mode keeps upgrade_available() true for remaining 200 threshold")
	game._activate("upgrade")
	_expect(game.state == "supply" and game.thresholds.front() == 200 and game.card_options.size() == 3, "manual second claim opens 200 supply")
	game.hud.queue_redraw()
	await process_frame
	game._activate("card_0")
	_expect(game.state == "battle" and game.thresholds == [360, 560] and not game.upgrade_available(), "manual mode clears upgrade_available() once earned thresholds are claimed")

	game.level = Campaign.FLIP_LEVEL
	game._start()
	game.weapons.score = 80
	game._activate("upgrade")
	game._activate("card_0")
	game.wall = 360
	game.weapons.score = 200
	game._activate("upgrade")
	_expect(game.card_options[2] == "工事急修", "emergency repair appears on right slot when wall < 500")
	game.hud.queue_redraw()
	await process_frame
	game._activate("card_2")
	_expect(game.wall == 540 and is_equal_approx(game.wall_damage_scale, 0.8) and "工事急修" in game.weapons.tactics, "emergency repair heals +180 HP and sets 20% wall damage reduction")
	var striker := _charged("repair-d", 0.0, game.tick + 1)
	game.advance()
	game.advance()
	_expect(game.wall == 540 - roundi(float(striker.attack_damage) * 0.8), "wall damage reduction cuts 35-damage strike to 28")

	game.weapons.score = 360
	game._activate("upgrade")
	if game.card_options[2] != "發條過載":
		game._activate("card_0")
		game.weapons.score = 560
		game._activate("upgrade")
	_expect(game.card_options[2] == "發條過載", "clockwork overdrive appears on Lv3 supply")
	game._activate("card_2")
	_expect(is_equal_approx(game.encounters.flip_charge_multiplier, 1.4) and game.encounters.flip_landing_damage == 2, "selecting clockwork overdrive wires multiplier and landing damage to encounters")
	var score_before_flip: int = game.weapons.score
	game.encounters._schedule.clear()
	game.encounters.enemies.clear()
	game.encounters._spawn("flip_kill_s", "S", -50.0, 5.5, game.tick)
	var flip_s: Dictionary = game.encounters.enemies.back()
	game._activate("flip_left")
	var saw_flip_kill := false
	for i in range(90):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "kill" and ev.enemy.id == "flip_kill_s":
				saw_flip_kill = true
	_expect(not flip_s.alive and saw_flip_kill and game.weapons.score == score_before_flip + 20, "clockwork overdrive flip landing kills 2-HP S, emits kill event, and awards score")

	game._start()
	_expect(game.weapons.tactics.is_empty() and is_equal_approx(game.wall_damage_scale, 1.0) and is_equal_approx(game.encounters.flip_charge_multiplier, 1.0) and game.encounters.flip_landing_damage == 0 and game.thresholds == [80, 200, 360, 560], "fresh start/retry clears tactics, wall damage scale, flip overdrive, and restores 4 thresholds")

	for card in game.weapons.FIRST_CARDS + game.weapons.SECOND_CARDS + game.weapons.TACTIC_CARDS:
		_expect(Interface.CARD_TEXT.has(card) and Interface.CARD_TEXT[card].size() == 2, "CARD_TEXT defines 2 lines for %s" % card)
		var slot: int = game.hud._card_slot(card)
		_expect(slot >= 0 and slot <= 3, "_card_slot maps %s to a valid quadrant" % card)
	game.level = 1
	game._start()

func _test_final_wall() -> void:
	game._start()
	game.wall = 1
	game.weapons.score = 70
	var target := _charged("last-right", 45.0, rescue_contact_tick)
	target.scored_hit = true
	_charged("last-left", -45.0, rescue_contact_tick)
	_aim(target.weak_center)
	game.fire_tap = true
	for i in range(20):
		game.advance()
	_expect(game.state == "result" and not game.won and game.wall == 0 and game.weapons.score == 80, "unhandled opposite strike wins over supply and prevents save brace resurrection")
	_expect(not game.last_events.any(func(event): return event.kind == "save"), "loss tick strips save events")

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

func _next_spit_fire_tick() -> int:
	var weapons = game.weapons
	if weapons._cycle.is_empty():
		return maxi(game.tick, int(weapons._ready[0])) + 3
	var start_tick: int = int(weapons._cycle["tick"])
	for off in weapons._cycle["offsets"]:
		var shot_tick := start_tick + int(off)
		if shot_tick >= game.tick:
			return shot_tick
	return maxi(game.tick, int(weapons._ready[0])) + 3

func _aim_at_threat() -> void:
	var fire_tick := _next_spit_fire_tick()
	var best_proj: Dictionary = {}
	var best_land := INF
	for proj in game.encounters.enemy_projectiles:
		if not proj.alive:
			continue
		var dist: float = game.camera.position.distance_to(proj.position)
		var lead_tick: int = fire_tick + roundi(dist / (40.0 / 60.0))
		if lead_tick > int(proj.land_tick):
			continue
		if float(proj.land_tick) < best_land:
			best_land = float(proj.land_tick)
			best_proj = proj
	if not best_proj.is_empty():
		var dist: float = game.camera.position.distance_to(best_proj.position)
		var lead_tick: int = fire_tick + roundi(dist / (40.0 / 60.0))
		var dur := maxi(1, int(best_proj.land_tick) - int(best_proj.born))
		var lt := clampf(float(lead_tick - int(best_proj.born)) / float(dur), 0.0, 1.0)
		var lead_pos: Vector3 = best_proj.origin.lerp(best_proj.target, lt) + Vector3.UP * float(best_proj.arc_height) * sin(PI * lt)
		game.fire_held = true
		_aim(lead_pos)
		return
	var target: Dictionary = {}
	var best_rank := 99
	var best_metric := INF
	for enemy in game.encounters.enemies:
		if not enemy.alive or enemy.state == "falling":
			continue
		if enemy.kind in ["mini", "king"]:
			if not str(enemy.weak).is_empty():
				var rank := 2
				var metric := float(enemy.impact_tick) if int(enemy.impact_tick) >= 0 else 0.0
				if rank < best_rank or (rank == best_rank and metric < best_metric):
					best_rank = rank
					best_metric = metric
					target = enemy
			continue
		var has_weak: bool = not str(enemy.weak).is_empty()
		var charging: bool = int(enemy.impact_tick) >= 0
		var rank := 8
		var metric: float = float(enemy.r)
		if has_weak and charging and int(enemy.impact_tick) - game.tick <= 45:
			rank = 1
			metric = float(enemy.impact_tick)
		elif enemy.kind == "W" and enemy.state == "bugle":
			rank = 3
			metric = float(enemy.state_end)
		elif has_weak and charging:
			rank = 4
			metric = float(enemy.impact_tick)
		elif enemy.kind == "C" and enemy.state == "mortar_charge":
			rank = 5
			metric = float(enemy.state_end)
		elif has_weak:
			rank = 6
			metric = float(enemy.r)
		elif charging:
			rank = 7
			metric = float(enemy.impact_tick)
		if rank < best_rank or (rank == best_rank and metric < best_metric):
			best_rank = rank
			best_metric = metric
			target = enemy
	game.fire_held = not target.is_empty()
	if target.is_empty():
		return
	if not str(target.weak).is_empty():
		if target.kind == "B" and target.state == "fly":
			var dist: float = game.camera.position.distance_to(target.weak_center)
			var dt_ticks: float = float(maxi(0, fire_tick - game.tick)) + dist / (40.0 / 60.0)
			var speed: float = EnemyField.BASE_SPEED["B"] + float(game.level - 1) * 0.025
			if int(target.get("haste_until", -1)) > game.tick:
				speed *= 1.5
			if int(target.get("slow_until", -1)) > game.tick:
				speed *= float(target.get("slow_factor", 1.0))
			var lead_r := maxf(EnemyField.WALL_RADIUS, float(target.r) - speed * dt_ticks / 60.0)
			var lead_y := EnemyField.BALLOON_BASE_Y + EnemyField.BALLOON_BOB_AMP * sin((float(target.get("bob_age", 0)) + dt_ticks) * EnemyField.BALLOON_BOB_RATE) + 1.10
			_aim(EnemyField.world_point(lead_r, float(target.theta), lead_y))
			return
		_aim(target.weak_center)
		return
	var body_h := 1.05 if target.kind == "C" else 1.45
	var point := EnemyField.world_point(target.r, target.theta, target.y + body_h)
	if target.shield_closed:
		var theta := deg_to_rad(float(target.theta))
		point += Vector3(cos(theta), 0.0, sin(theta)) * 0.27
	_aim(point)

func _test_boss_revamp_and_t0_clear() -> void:
	var saved_unlock: int = game.profile.data.highest_unlocked
	var saved_talents: Array = game.profile.data.talents.duplicate()
	game.profile.data.talents = []
	game.profile.data.highest_unlocked = 20

	# 1) Verify boss revamp inside main.advance(): kept barricade, nose slow+extend, trip -> early chest, flywheel wall hit (no splat) & intercept, escort victory gate
	game.level = 10
	game._activate("start")
	game.encounters._schedule.clear()
	game.encounters._spawn_index = 0
	game.encounters.enemies.clear()
	game.encounters.complete = true
	game.encounters.boss_started = true
	game.encounters.boss_tick = game.tick
	game.encounters.total_enemies = 1
	game.encounters.place_barricade(901, EnemyField.world_point(5.6, 0.0, 0.0), 1.4, 600, game.tick)
	game.encounters._spawn("v07_mini", "mini", 0.0, 6.8, game.tick)
	var mini: Dictionary = game.encounters.enemies.back()
	game.encounters._enter(mini, "prep", game.tick, 60)
	game.encounters._update_pose(mini, game.tick)
	game.advance()
	_expect(game.encounters.barricades.size() == 1 and game.encounters.can_place_barricade(EnemyField.world_point(8.0, 15.0, 0.0)), "main.advance() preserves barricades and placement during boss fight")
	game.weapons.request_equip(1, true)
	_aim(EnemyField.world_point(mini.r - 0.51, mini.theta, mini.y + 2.68))
	game.fire_tap = true
	var saw_nose_ext := false
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "boss_nose_extend" and int(ev.get("extended_ticks", 0)) == 30:
				saw_nose_ext = true
	_expect(saw_nose_ext and mini.sidestep_slowed and mini.extension.elbow == 30, "T0 nose eye hit extends mini attack (+30t) and slows next sidestep in main loop")
	game.encounters._enter(mini, "charge", game.tick, 120)
	game.encounters._update_pose(mini, game.tick)
	game.weapons.request_equip(0, true)
	_aim(mini.weak_center)
	game.fire_tap = true
	for i in range(25):
		game.advance()
		if mini.state == "sidestep":
			break
	_expect(mini.state == "sidestep" and int(mini.sidestep_duration) == 206, "Slowed mini sidestep lasts 206 ticks in main loop")
	var wall_before_wheel: int = game.wall
	var saw_flywheel_spawn := false
	for i in range(220):
		game.advance()
		if not saw_flywheel_spawn and game.encounters.enemy_projectiles.any(func(p): return p.alive and p.kind == "flywheel"):
			saw_flywheel_spawn = true
		if saw_flywheel_spawn and not game.encounters.has_active_enemy_projectiles():
			break
	_expect(saw_flywheel_spawn and game.wall == wall_before_wheel - 80 and game.paint_splats.is_empty(), "Unintercepted boss flywheel deals 80 base wall damage without corner paint splat")
	mini.theta = 0.0
	mini.r = 6.5
	mini.hammer = false
	mini.fasteners.elbow = 0
	mini.attack_part = "chest"
	game.encounters._enter(mini, "advance", game.tick, 120)
	game.encounters._update_pose(mini, game.tick)
	var saw_trip := false
	for i in range(25):
		game.advance()
		for ev in game.last_events:
			if ev.kind == "boss_trip":
				saw_trip = true
		if mini.state == "open_chest":
			break
	_expect(saw_trip and mini.state == "open_chest" and mini.weak == "chest" and int(mini.state_end - mini.state_since) == 180 and game.encounters.barricades.is_empty(), "Mini phase-2 rush trips on barricade, consumes it, staggers, and opens chest early with +30t (180t total)")

	# 2) Both revamped bosses (Lv10 mini & Lv20 king) clear cleanly from spawn to victory with empty talents & T0 starting weapons (0 upgrades)
	for boss_level in [10, 20]:
		var expected_kind := "mini" if boss_level == 10 else "king"
		game.level = boss_level
		game._start()
		game.encounters._schedule.clear()
		game.encounters._spawn_index = 0
		game.encounters.enemies.clear()
		game.encounters.complete = true
		game.encounters.boss_started = true
		game.encounters.boss_tick = game.tick
		game.encounters.total_enemies = 1
		game.encounters._spawn("T0-%d-B" % boss_level, expected_kind, -20.0 if expected_kind == "king" else 0.0, 8.0, game.tick)
		var wheel_intercepts := 0
		var escorts_killed := 0
		var boss_killed_tick := -1
		var won_tick := -1
		for step_i in range(4000):
			if game.state == "result":
				won_tick = game.tick
				break
			_aim_at_threat()
			game.advance()
			for ev in game.last_events:
				if ev.kind == "intercept" and ev.get("projectile_kind", "") == "flywheel":
					wheel_intercepts += 1
				elif ev.kind == "kill":
					if ev.enemy.kind == expected_kind:
						boss_killed_tick = game.tick - 1
					elif bool(ev.enemy.get("boss_escort", false)):
						escorts_killed += 1
		_expect(game.state == "result" and game.won and game.wall > 0 and game.thresholds == [80, 200, 360, 560], "Revamped %s (Lv%d) is cleanly defeated with empty talents and T0 starting weapons (wall=%d)" % [expected_kind, boss_level, game.wall])
		_expect(wheel_intercepts >= (2 if expected_kind == "mini" else 4) and escorts_killed == 2 and boss_killed_tick > 0 and won_tick > 0, "T0 %s clear intercepts flywheels (%d) and eliminates both escorts (%d)" % [expected_kind, wheel_intercepts, escorts_killed])

	game._pause()
	game._activate("lobby")
	game.level = 1
	game.profile.data.talents = saved_talents
	game.profile.data.highest_unlocked = saved_unlock

func _test_campaign(level: int) -> bool:
	var initial_failures := failed.size()
	var field = game.encounters
	var expected_boss: String = {10: "mini", 20: "king"}.get(level, "")
	var tick_rate := Engine.physics_ticks_per_second
	game._activate("start")
	_expect(game.state == "battle" and game.level == level and game.tick == 0, "C%d starts from its selected lobby" % level)
	_expect(game.thresholds == [80, 200, 360, 560] and field.flip_available == (level >= Campaign.FLIP_LEVEL) and field.flip_charge == (EnemyField.FLIP_CHARGE_MAX if level >= Campaign.FLIP_LEVEL else 0), "C%d initializes 4-stage supply and flip" % level)
	var waves := 0
	var spawned := 0
	var bosses := 0
	var boss_escorts_spawned := 0
	var kills := 0
	var saves := 0
	var intercepts := 0
	var backlashes := 0
	var goo_blasts := 0
	var first_slips := 0
	var catapults := 0
	var booger_snaps := 0
	var barrel_blasts := 0
	var fever_starts := 0
	var fever_ends := 0
	var first_minion := -1
	var last_minion := -1
	var last_minion_kill := -1
	var minion_ticks := 0
	var boss_parts: Array[String] = []
	var interrupts := {}
	var picked_cards: Array[String] = []
	for iteration in range(10 * 60 * tick_rate):
		if game.state == "result":
			break
		if game.state != "battle":
			_expect(false, "C%d replay interrupted by %s" % [level, game.state])
			return false
		if level != 10 and game.upgrade_available():
			game._activate("upgrade")
			_expect(game.state == "supply" and game.card_options.size() == 3, "C%d opens earned 3-card supply" % level)
			for card in game.card_options:
				_expect(card not in picked_cards, "C%d supply never repeats picked card %s" % [level, card])
			var chosen: String = game.card_options[0]
			picked_cards.append(chosen)
			game._activate("card_0")
			if game.weapons.requested_slot != 0:
				game.weapons.request_equip(0, true)
		if level == Campaign.FLIP_LEVEL and iteration == 0:
			game._activate("flip_left")
		_aim_at_threat()
		var tick: int = game.tick
		game.advance()
		if level == Campaign.FLIP_LEVEL and iteration == 0:
			_expect(not field.flip_available and field.flip_charge == 0, "the first authorized flip is consumed")
		var minion_present := false
		for enemy in field.enemies:
			var ordinary: bool = enemy.kind not in ["mini", "king"]
			if ordinary and (enemy.alive or enemy.death_tick == tick):
				minion_present = true
			if enemy.spawn_tick != tick:
				continue
			spawned += 1
			if ordinary:
				if field.boss_started:
					_expect(bool(enemy.get("boss_escort", false)), "C%d non-escort minion spawned during boss fight at tick %d" % [level, tick])
					boss_escorts_spawned += 1
				else:
					if field.wave_number != waves:
						_expect(field.wave_number == waves + 1, "C%d wave sequence skips after wave %d" % [level, waves])
						waves = field.wave_number
					if first_minion == -1:
						first_minion = tick
					last_minion = tick
			else:
				bosses += 1
				_expect(enemy.kind == expected_boss and field.boss_started and field.boss_tick == tick, "C%d spawns the scheduled boss" % level)
				_expect(tick <= 65 * tick_rate and last_minion_kill >= 0 and last_minion_kill < tick, "C%d boss enters briskly after cleared vanguard" % level)
				_expect(field.flip_available and field.flip_charge == EnemyField.FLIP_CHARGE_MAX and game.arena.sections[0].board.visible, "C%d keeps the available flip active on boss entry" % level)
		if minion_present:
			minion_ticks += 1
			if field.boss_tick == tick:
				_expect(false, "C%d has a live minion at boss entry" % level)
		for event in game.last_events:
			match event.kind:
				"save":
					saves += 1
				"intercept":
					intercepts += 1
				"bugler_backlash":
					backlashes += 1
				"goo_blast":
					goo_blasts += 1
				"slip":
					if bool(event.get("first_slip", false)):
						first_slips += 1
				"poop_catapult":
					catapults += 1
				"booger_snap":
					booger_snaps += 1
				"barrel_blast":
					barrel_blasts += 1
				"kill":
					kills += 1
					if event.enemy.kind in ["mini", "king"]:
						boss_parts.append(event.part)
					elif not bool(event.enemy.get("boss_escort", false)):
						last_minion_kill = tick
				"interrupt":
					if event.enemy.kind in ["mini", "king"]:
						interrupts[event.part] = int(interrupts.get(event.part, 0)) + 1
				"detach":
					if event.enemy.kind in ["mini", "king"]:
						boss_parts.append(event.part)
				"fever_start":
					fever_starts += 1
				"fever_end":
					fever_ends += 1
		if iteration % 60 == 0:
			await process_frame
	print("C%d tick=%d wall=%d score=%d state=%s waves=%d spawned=%d kills=%d saves=%d intercepts=%d backlashes=%d escorts=%d fever=%d/%d skills=%d boss_tick=%d interrupts=%s boss_parts=%s" % [
		level, game.tick, game.wall, game.weapons.score, game.state, waves, spawned, kills, saves,
		intercepts, backlashes, boss_escorts_spawned, fever_starts, fever_ends, game.skill_events,
		field.boss_tick, str(interrupts), str(boss_parts)])
	_expect(game.state == "result" and game.won and game.wall > 0, "C%d survives through real aimed projectiles" % level)
	var base_score := 20 * kills + 25 * saves + 20 * intercepts + 20 * backlashes + 15 * goo_blasts + 10 * first_slips + 15 * catapults + 25 * booger_snaps + 20 * barrel_blasts
	_expect(kills == spawned and spawned == field.total_enemies and game.weapons.score >= base_score and game.weapons.score <= 2 * base_score, "C%d kills and scores the full roster plus combat/fever bonuses (got %d base %d)" % [level, game.weapons.score, base_score])
	_expect(Campaign.wave_count(level) >= 2 and waves == Campaign.wave_count(level), "C%d finishes all scheduled waves" % level)
	_expect(bosses == int(not expected_boss.is_empty()) and field.boss_started == (bosses == 1), "C%d expected boss count" % level)
	if expected_boss == "mini":
		_expect(interrupts == {"elbow": 2}, "two elbow interrupts precede mini disarm")
		_expect(boss_parts == ["elbow", "chest"] and boss_escorts_spawned == 2 and game.thresholds == [80, 200, 360, 560], "waiting to spend upgrades permits the full revamped mini boss fight (with 2 escorts) and victory")
	elif expected_boss == "king":
		_expect(interrupts == {"left_shoulder": 1, "right_shoulder": 1}, "king interrupts each shoulder before it detaches")
		_expect(boss_parts.size() == 3 and boss_parts.has("left_shoulder") and boss_parts.has("right_shoulder") and boss_parts.back() == "pendulum" and boss_escorts_spawned == 2, "king loses both shoulders, spawns 2 escorts, and falls to pendulum")
		_expect(game.thresholds.is_empty() and picked_cards.size() == 4, "C20 claims all 4 non-repeating upgrades")
	else:
		_expect(field.boss_tick == -1 and boss_escorts_spawned == 0, "C%d finishes as a normal battle" % level)
		_expect(game.thresholds.is_empty() and picked_cards.size() == 4, "C%d claims all 4 non-repeating upgrades" % level)
	game._load_profile()
	_expect(game.profile_error.is_empty() and game.profile.data.highest_unlocked == mini(Campaign.LEVEL_NAMES.size(), level + 1), "C%d persists exactly the next unlock" % level)
	return failed.size() == initial_failures

func _test_talents_and_retry() -> void:
	game._activate("skip")
	game._activate("next")
	_expect(game.state == "result" and game.level == Campaign.LEVEL_NAMES.size(), "final victory has no next level")
	game._activate("retry")
	_expect(game.state == "battle" and game.level == Campaign.LEVEL_NAMES.size() and game.wall == EnemyField.WALL_MAX_HP and game.weapons.score == 0, "final retry starts fresh on the same level")
	_expect(game.combo == 0 and is_zero_approx(game.fever) and game.fever_until == -1 and game.fever_cooldown_until == -1 and game.skill_events == 0 and not game.weapons.fever_active, "final retry clears combo, fever, cooldown, and skill_events")
	_expect(game.thresholds == [80, 200, 360, 560] and game.weapons.tactics.is_empty() and is_equal_approx(game.wall_damage_scale, 1.0) and game.weapon_title() == "嘴吐口水" and game.encounters.flip_available, "retry restores 4-stage supplies, loadout, tactics, wall damage scale and the opening flip")
	for title in ["彈指鼻屎", "大便炸彈", "嘴吐口水"]:
		game._activate("switch")
		game.advance()
		_expect(game.weapon_title() == title, "retry makes %s available at its base level" % title)
	game._pause()
	game._activate("lobby")
	game._activate("talents")
	game._load_profile()
	var earned_pts: int = game.profile.earned_points()
	_expect(earned_pts >= 3 and game.profile.available_points() == earned_pts, "milestones plus earned stars grant expected talent points (got %d)" % earned_pts)
	game._activate("talent_pierce")
	game._activate("talent_part_pierce")
	game._activate("talent_slick_master")
	_expect(game.profile.data.talents == ["pierce", "part_pierce", "slick_master"], "penetration and poop talents can be picked")
	game._activate("talent_part_pierce")
	game._activate("talent_fast_flip")
	_expect(game.profile.data.talents == ["pierce", "slick_master", "fast_flip"], "refunded point can make a multi-branch mixed allocation")
	game._activate("talent_pierce")
	game._activate("talent_slick_master")
	game._activate("talent_fast_flip")
	game._activate("talent_stumble")
	game._activate("talent_follow_up")
	game._activate("back")
	game._activate("settings")
	game._activate("motion")
	game._load_profile()
	_expect(game.profile.data.talents == ["stumble", "follow_up"] and game.profile.data.reduced_motion, "control branch and low motion survive reload")
	game._activate("back")
	game._activate("start")
	_expect(game.weapons._talents == ["stumble", "follow_up"], "new run snapshots saved allocation")

func _check_ui_regions_clean(screen_label: String) -> void:
	var bounds := Rect2(Vector2.ZERO, game.hud.size + Vector2(0.5, 0.5))
	var names: Array = game.hud.regions.keys()
	_expect(not names.is_empty(), "%s exposes interactive UI regions" % screen_label)
	for i in range(names.size()):
		var a_name: String = names[i]
		var a_rect: Rect2 = game.hud.regions[a_name]
		_expect(bounds.encloses(a_rect), "%s button %s stays inside 4:3 frame without clipping (rect=%s bounds=%s)" % [screen_label, a_name, str(a_rect), str(bounds)])
		for j in range(i + 1, names.size()):
			var b_name: String = names[j]
			var b_rect: Rect2 = game.hud.regions[b_name]
			_expect(not a_rect.intersects(b_rect), "%s buttons %s and %s never overlap" % [screen_label, a_name, b_name])

func _test_v210_talents_stars_and_ui() -> void:
	var saved_data: Dictionary = game.profile.data.duplicate(true)
	var saved_level: int = game.level
	var saved_page: int = game.level_page

	# 1. Verify slick_master + triple_pile wiring in main._start() and main.advance()
	game.profile.data.highest_unlocked = 5
	game.profile.data.left_kill = true
	game.profile.data.right_kill = true
	game.profile.data.mini_disarmed = true
	for idx in range(12):
		game.profile.data.level_stars[idx] = 2
	game.profile.data.talents = ["slick_master", "triple_pile", "fast_flip", "clutch_brace"]
	game.level = Campaign.FLIP_LEVEL
	game._start()
	_expect(game.encounters.max_barricades == 3 and is_equal_approx(game.encounters.slick_knockback, 1.8) and game.encounters.slick_damage == 1, "slick_master and triple_pile wire into encounters on _start()")
	_expect(is_equal_approx(game.encounters.flip_charge_multiplier, 1.35) and is_equal_approx(game.fever, 15.0), "fast_flip sets 1.35x flip charge and 15% starting fever on _start()")

	# Clockwork Overdrive stacks additively on top of fast_flip (1.35 + 0.4 = 1.75)
	game._select(game.weapons.CLOCKWORK_OVERDRIVE)
	_expect(is_equal_approx(game.encounters.flip_charge_multiplier, 1.75), "Clockwork Overdrive stacks with fast_flip to 1.75x instead of overwriting")

	# Verify lethal slick_master slip updates last_kill_tick and score cleanly inside main.advance()
	var hold_schedule: Array[Dictionary] = [{"tick": 999999, "kind": "D", "theta": 55.0, "wave": 1, "elite": false}]
	game.encounters._schedule = hold_schedule.duplicate(true)
	game.encounters._spawn_index = 0
	game.encounters.enemies.clear()
	game.encounters.complete = false
	game.encounters.place_barricade(701, EnemyField.world_point(6.5, 0.0, 0.0), 1.4, 300, game.tick)
	game.encounters.barricades[0].state = "slick"
	game.encounters._spawn("v210_slip_kill", "D", 0.0, 6.5, game.tick)
	var slip_victim: Dictionary = game.encounters.enemies.back()
	slip_victim.hp = 1
	var score_before_slip: int = game.weapons.score
	game.advance()
	_expect(game.state == "battle" and not slip_victim.alive and game.last_kill_tick == game.tick - 1 and game.weapons.score == score_before_slip + 30, "lethal slick_master slip in main.advance() kills enemy, updates last_kill_tick, and scores +30")

	# Verify clutch_brace (+30 HP and 90t cooldown)
	game.wall = 500
	game.wall_brace_ready = 0
	var brace_t0: int = game.tick
	_settle_events([{"kind": "save", "theta": 0.0}])
	_expect(game.wall == 530 and game.wall_brace_ready == brace_t0 + 90, "clutch_brace heals +30 HP and sets 90-tick cooldown")
	_settle_events([{"kind": "save", "theta": 0.0}])
	_expect(game.wall == 530, "clutch_brace does not heal again during 90-tick cooldown")
	while game.state == "battle" and game.tick < brace_t0 + 90:
		game.advance()
	_expect(game.tick == brace_t0 + 90, "battle clock advances cleanly through 90-tick clutch_brace cooldown")
	_settle_events([{"kind": "save", "theta": 0.0}])
	_expect(game.wall == 560, "clutch_brace heals +30 HP again after 90 ticks")

	# Returning to lobby zeroes fever even when fast_flip is equipped
	game._pause()
	game._activate("lobby")
	_expect(is_zero_approx(game.fever), "returning to lobby zeroes fever even with fast_flip equipped")

	# 2. Verify 3-star + best_scores recording and non-regression through _finish()
	game.profile.data.level_stars[0] = 0
	game.profile.data.best_scores[0] = 0
	game.level = 1
	game._start()
	game.wall = 500
	game.skill_events = 8
	game.weapons.score = 1350
	game.won = true
	game._finish()
	_expect(game.last_stars == 3 and game.profile.data.level_stars[0] == 3 and game.profile.data.best_scores[0] == 1350, "_finish() records 3 stars and best score on Lv1 win")
	# Render _result() screen after skipping victory animation and verify zero overlap/clipping
	game._activate("skip")
	game.hud.queue_redraw()
	await process_frame
	_check_ui_regions_clean("result_screen")
	_expect(game.hud.regions.has("lobby") and game.hud.regions.has("retry") and game.hud.regions.has("next"), "result screen renders lobby, retry, and next buttons cleanly")

	# Lower score & star replay must NOT downgrade level_stars or best_scores
	game._activate("retry")
	game.wall = 300
	game.skill_events = 2
	game.weapons.score = 500
	game.won = true
	game._finish()
	_expect(game.last_stars == 1 and game.profile.data.level_stars[0] == 3 and game.profile.data.best_scores[0] == 1350, "worse replay preserves higher 3 stars and 1350 best score")

	# 3. Verify _lobby() and _talents() 4:3 UI draw cleanly with zero overlap/clipping and keyboard nav works across 8 nodes
	game._activate("skip")
	game._activate("lobby")
	game.hud.queue_redraw()
	await process_frame
	_check_ui_regions_clean("lobby_screen")
	game._activate("talents")
	game.profile.data.talents = []
	game.hud.queue_redraw()
	await process_frame
	_check_ui_regions_clean("talents_screen_tier1")
	_expect(game.hud.regions.has("talent_pierce") and game.hud.regions.has("talent_stumble") and game.hud.regions.has("talent_slick_master") and game.hud.regions.has("talent_fast_flip") and game.hud.regions.has("back"), "talents screen exposes all 4 tier-1 branches and back button")

	# Equip all 4 tier-1 talents to check all 8-node state combinations + tier-2 interactive regions
	game.profile.data.talents = ["pierce", "stumble"]
	game.hud.queue_redraw()
	await process_frame
	_check_ui_regions_clean("talents_screen_mixed")
	_expect(game.hud.regions.has("talent_part_pierce") and game.hud.regions.has("talent_follow_up"), "equipping tier-1 unlocks tier-2 interactive regions without overlap")
	var up_key := InputEventKey.new()
	up_key.physical_keycode = KEY_UP
	up_key.pressed = true
	game._input(up_key)
	game._input(up_key)
	var right_key := InputEventKey.new()
	right_key.physical_keycode = KEY_RIGHT
	right_key.pressed = true
	game._input(right_key)
	_expect(game.menu_focus.begins_with("talent_"), "keyboard menu navigation moves focus onto 8-node talent cards (got %s)" % game.menu_focus)
	game._activate("back")

	# Restore clean profile state for subsequent campaign runs
	game.profile.data = saved_data
	game._save_profile()
	game.level = saved_level
	game.level_page = saved_page
	game._transition("lobby")

func _aim(point: Vector3) -> void:
	var difference: Vector3 = point - game.camera.position
	game.yaw = rad_to_deg(atan2(difference.x, -difference.z))
	game.pitch = rad_to_deg(atan2(difference.y, Vector2(difference.x, difference.z).length())) - rad_to_deg(atan(0.12 * tan(PI / 6.0)))
	game._set_view()
