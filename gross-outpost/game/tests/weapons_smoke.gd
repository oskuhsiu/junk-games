extends SceneTree

const Encounters := preload("res://encounters.gd")
const Weapons := preload("res://weapons.gd")
const EYE := Vector3(0, 1.65, 0)

var failures := 0
var encounters := Encounters.new()
var weapons := Weapons.new()

func _initialize() -> void:
	_basic_spit()
	_weapon_output()
	_committed_burst()
	_piercing_spit()
	_follow_up()
	_sticky_bounce()
	_blast_occlusion()
	_blast_weak_point()
	_blast_shieldless_shoulder()
	_boss_interrupt()
	_enclosed_wall()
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
			_check(not enemy.alive and weapons.score == 20, "One basic body shot overkills an early drum soldier")
	_check(weapons.score == 20, "Extra shots cannot reward a defeated enemy twice")

func _weapon_output() -> void:
	for loadout in [
		[["彈指鼻屎"], [3, 39, 75], 0.0],
		[["彈指鼻屎", "彈跳鼻屎"], [3, 30, 57], 0.0],
		[["大便炸彈"], [3, 63, 123], 2.4],
		[["大便炸彈", "大便重爆"], [3, 48, 93], 3.2],
	]:
		_start()
		for card in loadout[0]:
			weapons.select_card(card)
		var launch_ticks: Array[int] = []
		var blast_radii: Array[float] = []
		var wall_ray := EYE.direction_to(Vector3(0, 0.8, -4.15))
		for tick in range(131 if loadout[2] == 2.4 else (101 if loadout[2] else 80)):
			for event in _step(tick, true, wall_ray):
				if event.kind == "fire":
					launch_ticks.append(tick)
				if event.kind == "blast":
					blast_radii.append(event.radius)
		_check(launch_ticks == loadout[1], "Held fire repeats at the new cooldown for " + str(loadout[0]))
		if loadout[2]:
			_check(blast_radii.size() >= 2 and blast_radii.all(func(radius: float) -> bool: return radius == loadout[2]), "Blast event carries its actual radius")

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
	rear.hp = 6
	var impact_ticks: Array[int] = []
	for tick in range(14):
		for event in _events_of(_step(tick, tick == 0), "impact"):
			impact_ticks.append(event.tick)
	_check(impact_ticks == [11, 11], "Penetration sweeps the unused part of the same tick")
	_check(not front.alive and rear.hp == 2 and weapons.score == 30, "Penetration awards independent first-hit scores")

func _follow_up() -> void:
	_start(["stumble", "follow_up"])
	var enemy := _spawn("D", "D", 0, 5.3)
	enemy.hp = 9
	var controls: Array[String] = []
	for tick in range(31):
		for event in _step(tick, tick == 0 or tick == 18):
			if event.kind == "stumble" or event.kind == "follow_up":
				controls.append(event.kind)
				var duration := 24 if event.kind == "stumble" else 36
				_check(enemy.stun_until == tick + duration, "Talent control expires at the exact duration")
	_check(controls == ["stumble", "follow_up"] and enemy.hp == 1 and weapons.score == 10, "Follow-up body hit deals damage and replaces the initial pause")
	_check(is_equal_approx(enemy.r, 5.42), "Surviving enemy moves back once and does not get double pushed")

func _sticky_bounce() -> void:
	_start()
	weapons.select_card("彈指鼻屎")
	_check(weapons.cards(200, 2) == ["彈跳鼻屎", "口水連發", "大便炸彈"], "Contract appears only in chapter one")
	weapons.select_card("彈跳鼻屎")
	var front := _spawn("shield", "H", 0, 5.8)
	var rear := _spawn("rear", "D", 0, 7.3)
	rear.hp = 5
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
	_check(front.hp == 6 and rear.hp == 2 and weapons.score == 20, "Closed shield takes glue while the bounced nose damages an exposed body")
	_start()
	weapons.select_card("彈指鼻屎")
	weapons.select_card("彈跳鼻屎")
	front = _spawn("front", "D", 0, 5.8)
	rear = _spawn("rear", "D", 0, 7.3)
	for tick in range(20):
		_step(tick, tick == 0)
	_check(not front.alive and not rear.alive and weapons.score == 40, "An upgraded nose still bounces once after a lethal first hit")

func _blast_occlusion() -> void:
	_start()
	weapons.select_card("大便炸彈")
	var covered := _spawn("covered", "D", 0, 4.9)
	var covered_hp: int = covered.hp
	var wall_ray := EYE.direction_to(Vector3(0, 0.8, -4.15))
	var centre := Vector3.ZERO
	for tick in range(20):
		for event in _events_of(_step(tick, tick == 0, wall_ray), "blast"):
			centre = event.position
	_check(is_equal_approx(absf(centre.z), 4.15) and covered.hp == covered_hp and weapons.score == 0, "Wall impact occurs at the wall surface and occludes crossing blast rays")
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
	_check(not nearby.alive and shield.alive and not shield.shielded and shield.hp == 6 and weapons.score == 30, "Direct weak hit detaches the shield and excludes the same target from the blast")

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

func _boss_interrupt() -> void:
	for slot in [Weapons.MOUTH, Weapons.NOSE, Weapons.BOMB]:
		_start()
		if slot != Weapons.MOUTH:
			weapons.select_card(Weapons.FIRST_CARDS[slot])
		var boss := _spawn("solo", "mini", 0, 6.8)
		encounters._enter(boss, "slam", 0, 26)
		encounters._update_pose(boss, 0)
		var aim := EYE.direction_to(boss.weak_center)
		var events: Array[Dictionary] = []
		for tick in range(30):
			events.append_array(_step(tick, tick == 0, aim))
		_check(_events_of(events, "interrupt").size() == 1 and _events_of(events, "save").size() == 1, "A direct last-second weak shot interrupts the hammer with " + Weapons.FIRST_CARDS[slot])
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
	_check(not enemy.alive, "Tall ring still leaves the firing parapet open near its edge")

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
