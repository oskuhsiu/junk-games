extends Control

const RETICLE_POSITION := Vector2(0.50, 0.44)
const PAPER := Color("#fff0ca")
const INK := Color("#152627")
const GOLD := Color("#ffd06a")
const MINT := Color("#79e2c0")
const CREAM := Color("#f3e8cc")
const TALENT_NAMES := ["穿列", "拆件穿列", "絆步", "追扣放倒"]
const CARD_TEXT := {
	"口水連發": "嘴吐三顆較粗的口水",
	"五連吐": "嘴吐五顆更粗的口水",
	"彈指鼻屎": "用食指彈射，定住一隻",
	"彈跳鼻屎": "首次黏住後再彈向一隻",
	"大便炸彈": "用手拋出，碰撞爆開",
	"大便重爆": "爆炸範圍與傷害增加",
	"守翼合約": "雇一位傭兵守指定翼"
}

var game
var regions: Dictionary = {}
var circles: Dictionary = {}
var drawn_revision := -1
var font: Font = ThemeDB.fallback_font

func action_at(point: Vector2) -> String:
	if drawn_revision != game.ui_revision:
		return ""
	for action in regions:
		if regions[action].has_point(point) and (action not in circles or point.distance_to(regions[action].get_center()) <= circles[action]):
			return action
	return ""

func _rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(Vector2(x, y) * size, Vector2(w, h) * size)

func _label(at: Rect2, value: String, scale: float, color: Color = PAPER) -> void:
	var height := maxi(11, roundi(size.y * scale))
	var baseline := at.get_center().y + height * 0.30
	draw_string(font, Vector2(at.position.x, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, at.size.x, height, color)

func _panel(at: Rect2, fill: Color, border: Color, rounding: float = 0.012) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(maxi(2, roundi(size.y * rounding)))
	draw_style_box(box, at)

func _button(action: String, at: Rect2, value: String, active: bool = true, prominent: bool = false) -> void:
	if active:
		regions[action] = at
	var fill := GOLD if prominent and active else Color("#203333")
	var edge := MINT if active else Color("#5f7063")
	_panel(at, fill, edge)
	_label(at, value, 0.027, INK if prominent and active else (PAPER if active else Color("#a4ae9e")))

func _round(action: String, center: Vector2, diameter: float, value: String, enabled: bool = true) -> void:
	var at := center * size
	var radius := diameter * size.y * 0.5
	if enabled:
		regions[action] = Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		circles[action] = radius
	draw_circle(at, radius, Color(0.07, 0.14, 0.14, 0.84), true, -1.0, true)
	var ready: bool = enabled and (action != "fire" or game.current_weapon_ready())
	var ring := GOLD if ready else Color("#8a9b89")
	draw_arc(at, radius - 2.0, 0.0, TAU, 56, ring, 2.5, true)
	if action == "fire" and not ready:
		draw_arc(at, radius - 2.0, -PI * 0.5, TAU * game.cooldown_progress() - PI * 0.5, 56, GOLD, 3.5, true)
	_label(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), value, 0.023)

func _headline(title: String, y: float = 0.20) -> void:
	_label(_rect(0.05, y, 0.90, 0.10), title, 0.061)

