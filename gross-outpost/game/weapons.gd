extends RefCounted

const Encounters := preload("res://encounters.gd")

const MOUTH := 0
const NOSE := 1
const BOMB := 2
const MERC := 3
const CONTRACT := "守翼合約"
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
const SPIT_OFFSETS := [[3], [3, 9, 15], [3, 8, 13, 18, 23]]
const SPIT_RADII := [0.035, 0.05, 0.085]
const SPIT_DAMAGE := 4
const COOLDOWNS := [[18, 36, 36], [15, 12, 7], [78, 60, 45]]
const BOMB_DAMAGE := [3, 5, 7]
const BLAST_RADII := [1.6, 2.4, 3.2]
const BARRICADE_RADII := [1.35, 1.7, 2.0]
const BARRICADE_DURATIONS := [180, 240, 300]
const BOMB_LIFT_PER_TICK := 4.2 / 60.0
const BOMB_GRAVITY_PER_TICK := 72.0 / (60.0 * 60.0)
const MERC_AIM := [Vector3(-0.25, 1.60, 0.15), Vector3(0.25, 1.60, 0.15), Vector3(0, 1.45, 0.28)]

var score := 0
var slot := MOUTH
var requested_slot: int:
	get:
		return _pending_slot if _pending_slot >= 0 else slot
var projectiles: Array[Dictionary] = []
var milestones := {"left_kill": false, "right_kill": false, "mini_disarmed": false}
var merc_side := 0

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
	slot = MOUTH
	projectiles.clear()
	milestones = {"left_kill": false, "right_kill": false, "mini_disarmed": false}
	merc_side = 0
	_talents = talents.duplicate()
	_levels = [0, 0, 0]
	_ready = [0, 0, 0]
	_cooldowns = [0, 0, 0]
	_cycle.clear()
	_pending_slot = -1
	_first_route = -1
	_merc_ready = -1
	_next_projectile_id = 0

func switch_pending() -> bool:
	return _pending_slot >= 0


func request_switch() -> void:
	request_equip((requested_slot + 1) % 3)

func cards(threshold: int, level: int) -> Array[String]:
	if threshold == 100:
		return [FIRST_CARDS[0], FIRST_CARDS[1], FIRST_CARDS[2]]
	assert(threshold == 200 and _first_route != -1)
	var options: Array[String] = [SECOND_CARDS[_first_route]]
	for route in range(3):
		if route != _first_route:
			options.append(FIRST_CARDS[route])
	if level == 1:
		options.append(CONTRACT)
	return options

func select_card(card: String, side: int = 0) -> void:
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
	if not _cycle.is_empty() and tick == _cycle["release"]:
		_cycle.clear()
		if _pending_slot != -1:
			slot = _pending_slot
			_pending_slot = -1
	if fire and _cycle.is_empty() and tick >= _ready[slot]:
		var level := _levels[slot]
		var offsets: Array = SPIT_OFFSETS[level] if slot == MOUTH else [3]
		var cooldown: int = COOLDOWNS[slot][level]
		_ready[slot] = tick + cooldown
		_cooldowns[slot] = cooldown
		_cycle = {"tick": tick, "release": tick + mini(int(offsets.back()) + 6, cooldown), "level": level, "offsets": offsets}
		events.append({"kind": "prepare", "tick": tick, "slot": slot, "level": level, "offsets": offsets, "position": origin, "origin": origin, "direction": direction})
	if not _cycle.is_empty() and tick - int(_cycle["tick"]) in _cycle["offsets"]:
		_fire_projectile(tick, slot, _cycle["level"], origin, direction.normalized(), RANGE, "", encounters.enemies, events)
	_step_merc(tick, encounters, events)
	var index := 0
	while index < projectiles.size():
		var projectile := projectiles[index]
		if projectile["born"] == tick or _advance_projectile(tick, projectile, encounters, events):
			index += 1
		else:
			projectiles.remove_at(index)
	return events

