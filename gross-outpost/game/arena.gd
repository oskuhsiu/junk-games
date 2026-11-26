extends Node3D

const Art = preload("res://arena_art.gd")
const Campaign = preload("res://campaign.gd")
const Encounters = preload("res://encounters.gd")
const Sound = preload("res://arena_audio.gd")
const REACTION_ORDER := {"impact": 0, "hit": 1, "stumble": 2, "follow_up": 2, "blast_recovery": 2, "sticky": 3, "boss_nose_extend": 3, "interrupt": 4, "boss_trip": 4, "detach": 4, "pop": 4, "kill": 5}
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
var enemy_flight_models := {}
var barricade_models: Dictionary[int, Node3D] = {}
var barricade_states: Dictionary[int, String] = {}
var bell_models: Dictionary[int, Dictionary] = {}
var bell_ring_ticks: Dictionary[int, int] = {}
var barrel_models: Dictionary[int, Node3D] = {}
var bomb_preview_ring: Dictionary = {}
var bomb_preview_state: Dictionary = {"valid": false}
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
var fire_slot := -1
var prep_slot := -1
var reload_tick := -99
var is_ready := true
var shot_offsets: Array = [3]
var outcome := ""
var camera_shakes: Array[Dictionary] = []
var camera_roll_deg := 0.0

func _ready() -> void:
	world = art.node(self)
	world.name = "Workshop"
	action = art.node(self)
	action.name = "CombatFeedback"
	sections = art.world(world)
	bomb_preview_ring = art.bomb_preview_ring(world)
	add_child(sound)
	set_flip_available(false)

func set_level(level: int) -> void:
	art.set_level(level)
	set_flip_available(level >= Campaign.FLIP_LEVEL)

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
	_update_bomb_preview()

func set_bomb_preview(preview: Dictionary) -> void:
	bomb_preview_state = preview
	_update_bomb_preview()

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
	enemy_flight_models.clear()
	barricade_models.clear()
	barricade_states.clear()
	bell_models.clear()
	bell_ring_ticks.clear()
	barrel_models.clear()
	effects.clear()
	reactions.clear()
	decorations.clear()
	section_flips.clear()
	save_lights.clear()
	warning_sections.clear()
	camera_shakes.clear()
	camera_roll_deg = 0.0
	mercenary = null
	tick_now = 0
	equip_tick = -99
	equipped = 0
	old_equipped = 0
	prep_tick = -99
	fire_tick = -99
	fire_slot = -1
	prep_slot = -1
	reload_tick = -99
	is_ready = true
	outcome = ""
	bomb_preview_state = {"valid": false}
	_update_bomb_preview()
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
	_update_enemy_projectiles(field.enemy_projectiles)
	if not field.barricades.is_empty() or not barricade_models.is_empty():
		_update_barricades(field.barricades)
	if not field.bells.is_empty() or not bell_models.is_empty():
		_update_bells(field.bells)
	if not field.barrels.is_empty() or not barrel_models.is_empty():
		_update_barrels(field.barrels)
	_update_bomb_preview()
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
		var pile_state: String = pile.get("state", "solid")
		if barricade_models.has(pile.id) and barricade_states.get(pile.id, "solid") != pile_state:
			barricade_models[pile.id].queue_free()
			barricade_models.erase(pile.id)
			barricade_states.erase(pile.id)
		var center: Vector3 = pile.position
		var outer_edge := center.length() + radius
		var inner_edge := maxf(Encounters.WALL_RADIUS, center.length() - radius)
		var depth := (outer_edge - inner_edge) * 0.5
		if not barricade_models.has(pile.id):
			var mound := art.mud_slick(action) if pile_state == "slick" else art.projectile(action, 2, 1.0, true)
			mound.rotation.y = atan2(-center.x, -center.z)
			mound.scale = Vector3(radius, 1.0, depth)
			mound.position = center.normalized() * (outer_edge - depth)
			barricade_models[pile.id] = mound
			barricade_states[pile.id] = pile_state
		var model := barricade_models[pile.id]
		var fade := smoothstep(0.0, 18.0, remaining)
		if pile_state == "slick":
			model.scale = Vector3(radius * (0.94 + 0.06 * fade), maxf(0.15, fade), depth * (0.94 + 0.06 * fade))
			model.position.y = 0.015
		else:
			var height := (0.48 + radius * 0.14) * fade
			model.scale.y = height
			model.position.y = 0.89 * height
	for id: int in barricade_models.keys():
		if id not in visible_ids:
			barricade_models[id].queue_free()
			barricade_models.erase(id)
			barricade_states.erase(id)

func _update_bells(bells: Array[Dictionary]) -> void:
	var visible_indices: Array[int] = []
	for bell in bells:
		var index: int = int(bell.index)
		visible_indices.append(index)
		if not bell_models.has(index):
			bell_models[index] = art.bell_pillar(action, float(bell.theta))
		var model: Dictionary = bell_models[index]
		var is_ready: bool = tick_now >= int(bell.ready_tick)
		if bool(model.is_ready) != is_ready:
			model.is_ready = is_ready
			var mat: StandardMaterial3D = model.ready_material if is_ready else model.cooldown_material
			for mesh: MeshInstance3D in model.bell_meshes:
				mesh.material_override = mat
			model.glow_ring.visible = is_ready
		var pivot: Node3D = model.pivot
		var since_ring := tick_now - int(bell_ring_ticks.get(index, -999))
		if since_ring >= 0 and since_ring < 30 and not reduced_motion:
			var decay := 1.0 - float(since_ring) / 30.0
			pivot.rotation.z = sin(float(since_ring) * 0.72) * 0.34 * decay
		elif is_ready and not reduced_motion:
			pivot.rotation.z = sin(float(tick_now) * 0.08 + float(index)) * 0.08
		else:
			pivot.rotation.z = 0.0
	for index: int in bell_models.keys():
		if index not in visible_indices:
			bell_models[index].root.queue_free()
			bell_models.erase(index)
			bell_ring_ticks.erase(index)