func _draw() -> void:
	regions.clear()
	circles.clear()
	if game == null or size.y < 1.0:
		return
	var state: String = game.state
	drawn_revision = game.ui_revision
	if state in ["battle", "supply", "contract", "resume", "pause", "result"]:
		_battle(state == "battle")
	match state:
		"lobby":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.11, 0.11, 0.64))
			_label(_rect(0.10, 0.12, 0.80, 0.08), "GROSS OUTPOST", 0.051, GOLD)
			_headline("噁作劇前哨站", 0.22)
			for i in range(3):
				var open: bool = game.profile.data.highest_unlocked >= i + 1
				var title: String = game.LEVEL_NAMES[i] if open else "🔒 " + game.LEVEL_NAMES[i]
				_button("level_%d" % (i + 1), _rect(0.08 + i * 0.29, 0.46, 0.26, 0.15), title, open, game.level == i + 1)
			_button("settings", _rect(0.81, 0.05, 0.15, 0.07), "設定")
			_button("talents", _rect(0.05, 0.83, 0.19, 0.10), "天賦")
			_button("start", _rect(0.70, 0.83, 0.25, 0.10), "開始防守", game.profile_error.is_empty(), true)
		"settings", "talents":
			_shade(0.81)
			_button("back", _rect(0.07, 0.82, 0.22, 0.10), "返回")
			if state == "settings":
				_headline("設定")
				_motion_button(_rect(0.32, 0.46, 0.36, 0.11))
			else:
				_headline("天賦")
				_label(_rect(0.20, 0.32, 0.60, 0.06), "可用點數 %d" % game.profile.available_points(), 0.030, MINT)
				for i in range(4):
					var id: String = game.TALENTS[i]
					var selected: bool = game.profile.data.talents.has(id)
					var unlocked: bool = i % 2 == 0 or game.profile.data.talents.has(game.TALENTS[i - 1])
					_button("talent_" + id, _rect(0.21 + 0.32 * floori(i / 2.0), 0.45 + 0.14 * (i % 2), 0.26, 0.10), TALENT_NAMES[i], unlocked, selected)
		"supply":
			_shade(0.55)
			_headline("選一張卡", 0.12)
			var count: int = game.card_options.size()
			for i in range(count):
				var center := (0.18 + 0.32 * i) if count == 3 else (0.14 + 0.24 * i)
				var card_width := 0.25 if count == 3 else 0.21
				var card: String = game.card_options[i]
				var at := _rect(center - card_width * 0.5, 0.30, card_width, 0.48)
				regions["card_%d" % i] = at
				_panel(at, CREAM, GOLD)
				var icon_at := Vector2(center * size.x, 0.47 * size.y)
				_card_icon(icon_at, _card_action(card), size.y * 0.044)
				_label(_rect(center - card_width * 0.5, 0.57, card_width, 0.06), card, 0.034, INK)
				_label(_rect(center - card_width * 0.5, 0.65, card_width, 0.06), CARD_TEXT[card], 0.022, INK)
		"contract":
			_shade(0.55)
			_headline("守翼合約")
			_button("contract_left", _rect(0.18, 0.48, 0.28, 0.15), "守左翼", true, true)
			_button("contract_right", _rect(0.54, 0.48, 0.28, 0.15), "守右翼", true, true)
			_button("contract_back", _rect(0.07, 0.82, 0.22, 0.10), "返回選牌")
		"resume":
			_button("resume", _rect(0.21, 0.82, 0.28, 0.10), "接回原視線", true, true)
			_button("front", _rect(0.51, 0.82, 0.28, 0.10), "回到前方")
		"pause":
			_shade(0.62)
			_headline("暫停", 0.14)
			_button("continue", _rect(0.33, 0.35, 0.34, 0.11), "繼續", true, true)
			_motion_button(_rect(0.33, 0.48, 0.34, 0.11))
			_button("lobby", _rect(0.33, 0.61, 0.34, 0.11), "退出本局", not game.write_pending)
		"result":
			if game.result_frames < 90:
				_button("skip", _rect(0.79, 0.84, 0.16, 0.09), "跳過")
			else:
				_shade(0.62)
				_headline("守住" if game.won else "失守")
				_label(_rect(0.10, 0.36, 0.80, 0.10), "%d 分   ·   工事 %d 格" % [game.weapons.score, game.wall], 0.039, MINT)
				_label(_rect(0.10, 0.48, 0.80, 0.08), "天賦點 +%d" % game.gained, 0.032)
				_button("retry", _rect(0.11, 0.77, 0.23, 0.11), "重試", not game.write_pending, true)
				_button("lobby", _rect(0.385, 0.77, 0.23, 0.11), "返回關前", not game.write_pending)
				if game.won and game.level < 3:
					_button("next", _rect(0.66, 0.77, 0.23, 0.11), "下一關", not game.write_pending)
	if not game.profile_error.is_empty():
		_panel(_rect(0.27, 0.65, 0.46, 0.10), INK, GOLD)
		_label(_rect(0.29, 0.66, 0.27, 0.08), game.profile_error, 0.026)
		_button("profile_retry", _rect(0.57, 0.67, 0.13, 0.06), "重試")

func _shade(opacity: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.09, 0.09, opacity))

func _motion_button(at: Rect2) -> void:
	_button("motion", at, "低動態 · 開" if game.profile.data.reduced_motion else "低動態 · 關", game.profile_error.is_empty())

func _card_action(card: String) -> int:
	if "鼻屎" in card:
		return 1
	if "大便" in card:
		return 2
	if card == "守翼合約":
		return 3
	return 0

