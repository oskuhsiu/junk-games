extends Control

signal play_requested
signal resume_requested
signal replay_requested
signal pause_requested
signal center_requested
signal jump_requested
signal drive_changed(value: float)

const INK := Color("12383e")
const PAPER := Color("fff1d6")
const SIGNAL := Color("ef5836")
const GOLD := Color("ffcc68")
const BODY_FONT := preload("res://art/type/Barlow-SemiBold.ttf")
const DISPLAY_FONT := preload("res://art/type/BarlowCondensed-BlackItalic.ttf")

var _state := "title"
var _checkpoint := 0
var _total: int
var _section := "DEPARTURE"
var _ui_scale := 1.0
var _surface: Control
var _card: Panel
var _eyebrow: Label
var _heading: Label
var _description: Label
var _instruction: Label
var _action: Button
var _progress: Panel
var _progress_number: Label
var _progress_title: Label
var _pause: Button
var _center: Button
var _feedback: Label
var _flash_left := 0.0
var _jump_rect := Rect2()
var _drive_rect := Rect2()
var _jump_touches: Dictionary = {}
var _drive_touch := -2
var _drive_value := 0.0
var _mouse_jump := false
var _mouse_drive := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface = Control.new()
	_surface.name = "FlightHUD"
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)
	_card = Panel.new()
	_card.name = "FlightCard"
	_card.add_theme_stylebox_override("panel", _panel_style(INK, PAPER, 2))
	_card.draw.connect(func() -> void:
		_card.draw_line(Vector2(28, 270), Vector2(368, 270), Color(PAPER, 0.35), 1.0)
		_card.draw_line(Vector2(28, 486), Vector2(368, 486), Color(PAPER, 0.35), 1.0)
	)
	_surface.add_child(_card)
	_eyebrow = _label(_card, "CardEyebrow", 16, GOLD)
	_heading = _label(_card, "CardTitle", 80, PAPER, true)
	_description = _label(_card, "CardDescription", 22, PAPER)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instruction = _label(_card, "CardControls", 18, PAPER)
	_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_action = _button(_card, "PrimaryAction", "PLAY", SIGNAL)
	_action.pressed.connect(_activate)
	_progress = Panel.new()
	_progress.name = "RouteProgress"
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("panel", _panel_style(Color(INK, 0.94), Color(PAPER, 0.5), 1))
	_surface.add_child(_progress)
	_progress_number = _label(_progress, "CheckpointNumber", 34, GOLD, true)
	_progress_title = _label(_progress, "SectionTitle", 20, PAPER)
	_progress_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_pause = _button(_surface, "PauseButton", "Ⅱ", INK)
	_pause.pressed.connect(func() -> void: pause_requested.emit())
	_center = _button(_surface, "CenterButton", "CENTER", INK)
	_center.add_theme_font_size_override("font_size", 15)
	_center.pressed.connect(func() -> void: center_requested.emit())
	_feedback = _label(_surface, "Feedback", 22, INK)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.add_theme_stylebox_override("normal", _panel_style(GOLD, GOLD, 0))
	_feedback.visible = false
	resized.connect(_layout_screen)

