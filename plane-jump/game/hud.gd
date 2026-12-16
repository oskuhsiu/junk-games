extends Control

signal play_requested
signal resume_requested
signal replay_requested
signal pause_requested
signal center_requested
signal jump_requested
signal drive_changed(value: float)
signal route_requested(route: StringName)

const INK := Color("12383e")
const PAPER := Color("fff1d6")
const SIGNAL := Color("ef5836")
const GOLD := Color("ffcc68")
const TEAL := Color("2e6b71")
const BODY_FONT := preload("res://art/type/Barlow-SemiBold.ttf")
const DISPLAY_FONT := preload("res://art/type/BarlowCondensed-BlackItalic.ttf")
const MagmaRoute := preload("res://magma_route.gd")
const FALL_VEIL := preload("res://fx/fall_veil.gdshader")

const JUMP_ZONE_RATIO := 0.30
const BASE_PEDAL_SIZE := Vector2(118.0, 156.0)
const PEDAL_HIT_MARGIN := 36.0
const REVERSE_PULL_RATIO := 0.25
const CONTROLS_SAVE_PATH := "user://airmail_controls.cfg"
const PEDAL_FIELDS := {
	&"pedal_height": {"label": "Pedal height", "default": 48, "min": 32, "max": 72, "step": 2},
	&"pedal_size": {"label": "Pedal size", "default": 100, "min": 75, "max": 135, "step": 5},
	&"pedal_opacity": {"label": "Pedal opacity", "default": 75, "min": 35, "max": 100, "step": 5},
}
const PEDAL_ORDER: Array[StringName] = [&"pedal_height", &"pedal_size", &"pedal_opacity"]

var _state := "title"
var _magma := false
var _ink := INK
var _paper := PAPER
var _signal := SIGNAL
var _gold := GOLD
var _teal := TEAL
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
var _settings_button: Button
var _sky_button: Button
var _magma_button: Button
var _settings_group: Control
var _setting_value_labels: Dictionary = {}
var _defaults_button: Button
var _done_button: Button
var _settings_open := false
var _pedal_prefs: Dictionary = {
	&"pedal_height": 48,
	&"pedal_size": 100,
	&"pedal_opacity": 75,
}
var _progress: Panel
var _progress_number: Label
var _progress_title: Label
var _pause: Button
var _center: Button
var _feedback: Label
var _flash_left := 0.0
var _jump_zone_rect := Rect2()
var _jump_rect := Rect2()
var _drive_rect := Rect2()
var _drive_hit_rect := Rect2()
var _jump_touches: Dictionary = {}
var _jump_last_point := Vector2.ZERO
var _jump_flash := 0.0
var _drive_touch := -2
var _drive_value := 0.0
var _drive_origin_y := 0.0
var _drive_current_y := 0.0
var _mouse_jump := false
var _mouse_drive := false
var _fall_veil := ColorRect.new()
var _fall_lines := Control.new()
var _fall_material := ShaderMaterial.new()
var _fall_speed := 0.0
var _fall_time := 0.0
var _mist := 0.0
var _revealing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_controls()
	_fall_material.shader = FALL_VEIL
	FALL_VEIL.get_shader_uniform_list()
	_fall_veil.material = _fall_material
	_fall_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fall_veil.hide()
	add_child(_fall_veil)
	_fall_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fall_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fall_lines.draw.connect(_draw_fall_lines)
	add_child(_fall_lines)
	_fall_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface = Control.new()
	_surface.name = "FlightHUD"
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)
	_card = Panel.new()
	_card.name = "FlightCard"
	_card.add_theme_stylebox_override("panel", _panel_style(_ink, _paper, 2))
	_card.draw.connect(_draw_flight_card)
	_surface.add_child(_card)
	_eyebrow = _label(_card, "CardEyebrow", 16, _gold)
	_heading = _label(_card, "CardTitle", 80, _paper, true)
	_description = _label(_card, "CardDescription", 22, _paper)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instruction = _label(_card, "CardControls", 18, _paper)
	_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_button = _button(_card, "SettingsButton", "SETTINGS", _teal)
	_settings_button.add_theme_font_size_override("font_size", 21)
	_settings_button.pressed.connect(_open_settings)
	_action = _button(_card, "PrimaryAction", "PLAY", _signal)
	_action.pressed.connect(_activate)
	var selectors := ButtonGroup.new()
	_sky_button = _button(_card, "SkyRoute", "SKYWAY", _teal)
	_magma_button = _button(_card, "MagmaRoute", "MAGMA", _teal)
	for button in [_sky_button, _magma_button]:
		button.toggle_mode = true
		button.button_group = selectors
		button.add_theme_font_size_override("font_size", 20)
	_sky_button.pressed.connect(func() -> void: route_requested.emit(&"sky"))
	_magma_button.pressed.connect(func() -> void: route_requested.emit(&"magma"))
	_sky_button.set_pressed_no_signal(true)
	_build_settings_panel()
	_progress = Panel.new()
	_progress.name = "RouteProgress"
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("panel", _panel_style(Color(_ink, 0.94), Color(_paper, 0.5), 1))
	_progress.draw.connect(_draw_route_progress)
	_surface.add_child(_progress)
	_progress_number = _label(_progress, "CheckpointNumber", 34, _gold, true)
	_progress_title = _label(_progress, "SectionTitle", 20, _paper)
	_progress_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_pause = _button(_surface, "PauseButton", "Ⅱ", _ink)
	_pause.pressed.connect(func() -> void: pause_requested.emit())
	_center = _button(_surface, "CenterButton", "CENTER", _ink)
	_center.add_theme_font_size_override("font_size", 15)
	_center.pressed.connect(func() -> void: center_requested.emit())
	_feedback = _label(_surface, "Feedback", 22, _ink)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.add_theme_stylebox_override("normal", _panel_style(_gold, _gold, 0))
	_feedback.visible = false
	resized.connect(_layout_screen)

