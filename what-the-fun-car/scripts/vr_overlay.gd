extends Control

const Ticket := preload("res://scripts/postcard_ticket.gd")
const PAPER_SIZE := Vector2(520, 610)
const INK := Color("152d35")
const CREAM := Color("faedce")
const GOLD := Color("ffd38a")
const TEAL := Color("a6d7c4")
const CORAL := Color("c74224")
const PANEL := Color("102630e6")
const READY := Color("72f5bd")

var single_view := false:
	set(value):
		if single_view == value:
			return
		single_view = value
		if is_node_ready():
			_layout()

var _backdrop := ColorRect.new()
var _tickets: Array[Ticket] = []
var _driving: bool
var _vehicle: String
var _assignment: String
var _code: String
var _gear: String
var _navigation: String
var _objective: String
var _detail: String
var _action: String
var _calibration: int
var _speed_kph := -1
var _ready_action: String
var _damage := 0.0


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.color = INK
	_backdrop.show_behind_parent = true
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for eye in 2:
		var ticket := Ticket.new()
		ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ticket.size = PAPER_SIZE
		_backdrop.add_child(ticket)
		_tickets.append(ticket)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var views := 1 if single_view else 2
	var design := Vector2(960, 690) if single_view else Vector2(1280, 800)
	var zoom := minf(size.x / design.x, size.y / design.y)
	_tickets[1].visible = not single_view
	for eye in views:
		var ticket := _tickets[eye]
		ticket.scale = Vector2.ONE * zoom
		ticket.position = size * Vector2((eye + 0.5) / views, 0.5) - PAPER_SIZE * zoom * 0.5
	queue_redraw()


func show_selection(driving: bool, vehicle: String, assignment: String, code: String) -> void:
	show()
	if _backdrop.visible and _driving == driving and _vehicle == vehicle and _assignment == assignment and _code == code:
		return
	_backdrop.show()
	if _driving != driving:
		for ticket in _tickets:
			ticket.city = driving
			ticket.queue_redraw()
	_driving = driving
	_vehicle = vehicle
	_assignment = assignment
	_code = code
	queue_redraw()


func show_drive(gear: String, navigation: String, objective: String, detail: String, action: String,
		calibration: int, speed_kph := -1, ready_action := "", damage := 0.0) -> void:
	show()
	if not _backdrop.visible and _gear == gear and _navigation == navigation and _objective == objective \
			and _detail == detail and _action == action and _calibration == calibration \
			and _speed_kph == speed_kph and _ready_action == ready_action and _damage == damage:
		return
	_backdrop.hide()
	_gear = gear
	_navigation = navigation
	_objective = objective
	_detail = detail
	_action = action
	_calibration = calibration
	_speed_kph = speed_kph
	_ready_action = ready_action
	_damage = damage
	queue_redraw()


func _draw() -> void:
	if single_view and not _backdrop.visible:
		var zoom := minf(size.x / 1024.0, size.y / 800.0)
		draw_set_transform(Vector2(12, 34) * zoom, 0, Vector2.ONE * zoom)
		_draw_drive()
		draw_set_transform(Vector2(24 * zoom, size.y - 106 * zoom), 0, Vector2.ONE * zoom)
		_draw_instruments()
		return
	for ticket in _tickets:
		if not ticket.visible:
			continue
		draw_set_transform(ticket.position, 0, ticket.scale)
		if _backdrop.visible:
			_draw_selection()
		else:
			_draw_drive()