func _update_barrels(barrels: Array[Dictionary]) -> void:
	var visible_ids: Array[int] = []
	for barrel in barrels:
		if not bool(barrel.get("alive", false)):
			continue
		var id: int = int(barrel.id)
		visible_ids.append(id)
		if not barrel_models.has(id):
			barrel_models[id] = art.paint_barrel(action, float(barrel.theta), float(barrel.r))
		var model: Node3D = barrel_models[id]
		if not reduced_motion:
			var pulse := 1.0 + 0.04 * sin(float(tick_now) * 0.18 + float(id))
			model.scale = Vector3(pulse, 1.0 + (1.0 - pulse) * 0.8, pulse)
		else:
			model.scale = Vector3.ONE
	for id: int in barrel_models.keys():
		if id not in visible_ids:
			barrel_models[id].queue_free()
			barrel_models.erase(id)

func _update_bomb_preview() -> void:
	if bomb_preview_ring.is_empty() or not is_instance_valid(bomb_preview_ring.root):
		return
	var valid: bool = bool(bomb_preview_state.get("valid", false))
	var root: Node3D = bomb_preview_ring.root
	var end_ring: MeshInstance3D = bomb_preview_ring.get("end_ring")
	var lane: MeshInstance3D = bomb_preview_ring.get("lane")
	root.visible = valid
	if not valid:
		if is_instance_valid(end_ring):
			end_ring.hide()
		if is_instance_valid(lane):
			lane.hide()
		return
	var pos: Vector3 = bomb_preview_state.get("position", Vector3.ZERO)
	var end_pos: Vector3 = bomb_preview_state.get("end_position", pos)
	var radius: float = float(bomb_preview_state.get("radius", 1.4))
	root.position = Vector3(pos.x, 0.03, pos.z)
	root.scale = Vector3(radius, 1.0, radius)
	var has_roll := Vector2(end_pos.x - pos.x, end_pos.z - pos.z).length_squared() > 0.04
	if is_instance_valid(end_ring) and is_instance_valid(lane):
		end_ring.visible = has_roll
		lane.visible = has_roll
		if has_roll:
			var a := Vector3(pos.x, 0.032, pos.z)
			var b := Vector3(end_pos.x, 0.032, end_pos.z)
			end_ring.position = b
			end_ring.scale = Vector3(radius, 0.16, radius)
			art.align_bar(lane, a, b, 0.12)
	var outer: MeshInstance3D = bomb_preview_ring.outer
	var fill: MeshInstance3D = bomb_preview_ring.fill
	var outer_mat: StandardMaterial3D = bomb_preview_ring.outer_material
	var fill_mat: StandardMaterial3D = bomb_preview_ring.fill_material
	if reduced_motion:
		outer.scale = Vector3(1.0, 0.15, 1.0)
		outer_mat.albedo_color = Color("#9b5732b8")
		fill.visible = false
	else:
		var pulse := 0.5 + 0.5 * sin(float(tick_now) * 0.15)
		outer.scale = Vector3(1.0, 0.18 + 0.06 * pulse, 1.0)
		var ring_color := Color("#a85f36").lerp(Color("#d98b54"), 0.35 * pulse)
		ring_color.a = 0.72 + 0.16 * pulse
		outer_mat.albedo_color = ring_color
		fill.visible = true
		fill_mat.albedo_color = Color(0.54, 0.30, 0.18, 0.14 + 0.08 * pulse)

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
					fire_slot = slot
					_update_body()
					start = _muzzle(slot, event.origin)
					if slot == 0 and not reduced_motion:
						_mouth_mist()
					elif slot == 1:
						_finger_snap_ring()
				flight_starts[event.id] = start
				sound.cue("jump" if event.jump else ["spit", "flick", "throw"][slot], event.position, not event.jump)
			"impact":
				var slot: int = event.slot
				var position: Vector3 = event.position
				var direction: Vector3 = event.direction
				var flight: Dictionary = flights.get(event.get("id", -1), {})
				if not flight.is_empty() and is_instance_valid(flight.trail):
					_position_trail(flight, position, direction, flight.distance, flight.radius)
				if slot != 2 and event.get("part", "") not in ["barricade", "enemy_projectile"]:
					var accepted := accepted_contacts.has(event.enemy.get("id", "")) if event.enemy is Dictionary else false
					_splash(position, direction, slot, slot == 1 and not accepted and not event.enemy.is_empty(), event.get("weak", false))
					if not accepted:
						sound.cue("splash", position)
			"blast":
				_blast(event.position, event.radius, bool(event.get("golden", false)))
			"goo_blast":
				_goo_blast(event.position, float(event.get("radius", 2.4)))
			"mud_slick":
				sound.cue("slick", event.position)
				_mud_splash(event.position, float(event.get("radius", 1.4)))
			"slip":
				sound.cue("slick", event.position)
				_splash(event.position + Vector3.UP * 0.25, Vector3.UP, 0)
			"poop_catapult":
				sound.cue("catapult", event.position)
				_splash(event.position + Vector3.UP * 0.15, Vector3.UP, 2)
			"boss_trip":
				sound.cue("slick", event.position)
				_mud_splash(event.position, 1.4)
			"balloon_drop":
				_balloon_drop_wave(event.position, float(event.get("radius", 2.0)))
			"intercept":
				_intercept_burst(event.position)
				if event.get("source", "player") == "player":
					_brass_spark_ring(event.get("position", Vector3.ZERO))
			"bell_ring":
				bell_ring_ticks[int(event.get("bell_index", -1))] = tick
				sound.cue("bell", event.position)
				_sound_wave(event.position, float(event.get("radius", 3.8)), Color("#ffe066dd"), Color("#fff3b0cc"), 28)
			"bugler_buff":
				sound.cue("charge", event.position)
				_sound_wave(event.position, float(event.get("radius", 4.5)), Color("#ffb43bdd"), Color("#ffe69acc"), 24)
			"bugler_backlash":
				sound.cue("backlash", event.position)
				_sound_wave(event.position, float(event.get("radius", 4.5)), Color("#ff6e30ee"), Color("#ffdf78cc"), 26)
			"booger_snap":
				_booger_snap_effect(event)
			"barrel_blast":
				_barrel_blast_effect(event.position, float(event.get("radius", 3.4)))
			"corn_shrapnel":
				_corn_shrapnel_effect(event.position, float(event.get("radius", 4.2)))
			"fever_start":
				sound.cue("fever", Vector3.ZERO, true)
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
	var puff_amp := 0.09 if reduced_motion else 0.18
	if prep_slot == 0:
		var last := int(shot_offsets.back())
		cheek_puff += puff_amp * (minf(1.0, float(age + 1) / 3.0) if age < last else maxf(0.0, 1.0 - float(age - last) / 9.0))
	for cheek in cheeks:
		cheek.scale.x = 0.093 * cheek_puff
	face.position = _view_at(Vector2(0.50, lerpf(1.13, 1.01, show_mouth)), 0.51)
	var spit_recoil := (1.0 - float(shot_age) / 6.0) if (fire_slot == 0 and shot_age >= 0 and shot_age < 6) else 0.0
	var lip_motion := 0.5 if reduced_motion else 1.0
	upper_lip.position = Vector3(0.0, 0.0, -0.032 * lip_motion * spit_recoil)
	upper_lip.scale = Vector3(
		lerpf(1.0, 0.87, lip_motion) if preparing else 1.0 + 0.19 * lip_motion * spit_recoil,
		1.0 - 0.12 * lip_motion * spit_recoil,
		lerpf(1.0, 1.11, lip_motion) if preparing else 1.0 - 0.14 * lip_motion * spit_recoil
	)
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
		var model := art.toy(action, kind, bool(enemy.get("elite", false)))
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
		var weak_scale := float(enemy.weak_radius) * (0.72 if enemy.weak == "balloon" else 1.0)
		weak.scale = Vector3.ONE * weak_scale
		if model.weak_name != enemy.weak and outcome.is_empty():
			sound.cue("weak", enemy.weak_center)
	model.weak_name = enemy.weak
	if outcome.is_empty() and state != model.last_state and state in ["charge", "mortar_charge", "compress", "slam", "stride_one", "stride_two", "stride_three"]:
		if not boss and state in ["charge", "mortar_charge"] or boss and state in ["stride_one", "stride_two"]:
			sound.cue("charge" if state in ["charge", "mortar_charge"] else "step", root.global_position)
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
	elif enemy.alive and int(enemy.get("haste_until", -1)) > tick_now:
		model.key.rotation.y = float(tick_now) * 0.30
	else:
		model.key.rotation.y = sin(float(age) * 0.065) * 0.74
	model.hatch.rotation.x = -1.03 if weak.visible and enemy.weak in ["chest", "chin"] else 0.0
	if kind == "H":
		model.shield.visible = enemy.shielded
		model.shield.position.x = -0.32 * (progress if state == "shield_lift" else 1.0) if not enemy.shield_closed else 0.0
		model.shield.rotation.z = -0.49 if not enemy.shield_closed else 0.0
	elif kind == "B":
		var balloon_node: Node3D = model.get("balloon")
		if is_instance_valid(balloon_node):
			balloon_node.visible = enemy.alive and state != "falling"
		if enemy.alive and state == "falling":
			body.rotation.x = float(age) * 0.25
			body.rotation.z = float(age) * 0.19
		elif enemy.alive:
			body.rotation.z = sin(float(age) * 0.09) * 0.08
			if state == "charge":
				body.rotation.x = 0.14 * progress
	elif kind == "C":
		var barrel: Node3D = model.get("barrel")
		var orb: Node3D = model.get("orb")
		if is_instance_valid(barrel):
			var recoil := 0.0
			if state == "mortar_wait" and age < 10:
				recoil = 0.20 * (1.0 - float(age) / 10.0)
			elif state == "mortar_charge":
				recoil = -0.06 * progress
			barrel.rotation.x = PI / 4.0 + recoil
		if is_instance_valid(orb):
			orb.visible = enemy.alive and state == "mortar_charge"
			if orb.visible:
				var pulse := 0.65 + 0.45 * progress
				orb.scale = Vector3.ONE * 0.30 * pulse
	elif kind == "W" and is_instance_valid(model.get("horn")):
		var bugling: bool = enemy.alive and state == "bugle"
		if is_instance_valid(model.horn_glow):
			model.horn_glow.visible = bugling
		if bugling:
			var pulse := 1.0 if reduced_motion else (1.0 + 0.09 * sin(float(tick_now) * 0.65))
			model.horn.scale = Vector3(pulse, pulse, 1.0 + (pulse - 1.0) * 0.6)
			model.horn.rotation.x = -0.08
			for i in 2:
				model.arms[i].rotation.x = -0.78
				model.arms[i].rotation.z = (i * 2 - 1) * -0.18
		else:
			model.horn.scale = Vector3.ONE
			model.horn.rotation.x = 0.0
	if enemy.alive and int(enemy.get("bell_stun_until", -1)) > tick_now:
		body.rotation.z += (0.04 if reduced_motion else 0.14) * sin(float(tick_now) * 0.45)
	if boss:
		_pose_boss(enemy, model, progress)
		if kind == "king":
			var opened := 0.0
			if not enemy.left_hammer and not enemy.right_hammer:
				if state == "doors":
					opened = smoothstep(0.0, 1.0, progress)
				elif state != "stagger" or bool(enemy.get("trip_stagger", false)):
					opened = 1.0
			for i in 2:
				model.doors[i].rotation.y = (i * 2 - 1) * 1.03 * opened
			model.pendulum.rotation.z = sin(float(tick_now) * 0.11) * 0.38 if opened > 0.0 and enemy.weak != "pendulum" else 0.0
	body.scale = Vector3.ONE
	var response: Dictionary = reactions.get(id, {})
	if not response.is_empty():
		var elapsed := tick_now - int(response.start)
		match String(response.kind):
			"hit":
				if elapsed < 8:
					var flex := rise_fall(elapsed, 2, 6)
					body.rotation.x -= deg_to_rad(6.0 * flex)
					body.scale.z = 1.0 - 0.08 * flex
			"sticky", "boss_nose_extend":
				if elapsed >= 0 and elapsed < 6:
					var amp := 0.05 if reduced_motion else 0.10
					var jelly := (-1.0 if elapsed % 2 == 1 else 1.0) * amp * (1.0 - float(elapsed) / 6.0)
					body.scale = Vector3(1.0 + jelly, 1.0 - jelly, 1.0)
			"blast_recovery", "interrupt", "boss_trip":
				if elapsed < 18:
					body.rotation.x -= deg_to_rad(15.0 * rise_fall(elapsed, 3, 15))
			"stumble":
				body.rotation.z += deg_to_rad(9.0 * maxf(0.0, 1.0 - elapsed / 24.0))
	if enemy.stun_until > tick_now and enemy.follow_up_used:
		body.rotation.x = -0.48
		body.position.y = -0.28
	if enemy.alive and state == "slip":
		var slip_arc := sin(PI * progress)
		var wobble := sin(float(age) * 0.55) * 0.18
		body.rotation.x = -0.82 - 0.16 * slip_arc
		body.rotation.z = wobble
		body.position.y = -0.26
		for i in 2:
			model.limbs[i].rotation.x = -0.95 + (i * 2 - 1) * wobble * 1.4
			model.arms[i].rotation.x = -0.85
			model.arms[i].rotation.z = (i * 2 - 1) * (0.55 + wobble)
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
		var flutter_amp := 0.028 if reduced_motion else 0.056
		var flutter_ramp := clampf(1.0 - remaining / 18.0, 0.0, 1.0)
		var flutter := sin(remaining * 0.92) * flutter_amp * (0.45 + 0.55 * flutter_ramp) if remaining < 18.0 else 0.0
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
			var golden: bool = slot == 2 and bool(projectile.get("golden", false))
			var body := art.projectile(action, slot, projectile.radius, false, golden)
			var trail: Node3D
			var streaks: Array[MeshInstance3D] = []
			if slot != 2:
				trail = art.node(action)
				var tints := [Color("#799c32a0"), Color("#e6ffd5d8"), Color("#d3f7b6ca")] if slot == 1 else [Color(Art.SPIT, 0.24)]
				for tint: Color in tints:
					streaks.append(art.shape(trail, "ball", Vector3.ZERO, Vector3.ONE, tint, true))
			flights[id] = {"body": body, "trail": trail, "streaks": streaks, "distance": 0.0, "radius": projectile.radius, "golden": golden}
		var visual: Dictionary = flights[id]
		var origin: Vector3 = projectile.start
		var logical: Vector3 = projectile.position
		var start: Vector3 = flight_starts.get(id, origin)
		var distance: float = projectile.distance
		var position := logical + (start - origin) * maxf(0.0, 1.0 - distance)
		visual.body.global_position = position
		visual.distance = distance
		if slot == 2:
			var roll_spin := 18.0 if bool(projectile.get("rolling", false)) else 6.0
			visual.body.rotation.x = deg_to_rad(roll_spin * (tick_now - int(projectile.born)))
			visual.body.scale = Vector3.ONE * float(projectile.get("katamari_scale", 1.0))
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

