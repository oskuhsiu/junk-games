extends RefCounted

const WALL_MAX_HP := 1000
const FRONT_WALL_HEIGHT := 1.05
const BACK_WALL_HEIGHT := 2.2
const WALL_RADIUS := 4.9
const FAR_RADIUS := 16.0
const FIELD_EPSILON := 0.00001
const SPRING_PRESS_TICKS := 30
const SPRING_JUMP_TICKS := 48
const FLIGHT_TICKS := 24
const HAMMER_CHARGE_TICKS := 120
const HAMMER_SLAM_TICKS := 24
const SIDESTEP_TICKS := 144

const Campaign := preload("res://campaign.gd")
const INITIAL_HP := {"D": 2, "S": 2, "H": 6, "mini": -1, "king": -1}
const WALL_DAMAGE := {"D": 10, "S": 8, "H": 16, "mini": 190, "king": 270}
const BASE_SPEED := {"D": 1.4, "S": 3.4, "H": 1.0}

var enemies: Array[Dictionary] = []
var barricades: Array[Dictionary] = []
var complete := false
var boss_started := false
var flip_available := false
var boss_tick := -1
var wave_number := 1
var total_enemies := 0

var _level := 1
var _spawn_index := 0
var _schedule: Array[Dictionary] = []
var _flip_tick := -1
var _flip_side := 0


static func world_point(radius: float, theta: float, height: float) -> Vector3:
	var angle := deg_to_rad(theta)
	return Vector3(sin(angle) * radius, height, -cos(angle) * radius)


func reset(level: int) -> void:
	assert(level >= 1 and level <= Campaign.LEVEL_NAMES.size())
	_level = level
	enemies.clear()
	barricades.clear()
	complete = false
	boss_started = false
	boss_tick = -1
	flip_available = level >= Campaign.FLIP_LEVEL
	wave_number = 1
	_schedule = Campaign.schedule(level)
	total_enemies = _schedule.size() + int(not Campaign.boss_kind(level).is_empty())
	_spawn_index = 0
	_flip_tick = -1
	_flip_side = 0


func place_barricade(id: int, point: Vector3, radius: float, duration: int, tick: int) -> void:
	point.y = 0.0
	var distance := point.length()
	var angle := absf(rad_to_deg(atan2(point.x, -point.z)))
	if boss_started or distance < WALL_RADIUS - FIELD_EPSILON or distance > FAR_RADIUS + FIELD_EPSILON or angle > 60.0 + FIELD_EPSILON:
		return
	for index in range(barricades.size() - 1, -1, -1):
		var pile := barricades[index]
		if pile.expires <= tick or point.is_equal_approx(pile.position):
			barricades.remove_at(index)
	if barricades.size() == 2:
		barricades.pop_front()
	barricades.append({"id": id, "position": point, "radius": radius, "expires": tick + duration})


func step(tick: int) -> void:
	for index in range(barricades.size() - 1, -1, -1):
		if barricades[index].expires <= tick:
			barricades.remove_at(index)
	while _spawn_index < _schedule.size() and _schedule[_spawn_index].tick <= tick:
		var entry := _schedule[_spawn_index]
		wave_number = entry.wave
		_spawn("C%d-%02d" % [_level, _spawn_index + 1], entry.kind, entry.theta, FAR_RADIUS, tick)
		_spawn_index += 1

	if not complete and _spawn_index == _schedule.size():
		var kind := Campaign.boss_kind(_level)
		if kind.is_empty():
			complete = true
		elif not enemies.any(func(enemy: Dictionary) -> bool: return enemy.alive):
			boss_started = true
			barricades.clear()
			boss_tick = tick
			flip_available = false
			_flip_tick = -1
			_spawn("C%d-B" % _level, kind, -20.0 if kind == "king" else 0.0, 8.0, tick)
			complete = true

	for enemy in enemies:
		if not enemy.alive or enemy.spawn_tick == tick:
			continue
		if enemy.kind == "mini" or enemy.kind == "king":
			_step_boss(enemy, tick)
		elif _controlled(enemy, tick):
			enemy.state_since += 1
			if enemy.state_end >= 0:
				enemy.state_end += 1
		else:
			if enemy.sticky_recovery > 0 and enemy.blast_until <= tick and _glue_state(enemy.state):
				enemy.sticky_recovery -= 1
			_step_ordinary(enemy, tick)
		_update_pose(enemy, tick)


