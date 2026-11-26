extends RefCounted

const WALL_MAX_HP := 600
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
const BOSS_NOSE_T0_EXTEND := 30
const BOSS_NOSE_T1_EXTEND := 45
const BOSS_TRIP_STAGGER_TICKS := 18
const BOSS_TRIP_EXTEND_TICKS := 30
const BOSS_FLYWHEEL_FLIGHT_TICKS := 105
const BOSS_FLYWHEEL_DAMAGE := 80
const BOSS_FLYWHEEL_RADIUS := 0.30
const BOSS_FLYWHEEL_ARC_HEIGHT := 2.2
const SAVE_WINDOW_TICKS := 24
const FLIP_CHARGE_MAX := 100
const BALLOON_BASE_Y := 3.4
const BALLOON_BOB_AMP := 0.35
const BALLOON_BOB_RATE := 0.08
const BALLOON_FALL_TICKS := 18
const BALLOON_DROP_RADIUS := 2.0
const BALLOON_DROP_DAMAGE := 3
const BALLOON_CHARGE_TICKS := 75
const MORTAR_STOP_RADIUS := 11.5
const MORTAR_WAIT_TICKS := 180
const MORTAR_CHARGE_TICKS := 60
const PAINTBALL_FLIGHT_TICKS := 120
const PAINTBALL_RADIUS := 0.28
const PAINTBALL_ARC_HEIGHT := 4.2
const BUGLER_STOP_RADIUS := 9.5
const BUGLER_CYCLE_TICKS := 240
const BUGLER_DURATION_TICKS := 75
const BUGLER_COOLDOWN_TICKS := 165
const BUGLER_AURA_RADIUS := 4.5
const BUGLER_HASTE_TICKS := 180
const BUGLER_BACKLASH_STUN_TICKS := 60
const BELL_DISTANCE := 10.5
const BELL_HEIGHT := 2.6
const BELL_RADIUS := 0.38
const BELL_COOLDOWN_TICKS := 900
const BELL_STUN_RADIUS := 3.8
const BELL_STUN_TICKS := 60
const BARREL_ANGLES := [-24.0, 24.0]
const BARREL_DISTANCE := 8.8
const BARREL_BOSS_DISTANCE := 8.0
const BARREL_HEIGHT := 0.92
const BARREL_RADIUS := 0.50
const BARREL_BLAST_RADIUS := 3.4
const BARREL_BLAST_DAMAGE := 4
const BARREL_KNOCKBACK := 1.4
const BARREL_STUN_TICKS := 42
const MAX_BARRELS := 2

const Campaign := preload("res://campaign.gd")
const INITIAL_HP := {"D": 3, "S": 2, "H": 6, "B": 3, "C": 4, "W": 5, "mini": -1, "king": -1}
const WALL_DAMAGE := {"D": 35, "S": 25, "H": 55, "B": 45, "C": 40, "W": 20, "mini": 220, "king": 300}
const BASE_SPEED := {"D": 1.4, "S": 3.4, "H": 1.0, "B": 1.2, "C": 1.1, "W": 0.7}

var enemies: Array[Dictionary] = []
var barricades: Array[Dictionary] = []
var enemy_projectiles: Array[Dictionary] = []
var bells: Array[Dictionary] = []
var barrels: Array[Dictionary] = []
var pending_events: Array[Dictionary] = []
var max_barricades := 2
var slick_knockback := 1.2
var slick_damage := 0
var complete := false
var boss_started := false
var flip_charge := 0
var flip_available := false
var flip_charge_multiplier := 1.0
var flip_landing_damage := 0
var boss_tick := -1
var wave_number := 1
var total_enemies := 0
var pending_wave_clears: Array[int] = []
var pending_flip_impacts: Array[Dictionary] = []

var _level := 1
var _spawn_index := 0
var _schedule: Array[Dictionary] = []
var _flip_tick := -1
var _flip_side := 0
var _last_tick := -1
var _wave_last_spawn_index: Dictionary = {}
var _cleared_waves: Dictionary = {}
var _spawned_barrel_waves: Dictionary = {}
var _next_enemy_projectile_id := 1
var _next_barrel_id := 1


static func world_point(radius: float, theta: float, height: float) -> Vector3:
	var angle := deg_to_rad(theta)
	return Vector3(sin(angle) * radius, height, -cos(angle) * radius)


func reset(level: int) -> void:
	assert(level >= 1 and level <= Campaign.LEVEL_NAMES.size())
	_level = level
	enemies.clear()
	barricades.clear()
	enemy_projectiles.clear()
	bells.clear()
	barrels.clear()
	pending_events.clear()
	max_barricades = 2
	slick_knockback = 1.2
	slick_damage = 0
	complete = false
	boss_started = false
	boss_tick = -1
	flip_charge = FLIP_CHARGE_MAX if level >= Campaign.FLIP_LEVEL else 0
	flip_available = flip_charge >= FLIP_CHARGE_MAX
	flip_charge_multiplier = 1.0
	flip_landing_damage = 0
	wave_number = 1
	_schedule = Campaign.schedule(level)
	total_enemies = _schedule.size() + int(not Campaign.boss_kind(level).is_empty())
	_spawn_index = 0
	_flip_tick = -1
	_flip_side = 0
	_last_tick = -1
	_next_enemy_projectile_id = 1
	_next_barrel_id = 1
	_wave_last_spawn_index.clear()
	_cleared_waves.clear()
	_spawned_barrel_waves.clear()
	pending_wave_clears.clear()
	pending_flip_impacts.clear()
	for theta: float in Campaign.bell_angles(level):
		add_bell(theta)
	for index in range(_schedule.size()):
		var wave: int = int(_schedule[index].wave)
		_wave_last_spawn_index[wave] = maxi(int(_wave_last_spawn_index.get(wave, -1)), index)


func add_bell(theta: float) -> Dictionary:
	var bell := {
		"index": bells.size(),
		"theta": theta,
		"r": BELL_DISTANCE,
		"y": BELL_HEIGHT,
		"position": world_point(BELL_DISTANCE, theta, BELL_HEIGHT),
		"radius": BELL_RADIUS,
		"ready_tick": 0,
	}
	bells.append(bell)
	return bell


