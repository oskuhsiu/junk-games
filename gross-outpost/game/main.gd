extends Node3D

const EnemyField = preload("res://encounters.gd")
const Campaign = preload("res://campaign.gd")
const Arsenal = preload("res://weapons.gd")
const Profile = preload("res://profile.gd")
const Presentation = preload("res://arena.gd")
const Interface = preload("res://interface.gd")

const MOUSE_POINTER := -1
const KEYBOARD_FIRE := -2
const MENU_DIRECTIONS := {
	KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT,
	KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN,
}
const MENU_DEFAULTS := {
	"lobby": "start", "settings": "motion", "talents": "back",
	"supply": "card_0", "contract": "contract_left", "pause": "continue", "result": "next",
}
const LEVELS_PER_PAGE := 4
const SUPPLY_THRESHOLDS := [80, 200, 360, 560]
const TALENTS := ["pierce", "part_pierce", "stumble", "follow_up", "slick_master", "triple_pile", "fast_flip", "clutch_brace"]
const FEVER_MAX := 100.0
const FEVER_DURATION_TICKS := 360
const FEVER_COOLDOWN_TICKS := 180
const COMBO_TIMEOUT_TICKS := 480

var encounters = EnemyField.new()
var weapons = Arsenal.new()
var profile = Profile.new()
var arena = Presentation.new()
var hud = Interface.new()
var frame := SubViewportContainer.new()
var viewport := SubViewport.new()
var camera := Camera3D.new()

var state := "lobby"
var ui_revision := 0
var keyboard_menu := false
var focused_action := ""
var menu_focus: String:
	get:
		if not keyboard_menu or state == "battle" or hud.drawn_revision != ui_revision or hud.regions.is_empty():
			return ""
		if hud.regions.has(focused_action):
			return focused_action
		var preferred: String = MENU_DEFAULTS[state] if profile_error.is_empty() else "profile_retry"
		if hud.regions.has(preferred):
			return preferred
		return "retry" if state == "result" and hud.regions.has("retry") else hud.regions.keys().front()

var return_state := "battle"
var tick := 0
var level := 1
var level_page := 0
var level_pages := ceili(float(Campaign.LEVEL_NAMES.size()) / LEVELS_PER_PAGE)
var wall := EnemyField.WALL_MAX_HP
var wall_damage_scale := 1.0
var won := false
var gained := 0
var last_stars := 0
var result_frames := 0
var profile_error := ""
var write_pending := false
var thresholds: Array[int] = [80, 200, 360, 560]
var card_options: Array[String] = []
var last_events: Array[Dictionary] = []
var bomb_preview: Dictionary = {"valid": false}

var yaw := 0.0
var pitch := 0.0
var queued_aim := Vector2.ZERO
var motion_ready := false
var last_tilt := 0.0
var ios_landscape_sign := 1.0
var ios_landscape_known := false
var aim_finger := -1
var recenter := false
var pending_flip := 0
var pending_switch := 0
var weapon_finger := -1
var fire_held := false
var fire_tap := false
var captured: Dictionary = {}
var wait_for_aim_release := false
var mouse_aim := false
var reticle_until := -1
var reticle_weak := false
var reticle_kick_tick := -99
var reticle_kick_peak := 0.0
var reticle_kick_duration := 0
var reticle_high_value_tick := -99
var threat_since: Dictionary = {}
var wall_hit_at := -100
var wall_brace_ready := 0
var wall_alerts: Dictionary = {}
var paint_splats: Array[Dictionary] = []
var _paint_splat_corner := 0
var combo := 0
var fever := 0.0
var fever_until := -1
var fever_cooldown_until := -1
var last_kill_tick := -1
var skill_events := 0