func impacts(tick: int) -> Array[Dictionary]:
	var strikes: Array[Dictionary] = []
	for enemy in enemies:
		if not enemy.alive or enemy.impact_tick < 0 or enemy.impact_tick > tick or _controlled(enemy, tick):
			continue
		strikes.append({"enemy": enemy, "theta": enemy.attack_theta, "kind": enemy.kind, "damage": enemy.attack_damage})
		match enemy.kind:
			"mini":
				if enemy.state == "slam":
					_enter(enemy, "recover", tick, 90)
				else:
					_enter(enemy, "chest_recover", tick, 60)
			"king":
				if enemy.state == "slam":
					_enter(enemy, "recover", tick, 90)
				else:
					_enter(enemy, "rush_recover", tick, 90)
			_:
				_enter(enemy, "rebound", tick, FLIGHT_TICKS)
		_update_pose(enemy, tick)
	return strikes


func hit(enemy: Dictionary, part: String, damage: int, tick: int) -> String:
	if not enemy.alive or part == "shield":
		return "miss"
	var natural_weak: String = enemy.weak
	var weak_hit := not natural_weak.is_empty() and (part == natural_weak or part == "weak")
	if weak_hit:
		match enemy.kind:
			"D", "S":
				return _kill(enemy, tick)
			"H":
				if enemy.shielded:
					enemy.shielded = false
					_clear_control(enemy, tick)
					_enter(enemy, "stagger", tick, 36)
					_update_pose(enemy, tick)
					return "detach"
			"mini", "king":
				if natural_weak in ["chest", "pendulum"]:
					return _kill(enemy, tick)
				enemy.fasteners[natural_weak] -= 1
				if enemy.fasteners[natural_weak] > 0:
					enemy.start_theta = enemy.theta
					enemy.target_theta = 32.0 if enemy.theta < 0.0 else -32.0
					if enemy.kind == "king":
						enemy.attack_part = _next_shoulder(enemy)
					_enter(enemy, "sidestep", tick, SIDESTEP_TICKS)
					_update_pose(enemy, tick)
					return "interrupt"
				match natural_weak:
					"elbow":
						enemy.hammer = false
						enemy.attack_part = "chest"
					"left_shoulder":
						enemy.left_hammer = false
					"right_shoulder":
						enemy.right_hammer = false
				_enter(enemy, "stagger", tick, 30 if enemy.kind == "mini" else 60)
				_update_pose(enemy, tick)
				return "detach"
	elif part != "body":
		return "miss"

	if damage <= 0:
		return "miss"
	if enemy.kind == "mini" or enemy.kind == "king":
		var next_part: String = enemy.attack_part
		if enemy.kind == "king":
			if not enemy.left_hammer and not enemy.right_hammer:
				next_part = "pendulum"
			elif enemy.state in ["recover", "reset", "stagger"]:
				next_part = _next_shoulder(enemy)
		enemy.extension[next_part] = mini(60, enemy.extension[next_part] + damage * 6)
		_update_pose(enemy, tick)
		return "hit"

	enemy.hp = maxi(0, enemy.hp - damage)
	if enemy.hp == 0:
		return _kill(enemy, tick)
	return "hit"


func can_glue(enemy: Dictionary, tick: int) -> bool:
	return enemy.alive and _glue_state(enemy.state) and enemy.hp > 0 and enemy.sticky_recovery == 0 and enemy.blast_until <= tick and not _controlled(enemy, tick)


func can_stumble(enemy: Dictionary, tick: int) -> bool:
	return enemy.alive and enemy.state in ["walk", "compress"] and not enemy.stumble_used and enemy.blast_until <= tick and not _controlled(enemy, tick)


func spit_push(enemy: Dictionary, tick: int) -> void:
	if not enemy.alive or enemy.state not in ["walk", "rebound"] or enemy.knockback_ready > tick or enemy.blast_until > tick or _controlled(enemy, tick):
		return
	enemy.r = minf(FAR_RADIUS, enemy.r + 0.12)
	enemy.knockback_ready = tick + 30
	_update_pose(enemy, tick)


func bomb_recovery(enemy: Dictionary, tick: int) -> void:
	if enemy.alive and enemy.hp > 0:
		_clear_control(enemy, tick)
		enemy.blast_until = tick + 18


func activate_flip(side: int, tick: int) -> bool:
	if not flip_available or side not in [-1, 1]:
		return false
	flip_available = false
	_flip_tick = tick
	_flip_side = side
	return true


