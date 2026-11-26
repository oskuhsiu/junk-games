extends RefCounted

const Field = preload("res://encounters.gd")
const Campaign = preload("res://campaign.gd")
const INK := Color("#102c2e")
const ENAMEL := Color("#163a3d")
const BEVEL := Color("#66847a")
const CREAM := Color("#fff0cd")
const BRASS := Color("#f5ba50")
const MINT := Color("#8de0b7")
const RED := Color("#c54932")
const SIGNAL := Color("#ff9573")
const AIR_CYAN := Color("#6ce8ff")
const RANGED_ORANGE := Color("#ff9c42")
const PAINT_SPLAT_COLOR := Color("#ef5a29")
const FEVER_GOLD := Color("#ffd452")
const FEVER_GLOW := Color("#fff0a8")
const SCORE_RECT := Rect2(721, 17, 157, 109)
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const TOUCH_WEAPON_CENTERS := [Vector2(945, 690), Vector2(838, 676), Vector2(938, 582)]
const TOUCH_WEAPON_RADIUS := 47.0
const PARTS := {"elbow": "手肘", "chest": "胸口", "left_shoulder": "左肩", "right_shoulder": "右肩", "pendulum": "鐘擺"}
const PAINT_SPLAT_CORNERS := [
	Vector2(56, 56),
	Vector2(968, 56),
	Vector2(56, 712),
	Vector2(968, 712),
]
const PAINT_SPLAT_BLOBS := [
	[Vector2(0, 0), 34.0],
	[Vector2(28, 12), 18.0],
	[Vector2(10, 30), 15.0],
	[Vector2(-20, 18), 14.0],
	[Vector2(18, -20), 13.0],
]
const ARROWS := {
	"left": [Vector2(33, 344), Vector2.LEFT],
	"right": [Vector2(991, 344), Vector2.RIGHT],
	"up": [Vector2(512, 206), Vector2.UP],
	"down": [Vector2(512, 632), Vector2.DOWN]
}

static func paint_splat_min_clearance() -> float:
	var reticle := Vector2(1024.0, 768.0) * Vector2(0.50, 0.44)
	var min_clearance := INF
	for corner_index in PAINT_SPLAT_CORNERS.size():
		var anchor: Vector2 = PAINT_SPLAT_CORNERS[corner_index]
		var sx := 1.0 if anchor.x < 512.0 else -1.0
		var sy := 1.0 if anchor.y < 384.0 else -1.0
		for blob in PAINT_SPLAT_BLOBS:
			var offset: Vector2 = blob[0]
			var radius: float = blob[1]
			var center := anchor + Vector2(offset.x * sx, offset.y * sy)
			min_clearance = minf(min_clearance, center.distance_to(reticle) - radius)
	return min_clearance

func paint_splat_mode(game) -> String:
	var has_active := false
	for splat: Dictionary in game.paint_splats:
		if game.tick - int(splat.tick) < int(splat.duration):
			has_active = true
			break
	if not has_active:
		return ""
	return "text_alert" if game.profile.data.reduced_motion else "corner_splat"

func fever_border_mode(game) -> String:
	if not game.is_fever_active():
		return ""
	return "static" if game.profile.data.reduced_motion else "pulsing"

