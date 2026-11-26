extends Control

const Field = preload("res://encounters.gd")
const Campaign = preload("res://campaign.gd")
const Arsenal = preload("res://weapons.gd")
const Profile = preload("res://profile.gd")
const CombatHUD = preload("res://combat_hud.gd")
const WEAPON_FIRE_ACTIONS := ["fire_spit", "fire_nose", "fire_bomb"]
const COVER = preload("res://art/title-illustration.webp")
const SUPPLIES = preload("res://art/supply-illustrations.webp")
const DISPLAY = preload("res://art/type/BarlowCondensed-BlackItalic.ttf")
const TYPEFACE = preload("res://art/type/OutpostTC.ttf")
const RETICLE_POSITION := Vector2(0.50, 0.44)
const PAGE := Vector2(1024, 768)
const INK := Color("#132f32")
const TEAL := Color("#1c4a48")
const PAPER := Color("#f5e6bd")
const CREAM := Color("#fff4d5")
const RULE := Color("#baab83")
const MUTED := Color("#655f4c")
const GOLD := Color("#f7bd54")
const CRIMSON := Color("#8f2f24")
const RED := Color("#ad3928")
const HOT_RED := Color("#ca4b31")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const TALENT_BRANCHES := ["口水線", "鼻屎與攔截線", "大便線", "工事與翻板線"]
const TALENT_NAMES := [
	"穿列", "拆件穿列",
	"絆步黏膠", "追扣黏爆",
	"滑溜泥灘", "三重路障",
	"快速上弦", "極限固牆",
]
const TALENT_TEXT := [
	["口水擊倒前排目標後", "穿透再擊中一名後排"],
	["口水拆下盾槌或破氣球", "同樣穿過命中後排目標"],
	["口水首擊絆住普通兵", "鼻屎黏著時間 +30%"],
	["絆步追擊坐倒 36 刻", "臭膠次級波半徑 +0.8m"],
	["泥漿滑退增至 1.8m", "且滑倒附帶 1 點傷害"],
	["場上大便路障上限", "由 2 堆提升至 3 堆"],
	["翻板充能效率 +35%", "開局附帶 15% 狂熱值"],
	["極限救牆修復 +30 HP", "固牆冷卻減半為 90 刻"],
]
const CARD_TEXT := {
	"口水連發": ["連吐三發強力水柱", "每一發都能重新瞄準"],
	"五連吐": ["連吐五發高壓口水", "彈徑加大並強化推退"],
	"黏著鼻屎": ["連射更快，拉絲擴至 8.5m", "黏著延長並於脫膠後減速"],
	"彈跳鼻屎": ["極速連射，拉絲距離 8.5m", "擊中後彈向附近另一名小兵"],
	"加厚大便": ["滾動更遠並擴大爆炸範圍", "裹走黏怪越滾越大顆"],
	"大便重爆": ["投擲更快，保齡球遠程重爆", "地上路障持續 6 秒"],
	"守翼合約": ["挑選左翼或右翼協防", "優先補刀黏著或近牆小兵"],
	"玉米粒散彈": ["引爆時八向噴射玉米粒", "波及周圍敵軍並引爆機關"],
	"濃痰濺射": ["口水直擊弱點濺射 1.5m", "波及周圍小兵並附加減速"],
	"強效黏膠": ["黏液易傷提升至 +2 傷", "臭膠引爆次級波擴至 3.2m"],
	"發條過載": ["翻板技術充能速率 +40%", "掀飛小兵落地額外受 2 傷"],
	"工事急修": ["立即回復工事 +180 耐久", "本局剩餘時間受損減免 20%"],
}

var game
var regions: Dictionary = {}
var circles: Dictionary = {}
var drawn_revision := -1
var display_font: Font = DISPLAY
var body_font := FontVariation.new()
var bold_font := FontVariation.new()
var combat := CombatHUD.new()

func _ready() -> void:
	body_font.base_font = TYPEFACE
	body_font.variation_opentype = {"weight": 475.0}
	bold_font.base_font = TYPEFACE
	bold_font.variation_opentype = {"weight": 740.0}

