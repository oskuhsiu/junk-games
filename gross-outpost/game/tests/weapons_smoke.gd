extends SceneTree

const Encounters := preload("res://encounters.gd")
const Weapons := preload("res://weapons.gd")
const EYE := Vector3(0, 1.65, 0)

var failures := 0
var encounters := Encounters.new()
var weapons := Weapons.new()

func _initialize() -> void:
	_basic_spit()
	_committed_burst()
	_piercing_spit()
	_follow_up()
	_sticky_bounce()
	_blast_occlusion()
	_blast_weak_point()
	_blast_shieldless_shoulder()
	_merc_timing()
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
	_check(weapons.cards(100, 1) == ["口水連發", "彈指鼻屎", "大便炸彈"], "First card order")
	for tick in range(48):
		var events := _step(tick, tick % 18 == 0)
		if tick == 0:
			_check(_events_of(events, "prepare").size() == 1, "Basic shot prepares on acceptance")
		elif tick == 3:
			_check(_events_of(events, "fire").size() == 1 and weapons.projectiles[0].distance == 0, "First sweep follows launch tick")
		elif tick == 10:
			_check(enemy.hp == 2 and is_equal_approx(enemy.r, 5.12) and weapons.score == 10, "First body damage awards ten and pushes by 0.12 m")
		elif tick == 29:
			_check(enemy.hp == 1 and is_equal_approx(enemy.r, 5.12) and weapons.score == 10, "Repeat body damage preserves first-hit count and push cooldown")
	_check(not enemy.alive and weapons.score == 20, "Third shot awards only the kill score")

func _committed_burst() -> void:
	_start()
	weapons.select_card("口水連發")
	_check(weapons.cards(200, 1) == ["五連吐", "彈指鼻屎", "大便炸彈", "守翼合約"], "Second card order and contract")
	var shot_ticks: Array[int] = []
	for tick in range(22):
		if tick == 4:
			weapons.select_card("彈指鼻屎")
			weapons.request_switch()
			weapons.request_switch()
		var direction := Vector3(tick * 0.03, 0, -1).normalized()
		for event in _events_of(_step(tick, tick == 0, direction), "fire"):
			shot_ticks.append(tick)
			_check(event.slot == 0 and event.direction.is_equal_approx(direction) and event.radius == 0.05, "Committed burst keeps its ammo and samples the current ray")
		if tick < 21:
			_check(weapons.slot == 0, "Slot stays locked through last shot plus six ticks")
	_check(shot_ticks == [3, 9, 15] and weapons.slot == 1 and weapons.ready(21), "Burst fires after release and applies final queued slot")

func _piercing_spit() -> void:
	_start(["pierce"])
	var front := _spawn("front", "D", 0, 5.1)
	var rear := _spawn("rear", "D", 0, 5.65)
	front.hp = 1
	var impact_ticks: Array[int] = []
	for tick in range(14):
		for event in _events_of(_step(tick, tick == 0), "impact"):
			impact_ticks.append(event.tick)
	_check(impact_ticks == [11, 11], "Penetration sweeps the unused part of the same tick")
	_check(not front.alive and rear.hp == 2 and weapons.score == 30, "Penetration awards independent first-hit scores")

func _follow_up() -> void:
	_start(["stumble", "follow_up"])
	var enemy := _spawn("D", "D", 0, 5.3)
	var controls: Array[String] = []
	for tick in range(31):
		for event in _step(tick, tick == 0 or tick == 18):
			if event.kind == "stumble" or event.kind == "follow_up":
				controls.append(event.kind)
				var duration := 24 if event.kind == "stumble" else 36
				_check(enemy.stun_until == tick + duration, "Talent control expires at the exact duration")
	_check(controls == ["stumble", "follow_up"] and enemy.hp == 1 and weapons.score == 10, "Follow-up body hit deals damage and replaces the initial pause")

