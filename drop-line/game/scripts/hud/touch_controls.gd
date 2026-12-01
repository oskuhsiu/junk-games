extends Control

signal recenter_requested
signal restart_requested
signal camera_requested

const PEDAL_SIZE := Vector2(132.0, 68.0)
const SHORTCUT_SIZE := Vector2(116.0, 54.0)

var _brake: TouchScreenButton
var _tuck: TouchScreenButton
var _recenter: TouchScreenButton
var _restart: TouchScreenButton
var _camera: TouchScreenButton

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_brake = _button("BRAKE", PEDAL_SIZE, 19, &"touch_slide")
	_tuck = _button("TUCK", PEDAL_SIZE, 19, &"touch_tuck")
	_recenter = _button("RECENTER", SHORTCUT_SIZE, 16)
	_restart = _button("RESTART", SHORTCUT_SIZE, 16)
	_camera = _button("CAM", SHORTCUT_SIZE, 16)
	_recenter.pressed.connect(recenter_requested.emit)
	_restart.pressed.connect(restart_requested.emit)
	_camera.pressed.connect(camera_requested.emit)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_brake.position = Vector2(100.0, size.y - 92.0)
	_tuck.position = Vector2(size.x - 100.0, size.y - 92.0)
	_recenter.position = Vector2(size.x * 0.5 - 132.0, 56.0)
	_restart.position = Vector2(size.x * 0.5, 56.0)
	_camera.position = Vector2(size.x * 0.5 + 132.0, 56.0)

func _button(caption: String, dimensions: Vector2, font_size: int, action: StringName = &"") -> TouchScreenButton:
	var button := TouchScreenButton.new()
	button.name = caption
	button.action = action
	var hit_area := RectangleShape2D.new()
	hit_area.size = dimensions
	button.shape = hit_area
	button.shape_centered = false
	add_child(button)

	var resting := StyleBoxFlat.new()
	resting.bg_color = Color(0.019, 0.054, 0.082, 0.46)
	resting.border_color = Color(0.85, 0.94, 0.96, 0.50)
	resting.set_border_width_all(1)
	resting.set_corner_radius_all(14)
	var held := resting.duplicate() as StyleBoxFlat
	held.bg_color = Color(0.16, 0.36, 0.43, 0.80)
	held.border_color = Color(0.85, 0.94, 0.96, 0.84)

	var panel := Panel.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.position = -dimensions * 0.5
	panel.size = dimensions
	panel.add_theme_stylebox_override(&"panel", resting)
	button.add_child(panel)
	button.pressed.connect(panel.add_theme_stylebox_override.bind(&"panel", held))
	button.released.connect(panel.add_theme_stylebox_override.bind(&"panel", resting))

	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	panel.add_child(label)
	label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return button
