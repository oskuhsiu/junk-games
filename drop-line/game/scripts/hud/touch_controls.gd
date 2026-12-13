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

static func content_rect(control: Control) -> Rect2:
	var bounds := Rect2(Vector2.ZERO, control.size)
	if OS.has_feature("mobile"):
		var screen_bounds := Rect2(DisplayServer.get_display_safe_area())
		bounds = bounds.intersection(control.get_screen_transform().affine_inverse() * screen_bounds)
	return bounds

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
	var bounds := content_rect(self)
	var margin := clampf(bounds.size.x * 0.04, 18.0, 34.0)
	var pedal_scale := minf(1.0, (bounds.size.x - margin * 3.0) / (PEDAL_SIZE.x * 2.0))
	_brake.scale = Vector2.ONE * pedal_scale
	_tuck.scale = Vector2.ONE * pedal_scale
	var pedal_y := bounds.end.y - 58.0 - PEDAL_SIZE.y * pedal_scale * 0.5
	_brake.position = Vector2(bounds.position.x + margin + PEDAL_SIZE.x * pedal_scale * 0.5, pedal_y)
	_tuck.position = Vector2(bounds.end.x - margin - PEDAL_SIZE.x * pedal_scale * 0.5, pedal_y)
	var shortcut_scale := minf(1.0, (bounds.size.x - margin * 2.0 - 24.0) / (SHORTCUT_SIZE.x * 3.0))
	var step := SHORTCUT_SIZE.x * shortcut_scale + 12.0
	var row_y := bounds.position.y + (150.0 if bounds.size.x < 960.0 else 56.0)
	if bounds.size.y > bounds.size.x:
		row_y = bounds.end.y - 200.0
	for button: TouchScreenButton in [_recenter, _restart, _camera]:
		button.scale = Vector2.ONE * shortcut_scale
	_recenter.position = Vector2(bounds.get_center().x - step, row_y)
	_restart.position = Vector2(bounds.get_center().x, row_y)
	_camera.position = Vector2(bounds.get_center().x + step, row_y)

func _button(caption: String, dimensions: Vector2, font_size: int, action: StringName = &"") -> TouchScreenButton:
	var button := TouchScreenButton.new()
	button.name = caption
	button.action = action
	if action != &"":
		button.process_mode = Node.PROCESS_MODE_PAUSABLE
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
