extends CanvasLayer

signal start(overhead: bool)
signal switch_view
signal pause
signal replay
signal shuffle
signal home
signal retry

const MAP := preload("res://art/map.svg")
const FACE := preload("res://art/face.svg")
const CREAM := Color("fff2d4")
const INK := Color("382b30")

var cover := TextureRect.new()
var levels := HBoxContainer.new()
var difficulties := ButtonGroup.new()
var choices := HBoxContainer.new()
var tools := VBoxContainer.new()
var menu := HBoxContainer.new()
var title := Label.new()
var paper_button := Button.new()
var eye_button := Button.new()
var change := Button.new()
var resume := Button.new()
var again := Button.new()
var another := Button.new()
var back := Button.new()
var retry_button := Button.new()
var crumbs := Control.new()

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
	front.add_theme_constant_override("separation", 34)
	cover.add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	front.grow_horizontal = Control.GROW_DIRECTION_BOTH
	front.grow_vertical = Control.GROW_DIRECTION_BOTH
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", CREAM)
	title.add_theme_color_override("font_shadow_color", Color("09272b"))
	title.add_theme_constant_override("shadow_offset_y", 6)
	front.add_child(title)
	front.add_child(levels)
	levels.add_theme_constant_override("separation", 14)
	for tier in MazeLayout.Tier.size():
		var button := Button.new()
		levels.add_child(button)
		_style(button, Vector2(134, 64))
		button.text = ["教學", "輕鬆", "標準", "挑戰"][tier]
		button.toggle_mode = true
		button.button_group = difficulties
		button.pressed.connect(paper_button.grab_focus)
	front.add_child(choices)
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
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
	paper_button.focus_neighbor_right = paper_button.get_path_to(eye_button)
	eye_button.focus_neighbor_left = eye_button.get_path_to(paper_button)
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
	menu.add_theme_constant_override("separation", 18)
	for button: Button in [resume, again, another, retry_button, back]:
		menu.add_child(button)
		_style(button, Vector2(184, 72))
	resume.text = "繼續"
	resume.pressed.connect(pause.emit)
	again.text = "再玩一次"
	again.pressed.connect(replay.emit)
	another.text = "換一張"
	another.pressed.connect(shuffle.emit)
	retry_button.text = "重新出題"
	retry_button.pressed.connect(retry.emit)
	back.text = "回封面"
	back.pressed.connect(home.emit)
	add_child(crumbs)
	crumbs.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style(button: Button, minimum: Vector2) -> void:
	button.custom_minimum_size = minimum
	var base := StyleBoxFlat.new()
	base.bg_color = CREAM
	base.set_corner_radius_all(10)
	base.shadow_color = Color("0b2025a0")
	base.shadow_size = 5
	base.shadow_offset = Vector2(0, 6)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := base.duplicate() as StyleBoxFlat
		if state == "hover":
			style.bg_color = Color("fffaf0")
		elif state in ["pressed", "hover_pressed"]:
			style.bg_color = Color("f9af46")
		elif state == "focus":
			style.draw_center = false
			style.shadow_size = 0
			style.border_color = Color("ed7f2e")
			style.set_border_width_all(6)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", INK)

func choose(overhead: bool, tier: MazeLayout.Tier, repeating: bool) -> void:
	clear_crumbs()
	cover.show()
	menu.hide()
	tools.hide()
	title.text = "再玩一次" if repeating else "紙 箱 逃 亡"
	levels.visible = not repeating
	choices.show()
	var selected := levels.get_child(tier) as Button
	selected.button_pressed = true
	if repeating:
		(paper_button if overhead else eye_button).grab_focus()
	else:
		selected.grab_focus()

func tier() -> MazeLayout.Tier:
	return difficulties.get_pressed_button().get_index() as MazeLayout.Tier

func failed() -> void:
	title.text = "未能出題"
	cover.show()
	levels.hide()
	choices.hide()
	tools.hide()
	menu.show()
	resume.hide()
	again.hide()
	another.hide()
	retry_button.show()
	retry_button.grab_focus()

func playing(overhead: bool) -> void:
	menu.hide()
	cover.hide()
	tools.show()
	change.icon = FACE if overhead else MAP

func actions(paused: bool, generated: bool) -> void:
	tools.hide()
	menu.show()
	resume.visible = paused
	again.show()
	another.visible = generated
	retry_button.hide()
	(resume if paused else again).grab_focus()

func clear_crumbs() -> void:
	for crumb in crumbs.get_children():
		crumb.free()

func scatter(center: Vector2) -> void:
	for i in 12:
		var crumb := ColorRect.new()
		crumb.color = Color("ef992c") if i % 3 else Color("813b1e")
		crumb.size = Vector2(9, 6) * (0.6 + i % 4 * 0.2)
		crumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crumb.position = center
		crumbs.add_child(crumb)
		var shift := Vector2.from_angle(TAU * i / 12) * (54 + 14 * (i % 5))
		var tween := crumb.create_tween().set_parallel()
		tween.tween_property(crumb, "position:x", center.x + shift.x, 0.55)
		tween.tween_property(crumb, "position:y", center.y + shift.y - 65, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(crumb, "position:y", center.y + 125, 0.4).set_delay(0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(crumb, "rotation", 7.0 + i, 0.6)
		tween.tween_property(crumb, "modulate:a", 0.0, 0.22).set_delay(0.38)
		tween.chain().tween_callback(crumb.queue_free)
