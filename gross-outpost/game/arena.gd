extends Node3D

const Art = preload("res://arena_art.gd")
const Encounters = preload("res://encounters.gd")
const Sound = preload("res://arena_audio.gd")
const REACTION_ORDER := {"impact": 0, "hit": 1, "stumble": 2, "follow_up": 2, "blast_recovery": 2, "sticky": 3, "interrupt": 4, "detach": 4, "kill": 5}
const WEAPON_COLORS := [Art.SPIT, Art.NOSE, Art.BOMB, Art.CREAM]

var art := Art.new()
var sound := Sound.new()
var world: Node3D
var action: Node3D
var sections: Array
var camera: Camera3D
var first_person: Node3D
var face: Node3D
var upper_lip: Node3D
var cheeks: Array[MeshInstance3D] = []
var mouth_anchor: Node3D
var hands: Array[Dictionary] = []
var enemies_seen := {}
var flights := {}
var flight_starts := {}
var barricade_models: Dictionary[int, Node3D] = {}
var effects: Array[Dictionary] = []
var reactions := {}
var decorations := {}
var section_flips := {}
var save_lights := {}
var warning_sections := {}
var mercenary: Node3D
var wall_health := Encounters.WALL_MAX_HP
var reduced_motion := false
var tick_now := 0
var equipped := 0
var old_equipped := 0
var equip_tick := -99
var prep_tick := -99
var fire_tick := -99
var prep_slot := -1
var reload_tick := -99
var is_ready := true
var shot_offsets: Array = [3]
var outcome := ""

func _ready() -> void:
	world = art.node(self)
	world.name = "Workshop"
	action = art.node(self)
	action.name = "CombatFeedback"
	sections = art.world(world)
	add_child(sound)
	set_flip_available(false)

func set_level(level: int) -> void:
	art.set_level(level)

func set_camera(value: Camera3D) -> void:
	camera = value
	first_person = art.node(camera)
	first_person.name = "FirstPerson"
	face = art.node(first_person)
	face.scale = Vector3.ONE * 0.86
	upper_lip = art.node(face)
	art.shape(upper_lip, "ball", Vector3(0, -0.025, -0.019), Vector3(0.134, 0.054, 0.116), Art.SKIN, true)
	art.shape(upper_lip, "ball", Vector3(0, -0.023, -0.069), Vector3(0.111, 0.037, 0.055), Color("#a95a50"), true)
	art.shape(upper_lip, "ball", Vector3(0, -0.012, -0.063), Vector3(0.142, 0.038, 0.062), Color("#e68b74"), true)
	var rim := art.ring(upper_lip, Vector3(0, 0.006, -0.087), 0.014, 0.029, Color("#b8524f"), true)
	rim.scale = Vector3(1.22, 1, 0.85)
	rim.rotation.x = 0.30
	art.shape(rim, "ball", Vector3.ZERO, Vector3(0.032, 0.009, 0.032), Color("#6a373b"), true)
	mouth_anchor = art.node(upper_lip, Vector3(0, -0.020, -0.097))
	for side in [-1.0, 1.0]:
		cheeks.append(art.shape(face, "ball", Vector3(side * 0.055, -0.032, 0.016), Vector3(0.093, 0.066, 0.089), Art.SKIN, true))
		var crest := art.shape(upper_lip, "ball", Vector3(side * 0.025, 0.002, -0.065), Vector3(0.069, 0.016, 0.040), Color("#c57565"))
		crest.rotation.y = -side * 0.32
	for slot in [1, 2]:
		var hand := art.node(first_person)
		var base := art.node(hand)
		var fingers := []
		art.shape(base, "ball", Vector3(-0.009, -0.051, -0.009), Vector3(0.075, 0.105, 0.054), Art.SKIN, true)
		art.shape(base, "ball", Vector3(0.010, -0.067, 0.019), Vector3(0.072, 0.070, 0.028), Art.SKIN_SHADE, true)
		art.shape(base, "ball", Vector3(0.023, -0.103, -0.012), Vector3(0.077, 0.103, 0.054), Art.SKIN_LIGHT, true)
		for digit in 4:
			var finger := art.node(hand, Vector3((digit - 1.5) * 0.015, -0.012 - digit * 0.006, 0))
			var length := (0.081 if digit == 0 else 0.044 - digit * 0.004) if slot == 1 else (0.056 - digit * 0.004)
			var tip := art.shape(finger, "ball", Vector3(0, length * 0.19, 0), Vector3(0.023, length, 0.025), Art.SKIN_LIGHT if digit <= 1 else Art.SKIN, true)
			tip.rotation.z = 0.09 * digit
			fingers.append(finger)
		var thumb := art.shape(hand, "ball", Vector3(-0.031, -0.016, 0.016), Vector3(0.027, 0.058, 0.032), Art.SKIN_SHADE, true)
		thumb.rotation.z = -0.65
		var anchor := art.node(hand)
		var ammunition := art.projectile(anchor, slot, 0.036 if slot == 2 else 0.022, true)
		hands.append({"root": hand, "base": base, "fingers": fingers, "thumb": thumb, "anchor": anchor, "ammo": ammunition})
	_update_body()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value

func set_equipped(slot: int, ready: bool) -> void:
	if equipped != slot:
		old_equipped = equipped
		equipped = slot
		equip_tick = tick_now
	if ready and not is_ready:
		reload_tick = tick_now
	is_ready = ready

func set_paused(value: bool) -> void:
	sound.set_paused(value)

func set_wall_health(remaining: int) -> void:
	wall_health = remaining