func _update_enemy_projectiles(enemy_projectiles: Array[Dictionary]) -> void:
	var active := {}
	for proj: Dictionary in enemy_projectiles:
		if not proj.alive:
			continue
		var id: int = proj.id
		active[id] = true
		if not enemy_flight_models.has(id):
			enemy_flight_models[id] = art.enemy_projectile(action, proj.kind, float(proj.radius))
		var visual: Node3D = enemy_flight_models[id]
		visual.global_position = proj.position
		var age := float(tick_now - int(proj.born))
		if proj.kind == "flywheel":
			visual.rotation.z = age * 0.35
		else:
			visual.rotation.x = age * 0.18
			visual.rotation.y = age * 0.14
	for id: int in enemy_flight_models.keys():
		if active.has(id):
			continue
		enemy_flight_models[id].queue_free()
		enemy_flight_models.erase(id)

func _react(event: Dictionary) -> void:
	var kind: String = event.kind
	var enemy: Dictionary = event.enemy
	var position: Vector3 = event.position
	if kind == "impact":
		return
	reactions[enemy.id] = {"kind": kind, "start": tick_now, "position": position, "direction": event.get("direction", Vector3.FORWARD), "slot": event.get("slot", -1)}
	if event.get("source", "player") == "player" and (kind in ["detach", "pop"] or bool(event.get("weak", false))):
		_brass_spark_ring(position)
	match kind:
		"kill":
			sound.cue("down", position)
		"pop":
			sound.cue("pop", position)
			_pop_burst(position)
		"detach":
			sound.cue("detach", position)
			_detach(event)
		"interrupt", "boss_trip":
			sound.cue("snap", position)
		"sticky", "boss_nose_extend":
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