func add_barrel(theta: float, r: float = BARREL_DISTANCE) -> Dictionary:
	var clamped_r := clampf(r, WALL_RADIUS + 0.8, FAR_RADIUS - 0.8)
	var pos := world_point(clamped_r, theta, BARREL_HEIGHT)
	for index in range(barrels.size() - 1, -1, -1):
		var existing := barrels[index]
		if not bool(existing.get("alive", false)):
			barrels.remove_at(index)
			continue
		var ep: Vector3 = existing.position
		if Vector2(ep.x - pos.x, ep.z - pos.z).length_squared() <= 1.2 * 1.2:
			return existing
	while barrels.size() >= MAX_BARRELS:
		barrels.pop_front()
	var barrel := {
		"id": _next_barrel_id,
		"theta": theta,
		"r": clamped_r,
		"y": BARREL_HEIGHT,
		"position": pos,
		"radius": BARREL_RADIUS,
		"alive": true,
	}
	_next_barrel_id += 1
	barrels.append(barrel)
	return barrel


func _spawn_wave_barrels(r: float = BARREL_DISTANCE) -> void:
	for theta: float in BARREL_ANGLES:
		add_barrel(theta, r)


func ring_bell(bell_index: int, tick: int) -> Dictionary:
	if bell_index < 0 or bell_index >= bells.size():
		return {}
	var bell := bells[bell_index]
	if tick < int(bell.ready_tick):
		return {}
	bell.ready_tick = tick + BELL_COOLDOWN_TICKS
	var center: Vector3 = bell.position
	var limit_sq := BELL_STUN_RADIUS * BELL_STUN_RADIUS + FIELD_EPSILON
	var count := 0
	for enemy in enemies:
		if not enemy.alive or enemy.kind in ["mini", "king"] or enemy.state == "falling":
			continue
		var enemy_pos := world_point(enemy.r, enemy.theta, 0.0)
		var dx := enemy_pos.x - center.x
		var dz := enemy_pos.z - center.z
		if dx * dx + dz * dz > limit_sq:
			continue
		enemy.stun_until = maxi(int(enemy.stun_until), tick + BELL_STUN_TICKS)
		enemy.bell_stun_until = maxi(int(enemy.bell_stun_until), tick + BELL_STUN_TICKS)
		_update_pose(enemy, tick)
		count += 1
	return {
		"kind": "bell_ring",
		"tick": tick,
		"position": center,
		"radius": BELL_STUN_RADIUS,
		"bell_index": bell_index,
		"affected": count,
		"source": "player",
	}


func spawn_enemy_projectile(kind: String, origin: Vector3, target: Vector3, theta: float, flight_ticks: int, damage: int, radius: float, tick: int, arc_height: float = PAINTBALL_ARC_HEIGHT, source_id: String = "") -> Dictionary:
	var proj := {
		"id": _next_enemy_projectile_id,
		"kind": kind,
		"alive": true,
		"born": tick,
		"land_tick": tick + maxi(1, flight_ticks),
		"origin": origin,
		"target": target,
		"position": origin,
		"theta": theta,
		"radius": radius,
		"hp": 1,
		"damage": damage,
		"arc_height": arc_height,
		"source_id": source_id,
	}
	_next_enemy_projectile_id += 1
	enemy_projectiles.append(proj)
	return proj


func has_active_enemy_projectiles() -> bool:
	for proj in enemy_projectiles:
		if proj.alive:
			return true
	return false


func consume_events() -> Array[Dictionary]:
	var events := pending_events.duplicate()
	pending_events.clear()
	return events


func consume_flip_impacts() -> Array[Dictionary]:
	var impacts_out := pending_flip_impacts.duplicate()
	pending_flip_impacts.clear()
	return impacts_out


func can_place_barricade(point: Vector3) -> bool:
	var flat := Vector3(point.x, 0.0, point.z)
	var distance := flat.length()
	var angle := absf(rad_to_deg(atan2(flat.x, -flat.z)))
	return distance >= WALL_RADIUS - FIELD_EPSILON and distance <= FAR_RADIUS + FIELD_EPSILON and angle <= 60.0 + FIELD_EPSILON


func place_barricade(id: int, point: Vector3, radius: float, duration: int, tick: int) -> void:
	point.y = 0.0
	if not can_place_barricade(point):
		return
	for index in range(barricades.size() - 1, -1, -1):
		var pile := barricades[index]
		if pile.expires <= tick or point.is_equal_approx(pile.position):
			barricades.remove_at(index)
	while barricades.size() >= max_barricades:
		barricades.pop_front()
	barricades.append({"id": id, "position": point, "radius": radius, "expires": tick + duration, "state": "solid"})