func set_flip_available(value: bool) -> void:
	for section: Dictionary in sections:
		section.board.visible = value

func set_mercenary(side: int) -> void:
	if is_instance_valid(mercenary):
		mercenary.queue_free()
	if side == 0:
		return
	mercenary = art.node(action, art.polar(3.2, side * 38.0))
	mercenary.rotation.y = -deg_to_rad(side * 38.0) + PI
	art.shape(mercenary, "octagon", Vector3(0, 0.28, 0), Vector3(0.34, 0.55, 0.36), Art.DEEP_TEAL)
	art.shape(mercenary, "ball", Vector3(0, 0.74, 0), Vector3(0.50, 0.67, 0.45), Art.TEAL)
	art.shape(mercenary, "ball", Vector3(0, 1.30, 0), Vector3(0.40, 0.46, 0.38), Art.CREAM)
	art.shape(mercenary, "pipe", Vector3(0, 1.48, 0), Vector3(0.55, 0.068, 0.54), Art.DEEP_TEAL)
	art.shape(mercenary, "ball", Vector3(0, 1.52, 0), Vector3(0.40, 0.23, 0.39), Art.TEAL)
	art.bar(mercenary, Vector3(0.22, 0.92, 0.14), Vector3(0.30, 1.25, 0.42), 0.11, Art.BRASS)

func reset() -> void:
	for child in action.get_children():
		child.queue_free()
	for section: Dictionary in sections:
		section.crack.hide()
		section.tile.position.y = 0.0
		section.board.rotation.x = 0.0
		section.panel.rotation.x = 0.0
		section.flag.rotation.z = 0.0
		section.lamp.rotation.x = 0.0
		section.chain.rotation.z = 0.0
		section.bulb.material_override = art.material(Art.CREAM, true)
	enemies_seen.clear()
	flights.clear()
	flight_starts.clear()
	barricade_models.clear()
	effects.clear()
	reactions.clear()
	decorations.clear()
	section_flips.clear()
	save_lights.clear()
	warning_sections.clear()
	mercenary = null
	tick_now = 0
	equip_tick = -99
	equipped = 0
	old_equipped = 0
	prep_tick = -99
	fire_tick = -99
	prep_slot = -1
	reload_tick = -99
	is_ready = true
	outcome = ""
	set_flip_available(false)
	set_wall_health(Encounters.WALL_MAX_HP)
	sound.reset()
	_update_body()

func sync(field: Encounters, projectiles: Array, tick: int) -> void:
	tick_now = tick
	_update_body()
	warning_sections.clear()
	for enemy: Dictionary in field.enemies:
		if outcome.is_empty() and enemy.alive and enemy.kind in ["mini", "king"] and enemy.get("threat_charging", false):
			warning_sections[_section(enemy.threat_theta)] = true
		_update_enemy(enemy)
	_update_flights(projectiles)
	if not field.barricades.is_empty() or not barricade_models.is_empty():
		_update_barricades(field.barricades)
	_update_effects()
	_update_wall()
	sound.sync(tick, camera)

func _update_barricades(barricades: Array[Dictionary]) -> void:
	var visible_ids: Array[int] = []
	for pile in barricades:
		var remaining: int = pile.expires - tick_now
		if remaining <= 0:
			continue
		visible_ids.append(pile.id)
		var radius: float = pile.radius
		if not barricade_models.has(pile.id):
			var center: Vector3 = pile.position
			var outer_edge := center.length() + radius
			var inner_edge := maxf(Encounters.WALL_RADIUS, center.length() - radius)
			var depth := (outer_edge - inner_edge) * 0.5
			var mound := art.projectile(action, 2, 1.0, true)
			mound.rotation.y = atan2(-center.x, -center.z)
			mound.scale = Vector3(radius, 1.0, depth)
			mound.position = center.normalized() * (outer_edge - depth)
			barricade_models[pile.id] = mound
		var model := barricade_models[pile.id]
		var height := (0.48 + radius * 0.14) * smoothstep(0.0, 18.0, remaining)
		model.scale.y = height
		model.position.y = 0.89 * height
	for id: int in barricade_models.keys():
		if id not in visible_ids:
			barricade_models[id].queue_free()
			barricade_models.erase(id)

