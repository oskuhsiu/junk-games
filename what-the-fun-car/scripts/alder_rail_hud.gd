class_name AlderRailHud
extends Control

signal points_requested
signal gear_requested
signal horn_requested
signal view_requested
signal pause_requested
signal restart_requested
signal center_requested
signal garage_requested

const INK := Color("152d35")
const CREAM := Color("faedce")
const CORAL := Color("c74224")
const TEAL := Color("a6d7c4")
const GOLD := Color("ffd38a")
const SHIFT_MAX_KPH := 0.25
const DISPLAY := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const BODY := preload("res://assets/type/Barlow-SemiBold.ttf")

class RailMap extends Control:
	var network: RefCounted
	var world_lines: Array[PackedVector2Array] = []
	var projected_lines: Array[PackedVector2Array] = []
	var point_positions := PackedVector2Array()
	var bounds := Rect2()
	var projection_scale := 1.0
	var projection_origin := Vector2.ZERO
	var current_edge := 0
	var next_edge := 1
	var point_id := 0
	var train_position := Vector2.ZERO
	var train_forward := Vector2.UP
	var panel_style: StyleBoxFlat

	func _ready() -> void:
		panel_style = StyleBoxFlat.new()
		panel_style.bg_color = Color(0.055, 0.13, 0.16, 0.9)
		panel_style.border_color = Color("7d9b8e")
		panel_style.set_border_width_all(1)
		panel_style.set_corner_radius_all(5)
		resized.connect(_project_lines)

	func setup(source: RefCounted) -> void:
		network = source
		world_lines.clear()
		var start: Vector3 = network.curves[0].sample_baked(0.0)
		bounds = Rect2(Vector2(start.x, start.z), Vector2.ZERO)
		for curve: Curve3D in network.curves:
			var line := PackedVector2Array()
			var steps := maxi(2, ceili(curve.get_baked_length() / 6.0))
			for index in range(steps + 1):
				var point := curve.sample_baked(curve.get_baked_length() * index / steps)
				var flat := Vector2(point.x, point.z)
				line.append(flat)
				bounds = bounds.expand(flat)
			world_lines.append(line)
		_project_lines()

	func _project_lines() -> void:
		if world_lines.is_empty():
			return
		var available := size - Vector2(34, 30)
		projection_scale = minf(available.x / bounds.size.x, available.y / bounds.size.y)
		projection_origin = size * 0.5 - bounds.get_center() * projection_scale
		projected_lines.clear()
		for world_line: PackedVector2Array in world_lines:
			var line := PackedVector2Array()
			for point: Vector2 in world_line:
				line.append(map_point(point))
			projected_lines.append(line)
		point_positions.clear()
		for index in 4:
			var world: Vector3 = network.junction_position(index)
			point_positions.append(map_point(Vector2(world.x, world.z)))
		queue_redraw()

	func map_point(point: Vector2) -> Vector2:
		return projection_origin + point * projection_scale

	func _draw() -> void:
		draw_style_box(panel_style, Rect2(Vector2.ZERO, size))
		for index in projected_lines.size():
			var selected := index == next_edge
			var occupied := index == current_edge
			var color := GOLD if selected else (TEAL if occupied else Color("778986"))
			draw_polyline(projected_lines[index], color, 3.0 if selected or occupied else 1.3, true)
		for index in point_positions.size():
			var point := point_positions[index]
			draw_circle(point, 5.8 if index == point_id else 3.0, INK, true, -1.0, true)
			draw_circle(point, 3.7 if index == point_id else 1.8, GOLD if index == point_id else CREAM, true, -1.0, true)
		var marker := map_point(train_position)
		var side := train_forward.orthogonal()
		draw_circle(marker, 7.0, INK, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([marker + train_forward * 8.0, marker - train_forward * 5.0 + side * 4.5, marker - train_forward * 3.0, marker - train_forward * 5.0 - side * 4.5]), Color("ff916d"))