func step(tick: int) -> void:
	_last_tick = maxi(_last_tick, tick)
	for index in range(barricades.size() - 1, -1, -1):
		if barricades[index].expires <= tick:
			barricades.remove_at(index)
	for index in range(enemy_projectiles.size() - 1, -1, -1):
		if not enemy_projectiles[index].alive:
			enemy_projectiles.remove_at(index)
	for index in range(barrels.size() - 1, -1, -1):
		if not bool(barrels[index].get("alive", false)):
			barrels.remove_at(index)
	while _spawn_index < _schedule.size() and _schedule[_spawn_index].tick <= tick:
		var entry := _schedule[_spawn_index]
		if not _spawned_barrel_waves.has(entry.wave):
			_spawned_barrel_waves[entry.wave] = true
			_spawn_wave_barrels(BARREL_DISTANCE)
		wave_number = entry.wave
		_spawn("C%d-%02d" % [_level, _spawn_index + 1], entry.kind, entry.theta, FAR_RADIUS, tick, entry.wave, bool(entry.get("elite", false)))
		_spawn_index += 1

	for wave: int in _wave_last_spawn_index:
		if wave < 1 or _cleared_waves.has(wave):
			continue
		if _spawn_index <= int(_wave_last_spawn_index[wave]):
			continue
		var alive_in_wave := false
		for enemy in enemies:
			if enemy.alive and int(enemy.get("wave", 0)) == wave:
				alive_in_wave = true
				break
		if not alive_in_wave:
			_cleared_waves[wave] = true
			pending_wave_clears.append(wave)
			add_flip_charge(25, tick)

	if not complete and _spawn_index == _schedule.size():
		var kind := Campaign.boss_kind(_level)
		if kind.is_empty():
			complete = true
		elif not enemies.any(func(enemy: Dictionary) -> bool: return enemy.alive):
			boss_started = true
			boss_tick = tick
			_spawn_wave_barrels(BARREL_BOSS_DISTANCE)
			_spawn("C%d-B" % _level, kind, -20.0 if kind == "king" else 0.0, 8.0, tick)
			complete = true

	for enemy in enemies:
		if not enemy.alive or enemy.spawn_tick == tick:
			continue
		if enemy.kind == "mini" or enemy.kind == "king":
			_step_boss(enemy, tick)
		else:
			if enemy.slow_until <= tick:
				enemy.slow_factor = 1.0
			if enemy.sticky_until >= 0 and enemy.sticky_until <= tick and enemy.sticky_slow_duration > 0:
				enemy.slow_until = maxi(enemy.slow_until, tick + int(enemy.sticky_slow_duration))
				enemy.slow_factor = minf(float(enemy.slow_factor), 0.6)
				enemy.sticky_slow_duration = 0
			if _controlled(enemy, tick):
				enemy.state_since += 1
				if enemy.state_end >= 0:
					enemy.state_end += 1
			else:
				if enemy.sticky_recovery > 0 and enemy.blast_until <= tick and _glue_state(enemy.state):
					enemy.sticky_recovery -= 1
				_step_ordinary(enemy, tick)
		_update_pose(enemy, tick)

	for proj in enemy_projectiles:
		if not proj.alive:
			continue
		var duration := maxi(1, int(proj.land_tick) - int(proj.born))
		var t := clampf(float(tick - int(proj.born)) / float(duration), 0.0, 1.0)
		var origin: Vector3 = proj.origin
		var target: Vector3 = proj.target
		proj.position = origin.lerp(target, t) + Vector3.UP * float(proj.arc_height) * sin(PI * t)

	if _level >= Campaign.FLIP_LEVEL and not is_flip_running(tick) and flip_charge >= FLIP_CHARGE_MAX:
		flip_available = true


func impacts(tick: int) -> Array[Dictionary]:
	var strikes: Array[Dictionary] = []
	for enemy in enemies:
		if not enemy.alive or enemy.impact_tick < 0 or enemy.impact_tick > tick or _controlled(enemy, tick):
			continue
		var ordinary: bool = enemy.kind not in ["mini", "king"]
		var multiplier := 1.0
		var damage: int = enemy.attack_damage
		var strike_count := 1
		if ordinary:
			var prior := int(enemy.get("wall_strikes", 0))
			multiplier = 1.0 if prior <= 0 else (1.5 if prior == 1 else 2.0)
			damage = roundi(float(enemy.attack_damage) * multiplier)
			enemy.wall_strikes = prior + 1
			strike_count = enemy.wall_strikes
		strikes.append({
			"enemy": enemy, "theta": enemy.attack_theta, "kind": enemy.kind,
			"damage": damage, "strike_count": strike_count, "multiplier": multiplier,
		})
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
	for proj in enemy_projectiles:
		if not proj.alive or int(proj.land_tick) > tick:
			continue
		proj.alive = false
		var source_enemy: Dictionary = {}
		var source_id: String = proj.get("source_id", "")
		if not source_id.is_empty():
			for enemy in enemies:
				if enemy.id == source_id:
					source_enemy = enemy
					break
		strikes.append({
			"enemy": source_enemy,
			"projectile": proj,
			"projectile_kind": proj.kind,
			"theta": proj.theta,
			"kind": proj.kind,
			"damage": int(proj.damage),
			"strike_count": 1,
			"multiplier": 1.0,
		})
	return strikes


func hit(enemy: Dictionary, part: String, damage: int, tick: int) -> String:
	if not enemy.alive or part == "shield" or enemy.state == "falling":
		return "miss"
	var natural_weak: String = enemy.weak
	var weak_hit := not natural_weak.is_empty() and (part == natural_weak or part == "weak")
	if weak_hit:
		match enemy.kind:
			"D", "S", "C":
				return _kill(enemy, tick)
			"B":
				_clear_control(enemy, tick)
				_enter(enemy, "falling", tick, BALLOON_FALL_TICKS)
				_update_pose(enemy, tick)
				return "pop"
			"W":
				if enemy.state == "bugle":
					_trigger_bugler_backlash(enemy, tick)
				return _kill(enemy, tick)
			"H":
				if enemy.shielded:
					var fasteners := int(enemy.get("shoulder_fasteners", 0))
					if fasteners > 1:
						enemy.shoulder_fasteners = fasteners - 1
						_clear_control(enemy, tick)
						_enter(enemy, "stagger", tick, 18)
						_update_pose(enemy, tick)
						return "interrupt"
					enemy.shoulder_fasteners = 0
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
					var dur := roundi(float(SIDESTEP_TICKS) / 0.7) if bool(enemy.get("sidestep_slowed", false)) else SIDESTEP_TICKS
					enemy.sidestep_duration = dur
					enemy.flywheel_marks = [floori(float(dur) * 0.5)] if enemy.kind == "mini" else [floori(float(dur) * 0.33), floori(float(dur) * 0.67)]
					_enter(enemy, "sidestep", tick, dur)
					_update_pose(enemy, tick)
					return "interrupt"
				match natural_weak:
					"elbow":
						enemy.hammer = false
						enemy.attack_part = "chest"
						if not bool(enemy.get("escorts_spawned", false)):
							enemy.escorts_spawned = true
							_spawn_boss_escorts(enemy, "S", [clampf(float(enemy.theta) - 26.0, -52.0, 52.0), clampf(float(enemy.theta) + 26.0, -52.0, 52.0)], 12.0, tick)
					"left_shoulder":
						enemy.left_hammer = false
						if enemy.right_hammer and not bool(enemy.get("escorts_spawned", false)):
							enemy.escorts_spawned = true
							_spawn_boss_escorts(enemy, "B", [-28.0, 28.0], 13.0, tick)
					"right_shoulder":
						enemy.right_hammer = false
						if enemy.left_hammer and not bool(enemy.get("escorts_spawned", false)):
							enemy.escorts_spawned = true
							_spawn_boss_escorts(enemy, "B", [-28.0, 28.0], 13.0, tick)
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
		var cap := 60 + int(enemy.get("nose_extension_bonus", 0)) + int(enemy.get("trip_extension_bonus", 0))
		enemy.extension[next_part] = mini(cap, enemy.extension[next_part] + damage * 6)
		_update_pose(enemy, tick)
		return "hit"

	enemy.hp = maxi(0, enemy.hp - damage)
	if enemy.hp == 0:
		return _kill(enemy, tick)
	return "hit"