func _blast(position: Vector3, radius: float, golden := false) -> void:
	var center := Vector3(position.x, 0.027, position.z)
	var group := art.node(action, center)
	var ring_color := Color("#ffe066d0") if golden else Color("#a65d3290")
	var crown_color := Color("#f0b840b8") if golden else Color("#a5623890")
	var ring := art.ring(group, Vector3.ZERO, radius - 0.074, radius, ring_color, true)
	var crown := art.mud_crown(group, radius, crown_color)
	var puddle := art.shape(group, "ball", Vector3(0, 0.006, 0), Vector3(0.82, 0.055, 0.70), Color("#b57e28") if golden else Color("#6e3f29"))
	var droplets := []
	var materials := []
	var alphas := [0.58 if golden else 0.27, 0.52 if golden else 0.37, 0.53, 0.47]
	for mesh in [ring, crown, puddle]:
		var fade := mesh.material_override.duplicate() as StandardMaterial3D
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = fade
		materials.append(fade)
	var splat_fade := art.material(Color("#d9a2308f") if golden else Color("#8a4d2e8f"), true).duplicate() as StandardMaterial3D
	materials.append(splat_fade)
	var count := 4 if reduced_motion else 9
	var impact_height := clampf(position.y - center.y, 0.0, 1.65)
	for i in count:
		var angle := TAU * i / count + 0.27
		var radial := Vector3(cos(angle), 0, sin(angle))
		var distance := radius * (0.54 + 0.08 * (i % 5))
		var drop_size := 0.13 + 0.027 * (i % 3)
		var tint := (Art.GOLD if i % 2 == 0 else Art.GOLD_LIGHT) if golden else (Art.BOMB if i % 2 == 0 else Color("#ac693f"))
		var drop := art.shape(group, "ball", Vector3.UP * impact_height, Vector3(drop_size * 0.95, drop_size, drop_size * 1.24), tint, true)
		var splat := art.shape(group, "ball", radial * distance + Vector3.UP * 0.013, Vector3(drop_size * 2.5, 0.030, drop_size * 1.27), tint, true)
		splat.rotation.y = -angle
		splat.material_override = splat_fade
		splat.hide()
		droplets.append({"drop": drop, "splat": splat, "radial": radial, "distance": distance})
	effects.append({"kind": "blast", "node": group, "start": tick_now, "duration": 50, "ring": ring, "crown": crown, "puddle": puddle, "drops": droplets, "height": impact_height, "reduced": reduced_motion, "materials": materials, "alphas": alphas, "golden": golden})
	sound.cue("blast", position)
	_add_camera_shake(position, 0.9, 12, true)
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