var _network: RefCounted
var _deck: Control
var _map: RailMap
var _board: Panel
var _point_name: Label
var _destination: Label
var _current_line: Label
var _speed: Label
var _points: Button
var _gear: Button
var _view: Button
var _pause: Button
var _horn: Button
var _accelerator: Button
var _brake: Button
var _pause_layer: Control
var _pause_card: Panel
var _resume: Button
var _message: Label
var _pause_message: Label
var _actions: Dictionary[Button, Signal] = {}
var _pedals: Dictionary[Button, String] = {}
var _touches: Dictionary[int, String] = {}
var _paused := false
var _opposite_bottom := false
var _message_remaining := 0.0
var _interface_scale := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_deck = Control.new()
	_deck.name = "RailDeck"
	_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_deck)
	_board = Panel.new()
	_board.name = "DestinationBoard"
	_board.size = Vector2(292, 112)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_theme_stylebox_override("panel", _style(INK, Color("7d9b8e")))
	_deck.add_child(_board)
	_point_name = _label(_board, "WEST POINT", Rect2(16, 7, 260, 28), 19, TEAL)
	_point_name.name = "UpcomingPoints"
	_destination = _label(_board, "Orchard Line", Rect2(14, 31, 264, 43), 35, CREAM, true)
	_destination.name = "SelectedBranch"
	_current_line = _label(_board, "ALDER VALE RAILWAY", Rect2(16, 78, 260, 24), 15, Color("b2bdb0"))
	_map = RailMap.new()
	_map.name = "RailMap"
	_map.size = Vector2(250, 158)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck.add_child(_map)
	_view = _button(_deck, "View", "CAB VIEW", Vector2(128, 48), CREAM, INK, 21, view_requested)
	_pause = _button(_deck, "Pause", "PAUSE", Vector2(97, 48), CREAM, INK, 22, pause_requested)
	_points = _button(_deck, "Points", "POINTS  ⇄", Vector2(220, 65), GOLD, INK, 33, points_requested)
	_gear = _button(_deck, "Gear", "GEAR  D", Vector2(128, 52), TEAL, INK, 25, gear_requested)
	_horn = _button(_deck, "Horn", "HORN", Vector2(128, 52), CREAM, INK, 25, horn_requested)
	_accelerator = _pedal("Accelerator", "GO", "accelerate", CORAL)
	_brake = _pedal("Brake", "BRAKE", "brake", INK)
	var speed_board := Panel.new()
	speed_board.name = "SpeedBoard"
	speed_board.size = Vector2(170, 78)
	speed_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_board.add_theme_stylebox_override("panel", _style(Color(0.055, 0.13, 0.16, 0.86)))
	_deck.add_child(speed_board)
	_speed = _label(speed_board, "0", Rect2(8, -2, 95, 77), 59, CREAM, true)
	_speed.name = "Speed"
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(speed_board, "KM/H", Rect2(112, 36, 51, 29), 16, CREAM)
	_message = _label(_deck, "", Rect2(0, 0, 650, 48), 24, CREAM, true)
	_message.name = "RailMessage"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_shadow_color", INK)
	_message.add_theme_constant_override("shadow_offset_y", 2)
	_message.hide()
	_build_pause()
	resized.connect(_layout)
	_layout()
	if _network != null:
		_map.setup(_network)
	set_paused(_paused)

func _build_pause() -> void:
	_pause_layer = Control.new()
	_pause_layer.name = "RailPause"
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.035, 0.075, 0.08, 0.49)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_layer.add_child(dim)
	_pause_card = Panel.new()
	_pause_card.name = "PauseCard"
	_pause_card.size = Vector2(408, 486)
	_pause_card.add_theme_stylebox_override("panel", _style(CREAM))
	_pause_layer.add_child(_pause_card)
	_label(_pause_card, "ALL STOP", Rect2(23, 20, 362, 96), 81, INK, true)
	_resume = _button(_pause_card, "Resume", "RESUME", Vector2(352, 65), CORAL, CREAM, 37, pause_requested)
	_resume.position = Vector2(28, 135)
	var restart := _button(_pause_card, "Restart", "RETURN TO STATION", Vector2(352, 60), TEAL, INK, 29, restart_requested)
	restart.position = Vector2(28, 215)
	var center := _button(_pause_card, "CenterView", "CENTRE VIEW", Vector2(352, 60), TEAL, INK, 30, center_requested)
	center.position = Vector2(28, 290)
	var garage := _button(_pause_card, "Garage", "GARAGE", Vector2(352, 60), INK, CREAM, 31, garage_requested)
	garage.position = Vector2(28, 365)
	_pause_message = _label(_pause_card, "", Rect2(28, 437, 352, 29), 21, INK)
	_pause_message.name = "PauseMessage"
	_pause_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_message.hide()

func _style(background: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(6)
	style.border_color = border
	style.set_border_width_all(1)
	return style

func _label(parent: Node, text: String, rect: Rect2, font_size: int, color: Color, display := false) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", DISPLAY if display else BODY)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, node_name: String, text: String, dimensions: Vector2, background: Color, foreground: Color, font_size: int, action: Signal) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.size = dimensions
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", DISPLAY)
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, foreground)
	button.add_theme_stylebox_override("normal", _style(background))
	button.add_theme_stylebox_override("hover", _style(background.lightened(0.08)))
	button.add_theme_stylebox_override("pressed", _style(background.darkened(0.13)))
	button.add_theme_stylebox_override("disabled", _style(background.darkened(0.22)))
	button.pressed.connect(action.emit)
	_actions[button] = action
	parent.add_child(button)
	return button

func _pedal(node_name: String, text: String, action: String, background: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.size = Vector2(128, 118)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", DISPLAY)
	button.add_theme_font_size_override("font_size", 33)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", CREAM)
	button.add_theme_color_override("font_pressed_color", CREAM)
	button.add_theme_stylebox_override("normal", _style(Color(background, 0.83), CREAM))
	button.add_theme_stylebox_override("hover", _style(background, CREAM))
	button.add_theme_stylebox_override("pressed", _style(background.lightened(0.1), GOLD))
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))
	_pedals[button] = action
	_deck.add_child(button)
	return button

