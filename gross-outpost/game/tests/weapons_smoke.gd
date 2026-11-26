extends SceneTree

const Encounters := preload("res://encounters.gd")
const Weapons := preload("res://weapons.gd")
const EYE := Vector3(0, 1.65, 0)

var failures := 0
var encounters := Encounters.new()
var weapons := Weapons.new()

func _initialize() -> void:
	_basic_spit()
	_card_routes()
	_four_stage_cards()
	_weapon_output()
	_nose_control()
	_booger_snap()
	_bomb_placements()
	_dodged_bomb()
	_committed_burst()
	_piercing_spit()
	_follow_up()
	_sticky_bounce()
	_goo_blast()
	_strong_glue()
	_mud_slick()
	_katamari_corn_and_barrels()
	_phlegm_splash()
	_blast_occlusion()
	_blast_weak_point()
	_blast_shieldless_shoulder()
	_save_window()
	_boss_interrupt()
	_enclosed_wall()
	_merc_timing()
	_merc_priority()
	_balloon_weapons()
	_mortar_and_intercept()
	_bugler_weapons()
	_bell_weapons_and_priority()
	_boss_three_weapons()
	_prank_fever_weapons()
	_v210_talent_effects()
	if failures == 0:
		print("Weapon smoke checks passed")
	quit(0 if failures == 0 else 1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _start(talents: Array = []) -> void:
	encounters.reset(1)
	weapons.reset(talents)

func _spawn(id: String, kind: String, angle: float, radius: float) -> Dictionary:
	encounters._spawn(id, kind, angle, radius, 0)
	return encounters.enemies.back()

func _step(tick: int, fire: bool = false, direction: Vector3 = Vector3.FORWARD) -> Array[Dictionary]:
	return weapons.step(tick, EYE, direction.normalized(), fire, encounters)

func _events_of(events: Array[Dictionary], kind: String) -> Array[Dictionary]:
	return events.filter(func(event: Dictionary) -> bool: return event.kind == kind)

func _basic_spit() -> void:
	_start()
	var enemy := _spawn("D", "D", 0, 5)
	_check(enemy.hp == 3, "Level 1 drum soldier starts with 3 HP")
	_check(weapons.cards(80, 1) == ["口水連發", "黏著鼻屎", "加厚大便"], "First card order at 80")
	for tick in range(46):
		var events := _step(tick, tick % 11 == 0)
		if tick == 0:
			_check(_events_of(events, "prepare").size() == 1, "Basic shot prepares on acceptance")
		elif tick == 3:
			_check(_events_of(events, "fire").size() == 1 and weapons.projectiles[0].distance == 0 and is_equal_approx(weapons.projectiles[0].radius, 0.048), "First sweep follows launch tick with T0 spit radius")
		elif tick == 10:
			_check(enemy.alive and enemy.hp == 2 and is_equal_approx(enemy.r, 5.38) and weapons.score == 10, "First basic spit hit deals 1 damage without killing and pushes back 0.38 m")
		elif tick == 22:
			_check(enemy.alive and enemy.hp == 1 and is_equal_approx(enemy.r, 5.38), "Second spit within 18-tick knockback cooldown deals 1 damage without extra push")
		elif tick == 33:
			_check(not enemy.alive and weapons.score == 20, "Third basic body shot finishes an early drum soldier")
	_check(weapons.score == 20, "Extra shots cannot reward a defeated enemy twice")
	_start(["stumble"])
	var walker := _spawn("D_stumble", "D", 0, 5.0)
	var stumble_events := _single_shot()
	_check(walker.alive and walker.hp == 2 and is_equal_approx(walker.r, 5.38) and _events_of(stumble_events, "stumble").size() == 1, "First spit hit triggers knockback and stumble eligibility without killing Lv1 D")
	for weak_case in [["D", "charge", "chest"], ["S", "compress", "chin"]]:
		_start()
		var target := _spawn("weak_" + weak_case[0], weak_case[0], 0, 5.2)
		encounters._enter(target, weak_case[1], 0, 60)
		encounters._update_pose(target, 0)
		var weak_events := _single_shot(EYE.direction_to(target.weak_center))
		_check(not target.alive and _events_of(weak_events, "kill").size() == 1, "Direct spit weak-point hit still one-shots %s %s" % [weak_case[0], weak_case[2]])

func _equip_tier(slot: int, tier: int) -> void:
	for i in range(slot):
		weapons.request_switch()
	if tier > 0:
		weapons.select_card(Weapons.FIRST_CARDS[slot])
	if tier == 2:
		weapons.select_card(Weapons.SECOND_CARDS[slot])

func _card_routes() -> void:
	_start()
	for title in ["嘴吐口水", "彈指鼻屎", "大便炸彈", "嘴吐口水"]:
		_check(weapons.title() == title and weapons.ready(0), "All three starting weapons can be equipped")
		weapons.request_switch()
	for first in range(3):
		for second in range(3):
			_start()
			weapons.request_switch()
			weapons.select_card(Weapons.FIRST_CARDS[first])
			_check(weapons.slot == first and weapons.title() == Weapons.FIRST_CARDS[first], "First card equips its upgraded weapon")
			var card: String = Weapons.SECOND_CARDS[second] if second == first else Weapons.FIRST_CARDS[second]
			var offered_200 := weapons.cards(200, 1)
			var offered_360 := weapons.cards(360, 1)
			_check(offered_200.size() == 3 and offered_200[0] == Weapons.SECOND_CARDS[first] and Weapons.is_tactic_card(offered_200[2]), "Second hand follows 3-column rule with T2 on left and tactic on right")
			_check(card in offered_200 or card in offered_360, "Both same-weapon and cross-weapon upgrades appear across hands 2-3")
			weapons.request_switch()
			weapons.select_card(card)
			_check(weapons.slot == second and weapons.title() == card, "Second card equips its upgraded weapon")
			var shots: Array[Dictionary] = []
			for tick in range(36):
				shots.append_array(_events_of(_step(tick, tick == 0), "fire"))
			_check(not shots.is_empty() and shots[0].slot == second and shots[0].level == (2 if second == first else 1), "Selected card changes the next real shot")

func _four_stage_cards() -> void:
	for c in Weapons.TACTIC_CARDS:
		_check(Weapons.is_tactic_card(c), "%s is identified as a tactic card" % c)
	for c in Weapons.FIRST_CARDS + Weapons.SECOND_CARDS:
		_check(not Weapons.is_tactic_card(c), "%s is not identified as a tactic card" % c)

	for lv in range(1, 21):
		_start()
		weapons.select_card("口水連發")
		var seen_right: Array[String] = []
		for threshold in [200, 360, 560]:
			var hand := weapons.cards(threshold, lv, Encounters.WALL_MAX_HP)
			_check(hand.size() == 3, "Lv %d threshold %d offers exactly 3 cards" % [lv, threshold])
			_check(hand[0] != hand[1] and hand[0] != hand[2] and hand[1] != hand[2], "Lv %d threshold %d offers 3 distinct cards" % [lv, threshold])
			_check(hand[0] == "五連吐", "Lv %d threshold %d prioritizes first-route T2 on left" % [lv, threshold])
			_check(not Weapons.is_tactic_card(hand[1]) and hand[1] != "口水連發" and hand[1] != "五連吐", "Lv %d threshold %d offers another weapon line in middle" % [lv, threshold])
			_check(Weapons.is_tactic_card(hand[2]), "Lv %d threshold %d offers a tactic card on right" % [lv, threshold])
			seen_right.append(hand[2])
		_check(Weapons.CONTRACT in seen_right, "Contract can appear on level %d (got %s)" % [lv, seen_right])
		if lv < 3:
			_check(Weapons.CLOCKWORK_OVERDRIVE not in seen_right, "Clockwork overdrive never appears before level 3 (lv %d)" % lv)
		else:
			_check(Weapons.CLOCKWORK_OVERDRIVE in seen_right, "Clockwork overdrive appears on level %d (got %s)" % [lv, seen_right])

	for lv in [1, 2]:
		_start()
		weapons.select_card("口水連發")
		for t in [Weapons.CONTRACT, Weapons.CORN_SHRAPNEL, Weapons.PHLEGM_SPLASH, Weapons.STRONG_GLUE]:
			weapons.select_card(t, -1 if t == Weapons.CONTRACT else 0)
		var fallback_hand := weapons.cards(200, lv, Encounters.WALL_MAX_HP)
		_check(Weapons.CLOCKWORK_OVERDRIVE not in fallback_hand and fallback_hand[2] == Weapons.EMERGENCY_REPAIR, "Lv %d excludes Clockwork Overdrive even under exhaustion" % lv)

	_start()
	weapons.select_card("口水連發")
	var low_wall := weapons.cards(200, 5, 499)
	_check(low_wall[2] == Weapons.EMERGENCY_REPAIR, "Emergency repair takes right-slot priority when wall_hp < 500")
	var full_wall := weapons.cards(200, 5, 500)
	_check(full_wall[2] != Weapons.EMERGENCY_REPAIR, "Emergency repair is not prioritized at wall_hp == 500")
	weapons.select_card(Weapons.EMERGENCY_REPAIR)
	var after_repair := weapons.cards(360, 5, 300)
	_check(Weapons.EMERGENCY_REPAIR not in after_repair, "Owned emergency repair never repeats even when wall drops again")

	_start()
	var picked: Array[String] = []
	var hand1 := weapons.cards(80, 4, 600)
	picked.append(hand1[0])
	weapons.select_card(hand1[0])
	for threshold in [200, 360, 560]:
		var hand := weapons.cards(threshold, 4, 600)
		for card in hand:
			_check(card not in picked, "Threshold %d never repeats already-owned card %s" % [threshold, card])
		var pick: String = hand[2] if threshold == 360 else hand[0]
		picked.append(pick)
		weapons.select_card(pick, -1 if pick == Weapons.CONTRACT else 0)
	_check(picked.size() == 4, "Four distinct cards picked across 4 thresholds")

	_start()
	for r in range(3):
		weapons.select_card(Weapons.FIRST_CARDS[r])
		weapons.select_card(Weapons.SECOND_CARDS[r])
	var maxed_hand := weapons.cards(560, 5, 600)
	_check(maxed_hand.size() == 3 and maxed_hand[0] != maxed_hand[1] and maxed_hand[0] != maxed_hand[2] and maxed_hand[1] != maxed_hand[2], "All-maxed weapons fall back to 3 distinct tactic cards")
	for c in maxed_hand:
		_check(Weapons.is_tactic_card(c), "All-maxed fallback card %s is a tactic card" % c)

func _weapon_output() -> void:
	var mouth_volley := [[3], [3, 8, 13], [3, 7, 11, 15, 19]]
	var intervals := [[11, 24, 28], [18, 15, 12], [120, 105, 90]]
	var expected_radii := [[0.048, 0.065, 0.090], [0.065, 0.065, 0.065], [0.070, 0.070, 0.070]]
	for slot in range(3):
		var prev_count := 0
		for tier in range(3):
			_start()
			_equip_tier(slot, tier)
			var shots: Array[int] = []
			var expected: Array[int] = []
			var offsets: Array = mouth_volley[tier] if slot == Weapons.MOUTH else [3]
			var period: int = intervals[slot][tier]
			for tick in range(183):
				var ready := weapons.ready(tick)
				var progress := weapons.cooldown_progress(tick)
				var events := _step(tick, true)
				var prepared := not _events_of(events, "prepare").is_empty()
				_check(ready == prepared and is_equal_approx(progress, 1.0) == prepared, "HUD matches held-fire availability at tick %d for %s" % [tick, weapons.title()])
				for event in _events_of(events, "fire"):
					_check(event.slot == slot and event.level == tier and is_equal_approx(event.radius, expected_radii[slot][tier]), "Fire event identifies the equipped weapon, upgrade and radius")
					shots.append(tick)
				if tick % period in offsets:
					expected.append(tick)
			_check(shots == expected, "Actual sustained fire ticks for %s" % weapons.title())
			if tier > 0:
				_check(shots.size() >= prev_count, "Higher tiers never lose sustained fire count for %s" % weapons.title())
			prev_count = shots.size()

func _single_shot(direction := Vector3.FORWARD) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for tick in range(96):
		events.append_array(_step(tick, tick == 0, direction))
	_check(_events_of(events, "fire").size() == 1, "One tap releases exactly one projectile")
	return events

func _nose_control() -> void:
	for tier in [0, 1, 2]:
		_start()
		_equip_tier(Weapons.NOSE, tier)
		var enemy := _spawn("nose_target", "D", 0, 8)
		var events := _single_shot()
		var expected_damage := 1
		var expected_duration := 60 if tier == 0 else 90
		var expected_slow := 0 if tier == 0 else 120
		_check(enemy.alive and enemy.hp == 3 - expected_damage and is_equal_approx(enemy.r, 8.0), "Nose tier %d deals %d damage without knockback or premature kill" % [tier, expected_damage])
		var sticky := _events_of(events, "sticky")
		_check(sticky.size() == 1 and enemy.sticky_until == sticky[0].tick + expected_duration and enemy.sticky_slow_duration == expected_slow and weapons.score == 10, "Nose tier %d glues for %d ticks with post-glue slow %d" % [tier, expected_duration, expected_slow])
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var kill_target := _spawn("nose_kill_d", "D", 0, 8)
	for shot_idx in range(3):
		var start_tick := shot_idx * 20
		for tick in range(start_tick, start_tick + 20):
			_step(tick, tick == start_tick, EYE.direction_to(Encounters.world_point(8.0, 0.0, 0.75)))
	_check(not kill_target.alive and kill_target.hp == 0 and weapons.score == 20, "Three T0 nose shots aimed at lower/mid body defeat a 3-HP drum soldier")
	for weak_case in [["D", "charge", "chest"], ["S", "compress", "chin"], ["C", "mortar_charge", "breech"]]:
		_start()
		_equip_tier(Weapons.NOSE, 0)
		var weak_target := _spawn("nose_weak_" + weak_case[0], weak_case[0], 0, 6.0)
		encounters._enter(weak_target, weak_case[1], 0, 60)
		encounters._update_pose(weak_target, 0)
		var weak_ev := _single_shot(EYE.direction_to(weak_target.weak_center))
		_check(not weak_target.alive and _events_of(weak_ev, "kill").size() == 1, "T0 nose hitting %s %s weak point one-shots it" % [weak_case[0], weak_case[2]])
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var shield_weak := _spawn("nose_weak_h", "H", 0, 5.2)
	encounters._enter(shield_weak, "charge", 0, 60)
	encounters._update_pose(shield_weak, 0)
	var detach_ev := _single_shot(EYE.direction_to(shield_weak.weak_center))
	_check(shield_weak.alive and not shield_weak.shielded and _events_of(detach_ev, "detach").size() == 1, "T0 nose hitting H shoulder weak point detaches its shield")
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var low_hp := _spawn("low_hp", "D", 0, 8)
	low_hp.hp = 1
	low_hp.sticky_until = 80
	var repeat_events := _single_shot()
	_check(not low_hp.alive and low_hp.hp == 0 and _events_of(repeat_events, "kill").size() == 1 and _events_of(repeat_events, "sticky").is_empty(), "T0 nose finishes a 1-HP already-sticky target without double-gluing")
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var spit_victim := _spawn("vuln_spit", "D", 0, 8)
	spit_victim.hp = 4
	_single_shot()
	_check(spit_victim.hp == 3 and spit_victim.sticky_until > 14, "T0 nose deals 1 damage and primes enemy with glue")
	weapons.request_equip(Weapons.MOUTH, true)
	for tick in range(18, 40):
		_step(tick, tick == 18)
	_check(spit_victim.alive and spit_victim.hp == 1, "Spit deals +1 sticky vulnerability damage (2 total) to glued enemy")
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var bomb_victim := _spawn("vuln_bomb", "H", 0, 6.0)
	bomb_victim.hp = 10
	_single_shot()
	_check(bomb_victim.hp == 10 and bomb_victim.sticky_until > 20, "T0 nose glues shielded H without damaging it")
	weapons.request_equip(Weapons.BOMB, true)
	var blast_events: Array[Dictionary] = []
	for tick in range(20, 75):
		blast_events.append_array(_step(tick, tick == 20))
	var recovery := _events_of(blast_events, "blast_recovery")
	var goo := _events_of(blast_events, "goo_blast")
	_check(bomb_victim.alive and bomb_victim.hp == 2 and is_equal_approx(bomb_victim.r, 8.0) and recovery.size() == 1 and recovery[0].broke_sticky and goo.size() == 1, "T0 Katamari bomb scoops sticky H to r=8.0 and deals 3 + 2(katamari) + 3(goo_blast) = 8 damage")
	_start()
	_equip_tier(Weapons.NOSE, 1)
	var slowed := _spawn("slow_target", "D", 0, 12.0)
	var glue_tick := -1
	for tick in range(1, 240):
		encounters.step(tick)
		for event in _events_of(_step(tick, tick == 1), "sticky"):
			glue_tick = event.tick
		if glue_tick >= 0:
			var expiry := glue_tick + 90
			if tick == expiry:
				_check(slowed.slow_until == expiry + 120 and is_equal_approx(slowed.slow_factor, 0.6), "T1 nose expiry applies 120-tick 40% slow")
			elif tick == expiry + 1:
				var expected_step := (Encounters.BASE_SPEED["D"] * 0.6) / 60.0
				var prev_r: float = 12.0 - float(glue_tick) * Encounters.BASE_SPEED["D"] / 60.0 - expected_step
				_check(is_equal_approx(slowed.r, prev_r - expected_step), "Slowed enemy moves at 60% speed")
			elif tick == expiry + 120:
				_check(is_equal_approx(slowed.slow_factor, 1.0), "Post-glue slow expires back to full speed after 120 ticks")

func _booger_snap() -> void:
	# 1. Two ground enemies within 7.0m snap together to polar midpoint outside wall and take 3 slam damage each
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var left_d := _spawn("snap_a", "D", -25.0, 5.0)
	var right_s := _spawn("snap_b", "S", 25.0, 5.0)
	for tick in range(20):
		_step(tick, tick == 0, EYE.direction_to(Encounters.world_point(left_d.r, left_d.theta, 1.2)))
	_check(left_d.alive and left_d.hp == 2 and weapons.booger_anchor_id == "snap_a", "First direct nose shot sets booger anchor on D")
	var snap_events: Array[Dictionary] = []
	for tick in range(20, 45):
		snap_events.append_array(_step(tick, tick == 20, EYE.direction_to(Encounters.world_point(right_s.r, right_s.theta, 1.2))))
	var snaps := _events_of(snap_events, "booger_snap")
	_check(snaps.size() == 1 and not left_d.alive and not right_s.alive and weapons.booger_anchor_id.is_empty(), "Second nose shot within 7.0m triggers booger_snap, kills both D and S, and clears anchor")
	_check(left_d.r >= Encounters.WALL_RADIUS + 0.34 and right_s.r >= Encounters.WALL_RADIUS + 0.34, "Polar midpoint keeps snapped wing enemies strictly outside wall")
	_check(weapons.score == 65, "Booger snap awards 20 + 20 enemy kills + 25 snap bonus = 65 (got %d)" % weapons.score)

	# 2. Snapping into a closed-shield charging H cracks open its shield (via bell_stun_until) and triggers save
	_start()
	_equip_tier(Weapons.NOSE, 0)
	var grunt := _spawn("snap_grunt", "D", -10.0, 6.2)
	grunt.hp = 5
	var shield_h := _spawn("snap_shield", "H", 8.0, 4.9)
	encounters._enter(shield_h, "charge", 0, 42)
	encounters._update_pose(shield_h, 0)
	for tick in range(20):
		_step(tick, tick == 0, EYE.direction_to(Encounters.world_point(grunt.r, grunt.theta, 1.2)))
	var crack_events: Array[Dictionary] = []
	for tick in range(20, 45):
		encounters.step(tick)
		crack_events.append_array(_step(tick, tick == 20, EYE.direction_to(Encounters.world_point(shield_h.r, shield_h.theta, 1.2))))
	_check(_events_of(crack_events, "booger_snap").size() == 1 and _events_of(crack_events, "save").size() == 1, "Snapping into imminent charging H emits booger_snap and save")
	_check(shield_h.alive and shield_h.hp == 3 and not shield_h.shield_closed and shield_h.weak == "shoulder", "Booger snap pierces closed shield for 3 dmg and holds shield open with exposed shoulder")

func _bomb_placements() -> void:
	for tier in range(3):
		_start()
		_equip_tier(Weapons.BOMB, tier)
		var enemy := _spawn("at_wall", "D", 25, Encounters.WALL_RADIUS)
		enemy.hp = 12
		var foot := Encounters.world_point(enemy.r, enemy.theta, 0)
		var expected_end := Encounters.world_point(Encounters.WALL_RADIUS + [2.0, 2.5, 3.0][tier], enemy.theta, 0)
		var aim := EYE.direction_to(foot + Vector3.UP * 1.45)
		var preview := weapons.bomb_preview(EYE, aim, encounters)
		_check(preview.valid and preview.part == "body" and preview.position.is_equal_approx(foot) and preview.end_position.is_equal_approx(expected_end) and is_equal_approx(preview.radius, [1.4, 1.8, 2.2][tier]), "Bomb preview reports start landing and bowling endpoint for tier %d" % tier)
		var events := _single_shot(aim)
		var blasts := _events_of(events, "blast")
		_check(blasts.size() == 1 and blasts[0].part == "ground" and blasts[0].position.is_equal_approx(expected_end) and is_equal_approx(blasts[0].radius, [1.8, 2.4, 3.0][tier]), "Each tier bowls outward and explodes at endpoint")
		_check(enemy.hp == 12 - 2 - [3, 4, 6][tier], "Enemy takes 2 bowling roll damage plus tier endpoint splash damage")
		_check(encounters.barricades.size() == 1, "Bomb places one barricade at bowling endpoint")
		if not encounters.barricades.is_empty() and not blasts.is_empty():
			var pile := encounters.barricades[0]
			_check(pile.position.is_equal_approx(expected_end) and is_equal_approx(pile.radius, [1.4, 1.8, 2.2][tier]) and pile.expires == blasts[0].tick + [240, 300, 360][tier] and pile.state == "solid", "Barricade footprint, state, endpoint position and duration match the tier")

	var point := Encounters.world_point(15.0, 22.0, 0.0)
	var wall := Encounters.world_point(4.15, -12.0, 0.8)
	for shot in [[Vector3.FORWARD, "ground", 13.0], [EYE.direction_to(point), "ground", 16.0], [EYE.direction_to(wall), "wall", 0.0], [Vector3.BACK, "wall", 0.0], [Vector3(0, 0.46, -1), "ground", 0.0]]:
		_start()
		_equip_tier(Weapons.BOMB, 0)
		var preview := weapons.bomb_preview(EYE, shot[0], encounters)
		var all_ev := _single_shot(shot[0])
		var impacts := _events_of(all_ev, "impact")
		var blasts := _events_of(all_ev, "blast")
		_check(impacts.size() == 1 and impacts[0].part == shot[1] and blasts.size() == 1, "Throw resolves initial impact on the swept surface")
		_check(preview.part == shot[1] and preview.valid == (shot[2] > 0.0), "Bomb preview validity matches swept surface")
		if shot[2] == 0.0:
			_check(encounters.barricades.is_empty(), "Fortifications, rear and out-of-field shots cannot place a barricade")
		elif not blasts.is_empty():
			_check(encounters.barricades.size() == 1 and encounters.barricades[0].position.is_equal_approx(blasts[0].position), "Open-ground barricade is centered on the bowling endpoint blast")
			_check(preview.end_position.is_equal_approx(blasts[0].position) and is_equal_approx(preview.radius, 1.4), "Ground bomb preview end_position matches actual endpoint and radius")
			_check(absf(blasts[0].position.length() - float(shot[2])) < 0.2, "Forward and downward throws roll to expected playable ranges")
			if shot[2] > 14.0:
				_check(blasts[0].position.normalized().is_equal_approx(point.normalized()), "Aimed ground throw preserves the reticle bearing")
	_start()
	_equip_tier(Weapons.BOMB, 0)
	encounters.boss_started = true
	_check(weapons.bomb_preview(EYE, Vector3.FORWARD, encounters).valid, "Bomb preview stays valid during boss fights")
	var boss_ground_events := _single_shot(Vector3.FORWARD)
	_check(_events_of(boss_ground_events, "blast").size() == 1 and encounters.barricades.size() == 1, "Bomb places a barricade on the ground during boss fights")

func _dodged_bomb() -> void:
	_start()
	encounters._schedule.clear()
	var jumper := _spawn("spring", "S", 36.0, 10.0)
	_equip_tier(Weapons.BOMB, 0)
	var aim := EYE.direction_to(Encounters.world_point(jumper.r, jumper.theta, 1.45))
	var impacts: Array[Dictionary] = []
	var blasts: Array[Dictionary] = []
	for tick in range(125):
		encounters.step(tick)
		var ev := _step(tick, tick == 26, aim)
		impacts.append_array(_events_of(ev, "impact"))
		blasts.append_array(_events_of(ev, "blast"))
	_check(impacts.size() == 1 and impacts[0].part == "ground" and blasts.size() == 1 and encounters.barricades.size() == 1 and encounters.barricades[0].position.is_equal_approx(blasts[0].position), "A bomb aimed at a dodging jumper lands on ground, bowls outward, and leaves a barricade at its blast")

func _committed_burst() -> void:
	_start()
	weapons.select_card("口水連發")
	_check(weapons.cards(200, 1) == ["五連吐", "黏著鼻屎", "守翼合約"], "Second hand at 200 on Lv1 follows 3-column order")
	var shot_ticks: Array[int] = []
	for tick in range(20):
		if tick == 4:
			weapons.request_switch()
			weapons.request_switch()
			weapons.select_card("黏著鼻屎")
			weapons.request_switch()
		var direction := Vector3(tick * 0.03, 0, -1).normalized()
		for event in _events_of(_step(tick, tick == 0, direction), "fire"):
			shot_ticks.append(tick)
			_check(event.slot == 0 and event.direction.is_equal_approx(direction) and is_equal_approx(event.radius, 0.065), "Committed burst keeps its ammo and samples the current ray")
		if tick < 19:
			_check(weapons.slot == 0, "Slot stays locked through last shot plus six ticks")
	_check(shot_ticks == [3, 8, 13] and weapons.slot == Weapons.BOMB and weapons.ready(19), "Burst fires after release and applies final queued slot")

	_start()
	weapons.select_card("口水連發")
	var shot_tiers: Array[int] = []
	for tick in range(56):
		if tick == 4:
			weapons.request_switch()
			weapons.select_card("五連吐")
			_check(not weapons.switch_pending(), "Selecting the active weapon cancels a queued switch")
		for event in _events_of(_step(tick, tick == 0 or tick == 30), "fire"):
			shot_tiers.append(event.level)
	_check(shot_tiers == [1, 1, 1, 2, 2, 2, 2, 2], "Current burst finishes at the old tier before the selected upgrade fires")

func _piercing_spit() -> void:
	_start(["pierce"])
	var front := _spawn("front", "D", 0, 5.1)
	front.hp = 1
	var rear := _spawn("rear", "D", 0, 5.65)
	rear.hp = 6
	var impact_ticks: Array[int] = []
	for tick in range(14):
		for event in _events_of(_step(tick, tick == 0), "impact"):
			impact_ticks.append(event.tick)
	_check(impact_ticks == [11, 11], "Penetration sweeps the unused part of the same tick")
	_check(not front.alive and rear.hp == 5 and weapons.score == 30, "Penetration awards independent first-hit scores")

func _follow_up() -> void:
	_start(["stumble", "follow_up"])
	var enemy := _spawn("D", "D", 0, 5.3)
	enemy.hp = 3
	var controls: Array[String] = []
	for tick in range(28):
		for event in _step(tick, tick == 0 or tick == 14):
			if event.kind == "stumble" or event.kind == "follow_up":
				controls.append(event.kind)
				var duration := 24 if event.kind == "stumble" else 36
				_check(enemy.stun_until == tick + duration, "Talent control expires at the exact duration")
	_check(controls == ["stumble", "follow_up"] and enemy.hp == 1 and weapons.score == 10, "Follow-up body hit deals damage and replaces the initial pause")
	_check(is_equal_approx(enemy.r, 5.68), "Surviving enemy moves back 0.38 m once and does not get double pushed")

func _sticky_bounce() -> void:
	_start()
	weapons.select_card("黏著鼻屎")
	_check(weapons.cards(200, 2) == ["彈跳鼻屎", "加厚大便", "玉米粒散彈"] and weapons.cards(560, 2)[2] == "守翼合約", "Lv2 follows 3-column draw and still offers Contract")
	weapons.select_card("彈跳鼻屎")
	var front := _spawn("shield", "H", 0, 5.8)
	var rear := _spawn("rear", "D", 0, 8.8)
	rear.hp = 5
	var jump_tick := -1
	var sticky_ticks: Array[int] = []
	for tick in range(24):
		var events := _step(tick, tick == 0)
		for event in _events_of(events, "fire"):
			if event.jump:
				jump_tick = event.tick
		for event in _events_of(events, "sticky"):
			sticky_ticks.append(event.tick)
	_check(sticky_ticks.size() == 2 and jump_tick == sticky_ticks[0] and sticky_ticks[1] > jump_tick, "Bounce reaches 3.0 m within 3.2 m radius and impacts on a later tick")
	if sticky_ticks.size() == 2:
		_check(front.sticky_until == sticky_ticks[0] + 90 and rear.sticky_until == sticky_ticks[1] + 75, "First and bounced sticky durations are 90 and 75 ticks")
	_check(front.sticky_slow_duration == 120 and rear.sticky_slow_duration == 120, "Both T2 nose victims receive 120-tick post-glue slow")
	_check(front.hp == 6 and rear.hp == 4 and weapons.score == 20, "Closed shield takes glue while the bounced nose deals 1 damage to an exposed body")
	_start()
	weapons.select_card("黏著鼻屎")
	weapons.select_card("彈跳鼻屎")
	front = _spawn("front", "D", 0, 5.8)
	front.hp = 1
	rear = _spawn("rear", "D", 0, 7.3)
	rear.hp = 1
	for tick in range(20):
		_step(tick, tick == 0)
	_check(not front.alive and not rear.alive and weapons.score == 40, "An upgraded nose still bounces once after a lethal first hit")

func _goo_blast() -> void:
	_start()
	_equip_tier(Weapons.BOMB, 0)
	var origin := _spawn("goo_origin", "D", 0, 8.0)
	origin.sticky_until = 80
	origin.sticky_recovery = 60
	var near_neighbor := _spawn("goo_near", "D", 0, 12.0)
	near_neighbor.hp = 8
	var chain_third := _spawn("goo_chain", "D", 0, 14.0)
	chain_third.hp = 8
	var far_out := _spawn("goo_far", "D", 0, 12.7)
	far_out.hp = 8
	var aim := EYE.direction_to(Encounters.world_point(origin.r, origin.theta, 1.45))
	var events := _single_shot(aim)
	var goo_events := _events_of(events, "goo_blast")
	var sticky_events := _events_of(events, "sticky")
	_check(not origin.alive and is_equal_approx(origin.r, 10.0), "Sticky D is Katamari-rolled to r=10.0 and dies to T0 bomb +2(katamari) +3(goo_blast)")
	_check(goo_events.size() == 1 and goo_events[0].secondary_count == 1 and is_equal_approx(float(goo_events[0].radius), 2.4), "Dead sticky origin at r=10.0 emits one 2.4m goo_blast with 1 secondary glue")
	if not goo_events.is_empty():
		var goo_tick: int = goo_events[0].tick
		_check(near_neighbor.alive and near_neighbor.sticky_until == goo_tick + 60 and near_neighbor.sticky_recovery == 60 and near_neighbor.sticky_slow_duration == 0, "Neighbor inside 2.4m of endpoint receives 60-tick secondary glue without post-slow")
	_check(sticky_events.size() == 1 and sticky_events[0].enemy.id == "goo_near", "Secondary goo wave emits sticky event for newly glued neighbor")
	_check(chain_third.sticky_until < 0 and far_out.sticky_until < 0, "No same-tick recursion to third enemy and enemies beyond 2.4m stay unglued")
	_check(weapons.score == 45, "Goo blast awards +15 combo bonus plus origin hit/kill (20) and neighbor hit (10)")

	_start()
	_equip_tier(Weapons.BOMB, 1)
	var sticky_h := _spawn("t1_origin", "H", 0, 8.0)
	sticky_h.hp = 10
	sticky_h.sticky_until = 80
	sticky_h.sticky_recovery = 60
	var blast_neighbor := _spawn("t1_neighbor", "H", 0, 12.0)
	blast_neighbor.hp = 10
	var pre_blasted := _spawn("t1_pre_blasted", "H", 8.0, 11.7)
	pre_blasted.hp = 10
	pre_blasted.blast_until = 60
	var t1_aim := EYE.direction_to(Encounters.world_point(sticky_h.r, sticky_h.theta, 1.45))
	var t1_events := _single_shot(t1_aim)
	var t1_goo := _events_of(t1_events, "goo_blast")
	_check(t1_goo.size() == 1 and t1_goo[0].secondary_count == 1, "T1 Katamari goo_blast glues same-blast neighbor at endpoint without recursing")
	if not t1_goo.is_empty():
		var t1_tick: int = t1_goo[0].tick
		_check(sticky_h.alive and sticky_h.hp == 1 and is_equal_approx(sticky_h.r, 10.5) and sticky_h.sticky_until < 0 and sticky_h.sticky_recovery == 60 and sticky_h.blast_until == t1_tick + 18, "Surviving T1 Katamari origin rolls to r=10.5, takes 4+2+3=9 dmg, and enters recovery")
		_check(blast_neighbor.alive and blast_neighbor.hp == 4 and blast_neighbor.sticky_until == t1_tick + 60 and blast_neighbor.blast_until == -1, "Non-sticky neighbor inside T1 Katamari blast (2.9m) takes 6 dmg and gets secondary glue")
		_check(pre_blasted.alive and pre_blasted.hp == 4 and pre_blasted.sticky_until < 0 and pre_blasted.blast_until == t1_tick + 18, "Neighbor already in blast_until from an earlier bomb is not glued by secondary wave")

func _strong_glue() -> void:
	_start()
	weapons.select_card(Weapons.STRONG_GLUE)
	var spit_target := _spawn("sg_spit", "H", 0, 7.0)
	spit_target.shielded = false
	spit_target.shield_closed = false
	spit_target.hp = 6
	spit_target.sticky_until = 80
	_single_shot()
	_check(spit_target.alive and spit_target.hp == 3, "Strong Glue boosts mouth body hit on sticky target to 1 + 2 = 3 damage")

	_start()
	_equip_tier(Weapons.BOMB, 0)
	weapons.select_card(Weapons.STRONG_GLUE)
	var origin := _spawn("sg_origin", "H", 0, 8.0)
	origin.hp = 12
	origin.sticky_until = 80
	origin.sticky_recovery = 60
	var extended_neighbor := _spawn("sg_ext", "D", 0, 13.0)
	extended_neighbor.hp = 5
	var beyond_neighbor := _spawn("sg_beyond", "D", 0, 13.4)
	beyond_neighbor.hp = 5
	var aim := EYE.direction_to(Encounters.world_point(origin.r, origin.theta, 1.45))
	var events := _single_shot(aim)
	var goo_events := _events_of(events, "goo_blast")
	_check(origin.alive and origin.hp == 3 and is_equal_approx(origin.r, 10.0), "Strong Glue T0 Katamari bomb deals 3 + 2(katamari) + 4(strong glue) = 9 damage at r=10.0")
	_check(goo_events.size() == 1 and is_equal_approx(float(goo_events[0].radius), 3.2) and goo_events[0].secondary_count == 1, "Strong Glue expands goo_blast secondary wave radius to 3.2m")
	_check(extended_neighbor.sticky_until > 0 and beyond_neighbor.sticky_until < 0, "Strong Glue secondary wave from r=10.0 glues neighbor at 13.0m and leaves 13.4m enemy unglued")

func _katamari_corn_and_barrels() -> void:
	# 1. Baseline T0 bowling roll pushes non-sticky enemy +1.2m and deals 2 roll + 3 blast = 5 damage
	_start()
	_equip_tier(Weapons.BOMB, 0)
	var path_enemy := _spawn("roll_mid", "H", 2.0, 11.8)
	path_enemy.hp = 8
	var overhead_b := _spawn("roll_air_b", "B", 2.0, 11.8)
	var side_far := _spawn("roll_far", "H", 30.0, 11.8)
	side_far.hp = 8
	var impact_tick := -1
	var blast_tick := -1
	var blast_pos := Vector3.ZERO
	for tick in range(90):
		var ev := _step(tick, tick == 0, Vector3.FORWARD)
		for e in _events_of(ev, "impact"):
			if e.slot == Weapons.BOMB and e.part == "ground":
				impact_tick = tick
		for e in _events_of(ev, "blast"):
			blast_tick = tick
			blast_pos = e.position
	_check(impact_tick > 0 and blast_tick == impact_tick + 16, "Baseline T0 bomb bowls for 16 ticks after ground impact")
	_check(is_equal_approx(path_enemy.r, 13.0) and path_enemy.hp == 3, "Baseline bowling pushes non-sticky H +1.2m and deals 2 + 3 = 5 dmg (got r=%.2f hp=%d)" % [path_enemy.r, path_enemy.hp])
	_check(overhead_b.alive and overhead_b.hp == 3 and is_equal_approx(overhead_b.r, 11.8), "Ground bowling never collides with airborne balloon B overhead")
	_check(side_far.hp == 8, "Enemy beyond 0.85m bowling lane is untouched")
	_check(encounters.barricades.size() == 1 and encounters.barricades[0].position.is_equal_approx(blast_pos), "Bowling leaves solid barricade at endpoint")

	# 2. Katamari scooping 2 sticky enemies grows scale to 1.5x, radius +1.0m, and bonus blast damage +4
	_start()
	_equip_tier(Weapons.BOMB, 0)
	var s1 := _spawn("kat_1", "H", 0.0, 11.4)
	s1.hp = 15
	s1.sticky_until = 120
	var s2 := _spawn("kat_2", "H", 0.0, 12.2)
	s2.hp = 15
	s2.sticky_until = 120
	var max_scale := 1.0
	var kat_blasts: Array[Dictionary] = []
	for tick in range(90):
		var ev := _step(tick, tick == 0, Vector3.FORWARD)
		for p in weapons.projectiles:
			max_scale = maxf(max_scale, float(p.get("katamari_scale", 1.0)))
		kat_blasts.append_array(_events_of(ev, "blast"))
	_check(is_equal_approx(max_scale, 1.5) and kat_blasts.size() == 1 and is_equal_approx(float(kat_blasts[0].radius), 2.8), "Scooping 2 sticky enemies grows Katamari ball to 1.5x and blast radius to 2.8m")
	_check(s1.hp == 5 and s2.hp == 5, "Both scooped sticky H take 3 + 4(katamari) + 3(goo_blast) = 10 damage")

	# 3. Boss stop rule: throwing bomb at or rolling into boss stops at boss.r - 0.4 and drops barricade
	_start()
	encounters._schedule.clear()
	encounters.boss_started = true
	_equip_tier(Weapons.BOMB, 0)
	var boss := _spawn("stop_mini", "mini", 0.0, 6.8)
	var boss_aim := EYE.direction_to(Encounters.world_point(boss.r, 0.0, 1.8))
	var boss_ev := _single_shot(boss_aim)
	_check(encounters.barricades.size() == 1 and is_equal_approx(encounters.barricades[0].position.length(), 6.4), "Bomb hitting boss stops at boss.r - 0.4 (6.4m) and places trip barricade")
	_check(_events_of(boss_ev, "hit").size() == 1, "Stopped boss bomb still applies body extension hit to boss")

	# 4. Corn Shrapnel + Paint Barrel + Resonance Bell chain reaction
	_start()
	encounters._schedule.clear()
	_equip_tier(Weapons.BOMB, 0)
	weapons.select_card(Weapons.CORN_SHRAPNEL)
	encounters.add_bell(12.0)
	encounters.add_barrel(-14.0, 12.2)
	var barrel_victim := _spawn("barrel_victim", "H", -18.0, 11.5)
	barrel_victim.hp = 10
	var corn_balloon := _spawn("corn_b", "B", 6.0, 12.5)
	var corn_evs := _single_shot(Vector3.FORWARD)
	_check(_events_of(corn_evs, "corn_shrapnel").size() == 1 and _events_of(corn_evs, "bell_ring").size() == 1 and _events_of(corn_evs, "barrel_blast").size() == 1, "Corn Shrapnel emits 8-way shrapnel, rings nearby bell, and detonates nearby paint barrel")
	_check(corn_balloon.state == "falling", "Corn Shrapnel pops overhead balloon within 3.2m")
	_check(barrel_victim.hp < 10 and not barrel_victim.shield_closed and barrel_victim.weak == "shoulder", "Paint barrel blast damages H, knocks it back, and blows its shield open")

	# 5. Catapult bomb still explodes immediately at land tick without rolling
	_start()
	_equip_tier(Weapons.BOMB, 0)
	var launch_events: Array[Dictionary] = []
	weapons.launch_catapult(0, Encounters.world_point(7.0, 0.0, 0.0), 0.0, 3, launch_events)
	var cat_blast_tick := -1
	for tick in range(1, 40):
		var ev := _step(tick, false)
		for e in _events_of(ev, "blast"):
			cat_blast_tick = tick
	_check(cat_blast_tick == Weapons.CATAPULT_FLIGHT_TICKS, "Catapult bomb explodes immediately at land tick without rolling")

func _phlegm_splash() -> void:
	_start()
	weapons.select_card(Weapons.PHLEGM_SPLASH)
	var primary := _spawn("ps_primary", "D", 0.0, 5.2)
	encounters._enter(primary, "charge", 0, 60)
	encounters._update_pose(primary, 0)
	var near_other := _spawn("ps_near", "D", 0.0, 6.2)
	var far_other := _spawn("ps_far", "D", 0.0, 7.2)
	var aim := EYE.direction_to(primary.weak_center)
	var splash_tick := -1
	var splash_events: Array[Dictionary] = []
	for tick in range(1, 80):
		encounters.step(tick)
		var ev := _step(tick, tick == 1, aim)
		for s in _events_of(ev, "phlegm_splash"):
			splash_tick = tick
			splash_events.append(s)
		if splash_tick > 0 and tick == splash_tick + 1:
			var expected_slow_step := (Encounters.BASE_SPEED["D"] * 0.7) / 60.0
			var prev_r: float = 6.2 - float(splash_tick) * Encounters.BASE_SPEED["D"] / 60.0
			_check(is_equal_approx(near_other.r, prev_r - expected_slow_step), "Phlegm splash slowed neighbor moves at 70% speed")
		elif splash_tick > 0 and tick == splash_tick + 60:
			_check(is_equal_approx(near_other.slow_factor, 1.0), "Phlegm splash slow expires after exactly 60 ticks")
	_check(not primary.alive and splash_events.size() == 1 and is_equal_approx(float(splash_events[0].radius), 1.5) and splash_events[0].affected_count == 1, "Weak-point mouth hit emits 1.5m phlegm_splash affecting 1 nearby ordinary enemy")
	_check(near_other.alive and near_other.hp == 2 and near_other.slow_until == splash_tick + 60, "Nearby ordinary enemy takes 1 splash damage and 60-tick 30% slow")
	_check(far_other.hp == 3 and far_other.slow_until < 0, "Enemy beyond 1.5m is unaffected by phlegm splash")

	_start()
	weapons.select_card(Weapons.PHLEGM_SPLASH)
	var body_target := _spawn("ps_body", "D", 0.0, 6.0)
	var body_neighbor := _spawn("ps_body_n", "D", 0.0, 6.8)
	var body_events := _single_shot()
	_check(body_target.hp == 2 and body_neighbor.hp == 3 and _events_of(body_events, "phlegm_splash").is_empty(), "Non-weak body spit hit never triggers phlegm_splash")

func _mud_slick() -> void:
	_start()
	encounters.place_barricade(10, Encounters.world_point(8.0, 0.0, 0.0), 1.4, 240, 0)
	var behind := _spawn("behind", "D", 0, 10.0)
	var aim_behind := EYE.direction_to(Encounters.world_point(behind.r, behind.theta, 1.45))
	var behind_events := _single_shot(aim_behind)
	_check(behind.hp == 2 and encounters.barricades[0].state == "solid" and _events_of(behind_events, "mud_slick").is_empty(), "Mouth shot aimed at enemy behind barricade hits enemy and leaves barricade solid")

	_start()
	encounters.place_barricade(11, Encounters.world_point(8.0, 0.0, 0.0), 1.4, 240, 0)
	var front := _spawn("front", "D", 0, 6.0)
	var aim_front := EYE.direction_to(Encounters.world_point(front.r, front.theta, 1.45))
	var front_events := _single_shot(aim_front)
	_check(front.hp == 2 and encounters.barricades[0].state == "solid" and _events_of(front_events, "mud_slick").is_empty(), "Mouth shot aimed at enemy in front of barricade hits enemy and leaves barricade solid")

	_start()
	encounters.place_barricade(12, Encounters.world_point(10.0, 0.0, 0.0), 1.4, 80, 0)
	var aim_pile := EYE.direction_to(Encounters.world_point(10.0, 0.0, 0.50))
	var slick_events := _single_shot(aim_pile)
	var mud := _events_of(slick_events, "mud_slick")
	_check(mud.size() == 1 and mud[0].barricade_id == 12 and encounters.barricades[0].state == "slick", "Mouth shot on empty solid barricade converts it to mud_slick")
	if not mud.is_empty():
		_check(encounters.barricades[0].expires == mud[0].tick + 180, "Mud slick refreshes expiry to max(expires, tick + 180)")

	_start()
	encounters.place_barricade(13, Encounters.world_point(6.0, 0.0, 0.0), 1.4, 300, 0)
	encounters.barricades[0].state = "slick"
	var charger := _spawn("slip_d", "D", 0.0, 4.9)
	charger.wall_strikes = 3
	encounters._enter(charger, "charge", 0, 29)
	encounters._update_pose(charger, 0)
	var shield_h := _spawn("slip_h", "H", 8.0, 6.8)
	var jumper_s := _spawn("slip_s", "S", -8.0, 6.8)
	jumper_s.y = 0.45
	jumper_s.wall_strikes = 2
	var step5 := _step(5, false)
	var slips := _events_of(step5, "slip")
	var saves := _events_of(step5, "save")
	_check(slips.size() == 3 and saves.size() == 1 and saves[0].enemy.id == "slip_d", "Slick trips all three entering ground enemies and awards a 24-tick save for the charging drum soldier")
	_check(is_equal_approx(charger.r, 6.1) and charger.state == "slip" and charger.state_end == 41 and charger.impact_tick == -1 and charger.weak == "chest" and charger.wall_strikes == 0 and charger.slip_ready == 95, "Charging D slips back 1.2m, cancels charge, resets wall_strikes, and exposes chest for 36t")
	_check(is_equal_approx(shield_h.r, 8.0) and shield_h.state == "slip" and shield_h.shielded and not shield_h.shield_closed and shield_h.weak == "shoulder", "Shielded H flips shield open and exposes shoulder weak point during slip")
	_check(is_equal_approx(jumper_s.r, 8.0) and is_equal_approx(jumper_s.y, 0.0) and jumper_s.state == "slip" and jumper_s.weak == "chin" and jumper_s.wall_strikes == 0, "Spring soldier drops to ground, resets wall_strikes, and exposes chin during slip")
	_check(weapons.score == 30, "Each enemy's first slip awards +10 score")

	var detach_events: Array[Dictionary] = []
	var h_aim := EYE.direction_to(shield_h.weak_center)
	for tick in range(6, 26):
		encounters.step(tick)
		detach_events.append_array(_step(tick, tick == 6, h_aim))
	_check(_events_of(detach_events, "detach").size() == 1 and not shield_h.shielded, "Exposed shoulder weak point on slipping H can be detached with spit")

	var score_before_second_slip := weapons.score
	var slipped_during_cooldown := false
	var second_slip_events: Array[Dictionary] = []
	for tick in range(26, 97):
		encounters.step(tick)
		if tick == 40:
			_check(charger.state == "slip" and charger.weak == "chest", "D remains in slip with chest exposed on tick 35 of slip")
		elif tick == 41:
			_check(charger.state == "walk" and jumper_s.state == "compress", "After 36 ticks D returns to walk and S returns to compress")
		if tick == 94:
			charger.r = 6.0
		var ev := _step(tick, false)
		for s in _events_of(ev, "slip"):
			if s.enemy.id == "slip_d":
				if tick < 95:
					slipped_during_cooldown = true
				else:
					second_slip_events.append(s)
	_check(not slipped_during_cooldown, "90-tick slip cooldown prevents repeated slipping on the slick barricade")
	_check(second_slip_events.size() == 1 and second_slip_events[0].tick == 95 and not bool(second_slip_events[0].first_slip) and weapons.score == score_before_second_slip, "Repeat slip after 90t still pushes back but does not award +10 score again")

func _blast_occlusion() -> void:
	_start()
	weapons.select_card("加厚大便")
	var covered := _spawn("covered", "D", 0, 4.9)
	var covered_hp: int = covered.hp
	var wall_ray := EYE.direction_to(Vector3(0, 0.8, -4.15))
	var centre := Vector3.ZERO
	for tick in range(20):
		for event in _events_of(_step(tick, tick == 0, wall_ray), "blast"):
			centre = event.position
	_check(is_equal_approx(absf(centre.z), 4.15) and covered.hp == covered_hp and weapons.score == 0, "Wall impact occurs at the wall surface and occludes crossing blast rays")
	_start()
	weapons.select_card("加厚大便")
	var shield := _spawn("shield", "H", 0, 4.9)
	shield.hp = 10
	shield.sticky_until = 50
	shield.attack_theta = 0
	shield.impact_tick = 40
	var goo_hits := 0
	var rec_tick := -1
	for tick in range(40):
		var ev := _step(tick, tick == 0)
		goo_hits += _events_of(ev, "goo_blast").size()
		for r_ev in _events_of(ev, "blast_recovery"):
			rec_tick = r_ev.tick
	_check(shield.hp == 1 and is_equal_approx(shield.r, 7.4) and shield.sticky_until < 0 and shield.blast_until == rec_tick + 18 and goo_hits == 1, "Closed sticky shield is Katamari-rolled to 7.4m, takes 4+2+3=9 dmg, clears gel, and triggers goo_blast")
	_start()
	weapons.select_card("加厚大便")
	var plain_shield := _spawn("plain_shield", "H", 0, 4.9)
	plain_shield.attack_theta = 0
	plain_shield.impact_tick = 11
	var plain_goo := 0
	for tick in range(20):
		plain_goo += _events_of(_step(tick, tick == 0), "goo_blast").size()
	_check(plain_shield.hp == 2 and plain_shield.blast_until == 28 and plain_shield.impact_tick == 11 and plain_goo == 0, "Non-sticky closed shield takes 4 blast damage without goo_blast")

func _blast_weak_point() -> void:
	_start()
	weapons.select_card("加厚大便")
	var nearby := _spawn("nearby", "D", 12, 5.6)
	var shield := _spawn("shield", "H", 0, 4.9)
	encounters._enter(shield, "charge", 0, 20)
	encounters._update_pose(shield, 0)
	var direction := EYE.direction_to(shield.weak_center)
	var result_events: Array[String] = []
	for tick in range(20):
		for event in _step(tick, tick == 0, direction):
			if event.kind in ["kill", "detach", "save"]:
				result_events.append(event.kind)
	_check(result_events == ["kill", "detach", "save"], "Bomb resolves nearby victims in birth order and reports the canceled attack")
	_check(not nearby.alive and shield.alive and not shield.shielded and shield.hp == 6 and weapons.score == 30, "Direct weak hit detaches the shield and excludes the same target from the blast")

func _blast_shieldless_shoulder() -> void:
	_start()
	weapons.select_card("加厚大便")
	var shield := _spawn("shield", "H", 0, 4.9)
	shield.hp = 8
	shield.shielded = false
	encounters._enter(shield, "charge", 0, 60)
	encounters._update_pose(shield, 0)
	var direction := EYE.direction_to(shield.weak_center)
	var rec_tick := -1
	for tick in range(36):
		var ev := _step(tick, tick == 0, direction)
		for r_ev in _events_of(ev, "blast_recovery"):
			rec_tick = r_ev.tick
	_check(shield.hp == 2 and rec_tick > 0 and shield.blast_until == rec_tick + 18 and shield.impact_tick == -1, "Shieldless H gets bowled off the wall (canceling charge) and receives 2 roll + 4 blast damage")

func _save_window() -> void:
	_check(Encounters.SAVE_WINDOW_TICKS == 24, "Save window constant is 24 ticks")
	_start()
	var probe := _spawn("probe", "D", 0, 4.9)
	encounters._enter(probe, "charge", 0, 60)
	encounters._update_pose(probe, 0)
	var aim := EYE.direction_to(probe.weak_center)
	var contact_tick := -1
	for tick in range(30):
		for event in _events_of(_step(tick, tick == 0, aim), "kill"):
			contact_tick = event.tick
	_check(contact_tick > 0, "Weak-point kill registers a contact tick")
	for offset in [20, 24, 25]:
		_start()
		var target := _spawn("save_%d" % offset, "D", 0, 4.9)
		encounters._enter(target, "charge", 0, contact_tick + offset)
		encounters._update_pose(target, 0)
		var events: Array[Dictionary] = []
		for tick in range(30):
			events.append_array(_step(tick, tick == 0, EYE.direction_to(target.weak_center)))
		var saves := _events_of(events, "save")
		if offset <= Encounters.SAVE_WINDOW_TICKS:
			_check(saves.size() == 1 and saves[0].tick == contact_tick, "Weak kill at %d ticks before impact triggers save" % offset)
		else:
			_check(saves.is_empty(), "Weak kill at %d ticks before impact is outside 24-tick save window" % offset)

func _boss_interrupt() -> void:
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		_equip_tier(slot, 0)
		var boss := _spawn("solo", "mini", 0, 6.8)
		encounters._enter(boss, "slam", 0, 26)
		encounters._update_pose(boss, 0)
		var aim := EYE.direction_to(boss.weak_center)
		var events: Array[Dictionary] = []
		for tick in range(30):
			events.append_array(_step(tick, tick == 0, aim))
		_check(_events_of(events, "interrupt").size() == 1 and _events_of(events, "save").size() == 1, "A direct last-second weak shot interrupts the hammer with " + weapons.title())
		_check(boss.hammer and boss.fasteners.elbow == 2 and boss.sticky_until < 0, "The hit removes one fastener and releases the boss to move")
		_check(weapons.score == 10 and not weapons.milestones.mini_disarmed, "The disarm milestone waits for the hammer to fall")

func _enclosed_wall() -> void:
	_start()
	for angle in [-105.0, -80.0, 80.0, 105.0, 180.0]:
		var direction := EYE.direction_to(Encounters.world_point(4.15, angle, EYE.y))
		var contacts: Array[Dictionary] = []
		for tick in range(12):
			contacts.append_array(_events_of(_step(tick, tick == 0, direction), "impact"))
		_check(contacts.size() == 1 and contacts[0].part == "wall" and is_equal_approx(Vector2(contacts[0].position.x, contacts[0].position.z).length(), 4.15), "Closed ring blocks a shoulder-height shot at %s degrees" % angle)
		weapons.reset()
	var enemy := _spawn("edge", "D", 55, 5.3)
	var ray := EYE.direction_to(Encounters.world_point(5.3, 55, 1.45))
	for tick in range(13):
		_step(tick, tick == 0, ray)
	_check(enemy.hp == 2, "Tall ring still leaves the firing parapet open near its edge")

func _merc_timing() -> void:
	_start()
	weapons.select_card("口水連發")
	weapons.select_card("守翼合約", -1)
	var wrong_wing := _spawn("other", "D", 38, 5)
	var shield := _spawn("shield", "H", -38, 6)
	shield.hp = 1
	var rear := _spawn("rear", "D", -38, 8)
	var soldier_hp: int = rear.hp
	var shots: Array[int] = []
	for tick in range(144):
		for event in _events_of(_step(tick), "merc_fire"):
			shots.append(event.tick)
	_check(shots == [30, 90], "Mercenary waits 30 ticks and observes its 60-tick interval")
	_check(wrong_wing.hp == soldier_hp and not shield.alive and rear.hp == soldier_hp - 1 and weapons.score == 30, "Mercenary selects an exposed shoulder and shares score without earning milestones")
	_check(not weapons.milestones.left_kill, "Mercenary kill does not give the personal wing milestone")

func _merc_priority() -> void:
	_start()
	weapons.select_card(Weapons.CONTRACT, -1)
	var closer_plain := _spawn("merc_close", "D", -25.0, 5.5)
	var farther_sticky := _spawn("merc_sticky", "D", -48.0, 9.5)
	farther_sticky.sticky_until = 120
	var farthest_sticky := _spawn("merc_sticky_far", "D", -35.0, 11.0)
	farthest_sticky.sticky_until = 120
	var first_target := ""
	for tick in range(35):
		for ev in _events_of(_step(tick), "merc_fire"):
			first_target = ev.enemy.id
	_check(first_target == "merc_sticky" and farther_sticky.hp == 2 and closer_plain.hp == 3 and farthest_sticky.hp == 3, "Mercenary prioritizes closest sticky target on its wing over closer non-sticky target")

func _balloon_weapons() -> void:
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		encounters._schedule.clear()
		_equip_tier(slot, 0)
		var b := _spawn("b_%d" % slot, "B", 0.0, 8.0)
		var ground := _spawn("d_%d" % slot, "D", 0.0, 8.0)
		var lead_r := 8.0 - 15.0 * Encounters.BASE_SPEED["B"] / 60.0
		var lead_y := Encounters.BALLOON_BASE_Y + Encounters.BALLOON_BOB_AMP * sin(15.0 * Encounters.BALLOON_BOB_RATE) + 1.10
		var aim := EYE.direction_to(Encounters.world_point(lead_r, 0.0, lead_y))
		var all_events: Array[Dictionary] = []
		for tick in range(55):
			ground.r = 8.0
			encounters.step(tick)
			all_events.append_array(_step(tick, tick == 0, aim))
		var pops := _events_of(all_events, "pop")
		var drops := _events_of(all_events, "balloon_drop")
		_check(pops.size() == 1 and drops.size() == 1, "%s pops balloon in one hit and triggers balloon_drop 18t later" % weapons.title())
		_check(not b.alive and not ground.alive and weapons.score == 40, "%s balloon drop crushes ground D and awards full 40 score" % weapons.title())
		if slot == Weapons.BOMB:
			_check(encounters.barricades.is_empty(), "Aerial bomb balloon pop does not create a floating/ground barricade")

	_start()
	encounters._schedule.clear()
	var saver_b := _spawn("save_b", "B", 0.0, 4.9)
	encounters._enter(saver_b, "charge", 0, 26)
	encounters._update_pose(saver_b, 0)
	var save_aim := EYE.direction_to(saver_b.weak_center)
	var save_events: Array[Dictionary] = []
	for tick in range(30):
		encounters.step(tick)
		save_events.append_array(_step(tick, tick == 0, save_aim))
		_check(encounters.impacts(tick).is_empty(), "Popping charging balloon within 24t cancels wall bomb")
	_check(_events_of(save_events, "pop").size() == 1 and _events_of(save_events, "save").size() == 1, "Popping charging balloon within 24t triggers save event")

	_start(["part_pierce"])
	encounters._schedule.clear()
	var b_front := _spawn("b_front", "B", 0.0, 6.0)
	var b_back := _spawn("b_back", "B", 0.0, 8.0)
	var dir := EYE.direction_to(b_front.weak_center)
	var ray_point := EYE + dir * EYE.distance_to(b_back.weak_center)
	b_back.y = ray_point.y - 1.10
	encounters._update_pose(b_back, 0)
	var pierce_events: Array[Dictionary] = []
	for tick in range(25):
		pierce_events.append_array(_step(tick, tick == 0, dir))
	_check(_events_of(pierce_events, "pop").size() == 2, "part_pierce spit pierces a popped balloon into a second balloon behind it")

func _mortar_and_intercept() -> void:
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		encounters._schedule.clear()
		_equip_tier(slot, 0)
		var origin := Encounters.world_point(9.0, 0.0, 3.0)
		var target := Encounters.world_point(4.5, 0.0, 1.05)
		var proj := encounters.spawn_enemy_projectile("paintball", origin, target, 0.0, 120, 40, 0.28, 0)
		var events: Array[Dictionary] = []
		var predicted_t := clampf(60.0 / 120.0, 0.0, 1.0)
		var apex_pos := origin.lerp(target, predicted_t) + Vector3.UP * Encounters.PAINTBALL_ARC_HEIGHT * sin(PI * predicted_t)
		var lead_aim := EYE.direction_to(apex_pos)
		for tick in range(1, 75):
			encounters.step(tick)
			events.append_array(_step(tick, tick == 45, lead_aim))
		var intercepts := _events_of(events, "intercept")
		_check(not proj.alive and intercepts.size() == 1 and intercepts[0].projectile_kind == "paintball" and weapons.score == 20, "%s intercepts flying paintball, cancels wall damage, and grants +20 score" % weapons.title())

	_start()
	encounters._schedule.clear()
	var back_d := _spawn("behind_paintball", "D", 0.0, 9.0)
	var pb := encounters.spawn_enemy_projectile("paintball", Encounters.world_point(6.5, 0.0, 1.45), Encounters.world_point(6.5, 0.0, 1.45), 0.0, 60, 40, 0.28, 0, 0.0)
	var aim_line := EYE.direction_to(Encounters.world_point(9.0, 0.0, 1.45))
	var line_events := _single_shot(aim_line)
	_check(not pb.alive and back_d.hp == 3 and _events_of(line_events, "intercept").size() == 1, "Paintball in front of enemy intercepts ray without damaging enemy behind")

	_start()
	encounters._schedule.clear()
	var tie_d := _spawn("tie_d", "D", 0.0, 6.0)
	encounters._enter(tie_d, "charge", 0, 60)
	encounters._update_pose(tie_d, 0)
	var tie_dir := EYE.direction_to(tie_d.weak_center)
	var tie_center: Vector3 = tie_d.weak_center + tie_dir * (0.28 - float(tie_d.weak_radius))
	var tie_pb := encounters.spawn_enemy_projectile("paintball", tie_center, tie_center, 0.0, 60, 40, 0.28, 0, 0.0)
	var tie_events := _single_shot(tie_dir)
	_check(not tie_pb.alive and tie_d.alive and _events_of(tie_events, "intercept").size() == 1, "At equal contact distance, enemy projectile strictly outranks enemy weak point")

	_start()
	encounters._schedule.clear()
	_equip_tier(Weapons.NOSE, 0)
	var mortar := _spawn("c_nose", "C", 0.0, 11.5)
	encounters.step(1)
	var before_end: int = mortar.state_end
	var nose_aim := EYE.direction_to(Encounters.world_point(11.5, 0.0, 0.65))
	var glue_events: Array[Dictionary] = []
	for tick in range(2, 30):
		encounters.step(tick)
		glue_events.append_array(_step(tick, tick == 2, nose_aim))
	_check(mortar.alive and mortar.hp == 3 and _events_of(glue_events, "sticky").size() == 1 and mortar.state_end > before_end, "T0 nose deals 1 damage, glues charging mortar C, and extends its firing timer")

	_start()
	encounters._schedule.clear()
	var mortar_kill := _spawn("c_breech", "C", 0.0, 11.5)
	encounters.step(1)
	var breech_aim := EYE.direction_to(mortar_kill.weak_center)
	var breech_events := _single_shot(breech_aim)
	_check(not mortar_kill.alive and _events_of(breech_events, "kill").size() == 1, "Spit hitting mortar C breech one-shots it")

func _bugler_weapons() -> void:
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		_equip_tier(slot, 0)
		var bugler := _spawn("bugler_%d" % slot, "W", 0.0, 9.0)
		encounters._enter(bugler, "bugle", 0, 75)
		encounters._update_pose(bugler, 0)
		var ally := _spawn("ally_%d" % slot, "D", 14.0, 7.0)
		encounters._enter(ally, "charge", 0, 40)
		encounters._update_pose(ally, 0)
		var far_ally := _spawn("far_%d" % slot, "D", 0.0, 14.0)
		var aim := EYE.direction_to(bugler.weak_center)
		var events := _single_shot(aim)
		var backlash := _events_of(events, "bugler_backlash")
		_check(not bugler.alive and backlash.size() == 1 and int(backlash[0].affected) == 1, "Weapon slot %d sniping W horn during bugle kills W and emits bugler_backlash" % slot)
		if not backlash.is_empty():
			var hit_tick: int = backlash[0].tick
			_check(ally.stun_until == hit_tick + 60 and ally.state == "walk" and ally.impact_tick == -1, "Weapon slot %d backlash stuns nearby ally for 60t and cancels charge" % slot)
		_check(far_ally.stun_until < 0, "Weapon slot %d backlash spares allies beyond 4.5m" % slot)
		_check(weapons.score == 40, "Weapon slot %d horn backlash awards 20 kill/hit + 20 backlash bonus (got %d)" % [slot, weapons.score])

	_start()
	_equip_tier(Weapons.NOSE, 0)
	var glued_w := _spawn("w_glue", "W", 0.0, 9.5)
	encounters._enter(glued_w, "bugle", 0, 75)
	encounters._update_pose(glued_w, 0)
	var body_aim := EYE.direction_to(Encounters.world_point(9.5, 0.0, 0.90))
	var glue_events := _single_shot(body_aim)
	_check(glued_w.alive and glued_w.sticky_until > 0 and _events_of(glue_events, "bugler_backlash").is_empty(), "Nose hitting W body during bugle glues W without triggering backlash")

func _bell_weapons_and_priority() -> void:
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		_equip_tier(slot, 0)
		var bell := encounters.add_bell(0.0)
		var shielded := _spawn("bell_h_%d" % slot, "H", 0.0, 10.5)
		var soldier := _spawn("bell_d_%d" % slot, "D", 0.0, 13.8)
		var outside := _spawn("bell_far_%d" % slot, "D", 0.0, 14.8)
		var aim := EYE.direction_to(bell.position)
		var events := _single_shot(aim)
		var rings := _events_of(events, "bell_ring")
		_check(rings.size() == 1 and int(rings[0].affected) == 2 and int(rings[0].bell_index) == 0, "Weapon slot %d rings resonance bell and affects 2 enemies within 3.8m" % slot)
		_check(shielded.hp == 6 and not shielded.shield_closed and shielded.weak == "shoulder" and shielded.bell_stun_until > 0, "Weapon slot %d bell ring deals 0 damage and opens H shield/shoulder" % slot)
		_check(soldier.hp == 3 and soldier.weak == "chest" and soldier.bell_stun_until > 0 and outside.stun_until < 0, "Weapon slot %d bell ring exposes D chest without damaging or hitting outside 3.8m" % slot)
		if slot == Weapons.MOUTH:
			var detach_events: Array[Dictionary] = []
			var shoulder_aim := EYE.direction_to(shielded.weak_center)
			for tick in range(30, 65):
				detach_events.append_array(_step(tick, tick == 30, shoulder_aim))
			_check(_events_of(detach_events, "detach").size() == 1 and not shielded.shielded, "Spit detaches H shield exposed by resonance bell")
			var cooldown_events: Array[Dictionary] = []
			for tick in range(100, 140):
				cooldown_events.append_array(_step(tick, tick == 100, aim))
			_check(_events_of(cooldown_events, "bell_ring").is_empty(), "Bell on 900t cooldown ignores shots without re-ringing")
			var ready_tick: int = int(bell.ready_tick)
			var second_events: Array[Dictionary] = []
			for tick in range(ready_tick, ready_tick + 40):
				second_events.append_array(_step(tick, tick == ready_tick, aim))
			_check(_events_of(second_events, "bell_ring").size() == 1, "Bell rings again once 900t cooldown finishes")

	# Unified raycast priority: enemy_projectile > exposed weak point > resonance bell > fixed wall > shield > enemy body
	_start()
	var prio_bell := encounters.add_bell(0.0)
	var weak_front := _spawn("prio_weak", "D", 0.0, 10.5)
	weak_front.weak = "chest"
	weak_front.weak_radius = 0.38
	weak_front.weak_center = prio_bell.position
	var weak_vs_bell := weapons._first_contact(EYE, EYE + EYE.direction_to(prio_bell.position) * 15.0, 0.04, encounters.enemies, "", encounters.enemy_projectiles, encounters.bells, 0)
	_check(weak_vs_bell.get("weak", false) and weak_vs_bell.get("part", "") == "chest", "Raycast priority puts exposed enemy weak point ahead of resonance bell at equal distance")

	encounters.spawn_enemy_projectile("paintball", prio_bell.position, prio_bell.position, 0.0, 60, 40, 0.38, 0, 0.0)
	var proj_vs_weak_bell := weapons._first_contact(EYE, EYE + EYE.direction_to(prio_bell.position) * 15.0, 0.04, encounters.enemies, "", encounters.enemy_projectiles, encounters.bells, 0)
	_check(proj_vs_weak_bell.get("part", "") == "enemy_projectile", "Raycast priority puts enemy_projectile ahead of both weak point and resonance bell at equal distance")

	_start()
	var body_bell := encounters.add_bell(0.0)
	body_bell.position = Encounters.world_point(10.5, 0.0, 1.45)
	body_bell.radius = 0.30
	_spawn("prio_body", "D", 0.0, 10.5)
	var bell_vs_body := weapons._first_contact(EYE, EYE + EYE.direction_to(body_bell.position) * 15.0, 0.04, encounters.enemies, "", encounters.enemy_projectiles, encounters.bells, 0)
	_check(bell_vs_body.get("part", "") == "bell", "Raycast priority puts resonance bell ahead of enemy body at equal distance")

	_start()
	var wall_bell := encounters.add_bell(0.0)
	var wall_point := Encounters.world_point(4.15, 0.0, 0.8)
	var wall_dir := EYE.direction_to(wall_point)
	var wall_end := EYE + wall_dir * 10.0
	var t_wall: float = weapons._wall_sweep(EYE, wall_end, 0.04)
	wall_bell.radius = 0.25
	wall_bell.position = EYE.lerp(wall_end, t_wall) + wall_dir * (0.25 + 0.04)
	var bell_vs_wall := weapons._first_contact(EYE, wall_end, 0.04, encounters.enemies, "", encounters.enemy_projectiles, encounters.bells, 0)
	_check(bell_vs_wall.get("part", "") == "bell", "Raycast priority puts resonance bell ahead of fixed wall at equal distance")

func _boss_three_weapons() -> void:
	# T0 nose hitting Boss eye during prep extends +30t, sets sidestep_slowed, max once per attack
	_start()
	encounters._schedule.clear()
	_equip_tier(Weapons.NOSE, 0)
	var mini := _spawn("boss_eye_mini", "mini", 0.0, 6.8)
	encounters._enter(mini, "prep", 0, 60)
	encounters._update_pose(mini, 0)
	var eye_point := Encounters.world_point(mini.r - 0.51, mini.theta, mini.y + 2.68)
	var eye_aim := EYE.direction_to(eye_point)
	var eye_events := _single_shot(eye_aim)
	var ext_events := _events_of(eye_events, "boss_nose_extend")
	_check(ext_events.size() == 1 and int(ext_events[0].extended_ticks) == 30 and ext_events[0].part == "boss_eye", "T0 nose hitting boss eye emits boss_nose_extend (+30t)")
	_check(mini.extension.elbow == 30 and mini.nose_extended_attack and mini.sidestep_slowed, "T0 nose eye hit queues +30t extension and slows next sidestep")
	var second_eye: Array[Dictionary] = []
	for tick in range(25, 65):
		second_eye.append_array(_step(tick, tick == 25, eye_aim))
	_check(_events_of(second_eye, "fire").size() == 1 and _events_of(second_eye, "boss_nose_extend").is_empty() and mini.extension.elbow == 30, "Second nose shot in same attack cannot extend twice")

	# T1 nose hitting charging arm/body stacks on top of 60-tick body micro-extension cap without clamping
	_start()
	encounters._schedule.clear()
	_equip_tier(Weapons.NOSE, 1)
	var capped := _spawn("boss_cap_mini", "mini", 0.0, 6.8)
	encounters._enter(capped, "prep", 0, 60)
	encounters.hit(capped, "body", 20, 0)
	_check(capped.extension.elbow == 60, "Body damage caps micro-extension at 60t before nose")
	var arm_aim := EYE.direction_to(Encounters.world_point(6.8 - 0.35, 0.0, 2.15) + Vector3(0.72, 0.0, 0.0))
	var arm_events := _single_shot(arm_aim)
	var arm_ext := _events_of(arm_events, "boss_nose_extend")
	_check(arm_ext.size() == 1 and int(arm_ext[0].extended_ticks) == 45 and capped.extension.elbow == 105, "T1 nose hitting charging arm adds full +45t on top of 60t body cap (total 105t)")
	encounters.hit(capped, "body", 5, 20)
	_check(capped.extension.elbow == 105, "Subsequent body damage does not clamp away nose extension bonus")

	# T2 nose hitting Boss body directly during charge extends state_end and impact_tick by +45t
	_start()
	encounters._schedule.clear()
	_equip_tier(Weapons.NOSE, 2)
	var charging := _spawn("boss_charge_mini", "mini", 0.0, 6.8)
	encounters._enter(charging, "charge", 0, 120)
	encounters._update_pose(charging, 0)
	var orig_end: int = charging.state_end
	var orig_impact: int = charging.impact_tick
	var body_aim := EYE.direction_to(Encounters.world_point(6.8, 0.0, 1.80))
	var charge_events := _single_shot(body_aim)
	var charge_ext := _events_of(charge_events, "boss_nose_extend")
	_check(charge_ext.size() == 1 and int(charge_ext[0].extended_ticks) == 45 and charging.state_end == orig_end + 45 and charging.impact_tick == orig_impact + 45, "T2 nose hitting charging boss body directly extends state_end and impact_tick by +45t")
	var repeat_charge: Array[Dictionary] = []
	for tick in range(25, 65):
		repeat_charge.append_array(_step(tick, tick == 25, body_aim))
	_check(_events_of(repeat_charge, "fire").size() == 1 and _events_of(repeat_charge, "boss_nose_extend").is_empty() and charging.state_end == orig_end + 45, "Repeat nose hit during same charge is ignored")

	# T0 nose hitting King during stride_one extends pendulum by +30t, while T1 nose hitting King eye/upper torso in stride_three extends +45t directly
	_start()
	encounters._schedule.clear()
	_equip_tier(Weapons.NOSE, 0)
	var king := _spawn("boss_king_stride", "king", 0.0, 6.8)
	king.left_hammer = false
	king.right_hammer = false
	king.attack_part = "pendulum"
	encounters._enter(king, "stride_one", 0, 60)
	encounters._update_pose(king, 0)
	var k_events := _single_shot(body_aim)
	_check(_events_of(k_events, "boss_nose_extend").size() == 1 and king.extension.pendulum == 30 and king.nose_extended_attack, "T0 nose during king stride_one queues +30t pendulum extension")
	encounters._enter(king, "rush_recover", 20, 90)
	encounters._enter(king, "stride_three", 30, 120)
	encounters._update_pose(king, 30)
	weapons.select_card("黏著鼻屎")
	var king_eye_aim := EYE.direction_to(Encounters.world_point(king.r - 0.51, king.theta, king.y + 2.68))
	var k3_events: Array[Dictionary] = []
	for tick in range(35, 70):
		k3_events.append_array(_step(tick, tick == 35, king_eye_aim))
	_check(_events_of(k3_events, "boss_nose_extend").size() == 1 and king.alive and king.state_end == 195 and king.impact_tick == 195, "T1 nose during king stride_three extends state_end directly by +45t after rush_recover reset")

	# All three weapons intercept boss flywheels in midair (+20 score, cancels 80 wall dmg)
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		encounters._schedule.clear()
		_equip_tier(slot, 0)
		var origin := Encounters.world_point(6.3, 0.0, 2.3)
		var target := Encounters.world_point(4.5, 0.0, Encounters.FRONT_WALL_HEIGHT)
		var wheel := encounters.spawn_enemy_projectile("flywheel", origin, target, 0.0, 105, 80, 0.30, 0, 2.2, "C10-B")
		var pred_t := 52.0 / 105.0
		var apex := origin.lerp(target, pred_t) + Vector3.UP * 2.2 * sin(PI * pred_t)
		var wheel_aim := EYE.direction_to(apex)
		var evs: Array[Dictionary] = []
		for tick in range(1, 70):
			encounters.step(tick)
			evs.append_array(_step(tick, tick == 39, wheel_aim))
		var intercepted := _events_of(evs, "intercept")
		_check(not wheel.alive and intercepted.size() == 1 and intercepted[0].projectile_kind == "flywheel" and weapons.score == 20, "%s intercepts boss flywheel midair for +20 score" % weapons.title())

func _prank_fever_weapons() -> void:
	# 1. All 3 weapon cooldowns halved across T0/T1/T2 + compressed fever spit offsets + spit radius x1.3
	var fever_mouth_volley := [[3], [3, 5, 7], [3, 5, 7, 9, 11]]
	var fever_intervals := [[6, 12, 14], [9, 8, 6], [60, 53, 45]]
	var expected_radii := [[0.048 * 1.3, 0.065 * 1.3, 0.090 * 1.3], [0.065, 0.065, 0.065], [0.070, 0.070, 0.070]]
	for slot in range(3):
		for tier in range(3):
			_start()
			_equip_tier(slot, tier)
			weapons.fever_active = true
			var shots: Array[int] = []
			var expected: Array[int] = []
			var offsets: Array = fever_mouth_volley[tier] if slot == Weapons.MOUTH else [3]
			var period: int = fever_intervals[slot][tier]
			for tick in range(180):
				var ready := weapons.ready(tick)
				var events := _step(tick, true)
				var prepared := not _events_of(events, "prepare").is_empty()
				_check(ready == prepared, "Fever ready() matches sustained prepare at tick %d for %s" % [tick, weapons.title()])
				for event in _events_of(events, "fire"):
					_check(is_equal_approx(float(event.radius), expected_radii[slot][tier]), "Fever fire radius matches spec for %s (got %.4f)" % [weapons.title(), float(event.radius)])
					_check(bool(event.get("golden", false)) == (slot == Weapons.BOMB), "Fever fire golden flag is true only for bomb")
					shots.append(tick)
				if tick % period in offsets:
					expected.append(tick)
			_check(shots == expected, "Fever halved cooldown sustained fire ticks match for %s" % weapons.title())

	# 2. T0 and T1 nose auto-bounce during fever, preserving tier damage and 75t bounce glue
	for tier in [0, 1]:
		_start()
		_equip_tier(Weapons.NOSE, tier)
		weapons.fever_active = true
		var front := _spawn("fn_front_%d" % tier, "D", 0.0, 5.8)
		var rear := _spawn("fn_rear_%d" % tier, "D", 0.0, 8.6)
		var jump_tick := -1
		var sticky_ticks: Array[int] = []
		var saw_fever_bounce_flag := false
		for tick in range(28):
			var events := _step(tick, tick == 0)
			for p in weapons.projectiles:
				if int(p.slot) == Weapons.NOSE and not bool(p.jump) and bool(p.get("fever_bounce", false)):
					saw_fever_bounce_flag = true
			for event in _events_of(events, "fire"):
				if bool(event.jump):
					jump_tick = int(event.tick)
			for event in _events_of(events, "sticky"):
				sticky_ticks.append(int(event.tick))
		var expected_dmg := 1
		var expected_first_glue := 60 if tier == 0 else 90
		var expected_slow := 0 if tier == 0 else 120
		_check(saw_fever_bounce_flag and sticky_ticks.size() == 2 and jump_tick == sticky_ticks[0] and sticky_ticks[1] > jump_tick, "Fever T%d nose marks fever_bounce and auto-bounces to neighbor within 3.2m" % tier)
		if sticky_ticks.size() == 2:
			_check(front.sticky_until == sticky_ticks[0] + expected_first_glue and rear.sticky_until == sticky_ticks[1] + 75, "Fever T%d nose keeps %dt first glue and 75t bounced glue" % [tier, expected_first_glue])
		_check(front.hp == 3 - expected_dmg and rear.hp == 3 - expected_dmg and rear.sticky_slow_duration == expected_slow, "Fever T%d nose bounce preserves tier damage (%d) and post-slow (%d)" % [tier, expected_dmg, expected_slow])
		_check(weapons.score == 40, "Fever doubles first-hit score for both bounced nose targets (2 * 20 = 40)")

	# 3. Golden bomb +0.6m blast radius across all 3 tiers + actual extended reach check
	for tier in range(3):
		_start()
		_equip_tier(Weapons.BOMB, tier)
		weapons.fever_active = true
		var aim := Vector3.FORWARD
		var blast_events: Array[Dictionary] = []
		var saw_golden_proj := false
		for tick in range(60):
			var events := _step(tick, tick == 0, aim)
			for p in weapons.projectiles:
				if int(p.slot) == Weapons.BOMB and bool(p.get("golden", false)):
					saw_golden_proj = true
			blast_events.append_array(_events_of(events, "blast"))
		_check(saw_golden_proj and blast_events.size() == 1, "Fever T%d bomb marks golden projectile and explodes" % tier)
		if blast_events.size() == 1:
			_check(bool(blast_events[0].get("golden", false)) and is_equal_approx(float(blast_events[0].radius), Weapons.BLAST_RADII[tier] + 0.6), "Fever T%d golden bomb expands blast radius by +0.6m to %.1fm" % [tier, Weapons.BLAST_RADII[tier] + 0.6])

	# Verify an enemy at ~2.14m from T0 shield impact is hit ONLY during fever (1.8m vs 2.4m)
	for is_fever in [false, true]:
		_start()
		_equip_tier(Weapons.BOMB, 0)
		weapons.fever_active = is_fever
		var direct := _spawn("gold_center", "H", 0.0, 8.0)
		direct.hp = 10
		var edge := _spawn("gold_edge", "H", 0.0, 9.8)
		edge.hp = 10
		var aim := EYE.direction_to(Encounters.world_point(direct.r, direct.theta, 1.45))
		_single_shot(aim)
		if is_fever:
			_check(edge.hp == 7, "Golden T0 bomb +0.6m blast hits enemy at 2.14m from shield impact")
		else:
			_check(edge.hp == 10, "Normal T0 bomb (1.8m) does not reach enemy at 2.14m from shield impact")

	# 4. All score sources doubled (x2) during fever and back to 1x after fever
	_start()
	weapons.fever_active = true
	var killed := _spawn("fever_score_d", "D", 0.0, 5.2)
	encounters._enter(killed, "charge", 0, 60)
	encounters._update_pose(killed, 0)
	_single_shot(EYE.direction_to(killed.weak_center))
	_check(weapons.score == 40, "Fever doubles enemy weak-kill score (20 -> 40)")
	weapons.add_score(25)
	_check(weapons.score == 90, "Fever doubles add_score(25) save bonus (25 -> 50)")
	var pb := encounters.spawn_enemy_projectile("paintball", Encounters.world_point(6.5, 0.0, 1.45), Encounters.world_point(6.5, 0.0, 1.45), 0.0, 60, 40, 0.28, 100, 0.0)
	var pb_aim := EYE.direction_to(pb.position)
	for tick in range(100, 130):
		_step(tick, tick == 100, pb_aim)
	_check(not pb.alive and weapons.score == 130, "Fever doubles intercept score (20 -> 40)")
	var cat_events: Array[Dictionary] = []
	weapons.launch_catapult(130, Encounters.world_point(7.0, 0.0, 0.0), 0.0, 3, cat_events)
	_check(weapons.score == 160 and bool(weapons.projectiles.back().get("golden", false)), "Fever doubles catapult score (15 -> 30) and marks catapult bomb golden")
	encounters.place_barricade(99, Encounters.world_point(6.0, 0.0, 0.0), 1.4, 300, 130)
	encounters.barricades[0].state = "slick"
	_spawn("fever_slip_d", "D", 0.0, 6.0)
	_step(135, false)
	_check(weapons.score == 180, "Fever doubles first slip score (10 -> 20)")
	weapons.fever_active = false
	weapons.add_score(25)
	_check(weapons.score == 205, "Disabling fever restores 1x scoring immediately")

func _v210_talent_effects() -> void:
	# 1. part_pierce: spit detaching shield pierces into rear enemy (balloon pop pierce also covered in _balloon_weapons)
	_start(["pierce", "part_pierce"])
	var shield_front := _spawn("pp_h", "H", 0.0, 5.2)
	encounters._enter(shield_front, "charge", 0, 60)
	encounters._update_pose(shield_front, 0)
	var rear_d := _spawn("pp_rear", "D", 0.0, 6.2)
	rear_d.hp = 5
	var dir_pp := EYE.direction_to(shield_front.weak_center)
	var pp_events := _single_shot(dir_pp)
	_check(_events_of(pp_events, "detach").size() == 1 and not shield_front.shielded and rear_d.hp == 4, "part_pierce spit detaches front shield and pierces into rear enemy")

	# 2. stumble: nose glue duration +30% (T0: 60 -> 78, T1: 90 -> 117, T2 bounce: 90 -> 117 / 75 -> 98)
	for tier in [0, 1]:
		_start(["stumble"])
		_equip_tier(Weapons.NOSE, tier)
		var target := _spawn("stumble_nose_%d" % tier, "D", 0.0, 8.0)
		var ev := _single_shot()
		var stickies := _events_of(ev, "sticky")
		var expected_dur := 78 if tier == 0 else 117
		_check(stickies.size() == 1 and target.sticky_until == int(stickies[0].tick) + expected_dur, "stumble boosts T%d nose glue duration by +30%% to %d ticks" % [tier, expected_dur])
	_start(["stumble"])
	_equip_tier(Weapons.NOSE, 2)
	var b_front := _spawn("stumble_bf", "H", 0.0, 5.8)
	var b_rear := _spawn("stumble_br", "D", 0.0, 8.6)
	var b_ticks: Array[int] = []
	for tick in range(28):
		for e in _events_of(_step(tick, tick == 0), "sticky"):
			b_ticks.append(int(e.tick))
	_check(b_ticks.size() == 2 and b_front.sticky_until == b_ticks[0] + 117 and b_rear.sticky_until == b_ticks[1] + 98, "stumble boosts T2 nose primary (117t) and bounced (98t) glue durations by +30%%")

	# 3. follow_up: goo_blast secondary wave radius +0.8m (2.4 -> 3.2m) and stacks with STRONG_GLUE (3.2 -> 4.0m)
	_start(["stumble", "follow_up"])
	_equip_tier(Weapons.BOMB, 0)
	var fu_origin := _spawn("fu_origin", "H", 0.0, 8.0)
	fu_origin.hp = 12
	fu_origin.sticky_until = 80
	fu_origin.sticky_recovery = 60
	var fu_in := _spawn("fu_in", "D", 0.0, 13.0)
	var fu_out := _spawn("fu_out", "D", 0.0, 13.4)
	var fu_ev := _single_shot(EYE.direction_to(Encounters.world_point(fu_origin.r, 0.0, 1.45)))
	var fu_goo := _events_of(fu_ev, "goo_blast")
	_check(fu_goo.size() == 1 and is_equal_approx(float(fu_goo[0].radius), 3.2) and fu_in.sticky_until > 0 and fu_out.sticky_until < 0, "follow_up expands goo_blast secondary radius to 3.2m from Katamari endpoint")

	_start(["stumble", "follow_up"])
	_equip_tier(Weapons.BOMB, 0)
	weapons.select_card(Weapons.STRONG_GLUE)
	var stack_origin := _spawn("stack_origin", "H", 0.0, 8.0)
	stack_origin.hp = 12
	stack_origin.sticky_until = 80
	stack_origin.sticky_recovery = 60
	var stack_in := _spawn("stack_in", "D", 0.0, 13.8)
	var stack_out := _spawn("stack_out", "D", 0.0, 14.2)
	var stack_ev := _single_shot(EYE.direction_to(Encounters.world_point(stack_origin.r, 0.0, 1.45)))
	var stack_goo := _events_of(stack_ev, "goo_blast")
	_check(stack_goo.size() == 1 and is_equal_approx(float(stack_goo[0].radius), 4.0) and stack_in.sticky_until > 0 and stack_out.sticky_until < 0, "follow_up stacks with STRONG_GLUE for 4.0m goo_blast secondary radius")

	# 4. slick_master lethal & non-lethal mud slick accounting inside weapons.step()
	_start(["slick_master"])
	encounters.slick_knockback = 1.8
	encounters.slick_damage = 1
	encounters.place_barricade(801, Encounters.world_point(6.0, -30.0, 0.0), 1.4, 300, 0)
	encounters.barricades[0].state = "slick"
	var fragile_slip := _spawn("sm_die", "D", -30.0, 6.0)
	fragile_slip.hp = 1
	var sturdy_slip := _spawn("sm_live", "D", -30.0, 6.4)
	sturdy_slip.hp = 3
	var sm_events := _step(5, false)
	var sm_kills := _events_of(sm_events, "kill")
	var sm_slips := _events_of(sm_events, "slip")
	_check(sm_slips.size() == 2 and sm_kills.size() == 1 and sm_kills[0].enemy.id == "sm_die", "slick_master lethal slip emits kill event alongside slip events")
	_check(not fragile_slip.alive and is_equal_approx(fragile_slip.r, 7.8) and sturdy_slip.alive and sturdy_slip.hp == 2 and is_equal_approx(sturdy_slip.r, 8.2), "slick_master knocks back +1.8m and deals 1 damage")
	_check(weapons.score == 50 and weapons.milestones.left_kill, "slick_master scores +10 first_slip x2 + 20 lethal kill + 10 non-lethal hit = 50 and records left_kill milestone")
