extends CanvasLayer

signal start(overhead: bool)
signal switch_view
signal pause
signal replay

const MAP := preload("res://art/map.svg")
const FACE := preload("res://art/face.svg")
const CREAM := Color("fff2d4")
const INK := Color("382b30")

var cover := TextureRect.new()
var choices := HBoxContainer.new()
var tools := VBoxContainer.new()
var menu := HBoxContainer.new()
var title := Label.new()
var paper_button := Button.new()
var eye_button := Button.new()
var change := Button.new()
var resume := Button.new()
var again := Button.new()

func _ready() -> void:
	cover.texture = preload("res://art/desk.png")
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_TILE
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font = preload("res://art/MazeTC.ttf")
	theme.default_font_size = 28
	var front := VBoxContainer.new()
	front.theme = theme
	front.add_theme_constant_override("separation", 58)
	cover.add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	front.grow_horizontal = Control.GROW_DIRECTION_BOTH
	front.grow_vertical = Control.GROW_DIRECTION_BOTH
	title.text = "紙 箱 逃 亡"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", CREAM)
	title.add_theme_color_override("font_shadow_color", Color("09272b"))
	title.add_theme_constant_override("shadow_offset_y", 6)
	front.add_child(title)
	front.add_child(choices)
	choices.add_theme_constant_override("separation", 54)
	for button: Button in [paper_button, eye_button]:
		choices.add_child(button)
		_style(button, Vector2(245, 240))
		button.add_theme_constant_override("v_separation", 0)
		button.icon = MAP if button == paper_button else FACE
		button.text = "紙面" if button == paper_button else "鼠眼"
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 142)
		button.pressed.connect(start.emit.bind(button == paper_button))
	add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tools.position += Vector2(-16, 18)
	tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tools.add_theme_constant_override("separation", 14)
	var stop := Button.new()
	for button: Button in [change, stop]:
		tools.add_child(button)
		_style(button, Vector2(54, 54))
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_constant_override("icon_max_width", 44)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stop.icon = preload("res://art/pause.svg")
	stop.pressed.connect(pause.emit)
	change.pressed.connect(switch_view.emit)
	menu.theme = theme
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	menu.position.y -= 55
	menu.add_theme_constant_override("separation", 32)
	for button: Button in [resume, again]:
		menu.add_child(button)
		_style(button, Vector2(184, 72))
	resume.text = "繼續"
	resume.pressed.connect(pause.emit)
	again.text = "再玩一次"
	again.pressed.connect(replay.emit)

func _style(button: Button, minimum: Vector2) -> void:
	button.custom_minimum_size = minimum
	var base := StyleBoxFlat.new()
	base.bg_color = CREAM
	base.set_corner_radius_all(10)
	base.shadow_color = Color("0b2025a0")
	base.shadow_size = 5
	base.shadow_offset = Vector2(0, 6)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := base.duplicate() as StyleBoxFlat
		if state == "hover":
			style.bg_color = Color("fffaf0")
		elif state == "pressed":
			style.bg_color = Color("ffce7a")
		elif state == "focus":
			style.draw_center = false
			style.shadow_size = 0
			style.border_color = Color("f7b13c")
			style.set_border_width_all(6)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", INK)

func choose(overhead: bool) -> void:
	cover.show()
	menu.hide()
	tools.hide()
	(paper_button if overhead else eye_button).grab_focus()

func playing(overhead: bool) -> void:
	menu.hide()
	cover.hide()
	tools.show()
	change.icon = FACE if overhead else MAP

func paused() -> void:
	tools.hide()
	menu.show()
	resume.show()
	resume.grab_focus()

func won() -> void:
	tools.hide()
	menu.show()
	resume.hide()
	again.grab_focus()
