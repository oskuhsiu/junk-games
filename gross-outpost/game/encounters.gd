extends RefCounted

const WALL_MAX_HP := 1000
const FRONT_WALL_HEIGHT := 1.05
const BACK_WALL_HEIGHT := 2.2
const WALL_RADIUS := 4.9
const FAR_RADIUS := 16.0
const SPRING_PRESS_TICKS := 30
const SPRING_JUMP_TICKS := 48
const FLIGHT_TICKS := 24
const HAMMER_CHARGE_TICKS := 120
const HAMMER_SLAM_TICKS := 24

const FIRST_LEVEL := [
	[0, "D", 0.0, 16.0],
	[120, "D", -25.0, 16.0],
	[240, "D", 25.0, 16.0],
	[360, "D", -45.0, 16.0],
	[480, "D", 45.0, 16.0],
	[600, "D", 0.0, 16.0],
	[780, "S", 35.0, 16.0],
	[900, "D", -38.0, 16.0],
	[900, "D", -30.0, 16.0],
	[960, "D", -46.0, 16.0],
	[1080, "S", 48.0, 16.0],
	[1260, "H", 0.0, 16.0],
	[1380, "D", -50.0, 16.0],
	[1380, "S", 50.0, 16.0],
	[1500, "D", 28.0, 11.9],
	[1500, "S", -28.0, 16.0],
]
const OPENERS := [
	[0, "D", -25.0, 16.0],
	[120, "D", 25.0, 16.0],
	[240, "D", 0.0, 16.0],
	[360, "S", -42.0, 16.0],
	[480, "D", 42.0, 16.0],
]
const GUARDS := [
	[240, "D", -42.0, 16.0],
	[360, "D", 42.0, 16.0],
	[480, "S", -28.0, 16.0],
	[600, "D", 28.0, 16.0],
	[720, "H", -50.0, 16.0],
	[840, "D", 50.0, 16.0],
]
const INITIAL_HP := {"D": 3, "S": 2, "H": 6, "mini": -1, "king": -1}
const WALL_DAMAGE := {"D": 95, "S": 75, "H": 135, "mini": 190, "king": 240}
const WALL_DAMAGE_PER_LEVEL := 30

var enemies: Array[Dictionary] = []
var complete := false
var boss_started := false
var flip_available := false
var boss_tick := -1

var _level := 1
var _spawn_index := 0
var _guard_index := 0
var _flip_tick := -1
var _flip_side := 0


static func world_point(radius: float, theta: float, height: float) -> Vector3:
	var angle := deg_to_rad(theta)
	return Vector3(sin(angle) * radius, height, -cos(angle) * radius)


func reset(level: int) -> void:
	assert(level >= 1 and level <= 3)
	_level = level
	enemies.clear()
	complete = false
	boss_started = false
	boss_tick = -1
	flip_available = false
	_spawn_index = 0
	_guard_index = 0
	_flip_tick = -1
	_flip_side = 0


func step(tick: int) -> void:
	var openers: Array = FIRST_LEVEL if _level == 1 else OPENERS
	while _spawn_index < openers.size() and openers[_spawn_index][0] <= tick:
		var entry: Array = openers[_spawn_index]
		_spawn("C%d-%02d" % [_level, _spawn_index + 1], entry[1], entry[2], entry[3], tick)
		_spawn_index += 1

	if _level == 1:
		complete = _spawn_index == openers.size()
	elif not boss_started and _spawn_index == OPENERS.size():
		var opening_cleared := true
		for enemy in enemies:
			if enemy.alive:
				opening_cleared = false
				break
		if opening_cleared:
			boss_started = true
			boss_tick = tick
			flip_available = _level == 3
			var kind := "mini" if _level == 2 else "king"
			_spawn("C%d-B" % _level, kind, 0.0, 8.0, tick)

	if boss_started:
		while _guard_index < GUARDS.size() and GUARDS[_guard_index][0] <= tick - boss_tick:
			var entry: Array = GUARDS[_guard_index]
			_spawn("C%d-G%d" % [_level, _guard_index + 1], entry[1], entry[2], entry[3], tick)
			_guard_index += 1
		complete = _guard_index == GUARDS.size()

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
			"mini":
				if natural_weak == "chest":
					return _kill(enemy, tick)
				enemy.hammer = false
				enemy.attack_part = "chest"
				_enter(enemy, "stagger", tick, 30)
				_update_pose(enemy, tick)
				return "detach"
			"king":
				if natural_weak == "pendulum":
					return _kill(enemy, tick)
				if natural_weak == "left_shoulder":
					enemy.left_hammer = false
				else:
					enemy.right_hammer = false
				_enter(enemy, "stagger", tick, 60)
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
		"id": id, "kind": kind, "r": radius, "theta": theta, "y": 0.0, "hp": hp + 2 * (_level - 1) if hp > 0 else hp,
		"alive": true, "spawn_tick": tick, "death_tick": -1,
		"weak": "", "weak_center": Vector3.ZERO, "weak_radius": 0.0,
		"impact_tick": -1, "attack_theta": theta, "attack_part": "", "threat_theta": theta,
		"attack_damage": WALL_DAMAGE[kind] + WALL_DAMAGE_PER_LEVEL * (_level - 1),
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


func _step_ordinary(enemy: Dictionary, tick: int) -> void:
	var elapsed: int = tick - enemy.state_since
	match enemy.state:
		"walk", "jump":
			var speed := 0.05 if enemy.state == "jump" else (0.7 / 60.0 if enemy.kind == "H" else 1.0 / 60.0)
			enemy.r = maxf(WALL_RADIUS, enemy.r - speed)
			if enemy.r <= WALL_RADIUS + 0.000001:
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
	if tick < enemy.state_end:
		return

	match enemy.state:
		"entrance":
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
			match enemy.attack_part:
				"left_shoulder":
					enemy.attack_theta = -20.0
				"right_shoulder":
					enemy.attack_theta = 20.0
				_:
					enemy.attack_theta = 0.0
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