func present(events: Array, tick: int) -> void:
	tick_now = tick
	var selected := {}
	var accepted_contacts := {}
	for event: Dictionary in events:
		var kind: String = event.kind
		if event.has("enemy") and event.enemy is Dictionary and event.enemy.has("id") and REACTION_ORDER.has(kind):
			var id: String = event.enemy.id
			if not selected.has(id) or REACTION_ORDER[kind] > REACTION_ORDER[selected[id].kind]:
				selected[id] = event
			if kind != "impact":
				accepted_contacts[id] = true
	for event: Dictionary in events:
		var kind: String = event.kind
		match kind:
			"prepare":
				prep_tick = tick
				prep_slot = event.slot
				shot_offsets = event.offsets
				equip_tick = tick - 12
				sound.cue("prepare", Vector3.ZERO, true)
			"fire":
				var slot: int = event.slot
				var start: Vector3 = event.origin
				if not event.jump:
					fire_tick = tick
					_update_body()
					start = _muzzle(slot, event.origin)
				flight_starts[event.id] = start
				sound.cue("jump" if event.jump else ["spit", "flick", "throw"][slot], event.position, not event.jump)
			"impact":
				var slot: int = event.slot
				var position: Vector3 = event.position
				var direction: Vector3 = event.direction
				var flight: Dictionary = flights.get(event.get("id", -1), {})
				if not flight.is_empty() and is_instance_valid(flight.trail):
					_position_trail(flight, position, direction, flight.distance, flight.radius)
				if slot != 2:
					var accepted := accepted_contacts.has(event.enemy.get("id", "")) if event.enemy is Dictionary else false
					_splash(position, direction, slot, slot == 1 and not accepted and not event.enemy.is_empty(), event.get("weak", false))
					if not accepted:
						sound.cue("splash", position)
			"blast":
				_blast(event.position, event.radius)
			"flip":
				var section: int = event.section
				if event.get("age", 0) != 0:
					continue
				section_flips[section] = {"start": tick, "reduced": reduced_motion}
				_add_shake(section, 2, tick + 3, 24)
				sound.cue("flip", art.polar(5.0, -50.0 + 20.0 * section))
			"wall_hit":
				_wall_hit(event)
			"save":
				var section := _section(event.theta)
				save_lights[section] = tick
				sound.cue("save", art.polar(4.4, event.theta))
			"merc_fire":
				sound.cue("hit", event.position)
				var line := art.bar(action, event.origin, event.position, 0.018, Color("#ffe0a6a8"), true)
				effects.append({"kind": "line", "node": line, "start": tick, "duration": 3})
			"win", "loss":
				outcome = kind
				sound.cue(kind, Vector3.ZERO, true)
				if kind == "win":
					for section in sections.size():
						save_lights[section] = tick + 4 * section
	for event: Dictionary in selected.values():
		_react(event)

func _view_at(anchor: Vector2, depth: float) -> Vector3:
	var viewport_size := camera.get_viewport().get_visible_rect().size
	return camera.to_local(camera.project_position(anchor * viewport_size, depth))

func _muzzle(slot: int, fallback: Vector3) -> Vector3:
	if not is_instance_valid(first_person):
		return fallback
	return mouth_anchor.global_position if slot == 0 else hands[slot - 1].anchor.global_position

func _update_body() -> void:
	if not is_instance_valid(first_person):
		return
	var switching := clampf(float(tick_now - equip_tick) / 12.0, 0.0, 1.0)
	var show_mouth := 1.0 if equipped == 0 else 0.0
	if equipped != old_equipped:
		if equipped == 0:
			show_mouth = switching
		elif old_equipped == 0:
			show_mouth = 1.0 - switching
	var age := tick_now - prep_tick
	var shot_age := tick_now - fire_tick
	var first_preparation := age >= 0 and age < 3
	var wait_for_spit := shot_offsets.size() > 1 and age + 1 in shot_offsets
	var preparing := prep_slot == 0 and (first_preparation or wait_for_spit)
	var cheek_puff := 1.0
	if prep_slot == 0:
		var last := int(shot_offsets.back())
		cheek_puff += 0.08 * (minf(1.0, float(age + 1) / 3.0) if age < last else maxf(0.0, 1.0 - float(age - last) / 9.0))
	for cheek in cheeks:
		cheek.scale.x = 0.093 * cheek_puff
	face.position = _view_at(Vector2(0.50, lerpf(1.13, 1.01, show_mouth)), 0.51)
	var recoil := 1.0 - clampf(float(shot_age) / 5.0, 0.0, 1.0) if prep_slot == 0 else 0.0
	upper_lip.scale = Vector3(0.87 if preparing else 1.0 + 0.19 * recoil, 1.0, 1.11 if preparing else 1.0 - 0.14 * recoil)
	for slot in [1, 2]:
		var hand: Dictionary = hands[slot - 1]
		var active: bool = equipped == slot
		var blend := switching if active else 1.0 - switching
		hand.root.visible = active or old_equipped == slot and switching < 1.0
		if not hand.root.visible:
			continue
		var ready_now: bool = active and is_ready
		var launching: bool = prep_slot == slot and shot_age >= 0 and shot_age < 10 and age >= 3
		var winding: bool = prep_slot == slot and first_preparation
		var push := (1.0 - float(shot_age) / 10.0) if launching else 0.0
		var lift := 0.0 if ready_now or winding or launching else 0.14
		hand.root.position = _view_at(Vector2(0.758, 0.807 + (1.0 - blend) * 0.24 + lift - 0.035 * push), 0.52 + 0.044 * push - (0.026 if winding else 0.0))
		hand.root.rotation.z = -0.23 if slot == 1 else 0.12
		hand.base.rotation.x = -0.36 * push
		hand.anchor.position = Vector3(-0.018, 0.029 if slot == 1 else 0.022, -0.011)
		if launching:
			hand.anchor.global_position = camera.project_position(Vector2(0.76, 0.78) * camera.get_viewport().get_visible_rect().size, 0.56)
		var reload := clampf(float(tick_now - reload_tick + 1) / 6.0, 0.0, 1.0)
		for digit in 4:
			var finger: Node3D = hand.fingers[digit]
			finger.rotation.x = (0.68 if winding else -0.90 * push) + (0.47 * (1.0 - reload) if ready_now else 0.0)
			finger.rotation.z = -0.21 * push * (digit - 1.5)
		hand.thumb.rotation.z = -0.30 if winding else -0.65 - 0.35 * push
		hand.ammo.visible = winding or ready_now and not launching
		hand.ammo.scale = Vector3(1.16, 0.76, 1.09) if winding else Vector3.ONE * maxf(0.35, reload)

