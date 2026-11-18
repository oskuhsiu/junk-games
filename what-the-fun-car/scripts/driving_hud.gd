class_name DrivingHud
extends Control

signal start_requested
signal pause_requested
signal restart_requested
signal view_requested
signal calibrate_requested
signal paint_requested
signal motion_requested
signal course_requested
signal vehicle_requested
signal event_requested
signal selection_requested

const Ticket := preload("res://scripts/postcard_ticket.gd")
const INK := Color("152d35")
const CREAM := Color("faedce")
const CORAL := Color("c74224")
const TEAL := Color("a6d7c4")
const GOLD := Color("ffd38a")
const TITLE_FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const BODY_FONT := preload("res://assets/type/Barlow-SemiBold.ttf")
const TICKET_SIZE := Vector2(472, 750)

class CourseMap extends Control:
	var points := PackedVector2Array()
	var route_line := PackedVector2Array()
	var car_position := Vector2.ZERO
	var stamp_position := Vector2.ZERO
	var has_stamp := false
	var course_bounds := Rect2()

	func _ready() -> void:
		resized.connect(_update_route_line)

	func set_course(curve: Curve3D) -> void:
		points.clear()
		var length := curve.get_baked_length()
		var intervals := maxi(1, ceili(length / 5.0))
		for index in range(intervals + 1):
			var point := curve.sample_baked(length * index / intervals)
			points.append(Vector2(point.x, point.z))
		course_bounds = Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			course_bounds = course_bounds.expand(point)
		_update_route_line()

	func _update_route_line() -> void:
		route_line.clear()
		for point: Vector2 in points:
			route_line.append(_map_point(point))
		queue_redraw()

	func _map_point(point: Vector2) -> Vector2:
		var available := size - Vector2(37, 29)
		var map_scale := minf(available.x / maxf(course_bounds.size.x, 1.0), available.y / maxf(course_bounds.size.y, 1.0))
		return size * 0.5 + (point - course_bounds.get_center()) * map_scale

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.13, 0.16, 0.88))
		draw_rect(Rect2(Vector2.ZERO, size), TEAL, false, 1.0)
		if route_line.size() < 2:
			return
		draw_polyline(route_line, CREAM, 2.4, true)
		draw_rect(Rect2(route_line[0] - Vector2(3, 3), Vector2(6, 6)), CREAM)
		if has_stamp:
			var stamp := _map_point(stamp_position)
			draw_colored_polygon(PackedVector2Array([stamp + Vector2(0, -6), stamp + Vector2(6, 0), stamp + Vector2(0, 6), stamp + Vector2(-6, 0)]), GOLD)
		var marker := _map_point(car_position)
		draw_circle(marker, 6.0, INK, true, -1.0, true)
		draw_circle(marker, 4.2, Color("ff694a"), true, -1.0, true)

var _speed: Label
var _lap: Label
var _time: Label
var _best: Label
var _drift: Label
var _message: Label
var _pause_message: Label
var _grid_controls: Label
var _message_remaining := 0.0
var _map: CourseMap
var _telemetry: Control
var _top_actions: HBoxContainer
var _view_button: Button
var _overlay: Control
var _ticket: Control
var _pages: Dictionary[String, Control]
var _art: Dictionary[String, Control]
var _drive_button: Button
var _motion_button: Button
var _resume_button: Button
var _retry_button: Button
var _course: Button
var _vehicle: Button
var _event: Button
var _event_detail: Label
var _menu_best: Label
var _result_heading: Label
var _result_time: Label
var _result_best: Label
var _result_penalty: Label
var _result_splits: Array[Label]
var _result_stamps: Label
var _stamp_marks: Array[Label]
var _accelerator: TouchScreenButton
var _brake: TouchScreenButton
var _driving_enabled := false
var _overlay_kind := "start"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_telemetry()
	_build_controls()
	_build_overlay()
	resized.connect(_layout)
	_layout()
	show_overlay("start")