func _ready() -> void:
	add_child(frame)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.stretch = true
	frame.hide()
	frame.add_child(viewport)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.add_child(arena)
	viewport.add_child(camera)
	camera.position = Vector3(0.0, 1.65, 0.0)
	camera.fov = 60.0
	camera.current = true
	arena.set_camera(camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.game = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	if OS.has_feature("mobile"):
		DisplayServer.orientation_changed.connect(_pause_on_system_interruption)
	_layout()
	_load_profile()
	encounters.reset(level)
	_set_view()

func _layout() -> void:
	var window_size := Vector2(get_window().size)
	var safe := Rect2(Vector2.ZERO, window_size)
	if OS.has_feature("mobile"):
		var native := DisplayServer.get_display_safe_area()
		if native.size.x > 0 and native.size.y > 0:
			safe = safe.intersection(Rect2(native))
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		safe = Rect2(Vector2.ZERO, window_size)
	var h := minf(safe.size.y, safe.size.x * 0.75)
	var fitted := Vector2(h * 4.0 / 3.0, h)
	if OS.has_feature("mobile") and fitted != frame.size and state == "battle":
		_pause()
	if OS.has_feature("mobile"):
		frame.stretch_shrink = maxi(1, floori(h / Interface.PAGE.y))
		viewport.msaa_3d = Viewport.MSAA_DISABLED if frame.stretch_shrink > 1 else Viewport.MSAA_2X
	frame.size = fitted
	frame.position = safe.get_center() - frame.size * 0.5
	hud.position = frame.position
	hud.size = frame.size

func _physics_process(delta: float) -> void:
	if OS.has_feature("ios"):
		_sync_ios_landscape(Input.get_gravity())
	if state == "battle":
		if OS.has_feature("mobile"):
			apply_motion_sample(Input.get_gravity(), Input.get_gyroscope(), delta)
		else:
			var direction := Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up")
			wait_for_aim_release = wait_for_aim_release and direction != Vector2.ZERO
			if not wait_for_aim_release:
				queued_aim += direction * 74.0 * delta
		advance()
		hud.queue_redraw()
	elif state == "result" and result_frames < 90:
		result_frames += 1
		arena.sync(encounters, [], tick + result_frames - 1)
		hud.queue_redraw()
		if result_frames == 90:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_clear_input()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause_on_system_interruption()

func _pause_on_system_interruption(_orientation: int = 0) -> void:
	captured.clear()
	if state in ["battle", "supply", "contract"]:
		_pause()

func _sync_ios_landscape(device_gravity: Vector3) -> void:
	if device_gravity.length_squared() < 1.0:
		return
	var threshold := 4.5 if ios_landscape_known else 1.2
	if absf(device_gravity.x) > threshold and absf(device_gravity.z) < 9.7:
		var next_sign := -1.0 if device_gravity.x > 0.0 else 1.0
		if not ios_landscape_known or next_sign != ios_landscape_sign:
			ios_landscape_sign = next_sign
			ios_landscape_known = true
			motion_ready = false

func ipad_screen_vector(device_vector: Vector3) -> Vector3:
	return Vector3(-ios_landscape_sign * device_vector.y, ios_landscape_sign * device_vector.x, device_vector.z)

func apply_motion_sample(gravity: Vector3, rate: Vector3, elapsed: float, from_ios_sensor: bool = OS.has_feature("ios")) -> void:
	if gravity.length_squared() < 1.0:
		motion_ready = false
		return
	if from_ios_sensor:
		_sync_ios_landscape(gravity)
		gravity = ipad_screen_vector(gravity)
		rate = ipad_screen_vector(rate)
	var up := -gravity.normalized()
	if up.y * up.y + up.z * up.z < 0.04:
		motion_ready = false
		return
	var tilt := atan2(-up.z, up.y)
	if motion_ready and elapsed > 0.0 and elapsed <= 0.1:
		var yaw_rate := rate.dot(up)
		if absf(yaw_rate) > 0.008:
			queued_aim.x -= rad_to_deg(yaw_rate * elapsed) * 1.55
		queued_aim.y += rad_to_deg(angle_difference(last_tilt, tilt)) * 1.1
	last_tilt = tilt
	motion_ready = true

func _center_aim() -> void:
	yaw = 0.0
	var ray := camera.project_local_ray_normal(Vector2(viewport.size) * Interface.RETICLE_POSITION)
	pitch = -rad_to_deg(asin(ray.y))

func _set_view() -> void:
	camera.rotation_degrees = Vector3(pitch, -yaw, 0.0)

func advance() -> void:
	if state != "battle":
		return
	if recenter:
		_center_aim()
		recenter = false
	else:
		yaw = wrapf(yaw + queued_aim.x, -180.0, 180.0)
		pitch = wrapf(pitch + queued_aim.y, -180.0, 180.0)
	queued_aim = Vector2.ZERO
	_set_view()
	last_events.clear()
	if fever_until >= 0 and tick >= fever_until:
		fever = 0.0
		fever_until = -1
		fever_cooldown_until = tick + FEVER_COOLDOWN_TICKS
		weapons.fever_active = false
		last_events.append({"kind": "fever_end", "tick": tick})
	weapons.fever_active = is_fever_active()
	encounters.step(tick)
	for landing in encounters.consume_flip_impacts():
		var target: Dictionary = landing.enemy
		var res: String = landing.result
		weapons.record_flip_landing(target, res == "kill")
		var pos := EnemyField.world_point(target.r, target.theta, 0.0)
		last_events.append({
			"kind": res, "tick": landing.tick, "slot": -1, "enemy": target, "part": "body",
			"position": pos, "origin": pos, "direction": Vector3.DOWN, "weak": false, "source": "flip",
		})
	if pending_flip != 0:
		encounters.activate_flip(pending_flip, tick)
		pending_flip = 0
	for flip in encounters.flip_step(tick):
		if flip.age != 0:
			continue
		flip["kind"] = "flip"
		last_events.append(flip)
		for catapult in flip.get("catapults", []):
			weapons.launch_catapult(tick, catapult.origin, catapult.theta, catapult.section, last_events)
		for saved in flip.get("saved", []):
			last_events.append({"kind": "save", "tick": tick, "theta": saved.theta, "enemy": saved.enemy})
	for press in range(pending_switch):
		weapons.request_switch()
	pending_switch = 0
	var aim := camera.project_ray_normal(Vector2(viewport.size) * Interface.RETICLE_POSITION)
	if weapons.requested_slot == Arsenal.BOMB or captured.values().has("fire_bomb"):
		bomb_preview = weapons.bomb_preview(camera.position, aim, encounters)
	else:
		bomb_preview = {"valid": false}
	last_events.append_array(weapons.step(tick, camera.position, aim, fire_held or fire_tap, encounters))
	last_events.append_array(encounters.consume_events())
	fire_tap = false
	for idx in range(paint_splats.size() - 1, -1, -1):
		var splat := paint_splats[idx]
		if tick - int(splat.tick) >= int(splat.duration):
			paint_splats.remove_at(idx)
	for impact in encounters.impacts(tick):
		var applied_damage := roundi(float(impact.damage) * wall_damage_scale)
		if applied_damage > 0:
			combo = 0
		wall = maxi(wall - applied_damage, 0)
		wall_hit_at = tick
		var wing := -1 if impact.theta < -14.0 else (1 if impact.theta > 14.0 else 0)
		var previous: Dictionary = wall_alerts.get(wing, {})
		var damage: int = applied_damage
		if previous.get("tick") == tick:
			damage += previous.damage
		wall_alerts[wing] = {"tick": tick, "damage": damage}
		var wall_pos := Vector3(sin(deg_to_rad(impact.theta)) * 4.5, 1.05, -cos(deg_to_rad(impact.theta)) * 4.5)
		var proj_kind: String = impact.get("projectile_kind", "")
		last_events.append({
			"kind": "wall_hit", "theta": impact.theta, "enemy": impact.enemy,
			"projectile_kind": proj_kind,
			"position": wall_pos,
			"remaining": wall, "damage": applied_damage,
			"strike_count": impact.get("strike_count", 1), "multiplier": impact.get("multiplier", 1.0),
		})
		if proj_kind == "paintball":
			var corner := _paint_splat_corner % 4
			_paint_splat_corner += 1
			paint_splats.append({"tick": tick, "corner": corner, "duration": 120, "theta": impact.theta})
			last_events.append({
				"kind": "paint_splat", "tick": tick, "theta": impact.theta,
				"damage": applied_damage, "corner": corner, "position": wall_pos,
			})
	var cleared: bool = encounters.complete and not encounters.enemies.any(func(enemy): return enemy.alive) and not encounters.has_active_enemy_projectiles()
	if wall > 0:
		_settle_combat_events(last_events)
		if combo > 0 and last_kill_tick >= 0 and tick - last_kill_tick >= COMBO_TIMEOUT_TICKS:
			combo = 0
		if not cleared and not is_fever_active() and tick >= fever_cooldown_until and fever >= FEVER_MAX:
			fever = FEVER_MAX
			fever_until = tick + FEVER_DURATION_TICKS
			weapons.fever_active = true
			last_events.append({"kind": "fever_start", "tick": tick, "duration": FEVER_DURATION_TICKS, "position": Vector3.ZERO})
	if wall == 0 or cleared:
		won = wall > 0
		if not won:
			last_events = last_events.filter(func(event): return event.kind != "save")
		last_events.append({"kind": "win" if won else "loss", "remaining": wall})
		_finish()
	elif profile.data.auto_supply and upgrade_available():
		_supply()
	for event in last_events:
		var kind: String = event.kind
		var from_player: bool = event.get("source", "player") == "player"
		if kind == "fire" and not bool(event.get("jump", false)):
			var slot: int = int(event.slot)
			if slot == Arsenal.MOUTH:
				reticle_kick_tick = tick
				reticle_kick_peak = 2.5
				reticle_kick_duration = 4
			elif slot == Arsenal.NOSE:
				reticle_kick_tick = tick
				reticle_kick_peak = -2.5
				reticle_kick_duration = 5
		if from_player and kind in ["hit", "interrupt", "detach", "kill", "sticky", "boss_nose_extend", "pop", "intercept", "bell_ring", "bugler_backlash", "booger_snap", "barrel_blast"]:
			var high_value: bool = kind in ["detach", "pop", "intercept", "bell_ring", "bugler_backlash", "booger_snap", "barrel_blast"] or bool(event.get("weak", false))
			reticle_weak = high_value or (reticle_until == tick + 6 and reticle_weak)
			reticle_until = tick + 6
			if high_value:
				reticle_high_value_tick = tick
	arena.set_equipped(weapons.slot, weapons.ready(tick))
	arena.set_bomb_preview(bomb_preview)
	arena.set_wall_health(wall)
	arena.present(last_events, tick)
	arena.sync(encounters, weapons.projectiles, tick)
	if state == "battle":
		arena.apply_camera_shake(camera, Vector2(viewport.size), Interface.RETICLE_POSITION)
	else:
		arena.camera_roll_deg = 0.0
		_set_view()
	tick += 1


func _settle_combat_events(events: Array[Dictionary]) -> void:
	for event in events:
		var kind: String = event.kind
		if kind in ["kill", "pop"]:
			last_kill_tick = tick
		if kind == "wall_hit":
			if int(event.get("damage", 0)) > 0:
				combo = 0
		elif kind == "save":
			weapons.add_score(25)
			encounters.add_flip_charge(20, tick)
			var healed := 0
			if wall > 0 and wall < EnemyField.WALL_MAX_HP and tick >= wall_brace_ready:
				var clutch: bool = profile.data.talents.has("clutch_brace")
				var heal_amount := 30 if clutch else 15
				var cooldown := 90 if clutch else 180
				var before := wall
				wall = mini(EnemyField.WALL_MAX_HP, wall + heal_amount)
				healed = wall - before
				wall_brace_ready = tick + cooldown
			event["brace_healed"] = healed
			_record_skill_event(15.0)
		elif ((kind == "kill" and bool(event.get("weak", false))) or kind == "detach") and event.get("source", "player") == "player":
			encounters.add_flip_charge(12, tick)
			_record_skill_event(12.0)
		elif kind == "goo_blast":
			encounters.add_flip_charge(15, tick)
			_record_skill_event(18.0)
		elif kind == "slip":
			if bool(event.get("first_slip", false)):
				encounters.add_flip_charge(10, tick)
				_record_skill_event(12.0)
		elif kind == "poop_catapult":
			_record_skill_event(15.0)
		elif kind == "intercept" and event.get("source", "player") == "player":
			encounters.add_flip_charge(15, tick)
			_record_skill_event(15.0)
		elif kind == "balloon_drop":
			encounters.add_flip_charge(15, tick)
			_record_skill_event(15.0)
		elif kind == "bugler_backlash":
			_record_skill_event(15.0)
		elif kind == "booger_snap":
			encounters.add_flip_charge(15, tick)
			_record_skill_event(15.0)
		elif kind == "barrel_blast":
			encounters.add_flip_charge(15, tick)
			_record_skill_event(15.0)

func _record_skill_event(base_fever: float) -> void:
	skill_events += 1
	combo += 1
	if is_fever_active() or tick < fever_cooldown_until:
		return
	var gain := base_fever * (1.25 if combo >= 5 else 1.0)
	fever = minf(FEVER_MAX, fever + gain)

func _reset_fever_state() -> void:
	combo = 0
	fever = 0.0
	fever_until = -1
	fever_cooldown_until = -1
	last_kill_tick = -1
	skill_events = 0
	weapons.fever_active = false

func is_fever_active() -> bool:
	return fever_until > tick

func fever_progress() -> float:
	if is_fever_active():
		return clampf(float(fever_until - tick) / float(FEVER_DURATION_TICKS), 0.0, 1.0)
	if fever_until >= 0:
		return 0.0
	return clampf(fever / FEVER_MAX, 0.0, 1.0)

func _start() -> void:
	if not profile_error.is_empty():
		return
	encounters.reset(level)
	var active_talents: Array = profile.data.talents
	encounters.max_barricades = 3 if active_talents.has("triple_pile") else 2
	if active_talents.has("slick_master"):
		encounters.slick_knockback = 1.8
		encounters.slick_damage = 1
	if active_talents.has("fast_flip"):
		encounters.flip_charge_multiplier = 1.35
	weapons.reset(active_talents)
	wall = EnemyField.WALL_MAX_HP
	wall_damage_scale = 1.0
	wall_hit_at = -100
	wall_brace_ready = 0
	wall_alerts.clear()
	paint_splats.clear()
	_paint_splat_corner = 0
	_reset_fever_state()
	if active_talents.has("fast_flip"):
		fever = 15.0
	won = false
	gained = 0
	last_stars = 0
	tick = 0
	thresholds.assign(SUPPLY_THRESHOLDS)
	last_events.clear()
	bomb_preview = {"valid": false}
	_center_aim()
	_set_view()
	arena.reset()
	arena.set_level(level)
	arena.set_flip_available(level >= Campaign.FLIP_LEVEL)
	reticle_until = -1
	reticle_weak = false
	reticle_kick_tick = -99
	reticle_kick_peak = 0.0
	reticle_kick_duration = 0
	reticle_high_value_tick = -99
	threat_since.clear()
	_transition("battle")

func _finish() -> void:
	bomb_preview = {"valid": false}
	arena.set_bomb_preview(bomb_preview)
	last_stars = Profile.compute_stars(level, won, wall, skill_events)
	gained = profile.finish(level, won, weapons.milestones, wall, skill_events, weapons.score)
	result_frames = 0
	_transition("result")
	_save_profile()

func upgrade_available() -> bool:
	return not thresholds.is_empty() and weapons.score >= thresholds.front()

func _supply() -> void:
	card_options = weapons.cards(thresholds.front(), level, wall)
	_transition("supply")

func _select(card: String, side: int = 0) -> void:
	weapons.select_card(card, side)
	if card == Arsenal.CLOCKWORK_OVERDRIVE:
		encounters.flip_charge_multiplier += 0.4
		encounters.flip_landing_damage = 2
	elif card == Arsenal.EMERGENCY_REPAIR:
		wall = mini(EnemyField.WALL_MAX_HP, wall + 180)
		wall_damage_scale = 0.8
		arena.set_wall_health(wall)
	if side != 0:
		arena.set_mercenary(side)
	thresholds.pop_front()
	if profile.data.auto_supply and upgrade_available():
		_supply()
	else:
		_transition("battle")

func _pause() -> void:
	return_state = state
	_transition("pause")

func _clear_input() -> void:
	wait_for_aim_release = state == "battle" and Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up") != Vector2.ZERO
	captured.clear()
	fire_tap = false
	fire_held = false
	mouse_aim = false
	pending_flip = 0
	pending_switch = 0
	weapon_finger = -1
	aim_finger = -1
	recenter = false
	queued_aim = Vector2.ZERO
	motion_ready = false

func _transition(next: String) -> void:
	if next == "lobby" and state not in ["settings", "talents"]:
		level_page = floori(float(level - 1) / LEVELS_PER_PAGE)
	state = next
	ui_revision += 1
	focused_action = ""
	_clear_input()
	if state == "lobby":
		_reset_fever_state()
		arena.reset()
	if state != "battle":
		arena.camera_roll_deg = 0.0
		_set_view()
	var frozen := state in ["pause", "supply", "contract"]
	frame.visible = state not in ["lobby", "settings", "talents"]
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if frozen else SubViewport.UPDATE_WHEN_VISIBLE
	arena.set_paused(frozen)
	hud.queue_redraw()

func _load_profile() -> void:
	profile_error = "" if profile.load_profile() == OK else "進度讀取失敗"
	if state == "lobby" and profile_error.is_empty():
		level = profile.data.highest_unlocked
		level_page = floori(float(level - 1) / LEVELS_PER_PAGE)
	arena.set_reduced_motion(profile.data.reduced_motion)

func _save_profile() -> void:
	write_pending = profile.save_profile() != OK
	profile_error = "儲存失敗" if write_pending else ""

func _activate(action: String) -> void:
	if not profile_error.is_empty() and action != "profile_retry":
		return
	hud.queue_redraw()
	match action:
		"start":
			if state == "lobby" and level <= profile.data.highest_unlocked:
				_start()
		"retry":
			if state == "result":
				_start()
		"lobby":
			if not write_pending:
				_transition("lobby")
		"next":
			if state == "result" and won and level < profile.data.highest_unlocked and not write_pending:
				level += 1
				_transition("lobby")
		"page_prev", "page_next":
			var step := -1 if action == "page_prev" else 1
			if state == "lobby" and level_page + step in range(level_pages):
				level_page += step
				if not keyboard_menu:
					focused_action = ""
				elif level_page + step in range(level_pages):
					focused_action = action
				else:
					focused_action = "page_next" if step < 0 else "page_prev"
				captured.clear()
				ui_revision += 1
		"talents", "settings":
			_transition(action)
		"back":
			_transition("lobby")
		"profile_retry":
			if write_pending:
				_save_profile()
			else:
				_load_profile()
		"motion":
			if profile_error.is_empty():
				profile.data.reduced_motion = not profile.data.reduced_motion
				arena.set_reduced_motion(profile.data.reduced_motion)
				_save_profile()
		"supply_mode":
			if profile_error.is_empty():
				profile.data.auto_supply = not profile.data.auto_supply
				_save_profile()
		"upgrade":
			if state == "battle" and upgrade_available():
				_supply()
		"pause":
			_pause()
		"continue":
			_transition(return_state)
		"recenter":
			recenter = true
			motion_ready = false
			queued_aim = Vector2.ZERO
		"switch":
			pending_switch += 1
		"flip_left", "flip_right":
			if state == "battle" and encounters.flip_available and pending_flip == 0:
				pending_flip = -1 if action == "flip_left" else 1
		"contract_back":
			_transition("supply")
		"contract_left", "contract_right":
			_select("守翼合約", -1 if action == "contract_left" else 1)
		"skip":
			result_frames = 90
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_:
			if state == "lobby" and action.begins_with("level_"):
				var selected := int(action.trim_prefix("level_"))
				if selected != level and selected >= 1 and selected <= profile.data.highest_unlocked:
					level = selected
					captured.clear()
					ui_revision += 1
			elif action.begins_with("card_"):
				var card := card_options[int(action.get_slice("_", 1))]
				if card == "守翼合約":
					_transition("contract")
				else:
					_select(card)
			elif action.begins_with("talent_"):
				var id: String = action.trim_prefix("talent_")
				if profile_error.is_empty() and profile.set_talent(id, not profile.data.talents.has(id)):
					_save_profile()

func _menu_key(event: InputEventKey) -> void:
	var code := event.physical_keycode
	if code == KEY_ESCAPE:
		if not profile_error.is_empty():
			return
		keyboard_menu = true
		match state:
			"settings", "talents":
				_activate("back")
			"pause":
				_activate("continue")
			"contract":
				_activate("contract_back")
			"supply":
				_pause()
			"result":
				_activate("skip" if result_frames < 90 else "lobby")
		return
	if hud.drawn_revision != ui_revision or hud.regions.is_empty():
		return
	var current := menu_focus
	if code == KEY_TAB:
		var actions: Array = hud.regions.keys()
		var step := -1 if event.shift_pressed else 1
		var index := actions.find(current)
		if index < 0:
			index = 0 if event.shift_pressed else -1
		focused_action = actions[posmod(index + step, actions.size())]
	elif code in MENU_DIRECTIONS and not current.is_empty():
		var origin: Vector2 = hud.regions[current].get_center()
		var direction: Vector2 = MENU_DIRECTIONS[code]
		var best := INF
		for action in hud.regions:
			var offset: Vector2 = hud.regions[action].get_center() - origin
			var forward := offset.dot(direction)
			if forward <= 0.0:
				continue
			var distance := offset.length_squared() / forward
			if distance < best:
				best = distance
				focused_action = action
	elif code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		keyboard_menu = true
		_activate(menu_focus)
		return
	elif code not in MENU_DIRECTIONS:
		return
	keyboard_menu = true

func _release_fire(id: int, canceled := false) -> void:
	captured.erase(id)
	if weapon_finger >= 0 and id == weapon_finger:
		weapon_finger = -1
		if canceled:
			fire_tap = false
	fire_held = weapon_finger >= 0 or captured.values().has("fire")

func _point(id: int, point: Vector2, down: bool, canceled: bool = false) -> void:
	var action: String = hud.action_at(point - frame.position)
	if down and not canceled:
		keyboard_menu = false
		if not action.is_empty():
			captured[id] = action
			var weapon := Interface.WEAPON_FIRE_ACTIONS.find(action)
			if weapon >= 0:
				if weapon_finger >= 0 and weapon_finger != id:
					captured.erase(weapon_finger)
				weapon_finger = id
				weapons.request_equip(weapon, true)
			if action == "fire" or weapon >= 0:
				fire_tap = true
				fire_held = true
		elif state == "battle" and id >= 0 and aim_finger == -1 and hud.drawn_revision == ui_revision and Rect2(frame.position, frame.size).has_point(point):
			aim_finger = id
	else:
		if id >= 0 and id == aim_finger:
			aim_finger = -1
		var original: String = captured.get(id, "")
		if original == "fire" or original in Interface.WEAPON_FIRE_ACTIONS:
			_release_fire(id, canceled or action != original)
		else:
			captured.erase(id)
			if not canceled and not original.is_empty() and action == original:
				_activate(action)

func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if state != "battle":
		hud.queue_redraw()
	if event is InputEventScreenTouch:
		_point(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		if event.index == aim_finger:
			var drag: Vector2 = event.relative * Interface.PAGE / frame.size
			queued_aim += Vector2(drag.x, -drag.y) * rad_to_deg(0.004)
		else:
			var original: String = captured.get(event.index, "")
			if (original == "fire" or original in Interface.WEAPON_FIRE_ACTIONS) and hud.action_at(event.position - frame.position) != original:
				_release_fire(event.index, true)
	elif event is InputEventMouseButton and not OS.has_feature("mobile"):
		if event.button_index == MOUSE_BUTTON_LEFT:
			_point(MOUSE_POINTER, event.position, event.pressed, event.canceled)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			mouse_aim = event.pressed and not event.canceled and state == "battle"
	elif event is InputEventMouseMotion and state == "battle":
		if captured.get(MOUSE_POINTER) == "fire" and hud.action_at(event.position - frame.position) != "fire":
			_release_fire(MOUSE_POINTER)
		if mouse_aim:
			queued_aim += event.relative * Vector2(0.20, -0.20)
	elif event is InputEventKey and not event.echo and not OS.has_feature("mobile"):
		if state != "battle":
			if event.pressed:
				_menu_key(event)
		elif event.physical_keycode == KEY_SPACE:
			if event.pressed:
				captured[KEYBOARD_FIRE] = "fire"
				fire_held = true
				fire_tap = true
			else:
				_release_fire(KEYBOARD_FIRE)
		elif event.pressed:
			match event.physical_keycode:
				KEY_ESCAPE:
					keyboard_menu = true
					_pause()
				KEY_R:
					_activate("recenter")
				KEY_Q:
					_activate("switch")
				KEY_E:
					keyboard_menu = true
					_activate("upgrade")
				KEY_Z, KEY_X:
					_activate("flip_left" if event.physical_keycode == KEY_Z else "flip_right")

func _offscreen_edge(point: Vector3) -> String:
	if camera.is_position_behind(point):
		var local := camera.to_local(point)
		if absf(local.y) > absf(local.x):
			return "up" if local.y > 0.0 else "down"
		return "right" if local.x > 0.0 else "left"
	var p := camera.unproject_position(point) / Vector2(viewport.size)
	if p.x < 0.0 or p.x > 1.0:
		return "left" if p.x < 0.0 else "right"
	if p.y < 0.0 or p.y > 1.0:
		return "up" if p.y < 0.0 else "down"
	return ""

func threat_arrows() -> Dictionary:
	var arrows: Dictionary = {}
	for enemy in encounters.enemies:
		if not enemy.alive:
			continue
		var boss: bool = enemy.kind in ["mini", "king"]
		var aerial: bool = enemy.kind == "B"
		var charging: bool = enemy.get("threat_charging", false)
		var max_r := 14.0 if aerial else 9.0
		if (boss and not charging) or (not boss and enemy.r > max_r and not charging):
			continue
		var angle := deg_to_rad(float(enemy.get("threat_theta", enemy.theta)))
		var distance: float = 4.5 if boss else enemy.r
		var height := 1.05 if boss else (float(enemy.y) + 1.10 if aerial else (float(enemy.y) + 1.32 if enemy.kind == "C" else 1.45 + float(enemy.y)))
		var point := Vector3(sin(angle) * distance, height, -cos(angle) * distance)
		var edge := _offscreen_edge(point)
		if edge.is_empty():
			continue
		var rank := 0 if boss else (1 if charging else 2)
		var order: float = float(enemy.impact_tick) if charging and enemy.impact_tick >= 0 else distance
		if edge not in arrows or rank < arrows[edge].rank or (rank == arrows[edge].rank and order < arrows[edge].order):
			arrows[edge] = {"rank": rank, "order": order, "charging": charging, "id": enemy.id}
	for proj in encounters.enemy_projectiles:
		if not proj.alive:
			continue
		var point: Vector3 = proj.position
		var edge := _offscreen_edge(point)
		if edge.is_empty():
			continue
		var rank := 0
		var order := float(proj.land_tick)
		var proj_id := "proj_%d" % int(proj.id)
		if edge not in arrows or rank < arrows[edge].rank or (rank == arrows[edge].rank and order < arrows[edge].order):
			arrows[edge] = {"rank": rank, "order": order, "charging": true, "id": proj_id}
	for edge in ["left", "right", "up", "down"]:
		if edge not in arrows:
			threat_since.erase(edge)
			continue
		if edge not in threat_since or threat_since[edge].id != arrows[edge].id:
			threat_since[edge] = {"id": arrows[edge].id, "tick": tick}
		arrows[edge]["bright"] = arrows[edge].charging or tick - int(threat_since[edge].tick) < 6
	return arrows

func reticle_tint() -> Color:
	if reticle_high_value_active() or (tick <= reticle_until and reticle_weak):
		return Color("#ffd06a")
	if tick <= reticle_until:
		return Color.WHITE
	return Color(1.0, 1.0, 1.0, 0.65)

func reticle_kick_offset() -> float:
	if reticle_kick_duration <= 0 or reticle_kick_tick < 0:
		return 0.0
	var elapsed := tick - reticle_kick_tick - 1
	if elapsed < 0 or elapsed >= reticle_kick_duration:
		return 0.0
	return reticle_kick_peak * (1.0 - float(elapsed) / float(reticle_kick_duration))

func reticle_high_value_active() -> bool:
	if reticle_high_value_tick < 0:
		return false
	var elapsed := tick - reticle_high_value_tick - 1
	return elapsed >= 0 and elapsed < 6

func reticle_high_value_expand() -> float:
	if reticle_high_value_tick < 0:
		return 0.0
	var elapsed := tick - reticle_high_value_tick - 1
	if elapsed < 0 or elapsed >= 6:
		return 0.0
	return 6.0 * (1.0 - float(elapsed) / 6.0)

func current_weapon_ready() -> bool:
	return weapons.ready(tick)

func cooldown_progress() -> float:
	return weapons.cooldown_progress(tick)

func weapon_title() -> String:
	return weapons.title()
