extends CanvasLayer

signal start(overhead: bool)
signal switch_view
signal pause
signal replay
signal shuffle
signal home
signal retry
signal customize
signal adventure(mode: MazeChallenge.Mode)
signal help_requested
signal hint_selected(mode: int)

const Guide := preload("res://guide.gd")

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
var progress := Label.new()
var paper_button := Button.new()
var eye_button := Button.new()
var change := Button.new()
var resume := Button.new()
var again := Button.new()
var another := Button.new()
var back := Button.new()
var retry_button := Button.new()
var crumbs := Control.new()
var nose := Button.new()
var arrow := TextureRect.new()
var ring := TextureRect.new()
var hints := HBoxContainer.new()
var options := HBoxContainer.new()
var settings := Button.new()
var bonus := Button.new()
var specials := GridContainer.new()
var return_button := Button.new()
var pause_settings := Button.new()
var _buttons: Array[Button] = []
var _ui_level := -1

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
	front.add_theme_constant_override("separation", 24)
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
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", 29)
	progress.add_theme_color_override("font_color", Color("ffd383"))
	front.add_child(progress)
	front.add_child(levels)
	levels.add_theme_constant_override("separation", 14)
	for tier in MazeLayout.Tier.size():
		var button := Button.new()
		levels.add_child(button)
		_style(button, Vector2(142, 98))
		button.add_theme_font_size_override("font_size", 24)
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
	front.add_child(options)
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	options.add_theme_constant_override("separation", 18)
	options.add_child(bonus)
	_style(bonus, Vector2(258, 68))
	bonus.text = "特別關卡"
	bonus.pressed.connect(show_specials)
	options.add_child(settings)
	_style(settings, Vector2(258, 68))
	settings.text = "主題與畫質"
	settings.pressed.connect(customize.emit)
	front.add_child(specials)
	specials.columns = 2
	specials.add_theme_constant_override("h_separation", 22)
	specials.add_theme_constant_override("v_separation", 22)
	for mode in range(1, MazeChallenge.TITLES.size()):
		var option := Button.new()
		_style(option, Vector2(258, 88))
		option.text = MazeChallenge.TITLES[mode]
		option.pressed.connect(adventure.emit.bind(mode))
		specials.add_child(option)
	front.add_child(return_button)
	_style(return_button, Vector2(192, 64))
	return_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return_button.text = "回封面"
	return_button.pressed.connect(home.emit)
	add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tools.position += Vector2(-16, 18)
	tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tools.add_theme_constant_override("separation", 14)
	var stop := Button.new()
	for button: Button in [change, stop, nose]:
		tools.add_child(button)
		_style(button, Vector2(60, 60))
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_constant_override("icon_max_width", 44)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nose.icon = preload("res://art/hints/nose.svg")
	nose.pressed.connect(help_requested.emit)
	nose.add_child(arrow)
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.size = Vector2(56, 56)
	arrow.position = Vector2(-56, 2)
	arrow.hide()
	nose.add_child(ring)
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.texture = Guide.RING
	ring.size = Vector2(68, 68)
	ring.position = Vector2(-4, -4)
	ring.modulate.a = 0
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
	for button: Button in [resume, again, another, retry_button, back, pause_settings]:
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
	pause_settings.text = "主題與畫質"
	pause_settings.pressed.connect(customize.emit)
	hints.theme = theme
	add_child(hints)
	hints.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.position.y -= 55
	hints.add_theme_constant_override("separation", 14)
	for option in [Guide.Mode.SCENT, Guide.Mode.SECTION, Guide.Mode.FULL, Guide.Mode.OFF, -1]:
		var button := Button.new()
		hints.add_child(button)
		_style(button, Vector2(164, 72))
		button.text = ["關閉", "小鼠嗅覺", "指引一段", "完整解答", "返回"][option]
		button.pressed.connect(hint_selected.emit.bind(option))
	hints.hide()
	add_child(crumbs)
	crumbs.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style(button: Button, minimum: Vector2) -> void:
	button.custom_minimum_size = minimum
	_buttons.append(button)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", INK)

func set_quality(level: int) -> void:
	if _ui_level == level:
		return
	_ui_level = level
	var base := StyleBoxFlat.new()
	base.bg_color = CREAM
	base.set_corner_radius_all(10)
	if level == 0:
		base.border_color = INK
		base.set_border_width_all(2)
	if level == 2:
		base.shadow_color = Color("0b2025a0")
		base.shadow_size = 6
		base.shadow_offset = Vector2(0, 6)
		base.border_color = Color("e9c386")
		base.border_width_bottom = 4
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
		for button in _buttons:
			button.add_theme_stylebox_override(state, style)
	var panel := StyleBoxTexture.new()
	panel.texture = preload("res://art/panel.svg")
	panel.set_texture_margin_all(16)
	panel.set_content_margin_all(0)
	for button in _buttons:
		if level == 1:
			button.add_theme_stylebox_override("normal", panel)
		var paper := button.get_node_or_null("Grain") as TextureRect
		if level == 2 and not paper:
			paper = TextureRect.new()
			paper.name = "Grain"
			paper.texture = preload("res://art/paper.png")
			paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			paper.stretch_mode = TextureRect.STRETCH_TILE
			paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
			paper.modulate.a = 0.12
			button.add_child(paper)
			paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if paper:
			paper.visible = level == 2