func _update_enemy(enemy: Dictionary) -> void:
	var id: String = enemy.id
	var kind: String = enemy.kind
	var boss := kind in ["mini", "king"]
	if not enemy.alive and not boss and tick_now - int(enemy.death_tick) >= 126:
		if enemies_seen.has(id):
			var expired: Dictionary = enemies_seen[id]
			expired.root.queue_free()
			expired.weak.queue_free()
			enemies_seen.erase(id)
			reactions.erase(id)
		return
	if not enemies_seen.has(id):
		var model := art.toy(action, kind)
		model.weak_name = ""
		model.last_state = ""
		model.sticky = null
		model.sticky_point = Vector3.ZERO
		model.hold_tick = tick_now
		model.death_materials = {}
		enemies_seen[id] = model
		if outcome.is_empty():
			sound.cue("step", art.polar(enemy.r, enemy.theta))
	var model: Dictionary = enemies_seen[id]
	var root: Node3D = model.root
	var rig: Node3D = model.rig
	var body: Node3D = model.body
	var weak: Node3D = model.weak
	var state: String = enemy.state
	root.position = art.polar(enemy.r, enemy.theta)
	root.rotation.y = -deg_to_rad(enemy.theta)
	weak.visible = enemy.alive and not String(enemy.weak).is_empty()
	if weak.visible:
		weak.global_position = enemy.weak_center
		weak.global_rotation.y = root.global_rotation.y
		weak.scale = Vector3.ONE * float(enemy.weak_radius)
		if model.weak_name != enemy.weak and outcome.is_empty():
			sound.cue("weak", enemy.weak_center)
	model.weak_name = enemy.weak
	if outcome.is_empty() and state != model.last_state and state in ["charge", "compress", "slam", "stride_one", "stride_two", "stride_three"]:
		if not boss and state == "charge" or boss and state in ["stride_one", "stride_two"]:
			sound.cue("charge" if state == "charge" else "step", root.global_position)
	if outcome.is_empty() and state in ["walk", "land", "entrance", "rebound", "sidestep"] and tick_now > int(enemy.get("spawn_tick", -1)) and (tick_now - int(enemy.state_since)) % (18 if state == "walk" else 36) == 0:
		sound.cue("step", root.global_position)
	model.last_state = state
	var sticky_end: int = enemy.sticky_until
	var sticky: bool = enemy.alive and sticky_end > tick_now
	var controlled: bool = sticky or enemy.stun_until > tick_now or enemy.stumble_until > tick_now
	if not controlled:
		model.hold_tick = tick_now
	var age := maxi(0, int(model.hold_tick) - int(enemy.state_since))
	var progress := clampf(float(age) / maxi(1, int(enemy.state_end) - int(enemy.state_since)), 0.0, 1.0)
	var walk := sin(float(age) * (0.13 if boss else 0.22)) if state in ["walk", "entrance", "advance", "rebound", "sidestep"] else 0.0
	rig.position.y = enemy.y
	body.position.y = -0.012 * absf(walk)
	body.rotation.x = deg_to_rad(float(enemy.get("tilt", 0.0)))
	body.rotation.z = walk * 0.019
	model.eye.visible = enemy.alive
	for i in 2:
		model.limbs[i].rotation.x = (i * 2 - 1) * walk * 0.39
		model.arms[i].rotation.x = (1 - i * 2) * walk * 0.45
		model.arms[i].rotation.z = (i * 2 - 1) * (-0.23 if state == "charge" else 0.0)
	if kind == "S":
		model.spring.scale.y = lerpf(1.0, 0.88, progress) if state in ["charge", "compress"] else 1.0
		model.key.rotation.y = float(age) * 0.13
	else:
		model.key.rotation.y = sin(float(age) * 0.065) * 0.74
	model.hatch.rotation.x = -1.03 if weak.visible and enemy.weak in ["chest", "chin"] else 0.0
	if kind == "H":
		model.shield.visible = enemy.shielded
		model.shield.position.x = -0.32 * (progress if state == "shield_lift" else 1.0) if not enemy.shield_closed else 0.0
		model.shield.rotation.z = -0.49 if not enemy.shield_closed else 0.0
	if boss:
		_pose_boss(enemy, model, progress)
		if kind == "king":
			var opened := 0.0
			if not enemy.left_hammer and not enemy.right_hammer:
				if state == "doors":
					opened = smoothstep(0.0, 1.0, progress)
				elif state != "stagger":
					opened = 1.0
			for i in 2:
				model.doors[i].rotation.y = (i * 2 - 1) * 1.03 * opened
			model.pendulum.rotation.z = sin(float(tick_now) * 0.11) * 0.38 if opened > 0.0 and enemy.weak != "pendulum" else 0.0
	var response: Dictionary = reactions.get(id, {})
	if not response.is_empty():
		var elapsed := tick_now - int(response.start)
		match String(response.kind):
			"hit":
				if elapsed < 8:
					var flex := rise_fall(elapsed, 2, 6)
					body.rotation.x -= deg_to_rad(6.0 * flex)
					body.scale.z = 1.0 - 0.08 * flex
				else:
					body.scale.z = 1.0
			"blast_recovery", "interrupt":
				if elapsed < 18:
					body.rotation.x -= deg_to_rad(15.0 * rise_fall(elapsed, 3, 15))
			"stumble":
				body.rotation.z += deg_to_rad(9.0 * maxf(0.0, 1.0 - elapsed / 24.0))
	if body.scale.z != 1.0 and String(response.get("kind", "")) != "hit":
		body.scale.z = 1.0
	if enemy.stun_until > tick_now and enemy.follow_up_used:
		body.rotation.x = -0.48
		body.position.y = -0.28
	_update_sticky(enemy, model, sticky)
	if not enemy.alive:
		var since_death := tick_now - int(enemy.death_tick)
		var incoming: Vector3 = response.get("direction", -root.global_basis.z)
		var fall_side := signf(incoming.dot(root.global_basis.x))
		var fall_away := signf(incoming.dot(root.global_basis.z))
		var fall_duration := 58.0 if boss else 34.0
		var fall := smoothstep(0.0, fall_duration, float(maxi(0, since_death - 2)))
		var down_angle := 0.70 if boss else 1.36
		rig.rotation.x = down_angle * fall * fall_away
		rig.rotation.z = 0.36 * fall * fall_side
		rig.position.y = enemy.y - (0.46 if boss else 0.14) * fall
		body.position.y = -0.48 * fall if boss else -0.18 * fall
		model.key.rotation.y += 7.0 * fall
		for i in 2:
			model.limbs[i].rotation.x = 0.76 * fall
			model.arms[i].rotation.z = (i * 2 - 1) * 0.72 * fall
		if kind == "king" and since_death == 53:
			sound.cue("part_land", root.global_position)
		if not boss and since_death >= 96:
			_fade_dead(model, 1.0 - float(since_death - 96) / 30.0)

