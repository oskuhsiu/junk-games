extends RefCounted

const Encounters := preload("res://encounters.gd")
const Campaign := preload("res://campaign.gd")

const MOUTH := 0
const NOSE := 1
const BOMB := 2
const MERC := 3
const CONTRACT := "守翼合約"
const CORN_SHRAPNEL := "玉米粒散彈"
const PHLEGM_SPLASH := "濃痰濺射"
const STRONG_GLUE := "強效黏膠"
const CLOCKWORK_OVERDRIVE := "發條過載"
const EMERGENCY_REPAIR := "工事急修"
const TACTIC_CARDS := [CONTRACT, CORN_SHRAPNEL, PHLEGM_SPLASH, STRONG_GLUE, CLOCKWORK_OVERDRIVE, EMERGENCY_REPAIR]
const WEAPON_TACTICS := [CORN_SHRAPNEL, PHLEGM_SPLASH, STRONG_GLUE]
const SUPPLY_THRESHOLDS := [80, 200, 360, 560]
const BASE_NAMES := ["嘴吐口水", "彈指鼻屎", "大便炸彈"]
const FIRST_CARDS := ["口水連發", "黏著鼻屎", "加厚大便"]
const SECOND_CARDS := ["五連吐", "彈跳鼻屎", "大便重爆"]
const MOVEMENT_PER_TICK := 40.0 / 60.0
const RANGE := 60.0
const TOLERANCE := 0.00001
const NO_CONTACT := 2.0
const WALL_INNER := 4.15
const WALL_OUTER := 4.5
const WALL_SIDE := Vector2(0.8660254038, -0.5)
const REAR_HALFPLANES := [Vector2(0.5, 0.8660254038), Vector2(-0.5, 0.8660254038)]
const SPIT_OFFSETS := [[3], [3, 8, 13], [3, 7, 11, 15, 19]]
const FEVER_SPIT_OFFSETS := [[3], [3, 5, 7], [3, 5, 7, 9, 11]]
const SPIT_RADII := [0.048, 0.065, 0.090]
const SPIT_DAMAGE := 1
const NOSE_RADIUS := 0.065
const NOSE_DAMAGE := [1, 1, 1]
const NOSE_JUMP_RADIUS := 3.2
const BOMB_RADIUS := 0.070
const COOLDOWNS := [[11, 24, 28], [18, 15, 12], [120, 105, 90]]
const BOMB_DAMAGE := [3, 4, 6]
const BLAST_RADII := [1.8, 2.4, 3.0]
const BARRICADE_RADII := [1.4, 1.8, 2.2]
const BARRICADE_DURATIONS := [240, 300, 360]
const BOMB_LIFT_PER_TICK := 4.2 / 60.0
const BOMB_GRAVITY_PER_TICK := 72.0 / (60.0 * 60.0)
const GOO_BLAST_RADIUS := 2.4
const STRONG_GLUE_GOO_RADIUS := 3.2
const BARRICADE_HIT_HEIGHT := 0.70
const CATAPULT_FLIGHT_TICKS := 24
const CATAPULT_TARGET_RADIUS := 13.0
const CATAPULT_ARC_HEIGHT := 2.6
const BOOGER_ANCHOR_TICKS := 240
const BOOGER_SNAP_RANGES := [7.0, 8.5, 8.5]
const BOOGER_SNAP_DAMAGE := 3
const BOOGER_SNAP_STUN_TICKS := 48
const ROLLING_BOMB_TICKS := 16
const ROLLING_BOMB_DISTANCES := [2.0, 2.5, 3.0]
const ROLLING_BOMB_HIT_RADIUS := 0.85
const ROLLING_BOMB_KNOCKBACK := 1.2
const ROLLING_BOMB_DAMAGE := 2
const CORN_SHRAPNEL_RADIUS := 4.2
const CORN_SHRAPNEL_BALLOON_RADIUS := 3.2
const CORN_SHRAPNEL_DAMAGE := 2
const PHLEGM_SPLASH_RADIUS := 1.5
const PHLEGM_SPLASH_DAMAGE := 1
const PHLEGM_SPLASH_SLOW_TICKS := 60
const PHLEGM_SPLASH_SLOW_FACTOR := 0.7
const EMERGENCY_REPAIR_WALL_THRESHOLD := 500
const BOSS_EYE_RADIUS := 0.45
const BOSS_ARM_RADIUS := 0.42
const BOSS_CHARGE_STATES := ["prep", "charge", "chest_charge", "stride_one", "stride_two", "stride_three"]
const MERC_AIM := [Vector3(-0.25, 1.60, 0.15), Vector3(0.25, 1.60, 0.15), Vector3(0, 1.45, 0.28)]

var score := 0
var fever_active := false
var slot := MOUTH
var requested_slot: int:
	get:
		return _pending_slot if _pending_slot >= 0 else slot
var projectiles: Array[Dictionary] = []
var milestones := {"left_kill": false, "right_kill": false, "mini_disarmed": false}
var merc_side := 0
var tactics: Array[String] = []
var booger_anchor_id := ""
var booger_anchor_until := -1

var _talents: Array = []
var _levels: Array[int] = [0, 0, 0]
var _ready: Array[int] = [0, 0, 0]
var _cooldowns: Array[int] = [0, 0, 0]
var _cycle: Dictionary = {}
var _pending_slot := -1
var _first_route := -1
var _merc_ready := -1
var _next_projectile_id := 0

func reset(talents: Array = []) -> void:
	score = 0
	fever_active = false
	slot = MOUTH
	projectiles.clear()
	milestones = {"left_kill": false, "right_kill": false, "mini_disarmed": false}
	merc_side = 0
	tactics.clear()
	booger_anchor_id = ""
	booger_anchor_until = -1
	_talents = talents.duplicate()
	_levels = [0, 0, 0]
	_ready = [0, 0, 0]
	_cooldowns = [0, 0, 0]
	_cycle.clear()
	_pending_slot = -1
	_first_route = -1
	_merc_ready = -1
	_next_projectile_id = 0

func add_score(points: int) -> void:
	if points <= 0:
		return
	score += points * (2 if fever_active else 1)

func switch_pending() -> bool:
	return _pending_slot >= 0


func request_switch() -> void:
	request_equip((requested_slot + 1) % 3)

static func is_tactic_card(card: String) -> bool:
	return card in TACTIC_CARDS

func has_tactic(card: String) -> bool:
	return card in tactics

func record_flip_landing(enemy: Dictionary, kill: bool) -> void:
	_score_enemy(enemy, kill)

func cards(threshold: int, level: int, wall_hp: int = Encounters.WALL_MAX_HP) -> Array[String]:
	if threshold == SUPPLY_THRESHOLDS[0]:
		return [FIRST_CARDS[0], FIRST_CARDS[1], FIRST_CARDS[2]]
	var hand_idx := [SUPPLY_THRESHOLDS[1], SUPPLY_THRESHOLDS[2], SUPPLY_THRESHOLDS[3]].find(threshold)
	assert(hand_idx != -1)
	var options: Array[String] = []
	var left_route := -1
	var left_card := ""
	if _first_route >= 0 and _levels[_first_route] == 1:
		left_route = _first_route
		left_card = SECOND_CARDS[left_route]
	else:
		for route in range(3):
			if _levels[route] == 1:
				left_route = route
				left_card = SECOND_CARDS[route]
				break
	if left_card.is_empty():
		for route in range(3):
			if _levels[route] == 0:
				left_route = route
				left_card = FIRST_CARDS[route]
				break
	if left_card.is_empty():
		left_card = _pick_tactic_card(hand_idx, level, wall_hp, options)
	options.append(left_card)

	var mid_card := ""
	var other_routes: Array[int] = []
	for offset in range(1, 3):
		var route := (left_route + offset) % 3 if left_route >= 0 else offset - 1
		if route != left_route and _levels[route] < 2:
			other_routes.append(route)
	if not other_routes.is_empty():
		var pick_route: int = other_routes[hand_idx % other_routes.size()]
		mid_card = FIRST_CARDS[pick_route] if _levels[pick_route] == 0 else SECOND_CARDS[pick_route]
	else:
		mid_card = _pick_tactic_card(hand_idx, level, wall_hp, options)
	options.append(mid_card)

	var right_card := _pick_tactic_card(hand_idx, level, wall_hp, options)
	options.append(right_card)
	return options

func _pick_tactic_card(hand_idx: int, level: int, wall_hp: int, excluded: Array[String]) -> String:
	if wall_hp < EMERGENCY_REPAIR_WALL_THRESHOLD and EMERGENCY_REPAIR not in tactics and EMERGENCY_REPAIR not in excluded:
		return EMERGENCY_REPAIR
	var eligible: Array[String] = []
	var preferred := ""
	if level >= Campaign.FLIP_LEVEL:
		eligible = [CORN_SHRAPNEL, PHLEGM_SPLASH, STRONG_GLUE, CONTRACT, CLOCKWORK_OVERDRIVE]
		if hand_idx == 0:
			preferred = WEAPON_TACTICS[(level - 1) % WEAPON_TACTICS.size()]
		elif hand_idx == 1:
			preferred = CONTRACT if level % 2 == 1 else CLOCKWORK_OVERDRIVE
		else:
			preferred = CLOCKWORK_OVERDRIVE if level % 2 == 1 else CONTRACT
	else:
		eligible = [CONTRACT, CORN_SHRAPNEL, PHLEGM_SPLASH, STRONG_GLUE]
		if level == 1:
			preferred = [CONTRACT, CORN_SHRAPNEL, PHLEGM_SPLASH][hand_idx]
		else:
			preferred = [CORN_SHRAPNEL, STRONG_GLUE, CONTRACT][hand_idx]
	var start := maxi(0, eligible.find(preferred))
	for step_i in range(eligible.size()):
		var candidate: String = eligible[(start + step_i) % eligible.size()]
		if candidate not in tactics and candidate not in excluded:
			return candidate
	if EMERGENCY_REPAIR not in tactics and EMERGENCY_REPAIR not in excluded:
		return EMERGENCY_REPAIR
	return eligible[0]

func select_card(card: String, side: int = 0) -> void:
	if is_tactic_card(card):
		if card not in tactics:
			tactics.append(card)
		if card == CONTRACT:
			assert(side == -1 or side == 1)
			merc_side = side
			_merc_ready = -1
		return
	var route := FIRST_CARDS.find(card)
	if route != -1:
		_levels[route] = 1
		if _first_route == -1:
			_first_route = route
	else:
		route = SECOND_CARDS.find(card)
		assert(route != -1 and _levels[route] == 1)
		_levels[route] = 2
	request_equip(route)

func request_equip(next: int, interrupt_burst := false) -> void:
	if interrupt_burst and next != slot:
		_cycle.clear()
	if _cycle.is_empty():
		slot = next
		_pending_slot = -1
	else:
		_pending_slot = -1 if next == slot else next