func _goo_blast(position: Vector3, radius: float) -> void:
	var center := Vector3(position.x, 0.032, position.z)
	var group := art.node(action, center)
	var green_ring := art.ring(group, Vector3.ZERO, radius - 0.11, radius, Color("#b2f054cc"), true)
	var inner_crown := art.mud_crown(group, radius * 0.58, Color("#8a4b2bc8"))
	var outer_crown := art.mud_crown(group, radius, Color("#8ed638bc"))
	var materials := []
	var alphas := [0.76, 0.68, 0.64]
	for mesh in [green_ring, inner_crown, outer_crown]:
		var fade := mesh.material_override.duplicate() as StandardMaterial3D
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = fade
		materials.append(fade)
	var droplets := []
	var count := 4 if reduced_motion else 8
	var impact_height := clampf(position.y - center.y, 0.2, 1.55)
	for i in count:
		var angle := TAU * i / count + 0.19
		var radial := Vector3(cos(angle), 0, sin(angle))
		var distance := radius * (0.62 + 0.09 * (i % 4))
		var drop_size := 0.12 + 0.025 * (i % 3)
		var tint := Art.NOSE if i % 2 == 0 else Art.BOMB
		var drop := art.shape(group, "ball", Vector3.UP * impact_height, Vector3(drop_size, drop_size, drop_size * 1.25), tint, true)
		droplets.append({"drop": drop, "radial": radial, "distance": distance})
	effects.append({
		"kind": "goo_blast", "node": group, "start": tick_now, "duration": 40,
		"ring": green_ring, "inner_crown": inner_crown, "outer_crown": outer_crown,
		"drops": droplets, "height": impact_height, "reduced": reduced_motion,
		"materials": materials, "alphas": alphas,
	})
	sound.cue("goo_blast", position)
	_add_camera_shake(position, 1.4, 16, true)

func _mud_splash(position: Vector3, radius: float) -> void:
	var center := Vector3(position.x, 0.04, position.z)
	var group := art.node(action, center)
	var water_ring := art.ring(group, Vector3.ZERO, radius * 0.72, radius * 0.88, Color("#8ee6f2cc"), true)
	var fade := water_ring.material_override.duplicate() as StandardMaterial3D
	fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_ring.material_override = fade
	var drops := []
	var count := 4 if reduced_motion else 7
	for i in count:
		var angle := TAU * i / count + 0.31
		var radial := Vector3(cos(angle), 0, sin(angle))
		var tint := Art.SPIT if i % 2 == 0 else Color("#5e8b82")
		var drop := art.shape(group, "ball", Vector3.ZERO, Vector3(0.11, 0.08, 0.11), tint, true)
		drops.append({"drop": drop, "radial": radial, "distance": radius * (0.55 + 0.12 * (i % 3))})
	effects.append({
		"kind": "mud_splash", "node": group, "start": tick_now, "duration": 20,
		"ring": water_ring, "drops": drops, "reduced": reduced_motion,
		"materials": [fade], "alphas": [0.75],
	})