func paint(ui, interactive: bool) -> void:
	_fever_border(ui)
	_paint_splats(ui)
	_wall(ui)
	_radar(ui)
	_score(ui)
	_threats(ui)
	var aim: Vector2 = Vector2(1024, 768) * ui.RETICLE_POSITION
	var tint: Color = ui.game.reticle_tint()
	var hit_active: bool = ui.game.tick <= ui.game.reticle_until
	var high_value: bool = ui.game.reticle_high_value_active()
	var weak_active: bool = high_value or (hit_active and ui.game.reticle_weak)
	var kick: float = ui.game.reticle_kick_offset()
	var high_value_expand: float = ui.game.reticle_high_value_expand()
	var ring_r := 18.5 if weak_active else (17.0 if hit_active else 15.5)
	ui.draw_arc(aim, ring_r, 0, TAU, 36, Color(INK, 0.55), 3.0, true)
	for q in 4:
		var a0 := q * PI * 0.5 + 0.24
		var a1 := (q + 1) * PI * 0.5 - 0.24
		ui.draw_arc(aim, ring_r, a0, a1, 10, tint, 1.6, true)
		if weak_active:
			var diag := Vector2.from_angle(PI * 0.25 + q * PI * 0.5)
			ui.draw_line(aim + diag * (ring_r + 1.5 + high_value_expand), aim + diag * (ring_r + 5.5 + high_value_expand), INK, 4.0, true)
			ui.draw_line(aim + diag * (ring_r + 1.5 + high_value_expand), aim + diag * (ring_r + 5.5 + high_value_expand), BRASS, 2.2, true)
	ui.draw_circle(aim, 2.2, INK, true, -1, true)
	ui.draw_circle(aim, 1.3, tint, true, -1, true)
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ui.draw_line(aim + axis * (5.0 + kick), aim + axis * (13.0 + kick), INK, 4.5, true)
		ui.draw_line(aim + axis * (5.0 + kick), aim + axis * (13.0 + kick), tint, 2.0, true)
	if not interactive:
		return
	var mobile := OS.has_feature("mobile")
	_key(ui, "pause", Rect2(893, 19, 111, 56), "暫停", "" if mobile else "Esc")
	_key(ui, "recenter", Rect2(20, 687, 121, 59), "CENTER" if mobile else "回正", "" if mobile else "R")
	if not mobile:
		var switch_label := "待切換" if ui.game.weapons.switch_pending() else "換用"
		_key(ui, "switch", Rect2(150, 687, 132, 59), switch_label, "Q")
	if ui.game.upgrade_available():
		_key(ui, "upgrade", Rect2(831, 133, 173, 60), "選強化", "" if mobile else "E", true)
	if ui.game.encounters.flip_available:
		_key(ui, "flip_left", Rect2(20, 617, 121, 58), "左翻板", "" if mobile else "Z")
		_key(ui, "flip_right", Rect2(150, 617, 132, 58), "右翻板", "" if mobile else "X")
	elif ui.game.level >= Campaign.FLIP_LEVEL:
		var charge: int = clampi(int(ui.game.encounters.flip_charge), 0, Field.FLIP_CHARGE_MAX)
		var progress := float(charge) / float(Field.FLIP_CHARGE_MAX)
		var plate_at := Rect2(20, 633, 210, 42)
		ui.plate(plate_at, ENAMEL, BEVEL, 5, 1)
		ui.text_box(Rect2(28, 636, 194, 22), "翻板充能 %d%%" % charge, 15, BRASS if charge >= Field.FLIP_CHARGE_MAX else CREAM, CENTER, ui.bold_font)
		var track := Rect2(30, 661, 190, 7)
		ui.draw_rect(track.grow(1), BEVEL, false, 1.0)
		ui.draw_rect(track, INK)
		if progress > 0.0:
			ui.draw_rect(Rect2(track.position, Vector2(track.size.x * progress, track.size.y)), BRASS if charge >= Field.FLIP_CHARGE_MAX else MINT)
	elif ui.game.level < Campaign.FLIP_LEVEL:
		var aim_help := "轉動或拖曳瞄準" if mobile else "方向鍵或右鍵拖曳瞄準"
		ui.plate(Rect2(20, 648, 126 if mobile else 200, 30), INK, BEVEL, 4, 1)
		ui.text_box(Rect2(27, 649, 190, 27), aim_help, 16, CREAM, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
	if mobile:
		_touch_weapons(ui)
	else:
		_desktop_weapon(ui)

func _instrument(ui, at: Rect2) -> void:
	ui.plate(Rect2(at.position + Vector2(0, 3), at.size), INK, INK, 7, 2)
	ui.plate(at, ENAMEL, BEVEL, 7, 2)
	ui.plate(at.grow(-3), ENAMEL, Color(INK, 0.65), 5, 1)
	ui.draw_line(at.position + Vector2(10, 2.5), Vector2(at.end.x - 10, at.position.y + 2.5), Color(CREAM, 0.28), 1.2, true)
	for x: float in [at.position.x + 7, at.end.x - 7]:
		for y: float in [at.position.y + 8, at.end.y - 8]:
			var screw := Vector2(x, y)
			ui.draw_circle(screw, 3.1, INK, true, -1, true)
			ui.draw_circle(screw, 2.3, BRASS, true, -1, true)
			ui.draw_line(screw + Vector2(-1.1, 1.1), screw + Vector2(1.1, -1.1), INK, 1.0, true)

func _wall(ui) -> void:
	_instrument(ui, Rect2(20, 17, 223, 77))
	var health: int = ui.game.wall
	var color := SIGNAL if ui.game.tick - ui.game.wall_hit_at <= 15 else MINT
	var fort := PackedVector2Array([Vector2(35, 66), Vector2(35, 44), Vector2(40, 44), Vector2(40, 49), Vector2(45, 49), Vector2(45, 44), Vector2(50, 44), Vector2(50, 49), Vector2(55, 49), Vector2(55, 44), Vector2(60, 44), Vector2(60, 66)])
	ui.draw_colored_polygon(fort, color)
	ui.draw_rect(Rect2(45, 58, 6, 8), ENAMEL)
	ui.text_box(Rect2(71, 22, 150, 23), "工事耐久", 16, CREAM, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
	ui.text_box(Rect2(70, 41, 82, 34), str(health), 32, color, HORIZONTAL_ALIGNMENT_LEFT, ui.display_font)
	ui.text_box(Rect2(146, 47, 80, 27), "/ %d" % Field.WALL_MAX_HP, 20, CREAM, RIGHT, ui.display_font)
	var track := Rect2(35, 80, 192, 6)
	ui.draw_rect(track.grow(1), BEVEL, false, 1.0)
	ui.draw_rect(track, INK)
	var fill_w := track.size.x * health / Field.WALL_MAX_HP
	ui.draw_rect(Rect2(track.position, Vector2(fill_w, track.size.y)), color)
	if fill_w > 0.0:
		ui.draw_rect(Rect2(track.position, Vector2(fill_w, 2.0)), Color(CREAM, 0.42))
	for i in range(1, 10):
		ui.draw_rect(Rect2(track.position + Vector2(track.size.x * i / 10.0, 0), Vector2(2, 6)), ENAMEL)

func _radar(ui) -> void:
	_instrument(ui, Rect2(323, 17, 378, 109))
	var level: int = ui.game.level
	var field = ui.game.encounters
	var defeated := 0
	var charging := false
	var boss: Dictionary = {}
	for enemy: Dictionary in field.enemies:
		if not enemy.alive:
			defeated += 1
			continue
		charging = charging or enemy.threat_charging
		if enemy.kind in ["king", "mini"]:
			boss = enemy
	for proj: Dictionary in field.enemy_projectiles:
		if proj.alive:
			charging = true
			break
	ui.plate(Rect2(335, 25, 32, 23), BRASS, BRASS, 2, 0)
	ui.text_box(Rect2(335, 24, 32, 24), "%02d" % level, 19, INK, CENTER, ui.display_font)
	ui.text_box(Rect2(376, 22, 164, 28), Campaign.LEVEL_NAMES[level - 1], 18, CREAM, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
	if field.boss_started:
		ui.text_box(Rect2(550, 22, 137, 28), "首領戰", 17, BRASS, RIGHT, ui.bold_font)
	else:
		var phase := "第 %d 波 / 共 %d 波" % [field.wave_number, Campaign.wave_count(level)]
		ui.text_box(Rect2(550, 22, 137, 28), phase, 17, CREAM, RIGHT, ui.bold_font)
	ui.text_box(Rect2(562, 94, 125, 27), "擊退　%d / %d" % [defeated, field.total_enemies], 16, CREAM, RIGHT, ui.bold_font)
	ui.plate(Rect2(336, 53, 352, 38), INK, BEVEL, 3, 1)
	ui.text_box(Rect2(338, 56, 24, 30), "左", 15, CREAM, CENTER)
	ui.text_box(Rect2(662, 56, 24, 30), "右", 15, CREAM, CENTER)
	const X_MIN := 370.0
	const X_MAX := 654.0
	for ry: float in [63.0, 80.0]:
		ui.draw_line(Vector2(X_MIN, ry), Vector2(X_MAX, ry), Color(BEVEL, 0.24), 1.0)
	for s in range(1, 6):
		var sx := lerpf(X_MIN, X_MAX, float(s) / 6.0)
		ui.draw_line(Vector2(sx, 56), Vector2(sx, 88), Color(BEVEL, 0.28), 1.0)
	ui.draw_line(Vector2(X_MIN, 72), Vector2(X_MAX, 72), BEVEL)
	for i in range(13):
		var x := lerpf(X_MIN, X_MAX, float(i) / 12.0)
		var height := 6 if i % 3 == 0 else 3
		ui.draw_line(Vector2(x, 72 - height), Vector2(x, 72 + height), BEVEL)
	var ray: Vector3 = ui.game.camera.project_ray_normal(Vector2(ui.game.viewport.size) * ui.RETICLE_POSITION)
	var bearing := rad_to_deg(atan2(ray.x, -ray.z))
	var sight := remap(clampf(bearing, -65.0, 65.0), -65.0, 65.0, X_MIN, X_MAX)
	ui.draw_line(Vector2(sight, 58), Vector2(sight, 86), MINT, 1.5)
	ui.draw_colored_polygon(PackedVector2Array([Vector2(sight - 4, 56), Vector2(sight + 4, 56), Vector2(sight, 61)]), MINT)
	for enemy: Dictionary in field.enemies:
		if not enemy.alive:
			continue
		var enemy_bearing: float = enemy.threat_theta if enemy.threat_charging else enemy.theta
		var x := remap(enemy_bearing, -65.0, 65.0, X_MIN, X_MAX)
		var near := clampf(inverse_lerp(16.0, Field.WALL_RADIUS, enemy.r), 0, 1)
		var point := Vector2(x, lerpf(63, 80, near))
		if enemy.threat_charging:
			ui.draw_polyline(PackedVector2Array([point + Vector2.UP * 9.5, point + Vector2.RIGHT * 9.5, point + Vector2.DOWN * 9.5, point + Vector2.LEFT * 9.5, point + Vector2.UP * 9.5]), Color(CREAM, 0.82), 1.3, true)
			ui.draw_colored_polygon(PackedVector2Array([point + Vector2.UP * 7, point + Vector2.RIGHT * 7, point + Vector2.DOWN * 7, point + Vector2.LEFT * 7]), SIGNAL)
			ui.draw_circle(point, 2, RED, true, -1, true)
		elif enemy.kind == "B":
			var tri := PackedVector2Array([point + Vector2(0.0, -5.5), point + Vector2(5.0, 4.0), point + Vector2(-5.0, 4.0)])
			ui.draw_colored_polygon(tri, AIR_CYAN)
			ui.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), INK, 1.4, true)
		elif enemy.kind in ["C", "W"]:
			var box := Rect2(point - Vector2(4.0, 4.0), Vector2(8.0, 8.0))
			ui.draw_rect(box, RANGED_ORANGE)
			ui.draw_rect(box, CREAM if enemy.kind == "W" and enemy.state == "bugle" else INK, false, 1.4)
		else:
			ui.draw_circle(point, 5, INK, true, -1, true)
			ui.draw_circle(point, 3.6, BRASS, true, -1, true)
			ui.draw_circle(point + Vector2(-1.0, -1.0), 1.1, CREAM, true, -1, true)
	for proj: Dictionary in field.enemy_projectiles:
		if not proj.alive:
			continue
		var proj_pos: Vector3 = proj.position
		var proj_r := Vector2(proj_pos.x, proj_pos.z).length()
		var proj_bearing := rad_to_deg(atan2(proj_pos.x, -proj_pos.z))
		var px := remap(clampf(proj_bearing, -65.0, 65.0), -65.0, 65.0, X_MIN, X_MAX)
		var pnear := clampf(inverse_lerp(16.0, Field.WALL_RADIUS, proj_r), 0.0, 1.0)
		var ppoint := Vector2(px, lerpf(63.0, 80.0, pnear))
		ui.draw_polyline(PackedVector2Array([ppoint + Vector2.UP * 8.0, ppoint + Vector2.RIGHT * 8.0, ppoint + Vector2.DOWN * 8.0, ppoint + Vector2.LEFT * 8.0, ppoint + Vector2.UP * 8.0]), Color(CREAM, 0.85), 1.3, true)
		ui.draw_colored_polygon(PackedVector2Array([ppoint + Vector2.UP * 6.0, ppoint + Vector2.RIGHT * 6.0, ppoint + Vector2.DOWN * 6.0, ppoint + Vector2.LEFT * 6.0]), SIGNAL)
		ui.draw_circle(ppoint, 1.8, RED, true, -1, true)
	if boss.is_empty():
		ui.text_box(Rect2(338, 94, 127, 27), "蓄力中" if charging else "敵情", 16, SIGNAL if charging else MINT, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
	else:
		var hammers := int(boss.hammer) if boss.kind == "mini" else int(boss.left_hammer) + int(boss.right_hammer)
		var state_text := "槌臂剩餘　%d" % hammers
		if boss.fasteners.has(boss.weak):
			state_text = "%s槌扣　剩 %d" % [PARTS[boss.weak], boss.fasteners[boss.weak]]
		elif not boss.weak.is_empty():
			state_text = "弱點開啟 · %s" % PARTS[boss.weak]
		elif boss.state == "sidestep":
			state_text = "轉往左翼" if boss.target_theta < 0.0 else "轉往右翼"
		elif hammers == 0:
			state_text = "等待胸口開啟" if boss.kind == "mini" else "等待鐘擺露出"
		ui.text_box(Rect2(338, 94, 150, 27), state_text, 16, SIGNAL if not boss.weak.is_empty() else CREAM, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
		if charging:
			ui.text_box(Rect2(496, 94, 58, 27), "蓄力中", 16, SIGNAL, RIGHT, ui.bold_font)

func _score(ui) -> void:
	var fever_active: bool = ui.game.is_fever_active()
	var combo_count: int = int(ui.game.combo)
	var cooling: bool = not fever_active and int(ui.game.tick) < int(ui.game.fever_cooldown_until)
	_instrument(ui, SCORE_RECT)
	ui.text_box(Rect2(733, 23, 45, 28), "得分", 16, CREAM, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
	ui.text_box(Rect2(778, 19, 87, 36), str(ui.game.weapons.score), 30, FEVER_GLOW if fever_active else BRASS, RIGHT, ui.display_font)
	if ui.game.thresholds.is_empty():
		ui.text_box(Rect2(732, 60, 133, 22), "強化已領完", 14, CREAM, RIGHT)
	else:
		var target: int = ui.game.thresholds.front()
		var progress := clampf(float(ui.game.weapons.score) / target, 0, 1)
		ui.draw_rect(Rect2(734, 58, 131, 4), INK)
		ui.draw_rect(Rect2(734, 58, 131 * progress, 4), BRASS)
		ui.text_box(Rect2(731, 63, 134, 21), "%d 分可強化" % target, 14, CREAM, RIGHT)
	var fever_label := "狂熱 ×2" if fever_active else "FEVER"
	var label_color := FEVER_GLOW if fever_active else (BEVEL if cooling else BRASS)
	ui.text_box(Rect2(733, 86, 78, 20), fever_label, 14 if fever_active else 13, label_color, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font if fever_active else ui.display_font)
	if combo_count > 0:
		var hot_combo := fever_active or combo_count >= 5
		var badge := Rect2(815, 86, 50, 19)
		ui.plate(badge, FEVER_GOLD if hot_combo else INK, CREAM if hot_combo else BEVEL, 3, 1)
		ui.text_box(badge, "x%d" % combo_count, 14, INK if hot_combo else CREAM, CENTER, ui.display_font)
	var track := Rect2(734, 109, 131, 7)
	ui.draw_rect(track.grow(1), FEVER_GOLD if fever_active else BEVEL, false, 1.0)
	ui.draw_rect(track, INK)
	var fever_fill: float = clampf(float(ui.game.fever_progress()), 0.0, 1.0)
	if fever_fill > 0.0:
		var fill_color := FEVER_GOLD if fever_active else (BRASS if combo_count >= 5 else MINT)
		var fill_w := track.size.x * fever_fill
		ui.draw_rect(Rect2(track.position, Vector2(fill_w, track.size.y)), fill_color)
		ui.draw_rect(Rect2(track.position, Vector2(fill_w, 2.0)), Color(CREAM, 0.50))

func _fever_border(ui) -> void:
	var mode := fever_border_mode(ui.game)
	if mode.is_empty():
		return
	var pulse := 1.0 if mode == "static" else (0.72 + 0.28 * sin(float(ui.game.tick) * 0.14))
	var page := Rect2(Vector2.ZERO, Vector2(1024, 768))
	if mode == "static":
		ui.draw_rect(page.grow(-4.0), Color(FEVER_GOLD, 0.55), false, 8.0)
		ui.draw_rect(page.grow(-10.0), Color(FEVER_GLOW, 0.24), false, 4.0)
	else:
		ui.draw_rect(page.grow(-12.0), Color(FEVER_GOLD, 0.16 * pulse), false, 24.0)
		ui.draw_rect(page.grow(-5.0), Color(FEVER_GOLD, 0.42 * pulse), false, 10.0)
		ui.draw_rect(page.grow(-2.0), Color(FEVER_GLOW, 0.65 * pulse), false, 3.0)

func _key(ui, action: String, at: Rect2, label: String, shortcut: String, primary := false) -> void:
	ui.mark_action(action, at)
	ui.plate(Rect2(at.position + Vector2(0, 3), at.size), INK, INK, 7, 2)
	var hot: bool = ui.is_hot(action)
	ui.plate(at, BRASS if primary or hot else ENAMEL, CREAM if primary or hot else BEVEL, 7, 2)
	var text_at := at
	if shortcut != "":
		var key_at := Rect2(at.position + Vector2(10, (at.size.y - 29) * 0.5), Vector2(34, 29))
		ui.plate(key_at, INK, BEVEL, 4, 1)
		ui.text_box(key_at, shortcut, 17, CREAM, CENTER, ui.display_font)
		text_at.position.x += 45
		text_at.size.x -= 49
	ui.text_box(text_at, label, 20, INK if primary or hot else CREAM, CENTER, ui.bold_font)

func _touch_weapons(ui) -> void:
	var arsenal = ui.game.weapons
	for slot in TOUCH_WEAPON_CENTERS.size():
		var center: Vector2 = TOUCH_WEAPON_CENTERS[slot]
		var action: String = ui.WEAPON_FIRE_ACTIONS[slot]
		var at := Rect2(center, Vector2.ZERO).grow(TOUCH_WEAPON_RADIUS)
		ui.mark_action(action, at, TOUCH_WEAPON_RADIUS)
		var equipped: bool = arsenal.slot == slot
		var pressed: bool = ui.is_hot(action)
		var face := RED if equipped else ENAMEL
		ui.draw_circle(center + Vector2.DOWN * 3, TOUCH_WEAPON_RADIUS, INK, true, -1, true)
		ui.draw_circle(center, TOUCH_WEAPON_RADIUS, BRASS if equipped else BEVEL, true, -1, true)
		ui.draw_circle(center, TOUCH_WEAPON_RADIUS - 2, INK, true, -1, true)
		ui.draw_circle(center, TOUCH_WEAPON_RADIUS - 7, face.lightened(0.18) if pressed else face, true, -1, true)
		var progress: float = arsenal.cooldown_progress(ui.game.tick, slot)
		if progress > 0.0:
			ui.draw_arc(center, TOUCH_WEAPON_RADIUS - 4, -PI / 2, -PI / 2 + TAU * progress, 64, BRASS if equipped else BEVEL, 3, true)
		ui.weapon_icon(center + Vector2.UP * 10, slot, 18)
		ui.text_box(Rect2(center + Vector2(-37, 8), Vector2(74, 25)), arsenal.title(slot), 17, CREAM, CENTER, ui.bold_font)

func _desktop_weapon(ui) -> void:
	var center := Vector2(927, 670)
	var at := Rect2(center - Vector2(71, 71), Vector2(142, 142))
	_instrument(ui, Rect2(689, 685, 186, 61))
	ui.weapon_icon(Vector2(715, 716), ui.game.weapons.slot, 16)
	ui.text_box(Rect2(740, 700, 115, 30), ui.game.weapon_title(), 20, CREAM, HORIZONTAL_ALIGNMENT_LEFT, ui.bold_font)
	ui.mark_action("fire", at, 71)
	var ready: bool = ui.game.current_weapon_ready()
	var hot: bool = ui.is_hot("fire")
	ui.draw_circle(center + Vector2.DOWN * 4, 71, INK, true, -1, true)
	ui.draw_circle(center, 71, ENAMEL, true, -1, true)
	ui.draw_arc(center, 69, 0, TAU, 96, BEVEL, 2, true)
	ui.draw_arc(center, 62, 0, TAU, 96, INK, 8, true)
	var progress: float = ui.game.cooldown_progress()
	if progress > 0:
		ui.draw_arc(center, 62, -PI / 2, -PI / 2 + TAU * progress, 96, BRASS, 6, true)
	var fill := Color("#df6243") if hot else RED
	ui.draw_circle(center, 54, fill if ready else ENAMEL, true, -1, true)
	ui.draw_arc(center, 52, PI * 1.03, PI * 1.88, 40, SIGNAL if ready else BEVEL, 2, true)
	var title := "開火" if ready else "裝填中"
	ui.text_box(Rect2(center.x - 52, center.y - 29, 104, 44), title, 30 if ready else 24, CREAM, CENTER, ui.bold_font)
	ui.text_box(Rect2(center.x - 48, center.y + 13, 96, 25), "空白鍵", 15, CREAM, CENTER, ui.bold_font)

func _paint_splats(ui) -> void:
	var mode := paint_splat_mode(ui.game)
	if mode.is_empty():
		return
	if mode == "text_alert":
		var banner := Rect2(382, 128, 260, 22)
		ui.plate(banner, RED, CREAM, 4, 1)
		ui.text_box(banner, "迫砲漆彈命中工事", 14, CREAM, CENTER, ui.bold_font)
		return
	for splat: Dictionary in ui.game.paint_splats:
		var age: int = ui.game.tick - int(splat.tick)
		var duration: int = maxi(1, int(splat.duration))
		if age < 0 or age >= duration:
			continue
		var alpha := (1.0 - float(age) / float(duration)) * 0.48
		var corner_index := posmod(int(splat.corner), PAINT_SPLAT_CORNERS.size())
		var anchor: Vector2 = PAINT_SPLAT_CORNERS[corner_index]
		var sx := 1.0 if anchor.x < 512.0 else -1.0
		var sy := 1.0 if anchor.y < 384.0 else -1.0
		var fill := Color(PAINT_SPLAT_COLOR, alpha)
		var hi := Color(CREAM, alpha * 0.45)
		for blob in PAINT_SPLAT_BLOBS:
			var offset: Vector2 = blob[0]
			var radius: float = blob[1]
			var center := anchor + Vector2(offset.x * sx, offset.y * sy)
			ui.draw_circle(center, radius, fill, true, -1, true)
		ui.draw_circle(anchor + Vector2(-6.0 * sx, -6.0 * sy), 9.0, hi, true, -1, true)

func _threats(ui) -> void:
	for wing: int in ui.game.wall_alerts:
		var hit: Dictionary = ui.game.wall_alerts[wing]
		if ui.game.tick - hit.tick >= 75:
			continue
		var direction := "左翼" if wing < 0 else ("右翼" if wing > 0 else "正面")
		var at := Rect2(427 + wing * 222, 151, 170, 37)
		ui.plate(at, RED, CREAM, 4, 1)
		ui.text_box(at, "%s受擊 −%d" % [direction, hit.damage], 18, CREAM, CENTER, ui.bold_font)
	var threats: Dictionary = ui.game.threat_arrows()
	for edge: String in threats:
		var point: Vector2 = ARROWS[edge][0]
		var outward: Vector2 = ARROWS[edge][1]
		var back := point - outward * 7
		var across := outward.orthogonal() * 8
		var arrow := PackedVector2Array([point + outward * 13, back + across, back - across])
		if not threats[edge].charging:
			arrow.insert(2, point - outward * 2)
		var color := SIGNAL if threats[edge].charging else BRASS
		color.a = 1.0 if threats[edge].bright else 0.78
		ui.draw_circle(point, 20, ENAMEL, true, -1, true)
		ui.draw_arc(point, 19, 0, TAU, 36, color, 1.5, true)
		ui.draw_colored_polygon(arrow, color)