func _draw_selection() -> void:
	var zh := AppLocale.is_zh()
	if _driving:
		_text(AppLocale.t("METRO CITY"), Rect2(239, 108, 116, 40), 26, INK)
	for side in 2:
		var tab := Rect2(36 + 228 * side, 166, 220, 64)
		var active := _driving == (side == 0)
		draw_rect(tab, INK if active else Color("e1d5b8"))
		var caption := AppLocale.t("VR DRIVE" if side == 0 else "VR FLIGHT")
		_text(caption.trim_prefix("VR ") if single_view else caption, tab, 32, GOLD if active else INK)
		var tip := Vector2(49 + 422 * side, 293)
		var tail := tip + Vector2(13 if side == 0 else -13, 0)
		draw_polyline(PackedVector2Array([tail + Vector2.UP * 17, tip, tail + Vector2.DOWN * 17]), CORAL, 7, true)
	_text(_vehicle, Rect2(82, 256, 356, 74), 56, INK)
	_text(_assignment, Rect2(38, 330, 444, 48), 32, Color("256762"))
	draw_line(Vector2(38, 391), Vector2(482, 391), Color(INK, 0.25), 2)
	var swipe := "左右滑動換車" if zh else "Swipe to change vehicle"
	if not _driving:
		swipe = "左右滑動切換" if zh else "Swipe to switch"
	_text(swipe, Rect2(36, 397, 448, 51), 23, INK, true)
	var start := "點左側開始" if zh else "TAP LEFT TO START"
	if not _driving:
		start = "點右側開始" if zh else "TAP RIGHT TO START"
	var launch := Rect2(36, 456, 448, 69)
	draw_rect(launch, CORAL)
	_text(start, launch, 35, CREAM)
	_text(_code, Rect2(46, 531, 192, 49), 25, INK)
	draw_circle(Vector2(280, 556), 6, Color("287b64"))
	_text(AppLocale.t("BLE CONNECTED"), Rect2(294, 531, 168, 49), 23, INK)


func _draw_drive() -> void:
	var top := -10
	var inline_gear := not single_view and not _gear.is_empty()
	if inline_gear:
		_draw_gear(Rect2(12, top, 68, 54), 35)
	if not _navigation.is_empty():
		var route := Rect2(12, top, 496, 54) if single_view else Rect2(80, top, 428, 54)
		draw_rect(route, PANEL)
		_text(_navigation, route.grow(-8), 31, GOLD)
	if inline_gear or not _navigation.is_empty():
		top += 59
	if not _objective.is_empty() or not _detail.is_empty():
		var height := 80 if not _objective.is_empty() and not _detail.is_empty() else 46
		draw_rect(Rect2(12, top, 496, height), PANEL)
		if not _objective.is_empty():
			_text(_objective, Rect2(24, top, 472, 45), 29, CREAM)
		if not _detail.is_empty():
			_text(_detail, Rect2(24, top + height - 43, 472, 40), 23, TEAL, true)
		top += height + 5
	if _calibration > 0:
		var caption := "校正中" if AppLocale.is_zh() else "CALIBRATING"
		if _calibration == 11:
			caption = "校正完成" if AppLocale.is_zh() else "CALIBRATED"
		draw_rect(Rect2(108, top, 304, 63), PANEL)
		_text(caption, Rect2(108, top, 304, 42), 27, CREAM)
		for step in 10:
			draw_rect(Rect2(132 + step * 26, top + 45, 22, 8), TEAL if step < _calibration else Color(TEAL, 0.25))
	elif not _action.is_empty():
		var action := Rect2(100, top, 320, 50)
		draw_rect(action, READY)
		_text(_action, action.grow(-7), 27, INK)


func _draw_gear(bounds: Rect2, pixels: int) -> void:
	draw_rect(bounds, CORAL if _gear == "R" else GOLD)
	_text(_gear, bounds, pixels, CREAM if _gear == "R" else INK)


func _draw_instruments() -> void:
	var left := 0
	if not _gear.is_empty():
		_draw_gear(Rect2(0, 0, 76, 82), 42)
		left = 76
	if _speed_kph >= 0:
		draw_rect(Rect2(left, 0, 174, 82), PANEL)
		_text(str(_speed_kph), Rect2(left + 4, 0, 100, 82), 62, CREAM)
		_text("KM/H", Rect2(left + 104, 16, 58, 58), 20, TEAL, true)
	if _damage > 0.0:
		var damage_panel := Rect2(left + 180, 0, 190, 82)
		draw_rect(damage_panel, PANEL)
		var percent := clampi(floori(_damage * 100.0), 1, 99)
		_text(AppLocale.t("DAMAGE   %d%%" % percent), damage_panel.grow(-10), 27, GOLD)
	if not _ready_action.is_empty():
		var banner := Rect2(0, -57, left + 174, 52)
		draw_rect(banner, READY)
		_text(_ready_action, banner.grow(-6), 30, INK)


func _text(caption: String, bounds: Rect2, pixels: int, tint: Color, body := false) -> void:
	var font := AppLocale.body_font() if body else AppLocale.title_font()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	while width > bounds.size.x:
		pixels = floori(pixels * bounds.size.x / width)
		width = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var baseline := bounds.get_center().y + (font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5
	draw_string(font, Vector2(bounds.position.x, roundf(baseline)), caption, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, pixels, tint)
