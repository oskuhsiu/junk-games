class_name DrivingHud
extends Control

signal start_requested
signal pause_requested
signal restart_requested
signal view_requested
signal calibrate_requested
signal paint_requested

const INK := Color("252a29")
const CREAM := Color("fff4df")
const ORANGE := Color("ef8d49")

class CourseMap extends Control:
	var points := PackedVector2Array()
	var car_position := Vector2.ZERO
	var course_bounds := Rect2()
	var has_course := false

	func set_course(curve: Curve3D) -> void:
		points.clear()
		for point: Vector3 in curve.get_baked_points():
			points.append(Vector2(point.x, point.z))
		has_course = points.size() > 1
		if has_course:
			course_bounds = Rect2(points[0], Vector2.ZERO)
			for point: Vector2 in points:
				course_bounds = course_bounds.expand(point)
		queue_redraw()

	func _map_point(point: Vector2) -> Vector2:
		var available := size - Vector2(32.0, 32.0)
		var map_scale := minf(available.x / maxf(course_bounds.size.x, 1.0), available.y / maxf(course_bounds.size.y, 1.0))
		return size * 0.5 + (point - course_bounds.get_center()) * map_scale

	func _draw() -> void:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(0.145, 0.165, 0.16, 0.91)
		panel.set_corner_radius_all(20)
		draw_style_box(panel, Rect2(Vector2.ZERO, size))
		if not has_course:
			return
		var line := PackedVector2Array()
		for point: Vector2 in points:
			line.append(_map_point(point))
		line.append(line[0])
		draw_polyline(line, Color("111816"), 10.0, true)
		draw_polyline(line, Color("fff4df"), 4.0, true)
		draw_rect(Rect2(line[0] - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color("fff4df"))
		var marker := _map_point(car_position)
		draw_circle(marker, 8.0, Color("252a29"))
		draw_circle(marker, 5.0, Color("ef8d49"))

var _speed: Label
var _lap: Label
var _time: Label
var _best: Label
var _drift: Label
var _message: Label
var _message_remaining := 0.0
var _map: CourseMap
var _top_actions: HBoxContainer
var _view_button: Button
var _overlay: Control
var _overlay_title: Label
var _drive_button: Button
var _pause_actions: VBoxContainer
var _accelerator: TouchScreenButton
var _brake: TouchScreenButton
var _driving_enabled := false
var _overlay_kind := "start"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hud_theme := Theme.new()
	hud_theme.default_font_size = 20
	hud_theme.set_color("font_color", "Label", CREAM)
	theme = hud_theme
	_build_telemetry()
	_build_controls()
	_build_overlay()
	resized.connect(_layout_pedals)
	_layout_pedals()
	show_overlay("start")

func _build_telemetry() -> void:
	var telemetry := PanelContainer.new()
	telemetry.position = Vector2(28.0, 28.0)
	telemetry.size = Vector2(246.0, 112.0)
	telemetry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	telemetry.add_theme_stylebox_override("panel", _panel_style(INK, 18, 16))
	add_child(telemetry)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	telemetry.add_child(rows)
	_lap = _label("LAP  1", 24)
	rows.add_child(_lap)
	_time = _label("TIME   0:00.00", 17)
	rows.add_child(_time)
	_best = _label("BEST   —", 17)
	_best.modulate.a = 0.72
	rows.add_child(_best)
	_map = CourseMap.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map.position = Vector2(-188.0, 28.0)
	_map.size = Vector2(160.0, 132.0)
	add_child(_map)
	var speed_group := VBoxContainer.new()
	speed_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_group.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	speed_group.offset_left = -140.0
	speed_group.offset_right = 140.0
	speed_group.offset_top = -156.0
	speed_group.offset_bottom = -28.0
	speed_group.add_theme_constant_override("separation", -8)
	add_child(speed_group)
	_speed = _label("0", 76)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed.add_theme_color_override("font_shadow_color", Color(0.1, 0.12, 0.1, 0.8))
	_speed.add_theme_constant_override("shadow_offset_y", 3)
	speed_group.add_child(_speed)
	var unit := _label("KM/H", 16)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_group.add_child(unit)
	_drift = _label("DRIFT", 19)
	_drift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift.add_theme_color_override("font_color", ORANGE)
	_drift.visible = false
	speed_group.add_child(_drift)
	_message = _label("", 21)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.offset_left = -280.0
	_message.offset_right = 280.0
	_message.offset_top = 178.0
	_message.offset_bottom = 218.0
	_message.add_theme_color_override("font_shadow_color", INK)
	_message.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_message)

func _build_controls() -> void:
	_top_actions = HBoxContainer.new()
	_top_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_actions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top_actions.offset_left = -128.0
	_top_actions.offset_right = 128.0
	_top_actions.offset_top = 28.0
	_top_actions.offset_bottom = 84.0
	_top_actions.add_theme_constant_override("separation", 12)
	add_child(_top_actions)
	_view_button = _button("VIEW", false)
	_view_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_button.pressed.connect(func() -> void: view_requested.emit())
	_top_actions.add_child(_view_button)
	var pause := _button("PAUSE", false)
	pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause.pressed.connect(func() -> void: pause_requested.emit())
	_top_actions.add_child(pause)
	_brake = _pedal("brake", false)
	_accelerator = _pedal("accelerate", true)
	add_child(_brake)
	add_child(_accelerator)