func _build_settings_panel() -> void:
	_settings_group = Control.new()
	_settings_group.name = "SettingsGroup"
	_settings_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_group.visible = false
	_card.add_child(_settings_group)
	var row_y := 284.0
	for key: StringName in PEDAL_ORDER:
		var field: Dictionary = PEDAL_FIELDS[key]
		var caption := _label(_settings_group, String(field["label"]), 20, _paper)
		caption.position = Vector2(28, row_y + 8)
		caption.size = Vector2(158, 32)
		var dec := _button(_settings_group, String(key) + "_decrease", "−", _teal)
		dec.position = Vector2(190, row_y)
		dec.size = Vector2(46, 46)
		dec.pressed.connect(_adjust_pedal_pref.bind(key, -1))
		var val := _label(_settings_group, String(key) + "_value", 21, _gold)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.position = Vector2(238, row_y + 8)
		val.size = Vector2(82, 32)
		_setting_value_labels[key] = val
		var inc := _button(_settings_group, String(key) + "_increase", "+", _teal)
		inc.position = Vector2(322, row_y)
		inc.size = Vector2(46, 46)
		inc.pressed.connect(_adjust_pedal_pref.bind(key, 1))
		row_y += 56.0
	var hint := _label(_settings_group, "SettingsHint", 15, Color(_paper, 0.82))
	hint.text = "Live preview on right  ·  Hold: FWD, pull down: BACK"
	hint.position = Vector2(28, 454)
	hint.size = Vector2(340, 24)
	_defaults_button = _button(_settings_group, "DefaultsButton", "DEFAULTS", _teal)
	_defaults_button.add_theme_font_size_override("font_size", 21)
	_defaults_button.pressed.connect(_reset_pedal_prefs)
	_done_button = _button(_settings_group, "DoneButton", "DONE  →", _signal)
	_done_button.add_theme_font_size_override("font_size", 23)
	_done_button.pressed.connect(_close_settings)
	_refresh_settings_labels()

func _load_controls() -> void:
	for key: StringName in PEDAL_ORDER:
		_pedal_prefs[key] = int(PEDAL_FIELDS[key]["default"])
	var file := ConfigFile.new()
	if file.load(CONTROLS_SAVE_PATH) != OK:
		return
	for key: StringName in PEDAL_ORDER:
		var field: Dictionary = PEDAL_FIELDS[key]
		var saved: Variant = file.get_value("controls", String(key), field["default"])
		if saved is int:
			_pedal_prefs[key] = clampi(saved, int(field["min"]), int(field["max"]))

func _save_controls() -> void:
	var file := ConfigFile.new()
	for key: StringName in PEDAL_ORDER:
		file.set_value("controls", String(key), int(_pedal_prefs[key]))
	file.save(CONTROLS_SAVE_PATH)