func step(tick: int, origin: Vector3, direction: Vector3, fire: bool, encounters: Encounters) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for enc_event: Dictionary in encounters.consume_events():
		if enc_event.get("kind") == "balloon_drop":
			var dropped: Dictionary = enc_event.get("enemy", {})
			if not dropped.is_empty():
				_score_enemy(dropped, true)
				_record_ordinary_kill_milestone(dropped)
				events.append(_event("kill", tick, MOUTH, dropped, "balloon_drop", enc_event["position"], enc_event["position"], Vector3.DOWN, false))
			for victim: Dictionary in enc_event.get("hit_enemies", []):
				var killed: bool = not victim.alive
				_score_enemy(victim, killed)
				if killed:
					_record_ordinary_kill_milestone(victim)
					events.append(_event("kill", tick, MOUTH, victim, "balloon_drop", _enemy_root(victim), enc_event["position"], Vector3.DOWN, false))
		events.append(enc_event)
	if not _cycle.is_empty() and tick == _cycle["release"]:
		_cycle.clear()
		if _pending_slot != -1:
			slot = _pending_slot
			_pending_slot = -1
	if fire and _cycle.is_empty() and tick >= _ready[slot]:
		var level := _levels[slot]
		var offsets: Array = (FEVER_SPIT_OFFSETS[level] if fever_active else SPIT_OFFSETS[level]) if slot == MOUTH else [3]
		var base_cooldown: int = COOLDOWNS[slot][level]
		var cooldown: int = maxi(1, roundi(float(base_cooldown) * 0.5)) if fever_active else base_cooldown
		_ready[slot] = tick + cooldown
		_cooldowns[slot] = cooldown
		_cycle = {"tick": tick, "release": tick + mini(int(offsets.back()) + 6, cooldown), "level": level, "offsets": offsets}
		events.append({"kind": "prepare", "tick": tick, "slot": slot, "level": level, "offsets": offsets, "position": origin, "origin": origin, "direction": direction})
	if not _cycle.is_empty() and tick - int(_cycle["tick"]) in _cycle["offsets"]:
		_fire_projectile(tick, slot, _cycle["level"], origin, direction.normalized(), RANGE, "", encounters.enemies, events, encounters.enemy_projectiles, encounters.bells, encounters.barrels)
	_step_merc(tick, encounters, events)
	for pass_catapult in [true, false]:
		var index := 0
		while index < projectiles.size():
			var projectile := projectiles[index]
			if bool(projectile.get("catapult", false)) != pass_catapult:
				index += 1
				continue
			if projectile["born"] == tick:
				index += 1
			elif pass_catapult:
				if _advance_catapult(tick, projectile, encounters, events):
					index += 1
				else:
					projectiles.remove_at(index)
			elif bool(projectile.get("rolling", false)):
				if _advance_rolling_bomb(tick, projectile, encounters, events):
					index += 1
				else:
					projectiles.remove_at(index)
			elif _advance_projectile(tick, projectile, encounters, events):
				index += 1
			else:
				projectiles.remove_at(index)
	for slip_event: Dictionary in encounters.check_mud_slicks(tick):
		if slip_event.get("kind") == "slip":
			if bool(slip_event.get("first_slip", false)):
				add_score(10)
			var slipped: Dictionary = slip_event.get("enemy", {})
			if not slipped.is_empty():
				if bool(slip_event.get("killed", false)):
					_score_enemy(slipped, true)
					_record_ordinary_kill_milestone(slipped)
					events.append(_event("kill", tick, BOMB, slipped, "mud_slick", slip_event["position"], slip_event["position"], Vector3.UP, false))
				elif int(slip_event.get("damage", 0)) > 0:
					_score_enemy(slipped, false)
		events.append(slip_event)
	return events

func launch_catapult(tick: int, origin: Vector3, theta: float, section: int, events: Array[Dictionary]) -> void:
	var target := Encounters.world_point(CATAPULT_TARGET_RADIUS, theta, 0.0)
	var direction := origin.direction_to(target) if origin.distance_squared_to(target) > TOLERANCE * TOLERANCE else Vector3.FORWARD
	add_score(15)
	var projectile := {
		"id": _next_projectile_id,
		"born": tick,
		"catapult": true,
		"land_tick": tick + CATAPULT_FLIGHT_TICKS,
		"origin": origin,
		"target": target,
		"start": origin,
		"position": origin,
		"direction": direction,
		"distance": 0.0,
		"range": origin.distance_to(target),
		"slot": BOMB,
		"level": _levels[BOMB],
		"radius": BOMB_RADIUS,
		"ignored": "",
		"jump": false,
		"bomb_lift": 0.0,
		"golden": fever_active,
	}
	_next_projectile_id += 1
	projectiles.append(projectile)
	events.append({
		"kind": "poop_catapult",
		"tick": tick,
		"slot": BOMB,
		"theta": theta,
		"origin": origin,
		"position": origin,
		"target": target,
		"section": section,
		"source": "player",
	})