func apply_boss_nose_hit(enemy: Dictionary, level: int, tick: int) -> int:
	if not enemy.alive or enemy.kind not in ["mini", "king"] or bool(enemy.get("nose_extended_attack", false)):
		return 0
	var bonus := BOSS_NOSE_T0_EXTEND if level <= 0 else BOSS_NOSE_T1_EXTEND
	var state: String = enemy.state
	if state in ["charge", "chest_charge", "stride_three", "open_chest"]:
		enemy.state_end = int(enemy.state_end) + bonus
	else:
		var target_part: String = enemy.attack_part
		if enemy.kind == "mini":
			target_part = "chest" if not enemy.hammer else "elbow"
		elif enemy.kind == "king":
			if not enemy.left_hammer and not enemy.right_hammer:
				target_part = "pendulum"
			elif state in ["recover", "reset", "stagger"]:
				target_part = _next_shoulder(enemy)
		if target_part.is_empty():
			target_part = "elbow" if enemy.kind == "mini" else "left_shoulder"
		enemy.extension[target_part] = int(enemy.extension.get(target_part, 0)) + bonus
		enemy.nose_extension_bonus = int(enemy.get("nose_extension_bonus", 0)) + bonus
	enemy.nose_extended_attack = true
	enemy.sidestep_slowed = true
	_update_pose(enemy, tick)
	return bonus


func _spawn_boss_escorts(boss: Dictionary, kind: String, angles: Array, radius: float, tick: int) -> void:
	for index in range(angles.size()):
		var escort_id := "%s-E%d" % [boss.id, index + 1]
		_spawn(escort_id, kind, float(angles[index]), radius, tick, 0, false)
		enemies.back()["boss_escort"] = true
	total_enemies += angles.size()


func can_glue(enemy: Dictionary, tick: int) -> bool:
	return enemy.alive and _glue_state(enemy.state) and enemy.hp > 0 and enemy.sticky_recovery == 0 and enemy.blast_until <= tick and not _controlled(enemy, tick)


func can_stumble(enemy: Dictionary, tick: int) -> bool:
	return enemy.alive and enemy.state in ["walk", "compress"] and not enemy.stumble_used and enemy.blast_until <= tick and not _controlled(enemy, tick)


func spit_push(enemy: Dictionary, tick: int) -> void:
	if not enemy.alive or enemy.state not in ["walk", "rebound"] or enemy.knockback_ready > tick or enemy.blast_until > tick or _controlled(enemy, tick):
		return
	enemy.r = minf(FAR_RADIUS, enemy.r + 0.38)
	enemy.knockback_ready = tick + 18
	_update_pose(enemy, tick)


func bomb_recovery(enemy: Dictionary, tick: int) -> void:
	if enemy.alive and enemy.hp > 0:
		_clear_control(enemy, tick)
		enemy.blast_until = tick + 18


func reset_wall_strikes(enemy: Dictionary) -> void:
	enemy["wall_strikes"] = 0


func is_flip_running(tick: int) -> bool:
	return _flip_tick >= 0 and tick >= _flip_tick and tick <= _flip_tick + 150


func add_flip_charge(amount: int, tick: int = -1) -> void:
	if _level < Campaign.FLIP_LEVEL or amount <= 0:
		return
	var gained := roundi(float(amount) * flip_charge_multiplier)
	flip_charge = mini(FLIP_CHARGE_MAX, flip_charge + gained)
	var check_tick := tick if tick >= 0 else _last_tick
	if not is_flip_running(check_tick):
		flip_available = flip_charge >= FLIP_CHARGE_MAX


func consume_wave_clears() -> Array[int]:
	var cleared := pending_wave_clears.duplicate()
	pending_wave_clears.clear()
	return cleared


func activate_flip(side: int, tick: int) -> bool:
	if not flip_available or side not in [-1, 1]:
		return false
	flip_charge = 0
	flip_available = false
	_flip_tick = tick
	_flip_side = side
	_last_tick = maxi(_last_tick, tick)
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
		var catapults: Array[Dictionary] = []
		if age == 0:
			for index in range(barricades.size() - 1, -1, -1):
				var pile := barricades[index]
				var pos: Vector3 = pile.position
				var pile_r := Vector2(pos.x, pos.z).length()
				if pile_r < WALL_RADIUS - FIELD_EPSILON or pile_r > 9.0 + FIELD_EPSILON:
					continue
				var pile_theta := rad_to_deg(atan2(pos.x, -pos.z))
				if pile_theta < -60.0 - FIELD_EPSILON or pile_theta > 60.0 + FIELD_EPSILON:
					continue
				var clamped_theta := clampf(pile_theta, -60.0, 60.0)
				if mini(5, floori((clamped_theta + 60.0) / 20.0)) != section:
					continue
				catapults.append({"id": pile.id, "origin": pos, "theta": clamped_theta, "section": section})
				barricades.remove_at(index)
			catapults.reverse()
			for enemy in enemies:
				if not enemy.alive or enemy.hp <= 0 or enemy.kind == "B" or int(enemy.get("last_flip_tick", -1)) == _flip_tick or enemy.r < WALL_RADIUS or enemy.r > 9.0:
					continue
				var theta: float = enemy.theta
				if theta < -60.0 or theta > 60.0 or mini(5, floori((theta + 60.0) / 20.0)) != section:
					continue
				if enemy.impact_tick >= tick and enemy.impact_tick - tick <= SAVE_WINDOW_TICKS:
					saved.append({"enemy": enemy, "theta": theta, "kind": enemy.kind})
				affected.append(enemy)
				enemy.last_flip_tick = _flip_tick
				reset_wall_strikes(enemy)
				_clear_control(enemy, tick)
				_enter(enemy, "flip", tick, FLIGHT_TICKS)
				_update_pose(enemy, tick)
		changed.append({"section": section, "age": age, "angle": angle, "affected": affected, "saved": saved, "catapults": catapults})
	return changed