func _adjust_pedal_pref(key: StringName, direction: int) -> void:
	var field: Dictionary = PEDAL_FIELDS[key]
	var step := int(field["step"])
	_pedal_prefs[key] = clampi(int(_pedal_prefs[key]) + direction * step, int(field["min"]), int(field["max"]))
	_save_controls()
	_refresh_settings_labels()
	_layout_screen()

func _reset_pedal_prefs() -> void:
	for key: StringName in PEDAL_ORDER:
		_pedal_prefs[key] = int(PEDAL_FIELDS[key]["default"])
	_save_controls()
	_refresh_settings_labels()
	_layout_screen()

func _refresh_settings_labels() -> void:
	for key: StringName in PEDAL_ORDER:
		if _setting_value_labels.has(key):
			(_setting_value_labels[key] as Label).text = "%d%%" % int(_pedal_prefs[key])

func _open_settings() -> void:
	_settings_open = true
	clear_touches()
	_sync_card_header()
	_apply_state()

func _close_settings() -> void:
	_settings_open = false
	clear_touches()
	_sync_card_header()
	_apply_state()

func _sync_card_header() -> void:
	if _settings_open:
		_eyebrow.text = "FLIGHT CONTROLS"
		_heading.text = "PEDAL\nSETUP"
	elif _state == "title":
		_eyebrow.text = MagmaRoute.ZONES[_checkpoint / 8].to_upper() if _magma else "COASTAL AIR MAIL"
		_heading.text = "MAGMA\nCALDERA" if _magma else "PLANE\nJUMP"
	elif _state == "pause":
		_eyebrow.text = MagmaRoute.ZONES[_checkpoint / 8].to_upper() if _magma else "COASTAL AIR MAIL"
		_heading.text = "ROUTE\nPAUSED"
	elif _state == "finish":
		_eyebrow.text = "CALDERA OBSERVATORY" if _magma else "COASTAL AIR MAIL"
		_heading.text = "BEACON\nLIT." if _magma else "MAIL\nDELIVERED."

func set_route(route: StringName) -> void:
	_magma = route == &"magma"
	_ink = Color("211a23") if _magma else INK
	_paper = Color("fbebdc") if _magma else PAPER
	_signal = Color("c64125") if _magma else SIGNAL
	_gold = Color("ffb655") if _magma else GOLD
	_teal = Color("514251") if _magma else TEAL
	_sky_button.set_pressed_no_signal(not _magma)
	_magma_button.set_pressed_no_signal(_magma)
	_card.add_theme_stylebox_override("panel", _panel_style(_ink, Color(_paper, 0.75), 2))
	_progress.add_theme_stylebox_override("panel", _panel_style(Color(_ink, 0.94), Color(_paper, 0.5), 1))
	for label in [_heading, _description, _instruction, _progress_title]:
		label.add_theme_color_override("font_color", _paper)
	_eyebrow.add_theme_color_override("font_color", _gold)
	_progress_number.add_theme_color_override("font_color", _gold)
	_feedback.add_theme_color_override("font_color", _ink)
	_feedback.add_theme_stylebox_override("normal", _panel_style(_gold, _gold, 0))
	for button in [_sky_button, _magma_button, _settings_button, _defaults_button]:
		_style_button(button, _teal)
	for button in [_action, _done_button]:
		_style_button(button, _signal)
	for button in [_center, _pause]:
		_style_button(button, _ink)
	_fall_material.set_shader_parameter(&"magma", _magma)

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
	_style_button(button, color)
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _style_button(button: Button, color: Color) -> void:
	button.add_theme_color_override("font_color", _paper)
	button.add_theme_color_override("font_hover_color", _paper)
	button.add_theme_color_override("font_pressed_color", _ink)
	button.add_theme_stylebox_override("normal", _panel_style(color, Color(_paper, 0.65), 1))
	button.add_theme_stylebox_override("hover", _panel_style(color.lightened(0.1), _paper, 2))
	button.add_theme_stylebox_override("pressed", _panel_style(_gold, _paper, 2))
	button.add_theme_stylebox_override("focus", _panel_style(Color(0, 0, 0, 0), _gold, 3))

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
	_settings_open = false
	clear_touches()
	if not is_node_ready():
		return
	_sync_card_header()
	_instruction.text = "Turn or drag to look.\nRight pedal to move, left side to jump."
	if _magma:
		_description.text = "MAGMA POST %02d / %02d\n%s" % [checkpoint + 1, total, title]
	elif checkpoint > 0:
		_description.text = "MAIL POST %02d / %02d\n%s" % [checkpoint + 1, total, title]
	else:
		_description.text = "Carry the mail across %d skyway posts to the lighthouse." % total
	_action.text = "CONTINUE  →" if checkpoint > 0 else "PLAY  →"
	_apply_state()