func _card_icon(at: Vector2, action: int, radius: float) -> void:
	var skin := Color("#ed987d")
	match action:
		0:
			draw_circle(at + Vector2.LEFT * radius * 0.48, radius * 0.64, skin, true, -1.0, true)
			draw_circle(at + Vector2.RIGHT * radius * 0.48, radius * 0.64, skin, true, -1.0, true)
			draw_circle(at, radius * 0.39, Color("#6c3a41"), true, -1.0, true)
			draw_circle(at + Vector2.UP * radius * 0.95, radius * 0.26, Color("#4aaebb"), true, -1.0, true)
		1:
			draw_circle(at + Vector2.DOWN * radius * 0.32, radius * 0.61, skin, true, -1.0, true)
			var tip := at + Vector2(0.44, -0.88) * radius
			draw_line(at + Vector2.DOWN * radius * 0.30, tip, skin, radius * 0.48, true)
			draw_line(at + Vector2(-0.67, 0.28) * radius, at + Vector2(-0.27, -0.35) * radius, skin, radius * 0.41, true)
			draw_circle(tip + Vector2(0.08, -0.23) * radius, radius * 0.25, Color("#68b56d"), true, -1.0, true)
		2:
			draw_circle(at + Vector2(0.19, 0.50) * radius, radius * 0.60, skin, true, -1.0, true)
			for i in range(4):
				var finger := Vector2(-0.68 + i * 0.31, 0.25 - i * 0.14) * radius
				draw_line(at + Vector2(0.19, 0.48) * radius, at + finger, skin, radius * 0.25, true)
			draw_circle(at + Vector2(-0.18, -0.63) * radius, radius * 0.59, Color("#995736"), true, -1.0, true)
		3:
			draw_circle(at, radius * 0.82, Color("#c69b53"), true, -1.0, true)
			draw_arc(at, radius * 0.57, 0, TAU, 20, INK, 2.0, true)
			draw_line(at + Vector2.UP * radius * 0.35, at + Vector2.DOWN * radius * 0.35, INK, 2.0, true)

func _battle(interactive: bool) -> void:
	var reticle := size * RETICLE_POSITION
	var r := size.y * 0.010
	var highlight: Color = game.reticle_tint()
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(reticle + direction * r * 0.5, reticle + direction * r * 1.6, INK, 5.0, true)
		draw_line(reticle + direction * r * 0.5, reticle + direction * r * 1.6, highlight, 2.2, true)
	for i in range(3):
		var light: Color = GOLD if i < game.wall else Color("#4d5143")
		_panel(_rect(0.09 + i * 0.043, 0.063, 0.036, 0.035), light, INK, 0.006)
	var score := "%d 分" % game.weapons.score
	if not game.thresholds.is_empty():
		score = "%d／%d" % [game.weapons.score, game.thresholds.front()]
	var score_panel := _rect(0.429, 0.045, 0.142, 0.061)
	_panel(score_panel, Color(0.07, 0.14, 0.14, 0.84), INK)
	_label(score_panel, score, 0.030)
	_threats()
	if not interactive:
		return
	_round("fire", Vector2(0.90, 0.86), 0.18, "開火")
	_round("pause", Vector2(0.93, 0.08), 0.11, "Ⅱ")
	_round("recenter", Vector2(0.08, 0.91), 0.11, "回正")
	if game.can_switch_weapon():
		_round("switch", Vector2(0.21, 0.91), 0.11, "待切換" if game.weapons.switch_pending() else "換用")
	var weapon_panel := _rect(0.075, 0.624, 0.17, 0.054)
	_panel(weapon_panel, Color(0.07, 0.14, 0.14, 0.84), INK)
	_card_icon(weapon_panel.position + Vector2(size.y * 0.026, weapon_panel.size.y * 0.50), game.weapons.slot, size.y * 0.012)
	var weapon_label := Rect2(weapon_panel.position + Vector2(size.y * 0.035, 0), weapon_panel.size - Vector2(size.y * 0.035, 0))
	_label(weapon_label, game.weapon_title(), 0.023)
	if game.level == 3 and game.encounters.boss_started:
		_round("flip_left", Vector2(0.08, 0.76), 0.11, "左啟" if game.encounters.flip_available else "已用", game.encounters.flip_available)
		_round("flip_right", Vector2(0.21, 0.76), 0.11, "右啟" if game.encounters.flip_available else "已用", game.encounters.flip_available)
func _threats() -> void:
	var sides := {
		"left": [Vector2(0.04, 0.45), Vector2.LEFT],
		"right": [Vector2(0.96, 0.45), Vector2.RIGHT],
		"up": [Vector2(0.50, 0.18), Vector2.UP],
		"down": [Vector2(0.50, 0.80), Vector2.DOWN]
	}
	var threats: Dictionary = game.threat_arrows()
	for edge in threats:
		var center: Vector2 = sides[edge][0] * size
		var outward: Vector2 = sides[edge][1]
		var span := size.y * 0.022
		var cross := outward.orthogonal() * span * 0.68
		var tip := center + outward * span
		var back := center - outward * span * 0.5
		var arrow := PackedVector2Array([tip, back + cross, back - cross])
		if not threats[edge].charging:
			arrow.insert(2, center)
		var tint := GOLD
		tint.a = 1.0 if threats[edge].bright else 0.65
		draw_colored_polygon(arrow, tint)