func _sound_wave(position: Vector3, radius: float, outer_color: Color, inner_color: Color, duration: int) -> void:
	var center := Vector3(position.x, 0.05, position.z)
	var group := art.node(action, center)
	var ground_ring := art.ring(group, Vector3.ZERO, maxf(0.1, radius - 0.14), radius, outer_color, true)
	var air_height := clampf(position.y - center.y, 0.6, 2.8)
	var air_ring := art.ring(group, Vector3(0.0, air_height, 0.0), maxf(0.1, radius * 0.68 - 0.10), radius * 0.68, inner_color, true)
	var materials := []
	var alphas := [outer_color.a, inner_color.a]
	for mesh in [ground_ring, air_ring]:
		var fade := mesh.material_override.duplicate() as StandardMaterial3D
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = fade
		materials.append(fade)
	effects.append({
		"kind": "wave_ring", "node": group, "start": tick_now, "duration": duration,
		"ground_ring": ground_ring, "air_ring": air_ring, "reduced": reduced_motion,
		"materials": materials, "alphas": alphas,
	})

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

func _pop_burst(position: Vector3) -> void:
	var group := art.node(action, position)
	var flash := art.ring(group, Vector3.ZERO, 0.14, 0.30, Color("#fff0aecc"), true)
	var flash_mat := flash.material_override.duplicate() as StandardMaterial3D
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = flash_mat
	var shreds := []
	var count := 4 if reduced_motion else 8
	for i in count:
		var angle := TAU * i / count + 0.25
		var dir := Vector3(cos(angle), 0.35 * sin(angle * 2.0), sin(angle)).normalized()
		var tint := Art.ORANGE if i % 2 == 0 else Art.CREAM
		var shred := art.shape(group, "ball", Vector3.ZERO, Vector3(0.11, 0.05, 0.11), tint, true)
		shreds.append({"node": shred, "dir": dir})
	effects.append({
		"kind": "pop_burst", "node": group, "start": tick_now, "duration": 16,
		"ring": flash, "shreds": shreds, "materials": [flash_mat], "alphas": [0.82],
	})

func _balloon_drop_wave(position: Vector3, radius: float) -> void:
	var center := Vector3(position.x, 0.035, position.z)
	var group := art.node(action, center)
	var wave := art.ring(group, Vector3.ZERO, radius - 0.14, radius, Color("#ffba5acc"), true)
	var wave_mat := wave.material_override.duplicate() as StandardMaterial3D
	wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wave.material_override = wave_mat
	var dust := art.shape(group, "pipe", Vector3(0, 0.01, 0), Vector3(radius * 1.4, 0.03, radius * 1.4), Color("#c28a5666"), true)
	var dust_mat := dust.material_override.duplicate() as StandardMaterial3D
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.material_override = dust_mat
	effects.append({
		"kind": "balloon_drop", "node": group, "start": tick_now, "duration": 24,
		"ring": wave, "dust": dust, "materials": [wave_mat, dust_mat], "alphas": [0.80, 0.42],
	})
	sound.cue("blast", position)

func _intercept_burst(position: Vector3) -> void:
	var group := art.node(action, position)
	var spark_ring := art.ring(group, Vector3.ZERO, 0.18, 0.34, Color("#ffe37acc"), true)
	spark_ring.rotation.x = PI / 2.0
	var ring_mat := spark_ring.material_override.duplicate() as StandardMaterial3D
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_ring.material_override = ring_mat
	var sparks := []
	var count := 4 if reduced_motion else 8
	for i in count:
		var angle := TAU * i / count
		var dir := Vector3(cos(angle), sin(angle) * 0.75, 0.35 * cos(angle * 2.0)).normalized()
		var tint := Color("#ff5b2e") if i % 2 == 0 else Color("#fff2a8")
		var spark := art.shape(group, "ball", Vector3.ZERO, Vector3(0.09, 0.09, 0.09), tint, true)
		sparks.append({"node": spark, "dir": dir})
	effects.append({
		"kind": "intercept", "node": group, "start": tick_now, "duration": 14,
		"ring": spark_ring, "sparks": sparks, "materials": [ring_mat], "alphas": [0.88],
	})
	sound.cue("intercept", position)

