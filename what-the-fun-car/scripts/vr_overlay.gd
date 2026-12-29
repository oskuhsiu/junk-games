extends Control

const Ticket := preload("res://scripts/postcard_ticket.gd")
const PAPER_SIZE := Vector2(520, 610)
const INK := Color("152d35")
const CREAM := Color("faedce")
const GOLD := Color("ffd38a")
const TEAL := Color("a6d7c4")
const CORAL := Color("c74224")
const PANEL := Color("102630e6")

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
	var zoom := minf(size.x / 1280.0, size.y / 800.0)
	for eye in 2:
		var ticket := _tickets[eye]
		ticket.scale = Vector2.ONE * zoom
		ticket.position = size * Vector2(0.25 + 0.5 * eye, 0.5) - PAPER_SIZE * zoom * 0.5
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


func show_drive(gear: String, navigation: String, objective: String, detail: String, action: String, calibration: int) -> void:
	show()
	if not _backdrop.visible and _gear == gear and _navigation == navigation and _objective == objective \
			and _detail == detail and _action == action and _calibration == calibration:
		return
	_backdrop.hide()
	_gear = gear
	_navigation = navigation
	_objective = objective
	_detail = detail
	_action = action
	_calibration = calibration
	queue_redraw()


func _draw() -> void:
	for ticket in _tickets:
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
		_text(AppLocale.t("VR DRIVE" if side == 0 else "VR FLIGHT"), tab, 32, GOLD if active else INK)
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
	if not _gear.is_empty():
		var gear := Rect2(12, top, 68, 54)
		draw_rect(gear, CORAL if _gear == "R" else GOLD)
		_text(_gear, gear, 35, CREAM if _gear == "R" else INK)
	if not _navigation.is_empty():
		var route := Rect2(80, top, 428, 54)
		draw_rect(route, PANEL)
		_text(_navigation, route.grow(-8), 31, GOLD)
	if not _gear.is_empty() or not _navigation.is_empty():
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
		draw_rect(action, Color("72f5bd"))
		_text(_action, action.grow(-7), 27, INK)


func _text(caption: String, bounds: Rect2, pixels: int, tint: Color, body := false) -> void:
	var font := AppLocale.body_font() if body else AppLocale.title_font()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	while width > bounds.size.x:
		pixels = floori(pixels * bounds.size.x / width)
		width = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var baseline := bounds.get_center().y + (font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5
	draw_string(font, Vector2(bounds.position.x, roundf(baseline)), caption, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, pixels, tint)
