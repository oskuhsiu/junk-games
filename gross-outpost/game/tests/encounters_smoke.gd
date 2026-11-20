extends SceneTree

const Campaign := preload("res://campaign.gd")
const Encounters := preload("res://encounters.gd")

var _failures := 0


func _initialize() -> void:
	for test in ["_check_campaign", "_check_ordinary", "_check_wall_damage", "_check_control", "_check_blocked_lanes", "_check_barricade_lifecycle"]:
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
	_check(waves >= 5 and waves <= 8 and encounter.wave_number == 1, "Battle opens on the first of five to eight waves")
	_check(Campaign.boss_kind(level) == boss_kind, "Only missions ten and twenty have bosses")
	_check(encounter.flip_available == (level >= 3), "Flip unlocks at mission three")
	for tick in range(60 * 360):
		encounter.step(tick)
		if encounter.enemies.size() == spawned:
			continue
		_check(encounter.wave_number in [previous_wave, previous_wave + 1], "Waves proceed in order")
		previous_wave = encounter.wave_number
		var gap := tick - last_spawn
		largest_gap = maxi(largest_gap, gap)
		if counts[previous_wave - 1] == 0 and previous_wave > 1:
			_check(gap >= 4 * 60, "A new wave follows a short breather")
		last_spawn = tick
		for index in range(spawned, encounter.enemies.size()):
			var enemy := encounter.enemies[index]
			_check(not enemy.has("fasteners"), "Only bosses carry hammer fasteners")
			_check(enemy.kind in ["D", "S", "H"] and absf(enemy.theta) <= 60.0, "Ordinary formations stay on the playable arc")
			_check(enemy.id == "C%d-%02d" % [level, index + 1], "Tied spawns have stable distinct IDs")
			counts[previous_wave - 1] += 1
			if boss_kind.is_empty() or index < minions - 1:
				encounter.hit(enemy, "body", 100, tick)
		spawned = encounter.enemies.size()
		if spawned == minions:
			final_tick = tick
			break
	_check(spawned == minions and previous_wave == waves, "The schedule dispatched the announced waves and enemies")
	_check(final_tick >= 60 * 145 and largest_gap <= 60 * 6, "Several minutes of fighting have no long idle timer")
	for count in counts:
		_check(count >= 20, "Each wave carries a sustained assault")
	if boss_kind.is_empty():
		_check(encounter.complete and not encounter.boss_started, "Ordinary missions finish on the last spawn")
	else:
		_check(final_tick >= 180 * 60, "Boss approach contains at least three minutes of ordinary waves")
		var last := encounter.enemies.back() as Dictionary
		for tick in range(final_tick + 1, final_tick + 121):
			encounter.step(tick)
		_check(last.alive and not encounter.boss_started and not encounter.complete, "Last minion still blocks the boss after two extra seconds")
		encounter.place_barricade(1, Encounters.world_point(8.0, 0.0, 0.0), 1.35, 180, final_tick + 120)
		_check(encounter.barricades.size() == 1, "The last minion can still be blocked")
		encounter.hit(last, "body", 100, final_tick + 120)
		encounter.step(final_tick + 121)
		_check(encounter.barricades.is_empty(), "Boss entrance clears active barricades")
		encounter.place_barricade(2, Encounters.world_point(8.0, 0.0, 0.0), 2.0, 300, encounter.boss_tick)
		_check(encounter.barricades.is_empty(), "The boss arena stays clear")
		var boss := encounter.enemies.back() as Dictionary
		_check(encounter.boss_tick == final_tick + 121 and boss.kind == boss_kind and boss.r == 8.0, "Sole boss spawns just after the last kill in its birth pose")
		_check(encounter.complete and encounter.boss_started and not encounter.activate_flip(1, encounter.boss_tick), "Boss closes both the spawn schedule and the flip")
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
	encounter.place_barricade(1, wall + Vector3.UP, 1.35, 180, 0)
	encounter.place_barricade(2, far, 1.7, 240, 0)
	for outside in [wall * 0.99, far * 1.01, Encounters.world_point(8.0, -60.1, 0.0), Encounters.world_point(8.0, 60.1, 0.0), Vector3.BACK * 8.0]:
		encounter.place_barricade(3, outside, 2.0, 300, 0)
	_check(encounter.barricades == [
		{"id": 1, "position": wall, "radius": 1.35, "expires": 180},
		{"id": 2, "position": far, "radius": 1.7, "expires": 240}
	], "Both edges of the sector accept grounded piles and invalid placements leave them intact")
	encounter.place_barricade(4, far, 2.0, 300, 3)
	_check(encounter.barricades.size() == 2 and encounter.barricades[0].id == 1 and encounter.barricades[1].id == 4 and encounter.barricades[1].expires == 303, "A second shot at the same spot renews one pile")

	encounter._spawn("at-wall", "D", -60.0, Encounters.WALL_RADIUS, 0)
	encounter._spawn("charging", "D", -60.0, Encounters.WALL_RADIUS, 0)
	var walker := encounter.enemies[0]
	encounter._enter(encounter.enemies[1], "charge", 0, 4)
	encounter.step(4)
	var impacts := encounter.impacts(4)
	_check(walker.state == "walk" and walker.r == Encounters.WALL_RADIUS, "A pile at a walker's feet holds it on the wall line")
	_check(impacts.size() == 1 and impacts[0].enemy.id == "charging", "A wall strike already winding up still lands")
	encounter.place_barricade(5, Encounters.world_point(8.0, 0.0, 0.0), 1.35, 180, 5)
	encounter.step(5)
	_check(walker.state == "charge" and encounter.barricades[0].id == 4 and encounter.barricades[1].id == 5, "A third pile replaces the oldest and immediately frees its lane")
	encounter.reset(1)
	_check(encounter.barricades.is_empty(), "Restart removes all barricades")
	return true