func _draw() -> void:
	regions.clear()
	circles.clear()
	if game == null or size.y < 1.0:
		return
	drawn_revision = game.ui_revision
	draw_set_transform(Vector2.ZERO, 0, size / PAGE)
	match game.state:
		"lobby":
			_lobby()
		"battle":
			combat.paint(self, true)
		"settings", "talents":
			draw_texture_rect(COVER, Rect2(Vector2.ZERO, PAGE), false)
			draw_rect(Rect2(Vector2.ZERO, PAGE), Color(0.035, 0.10, 0.11, 0.73))
			if game.state == "settings":
				_settings()
			else:
				_talents()
		"pause", "supply", "contract":
			draw_rect(Rect2(Vector2.ZERO, PAGE), Color(0.035, 0.10, 0.11, 0.68))
			match game.state:
				"pause": _pause_sheet()
				"supply": _supply()
				"contract": _contract()
		"result":
			if game.result_frames < 90:
				combat.paint(self, false)
				_button("skip", Rect2(824, 666, 155, 61), "跳過", "next")
			else:
				draw_rect(Rect2(Vector2.ZERO, PAGE), Color(0.035, 0.10, 0.11, 0.70))
				_result()
	if not game.profile_error.is_empty():
		_save_error()
	var focus: String = game.menu_focus
	if not focus.is_empty():
		var at := Rect2(regions[focus].position * PAGE / size, regions[focus].size * PAGE / size).grow(4)
		draw_rect(at, INK, false, 5)
		draw_rect(at, GOLD, false, 2)

func action_at(point: Vector2) -> String:
	if drawn_revision != game.ui_revision:
		return ""
	for action in regions:
		if regions[action].has_point(point) and (action not in circles or point.distance_to(regions[action].get_center()) <= circles[action]):
			return action
	return ""

func mark_action(action: String, at: Rect2, radius: float = 0.0) -> void:
	var factor := size / PAGE
	regions[action] = Rect2(at.position * factor, at.size * factor)
	if radius > 0:
		circles[action] = radius * factor.y

func is_hot(action: String) -> bool:
	if game.captured.values().has(action):
		return true
	if OS.has_feature("mobile") or game.keyboard_menu or not regions.has(action):
		return false
	var mouse := get_local_mouse_position()
	return regions[action].has_point(mouse) and (action not in circles or mouse.distance_to(regions[action].get_center()) <= circles[action])

func text_box(at: Rect2, value: String, px: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, face: Font = null) -> void:
	if face == null:
		face = body_font
	var width := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if width > at.size.x:
		px = maxi(1, floori(px * at.size.x / width))
	var baseline := at.get_center().y + (face.get_ascent(px) - face.get_descent(px)) * 0.5
	draw_string(face, Vector2(at.position.x, roundf(baseline)), value, align, at.size.x, px, color)

func plate(at: Rect2, fill: Color, edge: Color, radius: float = 6.0, border: int = 2) -> void:
	var corner := minf(radius, minf(at.size.x, at.size.y) * 0.5)
	var x := at.position.x
	var y := at.position.y
	var right := at.end.x
	var bottom := at.end.y
	var outline := PackedVector2Array([Vector2(x + corner, y), Vector2(right - corner, y), Vector2(right, y + corner), Vector2(right, bottom - corner), Vector2(right - corner, bottom), Vector2(x + corner, bottom), Vector2(x, bottom - corner), Vector2(x, y + corner)])
	draw_colored_polygon(outline, fill)
	if border > 0:
		outline.append(outline[0])
		draw_polyline(outline, edge, border, true)

func _rivet(at: Vector2) -> void:
	draw_circle(at, 5, INK, true, -1, true)
	draw_circle(at, 3.5, GOLD, true, -1, true)
	draw_line(at + Vector2(-1.8, 1.8), at + Vector2(1.8, -1.8), MUTED, 1.5, true)

func _sheet(at: Rect2) -> void:
	plate(Rect2(at.position + Vector2(0, 5), at.size), INK, INK, 15, 3)
	plate(at, PAPER, INK, 15, 4)
	plate(at.grow(-6), PAPER, RULE, 11, 2)
	plate(at.grow(-10), PAPER, Color(RULE, 0.55), 9, 1)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := Vector2(at.position.x if sx < 0 else at.end.x, at.position.y if sy < 0 else at.end.y) - Vector2(sx * 15, sy * 15)
			draw_line(corner + Vector2(-sx * 10, -sy * 3), corner + Vector2(-sx * 24, -sy * 3), RULE, 1.5, true)
			draw_line(corner + Vector2(-sx * 3, -sy * 10), corner + Vector2(-sx * 3, -sy * 24), RULE, 1.5, true)
			_rivet(corner)