func flip_step(tick: int) -> Array[Dictionary]:
	var changed: Array[Dictionary] = []
	if _flip_tick < 0 or tick < _flip_tick + 30 or tick > _flip_tick + 150:
		return changed
	for ordinal in range(6):
		var age := tick - _flip_tick - 30 - ordinal * 18
		if age < 0 or age > 30:
			continue
		var section := ordinal if _flip_side == -1 else 5 - ordinal
		var angle := lerpf(0.0, 55.0, age / 8.0)
		if age > 20:
			angle = lerpf(-4.0, 0.0, (age - 20) / 10.0)
		elif age > 8:
			angle = lerpf(55.0, -4.0, (age - 8) / 12.0)
		var affected: Array[Dictionary] = []
		var saved: Array[Dictionary] = []
		if age == 0:
			for enemy in enemies:
				if not enemy.alive or enemy.hp <= 0 or enemy.flipped or enemy.r < WALL_RADIUS or enemy.r > 9.0:
					continue
				var theta: float = enemy.theta
				if theta < -60.0 or theta > 60.0 or mini(5, floori((theta + 60.0) / 20.0)) != section:
					continue
				if enemy.impact_tick >= tick and enemy.impact_tick - tick <= 18:
					saved.append({"enemy": enemy, "theta": theta, "kind": enemy.kind})
				affected.append(enemy)
				enemy.flipped = true
				_clear_control(enemy, tick)
				_enter(enemy, "flip", tick, FLIGHT_TICKS)
				_update_pose(enemy, tick)
		changed.append({"section": section, "age": age, "angle": angle, "affected": affected, "saved": saved})
	return changed


func _spawn(id: String, kind: String, theta: float, radius: float, tick: int) -> void:
	var hp: int = INITIAL_HP[kind]
	var enemy := {
		"id": id, "kind": kind, "r": radius, "theta": theta, "y": 0.0, "hp": hp + floori((_level - 1) / 6.0) if hp > 0 else hp,
		"alive": true, "spawn_tick": tick, "death_tick": -1,
		"weak": "", "weak_center": Vector3.ZERO, "weak_radius": 0.0,
		"impact_tick": -1, "attack_theta": theta, "attack_part": "", "threat_theta": theta,
		"attack_damage": WALL_DAMAGE[kind] + (floori((_level - 1) / 3.0) if hp > 0 else 0),
		"threat_charging": false, "tilt": 0.0,
		"scored_hit": false, "scored_kill": false,
		"shielded": kind == "H", "shield_closed": kind == "H",
		"hammer": kind == "mini", "left_hammer": kind == "king", "right_hammer": kind == "king",
		"extension": {"elbow": 0, "chest": 0, "left_shoulder": 0, "right_shoulder": 0, "pendulum": 0},
		"sticky_until": -1, "sticky_recovery": 0, "stun_until": -1, "stumble_until": -1,
		"blast_until": -1, "stumble_used": false, "follow_up_used": false,
		"knockback_ready": tick, "flipped": false,
	}
	match kind:
		"S":
			_enter(enemy, "compress", tick, SPRING_PRESS_TICKS)
		"mini", "king":
			enemy.fasteners = {"elbow": 3} if kind == "mini" else {"left_shoulder": 2, "right_shoulder": 2}
			enemy.attack_part = "elbow" if kind == "mini" else "left_shoulder"
			_enter(enemy, "entrance", tick, 120)
		_:
			_enter(enemy, "walk", tick)
	enemies.append(enemy)
	_update_pose(enemy, tick)


func _enter(enemy: Dictionary, state: String, tick: int, duration: int = -1) -> void:
	enemy.state = state
	enemy.state_since = tick
	enemy.state_end = -1 if duration < 0 else tick + duration
	enemy.start_r = enemy.r
	enemy.start_y = enemy.y


func _kill(enemy: Dictionary, tick: int) -> String:
	enemy.hp = 0
	enemy.alive = false
	enemy.death_tick = tick
	_clear_control(enemy, tick)
	_enter(enemy, "dead", tick)
	_update_pose(enemy, tick)
	return "kill"


func _controlled(enemy: Dictionary, tick: int) -> bool:
	return enemy.sticky_until > tick or enemy.stun_until > tick


func _clear_control(enemy: Dictionary, tick: int) -> void:
	if enemy.sticky_until > tick:
		enemy.sticky_recovery = 60
	enemy.sticky_until = -1
	enemy.stun_until = -1
	enemy.stumble_until = -1


func _glue_state(state: String) -> bool:
	return state in ["walk", "compress", "charge"]