func _check_wall_damage() -> bool:
	var encounter := Encounters.new()
	_check(Encounters.WALL_MAX_HP == 1000, "The wall has 1000 maximum health")
	for level in [1, 10, 20]:
		encounter.reset(level)
		for kind in ["D", "S", "H"]:
			encounter._spawn(kind, kind, 0, 4.9, 0)
			var enemy: Dictionary = encounter.enemies.back()
			encounter._enter(enemy, "charge", 0, 20)
			encounter._update_pose(enemy, 20)
		var damage: Array = encounter.impacts(20).map(func(strike: Dictionary) -> int: return strike.damage)
		var extra := floori((level - 1) / 3.0)
		_check(damage == [10 + extra, 8 + extra, 16 + extra], "Enemy attacks have distinct damage that increases per level")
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
	var boss_strikes: Array[int] = []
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
			1182:
				_check_weak_point(mini, "chest", Vector3(0.0, 1.75, 0.90))
				_check(encounter.hit(mini, "chest", 1, tick) == "kill", "Mini opens its chest after thirty ticks of stagger and dies to one precise hit")
		for strike in encounter.impacts(tick):
			boss_strikes.append(offset)
			_check(strike.kind == "mini" and strike.damage == 190 and strike.theta == mini.theta, "Missed elbow causes 190 damage at the boss position")
	_check(boss_strikes == [384], "Only the missed mini slam hits the wall")
	_check(encounter.enemies.size() == encounter.total_enemies and not encounter.enemies.any(func(enemy): return enemy.alive), "No reinforcements enter the mini fight or follow its death")
	return true


func _check_king(encounter: Encounters) -> bool:
	var king := encounter.enemies.back() as Dictionary
	_check(king.fasteners == {"left_shoulder": 2, "right_shoulder": 2}, "King starts with two fasteners per shoulder")
	var boss_strikes: Array[int] = []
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
			1077:
				_check_weak_point(king, "left_shoulder", Vector3(-0.70, 2.35, 0.90))
				_check(encounter.hit(king, "left_shoulder", 1, tick) == "detach" and king.fasteners.left_shoulder == 0 and not king.left_hammer, "Surviving shoulder detaches on its second hit")
			1137:
				_check(king.state == "doors" and king.weak.is_empty(), "Both shoulders must detach before the doors unlock")
			1347:
				_check_weak_point(king, "pendulum", Vector3(0.0, 1.85, 0.90))
				_check(king.state == "stride_three" and is_equal_approx(king.r, 6.8) and king.theta == -32.0, "The pendulum opens on stride three at the actual boss position")
			1683:
				_check(encounter.hit(king, "pendulum", 1, tick) == "kill", "One pendulum hit ends the fight even after a missed rush")
		for strike in encounter.impacts(tick):
			boss_strikes.append(offset)
			_check(strike.kind == "king" and strike.damage == 270 and strike.theta == king.theta, "A missed blow deals 270 to the wall directly beneath the king")
	_check(boss_strikes == [747, 1467], "Missed hammer and missed rush each hit once")
	_check(encounter.enemies.size() == encounter.total_enemies and not encounter.enemies.any(func(enemy): return enemy.alive), "No reinforcements enter the king fight or follow its death")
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
		_check(enemy.r >= 4.9 and enemy.alive and enemy.hp == 2, "flip stays outside the wall and never deals damage")
	return true