func _icon(kind: String, at: Vector2, radius: float, ink: Color) -> void:
	var weight := maxf(2.0, radius * 0.22)
	match kind:
		"gear":
			for i in 8:
				var outward := Vector2.from_angle(i * TAU / 8)
				draw_line(at + outward * radius * 0.68, at + outward * radius, ink, weight * 1.65, true)
			draw_arc(at, radius * 0.56, 0, TAU, 32, ink, weight * 2.2, true)
		"key":
			draw_arc(at + Vector2(-0.37, -0.34) * radius, radius * 0.34, 0, TAU, 22, ink, weight, true)
			draw_arc(at + Vector2(0.37, -0.34) * radius, radius * 0.34, 0, TAU, 22, ink, weight, true)
			draw_line(at + Vector2.UP * radius * 0.28, at + Vector2.DOWN * radius * 0.85, ink, weight, true)
			draw_line(at + Vector2(-0.28, 0.61) * radius, at + Vector2(0.28, 0.61) * radius, ink, weight, true)
		"lock":
			draw_arc(at + Vector2.UP * radius * 0.17, radius * 0.45, PI, TAU, 18, ink, weight, true)
			draw_rect(Rect2(at + Vector2(-0.61, -0.17) * radius, Vector2(1.22, 0.95) * radius), ink)
		"next", "back":
			var sign_x := 1 if kind == "next" else -1
			draw_polyline(PackedVector2Array([at + Vector2(-0.42 * sign_x, -0.70) * radius, at + Vector2(0.36 * sign_x, 0) * radius, at + Vector2(-0.42 * sign_x, 0.70) * radius]), ink, weight * 1.5, true)
		"check":
			draw_polyline(PackedVector2Array([at + Vector2(-0.76, -0.02) * radius, at + Vector2(-0.18, 0.57) * radius, at + Vector2(0.83, -0.61) * radius]), ink, weight * 1.20, true)

func _button(action: String, at: Rect2, caption: String, icon: String = "", primary: bool = false, active: bool = true) -> void:
	if active:
		mark_action(action, at)
	var fill := RED if primary else TEAL
	if active and is_hot(action):
		fill = HOT_RED if primary else Color("#326662")
	if not active:
		fill = Color("#8a8775")
	plate(Rect2(at.position + Vector2(0, 3), at.size), INK, INK, 8, 2)
	plate(at, fill, INK, 8, 2)
	plate(at.grow(-4), fill, Color(CREAM, 0.45), 5, 1)
	var label_at := at.grow(-9)
	if not icon.is_empty():
		var icon_x := at.get_center().x
		if not caption.is_empty():
			icon_x = at.end.x - 30 if icon == "next" else at.position.x + 29
			label_at.size.x -= 35
			if icon != "next":
				label_at.position.x += 35
		_icon(icon, Vector2(icon_x, at.get_center().y), 12, GOLD if primary else CREAM)
	if not caption.is_empty():
		text_box(label_at, caption, 27 if primary else 22, CREAM, CENTER, bold_font)