func _approach_radius(enemy: Dictionary, distance: float) -> float:
	var next_radius: float = enemy.r - distance
	if barricades.is_empty():
		return next_radius
	var lane := world_point(1.0, enemy.theta, 0.0)
	for pile in barricades:
		var center: Vector3 = pile.position
		var along := center.dot(lane)
		var across := center.x * lane.z - center.z * lane.x
		if along > enemy.r + FIELD_EPSILON or absf(across) > pile.radius:
			continue
		var edge := along + sqrt(pile.radius * pile.radius - across * across)
		next_radius = maxf(next_radius, minf(enemy.r, edge))
	return next_radius


func _step_ordinary(enemy: Dictionary, tick: int) -> void:
	var elapsed: int = tick - enemy.state_since
	match enemy.state:
		"walk", "jump":
			var speed: float = BASE_SPEED[enemy.kind] + (_level - 1) * 0.025
			var next_radius := _approach_radius(enemy, speed / 60.0)
			var reached_wall: bool = next_radius <= WALL_RADIUS + 0.000001 and next_radius < enemy.r
			enemy.r = maxf(WALL_RADIUS, next_radius)
			if reached_wall:
				enemy.r = WALL_RADIUS
				enemy.y = 0.0
				if enemy.shielded:
					_enter(enemy, "shield_lift", tick, 24)
				else:
					_enter(enemy, "charge", tick, 90 if enemy.kind == "H" else 60)
			elif enemy.state == "jump":
				enemy.y = 0.65 * sin(PI * elapsed / SPRING_JUMP_TICKS)
				if tick >= enemy.state_end:
					enemy.y = 0.0
					_enter(enemy, "land", tick, 12)
		"compress":
			if tick >= enemy.state_end:
				_enter(enemy, "jump", tick, SPRING_JUMP_TICKS)
		"land":
			if tick >= enemy.state_end:
				_enter(enemy, "compress", tick, SPRING_PRESS_TICKS)
		"shield_lift":
			if tick >= enemy.state_end:
				_enter(enemy, "charge", tick, 96)
		"charge":
			enemy.state_end = maxi(tick, enemy.state_end)
		"rebound":
			var distance := 0.9 if enemy.kind == "S" else 0.6
			enemy.r = minf(FAR_RADIUS, enemy.r + distance / FLIGHT_TICKS)
			if tick >= enemy.state_end:
				if enemy.kind == "S":
					_enter(enemy, "land", tick, 12)
				else:
					_enter(enemy, "reset", tick, 36)
		"reset", "stagger":
			if tick >= enemy.state_end:
				_enter(enemy, "walk", tick)
		"flip":
			var t := clampf(float(elapsed) / FLIGHT_TICKS, 0.0, 1.0)
			enemy.r = lerpf(enemy.start_r, minf(FAR_RADIUS, enemy.start_r + 3.0), t)
			enemy.y = enemy.start_y * (1.0 - t) + 0.9 * sin(PI * t)
			if tick >= enemy.state_end:
				enemy.y = 0.0
				if enemy.kind == "S":
					_enter(enemy, "compress", tick, SPRING_PRESS_TICKS)
				else:
					_enter(enemy, "walk", tick)


func _next_shoulder(enemy: Dictionary) -> String:
	if enemy.left_hammer and (not enemy.right_hammer or enemy.attack_part == "right_shoulder"):
		return "left_shoulder"
	return "right_shoulder"


func _step_boss(enemy: Dictionary, tick: int) -> void:
	if enemy.state == "entrance" or enemy.state == "advance":
		var elapsed: int = tick - enemy.state_since
		var target_r := 6.8 if enemy.state == "entrance" else 5.4
		enemy.r = lerpf(enemy.start_r, target_r, clampf(elapsed / 120.0, 0.0, 1.0))
	elif enemy.state == "sidestep":
		var progress := smoothstep(0.0, SIDESTEP_TICKS, tick - enemy.state_since)
		enemy.theta = lerpf(enemy.start_theta, enemy.target_theta, progress)
	enemy.attack_theta = enemy.theta
	if tick < enemy.state_end:
		return

	match enemy.state:
		"entrance", "sidestep":
			_enter(enemy, "prep", tick, 60)
		"prep":
			var part: String = enemy.attack_part
			_enter(enemy, "charge", tick, HAMMER_CHARGE_TICKS + enemy.extension[part])
			enemy.extension[part] = 0
		"charge":
			_enter(enemy, "slam", tick, HAMMER_SLAM_TICKS)
		"recover":
			_enter(enemy, "reset", tick, 60)
		"reset":
			if enemy.kind == "king":
				enemy.attack_part = _next_shoulder(enemy)
			_enter(enemy, "prep", tick, 60)
		"stagger":
			if enemy.kind == "mini":
				_enter(enemy, "open_chest", tick, 150 + enemy.extension.chest)
				enemy.extension.chest = 0
			elif enemy.left_hammer or enemy.right_hammer:
				enemy.attack_part = _next_shoulder(enemy)
				_enter(enemy, "prep", tick, 60)
			else:
				enemy.attack_part = "pendulum"
				_enter(enemy, "doors", tick, 90)
		"open_chest", "chest_recover":
			_enter(enemy, "advance", tick, 120)
		"advance":
			_enter(enemy, "chest_charge", tick, 120 + enemy.extension.chest)
			enemy.extension.chest = 0
		"doors", "rush_recover":
			_enter(enemy, "stride_one", tick, 60)
		"stride_one":
			_enter(enemy, "stride_two", tick, 60)
		"stride_two":
			_enter(enemy, "stride_three", tick, 120 + enemy.extension.pendulum)
			enemy.extension.pendulum = 0