func _wall_hit(event: Dictionary) -> void:
	var section := _section(event.theta)
	var enemy: Dictionary = event.get("enemy", {})
	var boss: bool = event.get("projectile_kind", "").is_empty() and not enemy.is_empty() and enemy.get("kind", "") in ["mini", "king"]
	sections[section].crack.show()
	sound.cue("boss_wall" if boss else "wall", event.position)
	_splash(event.position, Vector3.DOWN, 2)
	if boss:
		_add_camera_shake(event.position, 1.4, 16, false)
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
			"goo_blast":
				var goo_rise := rise_fall(age, 8, 16)
				var goo_advance := minf(1.0, float(age) / 10.0)
				var goo_width := 0.18 + goo_advance * 0.82
				effect.ring.scale = Vector3(goo_width, 1.0, goo_width)
				effect.ring.visible = age < 30
				effect.inner_crown.visible = age > 0 and age < 24
				effect.inner_crown.scale = Vector3(goo_width, (0.34 if effect.reduced else 0.72) * goo_rise, goo_width)
				effect.outer_crown.visible = age > 1 and age < 28
				effect.outer_crown.scale = Vector3(goo_width, (0.28 if effect.reduced else 0.58) * goo_rise, goo_width)
				_fade_effect(effect, 1.0 - smoothstep(18.0, 40.0, float(age)))
				for drop_index in range(effect.drops.size()):
					var drop: Dictionary = effect.drops[drop_index]
					var air_ticks := 14 + (drop_index % 3) * 2
					var ratio := clampf(float(age + 1) / air_ticks, 0.0, 1.0)
					var flight_height := float(effect.height) * (1.0 - ratio) + sin(PI * ratio) * (0.32 if effect.reduced else 0.72)
					drop.drop.visible = ratio < 1.0
					drop.drop.position = drop.radial * float(drop.distance) * ratio + Vector3.UP * flight_height
			"mud_splash":
				var splash_width := 0.25 + 0.85 * fraction
				effect.ring.scale = Vector3(splash_width, 1.0, splash_width)
				_fade_effect(effect, 1.0 - fraction)
				for drop: Dictionary in effect.drops:
					var h := sin(PI * fraction) * (0.24 if effect.reduced else 0.52)
					drop.drop.position = drop.radial * float(drop.distance) * fraction + Vector3.UP * h
					drop.drop.visible = fraction < 0.95
			"pop_burst":
				var pop_scale := 0.4 + 1.4 * fraction
				effect.ring.scale = Vector3.ONE * pop_scale
				_fade_effect(effect, 1.0 - fraction)
				for shred: Dictionary in effect.shreds:
					shred.node.position = shred.dir * (0.65 * fraction) + Vector3.DOWN * (0.45 * fraction * fraction)
					shred.node.scale = Vector3.ONE * maxf(0.1, 1.0 - fraction)
			"balloon_drop":
				var drop_width := 0.22 + 0.88 * fraction
				effect.ring.scale = Vector3(drop_width, 1.0, drop_width)
				effect.dust.scale = Vector3(drop_width, 1.0, drop_width)
				_fade_effect(effect, 1.0 - fraction)
			"intercept":
				var burst_scale := 0.5 + 1.5 * fraction
				effect.ring.scale = Vector3.ONE * burst_scale
				_fade_effect(effect, 1.0 - fraction)
				for spark: Dictionary in effect.sparks:
					spark.node.position = spark.dir * (0.72 * fraction)
					spark.node.scale = Vector3.ONE * maxf(0.1, 1.0 - fraction)
			"wave_ring":
				var wave_width := 0.16 + 0.84 * fraction
				effect.ground_ring.scale = Vector3(wave_width, 1.0, wave_width)
				var air_width := 0.22 + 0.78 * fraction
				effect.air_ring.scale = Vector3(air_width, 1.0, air_width)
				_fade_effect(effect, 1.0 - fraction)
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
			"mouth_mist":
				for drop: Dictionary in effect.drops:
					drop.node.position = drop.velocity * fraction
					drop.node.scale = drop.base_scale * (1.0 - 0.55 * fraction)
				_fade_effect(effect, 1.0 - fraction)
			"finger_ring":
				var ring_progress := minf(1.0, float(age) / maxf(1.0, float(effect.duration - 1)))
				var radius := lerpf(float(effect.start_radius), float(effect.end_radius), ring_progress)
				effect.ring.scale = Vector3(radius, radius, radius)
				_fade_effect(effect, 1.0 - fraction)
			"brass_spark":
				var spark_progress := minf(1.0, float(age) / maxf(1.0, float(effect.duration - 1)))
				var spark_radius := lerpf(float(effect.start_radius), float(effect.end_radius), spark_progress)
				visual.scale = Vector3.ONE * spark_radius
				_fade_effect(effect, 1.0 - fraction * 0.85)
			"booger_cord":
				var cord_a: Vector3 = effect.from_a.lerp(effect.mid, minf(1.0, fraction * 2.2))
				var cord_b: Vector3 = effect.from_b.lerp(effect.mid, minf(1.0, fraction * 2.2))
				if cord_a.distance_squared_to(cord_b) > 0.001:
					art.align_bar(effect.cord, cord_a, cord_b, lerpf(0.16, 0.03, fraction))
				effect.burst.scale = Vector3.ONE * (0.25 + 1.35 * fraction)
				_fade_effect(effect, 1.0 - fraction)
			"corn_burst":
				for kernel: Dictionary in effect.kernels:
					var k_pos: Vector3 = kernel.dir * (float(effect.radius) * fraction) + Vector3.UP * (0.45 * sin(PI * fraction))
					kernel.node.position = k_pos
				_fade_effect(effect, 1.0 - fraction * 0.8)
			"line":
				pass
		if age >= effect.duration:
			if not effect.get("persistent", false):
				visual.queue_free()
			effects.remove_at(i)

func _mouth_mist() -> void:
	if not is_instance_valid(mouth_anchor) or not is_instance_valid(camera):
		return
	var group := art.node(action, mouth_anchor.global_position)
	group.global_basis = camera.global_basis
	var material := art.material(Color(Art.SPIT, 0.65), true).duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var velocities: Array[Vector3] = [
		Vector3(-0.045, 0.014, -0.14),
		Vector3(0.0, 0.024, -0.17),
		Vector3(0.048, 0.012, -0.135),
	]
	var scales: Array[Vector3] = [
		Vector3(0.012, 0.010, 0.018),
		Vector3(0.014, 0.012, 0.022),
		Vector3(0.011, 0.009, 0.017),
	]
	var drops := []
	for i in velocities.size():
		var drop := art.shape(group, "ball", Vector3.ZERO, scales[i], Art.SPIT, true)
		drop.material_override = material
		drops.append({"node": drop, "velocity": velocities[i], "base_scale": scales[i]})
	effects.append({
		"kind": "mouth_mist", "node": group, "start": tick_now, "duration": 6,
		"drops": drops, "materials": [material], "alphas": [0.65],
	})

func _finger_snap_ring() -> void:
	if hands.is_empty() or not is_instance_valid(hands[0].anchor) or not is_instance_valid(camera):
		return
	var anchor: Node3D = hands[0].anchor
	var group := art.node(action, anchor.global_position)
	group.global_basis = camera.global_basis
	var snap_ring := art.ring(group, Vector3.ZERO, 0.72, 1.0, Color("#c7ff5ee0"), true)
	snap_ring.rotation.x = PI / 2.0
	var fade := snap_ring.material_override.duplicate() as StandardMaterial3D
	fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snap_ring.material_override = fade
	snap_ring.scale = Vector3.ONE * 0.015
	effects.append({
		"kind": "finger_ring", "node": group, "ring": snap_ring,
		"start": tick_now, "duration": 5,
		"start_radius": 0.015, "end_radius": 0.075,
		"materials": [fade], "alphas": [0.88],
	})

