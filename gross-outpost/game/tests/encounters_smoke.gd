extends SceneTree

const Encounters := preload("res://encounters.gd")

var _failures := 0


func _initialize() -> void:
	_check_first_level()
	_check_wall_damage()
	_check_control()
	_check_mini()
	_check_king()
	_check_flip(-1)
	_check_flip(1)
	print("Encounter smoke: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)


func _check_first_level() -> void:
	var encounter := Encounters.new()
	encounter.reset(1)
	var first_impacts := {}
	for tick in range(2410):
		encounter.step(tick)
		match tick:
			0:
				_check(encounter.enemies[0].r == 16.0, "D preserves its birth pose")
			1:
				_check(is_equal_approx(encounter.enemies[0].r, 16.0 - 1.0 / 60.0), "D moves first at tick 1")
			666:
				_check(encounter.enemies[0].r == 4.9 and encounter.enemies[0].impact_tick == 726, "D stops at the wall, begins its 60-tick charge")
			726:
				var enemy := encounter.enemies[0]
				_check(enemy.weak == "chest" and enemy.weak_center.is_equal_approx(Vector3(0.0, 1.45, -4.6)), "D chest is exposed above the wall on the strike tick")
				_check(encounter.hit(enemy, "chest", 1, tick) == "kill", "D chest kills on the strike tick")
			834:
				var spring := encounter.enemies[6]
				_check(spring.state == "jump" and is_equal_approx(spring.r, 14.8) and is_equal_approx(spring.y, 0.65), "S reaches its first apex halfway through the jump")
			870:
				_check(is_equal_approx(encounter.enemies[1].r, 5.5) and encounter.enemies[1].state == "reset", "D rebounds 0.6 m in 24 ticks")
			900:
				_check(encounter.enemies[7].id == "C1-08" and encounter.enemies[8].id == "C1-09", "simultaneous spawns preserve table order")
			1284:
				_check(encounter.enemies[6].state == "land" and is_equal_approx(encounter.enemies[6].r, 5.8), "S rebounds 0.9 m in 24 ticks")
			1500:
				_check(encounter.complete and encounter.enemies.size() == 16 and encounter.enemies[14].r == 11.9, "level one completes spawning at tick 1500")
			2212:
				_check(encounter.enemies[11].shield_closed and encounter.enemies[11].state == "shield_lift", "H spends 24 ticks lifting its shield")
			2236:
				_check(encounter.enemies[11].weak == "shoulder" and encounter.enemies[11].impact_tick == 2332, "H exposes its shoulder for the 96-tick charge")
			2332:
				var shield := encounter.enemies[11]
				_check(encounter.hit(shield, "shoulder", 1, tick) == "detach" and shield.hp == 6 and not shield.shielded, "last-tick shoulder hit removes shield and preserves HP")
			2368:
				_check(encounter.enemies[11].state == "walk", "H returns to walking after 36 ticks of stagger")
		for strike in encounter.impacts(tick):
			if not first_impacts.has(strike.enemy.id):
				first_impacts[strike.enemy.id] = tick
	_check(not first_impacts.has("C1-01") and not first_impacts.has("C1-12"), "same-tick kill and detach cancel strikes")
	_check(first_impacts["C1-02"] == 846 and first_impacts["C1-07"] == 1260, "D and S first strikes match the table")

func _check_wall_damage() -> void:
	var encounter := Encounters.new()
	_check(Encounters.WALL_MAX_HP == 1000, "The wall has 1000 maximum health")
	for level in range(1, 4):
		encounter.reset(level)
		for kind in ["D", "S", "H"]:
			encounter._spawn(kind, kind, 0, 4.9, 0)
			var enemy: Dictionary = encounter.enemies.back()
			encounter._enter(enemy, "charge", 0, 20)
			encounter._update_pose(enemy, 20)
		var damage: Array = encounter.impacts(20).map(func(strike: Dictionary) -> int: return strike.damage)
		var extra := 30 * (level - 1)
		_check(damage == [95 + extra, 75 + extra, 135 + extra], "Enemy attacks have distinct damage that increases per level")

func _check_control() -> void:
	var encounter := Encounters.new()
	encounter.reset(1)
	for tick in range(830):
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
			815:
				_check(enemy.impact_tick == tick and encounter.can_glue(enemy, tick), "a still-open wall charge accepts glue on its due tick")
				enemy.sticky_until = tick + 90
				enemy.sticky_recovery = 60
			816:
				encounter.bomb_recovery(enemy, tick)
				_check(enemy.sticky_until == -1 and enemy.blast_until == 834, "blast releases glue and starts an 18-tick reaction")
		var strikes := encounter.impacts(tick)
		if tick == 815:
			_check(strikes.is_empty(), "glue suppresses the due strike")
		elif tick == 816:
			_check(strikes.size() == 1 and strikes[0].enemy.id == "C1-01", "blast releases a due strike within the same tick")


func _start_boss(encounter: RefCounted, level: int) -> void:
	encounter.reset(level)
	for tick in range(502):
		encounter.step(tick)
		for enemy in encounter.enemies:
			if enemy.alive and enemy.kind not in ["mini", "king"] and (enemy.id != "C%d-05" % level or tick >= 500):
				encounter.hit(enemy, "body", 20, tick)
		encounter.impacts(tick)
		if tick == 500:
			_check(not encounter.boss_started and not encounter.complete, "Boss appears after the final opener has fallen")
	_check(encounter.boss_tick == 501 and encounter.enemies[5].r == 8.0, "Boss starts on its own and preserves its birth pose")


func _check_mini() -> void:
	var encounter := Encounters.new()
	_start_boss(encounter, 2)
	var mini := encounter.enemies[5]
	var boss_strikes: Array[int] = []
	for offset in range(1, 842):
		var tick := encounter.boss_tick + offset
		encounter.step(tick)
		match offset:
			120:
				_check(is_equal_approx(mini.r, 6.8) and mini.state == "prep", "mini entrance is 120 ticks")
				_check(encounter.hit(mini, "body", 20, tick) == "hit" and mini.alive, "mini body damage extends a window without killing")
			180:
				_check(mini.weak == "elbow" and mini.impact_tick == tick + 204, "mini's first elbow extension is capped at 60 ticks")
			181:
				encounter.hit(mini, "body", 1, tick)
			594:
				_check(mini.weak == "elbow" and mini.impact_tick == tick + 150, "mini reopens and consumes only the next extension")
			744:
				_check(encounter.hit(mini, "elbow", 1, tick) == "detach", "mini's second elbow window remains open on the strike tick")
			774:
				_check(mini.weak == "chest" and not mini.hammer, "mini opens its chest 30 ticks after permanently losing the hammer")
				_check(encounter.hit(mini, "chest", 1, tick) == "kill" and not encounter.complete, "mini's chest kills while guards are still pending")
			840:
				_check(encounter.complete and encounter.enemies[11].id == "C2-G6", "level two still spawns its sixth guard after a boss kill")
		for strike in encounter.impacts(tick):
			if strike.kind == "mini":
				boss_strikes.append(offset)
				_check(strike.damage == 220, "The second-level boss deals 220 damage")
	_check(boss_strikes == [384], "second mini slam is canceled at the exact deadline")


func _check_king() -> void:
	var encounter := Encounters.new()
	_start_boss(encounter, 3)
	var king := encounter.enemies[5]
	var guard_strikes := {}
	for offset in range(1, 970):
		var tick := encounter.boss_tick + offset
		encounter.step(tick)
		match offset:
			195:
				_check(king.weak == "left_shoulder" and king.attack_theta == -20.0, "king attacks from the left first")
				_check(encounter.hit(king, "left_shoulder", 1, tick) == "detach", "king left shoulder detaches")
			315:
				_check(king.weak == "right_shoulder" and king.attack_theta == 20.0 and not king.left_hammer, "king picks the surviving shoulder")
			330:
				_check(encounter.hit(king, "right_shoulder", 1, tick) == "detach", "king right shoulder detaches")
			600:
				_check(king.weak == "pendulum" and king.attack_theta == 0.0 and is_equal_approx(king.r, 6.8), "the pendulum opens in stride three without moving the king")
				_check(king.weak_center.is_equal_approx(Vector3(0.0, 1.85, -5.9)), "the pendulum's world collision remains fixed")
			615:
				_check(encounter.hit(king, "pendulum", 1, tick) == "kill", "king dies on the published baseline")
		for strike in encounter.impacts(tick):
			_check(strike.kind != "king", "king baseline cancels every scheduled blow")
			if not guard_strikes.has(strike.enemy.id):
				guard_strikes[strike.enemy.id] = offset
	_check(guard_strikes["C3-G1"] == 966 and guard_strikes["C3-G3"] == 960, "the first and third guards reach wall strike at the documented exact ticks")


func _check_flip(side: int) -> void:
	var encounter := Encounters.new()
	_start_boss(encounter, 3)
	var start: int = encounter.boss_tick
	_check(encounter.activate_flip(side, start) and not encounter.activate_flip(-side, start), "both rings share one flip activation")
	var expected := [1, 3, 5, 5]
	var boundaries := [-40.0, 0.0, 40.0, 55.0]
	for index in range(boundaries.size()):
		var enemy := encounter.enemies[index]
		enemy.alive = true
		enemy.hp = 2
		enemy.r = 4.9
		enemy.theta = boundaries[index]
		enemy.attack_theta = enemy.theta
		enemy.state = "charge"
		enemy.state_since = start
		enemy.state_end = start + 30 + 18 * (expected[index] if side == -1 else 5 - expected[index])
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