func show_run(checkpoint: int, total: int, title: String) -> void:
	if _state != "run":
		clear_touches()
	_checkpoint = checkpoint
	_total = total
	_section = title
	_state = "run"
	_settings_open = false
	if is_node_ready():
		_apply_state()

func show_pause() -> void:
	_state = "pause"
	_settings_open = false
	clear_touches()
	if not is_node_ready():
		return
	_sync_card_header()
	var post_type := "MAGMA POST" if _magma else "MAIL POST"
	_description.text = "%s %02d / %02d\n%s" % [post_type, _checkpoint + 1, _total, _section]
	_instruction.text = ""
	_action.text = "CONTINUE  →"
	_apply_state()

func show_finish(total: int) -> void:
	_state = "finish"
	_total = total
	_settings_open = false
	clear_touches()
	if not is_node_ready():
		return
	_sync_card_header()
	_description.text = "Obsidian Beacon" if _magma else "Every wing crossed.\nThe outpost has its mail."
	_instruction.text = "%02d / %02d  %s" % [total, total, "MAGMA POSTS" if _magma else "MAIL POSTS"]
	_action.text = "RUN AGAIN  →" if _magma else "FLY AGAIN  →"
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
	_drive_origin_y = 0.0
	_drive_current_y = 0.0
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
	var show_settings := _card.visible and _settings_open
	_settings_group.visible = show_settings
	_description.visible = not show_settings
	_instruction.visible = not show_settings
	_action.visible = not show_settings
	_sky_button.visible = _card.visible and not show_settings
	_magma_button.visible = _sky_button.visible
	_settings_button.visible = not show_settings and (_state == "title" or _state == "pause")
	_progress.visible = _state == "run"
	_pause.visible = _state == "run"
	_center.visible = _state == "run"
	_progress_number.text = "%02d / %02d" % [_checkpoint + 1, _total]
	_progress_title.text = _section.to_upper()
	if _state != "run":
		_feedback.visible = false
	_refresh_fall()
	_refresh_settings_labels()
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
	_heading.add_theme_font_size_override("font_size", 80 if (_state == "title" and not _settings_open) else 68)
	_description.position = Vector2(28, 288)
	_description.size = Vector2(340, 68)
	_instruction.position = Vector2(28, 362)
	_instruction.size = Vector2(340, 54)
	_sky_button.position = Vector2(28, 430)
	_magma_button.position = Vector2(202, 430)
	_sky_button.size = Vector2(166, 45)
	_magma_button.size = _sky_button.size
	var btn_h := maxf(62.0, 44.0 / _ui_scale)
	if _state == "title" or _state == "pause":
		_settings_button.position = Vector2(28, 500)
		_settings_button.size = Vector2(134, btn_h)
		_action.position = Vector2(172, 500)
		_action.size = Vector2(196, btn_h)
	else:
		_action.position = Vector2(28, 500)
		_action.size = Vector2(340, btn_h)
	_defaults_button.position = Vector2(28, 500)
	_defaults_button.size = Vector2(158, btn_h)
	_done_button.position = Vector2(198, 500)
	_done_button.size = Vector2(170, btn_h)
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
	var jump_zone_w := canvas.x * JUMP_ZONE_RATIO
	_jump_zone_rect = Rect2(0.0, 0.0, jump_zone_w, canvas.y)
	var pedal_scale := float(_pedal_prefs[&"pedal_size"]) / 100.0
	var pedal_size := BASE_PEDAL_SIZE * pedal_scale
	var min_cy := inset + 74.0 + pedal_size.y * 0.5
	var max_cy := maxf(min_cy, canvas.y - inset - pedal_size.y * 0.5)
	var pedal_cy := clampf(canvas.y * float(_pedal_prefs[&"pedal_height"]) / 100.0, min_cy, max_cy)
	var pedal_cx := canvas.x - maxf(inset + pedal_size.x * 0.5, 92.0 * pedal_scale)
	_drive_rect = Rect2(Vector2(pedal_cx, pedal_cy) - pedal_size * 0.5, pedal_size)
	_drive_hit_rect = _drive_rect.grow(PEDAL_HIT_MARGIN * pedal_scale)
	var jump_y := clampf(pedal_cy - 66.0, inset + 96.0, canvas.y - inset - 132.0)
	_jump_rect = Rect2(Vector2(inset, jump_y), Vector2(132.0, 132.0))
	_card.queue_redraw()
	_progress.queue_redraw()
	queue_redraw()