func _build_telemetry() -> void:
	_telemetry = Control.new()
	_telemetry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_telemetry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_telemetry)
	var timing := Panel.new()
	timing.position = Vector2(25, 24)
	timing.size = Vector2(216, 123)
	timing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timing.add_theme_stylebox_override("panel", _style(CREAM))
	_telemetry.add_child(timing)
	_lap = _label(timing, "SECTOR 1 / 3", Rect2(13, 8, 192, 22), 18, INK, true)
	_time = _label(timing, "0:00.00", Rect2(13, 29, 192, 52), 48, INK, true)
	_best = _label(timing, "BEST   —", Rect2(15, 83, 192, 29), 17, INK)

	_map = CourseMap.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -211
	_map.offset_top = 24
	_map.offset_right = -25
	_map.offset_bottom = 160
	_telemetry.add_child(_map)

	var speed_group := Panel.new()
	speed_group.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	speed_group.offset_left = -97
	speed_group.offset_right = 97
	speed_group.offset_top = -109
	speed_group.offset_bottom = -23
	speed_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_group.add_theme_stylebox_override("panel", _style(Color(0.055, 0.13, 0.16, 0.87)))
	_telemetry.add_child(speed_group)
	_speed = _label(speed_group, "0", Rect2(8, -3, 103, 85), 65, CREAM, true)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(speed_group, "KM/H", Rect2(126, 42, 60, 26), 17, CREAM)
	_drift = _label(speed_group, "DRIFT", Rect2(0, -37, 194, 33), 27, GOLD, true)
	_drift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift.add_theme_color_override("font_shadow_color", INK)
	_drift.add_theme_constant_override("shadow_offset_y", 2)

	_message = _label(_telemetry, "", Rect2(), 25, CREAM, true)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.offset_left = -260
	_message.offset_right = 260
	_message.offset_top = 77
	_message.offset_bottom = 118
	_message.add_theme_color_override("font_shadow_color", INK)
	_message.add_theme_constant_override("shadow_offset_y", 2)

func _build_controls() -> void:
	_top_actions = HBoxContainer.new()
	_top_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_actions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top_actions.offset_left = -111
	_top_actions.offset_right = 111
	_top_actions.offset_top = 24
	_top_actions.offset_bottom = 68
	_top_actions.add_theme_constant_override("separation", 10)
	add_child(_top_actions)
	_view_button = _button(_top_actions, "VIEW", Rect2(), CREAM, INK, 19, view_requested)
	_view_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pause := _button(_top_actions, "PAUSE", Rect2(), CREAM, INK, 19, pause_requested)
	pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brake = _pedal("brake", false)
	_accelerator = _pedal("accelerate", true)
	add_child(_brake)
	add_child(_accelerator)