func check_mud_slicks(tick: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if barricades.is_empty():
		return events
	var slicks: Array[Dictionary] = []
	for pile in barricades:
		if pile.get("state", "solid") == "slick" and int(pile.expires) > tick:
			slicks.append(pile)
	if slicks.is_empty():
		return events
	for enemy in enemies:
		if not enemy.alive or enemy.kind not in ["D", "S", "H", "C", "W"]:
			continue
		if enemy.state in ["slip", "flip", "falling"] or _controlled(enemy, tick) or int(enemy.get("slip_ready", -1)) > tick:
			continue
		var pos := world_point(enemy.r, enemy.theta, 0.0)
		for pile in slicks:
			var center: Vector3 = pile.position
			var dx := pos.x - center.x
			var dz := pos.z - center.z
			var limit := float(pile.radius) + 0.05
			if dx * dx + dz * dz > limit * limit + FIELD_EPSILON:
				continue
			var had_save: bool = enemy.impact_tick >= tick and enemy.impact_tick - tick <= SAVE_WINDOW_TICKS
			var save_theta: float = enemy.attack_theta
			_clear_control(enemy, tick)
			reset_wall_strikes(enemy)
			enemy.r = minf(FAR_RADIUS, float(enemy.r) + slick_knockback)
			enemy.y = 0.0
			var killed := false
			if slick_damage > 0:
				enemy.hp = maxi(0, enemy.hp - slick_damage)
				if enemy.hp == 0:
					_kill(enemy, tick)
					killed = true
			if not killed:
				_enter(enemy, "slip", tick, 36)
				enemy.slip_ready = tick + 90
				_update_pose(enemy, tick)
			var first_slip := not bool(enemy.get("slipped_once", false))
			if first_slip:
				enemy.slipped_once = true
			events.append({
				"kind": "slip",
				"tick": tick,
				"enemy": enemy,
				"position": world_point(enemy.r, enemy.theta, 0.0),
				"barricade_id": pile.id,
				"first_slip": first_slip,
				"damage": slick_damage,
				"killed": killed,
				"source": "player",
			})
			if had_save:
				events.append({"kind": "save", "tick": tick, "theta": save_theta, "enemy": enemy})
			break
	return events


func _spawn(id: String, kind: String, theta: float, radius: float, tick: int, wave: int = 0, elite: bool = false) -> void:
	var hp: int = INITIAL_HP[kind]
	var scaled_hp := hp + floori((_level - 1) / (5.0 if kind == "H" else 6.0)) if hp > 0 else hp
	if elite and hp > 0:
		scaled_hp = 14 if kind == "H" else ceili(float(scaled_hp) * 1.5)
	var enemy := {
		"id": id, "kind": kind, "r": radius, "theta": theta, "y": 0.0, "hp": scaled_hp,
		"alive": true, "spawn_tick": tick, "death_tick": -1, "wave": wave,
		"elite": elite, "shoulder_fasteners": 2 if (elite and kind == "H") else 0,
		"weak": "", "weak_center": Vector3.ZERO, "weak_radius": 0.0,
		"impact_tick": -1, "attack_theta": theta, "attack_part": "", "threat_theta": theta,
		"attack_damage": WALL_DAMAGE[kind] + (floori((_level - 1) / 4.0) * 3 if hp > 0 else 0),
		"wall_strikes": 0,
		"threat_charging": false, "tilt": 0.0,
		"scored_hit": false, "scored_kill": false,
		"shielded": kind == "H", "shield_closed": kind == "H",
		"hammer": kind == "mini", "left_hammer": kind == "king", "right_hammer": kind == "king",
		"extension": {"elbow": 0, "chest": 0, "left_shoulder": 0, "right_shoulder": 0, "pendulum": 0},
		"sticky_until": -1, "sticky_recovery": 0, "sticky_slow_duration": 0,
		"slow_until": -1, "slow_factor": 1.0,
		"haste_until": -1, "bell_stun_until": -1,
		"bugle_ready": tick,
		"stun_until": -1, "stumble_until": -1,
		"blast_until": -1, "stumble_used": false, "follow_up_used": false,
		"knockback_ready": tick, "last_flip_tick": -1,
		"slip_ready": -1, "slipped_once": false,
		"bob_age": 0,
	}
	match kind:
		"S":
			_enter(enemy, "compress", tick, SPRING_PRESS_TICKS)
		"B":
			enemy.y = BALLOON_BASE_Y
			_enter(enemy, "fly", tick)
		"mini", "king":
			enemy.fasteners = {"elbow": 3} if kind == "mini" else {"left_shoulder": 2, "right_shoulder": 2}
			enemy.attack_part = "elbow" if kind == "mini" else "left_shoulder"
			enemy.nose_extended_attack = false
			enemy.sidestep_slowed = false
			enemy.tripped_rush = false
			enemy.trip_stagger = false
			enemy.sidestep_duration = SIDESTEP_TICKS
			enemy.flywheel_marks = []
			enemy.escorts_spawned = false
			enemy.nose_extension_bonus = 0
			enemy.trip_extension_bonus = 0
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
	if enemy.kind in ["mini", "king"]:
		if state in ["recover", "chest_recover", "rush_recover"]:
			enemy.nose_extended_attack = false
		elif state in ["prep", "open_chest", "advance", "doors", "stride_one"] and int(enemy.get("nose_extension_bonus", 0)) == 0:
			enemy.nose_extended_attack = false
		if state in ["chest_recover", "rush_recover"]:
			enemy.tripped_rush = false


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
	enemy.sticky_slow_duration = 0
	enemy.stun_until = -1
	enemy.bell_stun_until = -1
	enemy.stumble_until = -1


func _glue_state(state: String) -> bool:
	return state in ["walk", "compress", "charge", "fly", "mortar_wait", "mortar_charge", "bugle"]


func _trigger_bugler_buff(enemy: Dictionary, tick: int) -> void:
	var pos := world_point(enemy.r, enemy.theta, 0.0)
	var limit_sq := BUGLER_AURA_RADIUS * BUGLER_AURA_RADIUS + FIELD_EPSILON
	var count := 0
	for other in enemies:
		if not other.alive or other.id == enemy.id or other.kind in ["mini", "king"] or other.state == "falling":
			continue
		var other_pos := world_point(other.r, other.theta, 0.0)
		var dx := other_pos.x - pos.x
		var dz := other_pos.z - pos.z
		if dx * dx + dz * dz > limit_sq:
			continue
		other.haste_until = maxi(int(other.haste_until), tick + BUGLER_HASTE_TICKS)
		other.slow_until = -1
		other.slow_factor = 1.0
		count += 1
	pending_events.append({
		"kind": "bugler_buff",
		"tick": tick,
		"position": world_point(enemy.r, enemy.theta, enemy.y + 1.45),
		"radius": BUGLER_AURA_RADIUS,
		"enemy": enemy,
		"affected": count,
	})


func _trigger_bugler_backlash(enemy: Dictionary, tick: int) -> void:
	var pos := world_point(enemy.r, enemy.theta, 0.0)
	var limit_sq := BUGLER_AURA_RADIUS * BUGLER_AURA_RADIUS + FIELD_EPSILON
	var count := 0
	for other in enemies:
		if not other.alive or other.id == enemy.id or other.kind in ["mini", "king"] or other.state == "falling":
			continue
		var other_pos := world_point(other.r, other.theta, 0.0)
		var dx := other_pos.x - pos.x
		var dz := other_pos.z - pos.z
		if dx * dx + dz * dz > limit_sq:
			continue
		other.stun_until = maxi(int(other.stun_until), tick + BUGLER_BACKLASH_STUN_TICKS)
		if other.state in ["charge", "shield_lift", "bugle", "mortar_charge"]:
			if other.kind == "S":
				_enter(other, "compress", tick, SPRING_PRESS_TICKS)
			elif other.kind == "B":
				_enter(other, "fly", tick)
			elif other.kind == "C":
				_enter(other, "mortar_wait", tick, MORTAR_WAIT_TICKS)
			else:
				_enter(other, "walk", tick)
		_update_pose(other, tick)
		count += 1
	pending_events.append({
		"kind": "bugler_backlash",
		"tick": tick,
		"position": world_point(enemy.r, enemy.theta, enemy.y + 1.45),
		"radius": BUGLER_AURA_RADIUS,
		"enemy": enemy,
		"affected": count,
		"source": "player",
	})


func _approach_radius(enemy: Dictionary, distance: float) -> float:
	var next_radius: float = enemy.r - distance
	if enemy.kind == "B" or barricades.is_empty():
		return next_radius
	var lane := world_point(1.0, enemy.theta, 0.0)
	for pile in barricades:
		if pile.get("state", "solid") != "solid":
			continue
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
	if enemy.kind == "B" and enemy.state in ["fly", "charge", "rebound"]:
		enemy.bob_age = int(enemy.get("bob_age", 0)) + 1
		enemy.y = BALLOON_BASE_Y + BALLOON_BOB_AMP * sin(float(enemy.bob_age) * BALLOON_BOB_RATE)
	match enemy.state:
		"fly":
			var speed: float = BASE_SPEED["B"] + (_level - 1) * 0.025
			if int(enemy.get("haste_until", -1)) > tick:
				speed *= 1.5
			if enemy.slow_until > tick:
				speed *= float(enemy.slow_factor)
			var next_radius := _approach_radius(enemy, speed / 60.0)
			var reached_wall: bool = next_radius <= WALL_RADIUS + 0.000001 and next_radius < enemy.r
			enemy.r = maxf(WALL_RADIUS, next_radius)
			if reached_wall:
				enemy.r = WALL_RADIUS
				_enter(enemy, "charge", tick, BALLOON_CHARGE_TICKS)
		"falling":
			var t := clampf(float(elapsed) / float(BALLOON_FALL_TICKS), 0.0, 1.0)
			enemy.y = lerpf(float(enemy.start_y), 0.0, t * t)
			if tick >= enemy.state_end:
				enemy.y = 0.0
				var landing_pos := world_point(enemy.r, enemy.theta, 0.0)
				_kill(enemy, tick)
				var hit_enemies: Array[Dictionary] = []
				var killed_enemies: Array[Dictionary] = []
				for other in enemies:
					if not other.alive or other.kind in ["B", "mini", "king"]:
						continue
					var other_pos := world_point(other.r, other.theta, 0.0)
					var dx := other_pos.x - landing_pos.x
					var dz := other_pos.z - landing_pos.z
					if dx * dx + dz * dz > BALLOON_DROP_RADIUS * BALLOON_DROP_RADIUS + FIELD_EPSILON:
						continue
					other.hp = maxi(0, other.hp - BALLOON_DROP_DAMAGE)
					hit_enemies.append(other)
					if other.hp == 0:
						_kill(other, tick)
						killed_enemies.append(other)
				pending_events.append({
					"kind": "balloon_drop",
					"tick": tick,
					"position": landing_pos,
					"radius": BALLOON_DROP_RADIUS,
					"enemy": enemy,
					"hits": hit_enemies.size(),
					"kills": killed_enemies.size(),
					"hit_enemies": hit_enemies,
					"killed_enemies": killed_enemies,
					"source": "player",
				})
		"walk", "jump":
			if enemy.kind == "W" and enemy.r <= BUGLER_STOP_RADIUS + FIELD_EPSILON and tick >= int(enemy.get("bugle_ready", 0)):
				_enter(enemy, "bugle", tick, BUGLER_DURATION_TICKS)
				return
			var speed: float = BASE_SPEED[enemy.kind] + (_level - 1) * 0.025
			if int(enemy.get("haste_until", -1)) > tick:
				speed *= 1.5
			if enemy.slow_until > tick:
				speed *= float(enemy.slow_factor)
			var next_radius := _approach_radius(enemy, speed / 60.0)
			if enemy.kind == "W" and enemy.r > BUGLER_STOP_RADIUS + FIELD_EPSILON and next_radius <= BUGLER_STOP_RADIUS + FIELD_EPSILON and tick >= int(enemy.get("bugle_ready", 0)):
				enemy.r = BUGLER_STOP_RADIUS
				_enter(enemy, "bugle", tick, BUGLER_DURATION_TICKS)
				return
			if enemy.kind == "C":
				if enemy.r <= MORTAR_STOP_RADIUS + FIELD_EPSILON:
					_enter(enemy, "mortar_charge", tick, MORTAR_CHARGE_TICKS)
				elif next_radius <= MORTAR_STOP_RADIUS + FIELD_EPSILON:
					enemy.r = MORTAR_STOP_RADIUS
					_enter(enemy, "mortar_charge", tick, MORTAR_CHARGE_TICKS)
				else:
					enemy.r = next_radius
				return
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
		"bugle":
			if tick >= enemy.state_end:
				_trigger_bugler_buff(enemy, tick)
				enemy.bugle_ready = tick + BUGLER_COOLDOWN_TICKS
				_enter(enemy, "walk", tick)
		"mortar_wait":
			if tick >= enemy.state_end:
				_enter(enemy, "mortar_charge", tick, MORTAR_CHARGE_TICKS)
		"mortar_charge":
			if tick >= enemy.state_end:
				var muzzle := world_point(enemy.r - 0.18, enemy.theta, enemy.y + 1.55)
				var target := world_point(4.5, enemy.theta, FRONT_WALL_HEIGHT)
				spawn_enemy_projectile("paintball", muzzle, target, enemy.theta, PAINTBALL_FLIGHT_TICKS, enemy.attack_damage, PAINTBALL_RADIUS, tick, PAINTBALL_ARC_HEIGHT, enemy.id)
				_enter(enemy, "mortar_wait", tick, MORTAR_WAIT_TICKS)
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
			var distance := 0.9 if enemy.kind in ["S", "B"] else 0.6
			enemy.r = minf(FAR_RADIUS, enemy.r + distance / FLIGHT_TICKS)
			if tick >= enemy.state_end:
				if enemy.kind == "S":
					_enter(enemy, "land", tick, 12)
				elif enemy.kind == "B":
					_enter(enemy, "fly", tick)
				else:
					_enter(enemy, "reset", tick, 36)
		"reset", "stagger":
			if tick >= enemy.state_end:
				_enter(enemy, "walk", tick)
		"slip":
			if tick >= enemy.state_end:
				if enemy.kind == "S":
					_enter(enemy, "compress", tick, SPRING_PRESS_TICKS)
				else:
					_enter(enemy, "walk", tick)
		"flip":
			var t := clampf(float(elapsed) / FLIGHT_TICKS, 0.0, 1.0)
			enemy.r = lerpf(enemy.start_r, minf(FAR_RADIUS, enemy.start_r + 3.0), t)
			enemy.y = enemy.start_y * (1.0 - t) + 0.9 * sin(PI * t)
			if tick >= enemy.state_end:
				enemy.y = 0.0
				if flip_landing_damage > 0:
					var result := hit(enemy, "body", flip_landing_damage, tick)
					if result != "miss":
						pending_flip_impacts.append({"enemy": enemy, "result": result, "tick": tick, "damage": flip_landing_damage})
					if not enemy.alive:
						return
				if enemy.kind == "S":
					_enter(enemy, "compress", tick, SPRING_PRESS_TICKS)
				else:
					_enter(enemy, "walk", tick)


func _next_shoulder(enemy: Dictionary) -> String:
	if enemy.left_hammer and (not enemy.right_hammer or enemy.attack_part == "right_shoulder"):
		return "left_shoulder"
	return "right_shoulder"


func _check_boss_rush_trip(enemy: Dictionary, tick: int) -> bool:
	if bool(enemy.get("tripped_rush", false)) or barricades.is_empty():
		return false
	var rush_state: bool = (enemy.kind == "mini" and enemy.state in ["advance", "chest_charge"]) or (enemy.kind == "king" and enemy.state in ["stride_one", "stride_two"])
	if not rush_state:
		return false
	var lane := world_point(1.0, enemy.theta, 0.0)
	var seg_min := WALL_RADIUS
	var seg_max := float(enemy.r) + 0.6
	for index in range(barricades.size()):
		var pile := barricades[index]
		if int(pile.expires) <= tick:
			continue
		var center := Vector3(pile.position.x, 0.0, pile.position.z)
		var clamped_along := clampf(center.dot(lane), seg_min, seg_max)
		var closest := lane * clamped_along
		var limit := float(pile.radius) + 0.9
		if center.distance_squared_to(closest) > limit * limit + FIELD_EPSILON:
			continue
		var had_save: bool = enemy.impact_tick >= tick and enemy.impact_tick - tick <= SAVE_WINDOW_TICKS
		var save_theta: float = enemy.attack_theta
		barricades.remove_at(index)
		enemy.tripped_rush = true
		enemy.trip_stagger = true
		var part := "chest" if enemy.kind == "mini" else "pendulum"
		enemy.extension[part] = int(enemy.extension.get(part, 0)) + BOSS_TRIP_EXTEND_TICKS
		enemy.trip_extension_bonus = int(enemy.get("trip_extension_bonus", 0)) + BOSS_TRIP_EXTEND_TICKS
		_enter(enemy, "stagger", tick, BOSS_TRIP_STAGGER_TICKS)
		pending_events.append({
			"kind": "boss_trip",
			"tick": tick,
			"position": pile.position,
			"enemy": enemy,
			"barricade_id": pile.id,
			"extended_ticks": BOSS_TRIP_EXTEND_TICKS,
			"source": "player",
		})
		if had_save:
			pending_events.append({"kind": "save", "tick": tick, "theta": save_theta, "enemy": enemy})
		return true
	return false


func _step_boss(enemy: Dictionary, tick: int) -> void:
	if _check_boss_rush_trip(enemy, tick):
		return
	if enemy.state == "entrance" or enemy.state == "advance":
		var elapsed: int = tick - enemy.state_since
		var target_r := 6.8 if enemy.state == "entrance" else 5.4
		enemy.r = lerpf(enemy.start_r, target_r, clampf(elapsed / 120.0, 0.0, 1.0))
	elif enemy.state == "sidestep":
		var dur := maxi(1, int(enemy.get("sidestep_duration", SIDESTEP_TICKS)))
		var elapsed: int = tick - enemy.state_since
		var progress := smoothstep(0.0, float(dur), float(elapsed))
		enemy.theta = lerpf(enemy.start_theta, enemy.target_theta, progress)
		var marks: Array = enemy.get("flywheel_marks", [])
		if elapsed in marks:
			var muzzle := world_point(enemy.r - 0.5, enemy.theta, 2.3)
			var target := world_point(4.5, enemy.theta, FRONT_WALL_HEIGHT)
			spawn_enemy_projectile("flywheel", muzzle, target, enemy.theta, BOSS_FLYWHEEL_FLIGHT_TICKS, BOSS_FLYWHEEL_DAMAGE, BOSS_FLYWHEEL_RADIUS, tick, BOSS_FLYWHEEL_ARC_HEIGHT, enemy.id)
	enemy.attack_theta = enemy.theta
	if tick < enemy.state_end:
		return

	match enemy.state:
		"entrance":
			_enter(enemy, "prep", tick, 60)
		"sidestep":
			if int(enemy.get("sidestep_duration", SIDESTEP_TICKS)) > SIDESTEP_TICKS:
				enemy.sidestep_slowed = false
			enemy.sidestep_duration = SIDESTEP_TICKS
			enemy.flywheel_marks = []
			_enter(enemy, "prep", tick, 60)
		"prep":
			var part: String = enemy.attack_part
			_enter(enemy, "charge", tick, HAMMER_CHARGE_TICKS + enemy.extension[part])
			enemy.extension[part] = 0
			enemy.nose_extension_bonus = 0
			enemy.trip_extension_bonus = 0
		"charge":
			_enter(enemy, "slam", tick, HAMMER_SLAM_TICKS)
		"recover":
			_enter(enemy, "reset", tick, 60)
		"reset":
			if enemy.kind == "king":
				enemy.attack_part = _next_shoulder(enemy)
			_enter(enemy, "prep", tick, 60)
		"stagger":
			var from_trip: bool = bool(enemy.get("trip_stagger", false))
			enemy.trip_stagger = false
			if enemy.kind == "mini":
				_enter(enemy, "open_chest", tick, 150 + enemy.extension.chest)
				enemy.extension.chest = 0
				enemy.nose_extension_bonus = 0
				enemy.trip_extension_bonus = 0
			elif from_trip:
				enemy.attack_part = "pendulum"
				_enter(enemy, "stride_three", tick, 120 + enemy.extension.pendulum)
				enemy.extension.pendulum = 0
				enemy.nose_extension_bonus = 0
				enemy.trip_extension_bonus = 0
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
			enemy.nose_extension_bonus = 0
			enemy.trip_extension_bonus = 0
		"doors", "rush_recover":
			_enter(enemy, "stride_one", tick, 60)
		"stride_one":
			_enter(enemy, "stride_two", tick, 60)
		"stride_two":
			_enter(enemy, "stride_three", tick, 120 + enemy.extension.pendulum)
			enemy.extension.pendulum = 0
			enemy.nose_extension_bonus = 0
			enemy.trip_extension_bonus = 0


func _update_pose(enemy: Dictionary, tick: int) -> void:
	enemy.weak = ""
	enemy.weak_center = Vector3.ZERO
	enemy.weak_radius = 0.0
	enemy.impact_tick = -1
	enemy.threat_charging = false
	var bell_stunned: bool = int(enemy.get("bell_stun_until", -1)) > tick
	enemy.shield_closed = enemy.shielded and enemy.state not in ["charge", "slip"] and not bell_stunned
	if not enemy.alive:
		return
	var state: String = enemy.state
	var weak_local := Vector3.ZERO
	match enemy.kind:
		"D":
			if state == "charge" or state == "slip" or bell_stunned:
				enemy.weak = "chest"
				enemy.weak_radius = 0.23
				weak_local = Vector3(0.0, 1.45, 0.30)
		"S":
			if state == "charge" or state == "compress" or state == "slip" or bell_stunned:
				enemy.weak = "chin"
				enemy.weak_radius = 0.23
				weak_local = Vector3(0.0, 1.45, 0.30)
		"H":
			if state == "charge" or state == "slip" or bell_stunned:
				enemy.weak = "shoulder"
				enemy.weak_radius = 0.22
				weak_local = Vector3(0.24, 1.60, 0.30)
		"B":
			if state != "falling":
				enemy.weak = "balloon"
				enemy.weak_radius = 0.38
				weak_local = Vector3(0.0, 1.10, 0.0)
		"C":
			if state == "mortar_charge" or state == "slip" or bell_stunned:
				enemy.weak = "breech"
				enemy.weak_radius = 0.25
				weak_local = Vector3(0.0, 1.32, 0.34)
		"W":
			if state == "bugle" or state == "charge" or state == "slip" or bell_stunned:
				enemy.weak = "horn"
				enemy.weak_radius = 0.25
				weak_local = Vector3(0.0, 1.56, 0.42)
		"mini":
			if state == "charge" or state == "slam":
				enemy.weak = "elbow"
				enemy.weak_radius = 0.28
				weak_local = Vector3(0.52, 2.10, 0.90)
			elif state == "open_chest" or state == "chest_charge":
				enemy.weak = "chest"
				enemy.weak_radius = 0.28
				weak_local = Vector3(0.0, 1.75, 0.90)
		"king":
			if state == "charge" or state == "slam":
				enemy.weak = enemy.attack_part
				enemy.weak_radius = 0.28
				var x := -0.70 if enemy.attack_part == "left_shoulder" else 0.70
				weak_local = Vector3(x, 2.35, 0.90)
			elif state == "stride_three":
				enemy.weak = "pendulum"
				enemy.weak_radius = 0.28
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
	enemy.threat_charging = enemy.impact_tick >= 0 or state == "mortar_charge"