func _fire_projectile(tick: int, weapon: int, level: int, origin: Vector3, direction: Vector3, limit: float, ignored: String, enemies: Array, events: Array[Dictionary]) -> void:
	var radius := 0.04
	var bomb_lift := BOMB_LIFT_PER_TICK
	if weapon == MOUTH:
		radius = SPIT_RADII[level]
	elif weapon == BOMB:
		radius = 0.06
		var aim_end := origin + direction * (Encounters.FAR_RADIUS + 1.0)
		var aimed := _first_contact(origin, aim_end, radius, enemies, ignored)
		if not aimed.is_empty():
			var flight_ticks := origin.distance_to(aimed.center) / MOVEMENT_PER_TICK
			bomb_lift = 0.5 * BOMB_GRAVITY_PER_TICK * flight_ticks
	var jump := weapon == NOSE and not ignored.is_empty()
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
	}
	_next_projectile_id += 1
	projectiles.append(projectile)
	events.append({
		"kind": "fire", "tick": tick, "id": projectile["id"], "slot": weapon, "level": level,
		"position": origin, "origin": origin, "direction": direction, "radius": radius, "jump": jump,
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
		var contact := _first_contact(start, end, projectile["radius"], encounters.enemies, projectile["ignored"])
		if contact.is_empty():
			break
		var point: Vector3 = contact["position"]
		var enemy: Dictionary = contact["enemy"]
		var part: String = contact["part"]
		var weapon: int = projectile["slot"]
		var impact := _event("impact", tick, weapon, enemy, part, point, projectile["start"], direction, contact["weak"])
		impact["id"] = projectile["id"]
		events.append(impact)
		if weapon == BOMB:
			_explode(tick, projectile, contact, encounters, events)
		elif weapon == NOSE and not enemy.is_empty():
			if _nose_hit(tick, projectile, contact, encounters, events) and projectile["level"] == 2 and not projectile["jump"]:
				_jump(tick, enemy, point, encounters, events)
		elif weapon == MOUTH and not enemy.is_empty() and part != "shield":
			var damage := SPIT_DAMAGE if _ordinary(enemy) else 1
			var result := _apply_hit(tick, MOUTH, enemy, part, damage, point, projectile["start"], direction, contact["weak"], encounters, events)
			if result == "hit" and not contact["weak"] and _ordinary(enemy):
				_spit_control(tick, enemy, point, projectile["start"], direction, encounters, events)
			if projectile["ignored"] == "" and ((result == "kill" and "pierce" in _talents) or (result == "detach" and "part_pierce" in _talents)):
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

func _nose_hit(tick: int, projectile: Dictionary, contact: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> bool:
	var enemy: Dictionary = contact.enemy
	var point: Vector3 = contact.position
	var origin: Vector3 = projectile.start
	var direction: Vector3 = projectile.direction
	var damage := maxi(2, int(projectile.level) + 1)
	if not _ordinary(enemy):
		if contact.weak:
			_apply_hit(tick, NOSE, enemy, contact.part, damage, point, origin, direction, true, encounters, events)
		return false
	var can_glue: bool = projectile.level > 0 and encounters.can_glue(enemy, tick)
	if contact.part != "shield":
		_apply_hit(tick, NOSE, enemy, "body", damage, point, origin, direction, false, encounters, events)
	if not enemy.alive or not can_glue:
		return can_glue
	enemy["sticky_until"] = tick + (60 if projectile.jump else 90)
	enemy["sticky_recovery"] = 60
	_score_enemy(enemy, false)
	events.append(_event("sticky", tick, NOSE, enemy, "body", point, origin, direction))
	return true

func _jump(tick: int, first: Dictionary, point: Vector3, encounters: Encounters, events: Array[Dictionary]) -> void:
	var first_center := _body_center(first)
	var target := Vector3.ZERO
	var nearest := INF
	for enemy: Dictionary in encounters.enemies:
		if enemy["id"] == first["id"] or not encounters.can_glue(enemy, tick):
			continue
		var center := _body_center(enemy)
		var distance := first_center.distance_squared_to(center)
		if distance > 6.25 + TOLERANCE or distance >= nearest - TOLERANCE:
			continue
		var contact := _first_contact(point, center, 0.0, encounters.enemies, first["id"])
		if contact.is_empty() or contact["enemy"].is_empty() or contact["enemy"]["id"] != enemy["id"]:
			continue
		nearest = distance
		target = center
	if nearest < INF:
		_fire_projectile(tick, NOSE, 2, point, point.direction_to(target), point.distance_to(target) + 0.1, first["id"], encounters.enemies, events)

func _explode(tick: int, projectile: Dictionary, contact: Dictionary, encounters: Encounters, events: Array[Dictionary]) -> void:
	var point: Vector3 = contact["position"]
	var origin: Vector3 = projectile["start"]
	var direction: Vector3 = projectile["direction"]
	var level: int = projectile.level
	var damage: int = BOMB_DAMAGE[level]
	var radius: float = BLAST_RADII[level]
	var target: Dictionary = contact.enemy
	if not target.is_empty() and _ordinary(target):
		encounters.place_barricade(projectile.id, _enemy_root(target), BARRICADE_RADII[level], BARRICADE_DURATIONS[level], tick)
	elif contact.part == "ground":
		encounters.place_barricade(projectile.id, point, BARRICADE_RADII[level], BARRICADE_DURATIONS[level], tick)
	var blast := _event("blast", tick, BOMB, contact["enemy"], contact["part"], point, origin, direction)
	blast["radius"] = radius
	events.append(blast)
	for enemy: Dictionary in encounters.enemies:
		if not enemy["alive"]:
			continue
		if contact["weak"] and enemy["id"] == contact["enemy"]["id"]:
			_apply_hit(tick, BOMB, enemy, contact["part"], damage, point, origin, direction, true, encounters, events)
			continue
		var center := _body_center(enemy)
		if center.distance_squared_to(point) > radius * radius + TOLERANCE or _wall_entry(point, center, TOLERANCE) <= 1.0:
			continue
		var blast_direction := point.direction_to(center)
		if _apply_hit(tick, BOMB, enemy, "body", damage, center, point, blast_direction, false, encounters, events) == "hit" and _ordinary(enemy):
			var was_sticky: bool = enemy["sticky_until"] > tick
			encounters.bomb_recovery(enemy, tick)
			var reaction := _event("blast_recovery", tick, BOMB, enemy, "body", center, point, blast_direction)
			reaction["broke_sticky"] = was_sticky
			events.append(reaction)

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
	var nearest := INF
	for enemy: Dictionary in encounters.enemies:
		var radial: float = enemy["r"]
		if not enemy["alive"] or not _ordinary(enemy) or float(enemy["theta"]) * merc_side < 20.0 or radial > 12.0 or radial >= nearest - TOLERANCE:
			continue
		var root := _enemy_root(enemy)
		var angle := deg_to_rad(float(enemy["theta"]))
		var right := Vector3(cos(angle), 0, sin(angle))
		var forward := Vector3(-sin(angle), 0, cos(angle))
		for local: Vector3 in MERC_AIM:
			var point := root + right * local.x + Vector3.UP * local.y + forward * local.z
			if not _merc_clear(origin, point, enemy, encounters.enemies):
				continue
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
	var result: String = encounters.hit(enemy, part, damage, tick)
	if result == "miss":
		return result
	_score_enemy(enemy, result == "kill")
	events.append(_event(result, tick, weapon, enemy, part, point, origin, direction, weak))
	if result in ["interrupt", "detach", "kill"] and impact_tick >= tick and impact_tick - tick <= 18:
		events.append({"kind": "save", "tick": tick, "theta": attack_theta, "enemy": enemy})
	if weapon != MERC:
		if result == "kill" and _ordinary(enemy):
			if enemy["theta"] <= -20.0:
				milestones["left_kill"] = true
			elif enemy["theta"] >= 20.0:
				milestones["right_kill"] = true
		elif result == "detach" and enemy["kind"] == "mini" and part == "elbow":
			milestones["mini_disarmed"] = true
	return result

func _score_enemy(enemy: Dictionary, kill: bool) -> void:
	if not enemy["scored_hit"]:
		enemy["scored_hit"] = true
		score += 10
	if kill and not enemy["scored_kill"]:
		enemy["scored_kill"] = true
		score += 10

func _event(kind: String, tick: int, weapon: int, enemy: Dictionary, part: String, point: Vector3, origin: Vector3, direction: Vector3, weak: bool = false) -> Dictionary:
	return {
		"kind": kind, "tick": tick, "slot": weapon, "enemy": enemy, "part": part, "position": point,
		"origin": origin, "direction": direction, "weak": weak, "source": "merc" if weapon == MERC else "player",
	}

func _ordinary(enemy: Dictionary) -> bool:
	return enemy["kind"] in ["D", "S", "H"]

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

func _first_contact(start: Vector3, end: Vector3, radius: float, enemies: Array, ignored: String) -> Dictionary:
	var wall_time := _wall_sweep(start, end, radius)
	var ground_time := NO_CONTACT
	if start.y <= radius:
		ground_time = 0.0
	elif end.y <= radius:
		ground_time = (start.y - radius) / (start.y - end.y)
	var earliest := minf(wall_time, ground_time)
	var target: Dictionary = {}
	var part := "ground" if ground_time < wall_time else "wall"
	var weak := false
	for enemy: Dictionary in enemies:
		if not enemy["alive"] or enemy["id"] == ignored:
			continue
		var weak_time := _weak_hit(start, end, radius, enemy)
		var shield_time := _shield_hit(start, end, radius, enemy)
		var body_time := _body_hit(start, end, radius, enemy)
		var time := minf(weak_time, minf(shield_time, body_time))
		if time > 1.0 or (earliest <= 1.0 and time >= earliest - TOLERANCE):
			continue
		earliest = time
		target = enemy
		weak = weak_time <= 1.0 and weak_time <= time + TOLERANCE
		part = enemy["weak"] if weak else ("shield" if shield_time <= body_time else "body")
	if earliest > 1.0:
		return {}
	var center := start.lerp(end, earliest)
	var position := center
	if part == "wall":
		position = _wall_nearest(center)
	elif part == "ground":
		position.y = 0.0
	elif part == "body":
		position = _cylinder_nearest(center, _body_center(target), _body_radius(target), _body_half_height(target))
	elif part == "shield":
		var local := _shield_local(center, target)
		position = _shield_world(_box_nearest(local, Vector3(0.21, 0.275, 0.02)), target)
	elif weak:
		var weak_center: Vector3 = target["weak_center"]
		position = weak_center + (center - weak_center).limit_length(target["weak_radius"])
		if target.kind == "H" and not target.shielded:
			part = "body"
			weak = false
	return {"position": position, "center": center, "enemy": target, "part": part, "weak": weak}

func _enemy_root(enemy: Dictionary) -> Vector3:
	return Encounters.world_point(enemy["r"], enemy["theta"], enemy["y"])

func _body_center(enemy: Dictionary) -> Vector3:
	var root := _enemy_root(enemy)
	root.y += 1.45 if _ordinary(enemy) else 2.075
	return root

func _body_radius(enemy: Dictionary) -> float:
	return 0.30 if _ordinary(enemy) else 0.70

func _body_half_height(enemy: Dictionary) -> float:
	return 0.30 if _ordinary(enemy) else 0.925

func _body_hit(start: Vector3, end: Vector3, radius: float, enemy: Dictionary) -> float:
	var center := _body_center(enemy)
	var relative := start - center
	var travel := end - start
	var height := _body_half_height(enemy)
	var body_radius := _body_radius(enemy)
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
	var center: Vector3 = enemy["weak_center"]
	var relative := start - center
	var combined := radius + float(enemy["weak_radius"])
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