func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	_ticket = Control.new()
	_ticket.size = TICKET_SIZE
	_ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_ticket)
	var handheld := OS.has_feature("mobile")
	var controls := "TILT TO STEER     LEFT BRAKE · RIGHT GO" if handheld else "A / D  STEER     W / S  PEDALS"
	_grid_controls = _label(_overlay, controls, Rect2(), 18, CREAM)
	_grid_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_grid_controls.offset_left = -424
	_grid_controls.offset_right = -28
	_grid_controls.offset_top = -52
	_grid_controls.offset_bottom = -20
	_grid_controls.add_theme_color_override("font_shadow_color", INK)
	_grid_controls.add_theme_constant_override("shadow_offset_y", 2)

	var start := _page("start")
	_label(start, "POSTCARD RALLY", Rect2(38, 150, 400, 33), 31, INK, true)
	_label(start, "WHAT THE", Rect2(33, 177, 407, 112), 103, INK, true)
	_label(start, "FUN CAR", Rect2(33, 255, 407, 112), 106, INK, true)
	_rule(start, 372, INK)
	_course = _selector(start, "COURSE", "Breakwater Bay", 392, course_requested)
	_vehicle = _selector(start, "CAR", "Rally Pickup", 447, vehicle_requested)
	_event = _selector(start, "EVENT", "Time Trial", 502, event_requested)
	_rule(start, 550, INK)
	_event_detail = _label(start, "", Rect2(36, 560, 400, 43), 18, INK)
	_event_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_best = _label(start, "", Rect2(36, 606, 400, 24), 17, INK)
	_drive_button = _button(start, "DRIVE  ››", Rect2(35, 645, 402, 68), CORAL, CREAM, 51, start_requested)

	var paused := _page("pause")
	_label(paused, "POSTCARD RALLY", Rect2(38, 159, 400, 35), 31, INK, true)
	_label(paused, "PAUSED", Rect2(33, 196, 406, 110), 103, INK, true)
	_rule(paused, 320, INK)
	_resume_button = _button(paused, "RESUME", Rect2(35, 349, 402, 70), CORAL, CREAM, 42, pause_requested)
	_button(paused, "RESTART", Rect2(35, 438, 402, 62), TEAL, INK, 31, restart_requested)
	_button(paused, "CALIBRATE", Rect2(35, 516, 196, 62), TEAL, INK, 28, calibrate_requested)
	_button(paused, "PAINT", Rect2(241, 516, 196, 62), TEAL, INK, 28, paint_requested)
	_button(paused, "CHANGE EVENT", Rect2(35, 595, 402, 62), TEAL, INK, 31, selection_requested)
	_motion_button = _button(paused, "CAMERA MOTION   /   FULL", Rect2(35, 669, 402, 43), INK, CREAM, 22, motion_requested)
	_pause_message = _label(paused, "", Rect2(36, 321, 401, 27), 20, INK, true)
	_pause_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var result := _page("result")
	_result_heading = _label(result, "", Rect2(36, 154, 400, 26), 20, INK, true)
	_label(result, "FINISH", Rect2(31, 187, 404, 91), 97, INK, true)
	_rule(result, 294, INK)
	_result_time = _label(result, "", Rect2(32, 297, 406, 84), 76, INK, true)
	_result_penalty = _label(result, "", Rect2(37, 378, 400, 28), 19, INK)
	_result_best = _label(result, "", Rect2(37, 411, 400, 28), 23, INK, true)
	_rule(result, 445, INK)
	for index in range(3):
		_result_splits.append(_label(result, "", Rect2(37, 454 + index * 33, 400, 30), 22, INK))
	_result_stamps = _label(result, "", Rect2(37, 557, 160, 32), 22, INK)
	for index in range(3):
		var mark := _label(result, "", Rect2(207 + index * 79, 557, 70, 33), 21, INK)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_stamp_marks.append(mark)
	_retry_button = _button(result, "RETRY", Rect2(35, 602, 402, 58), CORAL, CREAM, 35, restart_requested)
	_button(result, "CHANGE EVENT", Rect2(35, 672, 402, 42), TEAL, INK, 25, selection_requested)

func _page(key: String) -> Control:
	var page := Control.new()
	page.size = TICKET_SIZE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticket.add_child(page)
	_pages[key] = page
	var art := Ticket.new()
	art.size = TICKET_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(art)
	_art[key] = art
	return page

func _selector(parent: Control, caption: String, value: String, y: float, trigger: Signal) -> Button:
	_label(parent, caption, Rect2(37, y, 97, 45), 23, INK, true)
	var picker := _button(parent, value, Rect2(138, y, 300, 43), TEAL, INK, 28, trigger)
	picker.accessibility_name = caption + " " + value
	_label(picker, "‹", Rect2(10, -2, 26, 43), 29, INK, true)
	_label(picker, "›", Rect2(272, -2, 22, 43), 29, INK, true)
	picker.gui_input.connect(func(input: InputEvent) -> void:
		if input.is_action_pressed("ui_left") or input.is_action_pressed("ui_right"):
			picker.accept_event()
			trigger.emit()
	)
	return picker

