extends CanvasLayer

signal closed

const Themes := preload("res://themes.gd")
const INK := Color("382b30")
const CREAM := Color("fff2d4")

const Board := preload("res://board.gd")
var _board: Board
var _choice := 0
var _locks := Vector3i.ZERO
var _samples := HBoxContainer.new()
var _rows: Array[HBoxContainer] = []
var _title := Label.new()

func _ready() -> void:
	hide()
	layer = 5
	var screen := ColorRect.new()
	screen.color = Color("102f32")
	var theme := Theme.new()
	theme.default_font = preload("res://art/MazeTC.ttf")
	theme.default_font_size = 25
	screen.theme = theme
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	center.add_child(column)
	column.add_theme_constant_override("separation", 22)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 44)
	_title.add_theme_color_override("font_color", CREAM)
	column.add_child(_title)
	column.add_child(_samples)
	_samples.alignment = BoxContainer.ALIGNMENT_CENTER
	_samples.add_theme_constant_override("separation", 9)
	for i in Themes.SETS.size():
		var entry: Array = Themes.SETS[i]
		var button := _button(_samples, entry[1], 125)
		button.add_theme_font_size_override("font_size", 23)
		button.custom_minimum_size.y = 154
		button.icon = load("res://art/%s_sample.png" % entry[0])
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 101)
		button.focus_entered.connect(_preview.bind(i))
		button.pressed.connect(_apply.bind(i))
	for axis in 3:
		var row := HBoxContainer.new()
		column.add_child(row)
		_rows.append(row)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.text = ["介面", "材質", "模型"][axis]
		label.custom_minimum_size.x = 86
		label.add_theme_color_override("font_color", CREAM)
		row.add_child(label)
		for j in 4:
			var button := _button(row, ["自動", "低", "中", "高"][j], 119)
			button.toggle_mode = true
			button.pressed.connect(_select.bind(axis, j - 1))
	var actions := HBoxContainer.new()
	column.add_child(actions)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 22)
	_button(actions, "取消", 168).pressed.connect(cancel)
	_button(actions, "套用", 168).pressed.connect(func(): _apply(_choice))

func _button(row: HBoxContainer, caption: String, width: int) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(width, 58)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(10)
		style.bg_color = CREAM
		if state == "hover":
			style.bg_color = Color("fffdf3")
		elif state in ["pressed", "hover_pressed"]:
			style.bg_color = Color("f9bc65")
		elif state == "focus":
			style.draw_center = false
			style.border_color = Color("fd8129")
			style.set_border_width_all(5)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", INK)
	row.add_child(button)
	return button

func open(board: Board) -> void:
	_board = board
	for axis in 3:
		_select(axis, board.quality.locks[axis])
	show()
	_preview(board.theme_id)
	_samples.get_child(_choice).grab_focus()

func _preview(id: int) -> void:
	_choice = id
	_title.text = "主題與畫質"
	for i in _samples.get_child_count():
		_samples.get_child(i).modulate = Color.WHITE if i == id else Color("adc3c4")

func _select(axis: int, value: int) -> void:
	_locks[axis] = value
	for i in 4:
		_rows[axis].get_child(i + 1).set_pressed_no_signal(i == value + 1)

func _apply(id: int) -> void:
	if not _board.set_theme_id(id):
		_title.text = "載入失敗  請重試"
		return
	_board.quality.configure(_locks)
	cancel()

func cancel() -> void:
	hide()
	closed.emit()