func rise_fall(age: int, rise: int, fall: int) -> float:
	return minf(float(age) / rise, maxf(0.0, 1.0 - float(age - rise) / fall))

func _fade_dead(model: Dictionary, opacity: float) -> void:
	if model.death_materials.is_empty():
		for mesh: MeshInstance3D in model.root.find_children("*", "MeshInstance3D", true, false):
			var base: StandardMaterial3D = mesh.material_override
			var fade := base.duplicate() as StandardMaterial3D
			fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh.material_override = fade
			model.death_materials[fade] = base.albedo_color
	for fade: StandardMaterial3D in model.death_materials:
		var base: Color = model.death_materials[fade]
		fade.albedo_color = Color(base, base.a * opacity)

func _pose_boss(enemy: Dictionary, model: Dictionary, progress: float) -> void:
	for side in [-1, 1]:
		var index := 0 if side < 0 else 1
		var hammer: Node3D = model.hammers[index]
		var part := "left_shoulder" if side < 0 else "right_shoulder"
		var mini_boss: bool = enemy.kind == "mini"
		var attached: bool = (side > 0 and enemy.hammer) if mini_boss else (enemy.left_hammer if side < 0 else enemy.right_hammer)
		hammer.visible = attached
		if not attached:
			continue
		var active: bool = enemy.attack_part == ("elbow" if mini_boss else part)
		var raised := 0.0
		var strike := 0.0
		match String(enemy.state):
			"prep":
				raised = progress
			"charge":
				raised = 1.0
			"slam":
				raised = 1.0 - progress
				strike = smoothstep(0.04, 1.0, progress)
			"recover":
				strike = 1.0 - progress
		if not active:
			raised = 0.0
			strike = 0.0
		hammer.position = Vector3(0.83 * side, 1.66 + 0.17 * raised, 0.22)
		hammer.rotation = Vector3(-0.44 * raised + 1.36 * strike, 0.0, -side * (0.57 - 0.43 * raised))
		var arm: Node3D = model.arms[index]
		arm.rotation.x = -0.75 * raised - 1.11 * strike
		if strike > 0.0:
			var impact := art.polar(4.49, enemy.attack_theta, 1.25)
			var local: Vector3 = model.body.to_local(impact)
			var head_delta := hammer.basis * Vector3(0, 1.09, 0.047)
			hammer.position = hammer.position.lerp(local - head_delta, strike)

func _update_sticky(enemy: Dictionary, model: Dictionary, active: bool) -> void:
	var glue: Node3D = model.sticky
	if active and not is_instance_valid(glue):
		glue = art.node(action)
		var starting_point: Vector3 = reactions.get(enemy.id, {}).get("position", model.root.to_global(Vector3(0, 1.45, 0.31)))
		model.sticky_point = model.rig.to_local(starting_point)
		art.shape(glue, "ball", Vector3.ZERO, Vector3(0.15, 0.10, 0.095), Art.NOSE)
		art.shape(glue, "ball", Vector3(-0.033, 0.017, 0.036), Vector3(0.051, 0.04, 0.03), Color("#d3ef8a"), true)
		art.shape(glue, "pipe", Vector3.ZERO, Vector3.ONE, Art.NOSE)
		model.sticky = glue
	if not is_instance_valid(glue):
		return
	if active:
		var contact: Vector3 = model.rig.to_global(model.sticky_point)
		glue.global_position = contact
		glue.rotation.y = model.root.rotation.y
		var anchor: Vector3 = model.root.to_global(Vector3(-0.13, 0.03, 0.37))
		if enemy.state in ["charge", "shield_lift"]:
			anchor = art.polar(4.49, enemy.theta, 1.045)
		var remaining := float(enemy.sticky_until - tick_now)
		var width := lerpf(0.010, 0.025, clampf(remaining / 90.0, 0.0, 1.0))
		var flutter := sin(remaining * 0.78) * 0.032 if remaining < 12.0 else 0.0
		art.align_bar(glue.get_child(2), Vector3.ZERO, glue.to_local(anchor) + Vector3(flutter, 0, 0), width)
	else:
		var thread: MeshInstance3D = glue.get_child(2)
		var start := glue.global_position
		var end := thread.to_global(Vector3(0, 0.5, 0))
		if end.distance_to(start) < thread.global_position.distance_to(start):
			end = thread.to_global(Vector3(0, -0.5, 0))
		var last: Dictionary = reactions.get(enemy.id, {})
		var delay := 3 if last.get("slot", -1) == 2 else 0
		effects.append({"kind": "snap", "node": glue, "start": tick_now, "duration": 6 + delay, "delay": delay, "a": start, "b": end, "last": last.get("position", start)})
		model.sticky = null
		if delay == 0:
			sound.cue("snap", start)