func _draw_flight_card() -> void:
	var w := _card.size.x
	var h := _card.size.y
	var palette := [_signal, _teal, _gold]
	var stripe_w := 18.0
	var gap := 10.0
	var skew := 8.0
	var count := int(ceilf((w - 20.0) / (stripe_w + gap)))
	for band_y in [4.0, h - 11.0]:
		for i in count:
			var x0 := 12.0 + float(i) * (stripe_w + gap)
			var x1 := minf(w - 12.0, x0 + stripe_w)
			if x1 <= x0 + 2.0:
				continue
			var pts := PackedVector2Array([
				Vector2(x0 + skew, band_y),
				Vector2(minf(w - 10.0, x1 + skew), band_y),
				Vector2(x1, band_y + 7.0),
				Vector2(x0, band_y + 7.0)
			])
			_card.draw_colored_polygon(pts, Color(palette[i % 3], 0.86))
	_card.draw_rect(Rect2(10, 15, w - 20, h - 30), Color(_paper, 0.28), false, 1.0)
	_card.draw_rect(Rect2(15, 20, w - 30, h - 40), Color(_gold, 0.22), false, 1.0)
	var stamp_center := Vector2(w - 66.0, 68.0)
	var stamp_ink := Color(_gold, 0.24)
	_card.draw_arc(stamp_center, 33.0, 0.0, TAU, 36, stamp_ink, 1.6, true)
	_card.draw_arc(stamp_center, 23.0, 0.0, TAU, 32, Color(_signal, 0.24), 1.2, true)
	for tick in 12:
		var angle := float(tick) * TAU / 12.0
		var dir := Vector2(cos(angle), sin(angle))
		_card.draw_line(stamp_center + dir * 24.5, stamp_center + dir * 31.5, stamp_ink, 1.2, true)
	_card.draw_line(stamp_center + Vector2(-21, -5), stamp_center + Vector2(21, -5), stamp_ink, 1.1, true)
	_card.draw_line(stamp_center + Vector2(-21, 5), stamp_center + Vector2(21, 5), stamp_ink, 1.1, true)
	for wave in 3:
		var wy := stamp_center.y - 10.0 + float(wave) * 10.0
		var wave_pts := PackedVector2Array()
		for step in 17:
			var t := float(step) / 16.0
			var wx := stamp_center.x - 92.0 + t * 56.0
			wave_pts.append(Vector2(wx, wy + sin(t * TAU * 2.0) * 3.2))
		_card.draw_polyline(wave_pts, Color(_paper, 0.18), 1.3, true)
	for divider_y in [270.0, 486.0]:
		_card.draw_line(Vector2(28, divider_y), Vector2(w * 0.5 - 14.0, divider_y), Color(_paper, 0.35), 1.0)
		_card.draw_line(Vector2(w * 0.5 + 14.0, divider_y), Vector2(w - 28.0, divider_y), Color(_paper, 0.35), 1.0)
		_card.draw_line(Vector2(28, divider_y + 3.0), Vector2(w - 28.0, divider_y + 3.0), Color(_gold, 0.18), 1.0)
		var mid := Vector2(w * 0.5, divider_y + 1.5)
		_card.draw_colored_polygon(PackedVector2Array([
			mid + Vector2(0, -5),
			mid + Vector2(7, 0),
			mid + Vector2(0, 5),
			mid + Vector2(-7, 0)
		]), Color(_gold, 0.55))

func _draw_route_progress() -> void:
	var w := _progress.size.x
	var h := _progress.size.y
	_progress.draw_rect(Rect2(3, 3, w - 6, h - 6), Color(_gold, 0.18), false, 1.0)
	_progress.draw_rect(Rect2(6, 8, 4, h - 16), _gold, true)
	_progress.draw_rect(Rect2(6, 8, 4, 15), _signal, true)
	for tick in range(0, int((w - 28.0) / 12.0)):
		var tx := 18.0 + float(tick) * 12.0
		var th := 4.5 if tick % 4 == 0 else 2.5
		var col := Color(_gold, 0.42) if tick % 4 == 0 else Color(_paper, 0.22)
		_progress.draw_line(Vector2(tx, h - 4.0 - th), Vector2(tx, h - 4.0), col, 1.2)

