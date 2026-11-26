extends SceneTree

const Campaign := preload("res://campaign.gd")
const Encounters := preload("res://encounters.gd")
const Weapons := preload("res://weapons.gd")

var _failures := 0


func _initialize() -> void:
	for test in ["_check_campaign", "_check_chapter_progression", "_check_boss_revamp", "_check_hp_scaling", "_check_ordinary", "_check_bugler", "_check_resonance_bell", "_check_paint_barrels", "_check_elites", "_check_wall_damage", "_check_wall_escalation", "_check_flip_charge", "_check_clockwork_overdrive", "_check_control", "_check_post_glue_slow", "_check_blocked_lanes", "_check_barricade_lifecycle", "_check_poop_catapult", "_check_balloon_soldier", "_check_mortar_soldier", "_check_v210_talents"]:
		_check(call(test) == true, "%s reached the last check" % test)
	for side in [-1, 1]:
		_check(_check_flip(side), "flip sequence reached the last check")
	print("Encounter smoke: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)


func _check_campaign() -> bool:
	var names := {}
	for level in range(1, 21):
		names[Campaign.LEVEL_NAMES[level - 1]] = true
		_check(not Campaign.brief(level).is_empty(), "Every mission has a briefing")
		var encounter := _march(level)
		_check(encounter != null, "Mission %d completed its schedule check" % level)
		if level == 10:
			_check(_check_mini(encounter), "Mini fight reached the last check")
		elif level == 20:
			_check(_check_king(encounter), "King fight reached the last check")
	_check(names.size() == 20, "All twenty mission names are distinct")
	return true


func _march(level: int) -> Encounters:
	var encounter := Encounters.new()
	encounter.reset(level)
	var boss_kind := "mini" if level == 10 else ("king" if level == 20 else "")
	var waves := Campaign.wave_count(level)
	var counts := PackedInt32Array()
	counts.resize(waves)
	var final_tick := 0
	var last_spawn := 0
	var largest_gap := 0
	var previous_wave := 1
	var spawned := 0
	var minions := encounter.total_enemies - int(not boss_kind.is_empty())
	_check(waves == (2 if not boss_kind.is_empty() else (3 if level <= 6 else 4)) and encounter.wave_number == 1, "Battle opens on the first of fast-paced v3.0 waves")
	_check(Campaign.boss_kind(level) == boss_kind, "Only missions ten and twenty have bosses")
	_check(encounter.flip_available == (level >= 3) and encounter.flip_charge == (Encounters.FLIP_CHARGE_MAX if level >= 3 else 0), "Flip unlocks at mission three with full charge")
	for tick in range(60 * 360):
		encounter.step(tick)
		if encounter.enemies.size() == spawned:
			continue
		_check(encounter.wave_number in [previous_wave, previous_wave + 1], "Waves proceed in order")
		previous_wave = encounter.wave_number
		var gap := tick - last_spawn
		largest_gap = maxi(largest_gap, gap)
		if counts[previous_wave - 1] == 0 and previous_wave > 1:
			_check(gap >= 2 * 60, "A new wave follows a short 2s breather")
		last_spawn = tick
		for index in range(spawned, encounter.enemies.size()):
			var enemy := encounter.enemies[index]
			_check(not enemy.has("fasteners"), "Only bosses carry hammer fasteners")
			_check(enemy.kind in ["D", "S", "H", "B", "C", "W"] and absf(enemy.theta) <= 60.0, "Ordinary formations stay on the playable arc")
			_check(enemy.id == "C%d-%02d" % [level, index + 1], "Tied spawns have stable distinct IDs")
			counts[previous_wave - 1] += 1
			if boss_kind.is_empty() or index < minions - 1:
				encounter.hit(enemy, "body", 100, tick)
		spawned = encounter.enemies.size()
		if spawned == minions:
			final_tick = tick
			break
	_check(spawned == minions and previous_wave == waves, "The schedule dispatched the announced waves and enemies")
	_check(final_tick >= 60 * 20 and final_tick <= 60 * 65 and largest_gap <= 60 * 5, "Fast-paced wave schedule stays within 20-65s spawn window without dead air")
	_check(encounter.barrels.size() == 2, "Wave schedule spawns 2 flanking volatile paint barrels")
	for count in counts:
		_check(count == (20 if not boss_kind.is_empty() else 16), "Each wave carries exact v3.0 group density")
	if boss_kind.is_empty():
		_check(encounter.complete and not encounter.boss_started, "Ordinary missions finish on the last spawn")
	else:
		_check(final_tick <= 60 * 40, "Boss vanguard finishes briskly within 40s before boss entry")
		var last := encounter.enemies.back() as Dictionary
		for tick in range(final_tick + 1, final_tick + 121):
			encounter.step(tick)
		_check(last.alive and not encounter.boss_started and not encounter.complete, "Last minion still blocks the boss after two extra seconds")
		encounter.place_barricade(1, Encounters.world_point(8.0, 0.0, 0.0), 1.35, 180, final_tick + 120)
		_check(encounter.barricades.size() == 1, "The last minion can still be blocked")
		encounter.hit(last, "body", 100, final_tick + 120)
		encounter.step(final_tick + 121)
		_check(encounter.barricades.size() == 1 and encounter.barricades[0].id == 1, "Boss entrance preserves existing barricades")
		encounter.place_barricade(2, Encounters.world_point(10.0, 25.0, 0.0), 2.0, 300, encounter.boss_tick)
		_check(encounter.barricades.size() == 2 and encounter.can_place_barricade(Encounters.world_point(7.0, 0.0, 0.0)), "New barricades remain allowed during boss fights")
		encounter.barricades.clear()
		var boss := encounter.enemies.back() as Dictionary
		_check(encounter.boss_tick == final_tick + 121 and boss.kind == boss_kind and boss.r == 8.0, "Sole boss spawns just after the last kill in its birth pose")
		_check(encounter.complete and encounter.boss_started and encounter.flip_available and encounter.flip_charge == Encounters.FLIP_CHARGE_MAX, "Boss closes the spawn schedule while keeping flip available")
		_check(encounter.activate_flip(1, encounter.boss_tick) and not encounter.flip_available and encounter.flip_charge == 0, "Flip can be activated during a boss fight")
	print("Mission %02d   waves=%d   minions=%d   last_spawn=%.1fs   longest_gap=%.1fs   boss=%s" % [level, waves, minions, final_tick / 60.0, largest_gap / 60.0, boss_kind])
	return encounter


func _check_ordinary() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	encounter.step(0)
	var drum := encounter.enemies[0]
	encounter._spawn("near", "D", 15, 6.29, 0)
	var near := encounter.enemies.back() as Dictionary
	encounter._spawn("spring", "S", 20, 8.0, 0)
	var spring := encounter.enemies.back() as Dictionary
	encounter._spawn("shield", "H", -20, 5.9, 0)
	var shield := encounter.enemies.back() as Dictionary
	_check(drum.r == 16.0 and drum.theta == 0.0, "D preserves its central birth pose")
	var strikes_seen := {}
	for tick in range(1, 537):
		encounter.step(tick)
		match tick:
			1:
				_check(is_equal_approx(drum.r, 16.0 - 1.4 / 60.0), "D moves at 1.4 m/s from tick one")
			54:
				_check(spring.state == "jump" and is_equal_approx(spring.r, 6.64) and is_equal_approx(spring.y, 0.65), "S reaches its apex halfway through the jump")
			60:
				_check(shield.shield_closed and shield.state == "shield_lift", "H lifts its shield on reaching the wall")
			84:
				_check(shield.weak == "shoulder" and shield.impact_tick == 180, "H exposes its shoulder for a 96-tick charge after lifting for 24")
			144:
				_check(is_equal_approx(near.r, 5.5) and near.state == "reset", "D rebounds 0.6 m in 24 ticks")
			180:
				_check(encounter.hit(shield, "shoulder", 1, tick) == "detach" and shield.hp == 6 and not shield.shielded, "Due-tick detach removes the shield and preserves HP")
			211:
				_check(spring.state == "land" and is_equal_approx(spring.r, 5.8), "S rebounds 0.9 m in 24 ticks")
			216:
				_check(shield.state == "walk", "H returns to walking after 36 ticks of stagger")
			476:
				_check(drum.r == 4.9 and drum.impact_tick == 536, "D stops at the wall and charges for sixty ticks")
			536:
				_check(drum.weak == "chest" and drum.weak_center.is_equal_approx(Vector3(0.0, 1.45, -4.6)), "D chest is exposed on the strike tick")
				_check(encounter.hit(drum, "chest", 1, tick) == "kill", "D chest kills at the exact deadline")
		for strike in encounter.impacts(tick):
			if not strikes_seen.has(strike.enemy.id):
				strikes_seen[strike.enemy.id] = tick
	_check(strikes_seen.get("near") == 120 and strikes_seen.get("spring") == 187, "D and S reach their first strike on schedule")
	_check(not strikes_seen.has(drum.id) and strikes_seen.get("shield", 0) > 180, "Same-tick death and detach cancel the due blows")
	return true


func _check_blocked_lanes() -> bool:
	for placement in ["clear", "ahead", "beside", "passed"]:
		var encounter := Encounters.new()
		for kind in ["D", "H", "S"]:
			encounter._spawn(kind, kind, 20.0, 12.0, 0)
		if placement != "clear":
			var center := Encounters.world_point(12.3 if placement == "passed" else 10.0, -20.0 if placement == "beside" else 20.0, 0.0)
			encounter.place_barricade(1, center, 1.35, 180, 0)
		var spring := encounter.enemies[2]
		var strikes := {}
		for tick in range(1, 701):
			encounter.step(tick)
			if placement == "ahead":
				if tick in [54, 78, 179]:
					for enemy in encounter.enemies:
						_check(is_equal_approx(enemy.r, 11.35) and enemy.hp == Encounters.INITIAL_HP[enemy.kind], "The pile holds the enemy at its edge without damage")
				if tick == 54:
					_check(is_equal_approx(spring.y, 0.65), "A blocked spring rises to its apex")
				if tick == 78:
					_check(spring.state == "land" and spring.y == 0.0, "A blocked spring completes its landing")
				if tick == 180:
					_check(encounter.barricades.is_empty() and is_equal_approx(encounter.enemies[0].r, 11.35 - 1.4 / 60.0), "Walk resumes at normal speed on the expiry tick")
				if tick == 211:
					_check(is_equal_approx(spring.r, 11.35 - 3.4 / 60.0), "The released spring travels only its first fresh jump step")
			for impact in encounter.impacts(tick):
				if not strikes.has(impact.kind):
					strikes[impact.kind] = tick
		var expected := {"D": 516, "H": 686, "S": 468} if placement == "ahead" else {"D": 365, "H": 546, "S": 300}
		_check(strikes == expected, "%s pile, first wall strikes: %s" % [placement, strikes])
	return true


func _check_barricade_lifecycle() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	var wall := Encounters.world_point(Encounters.WALL_RADIUS, -60, 0.0)
	var far := Encounters.world_point(Encounters.FAR_RADIUS, 60, 0.0)
	_check(encounter.can_place_barricade(wall) and encounter.can_place_barricade(far), "Sector edges pass can_place_barricade")
	encounter.place_barricade(1, wall + Vector3.UP, 1.4, 240, 0)
	encounter.place_barricade(2, far, 1.8, 300, 0)
	for outside in [wall * 0.99, far * 1.01, Encounters.world_point(8.0, -60.1, 0.0), Encounters.world_point(8.0, 60.1, 0.0), Vector3.BACK * 8.0]:
		_check(not encounter.can_place_barricade(outside), "Out-of-sector points fail can_place_barricade")
		encounter.place_barricade(3, outside, 2.2, 360, 0)
	_check(encounter.barricades == [
		{"id": 1, "position": wall, "radius": 1.4, "expires": 240, "state": "solid"},
		{"id": 2, "position": far, "radius": 1.8, "expires": 300, "state": "solid"}
	], "Both edges of the sector accept grounded solid piles and invalid placements leave them intact")
	encounter.place_barricade(4, far, 2.2, 360, 3)
	_check(encounter.barricades.size() == 2 and encounter.barricades[0].id == 1 and encounter.barricades[1].id == 4 and encounter.barricades[1].expires == 363 and encounter.barricades[1].state == "solid", "A second shot at the same spot renews one pile")

	encounter._spawn("at-wall", "D", -60.0, Encounters.WALL_RADIUS, 0)
	encounter._spawn("charging", "D", -60.0, Encounters.WALL_RADIUS, 0)
	var walker := encounter.enemies[0]
	encounter._enter(encounter.enemies[1], "charge", 0, 4)
	encounter.step(4)
	var impacts := encounter.impacts(4)
	_check(walker.state == "walk" and walker.r == Encounters.WALL_RADIUS, "A pile at a walker's feet holds it on the wall line")
	_check(impacts.size() == 1 and impacts[0].enemy.id == "charging", "A wall strike already winding up still lands")
	encounter.place_barricade(5, Encounters.world_point(8.0, 0.0, 0.0), 1.4, 240, 5)
	encounter.step(5)
	_check(walker.state == "charge" and encounter.barricades[0].id == 4 and encounter.barricades[1].id == 5, "A third pile replaces the oldest and immediately frees its lane")
	encounter.reset(1)
	_check(encounter.barricades.is_empty(), "Restart removes all barricades")
	return true


func _check_hp_scaling() -> bool:
	var encounter := Encounters.new()
	for entry in [
		[1, {"D": 3, "S": 2, "H": 6, "B": 3, "C": 4, "W": 5}],
		[5, {"D": 3, "S": 2, "H": 6, "B": 3, "C": 4, "W": 5}],
		[6, {"D": 3, "S": 2, "H": 7, "B": 3, "C": 4, "W": 5}],
		[7, {"D": 4, "S": 3, "H": 7, "B": 4, "C": 5, "W": 6}],
		[11, {"D": 4, "S": 3, "H": 8, "B": 4, "C": 5, "W": 6}],
		[20, {"D": 6, "S": 5, "H": 9, "B": 6, "C": 7, "W": 8}],
	]:
		var lv: int = entry[0]
		var expected: Dictionary = entry[1]
		encounter.reset(lv)
		for kind in ["D", "S", "H", "B", "C", "W"]:
			encounter._spawn("%s_%d" % [kind, lv], kind, 0.0, 12.0, 0)
			var enemy := encounter.enemies.back() as Dictionary
			_check(enemy.hp == expected[kind], "Level %d %s starts with %d HP (got %d)" % [lv, kind, expected[kind], enemy.hp])
	return true


func _check_bugler() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	encounter._schedule.clear()
	encounter._spawn("bugler", "W", 0.0, 9.6, 0)
	var bugler := encounter.enemies.back() as Dictionary
	encounter._spawn("ally_near", "D", 0.0, 13.5, 0)
	var ally_near := encounter.enemies.back() as Dictionary
	ally_near.slow_until = 500
	ally_near.slow_factor = 0.6
	encounter._spawn("ally_far", "D", 45.0, 15.5, 0)
	var ally_far := encounter.enemies.back() as Dictionary
	ally_far.slow_until = 500
	ally_far.slow_factor = 0.6
	_check(bugler.hp == 5 and bugler.state == "walk", "Lv1 W starts with 5 HP in walk state")
	var bugle_start := -1
	var buff_events: Array[Dictionary] = []
	var second_bugle := -1
	var r_before_haste := 0.0
	var r_after_haste := 0.0
	for tick in range(1, 270):
		if buff_events.size() == 1 and tick == int(buff_events[0].tick) + 1:
			r_before_haste = ally_near.r
		encounter.step(tick)
		if bugle_start < 0 and bugler.state == "bugle":
			bugle_start = tick
			_check(is_equal_approx(bugler.r, 9.5) and bugler.weak == "horn" and is_equal_approx(bugler.weak_radius, 0.25), "W stops at r=9.5 and exposes horn weak point on entering bugle")
			_check(encounter.can_glue(bugler, tick), "W accepts glue during bugle state")
		elif buff_events.size() == 1 and second_bugle < 0 and bugler.state == "bugle":
			second_bugle = tick
		for ev in encounter.consume_events():
			if ev.kind == "bugler_buff":
				buff_events.append(ev)
				_check(tick == bugle_start + 75, "W completes bugle after exactly 75 ticks")
				_check(is_equal_approx(float(ev.radius), 4.5) and int(ev.affected) == 1, "Bugler buff affects only allies within 4.5m horizontal radius")
				_check(ally_near.haste_until == tick + 180 and ally_near.slow_until == -1 and is_equal_approx(ally_near.slow_factor, 1.0), "Buffed ally receives 180t haste and clears slow")
				_check(ally_far.haste_until < 0 and ally_far.slow_until == 500 and is_equal_approx(ally_far.slow_factor, 0.6), "Ally beyond 4.5m is unaffected by bugler buff")
		if buff_events.size() == 1 and tick == int(buff_events[0].tick) + 1:
			r_after_haste = ally_near.r
	_check(buff_events.size() == 1 and second_bugle == bugle_start + 240, "W repeats bugle every 240 ticks (75t bugle + 165t walk)")
	_check(is_equal_approx(r_before_haste - r_after_haste, 1.4 * 1.5 / 60.0), "Hasted ally moves at 1.5x base speed")

	var backlash_enc := Encounters.new()
	backlash_enc.reset(1)
	backlash_enc._schedule.clear()
	backlash_enc._spawn("w_snipe", "W", 0.0, 9.0, 0)
	var w_snipe := backlash_enc.enemies.back() as Dictionary
	backlash_enc._spawn("charger_near", "D", 0.0, 4.9, 0)
	var charger_near := backlash_enc.enemies.back() as Dictionary
	backlash_enc._enter(charger_near, "charge", 0, 20)
	backlash_enc._update_pose(charger_near, 0)
	backlash_enc._spawn("air_charger", "B", 0.0, 4.9, 0)
	var air_charger := backlash_enc.enemies.back() as Dictionary
	backlash_enc._enter(air_charger, "charge", 0, 40)
	backlash_enc._update_pose(air_charger, 0)
	backlash_enc._spawn("far_buddy", "D", 0.0, 14.0, 0)
	var far_buddy := backlash_enc.enemies.back() as Dictionary
	backlash_enc.step(1)
	_check(w_snipe.state == "bugle" and w_snipe.weak == "horn", "W inside r<=9.5 enters bugle immediately")
	var result := backlash_enc.hit(w_snipe, "horn", 1, 10)
	var evs := backlash_enc.consume_events()
	_check(result == "kill" and not w_snipe.alive, "Hitting horn during bugle one-shots W")
	_check(evs.size() == 1 and evs[0].kind == "bugler_backlash" and int(evs[0].affected) == 2 and is_equal_approx(float(evs[0].radius), 4.5), "Horn snipe emits bugler_backlash for allies within 4.5m")
	_check(charger_near.stun_until == 70 and charger_near.state == "walk" and charger_near.impact_tick == -1, "Backlash stuns nearby ally for 60 ticks and cancels its active charge")
	_check(air_charger.stun_until == 70 and air_charger.state == "fly" and air_charger.impact_tick == -1, "Backlash returns charging balloon B to fly rather than walk")
	_check(far_buddy.stun_until < 0, "Backlash does not stun ally beyond 4.5m")

	var slip_enc := Encounters.new()
	slip_enc.reset(1)
	slip_enc._schedule.clear()
	slip_enc.place_barricade(77, Encounters.world_point(11.0, 0.0, 0.0), 1.4, 300, 0)
	slip_enc.barricades[0].state = "slick"
	slip_enc._spawn("w_slip", "W", 0.0, 11.0, 0)
	var w_slip := slip_enc.enemies.back() as Dictionary
	var slip_evs := slip_enc.check_mud_slicks(5)
	_check(slip_evs.size() == 1 and w_slip.state == "slip" and w_slip.weak == "horn", "Mud slick forces W into slip state exposing horn weak point")
	return true


func _check_resonance_bell() -> bool:
	var bell_levels := [6, 8, 9, 11, 13, 14, 16, 17, 18, 19]
	for lv in range(1, 21):
		var angles := Campaign.bell_angles(lv)
		if lv in bell_levels:
			_check(angles.size() == 1 and angles[0] in [-30.0, 0.0, 30.0], "Level %d configures a resonance bell at -30/0/+30 (got %s)" % [lv, str(angles)])
		else:
			_check(angles.is_empty(), "Level %d has no resonance bell (got %s)" % [lv, str(angles)])

	var encounter := Encounters.new()
	encounter.reset(6)
	encounter._schedule.clear()
	_check(encounter.bells.size() == 1 and is_equal_approx(float(encounter.bells[0].r), 10.5) and is_equal_approx(float(encounter.bells[0].y), 2.6) and is_equal_approx(float(encounter.bells[0].radius), 0.38), "Level 6 initializes resonance bell at r=10.5, y=2.6, radius=0.38")
	var theta: float = float(encounter.bells[0].theta)
	encounter._spawn("bell_d", "D", theta, 10.5, 0)
	var bell_d := encounter.enemies.back() as Dictionary
	encounter._spawn("bell_h", "H", theta, 13.8, 0)
	var bell_h := encounter.enemies.back() as Dictionary
	encounter._spawn("bell_w", "W", theta, 7.2, 0)
	var bell_w := encounter.enemies.back() as Dictionary
	encounter._spawn("bell_c", "C", theta, 11.5, 0)
	var bell_c := encounter.enemies.back() as Dictionary
	encounter._spawn("bell_out", "D", theta, 14.8, 0)
	var bell_out := encounter.enemies.back() as Dictionary

	var ring := encounter.ring_bell(0, 10)
	_check(not ring.is_empty() and ring.kind == "bell_ring" and int(ring.affected) == 4 and is_equal_approx(float(ring.radius), 3.8) and int(encounter.bells[0].ready_tick) == 910, "Ringing bell stuns 4 ordinary enemies within 3.8m and starts 900t cooldown")
	_check(bell_d.hp == 3 and bell_d.stun_until == 70 and bell_d.bell_stun_until == 70 and bell_d.weak == "chest", "Bell stuns D for 60t with 0 damage and forces chest weak point open")
	_check(bell_h.hp == 7 and bell_h.stun_until == 70 and bell_h.bell_stun_until == 70 and not bell_h.shield_closed and bell_h.weak == "shoulder", "Bell opens shielded H shield and exposes shoulder weak point without damage")
	_check(bell_w.hp == 5 and bell_w.stun_until == 70 and bell_w.bell_stun_until == 70 and bell_w.weak == "horn", "Bell exposes W horn weak point without damage")
	_check(bell_c.hp == 4 and bell_c.stun_until == 70 and bell_c.bell_stun_until == 70 and bell_c.weak == "breech", "Bell exposes C breech weak point without damage")
	_check(bell_out.stun_until < 0 and bell_out.weak.is_empty(), "Enemy outside 3.8m is unaffected by bell")
	_check(encounter.hit(bell_h, "shoulder", 1, 20) == "detach" and not bell_h.shielded, "Bell-exposed H shoulder can be detached immediately")
	_check(encounter.ring_bell(0, 11).is_empty() and encounter.ring_bell(0, 909).is_empty(), "Bell cannot be rung again during 900-tick cooldown")
	encounter.step(70)
	_check(bell_d.weak.is_empty() and bell_d.stun_until == 70, "Bell stun expires cleanly after 60 ticks")
	var ring_again := encounter.ring_bell(0, 910)
	_check(not ring_again.is_empty() and ring_again.kind == "bell_ring" and int(encounter.bells[0].ready_tick) == 1810, "Bell becomes ready again after 900 ticks")
	return true


func _check_paint_barrels() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	_check(encounter.barrels.is_empty(), "Barrels wait for first wave step so pure unit setups start clean")
	encounter.step(0)
	_check(encounter.barrels.size() == 2 and is_equal_approx(float(encounter.barrels[0].theta), -24.0) and is_equal_approx(float(encounter.barrels[1].theta), 24.0), "Wave 1 spawns 2 flanking paint barrels at -24 and +24 deg")
	encounter.add_barrel(0.0, 9.0)
	_check(encounter.barrels.size() == 2 and is_equal_approx(float(encounter.barrels[1].theta), 0.0), "MAX_BARRELS caps active field barrels at 2")
	encounter.barrels[0].alive = false
	encounter.step(1)
	_check(encounter.barrels.size() == 1, "Dead paint barrels are pruned on next encounter step")
	encounter.reset(1)
	_check(encounter.barrels.is_empty(), "reset() clears paint barrels")
	return true


func _check_elites() -> bool:
	var lv5_schedule := Campaign.schedule(5)
	var lv5_elites := lv5_schedule.filter(func(e: Dictionary) -> bool: return bool(e.get("elite", false)))
	_check(lv5_elites.size() == 1 and lv5_elites[0].kind == "H" and int(lv5_elites[0].wave) == Campaign.wave_count(5), "Level 5 final wave injects 1 elite Brass Heavy Shield Captain (H)")

	var lv15_schedule := Campaign.schedule(15)
	var lv15_elites := lv15_schedule.filter(func(e: Dictionary) -> bool: return bool(e.get("elite", false)))
	_check(lv15_elites.size() >= 3 and lv15_elites.all(func(e: Dictionary) -> bool: return int(e.wave) == Campaign.wave_count(15)), "Level 15 final wave injects elite wave markers")

	var encounter := Encounters.new()
	encounter.reset(5)
	encounter._schedule.clear()
	encounter._spawn("captain", "H", 0.0, 4.9, 0, 6, true)
	var captain := encounter.enemies.back() as Dictionary
	_check(captain.elite and captain.hp == 14 and captain.shoulder_fasteners == 2 and captain.shielded, "Lv5 elite H starts with 14 HP and 2 shoulder fasteners")
	encounter._enter(captain, "charge", 0, 96)
	encounter._update_pose(captain, 0)
	_check(encounter.hit(captain, "shoulder", 1, 10) == "interrupt", "First shoulder hit on elite H interrupts instead of detaching")
	_check(captain.shielded and captain.shoulder_fasteners == 1 and captain.state == "stagger" and captain.state_end == 28, "First shoulder hit drops fasteners to 1 and staggers for 18 ticks")
	_check(encounter.hit(captain, "shoulder", 1, 11) == "miss", "Second shot during 18-tick stagger cannot break second fastener")
	encounter._enter(captain, "charge", 30, 96)
	encounter._update_pose(captain, 30)
	_check(encounter.hit(captain, "shoulder", 1, 35) == "detach", "Second shoulder hit on elite H detaches shield")
	_check(not captain.shielded and captain.shoulder_fasteners == 0 and captain.state == "stagger" and captain.state_end == 71 and captain.hp == 14, "Second shoulder hit removes shield, preserves 14 HP, and staggers 36 ticks")

	var lv15 := Encounters.new()
	lv15.reset(15)
	lv15._schedule.clear()
	lv15._spawn("e_d", "D", 0.0, 12.0, 0, 7, true)
	lv15._spawn("e_s", "S", 10.0, 12.0, 0, 7, true)
	lv15._spawn("e_w", "W", -10.0, 12.0, 0, 7, true)
	_check(lv15.enemies[0].hp == ceili(5.0 * 1.5) and lv15.enemies[1].hp == ceili(4.0 * 1.5) and lv15.enemies[2].hp == ceili(7.0 * 1.5), "Non-H elites scale HP by ceil(scaled_hp * 1.5)")
	return true


func _check_post_glue_slow() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	encounter._spawn("walk_d", "D", 0.0, 14.0, 0)
	encounter._spawn("jump_s", "S", 10.0, 14.0, 0)
	encounter._spawn("cleared_d", "D", -10.0, 14.0, 0)
	var walker := encounter.enemies[0]
	var jumper := encounter.enemies[1]
	var cleared := encounter.enemies[2]
	walker.sticky_until = 90
	walker.sticky_recovery = 60
	walker.sticky_slow_duration = 120
	jumper.sticky_until = 90
	jumper.sticky_recovery = 60
	jumper.sticky_slow_duration = 120
	cleared.sticky_until = 90
	cleared.sticky_recovery = 60
	cleared.sticky_slow_duration = 120
	var r_before_slow := 0.0
	var r_after_first_slow := 0.0
	var r_before_restore := 0.0
	var r_after_restore := 0.0
	var s_jump_before := 0.0
	var s_jump_after := 0.0
	for tick in range(1, 215):
		if tick == 40:
			encounter.bomb_recovery(cleared, tick)
			_check(cleared.sticky_slow_duration == 0 and cleared.slow_until < 0, "Blast recovery clears pending post-glue slow")
		if tick == 90:
			r_before_slow = walker.r
		if tick == 120:
			s_jump_before = jumper.r
		if tick == 210:
			r_before_restore = walker.r
		encounter.step(tick)
		if tick == 90:
			r_after_first_slow = walker.r
			_check(walker.slow_until == 210 and is_equal_approx(walker.slow_factor, 0.6), "Natural glue expiry activates 120-tick 40% slow")
			_check(cleared.slow_until < 0 and is_equal_approx(cleared.slow_factor, 1.0), "Blast-cleared glue does not trigger post-glue slow")
		if tick == 120:
			s_jump_after = jumper.r
		if tick == 210:
			r_after_restore = walker.r
			_check(is_equal_approx(walker.slow_factor, 1.0), "Slow factor restores to 1.0 on expiry tick")
	_check(is_equal_approx(r_before_slow - r_after_first_slow, 1.4 * 0.6 / 60.0), "Slowed D walks at 60% speed")
	_check(is_equal_approx(s_jump_before - s_jump_after, 3.4 * 0.6 / 60.0), "Slowed S jumps at 60% speed")
	_check(is_equal_approx(r_before_restore - r_after_restore, 1.4 / 60.0), "D returns to full speed once slow expires")
	return true


func _check_wall_damage() -> bool:
	var encounter := Encounters.new()
	_check(Encounters.WALL_MAX_HP == 600, "The wall has 600 maximum health")
	_check(Encounters.WALL_DAMAGE == {"D": 35, "S": 25, "H": 55, "B": 45, "C": 40, "W": 20, "mini": 220, "king": 300}, "Wall damage table matches Wave 3 baseline")
	for level in [1, 4, 5, 10, 20]:
		encounter.reset(level)
		for kind in ["D", "S", "H", "B", "C", "W"]:
			encounter._spawn(kind, kind, 0, 4.9, 0)
			var enemy: Dictionary = encounter.enemies.back()
			encounter._enter(enemy, "charge", 0, 20)
			encounter._update_pose(enemy, 20)
		var damage: Array = encounter.impacts(20).map(func(strike: Dictionary) -> int: return strike.damage)
		var extra := floori((level - 1) / 4.0) * 3
		_check(damage == [35 + extra, 25 + extra, 55 + extra, 45 + extra, 40 + extra, 20 + extra], "Enemy attacks have base damage plus +3 every 4 levels (level %d got %s)" % [level, damage])
	return true


func _check_wall_escalation() -> bool:
	var encounter := Encounters.new()
	encounter.reset(3)
	encounter._spawn("esc", "D", 0.0, 4.9, 0)
	var enemy := encounter.enemies[0]
	_check(enemy.wall_strikes == 0, "New enemy starts with zero wall strikes")
	var damages: Array[int] = []
	var multipliers: Array[float] = []
	var counts: Array[int] = []
	for index in range(4):
		var strike_tick := (index + 1) * 20
		encounter._enter(enemy, "charge", strike_tick - 10, 10)
		encounter._update_pose(enemy, strike_tick)
		var strikes := encounter.impacts(strike_tick)
		_check(strikes.size() == 1, "Escalation strike %d lands" % (index + 1))
		if strikes.size() == 1:
			damages.append(int(strikes[0].damage))
			multipliers.append(float(strikes[0].multiplier))
			counts.append(int(strikes[0].strike_count))
	_check(damages == [35, 53, 70, 70], "Same ordinary enemy escalates 1.0x / 1.5x / 2.0x / 2.0x (got %s)" % [damages])
	_check(multipliers == [1.0, 1.5, 2.0, 2.0] and counts == [1, 2, 3, 4], "Strike dict reports multiplier and consecutive strike count")
	_check(encounter.activate_flip(-1, 100), "Flip activates on level 3")
	enemy.r = 4.9
	encounter._enter(enemy, "charge", 100, 100)
	encounter._update_pose(enemy, 100)
	for tick in range(101, 252):
		encounter.step(tick)
		encounter.flip_step(tick)
	_check(enemy.wall_strikes == 0, "Flip resets consecutive wall strikes back to zero")
	encounter._enter(enemy, "charge", 260, 10)
	encounter._update_pose(enemy, 270)
	var after_flip := encounter.impacts(270)
	_check(after_flip.size() == 1 and after_flip[0].damage == 35 and is_equal_approx(after_flip[0].multiplier, 1.0) and after_flip[0].strike_count == 1, "After flip, wall strike resets to 1.0x")
	encounter._enter(enemy, "charge", 280, 10)
	encounter._update_pose(enemy, 290)
	var second_again := encounter.impacts(290)
	_check(second_again.size() == 1 and second_again[0].damage == 53 and enemy.wall_strikes == 2, "Second strike escalates again before helper reset")
	encounter.reset_wall_strikes(enemy)
	_check(enemy.wall_strikes == 0, "reset_wall_strikes helper resets escalation for mud_slick")
	encounter._enter(enemy, "charge", 300, 10)
	encounter._update_pose(enemy, 310)
	var after_helper := encounter.impacts(310)
	_check(after_helper.size() == 1 and after_helper[0].damage == 35 and is_equal_approx(after_helper[0].multiplier, 1.0), "After reset_wall_strikes, wall strike returns to 1.0x")
	return true


func _check_flip_charge() -> bool:
	var low := Encounters.new()
	low.reset(2)
	low.add_flip_charge(100, 10)
	_check(low.flip_charge == 0 and not low.flip_available, "Flip charge stays locked before level 3")

	var encounter := Encounters.new()
	encounter.reset(3)
	_check(encounter.flip_charge == 100 and encounter.flip_available, "Level 3 opens with full flip charge")
	_check(encounter.activate_flip(-1, 0) and encounter.flip_charge == 0 and not encounter.flip_available, "First flip consumes 100 charge")
	_check(encounter.is_flip_running(0) and encounter.is_flip_running(150) and not encounter.is_flip_running(151), "Flip running window spans [start, start + 150]")
	encounter.add_flip_charge(100, 50)
	_check(encounter.flip_charge == 100 and not encounter.flip_available, "Reaching 100 during flip animation waits until flip finishes")
	encounter.step(150)
	_check(not encounter.flip_available, "Flip remains unavailable on final animation tick 150")
	encounter.step(151)
	_check(encounter.flip_available, "Flip automatically unlocks once animation ends at tick 151")

	var wave_enc := Encounters.new()
	wave_enc.reset(3)
	_check(wave_enc.activate_flip(1, 0), "Consume opening flip before wave clear test")
	var wave1_cleared_tick := -1
	for tick in range(1, 3000):
		wave_enc.step(tick)
		for enemy in wave_enc.enemies:
			if enemy.alive and int(enemy.wave) == 1:
				wave_enc.hit(enemy, "body", 100, tick)
		var clears := wave_enc.consume_wave_clears()
		if not clears.is_empty():
			_check(clears == [1], "Clearing all wave 1 enemies reports wave 1 clear once")
			wave1_cleared_tick = tick
			break
	_check(wave1_cleared_tick > 0 and wave_enc.flip_charge == 25, "Wave clear grants +25 flip charge")
	wave_enc.step(wave1_cleared_tick + 1)
	_check(wave_enc.consume_wave_clears().is_empty() and wave_enc.flip_charge == 25, "Cleared wave cannot award +25 a second time")
	wave_enc.add_flip_charge(12, wave1_cleared_tick + 2)
	wave_enc.add_flip_charge(12, wave1_cleared_tick + 3)
	wave_enc.add_flip_charge(12, wave1_cleared_tick + 4)
	wave_enc.add_flip_charge(20, wave1_cleared_tick + 5)
	wave_enc.add_flip_charge(20, wave1_cleared_tick + 6)
	_check(wave_enc.flip_charge == 100 and wave_enc.flip_available, "Wave clear + weak kills + saves recharge flip to 100")

	var repeat := Encounters.new()
	repeat.reset(3)
	repeat._spawn("twice", "D", 0.0, 7.5, 0)
	var target := repeat.enemies[0]
	repeat._spawn("save24", "D", -20.0, 4.9, 0)
	var save24 := repeat.enemies[1]
	repeat._spawn("save25", "D", 20.0, 4.9, 0)
	var save25 := repeat.enemies[2]
	_check(repeat.activate_flip(-1, 0), "First flip starts at tick 0")
	repeat._enter(save24, "charge", 0, 30 + 2 * 18 + 24)
	repeat._update_pose(save24, 0)
	repeat._enter(save25, "charge", 0, 30 + 4 * 18 + 25)
	repeat._update_pose(save25, 0)
	var first_flip_hits := 0
	var saved_ids: Array[String] = []
	for tick in range(1, 152):
		repeat.step(tick)
		for event in repeat.flip_step(tick):
			if event.age == 0:
				for e in event.affected:
					if e.id == "twice":
						first_flip_hits += 1
				for s in event.saved:
					saved_ids.append(s.enemy.id)
	_check(first_flip_hits == 1 and target.last_flip_tick == 0, "First flip launches surviving enemy once")
	_check(saved_ids == ["save24"], "Flip save window accepts 24 ticks and rejects 25 ticks (got %s)" % [saved_ids])
	repeat.add_flip_charge(100, 160)
	_check(repeat.flip_available and repeat.activate_flip(1, 160), "Recharged flip activates a second time")
	target.r = 5.5
	var second_flip_hits := 0
	for tick in range(161, 312):
		repeat.step(tick)
		for event in repeat.flip_step(tick):
			if event.age == 0:
				for e in event.affected:
					if e.id == "twice":
						second_flip_hits += 1
	_check(second_flip_hits == 1 and target.last_flip_tick == 160 and target.alive, "Second flip activation launches the same surviving enemy again")
	return true


func _check_clockwork_overdrive() -> bool:
	var encounter := Encounters.new()
	encounter.reset(3)
	_check(is_equal_approx(encounter.flip_charge_multiplier, 1.0) and encounter.flip_landing_damage == 0, "Flip overdrive defaults to 1.0x charge and 0 landing damage")
	_check(encounter.activate_flip(-1, 0) and encounter.flip_charge == 0, "Consume opening flip before overdrive charge test")
	encounter.flip_charge_multiplier = 1.4
	encounter.add_flip_charge(10, 160)
	_check(encounter.flip_charge == 14, "1.4x multiplier turns +10 charge into +14")
	encounter.add_flip_charge(12, 161)
	_check(encounter.flip_charge == 31, "1.4x multiplier turns +12 charge into +17 (total 31)")
	encounter.add_flip_charge(15, 162)
	_check(encounter.flip_charge == 52, "1.4x multiplier turns +15 charge into +21 (total 52)")
	encounter.add_flip_charge(20, 163)
	_check(encounter.flip_charge == 80, "1.4x multiplier turns +20 charge into +28 (total 80)")
	encounter.add_flip_charge(25, 164)
	_check(encounter.flip_charge == 100 and encounter.flip_available, "1.4x multiplier clamps flip charge at 100 and re-enables flip")

	encounter.flip_landing_damage = 2
	encounter._spawn("land_survive", "D", -50.0, 5.5, 164)
	var survivor := encounter.enemies.back() as Dictionary
	encounter._spawn("land_die", "S", -50.0, 6.0, 164)
	var fragile := encounter.enemies.back() as Dictionary
	_check(survivor.hp == 3 and fragile.hp == 2, "Test enemies start with 3 HP (D) and 2 HP (S)")
	_check(encounter.activate_flip(-1, 165), "Activate flip with overdrive landing damage = 2")
	var landing_results := {}
	for tick in range(166, 260):
		encounter.step(tick)
		for imp in encounter.consume_flip_impacts():
			landing_results[imp.enemy.id] = imp.result
		encounter.flip_step(tick)
	_check(survivor.alive and survivor.hp == 1 and survivor.state == "walk" and landing_results.get("land_survive", "") == "hit", "Overdrive flip landing deals 2 damage to 3-HP D and leaves it walking at 1 HP")
	_check(not fragile.alive and fragile.hp == 0 and landing_results.get("land_die", "") == "kill", "Overdrive flip landing deals 2 damage and kills 2-HP S on touchdown")

	encounter.reset(3)
	_check(is_equal_approx(encounter.flip_charge_multiplier, 1.0) and encounter.flip_landing_damage == 0 and encounter.consume_flip_impacts().is_empty(), "reset() clears flip_charge_multiplier, flip_landing_damage, and pending impacts")
	return true


func _check_control() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	for tick in range(642):
		encounter.step(tick)
		var enemy := encounter.enemies[0]
		match tick:
			10:
				_check(encounter.can_glue(enemy, tick), "walking D accepts glue")
				enemy.sticky_until = 100
				enemy.sticky_recovery = 60
			100:
				_check(enemy.sticky_recovery == 59 and not encounter.can_glue(enemy, tick), "glue recovery starts on the first normal tick")
			158:
				_check(enemy.sticky_recovery == 1, "59 normal ticks are insufficient to glue again")
			159:
				_check(encounter.can_glue(enemy, tick), "60 normal ticks restore glue eligibility")
			625:
				_check(enemy.impact_tick == tick and encounter.can_glue(enemy, tick), "a still-open wall charge accepts glue on its due tick")
				enemy.sticky_until = tick + 90
				enemy.sticky_recovery = 60
			626:
				encounter.bomb_recovery(enemy, tick)
				_check(enemy.sticky_until == -1 and enemy.blast_until == 644, "blast releases glue and starts an 18-tick reaction")
		var strikes := encounter.impacts(tick)
		if tick == 625:
			_check(strikes.is_empty(), "glue suppresses the due strike")
		elif tick == 626:
			_check(strikes.size() == 1 and strikes[0].enemy.id == "C1-01", "blast releases a due strike within the same tick")
	return true


func _check_sidestep(enemy: Dictionary, midpoint: float) -> void:
	_check(enemy.state == "sidestep" and enemy.weak.is_empty() and enemy.impact_tick == -1, "A moving boss has no attack or exposed part")
	_check(is_equal_approx(enemy.theta, midpoint) and is_equal_approx(enemy.r, 6.8), "The boss follows the arc halfway between its positions")
	_check(enemy.attack_theta == enemy.theta and enemy.threat_theta == enemy.theta, "Radar and wall targeting track the actual moving body")


func _check_weak_point(enemy: Dictionary, part: String, local: Vector3) -> void:
	var angle := deg_to_rad(float(enemy.theta))
	var tangent := Vector3(cos(angle), 0.0, sin(angle))
	var center := Encounters.world_point(enemy.r - local.z, enemy.theta, enemy.y + local.y) + tangent * local.x
	_check(enemy.weak == part and enemy.weak_center.is_equal_approx(center), "The exposed %s follows the body at its current bearing" % part)


func _check_mini(encounter: Encounters) -> bool:
	var mini := encounter.enemies.back() as Dictionary
	_check(mini.fasteners == {"elbow": 3}, "Mini starts with three elbow fasteners")
	_check(not mini.nose_extended_attack and not mini.sidestep_slowed and not mini.tripped_rush and mini.sidestep_duration == Encounters.SIDESTEP_TICKS and not mini.escorts_spawned, "Mini initializes revamped boss fields")
	var total_before_detach := encounter.total_enemies
	var boss_strikes: Array[int] = []
	var flywheel_strikes: Array[int] = []
	var escorts_checked := false
	for offset in range(1, 1300):
		var tick := encounter.boss_tick + offset
		encounter.step(tick)
		match offset:
			120:
				_check(is_equal_approx(mini.r, 6.8) and mini.state == "prep", "Mini entrance is 120 ticks")
				_check(encounter.hit(mini, "body", 20, tick) == "hit" and mini.alive, "Mini body damage extends a window without killing")
			180:
				_check(mini.weak == "elbow" and mini.impact_tick == tick + 204, "First elbow extension is capped at sixty ticks")
			181:
				encounter.hit(mini, "body", 1, tick)
			594:
				_check(mini.fasteners.elbow == 3 and mini.impact_tick == tick + 150, "A missed window keeps every fastener and consumes only the next extension")
			744:
				_check(encounter.hit(mini, "elbow", 1, tick) == "interrupt", "Elbow hit on the due tick interrupts the slam")
				_check(encounter.hit(mini, "weak", 1, tick) == "miss" and mini.fasteners.elbow == 2 and mini.hammer, "Burst fire cannot undo two fasteners in one opening")
			816:
				_check_sidestep(mini, -16.0)
				_check(encounter.hit(mini, "elbow", 1, tick) == "miss", "The moving elbow remains protected")
				_check(encounter.enemy_projectiles.size() == 1 and encounter.enemy_projectiles[0].kind == "flywheel" and encounter.enemy_projectiles[0].damage == 80, "Mini throws 1 flywheel at sidestep midpoint")
			888:
				_check(mini.state == "prep" and mini.theta == -32.0, "Mini plants its feet on the left before raising the hammer")
			948:
				_check_weak_point(mini, "elbow", Vector3(0.52, 2.10, 0.90))
				_check(encounter.hit(mini, "elbow", 1, tick) == "interrupt" and mini.fasteners.elbow == 1, "Second window leaves the hammer attached")
			1020:
				_check_sidestep(mini, 0.0)
			1152:
				_check(mini.theta == 32.0 and mini.attack_theta == 32.0, "Mini threatens the right wing from its right position")
				_check_weak_point(mini, "elbow", Vector3(0.52, 2.10, 0.90))
				_check(encounter.hit(mini, "elbow", 1, tick) == "detach" and mini.fasteners.elbow == 0 and not mini.hammer, "Third opening removes the hammer")
				var escorts := encounter.enemies.filter(func(e: Dictionary) -> bool: return bool(e.get("boss_escort", false)))
				_check(escorts.size() == 2 and encounter.total_enemies == total_before_detach + 2, "Mini elbow detach summons 2 flanking S escorts and increments total_enemies")
				_check(escorts.all(func(e: Dictionary) -> bool: return e.kind == "S" and is_equal_approx(e.r, 12.0)), "Mini escorts are spring soldiers at r=12.0")
				escorts_checked = true
			1182:
				_check_weak_point(mini, "chest", Vector3(0.0, 1.75, 0.90))
				_check(encounter.hit(mini, "chest", 1, tick) == "kill", "Mini opens its chest after thirty ticks of stagger and dies to one precise hit")
				_check(encounter.enemies.any(func(e: Dictionary) -> bool: return e.alive and bool(e.get("boss_escort", false))), "Escorts stay alive after mini dies until cleared")
				for e in encounter.enemies:
					if e.alive and bool(e.get("boss_escort", false)):
						encounter.hit(e, "body", 100, tick)
		for strike in encounter.impacts(tick):
			if strike.kind == "flywheel":
				flywheel_strikes.append(offset)
				_check(strike.damage == 80, "Missed flywheel deals 80 base wall damage")
			else:
				boss_strikes.append(offset)
				_check(strike.kind == "mini" and strike.damage == 220 and strike.theta == mini.theta, "Missed elbow causes 220 damage at the boss position")
	_check(boss_strikes == [384], "Only the missed mini slam hits the wall")
	_check(flywheel_strikes.size() == 2, "Mini throws 2 total flywheels across 2 sidesteps (got %d)" % flywheel_strikes.size())
	_check(escorts_checked and encounter.enemies.size() == encounter.total_enemies and not encounter.enemies.any(func(enemy): return enemy.alive), "Mini fight accounts for both phase-2 escorts and ends clean once cleared")
	return true


func _check_king(encounter: Encounters) -> bool:
	var king := encounter.enemies.back() as Dictionary
	_check(king.fasteners == {"left_shoulder": 2, "right_shoulder": 2}, "King starts with two fasteners per shoulder")
	var total_before_detach := encounter.total_enemies
	var boss_strikes: Array[int] = []
	var flywheel_strikes: Array[int] = []
	for offset in range(1, 1800):
		var tick := encounter.boss_tick + offset
		encounter.step(tick)
		match offset:
			195:
				_check(king.theta == -20.0 and king.attack_theta == king.theta, "King opens from the left wall")
				_check_weak_point(king, "left_shoulder", Vector3(-0.70, 2.35, 0.90))
				_check(encounter.hit(king, "right_shoulder", 1, tick) == "miss", "Resting shoulder cannot be loosened")
				_check(encounter.hit(king, "left_shoulder", 1, tick) == "interrupt", "Left shoulder loosens on its first opening")
				_check(encounter.hit(king, "left_shoulder", 1, tick) == "miss" and king.fasteners.left_shoulder == 1 and king.left_hammer, "A second round in the same window leaves the joint attached")
			267:
				_check_sidestep(king, 6.0)
			399:
				_check(king.theta == 32.0 and king.attack_theta == king.theta, "King attacks from the new right position")
				_check_weak_point(king, "right_shoulder", Vector3(0.70, 2.35, 0.90))
				_check(encounter.hit(king, "right_shoulder", 1, tick) == "interrupt" and king.fasteners.right_shoulder == 1 and king.right_hammer, "Right shoulder has an independent pair of fasteners")
			471:
				_check_sidestep(king, 0.0)
			603:
				_check(king.theta == -32.0 and king.attack_part == "left_shoulder", "King switches back to the left hammer and left wall")
			957:
				_check_weak_point(king, "right_shoulder", Vector3(0.70, 2.35, 0.90))
				_check(encounter.hit(king, "right_shoulder", 1, tick) == "detach" and king.fasteners.right_shoulder == 0 and not king.right_hammer, "Right shoulder detaches on its second hit")
				var escorts := encounter.enemies.filter(func(e: Dictionary) -> bool: return bool(e.get("boss_escort", false)))
				_check(escorts.size() == 2 and encounter.total_enemies == total_before_detach + 2, "King first hammer detach summons 2 flanking B escorts")
				_check(escorts.all(func(e: Dictionary) -> bool: return e.kind == "B" and is_equal_approx(e.r, 13.0) and absf(e.theta) == 28.0), "King escorts are balloon soldiers at +-28 deg, r=13.0")
				for e in escorts:
					encounter.hit(e, "body", 100, tick)
			1077:
				_check_weak_point(king, "left_shoulder", Vector3(-0.70, 2.35, 0.90))
				_check(encounter.hit(king, "left_shoulder", 1, tick) == "detach" and king.fasteners.left_shoulder == 0 and not king.left_hammer, "Surviving shoulder detaches on its second hit")
				_check(encounter.total_enemies == total_before_detach + 2, "King second hammer detach spawns no additional escorts")
			1137:
				_check(king.state == "doors" and king.weak.is_empty(), "Both shoulders must detach before the doors unlock")
			1347:
				_check_weak_point(king, "pendulum", Vector3(0.0, 1.85, 0.90))
				_check(king.state == "stride_three" and is_equal_approx(king.r, 6.8) and king.theta == -32.0, "The pendulum opens on stride three at the actual boss position")
			1683:
				_check(encounter.hit(king, "pendulum", 1, tick) == "kill", "One pendulum hit ends the fight even after a missed rush")
		for strike in encounter.impacts(tick):
			if strike.kind == "flywheel":
				flywheel_strikes.append(offset)
				_check(strike.damage == 80, "King missed flywheel deals 80 base wall damage")
			else:
				boss_strikes.append(offset)
				_check(strike.kind == "king" and strike.damage == 300 and strike.theta == king.theta, "A missed blow deals 300 to the wall directly beneath the king")
	_check(boss_strikes == [747, 1467], "Missed hammer and missed rush each hit once")
	_check(flywheel_strikes.size() == 4, "King throws 4 staggered flywheels across 2 sidesteps (got %d)" % flywheel_strikes.size())
	_check(encounter.enemies.size() == encounter.total_enemies and not encounter.enemies.any(func(enemy): return enemy.alive), "King fight accounts for both phase-2 balloon escorts and ends clean once cleared")
	return true


func _check_chapter_progression() -> bool:
	for lv in range(1, 21):
		var entries := Campaign.schedule(lv)
		var kinds := {}
		for e in entries:
			kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
		if lv <= 3:
			_check(not kinds.has("B") and not kinds.has("C") and not kinds.has("W"), "Lv %d stays on D/S/H ground fundamentals (got %s)" % [lv, str(kinds)])
		elif lv <= 6:
			_check(kinds.has("B") and not kinds.has("C") and not kinds.has("W"), "Lv %d introduces B without premature C/W (got %s)" % [lv, str(kinds)])
		elif lv <= 11:
			_check(kinds.has("B") and kinds.has("C") and not kinds.has("W"), "Lv %d combines B+C without premature W (got %s)" % [lv, str(kinds)])
		else:
			_check(kinds.has("B") and kinds.has("C") and kinds.has("W"), "Lv %d combines B+C+W in chapters 3-4 (got %s)" % [lv, str(kinds)])
		if lv >= 16:
			_check(kinds.has("D") and kinds.has("S") and kinds.has("H") and kinds.has("B") and kinds.has("C") and kinds.has("W"), "Chapter 4 Lv %d fields all six unit kinds (got %s)" % [lv, str(kinds)])

	var lv5_final := Campaign.schedule(5).filter(func(e: Dictionary) -> bool: return int(e.wave) == Campaign.wave_count(5))
	var lv5_elites := lv5_final.filter(func(e: Dictionary) -> bool: return bool(e.elite))
	_check(lv5_elites.size() == 1 and lv5_elites[0].kind == "H" and lv5_final.any(func(e: Dictionary) -> bool: return e.kind == "B"), "Lv 5 final wave features elite Brass Heavy Shield Captain (H) with balloon (B) cover")

	var lv15_final := Campaign.schedule(15).filter(func(e: Dictionary) -> bool: return int(e.wave) == Campaign.wave_count(15))
	var lv15_elites := lv15_final.filter(func(e: Dictionary) -> bool: return bool(e.elite))
	var lv15_elite_kinds := {}
	for e in lv15_elites:
		lv15_elite_kinds[e.kind] = int(lv15_elite_kinds.get(e.kind, 0)) + 1
	_check(int(lv15_elite_kinds.get("W", 0)) == 2 and int(lv15_elite_kinds.get("C", 0)) >= 1 and int(lv15_elite_kinds.get("B", 0)) >= 1, "Lv 15 final elite wave aligns with twin buglers (2xW) + mortar (C) + balloon (B) (got %s)" % str(lv15_elite_kinds))
	return true


func _check_boss_revamp() -> bool:
	# 1) Slowed sidestep (206t) & reset back to 144t on next sidestep, plus flywheel timings
	var enc := Encounters.new()
	enc.reset(10)
	enc._schedule.clear()
	enc.boss_started = true
	enc.complete = true
	enc._spawn("rev_mini", "mini", 0.0, 6.8, 0)
	var mini := enc.enemies.back() as Dictionary
	enc._enter(mini, "prep", 0, 60)
	_check(enc.apply_boss_nose_hit(mini, 0, 5) == 30 and mini.extension.elbow == 30 and mini.nose_extended_attack and mini.sidestep_slowed, "T0 nose extends prep by +30t and marks sidestep_slowed")
	_check(enc.apply_boss_nose_hit(mini, 1, 6) == 0 and mini.extension.elbow == 30, "Boss nose hit triggers at most once per attack")
	for tick in range(1, 61):
		enc.step(tick)
	_check(mini.state == "charge" and mini.state_end == 60 + 120 + 30 and mini.nose_extended_attack, "Mini charge consumes +30t extension (150t total) and keeps nose_extended_attack locked")
	_check(enc.apply_boss_nose_hit(mini, 1, 65) == 0, "Cannot double-extend inside charge after extending during prep")
	_check(enc.hit(mini, "elbow", 1, 70) == "interrupt" and mini.state == "sidestep" and mini.sidestep_duration == 206 and mini.state_end == 276, "Slowed mini sidestep lasts 206 ticks (30% slower)")
	var slowed_wheels: Array[int] = []
	for tick in range(71, 280):
		var before_n := enc.enemy_projectiles.size()
		enc.step(tick)
		if enc.enemy_projectiles.size() > before_n:
			slowed_wheels.append(tick - 70)
		if tick == 173:
			_check(is_equal_approx(mini.theta, -16.0), "Slowed 206t sidestep reaches midpoint at elapsed 103")
	_check(slowed_wheels == [103], "Slowed mini throws 1 flywheel at floor(206 * 0.5) = 103 (got %s)" % str(slowed_wheels))
	_check(mini.state == "prep" and not mini.sidestep_slowed and mini.sidestep_duration == Encounters.SIDESTEP_TICKS and not mini.nose_extended_attack, "Completing slowed sidestep clears sidestep_slowed and resets nose_extended_attack on prep")
	enc._enter(mini, "charge", 280, 120)
	enc._update_pose(mini, 280)
	_check(enc.hit(mini, "elbow", 1, 290) == "interrupt" and mini.sidestep_duration == Encounters.SIDESTEP_TICKS and mini.state_end == 290 + Encounters.SIDESTEP_TICKS, "Subsequent un-slowed sidestep restores normal 144t duration")

	# 2) Mini phase-2 barricade trip during advance & chest_charge (solid and slick) + chest_recover reset
	var trip_mini := Encounters.new()
	trip_mini.reset(10)
	trip_mini._schedule.clear()
	trip_mini.boss_started = true
	trip_mini._spawn("trip_mini", "mini", 20.0, 6.8, 0)
	var tm := trip_mini.enemies.back() as Dictionary
	tm.hammer = false
	tm.fasteners.elbow = 0
	tm.attack_part = "chest"
	trip_mini._enter(tm, "advance", 0, 120)
	trip_mini.place_barricade(501, Encounters.world_point(5.6, 20.0, 0.0), 1.4, 300, 0)
	trip_mini.step(1)
	var trip_evs := trip_mini.consume_events()
	_check(trip_evs.size() == 1 and trip_evs[0].kind == "boss_trip" and trip_mini.barricades.is_empty() and tm.tripped_rush and tm.state == "stagger" and tm.state_end == 19, "Mini advance trips on solid barricade, consumes it, emits boss_trip, and staggers 18t")
	for tick in range(2, 20):
		trip_mini.step(tick)
	_check(tm.state == "open_chest" and tm.weak == "chest" and tm.state_end == 19 + 180, "After trip stagger, mini opens chest early with +30t extension (180t)")
	trip_mini.place_barricade(502, Encounters.world_point(5.6, 20.0, 0.0), 1.4, 600, 20)
	trip_mini.barricades[0].state = "slick"
	trip_mini._enter(tm, "chest_charge", 25, 120)
	trip_mini.step(26)
	_check(tm.state == "chest_charge" and trip_mini.barricades.size() == 1, "tripped_rush prevents tripping a second time before chest_recover")
	trip_mini._enter(tm, "chest_recover", 30, 60)
	_check(not tm.tripped_rush, "chest_recover resets tripped_rush")
	trip_mini._enter(tm, "chest_charge", 40, 20)
	trip_mini._update_pose(tm, 40)
	trip_mini.step(41)
	var slick_trip := trip_mini.consume_events()
	_check(slick_trip.any(func(e): return e.kind == "boss_trip") and slick_trip.any(func(e): return e.kind == "save") and tm.state == "stagger" and tm.impact_tick == -1 and trip_mini.barricades.is_empty(), "Slick barricade also trips mini chest_charge, cancels imminent strike with save, and staggers")

	# 3) King phase-2 barricade trip during stride_one/stride_two -> stagger -> early stride_three (+30t) + 2 staggered flywheels when slowed
	var trip_king := Encounters.new()
	trip_king.reset(20)
	trip_king._schedule.clear()
	trip_king.boss_started = true
	trip_king._spawn("trip_king", "king", -32.0, 6.8, 0)
	var tk := trip_king.enemies.back() as Dictionary
	trip_king._enter(tk, "charge", 0, 120)
	trip_king._update_pose(tk, 0)
	_check(trip_king.apply_boss_nose_hit(tk, 1, 5) == 45 and tk.state_end == 165 and tk.sidestep_slowed, "T1 nose directly extends king charge by +45t and slows sidestep")
	_check(trip_king.hit(tk, "left_shoulder", 1, 10) == "interrupt" and tk.sidestep_duration == 206, "Slowed king sidestep lasts 206t")
	var king_wheels: Array[int] = []
	for tick in range(11, 220):
		var before_n := trip_king.enemy_projectiles.size()
		trip_king.step(tick)
		if trip_king.enemy_projectiles.size() > before_n:
			king_wheels.append(tick - 10)
	_check(king_wheels == [67, 138], "Slowed king throws 2 staggered flywheels at elapsed 67 and 138 (got %s)" % str(king_wheels))

	tk.left_hammer = false
	tk.right_hammer = false
	tk.attack_part = "pendulum"
	tk.theta = -32.0
	trip_king._enter(tk, "stride_one", 300, 60)
	trip_king.place_barricade(601, Encounters.world_point(6.0, -32.0, 0.0), 1.4, 400, 300)
	trip_king.step(301)
	var k_trip := trip_king.consume_events()
	_check(k_trip.size() == 1 and k_trip[0].kind == "boss_trip" and tk.tripped_rush and tk.state == "stagger" and tk.state_end == 319 and trip_king.barricades.is_empty(), "King stride_one trips on barricade, consumes it, and enters 18t stagger")
	for tick in range(302, 320):
		trip_king.step(tick)
	_check(tk.state == "stride_three" and tk.weak == "pendulum" and tk.state_end == 319 + 150, "After trip stagger, king opens pendulum immediately on stride_three with +30t extension (150t total)")
	trip_king._enter(tk, "rush_recover", 350, 90)
	_check(not tk.tripped_rush, "rush_recover resets king tripped_rush")
	return true


func _check_flip(side: int) -> bool:
	var encounter := Encounters.new()
	encounter.reset(3)
	var start := 0
	_check(encounter.activate_flip(side, start) and not encounter.activate_flip(-side, start), "both rings share one flip activation")
	var expected := [1, 3, 5, 5]
	var boundaries := [-40.0, 0.0, 40.0, 55.0]
	for index in range(boundaries.size()):
		encounter._spawn("board%d" % index, "D", boundaries[index], 4.9, start)
		var enemy := encounter.enemies[index]
		var section_delay: int = expected[index] if side == -1 else 5 - expected[index]
		encounter._enter(enemy, "charge", start, 30 + 18 * section_delay)
	var ignitions: Array[int] = []
	var affected := {}
	for offset in range(1, 151):
		var tick := start + offset
		encounter.step(tick)
		for event in encounter.flip_step(tick):
			if event.age == 0:
				ignitions.append(event.section)
				_check(event.affected.size() == event.saved.size(), "flip reports canceled strikes at contact")
				for enemy in event.affected:
					affected[enemy.id] = [event.section, offset]
			elif event.age == 8:
				_check(is_equal_approx(event.angle, 55.0), "board reaches 55 degrees in 8 ticks")
			elif event.age == 20:
				_check(is_equal_approx(event.angle, -4.0), "board reaches -4 degrees at age 20")
		_check(encounter.impacts(tick).is_empty(), "flip removes due strikes before wall damage")
	_check(ignitions == ([0, 1, 2, 3, 4, 5] if side == -1 else [5, 4, 3, 2, 1, 0]), "flip fires each board in the selected direction")
	for index in range(boundaries.size()):
		var enemy := encounter.enemies[index]
		_check(affected[enemy.id][0] == expected[index] and enemy.theta == boundaries[index], "half-open board edges select one section and maintain theta")
		_check(enemy.r >= 4.9 and enemy.alive and enemy.hp == 3, "flip stays outside the wall and never deals damage")
	return true


func _check_poop_catapult() -> bool:
	var encounter := Encounters.new()
	var weapons := Weapons.new()
	encounter.reset(3)
	weapons.reset()
	weapons.select_card("加厚大便")
	encounter.place_barricade(101, Encounters.world_point(7.0, -30.0, 0.0), 1.8, 300, 0)
	encounter.place_barricade(102, Encounters.world_point(11.0, -30.0, 0.0), 1.8, 300, 0)
	encounter._spawn("cat_sticky", "H", -30.0, 13.0, 0)
	var sticky_target := encounter.enemies.back() as Dictionary
	sticky_target.hp = 8
	sticky_target.sticky_until = 200
	sticky_target.sticky_recovery = 60
	encounter._spawn("cat_neighbor", "D", -30.0, 14.8, 0)
	var neighbor := encounter.enemies.back() as Dictionary
	neighbor.hp = 5
	neighbor.sticky_until = -1
	_check(encounter.activate_flip(-1, 0), "Flip activates on level 3 for catapult test")
	var launch_tick := -1
	var blast_tick := -1
	var goo_count := 0
	var peak_y := 0.0
	for tick in range(1, 100):
		encounter.step(tick)
		var step_events: Array[Dictionary] = []
		for flip in encounter.flip_step(tick):
			if flip.age != 0:
				continue
			for cat in flip.get("catapults", []):
				weapons.launch_catapult(tick, cat.origin, cat.theta, cat.section, step_events)
		step_events.append_array(weapons.step(tick, Vector3(0.0, 1.65, 0.0), Vector3.FORWARD, false, encounter))
		for proj in weapons.projectiles:
			if bool(proj.get("catapult", false)):
				peak_y = maxf(peak_y, float(proj.position.y))
		for ev in step_events:
			if ev.kind == "poop_catapult":
				launch_tick = tick
				_check(ev.section == 1 and is_equal_approx(float(ev.theta), -30.0) and ev.target.is_equal_approx(Encounters.world_point(13.0, -30.0, 0.0)), "Catapult launches from section 1 toward r=13.0 along same theta")
				_check(weapons.score == 15, "Catapult launch immediately awards +15 score")
				_check(encounter.barricades.size() == 1 and encounter.barricades[0].id == 102, "Catapult consumes only the barricade inside [4.9, 9.0]")
			elif ev.kind == "blast":
				blast_tick = tick
				_check(is_equal_approx(float(ev.radius), 2.4) and ev.position.is_equal_approx(Encounters.world_point(13.0, -30.0, 0.0)), "Catapult lands at r=13.0 and explodes using current bomb tier (T1 2.4m)")
			elif ev.kind == "goo_blast":
				goo_count += 1
		if tick == 48:
			neighbor.r = 14.8
	_check(launch_tick == 48 and blast_tick == 72, "Section 1 catapult launches at tick 48 (age==0) and lands exactly 24 ticks later at tick 72")
	_check(peak_y > 2.5, "Catapult projectile follows an elevated 2.6m arc during flight")
	_check(sticky_target.alive and sticky_target.hp == 1 and goo_count == 1, "Catapult landing applies current bomb tier + goo_blast (+3) damage to sticky target")
	_check(neighbor.alive and neighbor.sticky_until == 72 + 60 and neighbor.blast_until == -1, "Catapult goo_blast glues nearby neighbor inside 2.4m")
	_check(encounter.barricades.size() == 1 and encounter.barricades[0].id == 102, "Catapult landing never creates a new barricade")
	_check(weapons.score == 50, "Catapult score totals +15 launch + 10 sticky target hit + 10 neighbor hit + 15 goo_blast = 50")
	return true


func _check_balloon_soldier() -> bool:
	var encounter := Encounters.new()
	encounter.reset(3)
	encounter._schedule.clear()
	encounter._spawn("air_b", "B", 0.0, 8.5, 0)
	var balloon := encounter.enemies[0]
	_check(balloon.state == "fly" and is_equal_approx(balloon.y, 3.4) and balloon.weak == "balloon" and is_equal_approx(balloon.weak_radius, 0.38), "Balloon spawns flying at y=3.4 with exposed 0.38m balloon weak point")
	_check(balloon.weak_center.is_equal_approx(Encounters.world_point(8.5, 0.0, 4.50)), "Balloon weak point sits at enemy.y + 1.10")
	encounter.place_barricade(201, Encounters.world_point(7.5, 0.0, 0.0), 1.4, 300, 0)
	encounter.place_barricade(202, Encounters.world_point(6.0, 0.0, 0.0), 1.4, 300, 0)
	encounter.barricades[1].state = "slick"
	_check(encounter.activate_flip(-1, 0), "Activate flip while balloon flies overhead")
	var first_strike: Dictionary = {}
	var resumed_fly_after_rebound := false
	for tick in range(1, 320):
		encounter.step(tick)
		var flips := encounter.flip_step(tick)
		for f in flips:
			if f.age == 0:
				for e in f.affected:
					_check(e.id != "air_b", "Flip never launches airborne balloon")
		var slips := encounter.check_mud_slicks(tick)
		_check(slips.is_empty(), "Mud slick never slips airborne balloon")
		if tick == 10:
			var expected_speed := (1.2 + 2 * 0.025) / 60.0
			_check(is_equal_approx(balloon.r, 8.5 - 10.0 * expected_speed), "Balloon ignores solid barricade and flies straight at 1.2m/s + level speed")
			_check(is_equal_approx(balloon.y, 3.4 + 0.35 * sin(10.0 * 0.08)), "Balloon follows 3.4 + 0.35*sin(elapsed*0.08) vertical bob")
		if not first_strike.is_empty() and tick == int(first_strike.tick) + 24:
			resumed_fly_after_rebound = balloon.state == "fly" and is_equal_approx(balloon.r, 5.8)
		for strike in encounter.impacts(tick):
			if first_strike.is_empty():
				first_strike = strike
				first_strike["tick"] = tick
	_check(not first_strike.is_empty() and first_strike.damage == 45 and first_strike.kind == "B", "Unpopped balloon reaches wall, charges 75t, and deals 45 base wall damage")
	_check(resumed_fly_after_rebound, "After wall bomb and 0.9m/24t rebound, balloon resumes flying at r=5.8")

	var drop_enc := Encounters.new()
	drop_enc.reset(1)
	drop_enc._schedule.clear()
	drop_enc._spawn("drop_b", "B", 0.0, 8.0, 0)
	var b := drop_enc.enemies[0]
	drop_enc._spawn("crush_d", "D", 0.0, 8.0, 0)
	var ground_d := drop_enc.enemies[1]
	drop_enc._spawn("hurt_h", "H", 8.0, 8.8, 0)
	var ground_h := drop_enc.enemies[2]
	drop_enc._spawn("far_d", "D", 0.0, 10.5, 0)
	var far_d := drop_enc.enemies[3]
	drop_enc._spawn("air_b2", "B", 0.0, 8.3, 0)
	var air_b2 := drop_enc.enemies[4]
	drop_enc.step(10)
	var pop_res := drop_enc.hit(b, "balloon", 1, 10)
	_check(pop_res == "pop" and b.state == "falling" and b.state_end == 28 and b.weak.is_empty() and b.impact_tick == -1, "Popping balloon enters 18-tick falling state with no weak point or wall impact")
	_check(drop_enc.hit(b, "balloon", 1, 11) == "miss" and drop_enc.hit(b, "body", 5, 11) == "miss", "Falling balloon cannot be popped or damaged again mid-fall")
	var drop_events: Array[Dictionary] = []
	for tick in range(11, 30):
		ground_d.r = 8.0
		ground_h.r = 8.8
		far_d.r = 10.5
		drop_enc.step(tick)
		if tick == 27:
			_check(b.alive and b.y > 0.0, "Balloon is still falling on tick 17 of fall")
		drop_events.append_array(drop_enc.consume_events())
	_check(not b.alive and is_equal_approx(b.y, 0.0), "Balloon dies and hits y=0.0 exactly 18 ticks after pop")
	_check(not ground_d.alive and ground_h.alive and ground_h.hp == 3 and far_d.hp == 3 and air_b2.hp == 3, "Balloon drop deals 3 damage to ground enemies within 2.0m, sparing >2.0m and airborne B")
	_check(drop_events.size() == 1 and drop_events[0].kind == "balloon_drop" and drop_events[0].tick == 28 and drop_events[0].hits == 2 and drop_events[0].kills == 1 and is_equal_approx(float(drop_events[0].radius), 2.0), "Balloon drop emits structured event with hits=2, kills=1, radius=2.0")
	return true


func _check_mortar_soldier() -> bool:
	var encounter := Encounters.new()
	encounter.reset(1)
	encounter._schedule.clear()
	encounter._spawn("mortar_c", "C", 0.0, 12.2, 0)
	var mortar := encounter.enemies[0]
	encounter.place_barricade(301, Encounters.world_point(11.8, 0.0, 0.0), 0.3, 30, 0)
	var first_fire_tick := -1
	var second_fire_tick := -1
	var first_proj: Dictionary = {}
	var wall_hits: Array[Dictionary] = []
	var peak_y := 0.0
	for tick in range(1, 460):
		encounter.step(tick)
		if tick == 25:
			_check(mortar.state == "walk" and mortar.r > 11.9, "Solid barricade blocks walking mortar C before r=11.5")
		if encounter.enemy_projectiles.size() > 0:
			var latest := encounter.enemy_projectiles.back() as Dictionary
			if first_fire_tick < 0:
				first_fire_tick = tick
				first_proj = latest
				_check(is_equal_approx(mortar.r, 11.5) and mortar.state == "mortar_wait" and mortar.state_end == tick + 180, "C stops at r=11.5, fires paintball after 60t charge, then enters 180t mortar_wait")
				_check(first_proj.kind == "paintball" and is_equal_approx(float(first_proj.radius), 0.28) and first_proj.hp == 1 and first_proj.damage == 40 and first_proj.land_tick == tick + 120, "Paintball spawns with radius 0.28, 1 HP, 40 dmg, 120t flight")
				_check(first_proj.target.is_equal_approx(Encounters.world_point(4.5, 0.0, 1.05)), "Paintball targets front parapet at r=4.5, y=1.05")
			elif latest.id != first_proj.id and second_fire_tick < 0:
				second_fire_tick = tick
			if first_proj.alive:
				peak_y = maxf(peak_y, float(first_proj.position.y))
		if first_fire_tick > 0 and tick == first_fire_tick + 120:
			_check(first_proj.alive and encounter.has_active_enemy_projectiles(), "Paintball remains alive through step(land_tick) for last-tick player intercept")
		wall_hits.append_array(encounter.impacts(tick))
	_check(first_fire_tick > 0 and second_fire_tick == first_fire_tick + 240, "Mortar C maintains exact 240-tick cycle (180t wait + 60t charge)")
	_check(peak_y > 5.0, "Paintball follows high 4.2m parabolic arc")
	_check(not first_proj.alive and wall_hits.size() >= 1 and wall_hits[0].damage == 40 and wall_hits[0].projectile_kind == "paintball", "Unintercepted paintball impacts wall at land_tick for 40 damage")

	var glue_enc := Encounters.new()
	glue_enc.reset(3)
	glue_enc._schedule.clear()
	glue_enc._spawn("c_glue", "C", 0.0, 11.5, 0)
	var cg := glue_enc.enemies[0]
	glue_enc.step(1)
	_check(cg.state == "mortar_charge" and cg.weak == "breech" and is_equal_approx(cg.weak_radius, 0.25) and glue_enc.can_glue(cg, 1), "C exposes 0.25m breech and accepts glue during mortar_charge")
	var orig_end: int = cg.state_end
	cg.sticky_until = 62
	cg.sticky_recovery = 60
	for tick in range(2, orig_end + 65):
		glue_enc.step(tick)
	_check(glue_enc.enemy_projectiles.size() == 1 and glue_enc.enemy_projectiles[0].born == orig_end + 60, "Gluing C for 60 ticks delays paintball launch by exactly 60 ticks")
	_check(cg.state == "mortar_wait" and glue_enc.can_glue(cg, orig_end + 130) or cg.sticky_recovery > 0, "Mortar wait is a glueable state once recovery finishes")
	cg.sticky_recovery = 0
	_check(glue_enc.can_glue(cg, orig_end + 65), "can_glue accepts mortar_wait")
	glue_enc.place_barricade(302, Encounters.world_point(11.5, 0.0, 0.0), 1.4, 240, orig_end + 65)
	glue_enc.barricades[0].state = "slick"
	var c_slips := glue_enc.check_mud_slicks(orig_end + 66)
	_check(c_slips.size() == 1 and cg.state == "slip" and cg.weak == "breech", "Mud slick trips C and forces breech weak point open")
	_check(glue_enc.hit(cg, "breech", 1, orig_end + 66) == "kill" and not cg.alive, "Direct breech hit one-shots C")

	var flip_c := Encounters.new()
	flip_c.reset(3)
	flip_c._schedule.clear()
	flip_c._spawn("c_flip", "C", 0.0, 7.5, 0)
	var cf := flip_c.enemies[0]
	flip_c.activate_flip(-1, 0)
	var launched := false
	for tick in range(1, 151):
		flip_c.step(tick)
		for f in flip_c.flip_step(tick):
			if f.age == 0 and cf in f.affected:
				launched = true
	_check(launched and cf.r > 9.0, "Flip board launches C when inside [4.9, 9.0]")
	return true


func _check_v210_talents() -> bool:
	var enc := Encounters.new()
	enc.reset(3)
	enc._schedule.clear()
	_check(is_equal_approx(enc.slick_knockback, 1.2) and enc.slick_damage == 0 and enc.max_barricades == 2, "Default slick_knockback=1.2, slick_damage=0, max_barricades=2")

	# 1. triple_pile: max_barricades = 3 keeps 3 piles, 4th evicts oldest
	enc.max_barricades = 3
	enc.place_barricade(1, Encounters.world_point(6.0, -30.0, 0.0), 1.4, 300, 0)
	enc.place_barricade(2, Encounters.world_point(8.0, 0.0, 0.0), 1.4, 300, 0)
	enc.place_barricade(3, Encounters.world_point(10.0, 30.0, 0.0), 1.4, 300, 0)
	_check(enc.barricades.size() == 3, "triple_pile allows 3 simultaneous barricades on the field")
	enc.place_barricade(4, Encounters.world_point(12.0, 15.0, 0.0), 1.4, 300, 1)
	_check(enc.barricades.size() == 3 and enc.barricades[0].id == 2 and enc.barricades[2].id == 4, "4th barricade with triple_pile evicts only the oldest")

	# 2. slick_master: +1.8m knockback + 1 damage (both surviving and lethal save)
	enc.barricades.clear()
	enc.slick_knockback = 1.8
	enc.slick_damage = 1
	enc.place_barricade(10, Encounters.world_point(5.5, 0.0, 0.0), 1.4, 300, 0)
	enc.barricades[0].state = "slick"
	enc._spawn("sm_survive", "D", 0.0, 5.5, 0)
	var survive := enc.enemies.back() as Dictionary
	enc._spawn("sm_lethal", "D", 0.0, 4.9, 0)
	var lethal := enc.enemies.back() as Dictionary
	lethal.hp = 1
	enc._enter(lethal, "charge", 0, 20)
	enc._update_pose(lethal, 0)
	var events := enc.check_mud_slicks(5)
	var slips := events.filter(func(e: Dictionary) -> bool: return e.kind == "slip")
	var saves := events.filter(func(e: Dictionary) -> bool: return e.kind == "save")
	_check(slips.size() == 2 and saves.size() == 1 and saves[0].enemy.id == "sm_lethal", "slick_master emits 2 slips and awards save for lethal slip on charging enemy")
	_check(survive.alive and survive.hp == 2 and is_equal_approx(survive.r, 7.3) and survive.state == "slip" and survive.weak == "chest", "Surviving slick_master target slips back 1.8m with 1 damage and exposes chest")
	_check(not lethal.alive and lethal.hp == 0 and lethal.state == "dead" and is_equal_approx(lethal.r, 6.7), "1-HP slick_master target dies on slip at +1.8m")
	var lethal_slip := slips.filter(func(e: Dictionary) -> bool: return e.enemy.id == "sm_lethal")
	_check(lethal_slip.size() == 1 and bool(lethal_slip[0].get("killed", false)) and int(lethal_slip[0].get("damage", 0)) == 1, "Lethal slip event carries killed=true and damage=1")

	# 3. fast_flip (1.35x) and stacking with Clockwork Overdrive (+0.4 -> 1.75x)
	enc.activate_flip(-1, 10)
	enc.flip_charge_multiplier = 1.35
	enc.add_flip_charge(20, 200)
	_check(enc.flip_charge == 27, "fast_flip 1.35x turns +20 charge into +27")
	enc.flip_charge_multiplier += 0.4
	enc.add_flip_charge(20, 201)
	_check(enc.flip_charge == 62, "fast_flip + Clockwork Overdrive 1.75x turns +20 charge into +35 (total 62)")

	enc.reset(3)
	_check(is_equal_approx(enc.slick_knockback, 1.2) and enc.slick_damage == 0 and enc.max_barricades == 2 and is_equal_approx(enc.flip_charge_multiplier, 1.0), "reset() restores default slick_knockback, slick_damage, max_barricades, and flip_charge_multiplier")
	return true