func _update_flights(projectiles: Array) -> void:
	var active := {}
	for projectile: Dictionary in projectiles:
		var id: int = projectile.id
		var slot: int = projectile.slot
		active[id] = true
		if not flights.has(id):
			var body := art.projectile(action, slot, projectile.radius)
			var trail: Node3D
			var streaks: Array[MeshInstance3D] = []
			if slot != 2:
				trail = art.node(action)
				var tints := [Color("#799c32a0"), Color("#e6ffd5d8"), Color("#d3f7b6ca")] if slot == 1 else [Color(Art.SPIT, 0.24)]
				for tint: Color in tints:
					streaks.append(art.shape(trail, "ball", Vector3.ZERO, Vector3.ONE, tint, true))
			flights[id] = {"body": body, "trail": trail, "streaks": streaks, "distance": 0.0, "radius": projectile.radius}
		var visual: Dictionary = flights[id]
		var origin: Vector3 = projectile.start
		var logical: Vector3 = projectile.position
		var start: Vector3 = flight_starts.get(id, origin)
		var distance: float = projectile.distance
		var position := logical + (start - origin) * maxf(0.0, 1.0 - distance)
		visual.body.global_position = position
		visual.distance = distance
		if slot == 2:
			visual.body.rotation.x = deg_to_rad(6.0 * (tick_now - int(projectile.born)))
		elif is_instance_valid(visual.trail):
			var direction: Vector3 = projectile.direction
			if distance < 1.0:
				direction = (origin + direction - start).normalized()
			_position_trail(visual, position, direction, distance, projectile.radius)
	for id: int in flights.keys():
		if active.has(id):
			continue
		var visual: Dictionary = flights[id]
		visual.body.queue_free()
		if is_instance_valid(visual.trail):
			effects.append({"kind": "line", "node": visual.trail, "start": tick_now, "duration": 3})
		flights.erase(id)
		flight_starts.erase(id)

func _position_trail(visual: Dictionary, position: Vector3, direction: Vector3, distance: float, radius: float) -> void:
	visual.trail.visible = distance > 0.01
	var streaks: Array[MeshInstance3D] = visual.streaks
	if streaks.size() == 1:
		art.align_bar(streaks[0], position, position - direction * minf(0.12, distance), radius * 0.63)
		return
	var length := minf(0.74, distance)
	var side := direction.cross(Vector3.UP).normalized()
	var up := side.cross(direction).normalized()
	art.align_bar(streaks[0], position, position - direction * length, radius * 0.83)
	for i in 2:
		var outward := side * (-1.0 if i == 0 else 1.0) + up * (0.43 if i == 0 else -0.58)
		var near := position - direction * length * 0.08 + outward * radius * 0.94
		var far := position - direction * length * (0.82 if i == 0 else 0.67) + outward * radius * 1.92
		art.align_bar(streaks[i + 1], near, far, radius * 0.52)

func _react(event: Dictionary) -> void:
	var kind: String = event.kind
	var enemy: Dictionary = event.enemy
	var position: Vector3 = event.position
	if kind == "impact":
		return
	reactions[enemy.id] = {"kind": kind, "start": tick_now, "position": position, "direction": event.get("direction", Vector3.FORWARD), "slot": event.get("slot", -1)}
	match kind:
		"kill":
			sound.cue("down", position)
		"detach":
			sound.cue("detach", position)
			_detach(event)
		"interrupt":
			sound.cue("snap", position)
		"sticky":
			sound.cue("sticky", position)
		"hit", "stumble", "follow_up":
			if event.slot != 2 and event.slot != 3:
				sound.cue("hit", position)

func _splash(position: Vector3, direction: Vector3, slot: int, slide := false, weak := false) -> void:
	var at := art.node(action, position)
	if direction.length_squared() > 0.0001:
		at.basis = Basis(Quaternion(Vector3.UP, -direction.normalized()))
	var color := WEAPON_COLORS[slot] as Color
	var alpha := 0.20 if weak else 0.34
	var material := art.material(Color(color, alpha), true).duplicate() as StandardMaterial3D
	for i in 4:
		var angle := TAU * i / 4.0 + 0.41
		var particle := art.shape(at, "ball", Vector3(cos(angle) * 0.055, 0.006, sin(angle) * 0.035), Vector3(0.078, 0.021, 0.048), color, true)
		particle.rotation.y = -angle
		particle.material_override = material
	effects.append({"kind": "splash", "node": at, "materials": [material], "alphas": [alpha], "start": tick_now, "duration": 12 if slide else 18, "origin": position, "slide": slide})