func set_fall(intensity: float, elapsed: float, mist: float) -> void:
	_fall_speed = intensity
	_fall_time = elapsed
	_mist = mist
	_revealing = false
	_refresh_fall()

func reveal_post() -> void:
	_fall_speed = 0.0
	_mist = 1.0
	_revealing = true
	_refresh_fall()

func _refresh_fall() -> void:
	_fall_veil.visible = _state == "run" and (_fall_speed > 0.0 or _mist > 0.0)
	_fall_lines.visible = _fall_veil.visible and _fall_speed > 0.0
	if _fall_veil.visible:
		_fall_material.set_shader_parameter(&"speed", _fall_speed)
		_fall_material.set_shader_parameter(&"veil", _mist)
		_fall_lines.queue_redraw()

func _draw_fall_lines() -> void:
	var eye := size * Vector2(0.50, 0.46)
	var edge := size * 0.50
	var tint := Color("ffd18d") if _magma else Color("d0f4ff")
	for i in 52:
		var angle := float(i) * 2.399963
		var direction := Vector2(cos(angle), sin(angle))
		var pace := fposmod(float(i) * 0.618 + _fall_time * (0.9 + 0.13 * float(i % 7)), 1.0)
		var distance := lerpf(0.51, 1.45, pace)
		var length := lerpf(0.03, 0.25, _fall_speed) * (0.65 + 0.13 * float(i % 5))
		var offset := direction * edge
		var opacity := sin(pace * PI) * _fall_speed * (1.0 - _mist) * 0.51
		var head := eye + offset * distance
		var tail := eye + offset * (distance - length)
		_fall_lines.draw_line(tail, head, Color(tint, opacity), _ui_scale * (1.0 + float(i % 3) * 0.35), true)

func _process(delta: float) -> void:
	if _revealing:
		_mist = maxf(0.0, _mist - delta / (0.32 if _magma else 0.48))
		_revealing = _mist > 0.0
		_refresh_fall()
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_feedback.visible = false
	if _jump_flash > 0.0:
		_jump_flash = maxf(0.0, _jump_flash - delta)
		queue_redraw()

func _draw() -> void:
	if _state != "run" and not _settings_open:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _ui_scale)
	var opacity := float(_pedal_prefs[&"pedal_opacity"]) / 100.0
	if _state == "run":
		_draw_jump_controls(opacity)
	_draw_drive_pedal(opacity, _settings_open)

func _draw_jump_controls(opacity: float) -> void:
	var jump_active := not _jump_touches.is_empty() or _mouse_jump
	var flash_weight := clampf(_jump_flash / 0.22, 0.0, 1.0)
	var zone_x := _jump_zone_rect.size.x
	var zone_h := _jump_zone_rect.size.y
	if jump_active or flash_weight > 0.0:
		var pulse_alpha := (0.14 if jump_active else 0.10 * flash_weight) * opacity
		draw_rect(_jump_zone_rect, Color(_gold, pulse_alpha), true)
		if _jump_last_point != Vector2.ZERO:
			var ring_r := 28.0 + (1.0 - flash_weight) * 26.0
			draw_arc(_jump_last_point, ring_r, 0.0, TAU, 28, Color(_gold, 0.45 * maxf(flash_weight, 0.35) * opacity), 2.2, true)
	var seam_col := Color(_gold if jump_active else _paper, (0.48 if jump_active else 0.18) * opacity)
	var dash_step := 28.0
	for i in range(4, int((zone_h - 110.0) / dash_step)):
		var y0 := float(i) * dash_step
		draw_line(Vector2(zone_x, y0), Vector2(zone_x, y0 + 12.0), seam_col, 1.5)
		if i % 3 == 0:
			draw_line(Vector2(zone_x - 8.0, y0 + 6.0), Vector2(zone_x, y0 + 6.0), seam_col, 1.4)
	draw_style_box(_panel_style(Color(_gold if jump_active else _ink, 0.88 * opacity), Color(_paper, 0.72 * opacity), 2), _jump_rect)
	var jump_color := Color(_ink if jump_active else _paper, opacity)
	var jump_trim := Color(_ink if jump_active else _gold, 0.48 * opacity)
	draw_rect(_jump_rect.grow(-6.0), jump_trim, false, 1.2)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var rivet := _jump_rect.get_center() + Vector2(sx * (_jump_rect.size.x * 0.5 - 11.0), sy * (_jump_rect.size.y * 0.5 - 11.0))
			draw_circle(rivet, 2.4, jump_trim)
	var jump_center := _jump_rect.get_center()
	draw_polyline(PackedVector2Array([jump_center + Vector2(-24, -8), jump_center + Vector2(0, -32), jump_center + Vector2(24, -8)]), jump_color, 4, true)
	draw_polyline(PackedVector2Array([jump_center + Vector2(-15, -1), jump_center + Vector2(0, -16), jump_center + Vector2(15, -1)]), jump_trim, 2.2, true)
	draw_line(jump_center + Vector2(0, -30), jump_center + Vector2(0, 9), jump_color, 4, true)
	draw_line(jump_center + Vector2(-27, 16), jump_center + Vector2(27, 16), jump_color, 3, true)
	draw_line(jump_center + Vector2(-20, 21), jump_center + Vector2(20, 21), jump_trim, 1.6, true)
	draw_string(BODY_FONT, _jump_rect.position + Vector2(37, 111), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, jump_color)