func _sticky_bounce() -> void:
	_start()
	weapons.select_card("彈指鼻屎")
	_check(weapons.cards(200, 2) == ["彈跳鼻屎", "口水連發", "大便炸彈"], "Contract appears only in chapter one")
	weapons.select_card("彈跳鼻屎")
	var front := _spawn("shield", "H", 0, 5.8)
	var rear := _spawn("rear", "D", 0, 7.3)
	var jump_tick := -1
	var sticky_ticks: Array[int] = []
	for tick in range(20):
		var events := _step(tick, tick == 0)
		for event in _events_of(events, "fire"):
			if event.jump:
				jump_tick = event.tick
		for event in _events_of(events, "sticky"):
			sticky_ticks.append(event.tick)
	_check(sticky_ticks.size() == 2 and jump_tick == sticky_ticks[0] and sticky_ticks[1] > jump_tick, "Bounce starts on attachment and impacts on a later tick")
	if sticky_ticks.size() == 2:
		_check(front.sticky_until == sticky_ticks[0] + 90 and rear.sticky_until == sticky_ticks[1] + 60, "First and bounced sticky durations")
	_check(front.hp == 4 and rear.hp == 3 and weapons.score == 20, "Closed shield permits attachment without physical damage")

func _blast_occlusion() -> void:
	_start()
	weapons.select_card("大便炸彈")
	var covered := _spawn("covered", "D", 0, 4.9)
	var wall_ray := EYE.direction_to(Vector3(0, 0.8, -4.15))
	var centre := Vector3.ZERO
	for tick in range(20):
		for event in _events_of(_step(tick, tick == 0, wall_ray), "blast"):
			centre = event.position
	_check(is_equal_approx(absf(centre.z), 4.15) and covered.hp == 3 and weapons.score == 0, "Wall impact occurs at the wall surface and occludes crossing blast rays")
	_start()
	weapons.select_card("大便炸彈")
	var shield := _spawn("shield", "H", 0, 4.9)
	shield.sticky_until = 50
	shield.attack_theta = 0
	shield.impact_tick = 11
	for tick in range(20):
		_step(tick, tick == 0)
	_check(shield.hp == 1 and shield.sticky_until < 0 and shield.blast_until == 28 and shield.impact_tick == 11, "Closed shield takes blast body damage, clears gel, and keeps the previous strike timing")

func _blast_weak_point() -> void:
	_start()
	weapons.select_card("大便炸彈")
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
	_check(not nearby.alive and shield.alive and not shield.shielded and shield.hp == 4 and weapons.score == 30, "Direct weak hit detaches the shield and excludes the same target from the blast")

func _blast_shieldless_shoulder() -> void:
	_start()
	weapons.select_card("大便炸彈")
	var shield := _spawn("shield", "H", 0, 4.9)
	shield.shielded = false
	encounters._enter(shield, "charge", 0, 60)
	encounters._update_pose(shield, 0)
	var direction := EYE.direction_to(shield.weak_center)
	for tick in range(12):
		_step(tick, tick == 0, direction)
	_check(shield.hp == 1 and shield.blast_until == 28 and shield.impact_tick == 60, "Shieldless shoulder receives ordinary blast recovery and retains attack timing")

func _merc_timing() -> void:
	_start()
	weapons.select_card("口水連發")
	weapons.select_card("守翼合約", -1)
	var wrong_wing := _spawn("other", "D", 38, 5)
	var shield := _spawn("shield", "H", -38, 6)
	shield.hp = 1
	var rear := _spawn("rear", "D", -38, 8)
	var shots: Array[int] = []
	for tick in range(144):
		for event in _events_of(_step(tick), "merc_fire"):
			shots.append(event.tick)
	_check(shots == [30, 90], "Mercenary waits 30 ticks and observes its 60-tick interval")
	_check(wrong_wing.hp == 3 and not shield.alive and rear.hp == 2 and weapons.score == 30, "Mercenary selects an exposed shoulder and shares score without earning milestones")
	_check(not weapons.milestones.left_kill, "Mercenary kill does not give the personal wing milestone")