func _blast(position: Vector3, radius: float) -> void:
	var center := Vector3(position.x, 0.027, position.z)
	var group := art.node(action, center)
	var ring := art.ring(group, Vector3.ZERO, radius - 0.074, radius, Color("#a65d3290"), true)
	var crown := art.mud_crown(group, radius)
	var puddle := art.shape(group, "ball", Vector3(0, 0.006, 0), Vector3(0.82, 0.055, 0.70), Color("#6e3f29"))
	var droplets := []
	var materials := []
	var alphas := [0.27, 0.37, 0.53, 0.47]
	for mesh in [ring, crown, puddle]:
		var fade := mesh.material_override.duplicate() as StandardMaterial3D
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = fade
		materials.append(fade)
	var splat_fade := art.material(Color("#8a4d2e8f"), true).duplicate() as StandardMaterial3D
	materials.append(splat_fade)
	var count := 4 if reduced_motion else 9
	var impact_height := clampf(position.y - center.y, 0.0, 1.65)
	for i in count:
		var angle := TAU * i / count + 0.27
		var radial := Vector3(cos(angle), 0, sin(angle))
		var distance := radius * (0.54 + 0.08 * (i % 5))
		var drop_size := 0.13 + 0.027 * (i % 3)
		var tint := Art.BOMB if i % 2 == 0 else Color("#ac693f")
		var drop := art.shape(group, "ball", Vector3.UP * impact_height, Vector3(drop_size * 0.95, drop_size, drop_size * 1.24), tint, true)
		var splat := art.shape(group, "ball", radial * distance + Vector3.UP * 0.013, Vector3(drop_size * 2.5, 0.030, drop_size * 1.27), tint, true)
		splat.rotation.y = -angle
		splat.material_override = splat_fade
		splat.hide()
		droplets.append({"drop": drop, "splat": splat, "radial": radial, "distance": distance})
	effects.append({"kind": "blast", "node": group, "start": tick_now, "duration": 50, "ring": ring, "crown": crown, "puddle": puddle, "drops": droplets, "height": impact_height, "reduced": reduced_motion, "materials": materials, "alphas": alphas})
	sound.cue("blast", position)
	var closest := -1
	var closest_distance := radius
	for i in sections.size():
		var panel: Node3D = sections[i].panel
		var panel_position := Vector3(panel.global_position.x, center.y, panel.global_position.z)
		var distance := panel_position.distance_to(center)
		if distance <= closest_distance:
			closest = i
			closest_distance = distance
	if closest >= 0:
		_add_shake(closest, 1, tick_now, 30)

func _detach(event: Dictionary) -> void:
	var visual := art.node(action, event.position)
	var shield: bool = event.enemy.kind == "H"
	if shield:
		art.build_shield(visual)
	else:
		art.build_hammer(visual)
	var part: String = event.get("part", "")
	var angle: float = event.enemy.theta
	if event.enemy.kind == "king":
		angle = -20.0 if part == "left_shoulder" else 20.0
	var landing := art.polar(4.79 if event.enemy.kind == "king" else maxf(4.85, float(event.enemy.r) - 0.46), angle, 0.09)
	if shield:
		landing += Vector3(0.48, 0, 0)
	var flash := art.ring(action, event.position, 0.040, 0.108, Color("#fff1c6a8"), true)
	flash.rotation.x = PI / 2.0
	effects.append({"kind": "line", "node": flash, "start": tick_now, "duration": 5})
	effects.append({"kind": "detach", "node": visual, "start": tick_now, "duration": 30, "origin": event.position, "landing": landing, "angle": angle, "drum": event.enemy.kind == "mini"})

func _wall_hit(event: Dictionary) -> void:
	var section := _section(event.theta)
	var enemy: Dictionary = event.enemy
	var boss: bool = enemy.kind in ["mini", "king"]
	sections[section].crack.show()
	sound.cue("boss_wall" if boss else "wall", event.position)
	_splash(event.position, Vector3.DOWN, 2)
	if boss:
		for i in 6:
			_add_shake(i, 3, tick_now + absi(i - section) * 6, 48)
		effects.append({"kind": "tile", "node": sections[section].tile, "start": tick_now, "duration": 16, "reduced": reduced_motion, "persistent": true})

func _update_effects() -> void:
	for i in range(effects.size() - 1, -1, -1):
		var effect := effects[i]
		var age := tick_now - int(effect.start)
		var fraction := clampf(float(age) / float(effect.duration), 0.0, 1.0)
		var visual: Node3D = effect.node
		match String(effect.kind):
			"splash":
				if effect.slide:
					visual.global_position = effect.origin + Vector3.DOWN * fraction * 0.11
				visual.scale = Vector3(0.63 + 1.18 * fraction, 1.0, 0.63 + 1.18 * fraction)
				_fade_effect(effect, 1.0 - fraction)
			"blast":
				var rise := rise_fall(age, 7, 13)
				var advance := minf(1.0, float(age) / 7.0)
				var width := 0.14 + advance * 0.86
				effect.ring.scale = Vector3(width, 1.0, width)
				effect.ring.visible = age < 22
				effect.crown.visible = age > 0 and age < 21
				effect.crown.scale = Vector3(width, (0.31 if effect.reduced else 0.67) * rise, width)
				var stain_width := lerpf(0.24, 0.82, advance)
				effect.puddle.scale.x = stain_width
				effect.puddle.scale.z = stain_width * 0.86
				_fade_effect(effect, 1.0 - smoothstep(25.0, 50.0, float(age)))
				for drop_index in range(effect.drops.size()):
					var drop: Dictionary = effect.drops[drop_index]
					var air_ticks := 12 + (drop_index % 4) * 2
					var ratio := clampf(float(age + 1) / air_ticks, 0.0, 1.0)
					var flight_height := float(effect.height) * (1.0 - ratio) + sin(PI * ratio) * (0.38 if effect.reduced else 0.86)
					drop.drop.visible = ratio < 1.0
					drop.drop.position = drop.radial * float(drop.distance) * ratio + Vector3.UP * flight_height
					drop.splat.visible = ratio >= 1.0
			"detach":
				if effect.drum and age <= 12:
					var intermediate: Vector3 = effect.origin + Vector3(-0.20, -0.20, 0.31)
					visual.global_position = effect.origin.lerp(intermediate, float(age) / 12.0)
					if age == 12:
						sound.cue("part_land", intermediate)
				else:
					var start: Vector3 = effect.origin + (Vector3(-0.20, -0.20, 0.31) if effect.drum else Vector3.ZERO)
					var flight := clampf(float(age - 12) / 18.0, 0.0, 1.0) if effect.drum else fraction
					visual.global_position = start.lerp(effect.landing, flight) + Vector3.UP * sin(PI * flight) * 0.36
				visual.rotation = Vector3(PI / 2.0 * fraction, deg_to_rad(-effect.angle) + 0.73 * fraction, TAU * fraction)
				if age == effect.duration:
					if not effect.drum:
						sound.cue("part_land", effect.landing)
					effect.persistent = true
			"tile":
				visual.position.y = -0.06 * (0.35 if effect.reduced else 1.0) * rise_fall(age, 4, 12)
			"snap":
				var thread: MeshInstance3D = visual.get_child(2)
				var start: Vector3 = effect.a
				var stop: Vector3 = effect.b
				if age < effect.delay:
					var away: Vector3 = (stop - effect.last).normalized()
					stop += away * float(age + 1) * 0.07
				else:
					if effect.delay > 0 and age == effect.delay:
						sound.cue("snap", start)
					stop = stop.lerp(start, float(age - int(effect.delay)) / 6.0)
				art.align_bar(thread, Vector3.ZERO, visual.to_local(stop), 0.012)
				visual.scale = Vector3.ONE * (1.0 - fraction * 0.5)
			"line":
				pass
		if age >= effect.duration:
			if not effect.get("persistent", false):
				visual.queue_free()
			effects.remove_at(i)