func _draw_drive_pedal(opacity: float, preview_mode: bool) -> void:
	var scale_factor := float(_pedal_prefs[&"pedal_size"]) / 100.0
	var is_fwd := _drive_value > 0.0
	var is_back := _drive_value < 0.0
	var fill := _ink
	if is_fwd:
		fill = _gold
	elif is_back:
		fill = _signal
	if preview_mode:
		draw_rect(_drive_hit_rect, Color(_teal, 0.22 * opacity), true)
		draw_rect(_drive_hit_rect, Color(_gold, 0.72 * opacity), false, 2.0)
		draw_string(BODY_FONT, _drive_hit_rect.position + Vector2(8.0, -8.0), "TOUCH HIT ZONE (PREVIEW)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(_gold, 0.9))
	draw_style_box(_panel_style(Color(fill, 0.90 * opacity), Color(_paper, 0.76 * opacity), 2), _drive_rect)
	var fg := Color(_ink if is_fwd else _paper, opacity)
	var trim := Color(_ink if (is_fwd or is_back) else _gold, 0.48 * opacity)
	draw_rect(_drive_rect.grow(-5.0 * scale_factor), trim, false, 1.2)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var rivet := _drive_rect.get_center() + Vector2(sx * (_drive_rect.size.x * 0.5 - 10.0 * scale_factor), sy * (_drive_rect.size.y * 0.5 - 10.0 * scale_factor))
			draw_circle(rivet, 2.2 * scale_factor, trim)
	var cx := _drive_rect.get_center().x
	var top_y := _drive_rect.position.y
	var h := _drive_rect.size.y
	var w := _drive_rect.size.x
	var fwd_center := Vector2(cx, top_y + h * 0.30)
	var arrow_w := 20.0 * scale_factor
	var arrow_h := 13.0 * scale_factor
	draw_polyline(PackedVector2Array([
		fwd_center + Vector2(-arrow_w, arrow_h * 0.4),
		fwd_center + Vector2(0, -arrow_h),
		fwd_center + Vector2(arrow_w, arrow_h * 0.4)
	]), fg, 4.0 * scale_factor, true)
	draw_polyline(PackedVector2Array([
		fwd_center + Vector2(-arrow_w * 0.65, arrow_h * 1.05),
		fwd_center + Vector2(0, -arrow_h * 0.15),
		fwd_center + Vector2(arrow_w * 0.65, arrow_h * 1.05)
	]), trim if not is_fwd else fg, 2.4 * scale_factor, true)
	var main_font_size := maxi(14, int(roundf(18.0 * scale_factor)))
	var sub_font_size := maxi(11, int(roundf(13.0 * scale_factor)))
	var main_caption := "BACK" if is_back else "FWD"
	var main_w := BODY_FONT.get_string_size(main_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, main_font_size).x
	draw_string(BODY_FONT, Vector2(cx - main_w * 0.5, top_y + h * 0.54), main_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, main_font_size, fg)
	var split_y := top_y + h * 0.64
	draw_line(Vector2(_drive_rect.position.x + 12.0 * scale_factor, split_y), Vector2(_drive_rect.end.x - 12.0 * scale_factor, split_y), trim, 1.2)
	var pull_ratio := 0.0
	if _drive_touch != -2 or _mouse_drive:
		pull_ratio = clampf((_drive_current_y - _drive_origin_y) / (h * REVERSE_PULL_RATIO), 0.0, 1.35)
		var bar_top := split_y + 4.0 * scale_factor
		var bar_max_h := (h * 0.30)
		var bar_h := clampf(pull_ratio, 0.0, 1.0) * bar_max_h
		var bar_col := Color(_ink if is_back else _signal, 0.42 * opacity)
		draw_rect(Rect2(_drive_rect.position.x + 10.0 * scale_factor, bar_top, w - 20.0 * scale_factor, bar_h), bar_col, true)
	var sub_col := Color(_paper if is_back else (_ink if is_fwd else _gold), (0.95 if is_back else 0.80) * opacity)
	var sub_caption := "▼ REVERSE" if is_back else "↓ PULL BACK"
	var sub_w := BODY_FONT.get_string_size(sub_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_font_size).x
	draw_string(BODY_FONT, Vector2(cx - sub_w * 0.5, top_y + h * 0.84), sub_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_font_size, sub_col)

func _is_top_button_point(point: Vector2) -> bool:
	if _state != "run":
		return false
	return Rect2(_pause.position, _pause.size).has_point(point) or Rect2(_center.position, _center.size).has_point(point)

func _input(event: InputEvent) -> void:
	if _state != "run" and not _settings_open:
		return
	if event is InputEventScreenTouch:
		var point: Vector2 = event.position / _ui_scale
		if not event.pressed or event.canceled:
			if _jump_touches.has(event.index) or event.index == _drive_touch:
				get_viewport().set_input_as_handled()
			_jump_touches.erase(event.index)
			if event.index == _drive_touch:
				_drive_touch = -2
				_drive_origin_y = 0.0
				_drive_current_y = 0.0
				_set_drive(0.0)
		elif not _is_top_button_point(point):
			if _drive_hit_rect.has_point(point) and _drive_touch == -2:
				_drive_touch = event.index
				_drive_origin_y = point.y
				_drive_current_y = point.y
				_set_drive(1.0)
				get_viewport().set_input_as_handled()
			elif _state == "run" and _jump_zone_rect.has_point(point):
				_jump_touches[event.index] = point
				_jump_last_point = point
				_jump_flash = 0.22
				jump_requested.emit()
				get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _drive_touch:
			_update_drive_drag(event.position / _ui_scale)
			get_viewport().set_input_as_handled()
		elif _jump_touches.has(event.index):
			_jump_touches[event.index] = event.position / _ui_scale
			get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		var point: Vector2 = event.position / _ui_scale
		if not _is_top_button_point(point) and (_drive_hit_rect.has_point(point) or (_state == "run" and _jump_zone_rect.has_point(point)) or not _jump_touches.is_empty() or _drive_touch != -2):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = event.position / _ui_scale
		if not event.pressed:
			if _mouse_jump or _mouse_drive:
				get_viewport().set_input_as_handled()
			_mouse_jump = false
			if _mouse_drive:
				_mouse_drive = false
				_drive_origin_y = 0.0
				_drive_current_y = 0.0
				_set_drive(0.0)
		elif not _is_top_button_point(point):
			if _drive_hit_rect.has_point(point) and _drive_touch == -2:
				_mouse_drive = true
				_drive_origin_y = point.y
				_drive_current_y = point.y
				_set_drive(1.0)
				get_viewport().set_input_as_handled()
			elif _state == "run" and _jump_zone_rect.has_point(point):
				_mouse_jump = true
				_jump_last_point = point
				_jump_flash = 0.22
				jump_requested.emit()
				get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventMouseMotion and _mouse_drive:
		_update_drive_drag(event.position / _ui_scale)
		get_viewport().set_input_as_handled()

func _update_drive_drag(point: Vector2) -> void:
	_drive_current_y = point.y
	var pull_down := _drive_current_y - _drive_origin_y
	var reverse_threshold := _drive_rect.size.y * REVERSE_PULL_RATIO
	_set_drive(-1.0 if pull_down >= reverse_threshold else 1.0)
	queue_redraw()

func _set_drive(value: float) -> void:
	if _drive_value == value:
		return
	_drive_value = value
	if _state == "run":
		drive_changed.emit(value)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_touches()