func show_specials() -> void:
	title.text = "特別關卡"
	progress.hide()
	levels.hide()
	choices.hide()
	options.hide()
	specials.show()
	return_button.show()
	specials.get_child(0).grab_focus()

func choose(overhead: bool, tier: MazeLayout.Tier, view_only: bool, mode: MazeChallenge.Mode, cleared: int) -> void:
	clear_crumbs()
	cover.show()
	menu.hide()
	tools.hide()
	var names := ["教學", "輕鬆", "標準", "挑戰"]
	for i in MazeLayout.Tier.size():
		var grid := MazeLayout.dimensions(i, cleared)
		levels.get_child(i).text = "%s\n%d × %d" % [names[i], grid.x, grid.y]
	title.text = "紙 箱 逃 亡"
	progress.show()
	progress.text = "第 %d 關" % (cleared + 1)
	if mode != MazeChallenge.Mode.NONE:
		title.text = MazeChallenge.TITLES[mode]
		progress.hide()
	elif view_only:
		title.text = names[tier]
		if tier == MazeLayout.Tier.TUTORIAL:
			progress.hide()
		else:
			var grid := MazeLayout.dimensions(tier, cleared)
			progress.text = "第 %d 關　%d × %d" % [cleared + 1, grid.x, grid.y]
	specials.hide()
	return_button.visible = view_only
	levels.visible = not view_only
	options.visible = not view_only
	choices.show()
	var selected := levels.get_child(tier) as Button
	selected.button_pressed = true
	if view_only:
		(paper_button if overhead else eye_button).grab_focus()
	else:
		selected.grab_focus()

func tier() -> MazeLayout.Tier:
	return difficulties.get_pressed_button().get_index() as MazeLayout.Tier

func failed() -> void:
	title.text = "未能出題"
	progress.hide()
	return_button.hide()
	specials.hide()
	cover.show()
	levels.hide()
	options.hide()
	pause_settings.hide()
	choices.hide()
	tools.hide()
	menu.show()
	resume.hide()
	again.hide()
	another.hide()
	retry_button.show()
	retry_button.grab_focus()

func playing(overhead: bool) -> void:
	hints.hide()
	menu.hide()
	cover.hide()
	tools.show()
	change.icon = FACE if overhead else MAP

func actions(paused: bool, generated: bool) -> void:
	tools.hide()
	menu.show()
	resume.visible = paused
	pause_settings.visible = paused
	again.show()
	again.text = "重新開始" if paused else ("下一關" if generated else "再玩一次")
	another.visible = generated and paused
	retry_button.hide()
	(resume if paused else again).grab_focus()

func show_hints(mode: Guide.Mode) -> void:
	tools.hide()
	hints.show()
	hints.get_child(maxi(0, mode - 1)).grab_focus()

func show_direction(active: bool, turn: Guide.Turn) -> void:
	nose.self_modulate = Color("ffd163") if active else Color.WHITE
	arrow.visible = turn != Guide.Turn.NONE
	if arrow.visible:
		arrow.texture = preload("res://art/hints/back.svg") if turn == Guide.Turn.BACK else preload("res://art/hints/turn.svg")
		arrow.flip_h = turn == Guide.Turn.RIGHT

func flash_ring() -> void:
	ring.modulate.a = 1
	ring.create_tween().tween_property(ring, "modulate:a", 0.0, 0.65)

func clear_crumbs() -> void:
	for crumb in crumbs.get_children():
		crumb.free()

func scatter(center: Vector2) -> void:
	var count: int = [0, 4, 12][_ui_level]
	for i in count:
		var crumb := ColorRect.new()
		crumb.color = Color("ef992c") if i % 3 else Color("813b1e")
		crumb.size = Vector2(9, 6) * (0.6 + i % 4 * 0.2)
		crumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crumb.position = center
		crumbs.add_child(crumb)
		var shift := Vector2.from_angle(TAU * i / count) * (54 + 14 * (i % 5))
		var tween := crumb.create_tween().set_parallel()
		tween.tween_property(crumb, "position:x", center.x + shift.x, 0.55)
		tween.tween_property(crumb, "position:y", center.y + shift.y - 65, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(crumb, "position:y", center.y + 125, 0.4).set_delay(0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(crumb, "rotation", 7.0 + i, 0.6)
		tween.tween_property(crumb, "modulate:a", 0.0, 0.22).set_delay(0.38)
		tween.chain().tween_callback(crumb.queue_free)