func _fade_effect(effect: Dictionary, amount: float) -> void:
	for i in effect.materials.size():
		var fade: StandardMaterial3D = effect.materials[i]
		fade.albedo_color = Color(fade.albedo_color, float(effect.alphas[i]) * amount)

func _section(angle: float) -> int:
	return clampi(floori((angle + 60.0) / 20.0), 0, 5)

func _add_shake(section: int, priority: int, start: int, duration: int) -> void:
	if not decorations.has(section):
		decorations[section] = []
	decorations[section].append({"priority": priority, "start": start, "end": start + duration, "reduced": reduced_motion})

func _update_wall() -> void:
	for i in sections.size():
		var section: Dictionary = sections[i]
		var board_angle := 0.0
		if section_flips.has(i):
			var event: Dictionary = section_flips[i]
			var age := tick_now - int(event.start)
			if age >= 30:
				section_flips.erase(i)
			else:
				board_angle = _oscillate(age, 8, 12, 10, 55.0, -4.0, event.reduced)
		section.board.rotation.x = deg_to_rad(board_angle)
		section.warning.visible = warning_sections.has(i)
		var health_fraction := float(wall_health) / Encounters.WALL_MAX_HP
		var bulb_color := Color("#c89061").lerp(Art.CREAM, health_fraction)
		if save_lights.has(i):
			var age := tick_now - int(save_lights[i])
			if age >= 18:
				save_lights.erase(i)
			elif age >= 0:
				var light := 1.0 - smoothstep(6.0, 18.0, float(age))
				bulb_color = Art.CREAM.lerp(Color("#fffbe8"), light)
		if section.crack.visible and not save_lights.has(i):
			bulb_color = Color("#a85842")
		section.bulb.material_override = art.material(bulb_color, true)
		section.panel.rotation.x = 0.0
		section.flag.rotation.z = 0.0
		section.lamp.rotation.x = 0.0
		section.chain.rotation.z = 0.0
		var history: Array = decorations.get(i, [])
		var winner: Dictionary = {}
		for shake: Dictionary in history:
			if shake.start > tick_now or shake.end <= tick_now:
				continue
			if winner.is_empty() or shake.priority > winner.priority or shake.priority == winner.priority and shake.start < winner.start:
				if not winner.is_empty():
					winner.end = tick_now
				winner = shake
			else:
				shake.end = tick_now
		if winner.is_empty():
			continue
		var age := tick_now - int(winner.start)
		var mode: bool = winner.reduced
		var flag_scale := 0.5 if mode else 1.0
		var hardware_scale := 0.35 if mode else 1.0
		match int(winner.priority):
			3:
				section.lamp.rotation.x = deg_to_rad(hardware_scale * _oscillate(age, 6, 12, 18, 3, -1, mode))
				section.flag.rotation.z = deg_to_rad(flag_scale * _oscillate(age, 6, 12, 18, 14, -4, mode))
				section.chain.rotation.z = deg_to_rad(hardware_scale * _oscillate(age, 6, 12, 30, 7, -2, mode))
			2:
				section.flag.rotation.z = deg_to_rad(flag_scale * _oscillate(age, 3, 9, 12, 10, -3, mode))
			1:
				section.panel.rotation.x = deg_to_rad(hardware_scale * _oscillate(age, 6, 12, 12, 4, -1, mode))
				section.flag.rotation.z = deg_to_rad(flag_scale * _oscillate(age, 6, 12, 12, 10, -3, mode))

func _oscillate(age: int, up: int, down: int, settle: int, peak: float, rebound: float, reduced: bool) -> float:
	if age <= up:
		return lerpf(0.0, peak, float(age) / up)
	if reduced:
		return lerpf(peak, 0.0, clampf(float(age - up) / (down + settle), 0.0, 1.0))
	if age <= up + down:
		return lerpf(peak, rebound, float(age - up) / down)
	return lerpf(rebound, 0.0, clampf(float(age - up - down) / settle, 0.0, 1.0))