func _layout() -> void:
	if _deck == null:
		return
	pivot_offset = size * 0.5
	_interface_scale = minf(size.x / 1280.0, size.y / 800.0)
	var view := size / _interface_scale
	_deck.scale = Vector2.ONE * _interface_scale
	_deck.size = view
	_board.position = Vector2(24, 23)
	_map.position = Vector2(view.x - _map.size.x - 24, 23)
	_view.position = Vector2(view.x * 0.5 - 117, 23)
	_pause.position = Vector2(view.x * 0.5 + 21, 23)
	var pedal_y := view.y * 0.61 - 59
	_brake.position = Vector2(34, pedal_y)
	_accelerator.position = Vector2(view.x - 162, pedal_y)
	_points.position = Vector2(view.x - 244, pedal_y - 85)
	_horn.position = Vector2(34, pedal_y - 72)
	_gear.position = Vector2(view.x - 162, pedal_y + 135)
	_deck.get_node("SpeedBoard").position = Vector2(view.x * 0.5 - 85, view.y - 101)
	_message.position = Vector2(view.x * 0.5 - 325, 190)
	_pause_layer.size = size
	_pause_card.scale = Vector2.ONE * _interface_scale
	_pause_card.position = (size - _pause_card.size * _interface_scale) * 0.5

func setup(network: RefCounted) -> void:
	_network = network
	if _map != null:
		_map.setup(network)

func set_status(speed_kph: float, reverse: bool, current_edge: int, upcoming: Dictionary, train_pose: Transform3D, cab_view: bool) -> void:
	_speed.text = str(roundi(absf(speed_kph)))
	_gear.text = "GEAR  R" if reverse else "GEAR  D"
	_view.text = ("OBSERVATION" if reverse else "CAB VIEW") if cab_view else "CHASE VIEW"
	_gear.disabled = absf(speed_kph) > SHIFT_MAX_KPH
	_current_line.text = "ON  " + _network.EDGE_NAMES[current_edge].to_upper()
	var point_id: int = upcoming.id
	_point_name.text = "%s  ·  %d m" % [_network.POINT_NAMES[point_id].to_upper(), roundi(upcoming.distance)]
	_destination.text = _network.EDGE_NAMES[int(upcoming.branch)]
	_map.current_edge = current_edge
	_map.next_edge = int(upcoming.branch)
	_map.point_id = point_id
	_map.train_position = Vector2(train_pose.origin.x, train_pose.origin.z)
	var forward := -train_pose.basis.z
	_map.train_forward = Vector2(forward.x, forward.z).normalized() * (-1.0 if reverse else 1.0)
	_map.queue_redraw()

func set_paused(paused: bool) -> void:
	_paused = paused
	if _deck == null:
		return
	_touches.clear()
	for pedal: Button in _pedals:
		Input.action_release(_pedals[pedal])
		pedal.set_pressed_no_signal(false)
	_deck.visible = not paused
	_pause_layer.visible = paused
	_message.hide()
	_pause_message.hide()
	if paused:
		_resume.focus_mode = Control.FOCUS_ALL
		_resume.grab_focus()
	else:
		_resume.release_focus()

func set_opposite_bottom(opposite: bool) -> void:
	if _opposite_bottom == opposite:
		return
	_opposite_bottom = opposite
	rotation = PI if opposite else 0.0

func toast(text: String) -> void:
	var target := _pause_message if _paused else _message
	target.text = text
	target.visible = not text.is_empty()
	_message_remaining = 2.6

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not event.pressed:
			if not _touches.has(event.index):
				return
			var action: String = _touches[event.index]
			_touches.erase(event.index)
			if not action.is_empty() and not _touches.values().has(action):
				Input.action_release(action)
				for pedal: Button in _pedals:
					if _pedals[pedal] == action:
						pedal.set_pressed_no_signal(false)
			get_viewport().set_input_as_handled()
			return
		for button: Button in _actions:
			if not _contains_touch(button, event.position):
				continue
			_touches[event.index] = ""
			get_viewport().set_input_as_handled()
			_actions[button].emit()
			return
		for pedal: Button in _pedals:
			if not _contains_touch(pedal, event.position):
				continue
			var action: String = _pedals[pedal]
			_touches[event.index] = action
			Input.action_press(action)
			pedal.set_pressed_no_signal(true)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenDrag and _touches.has(event.index):
		get_viewport().set_input_as_handled()

func _contains_touch(button: Button, point: Vector2) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	var local := button.get_global_transform_with_canvas().affine_inverse() * point
	return Rect2(Vector2.ZERO, button.size).has_point(local)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touches.clear()
		for pedal: Button in _pedals:
			Input.action_release(_pedals[pedal])
			pedal.set_pressed_no_signal(false)

func _exit_tree() -> void:
	for action: String in _pedals.values():
		Input.action_release(action)

func _process(delta: float) -> void:
	if _message_remaining > 0.0:
		_message_remaining -= delta
		if _message_remaining <= 0.0:
			_message.hide()
			_pause_message.hide()