func _booger_snap_effect(event: Dictionary) -> void:
	var mid: Vector3 = event.get("position", Vector3.UP)
	var from_a: Vector3 = event.get("from_a", mid + Vector3.LEFT)
	var from_b: Vector3 = event.get("from_b", mid + Vector3.RIGHT)
	var group := art.node(action)
	var cord := art.bar(group, from_a, from_b, 0.16, Color("#b8ff47e6"), true)
	var cord_mat := cord.material_override.duplicate() as StandardMaterial3D
	cord_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cord.material_override = cord_mat
	var burst := art.ring(group, mid, 0.25, 0.45, Color("#d4ff70dd"), true)
	burst.rotation.x = PI / 2.0
	var burst_mat := burst.material_override.duplicate() as StandardMaterial3D
	burst_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst.material_override = burst_mat
	effects.append({
		"kind": "booger_cord", "node": group, "cord": cord, "burst": burst,
		"from_a": from_a, "from_b": from_b, "mid": mid,
		"start": tick_now, "duration": 14,
		"materials": [cord_mat, burst_mat], "alphas": [0.90, 0.86],
	})
	sound.cue("snap", mid)
	sound.cue("goo_blast", mid)
	_brass_spark_ring(mid)
	_add_camera_shake(mid, 1.1, 12, true)

func _barrel_blast_effect(position: Vector3, radius: float) -> void:
	_sound_wave(position, radius, Color("#ff3b7fe6"), Color("#38e2ffd8"), 26)
	_brass_spark_ring(position)
	sound.cue("blast", position)
	_add_camera_shake(position, 1.25, 14, true)

func _corn_shrapnel_effect(position: Vector3, radius: float) -> void:
	var group := art.node(action, position + Vector3.UP * 0.18)
	var k_mat := art.material(Color("#ffd84ae8"), true).duplicate() as StandardMaterial3D
	k_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var kernels := []
	for i in 8:
		var ang := deg_to_rad(22.5 + float(i) * 45.0)
		var dir := Vector3(sin(ang), 0.0, -cos(ang))
		var node := art.shape(group, "ball", Vector3.ZERO, Vector3(0.16, 0.12, 0.20), Art.GOLD, true)
		node.material_override = k_mat
		kernels.append({"node": node, "dir": dir})
	effects.append({
		"kind": "corn_burst", "node": group, "kernels": kernels, "radius": radius,
		"start": tick_now, "duration": 14,
		"materials": [k_mat], "alphas": [0.92],
	})

func _brass_spark_ring(position: Vector3) -> void:
	var group := art.node(action, position)
	if is_instance_valid(camera):
		group.global_basis = camera.global_basis
	var outer_ink := art.ring(group, Vector3.ZERO, 0.86, 1.04, Color(Art.INK, 0.85), true)
	outer_ink.rotation.x = PI / 2.0
	var brass_ring := art.ring(group, Vector3.ZERO, 0.68, 0.94, Color("#ffd25af0"), true)
	brass_ring.rotation.x = PI / 2.0
	var materials := []
	var alphas := [0.85, 0.95]
	for mesh in [outer_ink, brass_ring]:
		var fade := mesh.material_override.duplicate() as StandardMaterial3D
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = fade
		materials.append(fade)
	for q in 4:
		var angle := PI * 0.25 + q * PI * 0.5
		var dir := Vector3(cos(angle), sin(angle), 0.0)
		var spark := art.shape(group, "box", dir * 1.12, Vector3(0.32, 0.11, 0.06), Color("#ffd25af0"), true)
		spark.rotation.z = angle
		spark.material_override = materials[1]
	group.scale = Vector3.ONE * 0.08
	effects.append({
		"kind": "brass_spark", "node": group, "start": tick_now, "duration": 5,
		"start_radius": 0.08, "end_radius": 0.34,
		"materials": materials, "alphas": alphas,
	})

func _add_camera_shake(position: Vector3, max_deg: float, duration: int, use_distance := true) -> void:
	var dist_factor := 1.0
	if use_distance:
		var cam_pos := camera.global_position if is_instance_valid(camera) else Vector3(0.0, 1.65, 0.0)
		var dist := cam_pos.distance_to(position)
		dist_factor = lerpf(1.0, 0.35, clampf((dist - 4.5) / 11.5, 0.0, 1.0))
	var dir_sign := 1.0
	if is_instance_valid(camera):
		var local_pos := camera.to_local(position)
		if local_pos.x < -0.05:
			dir_sign = -1.0
	camera_shakes.append({
		"start": tick_now,
		"duration": duration,
		"peak": max_deg * dist_factor,
		"sign": dir_sign,
	})

func apply_camera_shake(target_camera: Camera3D, viewport_size: Vector2, reticle_pos: Vector2) -> void:
	var best_roll := 0.0
	for i in range(camera_shakes.size() - 1, -1, -1):
		var shake: Dictionary = camera_shakes[i]
		var age := tick_now - int(shake.start)
		if age < 0:
			continue
		if age >= int(shake.duration):
			camera_shakes.remove_at(i)
			continue
		var u := float(age) / float(shake.duration)
		var value := float(shake.peak) * float(shake.sign) * pow(1.0 - u, 1.6) * cos(float(age) * TAU / 5.0)
		if absf(value) > absf(best_roll):
			best_roll = value
	if reduced_motion or absf(best_roll) < 0.0001:
		camera_roll_deg = 0.0
		return
	camera_roll_deg = best_roll
	if not is_instance_valid(target_camera) or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var r_local := target_camera.project_local_ray_normal(viewport_size * reticle_pos).normalized()
	var logical_basis := target_camera.basis
	target_camera.basis = logical_basis * Basis(r_local, deg_to_rad(camera_roll_deg))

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