func _update_pose(enemy: Dictionary, tick: int) -> void:
	enemy.weak = ""
	enemy.weak_center = Vector3.ZERO
	enemy.weak_radius = 0.0
	enemy.impact_tick = -1
	enemy.threat_charging = false
	enemy.shield_closed = enemy.shielded and enemy.state != "charge"
	if not enemy.alive:
		return
	var state: String = enemy.state
	var weak_local := Vector3.ZERO
	match enemy.kind:
		"D":
			if state == "charge":
				enemy.weak = "chest"
				enemy.weak_radius = 0.14
				weak_local = Vector3(0.0, 1.45, 0.30)
		"S":
			if state == "charge" or state == "compress":
				enemy.weak = "chin"
				enemy.weak_radius = 0.14
				weak_local = Vector3(0.0, 1.45, 0.30)
		"H":
			if state == "charge":
				enemy.weak = "shoulder"
				enemy.weak_radius = 0.13
				weak_local = Vector3(0.24, 1.60, 0.30)
		"mini":
			if state == "charge" or state == "slam":
				enemy.weak = "elbow"
				enemy.weak_radius = 0.18
				weak_local = Vector3(0.52, 2.10, 0.90)
			elif state == "open_chest" or state == "chest_charge":
				enemy.weak = "chest"
				enemy.weak_radius = 0.18
				weak_local = Vector3(0.0, 1.75, 0.90)
		"king":
			if state == "charge" or state == "slam":
				enemy.weak = enemy.attack_part
				enemy.weak_radius = 0.20
				var x := -0.70 if enemy.attack_part == "left_shoulder" else 0.70
				weak_local = Vector3(x, 2.35, 0.90)
			elif state == "stride_three":
				enemy.weak = "pendulum"
				enemy.weak_radius = 0.20
				weak_local = Vector3(0.0, 1.85, 0.90)
			match state:
				"stride_one":
					enemy.tilt = 5.0
				"stride_two":
					enemy.tilt = 10.0
				"stride_three":
					enemy.tilt = lerpf(10.0, 15.0, float(tick - enemy.state_since) / (enemy.state_end - enemy.state_since))
				"rush_recover":
					enemy.tilt = lerpf(15.0, 0.0, (tick - enemy.state_since) / 90.0)
				_:
					enemy.tilt = 0.0

	if not enemy.weak.is_empty():
		var theta := deg_to_rad(enemy.theta)
		var tangent := Vector3(cos(theta), 0.0, sin(theta))
		enemy.weak_center = world_point(enemy.r - weak_local.z, enemy.theta, enemy.y + weak_local.y) + tangent * weak_local.x

	var boss: bool = enemy.kind == "mini" or enemy.kind == "king"
	match state:
		"shield_lift":
			enemy.impact_tick = enemy.state_end + 96
		"prep":
			enemy.impact_tick = enemy.state_end + HAMMER_CHARGE_TICKS + HAMMER_SLAM_TICKS + enemy.extension[enemy.attack_part]
		"charge":
			enemy.impact_tick = enemy.state_end
			if boss:
				enemy.impact_tick += HAMMER_SLAM_TICKS
		"slam", "chest_charge", "stride_three":
			enemy.impact_tick = enemy.state_end
		"stride_one":
			enemy.impact_tick = enemy.state_end + 60 + 120 + enemy.extension.pendulum
		"stride_two":
			enemy.impact_tick = enemy.state_end + 120 + enemy.extension.pendulum
	enemy.threat_theta = enemy.attack_theta if boss else enemy.theta
	enemy.threat_charging = enemy.impact_tick >= 0