func _lobby() -> void:
	draw_rect(Rect2(Vector2.ZERO, PAGE), INK)
	var cover_width := float(COVER.get_width())
	draw_texture_rect_region(COVER, Rect2(0, 0, 1024, 462), Rect2(0, 0, cover_width, cover_width * 462 / 1024))
	for line in [["GROSS", 144], ["OUTPOST", 252]]:
		var origin := Vector2(40, line[1])
		draw_string(display_font, origin + Vector2(5, 6), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 146, INK)
		draw_string(display_font, origin, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 146, CREAM)
	var title_at := Rect2(46, 266, 376, 63)
	plate(title_at, INK, GOLD, 4, 1)
	text_box(title_at, "噁作劇前哨站", 38, GOLD, CENTER, bold_font)
	_button("settings", Rect2(860, 24, 135, 52), "設定", "gear")
	_sheet(Rect2(14, 421, 996, 332))
	text_box(Rect2(46, 443, 158, 46), "關卡選擇", 34, INK, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	text_box(Rect2(209, 452, 153, 33), "已開放　%d / %d" % [game.profile.data.highest_unlocked, Campaign.LEVEL_NAMES.size()], 18, MUTED)
	draw_line(Vector2(365, 451), Vector2(365, 482), RULE, 1.5)
	text_box(Rect2(385, 447, 381, 41), Campaign.brief(game.level), 20, TEAL, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	var page: int = game.level_page
	_button("page_prev", Rect2(782, 442, 53, 48), "", "back", false, page > 0)
	text_box(Rect2(844, 447, 74, 40), "%d / %d" % [page + 1, game.level_pages], 23, TEAL, CENTER, display_font)
	_button("page_next", Rect2(927, 442, 53, 48), "", "next", false, page + 1 < game.level_pages)
	draw_line(Vector2(44, 499), Vector2(980, 499), RULE, 1.5)
	for i in game.LEVELS_PER_PAGE:
		var index: int = page * game.LEVELS_PER_PAGE + i
		if index < Campaign.LEVEL_NAMES.size():
			_level_ticket(index, Rect2(44 + 238 * i, 516, 222, 110))
	draw_line(Vector2(44, 645), Vector2(980, 645), RULE, 1.5)
	var points: int = game.profile.available_points()
	_button("talents", Rect2(44, 664, 164, 61), "天賦 +%d" % points if points > 0 else "天賦", "key")
	var mobile := OS.has_feature("mobile")
	text_box(Rect2(233, 663, 370, 30), "橫持 iPad，轉動或拖曳瞄準" if mobile else "方向鍵或滑鼠右鍵拖曳瞄準", 19, TEAL, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	text_box(Rect2(233, 695, 412, 26), "點武器鈕射擊，按住連發" if mobile else "按住空白鍵射擊，Q 切換三種武器", 17, MUTED)
	_button("start", Rect2(662, 662, 318, 65), "開始第 %d 關" % game.level, "next", true, game.profile_error.is_empty())

func _star(center: Vector2, outer_r: float, filled: bool, stroke: Color = INK, empty_fill: Color = Color(0, 0, 0, 0)) -> void:
	var inner_r := outer_r * 0.44
	var pts := PackedVector2Array()
	for i in 10:
		var r := outer_r if i % 2 == 0 else inner_r
		var angle := -PI * 0.5 + i * PI / 5.0
		pts.append(center + Vector2(cos(angle), sin(angle)) * r)
	if filled:
		draw_colored_polygon(pts, GOLD)
	elif empty_fill.a > 0.0:
		draw_colored_polygon(pts, empty_fill)
	pts.append(pts[0])
	draw_polyline(pts, stroke, maxf(1.2, outer_r * 0.14), true)

func _level_ticket(index: int, at: Rect2) -> void:
	var opened: bool = index + 1 <= game.profile.data.highest_unlocked
	var selected: bool = index + 1 == game.level
	var stars: int = int(game.profile.data.level_stars[index]) if index < game.profile.data.level_stars.size() else 0
	var best_score: int = int(game.profile.data.best_scores[index]) if index < game.profile.data.best_scores.size() else 0
	var action := "level_%d" % (index + 1)
	if opened:
		mark_action(action, at)
		plate(Rect2(at.position + Vector2(0, 3), at.size), Color(INK, 0.35), Color(INK, 0.35), 9, 0)
	var fill := TEAL if selected else (CREAM if opened else Color("#ded0ad"))
	if opened and is_hot(action):
		fill = fill.lightened(0.08) if selected else GOLD.lightened(0.35)
	var edge := INK if opened else RULE
	plate(at, fill, edge, 9, 2)
	var color := CREAM if selected else INK
	var accent := GOLD if selected else MUTED
	plate(at.grow(-4), fill, Color(accent, 0.38), 6, 1)
	draw_arc(at.position + Vector2(29, 55), 21.0, 0, TAU, 28, Color(accent, 0.32), 1.5, true)
	text_box(Rect2(at.position + Vector2(4, 22), Vector2(49, 64)), "%02d" % (index + 1), 38, accent, CENTER, display_font)
	draw_dashed_line(at.position + Vector2(57, 6), Vector2(at.position.x + 57, at.end.y - 6), accent, 1.2, 4)
	text_box(Rect2(at.position + Vector2(68, 10), Vector2(144, 34)), Campaign.LEVEL_NAMES[index], 22, color, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	var star_empty_stroke := Color(CREAM, 0.45) if selected else Color(MUTED, 0.55)
	for s in 3:
		var earned := s < stars
		_star(at.position + Vector2(77 + s * 19, 58), 7.5, earned, INK if earned else star_empty_stroke)
	if best_score > 0:
		text_box(Rect2(at.position + Vector2(128, 48), Vector2(84, 20)), "%d分" % best_score, 13, Color(CREAM, 0.85) if selected else MUTED, RIGHT, bold_font)
	var status := "已選擇" if selected else ("可出勤" if opened else "通過第 %d 關開放" % index)
	_icon("check" if selected else ("next" if opened else "lock"), at.position + Vector2(76, 86), 7, accent)
	text_box(Rect2(at.position + Vector2(90, 72), Vector2(122, 28)), status, 14, accent)
	for x in [at.position.x, at.end.x]:
		draw_circle(Vector2(x, at.get_center().y), 5, PAPER, true, -1, true)

func _heading(at: Rect2, title: String, detail: String = "") -> void:
	text_box(Rect2(at.position, Vector2(at.size.x * 0.53, at.size.y)), title, 39, INK, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	if not detail.is_empty():
		text_box(Rect2(at.position + Vector2(at.size.x * 0.55, 0), Vector2(at.size.x * 0.45, at.size.y)), detail, 20, TEAL, RIGHT, bold_font)
	draw_line(Vector2(at.position.x, at.end.y + 7), at.end + Vector2(0, 7), RULE, 2)

func _stage_name() -> String:
	return "第 %d 關　%s" % [game.level, Campaign.LEVEL_NAMES[game.level - 1]]

func _setting(action: String, at: Rect2, title: String, value: String) -> void:
	var active: bool = game.profile_error.is_empty()
	if active:
		mark_action(action, at)
	var fill := CREAM if not is_hot(action) else GOLD.lightened(0.50)
	plate(at, fill, RULE, 5, 1)
	text_box(Rect2(at.position + Vector2(16, 3), Vector2(at.size.x * 0.48, at.size.y - 6)), title, 21, INK, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	var pill := Rect2(at.end - Vector2(139, at.size.y - 10), Vector2(126, at.size.y - 20))
	plate(pill, TEAL if active else MUTED, INK, 5, 1)
	text_box(pill, value, 17, CREAM, CENTER, bold_font)

func _settings_rows(at: Vector2, width: float) -> void:
	_setting("motion", Rect2(at, Vector2(width, 64)), "動態效果", "低動態" if game.profile.data.reduced_motion else "標準")
	_setting("supply_mode", Rect2(at + Vector2.DOWN * 80, Vector2(width, 64)), "強化方式", "達分自動開啟" if game.profile.data.auto_supply else "側邊手動開啟")

func _settings() -> void:
	_sheet(Rect2(65, 101, 894, 565))
	_heading(Rect2(102, 135, 820, 61), "設定")
	text_box(Rect2(105, 227, 365, 44), "遊戲設定", 25, TEAL, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	_settings_rows(Vector2(104, 292), 387)
	draw_line(Vector2(515, 235), Vector2(515, 552), RULE, 1)
	text_box(Rect2(545, 227, 340, 44), "操作方式", 25, TEAL, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	var entries := [["瞄準", "轉動 iPad 或拖曳畫面"], ["開火", "點武器鈕射擊，按住連發"], ["回正", "點左下 CENTER"], ["強化", "點選強化鈕"]] if OS.has_feature("mobile") else [["瞄準", "方向鍵／滑鼠右鍵拖曳"], ["開火", "空白鍵／按住開火鈕"], ["回正／換用", "R ／ Q"], ["強化／暫停", "E ／ Esc"]]
	for i in entries.size():
		var row_y := 290 + 59 * i
		text_box(Rect2(545, row_y, 105, 42), entries[i][0], 18, MUTED)
		text_box(Rect2(652, row_y, 260, 42), entries[i][1], 19, INK, RIGHT, bold_font)
		draw_line(Vector2(545, row_y + 45), Vector2(913, row_y + 45), RULE, 1)
	_button("back", Rect2(103, 565, 155, 59), "返回", "back")

func _talents() -> void:
	_sheet(Rect2(24, 36, 976, 696))
	var available_pts: int = game.profile.available_points()
	var total_pts: int = game.profile.earned_points()
	_heading(Rect2(58, 64, 908, 54), "天賦", "可用點數 %d（總計 %d / %d）" % [available_pts, total_pts, Profile.MAX_TALENT_POINTS])
	for col in 4:
		var cx := 58.0 + col * 230.0
		text_box(Rect2(cx, 138, 216, 30), TALENT_BRANCHES[col], 20, TEAL, CENTER, bold_font)
		draw_line(Vector2(cx + 108.0, 304.0), Vector2(cx + 108.0, 334.0), TEAL, 3.0)
		for row in 2:
			var i := col * 2 + row
			var at := Rect2(cx, 174.0 + 160.0 * row, 216.0, 130.0)
			var id: String = game.TALENTS[i]
			var selected: bool = game.profile.data.talents.has(id)
			var available: bool = game.profile_error.is_empty() and game.profile.can_set_talent(id, not selected)
			var action := "talent_" + id
			if available:
				mark_action(action, at)
			var fill := TEAL if selected else (CREAM if available else Color("#e3d7b9"))
			if is_hot(action):
				fill = fill.lightened(0.10) if selected else GOLD.lightened(0.5)
			plate(at, fill, INK if selected or available else RULE, 7, 2)
			var front := CREAM if selected else INK
			var state_text := "收回" if selected else "投入 1 點"
			if selected and not available:
				state_text = "先收回下階"
			elif not selected and not available:
				state_text = "需先選上階" if row == 1 and not game.profile.data.talents.has(game.TALENTS[i - 1]) else "需要 1 點"
			text_box(Rect2(at.position + Vector2(10, 8), Vector2(114, 30)), TALENT_NAMES[i], 21, front, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
			text_box(Rect2(at.position + Vector2(126, 10), Vector2(80, 26)), state_text, 14, GOLD if selected else MUTED, RIGHT, bold_font)
			draw_dashed_line(at.position + Vector2(10, 42), at.position + Vector2(206, 42), Color(GOLD if selected else RULE, 0.65), 1.0, 4.0)
			text_box(Rect2(at.position + Vector2(10, 50), Vector2(196, 32)), TALENT_TEXT[i][0], 15, front)
			text_box(Rect2(at.position + Vector2(10, 84), Vector2(196, 32)), TALENT_TEXT[i][1], 15, Color(front, 0.88))
	draw_line(Vector2(58, 476), Vector2(964, 476), RULE, 1.5)
	var profile_data: Dictionary = game.profile.data
	var wing_point: bool = profile_data.left_kill and profile_data.right_kill
	var stars_total: int = game.profile.total_stars()
	var star_pts := floori(float(stars_total) / float(Profile.STARS_PER_POINT))
	var sources := [
		["雙翼首殺", "親手擊倒左右翼各一名普通兵", "已取得" if wing_point else "+1 點", wing_point, -1.0],
		["拆鼓長槌", "拆落獨槌鼓長的槌臂", "已取得" if profile_data.mini_disarmed else "+1 點", profile_data.mini_disarmed, -1.0],
		["累計星數 %d / 24" % stars_total, "每 12★ +1 點，總上限 4 點", "+%d 點" % star_pts if star_pts > 0 else "每 12★ +1", star_pts > 0, clampf(float(stars_total) / 24.0, 0.0, 1.0)],
	]
	for s in 3:
		var sx := 58.0 + s * 307.0
		var card := Rect2(sx, 490.0, 292.0, 98.0)
		var earned: bool = sources[s][3]
		plate(card, CREAM, TEAL if earned else RULE, 6, 1)
		var badge := Rect2(sx + 10.0, 500.0, 72.0, 28.0)
		plate(badge, TEAL if earned else PAPER, TEAL if earned else RULE, 4, 1)
		text_box(badge, sources[s][2], 14, CREAM if earned else TEAL, CENTER, bold_font)
		text_box(Rect2(sx + 90.0, 498.0, 192.0, 30.0), sources[s][0], 18, INK, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
		text_box(Rect2(sx + 10.0, 536.0, 272.0, 24.0), sources[s][1], 14, MUTED)
		var ratio: float = sources[s][4]
		if ratio >= 0.0:
			var bar := Rect2(sx + 10.0, 568.0, 272.0, 10.0)
			plate(bar, PAPER, RULE, 3, 1)
			if ratio > 0.0:
				plate(Rect2(bar.position + Vector2(1, 1), Vector2(maxf(4.0, (bar.size.x - 2.0) * ratio), bar.size.y - 2.0)), GOLD, INK, 2, 0)
	draw_line(Vector2(58, 604), Vector2(964, 604), RULE, 1.5)
	_button("back", Rect2(58, 622, 160, 58), "返回", "back")
	text_box(Rect2(236, 626, 728, 50), "關前可免費收回點數，最多配置 4 點並帶入下一局。", 18, MUTED, RIGHT)

func _card_slot(card: String) -> int:
	match card:
		"濃痰濺射":
			return 0
		"強效黏膠":
			return 1
		"玉米粒散彈":
			return 2
		"守翼合約", "發條過載", "工事急修":
			return 3
	if "鼻屎" in card:
		return 1
	if "大便" in card:
		return 2
	return 0

func weapon_icon(at: Vector2, slot: int, radius: float) -> void:
	var tile := SUPPLIES.get_size() * 0.5
	var origin := Vector2(slot % 2, floori(slot / 2.0)) * tile
	var target := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	draw_texture_rect_region(SUPPLIES, target, Rect2(origin, tile))

func _supply() -> void:
	_sheet(Rect2(31, 107, 962, 551))
	_heading(Rect2(69, 137, 886, 61), "選一張強化卡", "%d 分補給" % game.thresholds.front())
	var count: int = game.card_options.size()
	var width := (886.0 - (count - 1) * 16) / count
	for i in count:
		var at := Rect2(69 + i * (width + 16), 226, width, 356)
		var card: String = game.card_options[i]
		var slot := _card_slot(card)
		var tactic := Arsenal.is_tactic_card(card)
		var action := "card_%d" % i
		mark_action(action, at)
		var card_fill := GOLD.lightened(0.55) if is_hot(action) else CREAM
		var header_fill := CRIMSON if tactic else TEAL
		var outer_edge := CRIMSON if tactic else TEAL
		var inner_edge := Color(GOLD, 0.78) if tactic else Color(RULE, 0.65)
		plate(Rect2(at.position + Vector2(0, 4), at.size), RULE, RULE, 9, 2)
		plate(at, card_fill, outer_edge, 9, 2)
		plate(at.grow(-5), card_fill, inner_edge, 6, 1)
		plate(Rect2(at.position + Vector2(7, 7), Vector2(width - 14, 54)), header_fill, GOLD, 5, 2 if tactic else 1)
		for px in [at.position.x + 18, at.end.x - 18]:
			draw_circle(Vector2(px, at.position.y + 34), 3.0 if tactic else 2.5, GOLD, true, -1, true)
		text_box(Rect2(at.position + Vector2(12, 8), Vector2(width - 24, 51)), card, 25, GOLD if tactic else CREAM, CENTER, bold_font)
		var center := at.get_center().x
		var tag_at := Rect2(center - 48.0, at.position.y + 67.0, 96.0, 22.0)
		plate(tag_at, CRIMSON if tactic else TEAL, GOLD if tactic else RULE, 4, 1)
		text_box(tag_at, "戰術改造" if tactic else "武器階級", 13, GOLD if tactic else CREAM, CENTER, bold_font)
		var icon_r := minf(width * 0.34, 64.0)
		var icon_y := at.position.y + 165.0
		draw_circle(Vector2(center, icon_y), icon_r + 7.0, Color(PAPER, 0.85), true, -1, true)
		draw_arc(Vector2(center, icon_y), icon_r + 7.0, 0, TAU, 48, GOLD if tactic else RULE, 2.0 if tactic else 1.5, true)
		weapon_icon(Vector2(center, icon_y), slot, icon_r)
		draw_dashed_line(Vector2(at.position.x + 14, at.position.y + 247.0), Vector2(at.end.x - 14, at.position.y + 247.0), GOLD if tactic else RULE, 1.5, 5)
		text_box(Rect2(at.position.x + 10, at.position.y + 257.0, width - 20, 32), CARD_TEXT[card][0], 21, INK, CENTER, bold_font)
		text_box(Rect2(at.position.x + 10, at.position.y + 295.0, width - 20, 30), CARD_TEXT[card][1], 17, MUTED, CENTER)
	text_box(Rect2(70, 596, 884, 34), "戰鬥已暫停，選好即返回原視線。", 18, TEAL, CENTER)

func _contract() -> void:
	_sheet(Rect2(106, 128, 812, 514))
	_heading(Rect2(147, 162, 730, 58), "守翼合約", "選擇協防位置")
	weapon_icon(Vector2(514, 320), 3, 76)
	text_box(Rect2(155, 401, 714, 38), "傭兵會優先補刀指定側被黏著或近牆的普通兵。", 22, TEAL, CENTER, bold_font)
	_button("contract_left", Rect2(167, 460, 311, 69), "守左翼", "back", true)
	_button("contract_right", Rect2(546, 460, 311, 69), "守右翼", "next", true)
	_button("contract_back", Rect2(151, 558, 202, 54), "返回選卡", "back")

func _pause_sheet() -> void:
	_sheet(Rect2(234, 111, 556, 540))
	_heading(Rect2(274, 145, 476, 62), "暫停", _stage_name())
	_settings_rows(Vector2(276, 252), 472)
	draw_line(Vector2(276, 426), Vector2(748, 426), RULE, 1.5)
	var destination: String = "繼續選卡" if game.return_state in ["supply", "contract"] else "繼續防守"
	_button("continue", Rect2(276, 459, 472, 65), destination, "next", true)
	_button("lobby", Rect2(276, 552, 202, 57), "退出本局", "back", false, not game.write_pending)

func _result() -> void:
	_sheet(Rect2(72, 68, 880, 632))
	var accent := TEAL if game.won else RED
	plate(Rect2(110, 102, 804, 128), accent, INK, 10, 2)
	text_box(Rect2(132, 114, 480, 34), _stage_name(), 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	text_box(Rect2(132, 148, 480, 68), "守住前哨站" if game.won else "前哨站失守", 46, CREAM, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
	var earned_stars: int = game.last_stars
	for s in 3:
		var filled := s < earned_stars
		_star(Vector2(640 + s * 56, 166), 22.0, filled, INK if filled else Color(CREAM, 0.45), Color(INK, 0.25))
	weapon_icon(Vector2(848, 166), 3 if game.won else 0, 48)
	var skill_target := Profile.skill_target_for(game.level)
	var star_1: bool = game.won
	var star_2: bool = game.won and game.wall >= Profile.STAR_WALL_THRESHOLD
	var star_3: bool = game.won and game.skill_events >= skill_target
	var conditions := [
		["★1 通關", "守住本關前哨站", star_1],
		["★2 耐久 ≥ %d" % Profile.STAR_WALL_THRESHOLD, "剩餘耐久 %d / %d" % [game.wall, Field.WALL_MAX_HP], star_2],
		["★3 技巧事件 ≥ %d" % skill_target, "本局累計 %d / %d 次（弱點／拆件／連鎖／攔截／救牆）" % [game.skill_events, skill_target], star_3],
	]
	plate(Rect2(110, 244, 804, 134), CREAM, RULE, 8, 2)
	for i in 3:
		var ry := 253.0 + i * 40.0
		var met: bool = conditions[i][2]
		_star(Vector2(138, ry + 18), 11.0, met, INK if met else Color(MUTED, 0.6))
		text_box(Rect2(160, ry + 2, 185, 32), conditions[i][0], 18, INK if met else MUTED, HORIZONTAL_ALIGNMENT_LEFT, bold_font)
		text_box(Rect2(352, ry + 3, 444, 30), conditions[i][1], 16, TEAL if met else MUTED)
		var pill := Rect2(806, ry + 4, 92, 28)
		plate(pill, TEAL if met else PAPER, TEAL if met else RULE, 4, 1)
		text_box(pill, "達成" if met else "未達成", 15, CREAM if met else MUTED, CENTER, bold_font)
		if i < 2:
			draw_line(Vector2(124, ry + 38), Vector2(900, ry + 38), Color(RULE, 0.6), 1.0)
	var best_score: int = int(game.profile.data.best_scores[game.level - 1]) if game.level - 1 < game.profile.data.best_scores.size() else 0
	var metrics := [
		["本局得分", str(game.weapons.score)],
		["本關最高", str(best_score)],
		["剩餘耐久", "%d / %d" % [game.wall, Field.WALL_MAX_HP]],
		["獲得天賦點", "+%d" % game.gained],
	]
	for i in 4:
		var x := 110 + i * 201
		if i > 0:
			draw_line(Vector2(x, 398), Vector2(x, 484), RULE, 1.5)
		text_box(Rect2(x + 6, 394, 189, 30), metrics[i][0], 18, MUTED, CENTER)
		text_box(Rect2(x + 6, 426, 189, 58), metrics[i][1], 38, INK, CENTER, display_font)
	draw_line(Vector2(110, 502), Vector2(914, 502), RULE, 1.5)
	var proceed: bool = game.won and game.level < Campaign.LEVEL_NAMES.size()
	var reason := Campaign.brief(game.level)
	if game.won:
		reason = "下一關　" + Campaign.LEVEL_NAMES[game.level] if proceed else "全 %d 關完成" % Campaign.LEVEL_NAMES.size()
	text_box(Rect2(110, 514, 804, 36), reason, 20, TEAL, CENTER, bold_font)
	_button("lobby", Rect2(110, 568, 224, 62), "返回關前", "back", false, not game.write_pending)
	_button("retry", Rect2(398 if proceed else 660, 568, 254, 62), "再守一次", "", not proceed, not game.write_pending)
	if proceed:
		_button("next", Rect2(660, 568, 254, 62), "下一關", "next", true, not game.write_pending)

func _save_error() -> void:
	regions.clear()
	circles.clear()
	draw_rect(Rect2(Vector2.ZERO, PAGE), Color(0.03, 0.08, 0.08, 0.78))
	_sheet(Rect2(274, 246, 476, 260))
	text_box(Rect2(305, 282, 414, 68), game.profile_error, 31, RED, CENTER, bold_font)
	_button("profile_retry", Rect2(365, 388, 294, 61), "重試", "next", true)