func _label(parent: Control, node_name: String, font_size: int, color: Color, display := false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.add_theme_font_override("font", DISPLAY_FONT if display else BODY_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Control, node_name: String, text: String, color: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.add_theme_font_override("font", BODY_FONT)
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_stylebox_override("normal", _panel_style(color, Color(PAPER, 0.65), 1))
	button.add_theme_stylebox_override("hover", _panel_style(color.lightened(0.1), PAPER, 2))
	button.add_theme_stylebox_override("pressed", _panel_style(GOLD, PAPER, 2))
	button.add_theme_stylebox_override("focus", _panel_style(Color(0, 0, 0, 0), GOLD, 3))
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _panel_style(fill: Color, border: Color, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(3)
	return style

func show_title(checkpoint: int, total: int, title: String) -> void:
	_checkpoint = checkpoint
	_total = total
	_section = title
	_state = "title"
	clear_touches()
	if not is_node_ready():
		return
	_eyebrow.text = "COASTAL AIR MAIL"
	_heading.text = "PLANE\nJUMP"
	_description.text = "Carry the mail across %d skyway posts to the lighthouse." % total
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		_instruction.text = "Turn iPad to look.\nRight pad: forward / back.\nLeft pad: jump."
	else:
		_instruction.text = "W / S  move    A / D or ← / →  turn\nSPACE  jump    Drag mouse  look\nR  center view"
	if checkpoint > 0:
		_description.text = "MAIL POST %02d / %02d\n%s" % [checkpoint + 1, total, title]
	_action.text = "CONTINUE  →" if checkpoint > 0 else "PLAY  →"
	_apply_state()

func show_run(checkpoint: int, total: int, title: String) -> void:
	if _state != "run":
		clear_touches()
	_checkpoint = checkpoint
	_total = total
	_section = title
	_state = "run"
	if is_node_ready():
		_apply_state()

func show_pause() -> void:
	_state = "pause"
	clear_touches()
	if not is_node_ready():
		return
	_eyebrow.text = "COASTAL AIR MAIL"
	_heading.text = "ROUTE\nPAUSED"
	_description.text = "Your last mail post is saved."
	_instruction.text = "%02d / %02d  %s" % [_checkpoint + 1, _total, _section]
	_action.text = "CONTINUE  →"
	_apply_state()

func show_finish(total: int) -> void:
	_state = "finish"
	_total = total
	clear_touches()
	if not is_node_ready():
		return
	_eyebrow.text = "COASTAL AIR MAIL"
	_heading.text = "MAIL\nDELIVERED."
	_description.text = "Every wing crossed.\nThe outpost has its mail."
	_instruction.text = "%02d / %02d  MAIL POSTS" % [total, total]
	_action.text = "FLY AGAIN  →"
	_apply_state()

func flash(message: String) -> void:
	if not is_node_ready():
		return
	_feedback.text = message
	_flash_left = 2.8
	_feedback.visible = true
	_layout_screen()

func clear_touches() -> void:
	_jump_touches.clear()
	_drive_touch = -2
	_mouse_jump = false
	_mouse_drive = false
	_set_drive(0.0)
	queue_redraw()

func _activate() -> void:
	match _state:
		"title": play_requested.emit()
		"pause": resume_requested.emit()
		"finish": replay_requested.emit()

func _apply_state() -> void:
	_card.visible = _state != "run"
	_progress.visible = _state == "run"
	_pause.visible = _state == "run"
	_center.visible = _state == "run"
	_progress_number.text = "%02d / %02d" % [_checkpoint + 1, _total]
	_progress_title.text = _section.to_upper()
	if _state != "run":
		_feedback.visible = false
	_layout_screen()

func _layout_screen() -> void:
	if _surface == null:
		return
	_ui_scale = minf(1.0, minf(size.x / 840.0, size.y / 690.0))
	_surface.scale = Vector2.ONE * _ui_scale
	var canvas := size / _ui_scale
	_surface.size = canvas
	var inset := 28.0
	_card.position = Vector2(inset + 10.0, (canvas.y - 590.0) * 0.5)
	_card.size = Vector2(396, 590)
	_eyebrow.position = Vector2(28, 24)
	_eyebrow.size = Vector2(340, 26)
	_heading.position = Vector2(26, 62)
	_heading.size = Vector2(346, 192)
	_heading.add_theme_font_size_override("font_size", 80 if _state == "title" else 68)
	_description.position = Vector2(28, 288)
	_description.size = Vector2(340, 92)
	_instruction.position = Vector2(28, 394)
	_instruction.size = Vector2(340, 86)
	_action.position = Vector2(28, 500)
	_action.size = Vector2(340, maxf(62.0, 44.0 / _ui_scale))
	_progress.position = Vector2(inset, inset)
	var title_width := maxf(200.0, ceilf(BODY_FONT.get_string_size(_progress_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) + 2.0)
	_progress.size = Vector2(title_width + 36.0, 84)
	_progress_number.position = Vector2(18, 6)
	_progress_number.size = Vector2(130, 38)
	_progress_title.position = Vector2(18, 47)
	_progress_title.size = Vector2(title_width, 28)
	_pause.position = Vector2(canvas.x - inset - 62, inset)
	_pause.size = Vector2(62, 62)
	_center.position = Vector2(canvas.x - inset - 162, inset)
	_center.size = Vector2(90, 62)
	_feedback.position = Vector2((canvas.x - 400) * 0.5, 128)
	_feedback.size = Vector2(400, 46)
	_jump_rect = Rect2(Vector2(inset, canvas.y - inset - 132), Vector2(132, 132))
	_drive_rect = Rect2(Vector2(canvas.x - inset - 114, canvas.y - inset - 220), Vector2(114, 220))
	queue_redraw()

func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_feedback.visible = false

func _draw() -> void:
	if _state != "run":
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _ui_scale)
	var jump_active := not _jump_touches.is_empty() or _mouse_jump
	draw_style_box(_panel_style(Color(GOLD if jump_active else INK, 0.9), Color(PAPER, 0.7), 2), _jump_rect)
	var jump_color := INK if jump_active else PAPER
	var jump_center := _jump_rect.get_center()
	draw_polyline(PackedVector2Array([jump_center + Vector2(-24, -8), jump_center + Vector2(0, -32), jump_center + Vector2(24, -8)]), jump_color, 4, true)
	draw_line(jump_center + Vector2(0, -30), jump_center + Vector2(0, 9), jump_color, 4, true)
	draw_line(jump_center + Vector2(-27, 16), jump_center + Vector2(27, 16), jump_color, 3, true)
	draw_string(BODY_FONT, _jump_rect.position + Vector2(37, 111), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, jump_color)
	var top := Rect2(_drive_rect.position, Vector2(_drive_rect.size.x, _drive_rect.size.y * 0.5))
	var bottom := Rect2(_drive_rect.position + Vector2(0, 110), Vector2(114, 110))
	for direction in [1.0, -1.0]:
		var area: Rect2 = top if direction > 0 else bottom
		var active: bool = _drive_value == direction
		var color := INK if active else PAPER
		draw_style_box(_panel_style(Color(GOLD if active else INK, 0.9), Color(PAPER, 0.7), 2), area)
		var center := area.get_center() + Vector2(0, -8)
		var y := -1.0 if direction > 0 else 1.0
		draw_polyline(PackedVector2Array([center + Vector2(-19, -y * 7), center + Vector2(0, y * 13), center + Vector2(19, -y * 7)]), color, 4, true)
		var word := "FWD" if direction > 0 else "BACK"
		draw_string(BODY_FONT, area.position + Vector2(35 if direction > 0 else 30, 89), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, color)

func _input(event: InputEvent) -> void:
	if _state != "run":
		return
	if event is InputEventScreenTouch:
		var point: Vector2 = event.position / _ui_scale
		if not event.pressed or event.canceled:
			if _jump_touches.has(event.index) or event.index == _drive_touch:
				get_viewport().set_input_as_handled()
			_jump_touches.erase(event.index)
			if event.index == _drive_touch:
				_drive_touch = -2
				_set_drive(0.0)
		elif _jump_rect.has_point(point):
			_jump_touches[event.index] = true
			jump_requested.emit()
			get_viewport().set_input_as_handled()
		elif _drive_rect.has_point(point) and _drive_touch == -2:
			_drive_touch = event.index
			_set_drive(1.0 if point.y < _drive_rect.get_center().y else -1.0)
			get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _drive_touch:
			_update_drive_position(event.position / _ui_scale)
			get_viewport().set_input_as_handled()
		elif _jump_touches.has(event.index):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		var point: Vector2 = event.position / _ui_scale
		if _jump_rect.has_point(point) or _drive_rect.has_point(point) or not _jump_touches.is_empty() or _drive_touch != -2:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = event.position / _ui_scale
		if not event.pressed:
			if _mouse_jump or _mouse_drive:
				get_viewport().set_input_as_handled()
			_mouse_jump = false
			if _mouse_drive:
				_mouse_drive = false
				_set_drive(0.0)
		elif _jump_rect.has_point(point):
			_mouse_jump = true
			jump_requested.emit()
			get_viewport().set_input_as_handled()
		elif _drive_rect.has_point(point) and _drive_touch == -2:
			_mouse_drive = true
			_update_drive_position(point)
			get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventMouseMotion and _mouse_drive:
		_update_drive_position(event.position / _ui_scale)
		get_viewport().set_input_as_handled()

func _update_drive_position(point: Vector2) -> void:
	_set_drive((1.0 if point.y < _drive_rect.get_center().y else -1.0) if _drive_rect.has_point(point) else 0.0)

func _set_drive(value: float) -> void:
	if _drive_value == value:
		return
	_drive_value = value
	drive_changed.emit(value)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_touches()
