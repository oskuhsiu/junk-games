class_name AlderRailHud
extends Control

signal points_requested
signal horn_requested
signal view_requested
signal zoom_in_requested
signal zoom_out_requested
signal pause_requested
signal restart_requested
signal center_requested
signal notch_requested(notch: int)
signal door_requested
signal garage_requested
signal train_requested(train_id: int)

const Stock := preload("res://scripts/alder_rail_stock.gd")
const Crossings := preload("res://scripts/alder_rail_crossings.gd")
const INK := Color("152d35")
const CREAM := Color("faedce")
const CORAL := Color("c74224")
const TEAL := Color("a6d7c4")
const GOLD := Color("ffd38a")
const DISPLAY := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const BODY := preload("res://assets/type/Barlow-SemiBold.ttf")
class Throttle extends Control:
	var selected_notch := 0

	func _draw() -> void:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(0.055, 0.13, 0.16, 0.9)
		panel.border_color = CREAM
		panel.set_border_width_all(1)
		panel.set_corner_radius_all(6)
		draw_style_box(panel, Rect2(Vector2.ZERO, size))
		draw_string(AppLocale.body_font(), Vector2(8, -9), AppLocale.t("Throttle"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CREAM)
		for notch in range(-3, 9):
			var y := 14.0 + (8 - notch) * (size.y - 28.0) / 11.0
			var caption := "F%d" % notch if notch > 0 else ("R%d" % -notch if notch < 0 else "0")
			var selected := notch == selected_notch
			if selected:
				draw_style_box(panel, Rect2(4, y - 11, size.x - 8, 22))
				draw_rect(Rect2(52, y - 8, 47, 16), CORAL)
			draw_string(AppLocale.body_font(), Vector2(13, y + 6), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, GOLD if selected else CREAM)
			draw_line(Vector2(58, y), Vector2(92, y), CREAM, 2.0)


class RailMap extends Control:
	var network: RefCounted
	var world_lines: Array[PackedVector2Array] = []
	var projected_lines: Array[PackedVector2Array] = []
	var point_positions := PackedVector2Array()
	var station_positions := PackedVector2Array()
	var crossing_positions := PackedVector2Array()
	var crossing_states: Array = []
	var crossing_clock := 0.0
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

	func setup(source: RefCounted, states: Array = []) -> void:
		network = source
		crossing_states = states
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
		for index in network.JUNCTIONS.size():
			var world: Vector3 = network.junction_position(index)
			point_positions.append(map_point(Vector2(world.x, world.z)))
		station_positions.clear()
		for station in network.stations:
			var frame: Transform3D = network.edge_frame(station.edge, station.stop_m)
			station_positions.append(map_point(Vector2(frame.origin.x, frame.origin.z)))
		crossing_positions.clear()
		for crossing in network.crossings:
			var frame: Transform3D = network.edge_frame(crossing.edge, crossing.distance_m)
			crossing_positions.append(map_point(Vector2(frame.origin.x, frame.origin.z)))
		queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			crossing_clock += delta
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
		for station: Vector2 in station_positions:
			draw_rect(Rect2(station - Vector2(4, 4), Vector2(8, 8)), INK)
			draw_rect(Rect2(station - Vector2(2.5, 2.5), Vector2(5, 5)), CREAM)
		for index in crossing_positions.size():
			var crossing := crossing_positions[index]
			var tint := GOLD
			if index < crossing_states.size():
				var state: Dictionary = crossing_states[index]
				var flashing: bool = state.phase in [Crossings.Phase.WARNING, Crossings.Phase.CLOSED] or (state.phase == Crossings.Phase.REOPENING and state.arm_fraction > 0.5)
				if flashing:
					tint = CORAL.lerp(Color("ffb28b"), (sin(crossing_clock * TAU / 0.72) + 1.0) * 0.5)
			draw_circle(crossing, 4.0, INK, true, -1.0, true)
			draw_line(crossing - Vector2(2.5, 2.5), crossing + Vector2(2.5, 2.5), tint, 1.7, true)
			draw_line(crossing - Vector2(2.5, -2.5), crossing + Vector2(2.5, -2.5), tint, 1.7, true)
		var marker := map_point(train_position)
		var side := train_forward.orthogonal()
		draw_circle(marker, 7.0, INK, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([marker + train_forward * 8.0, marker - train_forward * 5.0 + side * 4.5, marker - train_forward * 3.0, marker - train_forward * 5.0 - side * 4.5]), Color("ff916d"))


var _train_id := 0
var _train_short_name := "ALDER 27"
var _train_buttons: Array[Button] = []
var _crossing_states: Array = []
var _network: RefCounted
var _deck: Control
var _map: RailMap
var _board: Panel
var _point_name: Label
var _destination: Label
var _current_line: Label
var _speed: Label
var _points: Button
var _view: Button
var _zoom_out: Button
var _zoom_in: Button
var _pause: Button
var _horn: Button
var _throttle: Throttle
var _door: Button
var _doors_open := false
var _target: Label
var _service_board: Panel
var _station: Label
var _service_status: Label
var _passengers: Label
var _fare: Label
var _earned: Label
var _earned_remaining := 0.0
var _throttle_pointer := -1
var _throttle_touch := false
var _throttle_captured := false
var _throttle_inverse := Transform2D.IDENTITY
var _pointer_notch := 100
var _brake: Button
var _pause_layer: Control
var _pause_card: Panel
var _resume: Button
var _message: Label
var _pause_message: Label
var _actions: Dictionary[Button, Signal] = {}
var _touches: Dictionary[int, bool] = {}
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
	_map.size = Vector2(300, 196)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck.add_child(_map)
	_view = _button(_deck, "View", "CAB VIEW", Vector2(128, 48), CREAM, INK, 21, view_requested)
	_zoom_out = _button(_deck, "ZoomOut", "−", Vector2(61, 42), CREAM, INK, 26, zoom_out_requested)
	_zoom_in = _button(_deck, "ZoomIn", "+", Vector2(61, 42), CREAM, INK, 26, zoom_in_requested)
	_pause = _button(_deck, "Pause", "PAUSE", Vector2(97, 48), CREAM, INK, 22, pause_requested)
	_points = _button(_deck, "Points", "POINTS  ⇄", Vector2(220, 65), GOLD, INK, 33, points_requested)
	_horn = _button(_deck, "Horn", "HORN", Vector2(128, 52), CREAM, INK, 25, horn_requested)
	_throttle = Throttle.new()
	_throttle.name = "Throttle"
	_throttle.size = Vector2(112, 320)
	_throttle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck.add_child(_throttle)
	_door = _button(_deck, "Door", "", Vector2(128, 52), TEAL, INK, 23, door_requested)
	_door.draw.connect(_draw_door_icon)
	_service_board = Panel.new()
	_service_board.name = "ServiceBoard"
	_service_board.size = Vector2(292, 210)
	_service_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_service_board.add_theme_stylebox_override("panel", _style(Color(0.055, 0.13, 0.16, 0.9)))
	_deck.add_child(_service_board)
	_station = _label(_service_board, "", Rect2(14, 7, 264, 31), 24, CREAM)
	_station.name = "Station"
	_service_status = _label(_service_board, "", Rect2(14, 40, 264, 25), 18, GOLD)
	_service_status.name = "ServiceStatus"
	_passengers = _label(_service_board, "", Rect2(14, 69, 264, 101), 17, CREAM)
	_passengers.name = "Passengers"
	_passengers.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_fare = _label(_service_board, "$0", Rect2(14, 170, 160, 33), 29, GOLD, true)
	_fare.name = "Fare"
	_earned = _label(_service_board, "+1", Rect2(179, 170, 90, 33), 27, TEAL, true)
	_earned.name = "Earned"
	_earned.hide()
	_brake = _pedal("Brake", "BRAKE", INK)
	_brake.button_down.connect(func() -> void: Input.action_press("brake"))
	_brake.button_up.connect(func() -> void: Input.action_release("brake"))
	var speed_board := Panel.new()
	speed_board.name = "SpeedBoard"
	speed_board.size = Vector2(170, 107)
	speed_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_board.add_theme_stylebox_override("panel", _style(Color(0.055, 0.13, 0.16, 0.86)))
	_deck.add_child(speed_board)
	_speed = _label(speed_board, "0", Rect2(8, -2, 95, 77), 59, CREAM, true)
	_speed.name = "Speed"
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(speed_board, "KM/H", Rect2(112, 36, 51, 29), 16, CREAM)
	_target = _label(speed_board, "0 · 0 km/h", Rect2(8, 75, 154, 27), 19, GOLD)
	_target.name = "DriveTarget"
	_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
		_map.setup(_network, _crossing_states)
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
	_pause_card.size = Vector2(408, 550)
	_pause_card.add_theme_stylebox_override("panel", _style(CREAM))
	_pause_layer.add_child(_pause_card)
	_label(_pause_card, "ALL STOP", Rect2(23, 20, 362, 96), 81, INK, true)
	var train_node_names := ["TrainAlder27", "TrainPuyuma", "TrainTaroko", "TrainEMU3000"]
	for train_id in Stock.train_count():
		var spec: Dictionary = Stock.train_spec(train_id)
		var button := Button.new()
		button.name = train_node_names[train_id]
		button.text = AppLocale.t(spec.short_name)
		button.position = Vector2(28 + train_id * 90, 127)
		button.size = Vector2(82, 49)
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.add_theme_font_override("font", AppLocale.title_font())
		button.add_theme_font_size_override("font_size", 19)
		button.pressed.connect(train_requested.emit.bind(train_id))
		_pause_card.add_child(button)
		_train_buttons.append(button)
	set_train(_train_id)
	_resume = _button(_pause_card, "Resume", "RESUME", Vector2(352, 65), CORAL, CREAM, 37, pause_requested)
	_resume.position = Vector2(28, 195)
	var restart := _button(_pause_card, "Restart", "RETURN TO STATION", Vector2(352, 60), TEAL, INK, 29, restart_requested)
	restart.position = Vector2(28, 275)
	var center := _button(_pause_card, "CenterView", "CENTRE VIEW", Vector2(352, 60), TEAL, INK, 30, center_requested)
	center.position = Vector2(28, 350)
	var garage := _button(_pause_card, "Garage", "GARAGE", Vector2(352, 60), INK, CREAM, 31, garage_requested)
	garage.position = Vector2(28, 425)
	_pause_message = _label(_pause_card, "", Rect2(28, 503, 352, 29), 21, INK)
	_pause_message.name = "PauseMessage"
	_pause_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_message.hide()
	var controls: Array[Button] = [_resume, restart, center, garage]
	for index in controls.size():
		var button := controls[index]
		button.focus_mode = Control.FOCUS_ALL
		if index + 1 < controls.size():
			button.focus_neighbor_bottom = button.get_path_to(controls[index + 1])
			controls[index + 1].focus_neighbor_top = controls[index + 1].get_path_to(button)
	for index in _train_buttons.size():
		var button := _train_buttons[index]
		button.focus_neighbor_left = button.get_path_to(_train_buttons[posmod(index - 1, _train_buttons.size())])
		button.focus_neighbor_right = button.get_path_to(_train_buttons[(index + 1) % _train_buttons.size()])
		button.focus_neighbor_bottom = button.get_path_to(_resume)
	_resume.focus_neighbor_top = _resume.get_path_to(_train_buttons[_train_id])

func _style(background: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(6)
	style.border_color = border
	style.set_border_width_all(1)
	return style

func _label(parent: Node, text: String, rect: Rect2, font_size: int, color: Color, display := false) -> Label:
	var label := Label.new()
	label.text = AppLocale.t(text)
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", AppLocale.title_font() if display else AppLocale.body_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, node_name: String, text: String, dimensions: Vector2, background: Color, foreground: Color, font_size: int, action: Signal) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = AppLocale.t(text)
	button.size = dimensions
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", AppLocale.title_font())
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

func _pedal(node_name: String, text: String, background: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = AppLocale.t(text)
	button.size = Vector2(128, 118)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", AppLocale.title_font())
	button.add_theme_font_size_override("font_size", 33)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", CREAM)
	button.add_theme_color_override("font_pressed_color", CREAM)
	button.add_theme_stylebox_override("normal", _style(Color(background, 0.83), CREAM))
	button.add_theme_stylebox_override("hover", _style(background, CREAM))
	button.add_theme_stylebox_override("pressed", _style(background.lightened(0.1), GOLD))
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
	_service_board.position = Vector2(24, 143)
	_map.position = Vector2(view.x - _map.size.x - 24, 23)
	_view.position = Vector2(view.x * 0.5 - 117, 23)
	_zoom_out.position = Vector2(_view.position.x, 79)
	_zoom_in.position = Vector2(_view.position.x + 67, 79)
	_pause.position = Vector2(view.x * 0.5 + 21, 23)
	var pedal_y := view.y * 0.61 - 59
	_brake.position = Vector2(34, pedal_y)
	_throttle.position = Vector2(view.x - 152, view.y - 350)
	_door.position = _brake.position + Vector2(0, _brake.size.y + 8)
	_points.position = Vector2(view.x - 244, view.y - 455)
	_horn.position = Vector2(34, pedal_y - 72)
	_deck.get_node("SpeedBoard").position = Vector2(view.x * 0.5 - 85, view.y - 130)
	_message.position = Vector2(view.x * 0.5 - 325, 190)
	_pause_layer.size = size
	_pause_card.scale = Vector2.ONE * _interface_scale
	_pause_card.position = (size - _pause_card.size * _interface_scale) * 0.5

func setup(network: RefCounted, crossing_states: Array = []) -> void:
	_network = network
	_crossing_states = crossing_states
	if _map != null:
		_map.setup(network, crossing_states)

func set_train(train_id: int) -> void:
	_train_id = train_id
	_train_short_name = Stock.train_spec(train_id).short_name
	for index in _train_buttons.size():
		var button := _train_buttons[index]
		var selected := index == train_id
		var background := INK if selected else Color("e3d5b5")
		var foreground := GOLD if selected else INK
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, foreground)
		button.add_theme_stylebox_override("normal", _style(background, GOLD if selected else INK))
		button.add_theme_stylebox_override("hover", _style(background.lightened(0.09), GOLD))
		button.add_theme_stylebox_override("pressed", _style(background.darkened(0.09), GOLD))
		var focus := _style(background, CORAL)
		focus.set_border_width_all(3)
		button.add_theme_stylebox_override("focus", focus)
	if _resume != null:
		_resume.focus_neighbor_top = _resume.get_path_to(_train_buttons[train_id])

func set_status(speed_kph: float, reverse: bool, current_edge: int, upcoming: Dictionary, train_pose: Transform3D, cab_view: bool) -> void:
	_speed.text = str(roundi(absf(speed_kph)))
	_view.text = AppLocale.t(("OBSERVATION" if reverse else "CAB VIEW") if cab_view else "CHASE VIEW")
	var current_name: String = _network.EDGE_NAMES[current_edge]
	_current_line.text = "%s  ·  %s" % [AppLocale.t(_train_short_name), ("位於 " + AppLocale.t(current_name)) if AppLocale.is_zh() else ("ON " + current_name.to_upper())]
	var point_id: int = upcoming.id
	var point_label: String = AppLocale.t(_network.POINT_NAMES[point_id]) if AppLocale.is_zh() else _network.POINT_NAMES[point_id].to_upper()
	_point_name.text = "%s  ·  %d m" % [point_label, roundi(upcoming.distance)]
	_destination.text = AppLocale.t(_network.EDGE_NAMES[int(upcoming.branch)])
	_map.current_edge = current_edge
	_map.next_edge = int(upcoming.branch)
	_map.point_id = point_id
	_map.train_position = Vector2(train_pose.origin.x, train_pose.origin.z)
	var forward := -train_pose.basis.z
	_map.train_forward = Vector2(forward.x, forward.z).normalized() * (-1.0 if reverse else 1.0)
	_map.queue_redraw()

func set_chase_zoom(visible_controls: bool, can_zoom_in: bool, can_zoom_out: bool) -> void:
	_zoom_out.visible = visible_controls
	_zoom_in.visible = visible_controls
	_zoom_in.disabled = not can_zoom_in
	_zoom_out.disabled = not can_zoom_out


func set_paused(paused: bool) -> void:
	_paused = paused
	if _deck == null:
		return
	_clear_inputs()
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
	target.text = AppLocale.t(text)
	target.visible = not text.is_empty()
	_message_remaining = 2.6

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			get_viewport().set_input_as_handled()
			return
	if _handle_throttle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.canceled or not event.pressed:
			if not _touches.has(event.index):
				return
			var braking: bool = _touches[event.index]
			_touches.erase(event.index)
			if braking and not _touches.values().has(true):
				Input.action_release("brake")
				_brake.set_pressed_no_signal(false)
			get_viewport().set_input_as_handled()
			return
		for index in _train_buttons.size():
			if _contains_touch(_train_buttons[index], event.position):
				_touches[event.index] = false
				get_viewport().set_input_as_handled()
				train_requested.emit(index)
				return
		for button: Button in _actions:
			if not _contains_touch(button, event.position):
				continue
			_touches[event.index] = false
			get_viewport().set_input_as_handled()
			_actions[button].emit()
			return
		if _contains_touch(_brake, event.position):
			_touches[event.index] = true
			Input.action_press("brake")
			_brake.set_pressed_no_signal(true)
			get_viewport().set_input_as_handled()
	if event is InputEventScreenDrag and _touches.has(event.index):
		get_viewport().set_input_as_handled()

func _contains_touch(button: Button, point: Vector2) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	var local := button.get_global_transform_with_canvas().affine_inverse() * point
	return Rect2(Vector2.ZERO, button.size).has_point(local)

func _exit_tree() -> void:
	_clear_inputs()

func _clear_inputs() -> void:
	_throttle_captured = false
	_throttle_pointer = -1
	_pointer_notch = 100
	_touches.clear()
	Input.action_release("brake")
	_brake.set_pressed_no_signal(false)

func _process(delta: float) -> void:
	if _earned_remaining > 0.0:
		_earned_remaining -= delta
		_earned.visible = _earned_remaining > 0.0
	if _message_remaining > 0.0:
		_message_remaining -= delta
		if _message_remaining <= 0.0:
			_message.hide()
			_pause_message.hide()

func set_drive_notch(notch: int, target_kph: float) -> void:
	_throttle.selected_notch = notch
	_throttle.queue_redraw()
	var caption := "F%d" % notch if notch > 0 else ("R%d" % -notch if notch < 0 else "0")
	_target.text = "%s · %s km/h" % [caption, str(absf(target_kph))]

func _draw_door_icon() -> void:
	var frame_size := Vector2(48, 34)
	var origin := (_door.size - frame_size) * 0.5
	_door.draw_rect(Rect2(origin, frame_size), INK, false, 2.0)
	var panel_size := Vector2(10 if _doors_open else 20, 28)
	for x: float in [3.0, frame_size.x - 3.0 - panel_size.x]:
		var panel := origin + Vector2(x, 3)
		_door.draw_rect(Rect2(panel, panel_size), INK)
		var window := panel + Vector2((panel_size.x - 6) * 0.5, 5)
		_door.draw_rect(Rect2(window, Vector2(6, 9)), CREAM)

func update_service(station_text: String, status_text: String, passenger_text: String, fare_total: int, doors_open: bool, earned: int = 0) -> void:
	_station.text = station_text
	_service_status.text = AppLocale.t(status_text)
	_passengers.text = passenger_text
	_fare.text = "$%d" % fare_total
	if _doors_open != doors_open:
		_doors_open = doors_open
		_door.queue_redraw()
	var door_action := AppLocale.t("CLOSE DOOR" if doors_open else "OPEN DOOR")
	if _door.accessibility_name != door_action:
		_door.accessibility_name = door_action
		if not OS.has_feature("mobile"):
			_door.tooltip_text = "%s (O)" % door_action
	if earned > 0:
		_earned.text = "+%d" % earned
		_earned_remaining = 1.6
		_earned.show()
	elif fare_total == 0:
		_earned_remaining = 0.0
		_earned.hide()

func _handle_throttle(event: InputEvent) -> bool:
	if _paused:
		return false
	var point := Vector2.ZERO
	var pointer := -1
	var touch := false
	var pressed := false
	var released := false
	if event is InputEventScreenTouch:
		point = event.position
		pointer = event.index
		touch = true
		pressed = event.pressed and not event.canceled
		released = not event.pressed or event.canceled
	elif event is InputEventScreenDrag:
		point = event.position
		pointer = event.index
		touch = true
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		point = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventMouseMotion:
		point = event.position
	else:
		return false
	if _throttle_captured:
		if pointer != _throttle_pointer or touch != _throttle_touch:
			return false
		if released:
			_throttle_captured = false
			_throttle_pointer = -1
			return true
	elif pressed:
		var inverse := _throttle.get_global_transform_with_canvas().affine_inverse()
		if not Rect2(Vector2.ZERO, _throttle.size).has_point(inverse * point):
			return false
		_throttle_inverse = inverse
		_throttle_pointer = pointer
		_throttle_touch = touch
		_throttle_captured = true
		_pointer_notch = 100
	else:
		return false
	var local := _throttle_inverse * point
	var t := clampf((local.y - 14.0) / (_throttle.size.y - 28.0), 0.0, 1.0)
	var notch := roundi(8.0 - 11.0 * t)
	if notch != _pointer_notch:
		_pointer_notch = notch
		notch_requested.emit(notch)
	return true