func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.065, 0.085, 0.075, 0.46)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480.0, 0.0)
	card.add_theme_stylebox_override("panel", _panel_style(INK, 28, 36))
	center.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 24)
	card.add_child(content)
	_overlay_title = _label("WHAT THE\nFUN CAR", 48)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_constant_override("line_spacing", -4)
	content.add_child(_overlay_title)
	_drive_button = _button("DRIVE", true)
	_drive_button.custom_minimum_size.y = 68.0
	_drive_button.pressed.connect(_on_primary_pressed)
	content.add_child(_drive_button)
	_pause_actions = VBoxContainer.new()
	_pause_actions.add_theme_constant_override("separation", 12)
	content.add_child(_pause_actions)
	var restart := _button("RESTART", false)
	restart.pressed.connect(func() -> void: restart_requested.emit())
	_pause_actions.add_child(restart)
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	_pause_actions.add_child(options)
	var calibrate := _button("CALIBRATE", false)
	calibrate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	calibrate.pressed.connect(func() -> void: calibrate_requested.emit())
	options.add_child(calibrate)
	var paint := _button("PAINT", false)
	paint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint.pressed.connect(func() -> void: paint_requested.emit())
	options.add_child(paint)

func _panel_style(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(112.0, 56.0)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", INK if primary else CREAM)
	button.add_theme_color_override("font_hover_color", INK if primary else CREAM)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_stylebox_override("normal", _panel_style(ORANGE if primary else Color("343c38"), 14, 14))
	button.add_theme_stylebox_override("hover", _panel_style(Color("f5a266") if primary else Color("48524b"), 14, 14))
	button.add_theme_stylebox_override("pressed", _panel_style(CREAM, 14, 14))
	return button

func _pedal(action: String, accelerator: bool) -> TouchScreenButton:
	var pedal := TouchScreenButton.new()
	pedal.name = "Accelerator" if accelerator else "Brake"
	pedal.action = action
	pedal.texture_normal = _pedal_texture(accelerator, false)
	pedal.texture_pressed = _pedal_texture(accelerator, true)
	var hit_area := RectangleShape2D.new()
	hit_area.size = Vector2(160.0, 190.0)
	pedal.shape = hit_area
	pedal.shape_centered = true
	pedal.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var label := _label("GO" if accelerator else "BRAKE", 20)
	label.position = Vector2(0.0, 115.0)
	label.size = Vector2(156.0, 36.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", INK)
	pedal.add_child(label)
	return pedal

func _pedal_texture(accelerator: bool, pressed: bool) -> ImageTexture:
	var fill := "#ef8d49" if accelerator else "#fff4df"
	var ink := "#252a29"
	if pressed:
		fill = "#fff4df" if accelerator else "#ef8d49"
	var icon := '<path d="M62 83V51M94 83V51" stroke="%s" stroke-width="9" stroke-linecap="round"/>' % ink
	if accelerator:
		icon = '<path d="m58 76 20-23 20 23M58 92l20-23 20 23" fill="none" stroke="%s" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>' % ink
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="156" height="184" viewBox="0 0 156 184"><rect x="3" y="3" width="150" height="178" rx="28" fill="%s" stroke="%s" stroke-width="3"/>%s</svg>' % [fill, ink, icon]
	var image := Image.new()
	var result := image.load_svg_from_string(svg)
	assert(result == OK)
	return ImageTexture.create_from_image(image)

func _layout_pedals() -> void:
	_brake.position = Vector2(28.0, size.y * 0.55 - 92.0)
	_accelerator.position = Vector2(size.x - 184.0, size.y * 0.55 - 92.0)

func _on_primary_pressed() -> void:
	if _overlay_kind == "pause":
		pause_requested.emit()
	else:
		start_requested.emit()

func setup_course(curve: Curve3D) -> void:
	_map.set_course(curve)

func update_state(speed_kph: float, lap: int, elapsed: float, best: float, drift: float, car_position: Vector3) -> void:
	_speed.text = str(roundi(absf(speed_kph)))
	_lap.text = "LAP  %d" % lap
	_time.text = "TIME   %s" % _format_time(elapsed)
	_best.text = "BEST   %s" % (_format_time(best) if best > 0.0 else "—")
	_drift.visible = drift > 0.18 and _overlay_kind == "hidden"
	_drift.modulate.a = clampf(drift, 0.55, 1.0)
	_map.car_position = Vector2(car_position.x, car_position.z)
	_map.queue_redraw()

func _format_time(seconds: float) -> String:
	var hundredths := maxi(0, floori(seconds * 100.0))
	return "%d:%02d.%02d" % [hundredths / 6000, (hundredths / 100) % 60, hundredths % 100]

func show_overlay(kind: String) -> void:
	assert(kind in ["start", "pause", "hidden"])
	_overlay_kind = kind
	_overlay.visible = kind != "hidden"
	_top_actions.visible = kind == "hidden"
	_pause_actions.visible = kind == "pause"
	_overlay_title.text = "PAUSED" if kind == "pause" else "WHAT THE\nFUN CAR"
	_drive_button.text = "RESUME" if kind == "pause" else "DRIVE"
	_drift.visible = false
	_sync_pedals()

func set_view_label(label: String) -> void:
	_view_button.text = label

func show_message(text: String, seconds: float = 2.0) -> void:
	_message.text = text
	_message_remaining = seconds
	_message.visible = not text.is_empty()

func set_driving_enabled(enabled: bool) -> void:
	_driving_enabled = enabled
	_sync_pedals()

func _sync_pedals() -> void:
	var enabled := _driving_enabled and _overlay_kind == "hidden"
	for pedal: TouchScreenButton in [_accelerator, _brake]:
		if not enabled:
			Input.action_release(pedal.action)
		pedal.visible = enabled
		pedal.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED

func _process(delta: float) -> void:
	if _message_remaining > 0.0:
		_message_remaining -= delta
		if _message_remaining <= 0.0:
			_message.visible = false