func _advance_catapult(tick: int, projectile: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> bool:
	var origin: Vector3 = projectile["origin"]
	var target: Vector3 = projectile["target"]
	var land_tick: int = projectile["land_tick"]
	if tick < land_tick:
		var t := float(tick - int(projectile["born"])) / float(CATAPULT_FLIGHT_TICKS)
		var pos := origin.lerp(target, t) + Vector3.UP * CATAPULT_ARC_HEIGHT * sin(PI * t)
		projectile["position"] = pos
		projectile["distance"] = origin.distance_to(pos)
		return true
	projectile["position"] = target
	projectile["distance"] = origin.distance_to(target)
	var direction: Vector3 = projectile["direction"]
	var contact := {
		"position": target,
		"center": target,
		"enemy": {},
		"part": "ground",
		"weak": false,
	}
	var impact := _event("impact", tick, BOMB, {}, "ground", target, origin, direction, false)
	impact["id"] = projectile["id"]
	events.append(impact)
	_explode(tick, projectile, contact, encounters, events, false)
	return false

func _fire_projectile(tick: int, weapon: int, level: int, origin: Vector3, direction: Vector3, limit: float, ignored: String, enemies: Array, events: Array[Dictionary], enemy_projectiles: Array = [], bells: Array = [], barrels: Array = []) -> void:
	var radius := NOSE_RADIUS
	var bomb_lift := BOMB_LIFT_PER_TICK
	if weapon == MOUTH:
		radius = SPIT_RADII[level] * (1.3 if fever_active else 1.0)
	elif weapon == BOMB:
		radius = BOMB_RADIUS
		var aim_end := origin + direction * (Encounters.FAR_RADIUS + 1.0)
		var aimed := _first_contact(origin, aim_end, radius, enemies, ignored, enemy_projectiles, bells, tick, false, barrels)
		if not aimed.is_empty():
			var flight_ticks := origin.distance_to(aimed.center) / MOVEMENT_PER_TICK
			bomb_lift = 0.5 * BOMB_GRAVITY_PER_TICK * flight_ticks
	var jump := weapon == NOSE and not ignored.is_empty()
	var golden := weapon == BOMB and fever_active
	var projectile := {
		"id": _next_projectile_id,
		"born": tick,
		"slot": weapon,
		"level": level,
		"start": origin,
		"position": origin,
		"direction": direction,
		"distance": 0.0,
		"range": limit,
		"radius": radius,
		"ignored": ignored,
		"jump": jump,
		"bomb_lift": bomb_lift,
		"fever_bounce": weapon == NOSE and fever_active,
		"golden": golden,
	}
	_next_projectile_id += 1
	projectiles.append(projectile)
	events.append({
		"kind": "fire", "tick": tick, "id": projectile["id"], "slot": weapon, "level": level,
		"position": origin, "origin": origin, "direction": direction, "radius": radius, "jump": jump, "golden": golden,
	})

func _advance_projectile(tick: int, projectile: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> bool:
	var origin: Vector3 = projectile["position"]
	var direction: Vector3 = projectile["direction"]
	var travel := direction * MOVEMENT_PER_TICK
	if projectile.slot == BOMB:
		travel.y += float(projectile.bomb_lift) - BOMB_GRAVITY_PER_TICK * (tick - int(projectile.born) - 0.5)
		direction = travel.normalized()
	var distance := minf(travel.length(), float(projectile["range"]) - float(projectile["distance"]))
	var end := origin + direction * distance
	var start := origin
	while true:
		var weapon: int = projectile["slot"]
		var contact := _first_contact(start, end, projectile["radius"], encounters.enemies, projectile["ignored"], encounters.enemy_projectiles, encounters.bells, tick, weapon == NOSE, encounters.barrels)
		if weapon == MOUTH and (contact.is_empty() or contact["part"] == "ground"):
			var sweep_end: Vector3 = contact["center"] if not contact.is_empty() else end
			var barricade_hit := _first_solid_barricade(start, sweep_end, projectile["radius"], contact, encounters.barricades)
			if not barricade_hit.is_empty():
				var pile: Dictionary = barricade_hit["pile"]
				var hit_point: Vector3 = barricade_hit["position"]
				pile["state"] = "slick"
				pile["expires"] = maxi(int(pile["expires"]), tick + 180)
				var bar_impact := _event("impact", tick, MOUTH, {}, "barricade", hit_point, projectile["start"], direction, false)
				bar_impact["id"] = projectile["id"]
				events.append(bar_impact)
				events.append({
					"kind": "mud_slick",
					"tick": tick,
					"slot": MOUTH,
					"position": pile["position"],
					"barricade_id": pile["id"],
					"radius": pile["radius"],
					"source": "player",
				})
				return false
		if contact.is_empty():
			break
		var point: Vector3 = contact["position"]
		var enemy: Dictionary = contact["enemy"]
		var part: String = contact["part"]
		if part == "enemy_projectile":
			var enemy_proj: Dictionary = contact["enemy_projectile"]
			enemy_proj["alive"] = false
			add_score(20)
			var proj_impact := _event("impact", tick, weapon, {}, "enemy_projectile", point, projectile["start"], direction, true)
			proj_impact["id"] = projectile["id"]
			events.append(proj_impact)
			events.append({
				"kind": "intercept",
				"tick": tick,
				"slot": weapon,
				"position": point,
				"projectile_kind": enemy_proj["kind"],
				"theta": enemy_proj["theta"],
				"source": "player",
				"weak": true,
			})
			if weapon == BOMB:
				_explode(tick, projectile, contact, encounters, events, false)
			return false
		var impact := _event("impact", tick, weapon, enemy, part, point, projectile["start"], direction, contact["weak"])
		impact["id"] = projectile["id"]
		events.append(impact)
		if part == "bell":
			var ring_event := encounters.ring_bell(int(contact.get("bell_index", -1)), tick)
			if not ring_event.is_empty():
				events.append(ring_event)
			return false
		if part == "barrel":
			_detonate_barrel(tick, weapon, int(contact.get("barrel_index", -1)), encounters, events)
			if weapon == BOMB:
				_explode(tick, projectile, contact, encounters, events, false)
			return false
		if weapon == BOMB:
			if not enemy.is_empty() and not _ordinary(enemy) and not contact["weak"]:
				var boss_foot := Encounters.world_point(clampf(float(enemy["r"]) - 0.4, Encounters.WALL_RADIUS, Encounters.FAR_RADIUS), float(enemy["theta"]), 0.0)
				contact["position"] = boss_foot
				contact["part"] = "ground"
				contact["enemy"] = {}
				_explode(tick, projectile, contact, encounters, events, true)
			elif _start_rolling_bomb(tick, projectile, contact, encounters, events):
				return true
			else:
				_explode(tick, projectile, contact, encounters, events)
		elif weapon == NOSE and not enemy.is_empty():
			if _nose_hit(tick, projectile, contact, encounters, events) and (projectile["level"] == 2 or bool(projectile.get("fever_bounce", false))) and not projectile["jump"]:
				_jump(tick, enemy, point, encounters, events, int(projectile["level"]))
		elif weapon == MOUTH and not enemy.is_empty() and part != "shield":
			var damage := SPIT_DAMAGE if _ordinary(enemy) else 1
			if not contact["weak"] and _ordinary(enemy) and enemy["sticky_until"] > tick:
				damage += _sticky_vuln_bonus()
			var result := _apply_hit(tick, MOUTH, enemy, part, damage, point, projectile["start"], direction, contact["weak"], encounters, events)
			if contact["weak"] and result != "miss" and has_tactic(PHLEGM_SPLASH):
				_phlegm_splash(tick, enemy, point, projectile["start"], encounters, events)
			if result == "hit" and not contact["weak"] and _ordinary(enemy):
				_spit_control(tick, enemy, point, projectile["start"], direction, encounters, events)
			if projectile["ignored"] == "" and ((result == "kill" and "pierce" in _talents) or (result in ["detach", "pop"] and "part_pierce" in _talents)):
				projectile["ignored"] = enemy["id"]
				start = contact["center"]
				if start.distance_squared_to(end) <= TOLERANCE * TOLERANCE:
					break
				continue
		return false
	projectile["position"] = end
	projectile["distance"] = float(projectile["distance"]) + distance
	if projectile["distance"] + TOLERANCE < projectile["range"]:
		return true
	events.append(_event("miss", tick, projectile["slot"], {}, "", end, projectile["start"], direction))
	return false

func _sticky_vuln_bonus() -> int:
	return 2 if has_tactic(STRONG_GLUE) else 1

func _goo_blast_radius() -> float:
	var base := STRONG_GLUE_GOO_RADIUS if has_tactic(STRONG_GLUE) else GOO_BLAST_RADIUS
	return base + (0.8 if "follow_up" in _talents else 0.0)

func _start_rolling_bomb(tick: int, projectile: Dictionary, contact: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> bool:
	if bool(contact.get("weak", false)):
		return false
	var target: Dictionary = contact["enemy"]
	var part: String = contact["part"]
	if part == "shield" and (target.is_empty() or int(target.get("sticky_until", -1)) <= tick):
		return false
	var start_r := 0.0
	var theta := 0.0
	if not target.is_empty() and _ordinary(target) and target["kind"] != "B" and target["state"] != "falling":
		start_r = float(target["r"])
		theta = float(target["theta"])
	elif part == "ground":
		var p: Vector3 = contact["position"]
		start_r = Vector2(p.x, p.z).length()
		theta = rad_to_deg(atan2(p.x, -p.z))
	else:
		return false
	if start_r < Encounters.WALL_RADIUS - TOLERANCE or start_r > Encounters.FAR_RADIUS + TOLERANCE or absf(theta) > 60.0 + TOLERANCE:
		return false
	var level: int = int(projectile.get("level", 0))
	var clamped_r := clampf(start_r, Encounters.WALL_RADIUS, Encounters.FAR_RADIUS)
	var end_r := minf(Encounters.FAR_RADIUS, clamped_r + float(ROLLING_BOMB_DISTANCES[level]))
	var roll_start := Encounters.world_point(clamped_r, theta, 0.12)
	var roll_dir := Encounters.world_point(1.0, theta, 0.0)
	projectile["rolling"] = true
	projectile["roll_start_tick"] = tick
	projectile["roll_end_tick"] = tick + ROLLING_BOMB_TICKS
	projectile["roll_theta"] = theta
	projectile["roll_start_r"] = clamped_r
	projectile["roll_end_r"] = end_r
	projectile["roll_hit_ids"] = {}
	projectile["katamari_enemies"] = []
	projectile["katamari_count"] = 0
	projectile["katamari_scale"] = 1.0
	projectile["start"] = roll_start
	projectile["position"] = roll_start
	projectile["direction"] = roll_dir
	projectile["distance"] = 0.0
	var boss_stop := _check_rolling_hits(tick, projectile, encounters, events)
	if boss_stop >= 0.0:
		var stop_ground := Encounters.world_point(boss_stop, theta, 0.0)
		projectile["position"] = stop_ground
		projectile["rolling"] = false
		_explode(tick, projectile, {"position": stop_ground, "center": stop_ground, "enemy": {}, "part": "ground", "weak": false}, encounters, events, true)
		return false
	return true

func _advance_rolling_bomb(tick: int, projectile: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> bool:
	var start_tick: int = projectile["roll_start_tick"]
	var end_tick: int = projectile["roll_end_tick"]
	var start_r: float = projectile["roll_start_r"]
	var end_r: float = projectile["roll_end_r"]
	var theta: float = projectile["roll_theta"]
	var t := clampf(float(tick - start_tick) / float(ROLLING_BOMB_TICKS), 0.0, 1.0)
	var cur_r := lerpf(start_r, end_r, t)
	projectile["position"] = Encounters.world_point(cur_r, theta, 0.12)
	projectile["distance"] = absf(cur_r - start_r)
	var boss_stop := _check_rolling_hits(tick, projectile, encounters, events)
	if boss_stop >= 0.0:
		cur_r = boss_stop
		end_r = boss_stop
		end_tick = tick
	for carried: Dictionary in projectile.get("katamari_enemies", []):
		if carried.get("alive", false):
			carried["r"] = cur_r
			carried["sticky_until"] = maxi(int(carried["sticky_until"]), end_tick + 2)
			encounters._update_pose(carried, tick)
	if tick < end_tick:
		return true
	var end_ground := Encounters.world_point(end_r, theta, 0.0)
	projectile["position"] = end_ground
	var contact := {
		"position": end_ground,
		"center": end_ground,
		"enemy": {},
		"part": "ground",
		"weak": false,
	}
	_explode(tick, projectile, contact, encounters, events, true)
	return false

func _check_rolling_hits(tick: int, projectile: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> float:
	var hit_ids: Dictionary = projectile["roll_hit_ids"]
	var ball_pos: Vector3 = projectile["position"]
	var roll_dir: Vector3 = projectile["direction"]
	var cur_r := Vector2(ball_pos.x, ball_pos.z).length()
	for b_idx in range(encounters.barrels.size()):
		var barrel: Dictionary = encounters.barrels[b_idx]
		if not bool(barrel.get("alive", false)):
			continue
		var bp: Vector3 = barrel["position"]
		var limit := ROLLING_BOMB_HIT_RADIUS + float(barrel["radius"])
		if Vector2(bp.x - ball_pos.x, bp.z - ball_pos.z).length_squared() <= limit * limit + TOLERANCE:
			_detonate_barrel(tick, BOMB, b_idx, encounters, events)
	for enemy: Dictionary in encounters.enemies:
		if not enemy["alive"] or enemy["state"] == "falling":
			continue
		if not _ordinary(enemy):
			var boss_root := _enemy_root(enemy)
			if Vector2(boss_root.x - ball_pos.x, boss_root.z - ball_pos.z).length_squared() <= 0.95 * 0.95 + TOLERANCE:
				return clampf(float(enemy["r"]) - 0.4, Encounters.WALL_RADIUS, Encounters.FAR_RADIUS)
			continue
		if enemy["kind"] == "B" or hit_ids.has(enemy["id"]) or enemy["state"] in ["flip", "fly"]:
			continue
		var root := _enemy_root(enemy)
		var limit := ROLLING_BOMB_HIT_RADIUS * _enemy_scale(enemy)
		var dx := root.x - ball_pos.x
		var dz := root.z - ball_pos.z
		if dx * dx + dz * dz > limit * limit + TOLERANCE:
			continue
		hit_ids[enemy["id"]] = true
		var had_save: bool = enemy["impact_tick"] >= tick and enemy["impact_tick"] - tick <= Encounters.SAVE_WINDOW_TICKS
		var save_theta: float = enemy["attack_theta"]
		var was_charging: bool = enemy["state"] in ["charge", "shield_lift", "mortar_charge", "bugle"]
		if int(enemy["sticky_until"]) > tick:
			var katamari: Array = projectile["katamari_enemies"]
			katamari.append(enemy)
			projectile["katamari_count"] = int(projectile["katamari_count"]) + 1
			projectile["katamari_scale"] = 1.0 + 0.25 * float(projectile["katamari_count"])
			enemy["r"] = cur_r
			enemy["sticky_until"] = maxi(int(enemy["sticky_until"]), int(projectile["roll_end_tick"]) + 2)
			encounters.reset_wall_strikes(enemy)
			if was_charging:
				encounters._enter(enemy, "compress" if enemy["kind"] == "S" else "walk", tick, Encounters.SPRING_PRESS_TICKS if enemy["kind"] == "S" else -1)
				if had_save:
					events.append({"kind": "save", "tick": tick, "theta": save_theta, "enemy": enemy})
			encounters._update_pose(enemy, tick)
			continue
		enemy["r"] = minf(Encounters.FAR_RADIUS, float(enemy["r"]) + ROLLING_BOMB_KNOCKBACK)
		var hit_pos := _body_center(enemy)
		_apply_hit(tick, BOMB, enemy, "body", ROLLING_BOMB_DAMAGE, hit_pos, ball_pos, roll_dir, false, encounters, events)
		if enemy["alive"]:
			if was_charging:
				encounters._enter(enemy, "compress" if enemy["kind"] == "S" else "walk", tick, Encounters.SPRING_PRESS_TICKS if enemy["kind"] == "S" else -1)
				if had_save:
					events.append({"kind": "save", "tick": tick, "theta": save_theta, "enemy": enemy})
			encounters._update_pose(enemy, tick)
	return -1.0

func _phlegm_splash(tick: int, primary: Dictionary, point: Vector3, origin: Vector3, encounters: Encounters, events: Array[Dictionary]) -> void:
	var affected_count := 0
	var radius_sq := PHLEGM_SPLASH_RADIUS * PHLEGM_SPLASH_RADIUS + TOLERANCE
	for other: Dictionary in encounters.enemies:
		if not other["alive"] or other["state"] == "falling" or not _ordinary(other) or other["id"] == primary["id"]:
			continue
		var other_center := _body_center(other)
		if other_center.distance_squared_to(point) > radius_sq or _wall_entry(point, other_center, TOLERANCE) <= 1.0:
			continue
		var splash_dir := point.direction_to(other_center) if point.distance_squared_to(other_center) > TOLERANCE * TOLERANCE else Vector3.FORWARD
		var hit_res := _apply_hit(tick, MOUTH, other, "body", PHLEGM_SPLASH_DAMAGE, other_center, point, splash_dir, false, encounters, events)
		if hit_res != "miss":
			if other["alive"]:
				other["slow_until"] = maxi(int(other["slow_until"]), tick + PHLEGM_SPLASH_SLOW_TICKS)
				other["slow_factor"] = minf(float(other["slow_factor"]), PHLEGM_SPLASH_SLOW_FACTOR)
			affected_count += 1
	events.append({
		"kind": "phlegm_splash",
		"tick": tick,
		"slot": MOUTH,
		"position": point,
		"origin": origin,
		"radius": PHLEGM_SPLASH_RADIUS,
		"enemy": primary,
		"affected_count": affected_count,
		"source": "player",
	})

func _spit_control(tick: int, enemy: Dictionary, point: Vector3, origin: Vector3, direction: Vector3, encounters: Encounters, events: Array[Dictionary]) -> void:
	encounters.spit_push(enemy, tick)
	if "follow_up" in _talents and not enemy["follow_up_used"] and tick < enemy["stumble_until"]:
		enemy["follow_up_used"] = true
		enemy["stumble_until"] = 0
		enemy["stun_until"] = tick + 36
		events.append(_event("follow_up", tick, MOUTH, enemy, "body", point, origin, direction))
	elif "stumble" in _talents and encounters.can_stumble(enemy, tick):
		enemy["stumble_used"] = true
		enemy["stumble_until"] = tick + 24
		enemy["stun_until"] = tick + 24
		events.append(_event("stumble", tick, MOUTH, enemy, "body", point, origin, direction))

func _valid_booger_anchor(tick: int, encounters: Encounters) -> Dictionary:
	if booger_anchor_id.is_empty() or tick > booger_anchor_until:
		return {}
	for candidate: Dictionary in encounters.enemies:
		if candidate["id"] == booger_anchor_id:
			if candidate["alive"] and _ordinary(candidate) and candidate["kind"] != "B" and candidate["state"] not in ["falling", "flip"]:
				return candidate
			return {}
	return {}

func _set_booger_anchor(enemy: Dictionary, tick: int, encounters: Encounters) -> void:
	for other: Dictionary in encounters.enemies:
		if int(other.get("booger_anchor_until", -1)) > 0:
			other["booger_anchor_until"] = -1
	booger_anchor_id = enemy["id"]
	booger_anchor_until = tick + BOOGER_ANCHOR_TICKS
	enemy["booger_anchor_until"] = booger_anchor_until

func _clear_booger_anchor(encounters: Encounters) -> void:
	for other: Dictionary in encounters.enemies:
		if int(other.get("booger_anchor_until", -1)) > 0:
			other["booger_anchor_until"] = -1
	booger_anchor_id = ""
	booger_anchor_until = -1

func _detonate_barrel(tick: int, weapon: int, barrel_index: int, encounters: Encounters, events: Array[Dictionary]) -> void:
	if barrel_index < 0 or barrel_index >= encounters.barrels.size():
		return
	var barrel: Dictionary = encounters.barrels[barrel_index]
	if not bool(barrel.get("alive", false)):
		return
	barrel["alive"] = false
	add_score(20)
	var center: Vector3 = barrel["position"]
	var blast_r := Encounters.BARREL_BLAST_RADIUS
	events.append({
		"kind": "barrel_blast",
		"tick": tick,
		"slot": weapon,
		"barrel_id": barrel["id"],
		"position": center,
		"radius": blast_r,
		"source": "player",
		"weak": true,
	})
	for enemy: Dictionary in encounters.enemies:
		if not enemy["alive"] or enemy["state"] == "falling":
			continue
		var root := _enemy_root(enemy)
		var dist_xz := Vector2(root.x - center.x, root.z - center.z).length()
		if not _ordinary(enemy):
			if dist_xz <= 3.6 + TOLERANCE:
				var boss_center := _body_center(enemy)
				_apply_hit(tick, weapon, enemy, "body", Encounters.BARREL_BLAST_DAMAGE, boss_center, center, center.direction_to(boss_center), false, encounters, events)
				if enemy["state"] in ["charge", "chest_charge", "stride_three", "open_chest"]:
					enemy["state_end"] = int(enemy["state_end"]) + 24
					encounters._update_pose(enemy, tick)
			continue
		if dist_xz > blast_r + TOLERANCE:
			continue
		if enemy["kind"] == "B":
			_apply_hit(tick, weapon, enemy, "balloon", Encounters.BARREL_BLAST_DAMAGE, enemy["weak_center"], center, center.direction_to(enemy["weak_center"]), true, encounters, events)
			continue
		var had_save: bool = int(enemy["impact_tick"]) >= tick and int(enemy["impact_tick"]) - tick <= Encounters.SAVE_WINDOW_TICKS
		var save_theta: float = enemy["attack_theta"]
		var was_charging: bool = enemy["state"] in ["charge", "shield_lift", "mortar_charge", "bugle", "jump"]
		enemy["r"] = minf(Encounters.FAR_RADIUS, float(enemy["r"]) + Encounters.BARREL_KNOCKBACK)
		enemy["y"] = 0.0
		var hit_center := _body_center(enemy)
		var dir_out := center.direction_to(hit_center) if center.distance_squared_to(hit_center) > TOLERANCE * TOLERANCE else Vector3.FORWARD
		_apply_hit(tick, weapon, enemy, "body", Encounters.BARREL_BLAST_DAMAGE, hit_center, center, dir_out, false, encounters, events)
		if enemy["alive"]:
			encounters.reset_wall_strikes(enemy)
			if was_charging:
				encounters._enter(enemy, "compress" if enemy["kind"] == "S" else "walk", tick, Encounters.SPRING_PRESS_TICKS if enemy["kind"] == "S" else -1)
				if had_save:
					events.append({"kind": "save", "tick": tick, "theta": save_theta, "enemy": enemy})
			enemy["stun_until"] = maxi(int(enemy["stun_until"]), tick + Encounters.BARREL_STUN_TICKS)
			enemy["bell_stun_until"] = maxi(int(enemy["bell_stun_until"]), tick + Encounters.BARREL_STUN_TICKS)
			encounters._update_pose(enemy, tick)

func _nose_hit(tick: int, projectile: Dictionary, contact: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> bool:
	var enemy: Dictionary = contact.enemy
	var point: Vector3 = contact.position
	var origin: Vector3 = projectile.start
	var direction: Vector3 = projectile.direction
	var level: int = projectile.level
	var damage: int = NOSE_DAMAGE[level]
	if not _ordinary(enemy):
		if contact.weak:
			_apply_hit(tick, NOSE, enemy, contact.part, maxi(1, damage), point, origin, direction, true, encounters, events)
		elif contact.part == "boss_eye" or (contact.part in ["body", "boss_arm"] and enemy["state"] in BOSS_CHARGE_STATES):
			var extended: int = encounters.apply_boss_nose_hit(enemy, level, tick)
			if extended > 0:
				_score_enemy(enemy, false)
				var ext_event := _event("boss_nose_extend", tick, NOSE, enemy, contact.part, point, origin, direction, false)
				ext_event["extended_ticks"] = extended
				ext_event["sidestep_slowed"] = true
				events.append(ext_event)
		return false
	if contact.weak and ((enemy["kind"] == "B" and contact.part == "balloon") or (enemy["kind"] == "W" and enemy["state"] == "bugle" and contact.part == "horn")):
		_apply_hit(tick, NOSE, enemy, contact.part, maxi(1, damage), point, origin, direction, true, encounters, events)
		return false
	if not bool(projectile.get("jump", false)) and enemy["kind"] != "B":
		var anchor := _valid_booger_anchor(tick, encounters)
		if not anchor.is_empty() and anchor["id"] != enemy["id"]:
			var root_a := _enemy_root(anchor)
			var root_b := _enemy_root(enemy)
			var snap_range: float = float(BOOGER_SNAP_RANGES[level])
			if Vector2(root_a.x - root_b.x, root_a.z - root_b.z).length() <= snap_range + TOLERANCE:
				var from_a := _body_center(anchor)
				var from_b := _body_center(enemy)
				_clear_booger_anchor(encounters)
				var mid_r := clampf((float(anchor["r"]) + float(enemy["r"])) * 0.5, Encounters.WALL_RADIUS + 0.35, Encounters.FAR_RADIUS)
				var mid_theta := clampf((float(anchor["theta"]) + float(enemy["theta"])) * 0.5, -57.5, 57.5)
				var side_a := -1.0 if float(anchor["theta"]) <= float(enemy["theta"]) else 1.0
				anchor["r"] = mid_r
				anchor["theta"] = clampf(mid_theta + side_a * 2.5, -59.5, 59.5)
				anchor["y"] = 0.0
				enemy["r"] = mid_r
				enemy["theta"] = clampf(mid_theta - side_a * 2.5, -59.5, 59.5)
				enemy["y"] = 0.0
				var mid_pos := Encounters.world_point(mid_r, mid_theta, 1.05)
				for victim: Dictionary in [anchor, enemy]:
					var had_save: bool = int(victim["impact_tick"]) >= tick and int(victim["impact_tick"]) - tick <= Encounters.SAVE_WINDOW_TICKS
					var save_theta: float = victim["attack_theta"]
					var was_charging: bool = victim["state"] in ["charge", "shield_lift", "mortar_charge", "bugle", "jump"]
					var v_center := _body_center(victim)
					var slam_dir := mid_pos.direction_to(v_center) if mid_pos.distance_squared_to(v_center) > TOLERANCE * TOLERANCE else Vector3.FORWARD
					_apply_hit(tick, NOSE, victim, "body", BOOGER_SNAP_DAMAGE, v_center, mid_pos, slam_dir, false, encounters, events)
					if victim["alive"]:
						encounters.reset_wall_strikes(victim)
						if was_charging:
							encounters._enter(victim, "compress" if victim["kind"] == "S" else "walk", tick, Encounters.SPRING_PRESS_TICKS if victim["kind"] == "S" else -1)
							if had_save:
								events.append({"kind": "save", "tick": tick, "theta": save_theta, "enemy": victim})
						victim["stun_until"] = maxi(int(victim["stun_until"]), tick + BOOGER_SNAP_STUN_TICKS)
						victim["bell_stun_until"] = maxi(int(victim["bell_stun_until"]), tick + BOOGER_SNAP_STUN_TICKS)
						victim["sticky_until"] = maxi(int(victim["sticky_until"]), tick + 60)
						victim["sticky_recovery"] = 60
						encounters._update_pose(victim, tick)
				add_score(25)
				events.append({
					"kind": "booger_snap",
					"tick": tick,
					"slot": NOSE,
					"position": mid_pos,
					"from_a": from_a,
					"from_b": from_b,
					"enemy_a": anchor,
					"enemy_b": enemy,
					"source": "player",
					"weak": true,
				})
				for b_idx in range(encounters.barrels.size()):
					var barrel: Dictionary = encounters.barrels[b_idx]
					if bool(barrel.get("alive", false)):
						var bp: Vector3 = barrel["position"]
						if Vector2(bp.x - mid_pos.x, bp.z - mid_pos.z).length() <= 2.2 + TOLERANCE:
							_detonate_barrel(tick, NOSE, b_idx, encounters, events)
				return false
	var can_glue: bool = encounters.can_glue(enemy, tick)
	if contact.weak:
		_apply_hit(tick, NOSE, enemy, contact.part, maxi(1, damage), point, origin, direction, true, encounters, events)
		if enemy.alive and not bool(projectile.get("jump", false)) and enemy["kind"] != "B":
			_set_booger_anchor(enemy, tick, encounters)
		return can_glue if not enemy.alive else false
	if contact.part != "shield" and damage > 0:
		_apply_hit(tick, NOSE, enemy, "body", damage, point, origin, direction, false, encounters, events)
	if enemy.alive and not bool(projectile.get("jump", false)) and enemy["kind"] != "B":
		_set_booger_anchor(enemy, tick, encounters)
	if not enemy.alive or not can_glue:
		return can_glue
	var duration := 75 if projectile.jump else (60 if level == 0 else 90)
	if "stumble" in _talents:
		duration = roundi(float(duration) * 1.3)
	enemy["sticky_until"] = tick + duration
	enemy["sticky_recovery"] = 60
	enemy["sticky_slow_duration"] = 120 if level > 0 else 0
	_score_enemy(enemy, false)
	events.append(_event("sticky", tick, NOSE, enemy, "body", point, origin, direction))
	return true

func _jump(tick: int, first: Dictionary, point: Vector3, encounters: Encounters, events: Array[Dictionary], nose_level: int = 2) -> void:
	var first_center := _body_center(first)
	var target := Vector3.ZERO
	var nearest := INF
	for enemy: Dictionary in encounters.enemies:
		if enemy["id"] == first["id"] or not encounters.can_glue(enemy, tick):
			continue
		var center := _body_center(enemy)
		var distance := first_center.distance_squared_to(center)
		if distance > NOSE_JUMP_RADIUS * NOSE_JUMP_RADIUS + TOLERANCE or distance >= nearest - TOLERANCE:
			continue
		var contact := _first_contact(point, center, 0.0, encounters.enemies, first["id"])
		if contact.is_empty() or contact["enemy"].is_empty() or contact["enemy"]["id"] != enemy["id"]:
			continue
		nearest = distance
		target = center
	if nearest < INF:
		_fire_projectile(tick, NOSE, nose_level, point, point.direction_to(target), point.distance_to(target) + 0.1, first["id"], encounters.enemies, events)

func _explode(tick: int, projectile: Dictionary, contact: Dictionary, encounters: Encounters, events: Array[Dictionary], place_barricade_flag: bool = true) -> void:
	var point: Vector3 = contact["position"]
	var origin: Vector3 = projectile["start"]
	var direction: Vector3 = projectile["direction"]
	var level: int = projectile.level
	var golden: bool = bool(projectile.get("golden", false))
	var katamari_count: int = int(projectile.get("katamari_count", 0))
	var damage: int = BOMB_DAMAGE[level] + 2 * katamari_count
	var radius: float = BLAST_RADII[level] + (0.6 if golden else 0.0) + minf(1.5, 0.5 * float(katamari_count))
	var target: Dictionary = contact.enemy
	if place_barricade_flag:
		if not target.is_empty() and _ordinary(target) and target["kind"] != "B":
			encounters.place_barricade(projectile.id, _enemy_root(target), BARRICADE_RADII[level], BARRICADE_DURATIONS[level], tick)
		elif contact.part == "ground":
			encounters.place_barricade(projectile.id, point, BARRICADE_RADII[level], BARRICADE_DURATIONS[level], tick)
	var blast := _event("blast", tick, BOMB, contact["enemy"], contact["part"], point, origin, direction)
	blast["radius"] = radius
	blast["golden"] = golden
	blast["katamari_count"] = katamari_count
	events.append(blast)
	var goo_origins: Array[Dictionary] = []
	var same_blast_glue_eligible := {}
	for enemy: Dictionary in encounters.enemies:
		if not enemy["alive"] or enemy["state"] == "falling":
			continue
		if contact["weak"] and enemy["id"] == contact["enemy"]["id"]:
			_apply_hit(tick, BOMB, enemy, contact["part"], damage, point, origin, direction, true, encounters, events)
			continue
		var center := _body_center(enemy)
		var dist_target := Vector3(center.x, point.y, center.z) if not _ordinary(enemy) else center
		if dist_target.distance_squared_to(point) > radius * radius + TOLERANCE or _wall_entry(point, center, TOLERANCE) <= 1.0:
			continue
		var blast_direction := point.direction_to(center)
		var was_sticky: bool = _ordinary(enemy) and enemy["sticky_until"] > tick
		var blast_damage := damage + ((2 + _sticky_vuln_bonus()) if was_sticky else 0)
		var eligible_before_blast: bool = _ordinary(enemy) and not was_sticky and encounters.can_glue(enemy, tick)
		var hit_result := _apply_hit(tick, BOMB, enemy, "body", blast_damage, center, point, blast_direction, false, encounters, events)
		if was_sticky:
			goo_origins.append({"enemy": enemy, "center": center})
		if hit_result == "hit" and _ordinary(enemy):
			if eligible_before_blast:
				same_blast_glue_eligible[enemy["id"]] = true
			encounters.bomb_recovery(enemy, tick)
			var reaction := _event("blast_recovery", tick, BOMB, enemy, "body", center, point, blast_direction)
			reaction["broke_sticky"] = was_sticky
			events.append(reaction)
	var goo_radius := _goo_blast_radius()
	for goo_origin: Dictionary in goo_origins:
		var origin_enemy: Dictionary = goo_origin["enemy"]
		var origin_center: Vector3 = goo_origin["center"]
		add_score(15)
		var secondary_count := 0
		for other: Dictionary in encounters.enemies:
			if not other["alive"] or not _ordinary(other) or other["id"] == origin_enemy["id"]:
				continue
			var can_secondary_glue: bool = encounters.can_glue(other, tick)
			var from_same_blast := false
			if not can_secondary_glue and same_blast_glue_eligible.has(other["id"]):
				if other["hp"] > 0 and other["sticky_recovery"] == 0 and other["blast_until"] == tick + 18 and encounters._glue_state(other["state"]) and not encounters._controlled(other, tick):
					can_secondary_glue = true
					from_same_blast = true
			if not can_secondary_glue:
				continue
			var other_center := _body_center(other)
			if other_center.distance_squared_to(origin_center) > goo_radius * goo_radius + TOLERANCE or _wall_entry(origin_center, other_center, TOLERANCE) <= 1.0:
				continue
			if from_same_blast:
				other["blast_until"] = -1
			other["sticky_until"] = tick + 60
			other["sticky_recovery"] = 60
			other["sticky_slow_duration"] = 0
			_score_enemy(other, false)
			events.append(_event("sticky", tick, BOMB, other, "body", other_center, origin_center, origin_center.direction_to(other_center)))
			secondary_count += 1
		events.append({
			"kind": "goo_blast",
			"tick": tick,
			"slot": BOMB,
			"position": origin_center,
			"radius": goo_radius,
			"enemy": origin_enemy,
			"secondary_count": secondary_count,
			"source": "player",
		})
	for b_idx in range(encounters.barrels.size()):
		var barrel: Dictionary = encounters.barrels[b_idx]
		if bool(barrel.get("alive", false)):
			var bp: Vector3 = barrel["position"]
			if Vector2(bp.x - point.x, bp.z - point.z).length() <= radius + TOLERANCE:
				_detonate_barrel(tick, BOMB, b_idx, encounters, events)
	if has_tactic(CORN_SHRAPNEL):
		_fire_corn_shrapnel(tick, point, encounters, events)

func _fire_corn_shrapnel(tick: int, point: Vector3, encounters: Encounters, events: Array[Dictionary]) -> void:
	var hit_count := 0
	for enemy: Dictionary in encounters.enemies:
		if not enemy["alive"] or enemy["state"] == "falling" or not _ordinary(enemy):
			continue
		var root := _enemy_root(enemy)
		var dist_xz := Vector2(root.x - point.x, root.z - point.z).length()
		if enemy["kind"] == "B":
			if dist_xz <= CORN_SHRAPNEL_BALLOON_RADIUS + TOLERANCE:
				if _apply_hit(tick, BOMB, enemy, "balloon", CORN_SHRAPNEL_DAMAGE, enemy["weak_center"], point, point.direction_to(enemy["weak_center"]), true, encounters, events) != "miss":
					hit_count += 1
			continue
		if dist_xz > CORN_SHRAPNEL_RADIUS + TOLERANCE or _wall_entry(point + Vector3.UP * 0.25, _body_center(enemy), TOLERANCE) <= 1.0:
			continue
		var center := _body_center(enemy)
		var k_dir := point.direction_to(center) if point.distance_squared_to(center) > TOLERANCE * TOLERANCE else Vector3.FORWARD
		if _apply_hit(tick, BOMB, enemy, "body", CORN_SHRAPNEL_DAMAGE, center, point, k_dir, false, encounters, events) != "miss":
			hit_count += 1
	for bell_i in range(encounters.bells.size()):
		var bell: Dictionary = encounters.bells[bell_i]
		var bell_pos: Vector3 = bell["position"]
		if Vector2(bell_pos.x - point.x, bell_pos.z - point.z).length() <= CORN_SHRAPNEL_RADIUS + TOLERANCE:
			var ring_ev := encounters.ring_bell(bell_i, tick)
			if not ring_ev.is_empty():
				events.append(ring_ev)
	for b_idx in range(encounters.barrels.size()):
		var barrel: Dictionary = encounters.barrels[b_idx]
		if bool(barrel.get("alive", false)):
			var bp: Vector3 = barrel["position"]
			if Vector2(bp.x - point.x, bp.z - point.z).length() <= CORN_SHRAPNEL_RADIUS + TOLERANCE:
				_detonate_barrel(tick, BOMB, b_idx, encounters, events)
	events.append({
		"kind": "corn_shrapnel",
		"tick": tick,
		"slot": BOMB,
		"position": point,
		"radius": CORN_SHRAPNEL_RADIUS,
		"affected_count": hit_count,
		"source": "player",
	})

func bomb_preview(origin: Vector3, direction: Vector3, encounters: Encounters) -> Dictionary:
	var barricade_radius: float = BARRICADE_RADII[_levels[BOMB]]
	if direction.length_squared() <= TOLERANCE * TOLERANCE:
		return {"valid": false, "position": Vector3.ZERO, "end_position": Vector3.ZERO, "radius": barricade_radius, "part": ""}
	var dir := direction.normalized()
	var radius := BOMB_RADIUS
	var bomb_lift := BOMB_LIFT_PER_TICK
	var preview_tick := maxi(0, encounters._last_tick)
	var aim_end := origin + dir * (Encounters.FAR_RADIUS + 1.0)
	var aimed := _first_contact(origin, aim_end, radius, encounters.enemies, "", encounters.enemy_projectiles, encounters.bells, preview_tick, false, encounters.barrels)
	if not aimed.is_empty():
		var flight_ticks := origin.distance_to(aimed.center) / MOVEMENT_PER_TICK
		bomb_lift = 0.5 * BOMB_GRAVITY_PER_TICK * flight_ticks
	var position := origin
	var traveled := 0.0
	for step_index in range(1, 240):
		var travel := dir * MOVEMENT_PER_TICK
		travel.y += bomb_lift - BOMB_GRAVITY_PER_TICK * (float(step_index) - 0.5)
		var step_dir := travel.normalized()
		var distance := minf(travel.length(), RANGE - traveled)
		var end := position + step_dir * distance
		var contact := _first_contact(position, end, radius, encounters.enemies, "", encounters.enemy_projectiles, encounters.bells, preview_tick, false, encounters.barrels)
		if not contact.is_empty():
			var part: String = contact["part"]
			var target: Dictionary = contact["enemy"]
			var ground_point := Vector3(contact["position"].x, 0.0, contact["position"].z)
			var end_point := ground_point
			var valid := false
			if not target.is_empty() and not _ordinary(target) and not bool(contact.get("weak", false)):
				ground_point = Encounters.world_point(clampf(float(target["r"]) - 0.4, Encounters.WALL_RADIUS, Encounters.FAR_RADIUS), float(target["theta"]), 0.0)
				end_point = ground_point
				valid = encounters.can_place_barricade(ground_point)
			elif not target.is_empty() and _ordinary(target) and target["kind"] != "B":
				ground_point = _enemy_root(target)
				ground_point.y = 0.0
				valid = encounters.can_place_barricade(ground_point)
			elif part == "ground":
				valid = encounters.can_place_barricade(ground_point)
			if valid and not (not target.is_empty() and not _ordinary(target)) and not bool(contact.get("weak", false)) and not (part == "shield" and (target.is_empty() or int(target.get("sticky_until", -1)) <= preview_tick)):
				var start_r := clampf(Vector2(ground_point.x, ground_point.z).length(), Encounters.WALL_RADIUS, Encounters.FAR_RADIUS)
				var theta := rad_to_deg(atan2(ground_point.x, -ground_point.z))
				var roll_end_r := minf(Encounters.FAR_RADIUS, start_r + float(ROLLING_BOMB_DISTANCES[_levels[BOMB]]))
				end_point = Encounters.world_point(roll_end_r, theta, 0.0)
			return {"valid": valid, "position": ground_point, "end_position": end_point, "radius": barricade_radius, "part": part}
		position = end
		traveled += distance
		if traveled + TOLERANCE >= RANGE:
			break
	return {"valid": false, "position": Vector3.ZERO, "end_position": Vector3.ZERO, "radius": barricade_radius, "part": ""}

func _step_merc(tick: int, encounters: Encounters, events: Array[Dictionary]) -> void:
	if merc_side == 0:
		return
	if _merc_ready == -1:
		_merc_ready = tick + 30
	if tick < _merc_ready:
		return
	var origin := Encounters.world_point(3.2, 38 * merc_side, 1.8)
	var target: Dictionary = {}
	var impact := Vector3.ZERO
	var best_sticky := false
	var nearest := INF
	for enemy: Dictionary in encounters.enemies:
		var radial: float = enemy["r"]
		if not enemy["alive"] or enemy["state"] == "falling" or not _ordinary(enemy) or float(enemy["theta"]) * merc_side < 20.0 or radial > 12.0:
			continue
		var is_sticky: bool = int(enemy["sticky_until"]) > tick
		if not target.is_empty():
			if best_sticky and not is_sticky:
				continue
			if is_sticky == best_sticky and radial >= nearest - TOLERANCE:
				continue
		var root := _enemy_root(enemy)
		var angle := deg_to_rad(float(enemy["theta"]))
		var right := Vector3(cos(angle), 0, sin(angle))
		var forward := Vector3(-sin(angle), 0, cos(angle))
		var aim_points: Array = MERC_AIM
		if enemy["kind"] == "B":
			aim_points = [Vector3(0.0, 0.24, 0.15)]
		elif enemy["kind"] == "C":
			aim_points = [Vector3(0.0, 1.05, 0.25)]
		for local: Vector3 in aim_points:
			var point := root + right * local.x + Vector3.UP * local.y + forward * local.z
			if not _merc_clear(origin, point, enemy, encounters.enemies):
				continue
			best_sticky = is_sticky
			nearest = radial
			target = enemy
			impact = point
			break
	if not target.is_empty():
		_merc_ready = tick + 60
		var direction := origin.direction_to(impact)
		events.append(_event("merc_fire", tick, MERC, target, "body", impact, origin, direction))
		_apply_hit(tick, MERC, target, "body", 1, impact, origin, direction, false, encounters, events)

func _merc_clear(origin: Vector3, point: Vector3, target: Dictionary, enemies: Array) -> bool:
	if _wall_entry(origin, point) <= 1.0:
		return false
	for enemy: Dictionary in enemies:
		if not enemy["alive"]:
			continue
		if _shield_hit(origin, point, 0.0, enemy) <= 1.0:
			return false
		if enemy["id"] != target["id"] and minf(_body_hit(origin, point, 0.0, enemy), _weak_hit(origin, point, 0.0, enemy)) <= 1.0:
			return false
	return true

func _apply_hit(tick: int, weapon: int, enemy: Dictionary, part: String, damage: int, point: Vector3, origin: Vector3, direction: Vector3, weak: bool, encounters: Encounters, events: Array[Dictionary]) -> String:
	var impact_tick: int = enemy["impact_tick"]
	var attack_theta: float = enemy["attack_theta"]
	var was_bugling: bool = enemy["kind"] == "W" and enemy["state"] == "bugle" and weak and part == "horn"
	var result: String = encounters.hit(enemy, part, damage, tick)
	if result == "miss":
		return result
	_score_enemy(enemy, result == "kill")
	events.append(_event(result, tick, weapon, enemy, part, point, origin, direction, weak))
	if was_bugling and result == "kill" and weapon != MERC:
		add_score(20)
		for index in range(encounters.pending_events.size() - 1, -1, -1):
			var pending: Dictionary = encounters.pending_events[index]
			if pending.get("kind") == "bugler_backlash" and pending.get("enemy", {}).get("id", "") == enemy["id"]:
				events.append(pending)
				encounters.pending_events.remove_at(index)
				break
	if result in ["interrupt", "detach", "kill", "pop"] and impact_tick >= tick and impact_tick - tick <= Encounters.SAVE_WINDOW_TICKS:
		events.append({"kind": "save", "tick": tick, "theta": attack_theta, "enemy": enemy})
	if weapon != MERC:
		if result == "kill" and _ordinary(enemy):
			_record_ordinary_kill_milestone(enemy)
		elif result == "detach" and enemy["kind"] == "mini" and part == "elbow":
			milestones["mini_disarmed"] = true
	return result

func _record_ordinary_kill_milestone(enemy: Dictionary) -> void:
	if not _ordinary(enemy):
		return
	if enemy["theta"] <= -20.0:
		milestones["left_kill"] = true
	elif enemy["theta"] >= 20.0:
		milestones["right_kill"] = true

func _score_enemy(enemy: Dictionary, kill: bool) -> void:
	if not enemy["scored_hit"]:
		enemy["scored_hit"] = true
		add_score(10)
	if kill and not enemy["scored_kill"]:
		enemy["scored_kill"] = true
		add_score(10)

func _event(kind: String, tick: int, weapon: int, enemy: Dictionary, part: String, point: Vector3, origin: Vector3, direction: Vector3, weak: bool = false) -> Dictionary:
	return {
		"kind": kind, "tick": tick, "slot": weapon, "enemy": enemy, "part": part, "position": point,
		"origin": origin, "direction": direction, "weak": weak, "source": "merc" if weapon == MERC else "player",
	}

func _ordinary(enemy: Dictionary) -> bool:
	return enemy["kind"] in ["D", "S", "H", "B", "C", "W"]

func ready(tick: int) -> bool:
	if not _cycle.is_empty() and tick < _cycle["release"]:
		return false
	return tick >= _ready[requested_slot]

func cooldown_progress(tick: int, weapon_slot: int = slot) -> float:
	if _ready[weapon_slot] == 0:
		return 1.0
	return clampf(1.0 - float(_ready[weapon_slot] - tick) / float(_cooldowns[weapon_slot]), 0.0, 1.0)

func title(weapon_slot: int = slot) -> String:
	if _levels[weapon_slot] == 0:
		return BASE_NAMES[weapon_slot]
	return FIRST_CARDS[weapon_slot] if _levels[weapon_slot] == 1 else SECOND_CARDS[weapon_slot]

func _better_contact(time: float, priority: int, best_time: float, best_priority: int) -> bool:
	if time > 1.0:
		return false
	if best_time > 1.0:
		return true
	if time < best_time - TOLERANCE:
		return true
	return absf(time - best_time) <= TOLERANCE and priority < best_priority

func _first_contact(start: Vector3, end: Vector3, radius: float, enemies: Array, ignored: String, enemy_projectiles: Array = [], bells: Array = [], tick: int = 0, include_boss_nose_parts: bool = false, barrels: Array = []) -> Dictionary:
	var wall_time := _wall_sweep(start, end, minf(radius, 0.040))
	var ground_time := NO_CONTACT
	if start.y <= radius:
		ground_time = 0.0
	elif end.y <= radius:
		ground_time = (start.y - radius) / (start.y - end.y)
	var earliest := NO_CONTACT
	var best_priority := 99
	var target: Dictionary = {}
	var enemy_projectile: Dictionary = {}
	var part := ""
	var weak := false
	var bell_index := -1
	var bell_center := Vector3.ZERO
	var bell_radius := 0.0
	var barrel_index := -1
	var barrel_center := Vector3.ZERO
	var barrel_radius := 0.0
	if _better_contact(wall_time, 3, earliest, best_priority):
		earliest = wall_time
		best_priority = 3
		part = "wall"
	if _better_contact(ground_time, 6, earliest, best_priority):
		earliest = ground_time
		best_priority = 6
		part = "ground"
	for proj: Dictionary in enemy_projectiles:
		if not proj.get("alive", false):
			continue
		var proj_time := _sphere_hit(start, end, radius, proj["position"], float(proj["radius"]))
		if _better_contact(proj_time, 0, earliest, best_priority):
			earliest = proj_time
			best_priority = 0
			enemy_projectile = proj
			target = {}
			part = "enemy_projectile"
			weak = false
			bell_index = -1
			barrel_index = -1
	for index in range(bells.size()):
		var bell: Dictionary = bells[index]
		if int(bell.get("ready_tick", 0)) > tick:
			continue
		var b_center: Vector3 = bell["position"]
		var b_radius: float = float(bell["radius"])
		var bell_time := _sphere_hit(start, end, radius, b_center, b_radius)
		if _better_contact(bell_time, 2, earliest, best_priority):
			earliest = bell_time
			best_priority = 2
			enemy_projectile = {}
			target = {}
			part = "bell"
			weak = false
			bell_index = int(bell.get("index", index))
			bell_center = b_center
			bell_radius = b_radius
			barrel_index = -1
	for index in range(barrels.size()):
		var barrel: Dictionary = barrels[index]
		if not bool(barrel.get("alive", false)):
			continue
		var br_center: Vector3 = barrel["position"]
		var br_radius: float = float(barrel["radius"])
		var barrel_time := _sphere_hit(start, end, radius, br_center, br_radius)
		if _better_contact(barrel_time, 2, earliest, best_priority):
			earliest = barrel_time
			best_priority = 2
			enemy_projectile = {}
			target = {}
			part = "barrel"
			weak = false
			bell_index = -1
			barrel_index = index
			barrel_center = br_center
			barrel_radius = br_radius
	for enemy: Dictionary in enemies:
		if not enemy["alive"] or enemy["id"] == ignored or enemy["state"] == "falling":
			continue
		var weak_time := _weak_hit(start, end, radius, enemy)
		if _better_contact(weak_time, 1, earliest, best_priority):
			earliest = weak_time
			best_priority = 1
			enemy_projectile = {}
			target = enemy
			part = enemy["weak"]
			weak = true
			bell_index = -1
		var shield_time := _shield_hit(start, end, radius, enemy)
		if _better_contact(shield_time, 4, earliest, best_priority):
			earliest = shield_time
			best_priority = 4
			enemy_projectile = {}
			target = enemy
			part = "shield"
			weak = false
			bell_index = -1
		if include_boss_nose_parts and not _ordinary(enemy):
			var eye_time := _sphere_hit(start, end, radius, _boss_eye_center(enemy), BOSS_EYE_RADIUS)
			if _better_contact(eye_time, 5, earliest, best_priority):
				earliest = eye_time
				best_priority = 5
				enemy_projectile = {}
				target = enemy
				part = "boss_eye"
				weak = false
				bell_index = -1
			if enemy["state"] in ["prep", "charge"]:
				var arm_center := _boss_arm_center(enemy)
				if arm_center != Vector3.ZERO:
					var arm_time := _sphere_hit(start, end, radius, arm_center, BOSS_ARM_RADIUS)
					if _better_contact(arm_time, 5, earliest, best_priority):
						earliest = arm_time
						best_priority = 5
						enemy_projectile = {}
						target = enemy
						part = "boss_arm"
						weak = false
						bell_index = -1
		var body_time := _body_hit(start, end, radius, enemy)
		if _better_contact(body_time, 5, earliest, best_priority):
			earliest = body_time
			best_priority = 5
			enemy_projectile = {}
			target = enemy
			part = "body"
			weak = false
			bell_index = -1
	if earliest > 1.0:
		return {}
	var center := start.lerp(end, earliest)
	var position := center
	if part == "enemy_projectile":
		var proj_center: Vector3 = enemy_projectile["position"]
		position = proj_center + (center - proj_center).limit_length(float(enemy_projectile["radius"]))
	elif part == "wall":
		position = _wall_nearest(center)
	elif part == "ground":
		position.y = 0.0
	elif part == "bell":
		position = bell_center + (center - bell_center).limit_length(bell_radius)
	elif part == "barrel":
		position = barrel_center + (center - barrel_center).limit_length(barrel_radius)
	elif part == "boss_eye":
		var eye_center := _boss_eye_center(target)
		position = eye_center + (center - eye_center).limit_length(BOSS_EYE_RADIUS)
	elif part == "boss_arm":
		var arm_center := _boss_arm_center(target)
		position = arm_center + (center - arm_center).limit_length(BOSS_ARM_RADIUS)
	elif part == "body":
		position = _cylinder_nearest(center, _hit_body_center(target), _hit_body_radius(target), _hit_body_half_height(target))
	elif part == "shield":
		var local := _shield_local(center, target)
		position = _shield_world(_box_nearest(local, Vector3(0.21, 0.275, 0.02)), target)
	elif weak:
		var weak_center: Vector3 = target["weak_center"]
		position = weak_center + (center - weak_center).limit_length(target["weak_radius"])
		if target.kind == "H" and not target.shielded:
			part = "body"
			weak = false
	var result := {"position": position, "center": center, "enemy": target, "enemy_projectile": enemy_projectile, "part": part, "weak": weak}
	if bell_index >= 0:
		result["bell_index"] = bell_index
	if barrel_index >= 0:
		result["barrel_index"] = barrel_index
	return result

func _boss_eye_center(enemy: Dictionary) -> Vector3:
	return Encounters.world_point(float(enemy["r"]) - 0.51, float(enemy["theta"]), float(enemy["y"]) + 2.68)

func _boss_arm_center(enemy: Dictionary) -> Vector3:
	var part: String = enemy.get("attack_part", "")
	var side := 0.0
	if enemy["kind"] == "mini" and part == "elbow" and bool(enemy.get("hammer", false)):
		side = 1.0
	elif enemy["kind"] == "king" and part == "left_shoulder" and bool(enemy.get("left_hammer", false)):
		side = -1.0
	elif enemy["kind"] == "king" and part == "right_shoulder" and bool(enemy.get("right_hammer", false)):
		side = 1.0
	else:
		return Vector3.ZERO
	var angle := deg_to_rad(float(enemy["theta"]))
	var tangent := Vector3(cos(angle), 0.0, sin(angle))
	return Encounters.world_point(float(enemy["r"]) - 0.35, float(enemy["theta"]), float(enemy["y"]) + 2.15) + tangent * (side * 0.72)

func _enemy_root(enemy: Dictionary) -> Vector3:
	return Encounters.world_point(enemy["r"], enemy["theta"], enemy["y"])

func _enemy_scale(enemy: Dictionary) -> float:
	if not bool(enemy.get("elite", false)):
		return 1.0
	return 1.3 if enemy["kind"] == "H" else 1.22

func _hit_body_center(enemy: Dictionary) -> Vector3:
	var root := _enemy_root(enemy)
	var scale := _enemy_scale(enemy)
	match enemy["kind"]:
		"B":
			root.y += 0.24 * scale
		"C":
			root.y += 0.85 * scale
		"S":
			root.y += (1.45 if enemy.get("state", "") == "jump" else 1.025) * scale
		_:
			root.y += (1.025 * scale) if _ordinary(enemy) else 1.60
	return root

func _hit_body_radius(enemy: Dictionary) -> float:
	var scale := _enemy_scale(enemy)
	if enemy["kind"] == "B":
		return 0.24 * scale
	if enemy["kind"] == "C":
		return 0.38 * scale
	return (0.30 * scale) if _ordinary(enemy) else 0.70

func _hit_body_half_height(enemy: Dictionary) -> float:
	var scale := _enemy_scale(enemy)
	if enemy["kind"] == "B":
		return 0.20 * scale
	if enemy["kind"] == "C":
		return 0.70 * scale
	if enemy["kind"] == "S" and enemy.get("state", "") == "jump":
		return 0.30 * scale
	return (0.825 * scale) if _ordinary(enemy) else 1.40

func _body_center(enemy: Dictionary) -> Vector3:
	var root := _enemy_root(enemy)
	match enemy["kind"]:
		"B":
			root.y += 0.24
		"C":
			root.y += 1.05
		_:
			root.y += 1.45 if _ordinary(enemy) else 2.075
	return root

func _body_radius(enemy: Dictionary) -> float:
	if enemy["kind"] == "B":
		return 0.24
	if enemy["kind"] == "C":
		return 0.38
	return 0.30 if _ordinary(enemy) else 0.70

func _body_half_height(enemy: Dictionary) -> float:
	if enemy["kind"] == "B":
		return 0.20
	if enemy["kind"] == "C":
		return 0.40
	return 0.30 if _ordinary(enemy) else 0.925

func _first_solid_barricade(start: Vector3, end: Vector3, radius: float, ground_contact: Dictionary, barricades: Array[Dictionary]) -> Dictionary:
	var earliest := NO_CONTACT
	var chosen: Dictionary = {}
	var hit_pos := Vector3.ZERO
	for pile: Dictionary in barricades:
		if pile.get("state", "solid") != "solid":
			continue
		var time := _barricade_hit(start, end, radius, pile)
		if time <= 1.0 and time < earliest - TOLERANCE:
			earliest = time
			chosen = pile
			var center := Vector3(pile["position"].x, BARRICADE_HIT_HEIGHT * 0.5, pile["position"].z)
			hit_pos = _cylinder_nearest(start.lerp(end, time), center, float(pile["radius"]), BARRICADE_HIT_HEIGHT * 0.5)
		elif earliest > 1.0 and not ground_contact.is_empty():
			var gp: Vector3 = ground_contact["position"]
			var dx := gp.x - float(pile["position"].x)
			var dz := gp.z - float(pile["position"].z)
			var pr: float = float(pile["radius"])
			if dx * dx + dz * dz <= pr * pr + TOLERANCE:
				earliest = 1.0
				chosen = pile
				hit_pos = gp
	if chosen.is_empty():
		return {}
	return {"pile": chosen, "position": hit_pos}

func _barricade_hit(start: Vector3, end: Vector3, radius: float, pile: Dictionary) -> float:
	var half_height := BARRICADE_HIT_HEIGHT * 0.5
	var center := Vector3(pile["position"].x, half_height, pile["position"].z)
	var relative := start - center
	var travel := end - start
	var pile_radius: float = float(pile["radius"])
	var cap := half_height + radius
	var interval := _clip_above(relative.y, travel.y, -cap, Vector2(0, 1))
	interval = _clip_above(-relative.y, -travel.y, -cap, interval)
	if interval.x > interval.y:
		return NO_CONTACT
	var radial_interval := _circle_interval(Vector2(relative.x, relative.z), Vector2(travel.x, travel.z), pile_radius + radius)
	interval = Vector2(maxf(interval.x, radial_interval.x), minf(interval.y, radial_interval.y))
	if interval.x > interval.y:
		return NO_CONTACT
	if radius == 0.0:
		return interval.x
	return _rounded_entry(start, end, radius, interval, _cylinder_nearest.bind(center, pile_radius, half_height))

func _body_hit(start: Vector3, end: Vector3, radius: float, enemy: Dictionary) -> float:
	var center := _hit_body_center(enemy)
	var relative := start - center
	var travel := end - start
	var height := _hit_body_half_height(enemy)
	var body_radius := _hit_body_radius(enemy)
	var cap := height + radius
	var interval := _clip_above(relative.y, travel.y, -cap, Vector2(0, 1))
	interval = _clip_above(-relative.y, -travel.y, -cap, interval)
	if interval.x > interval.y:
		return NO_CONTACT
	var radial_interval := _circle_interval(Vector2(relative.x, relative.z), Vector2(travel.x, travel.z), body_radius + radius)
	interval = Vector2(maxf(interval.x, radial_interval.x), minf(interval.y, radial_interval.y))
	if interval.x > interval.y:
		return NO_CONTACT
	if radius == 0.0:
		return interval.x
	return _rounded_entry(start, end, radius, interval, _cylinder_nearest.bind(center, body_radius, height))

func _cylinder_nearest(point: Vector3, center: Vector3, radius: float, height: float) -> Vector3:
	var relative := point - center
	var horizontal := Vector2(relative.x, relative.z).limit_length(radius)
	return center + Vector3(horizontal.x, clampf(relative.y, -height, height), horizontal.y)

func _shield_hit(start: Vector3, end: Vector3, radius: float, enemy: Dictionary) -> float:
	if not enemy["shield_closed"]:
		return NO_CONTACT
	var first := _shield_local(start, enemy)
	var last := _shield_local(end, enemy)
	var extents := Vector3(0.21, 0.275, 0.02)
	var expanded := extents + Vector3.ONE * radius
	var delta := last - first
	var interval := Vector2(0, 1)
	for axis in range(3):
		interval = _clip_above(first[axis], delta[axis], -expanded[axis], interval)
		interval = _clip_above(-first[axis], -delta[axis], -expanded[axis], interval)
		if interval.x > interval.y:
			return NO_CONTACT
	if radius == 0.0:
		return interval.x
	return _rounded_entry(first, last, radius, interval, _box_nearest.bind(extents))

func _shield_local(point: Vector3, enemy: Dictionary) -> Vector3:
	var angle := deg_to_rad(float(enemy["theta"]))
	var right := Vector3(cos(angle), 0, sin(angle))
	var forward := Vector3(-sin(angle), 0, cos(angle))
	var offset := point - _enemy_root(enemy)
	return Vector3(offset.dot(right), offset.y - 1.48, offset.dot(forward) - 0.34)

func _shield_world(point: Vector3, enemy: Dictionary) -> Vector3:
	var angle := deg_to_rad(float(enemy["theta"]))
	var right := Vector3(cos(angle), 0, sin(angle))
	var forward := Vector3(-sin(angle), 0, cos(angle))
	return _enemy_root(enemy) + right * point.x + forward * (point.z + 0.34) + Vector3.UP * (point.y + 1.48)

func _box_nearest(point: Vector3, extents: Vector3) -> Vector3:
	return point.clamp(-extents, extents)

func _weak_hit(start: Vector3, end: Vector3, radius: float, enemy: Dictionary) -> float:
	if enemy["weak"] == "":
		return NO_CONTACT
	return _sphere_hit(start, end, radius, enemy["weak_center"], float(enemy["weak_radius"]))

func _sphere_hit(start: Vector3, end: Vector3, radius: float, center: Vector3, target_radius: float) -> float:
	var relative := start - center
	var combined := radius + target_radius
	var c := relative.length_squared() - combined * combined
	if c <= 0.0:
		return 0.0
	var travel := end - start
	var a := travel.length_squared()
	var b := relative.dot(travel)
	var determinant := b * b - a * c
	if a == 0.0 or b >= 0.0 or determinant < 0.0:
		return NO_CONTACT
	return (-b - sqrt(determinant)) / a

func _clip_above(origin: float, slope: float, minimum: float, interval: Vector2) -> Vector2:
	if slope > 0.0:
		return Vector2(maxf(interval.x, (minimum - origin) / slope), interval.y)
	if slope < 0.0:
		return Vector2(interval.x, minf(interval.y, (minimum - origin) / slope))
	if origin < minimum:
		return Vector2(2, -1)
	return interval

func _circle_interval(origin: Vector2, delta: Vector2, radius: float) -> Vector2:
	var a := delta.length_squared()
	var c := origin.length_squared() - radius * radius
	if a == 0.0:
		return Vector2(-INF, INF) if c <= 0.0 else Vector2(2, -1)
	var b := origin.dot(delta)
	var determinant := b * b - a * c
	if determinant < 0.0:
		return Vector2(2, -1)
	var root := sqrt(determinant)
	return Vector2((-b - root) / a, (-b + root) / a)

func _rounded_entry(start: Vector3, end: Vector3, radius: float, interval: Vector2, nearest: Callable) -> float:
	var minimum := (radius + TOLERANCE) * (radius + TOLERANCE)
	var point := start.lerp(end, interval.x)
	if point.distance_squared_to(nearest.call(point)) <= minimum:
		return interval.x
	var lower := interval.x
	var upper := interval.y
	for i in range(20):
		var first := lerpf(lower, upper, 1.0 / 3.0)
		var last := lerpf(lower, upper, 2.0 / 3.0)
		var a := start.lerp(end, first)
		var b := start.lerp(end, last)
		if a.distance_squared_to(nearest.call(a)) <= b.distance_squared_to(nearest.call(b)):
			upper = last
		else:
			lower = first
	var best := (lower + upper) * 0.5
	point = start.lerp(end, best)
	var last := start.lerp(end, interval.y)
	if last.distance_squared_to(nearest.call(last)) < point.distance_squared_to(nearest.call(point)):
		best = interval.y
		point = last
	if point.distance_squared_to(nearest.call(point)) > minimum:
		return NO_CONTACT
	lower = interval.x
	upper = best
	for i in range(20):
		var mid := (lower + upper) * 0.5
		point = start.lerp(end, mid)
		if point.distance_squared_to(nearest.call(point)) <= minimum:
			upper = mid
		else:
			lower = mid
	return upper

func _wall_entry(start: Vector3, end: Vector3, inset: float = 0.0) -> float:
	var delta := end - start
	var interval := _clip_above(start.y, delta.y, inset, Vector2(0, 1))
	var origin := Vector2(start.x, start.z)
	var travel := Vector2(delta.x, delta.z)
	var outer := _circle_interval(origin, travel, WALL_OUTER - inset)
	interval = Vector2(maxf(interval.x, outer.x), minf(interval.y, outer.y))
	if interval.x > interval.y:
		return NO_CONTACT
	var inner := _circle_interval(origin, travel, WALL_INNER + inset)
	var low_interval := _clip_above(-start.y, -delta.y, -Encounters.FRONT_WALL_HEIGHT + inset, interval)
	var time := _ring_entry(low_interval, inner)
	var high_interval := _clip_above(-start.y, -delta.y, -Encounters.BACK_WALL_HEIGHT + inset, interval)
	for halfplane: Vector2 in REAR_HALFPLANES:
		var side := _clip_above(origin.dot(halfplane), travel.dot(halfplane), inset, high_interval)
		time = minf(time, _ring_entry(side, inner))
	return time

func _ring_entry(interval: Vector2, inner: Vector2) -> float:
	if interval.x > interval.y:
		return NO_CONTACT
	var entry := inner.y if interval.x > inner.x and interval.x < inner.y else interval.x
	return entry if entry <= interval.y else NO_CONTACT

func _wall_sweep(start: Vector3, end: Vector3, radius: float) -> float:
	if radius == 0.0:
		return _wall_entry(start, end)
	var delta := end - start
	var length := delta.length()
	var interval := _clip_above(start.y, delta.y, -radius, Vector2(0, 1))
	interval = _clip_above(-start.y, -delta.y, -Encounters.BACK_WALL_HEIGHT - radius, interval)
	if interval.x > interval.y:
		return NO_CONTACT
	var travel := Vector2(delta.x, delta.z)
	var outer := _circle_interval(Vector2(start.x, start.z), travel, WALL_OUTER + radius)
	interval = Vector2(maxf(interval.x, outer.x), minf(interval.y, outer.y))
	if interval.x > interval.y:
		return NO_CONTACT
	var time := interval.x
	for i in range(96):
		var point := start + delta * time
		var excess := point.distance_to(_wall_nearest(point)) - radius
		if excess <= TOLERANCE:
			return time
		if length <= 0.0:
			return NO_CONTACT
		time += excess / length
		if time > interval.y:
			return NO_CONTACT
	return _rounded_entry(start, end, radius, Vector2(time, interval.y), _wall_nearest)

func _wall_nearest(point: Vector3) -> Vector3:
	var horizontal := Vector2(point.x, point.z)
	var radial := horizontal.normalized() * clampf(horizontal.length(), WALL_INNER, WALL_OUTER)
	if horizontal.is_zero_approx():
		radial = Vector2(0, WALL_INNER)
	if horizontal.dot(REAR_HALFPLANES[0]) >= 0 or horizontal.dot(REAR_HALFPLANES[1]) >= 0:
		return Vector3(radial.x, clampf(point.y, 0.0, Encounters.BACK_WALL_HEIGHT), radial.y)
	var low_wall := Vector3(radial.x, clampf(point.y, 0.0, Encounters.FRONT_WALL_HEIGHT), radial.y)
	var edge := Vector2(-WALL_SIDE.x, WALL_SIDE.y) if horizontal.x < 0 else WALL_SIDE
	var side := edge * clampf(horizontal.dot(edge), WALL_INNER, WALL_OUTER)
	var high_wall := Vector3(side.x, clampf(point.y, 0.0, Encounters.BACK_WALL_HEIGHT), side.y)
	return low_wall if point.distance_squared_to(low_wall) <= point.distance_squared_to(high_wall) else high_wall