func _rule(parent: Control, y: float, color: Color) -> void:
	var line := ColorRect.new()
	line.color = color
	line.position = Vector2(36, y)
	line.size = Vector2(401, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	return style

func _label(parent: Node, caption: String, rect: Rect2, font_size: int, color: Color, display: bool = false) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", TITLE_FONT if display else BODY_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, rect: Rect2, background: Color, foreground: Color, font_size: int, action: Signal) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = rect.position
	button.size = rect.size
	button.custom_minimum_size = rect.size
	button.add_theme_font_override("font", TITLE_FONT)
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, foreground)
	button.add_theme_stylebox_override("normal", _style(background))
	button.add_theme_stylebox_override("hover", _style(background.lightened(0.11)))
	button.add_theme_stylebox_override("pressed", _style(background.darkened(0.11)))
	var focus := _style(background)
	focus.draw_center = false
	focus.border_color = foreground
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(func() -> void: action.emit())
	parent.add_child(button)
	return button

func _pedal(action: String, accelerator: bool) -> TouchScreenButton:
	var pedal := TouchScreenButton.new()
	pedal.name = "Accelerator" if accelerator else "Brake"
	pedal.action = action
	pedal.texture_normal = _pedal_texture(accelerator, false)
	pedal.texture_pressed = _pedal_texture(accelerator, true)
	var hit_area := RectangleShape2D.new()
	hit_area.size = Vector2(204, 224)
	pedal.shape = hit_area
	pedal.shape_centered = true
	pedal.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var label := _label(pedal, "GO" if accelerator else "BRAKE", Rect2(0, 52, 108, 32), 24, CREAM, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return pedal

func _pedal_texture(accelerator: bool, pressed: bool) -> ImageTexture:
	var fill := "#c74224" if accelerator else "#152d35"
	var opacity := "0.97" if pressed else "0.74"
	var icon := '<path d="M47 47V29M61 47V29" stroke="#faedce" stroke-width="4" stroke-linecap="round"/>'
	if accelerator:
		icon = '<path d="m43 38 11-10 11 10M43 49l11-10 11 10" fill="none" stroke="#faedce" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="108" height="96" viewBox="0 0 108 96"><rect x="2" y="2" width="104" height="92" rx="11" fill="%s" fill-opacity="%s" stroke="#faedce" stroke-opacity="0.85" stroke-width="2"/>%s</svg>' % [fill, opacity, icon]
	var image := Image.new()
	var result := image.load_svg_from_string(svg)
	assert(result == OK)
	return ImageTexture.create_from_image(image)

func _layout() -> void:
	var ticket_width := minf(size.x * 0.39, size.y * 0.73)
	_ticket.scale = Vector2(ticket_width / TICKET_SIZE.x, size.y / TICKET_SIZE.y)
	_brake.position = Vector2(50, size.y * 0.58 - 48)
	_accelerator.position = Vector2(size.x - 158, size.y * 0.58 - 48)

func setup_course(curve: Curve3D) -> void:
	_map.set_course(curve)

func set_selection(course: String, vehicle: String, event_name: String, distance_m: float, best: float) -> void:
	_course.text = course
	_course.accessibility_name = "Course " + course
	_vehicle.text = vehicle
	_vehicle.accessibility_name = "Car " + vehicle
	_event.text = event_name
	_event.accessibility_name = "Event " + event_name
	_event_detail.text = "Steer through all three stamp gates. +5 s per miss." if event_name == "Stamp Run" else "One timed lap across three sectors."
	_menu_best.text = "%.1f KM    /    BEST   %s" % [distance_m / 1000.0, _record_time(best)]
	_result_heading.text = "%s   /   %s" % [course.to_upper(), vehicle.to_upper()]
	for art: Control in _art.values():
		art.mesa = course == "Red Mesa"
		art.queue_redraw()

func set_race_progress(sector: int, stamps: int, stamp_mode: bool, next_stamp: Vector2, has_next_stamp: bool) -> void:
	_lap.text = "SECTOR %d / 3" % sector
	if stamp_mode:
		_lap.text += "   /   STAMPS %d/3" % stamps
	_map.stamp_position = next_stamp
	_map.has_stamp = stamp_mode and has_next_stamp

func set_stamp_marks(collected: Array[bool]) -> void:
	assert(collected.size() == _stamp_marks.size())
	for index in range(_stamp_marks.size()):
		var label := _stamp_marks[index]
		var earned := collected[index]
		label.text = "%d  %s" % [index + 1, "✓" if earned else "×"]
		label.add_theme_color_override("font_color", INK if earned else CORAL)
		var paper := _style(TEAL if earned else CREAM)
		paper.border_color = INK if earned else CORAL
		paper.set_border_width_all(1)
		label.add_theme_stylebox_override("normal", paper)

func set_result(elapsed: float, best: float, splits: Array[float], stamps: int, stamp_mode: bool, record: bool, score: float) -> void:
	_result_time.text = _format_time(score)
	_result_penalty.text = "%s RAW   +   %.0f s PENALTY" % [_format_time(elapsed), score - elapsed] if stamp_mode else ""
	_result_best.text = "NEW BEST   %s" % _format_time(best) if record else "BEST   %s" % _record_time(best)
	for index in range(_result_splits.size()):
		var split := _format_time(splits[index]) if index < splits.size() and splits[index] > 0.0 else "—"
		_result_splits[index].text = "SECTOR %d     %s" % [index + 1, split]
	_result_stamps.text = "STAMPS   %d / 3" % stamps if stamp_mode else ""
	for mark: Label in _stamp_marks:
		mark.visible = stamp_mode

func update_state(speed_kph: float, _lap_number: int, elapsed: float, best: float, drift: float, car_position: Vector3) -> void:
	_speed.text = str(roundi(absf(speed_kph)))
	_time.text = _format_time(elapsed)
	_best.text = "BEST   %s" % _record_time(best)
	_drift.visible = drift > 0.18 and _overlay_kind == "hidden"
	_drift.modulate.a = clampf(drift, 0.55, 1.0)
	_map.car_position = Vector2(car_position.x, car_position.z)
	_map.queue_redraw()

func _format_time(seconds: float) -> String:
	var hundredths := maxi(0, floori(seconds * 100.0))
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [hundredths / 6000, (hundredths / 100) % 60, hundredths % 100]

func _record_time(seconds: float) -> String:
	return _format_time(seconds) if seconds > 0.0 else "—"

func show_overlay(kind: String) -> void:
	assert(kind == "hidden" or _pages.has(kind))
	var previous := _overlay_kind
	_overlay_kind = kind
	_overlay.visible = kind != "hidden"
	_grid_controls.visible = kind == "start"
	_telemetry.visible = kind == "hidden"
	_top_actions.visible = kind == "hidden"
	for page: String in _pages:
		_pages[page].visible = page == kind
	match kind:
		"start":
			var focused := get_viewport().gui_get_focus_owner()
			if not focused or not _pages["start"].is_ancestor_of(focused):
				_drive_button.grab_focus()
		"pause":
			_resume_button.grab_focus()
		"result":
			_retry_button.grab_focus()
	if kind == "start" or kind == "result" or (kind == "hidden" and previous != "pause"):
		show_message("")
	if kind == "pause" and previous != "pause":
		_pause_message.hide()
	_drift.visible = false
	_sync_pedals()

func set_view_label(caption: String) -> void:
	_view_button.text = caption

func set_motion_reduced(reduced: bool) -> void:
	_motion_button.text = "CAMERA MOTION   /   REDUCED" if reduced else "CAMERA MOTION   /   FULL"

func show_message(message: String, seconds: float = 2.0) -> void:
	var target := _pause_message if _overlay_kind == "pause" else _message
	target.text = message
	_message_remaining = seconds
	target.visible = not message.is_empty()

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
			_message.hide()
			_pause_message.hide()
