extends CanvasLayer

const PAUSE_DEGREES := 20.0
const RESUME_DEGREES := 30.0
const HOLD_SECONDS := 1.0

var _flat_seconds := 0.0
var _was_paused := false
var _cover: ColorRect

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(OS.has_feature("mobile"))
	hide()

func _process(delta: float) -> void:
	var gravity := Input.get_gravity()
	if gravity.length_squared() < 1.0:
		gravity = Input.get_accelerometer()
	var tilt := 90.0
	if gravity.length_squared() >= 1.0:
		var planar := Vector2(gravity.x, gravity.y).length()
		tilt = snappedf(rad_to_deg(atan2(planar, -gravity.z)), 0.01)
	if visible:
		if tilt >= RESUME_DEGREES:
			hide()
			_cover.queue_free()
			get_viewport().gui_disable_input = false
			get_tree().paused = _was_paused
		return
	if tilt > PAUSE_DEGREES:
		_flat_seconds = 0.0
		return
	_flat_seconds += delta
	if _flat_seconds >= HOLD_SECONDS:
		_flat_seconds = 0.0
		_was_paused = get_tree().paused
		get_tree().paused = true
		get_viewport().gui_disable_input = true
		_show_reminder()

func _show_reminder() -> void:
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var font := load("res://posture_guard/ReminderTC.ttf")
	var views := 2 if get_tree().has_group(&"stereo_view") else 1
	for index in views:
		var label := Label.new()
		label.text = "抬頭玩"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", roundi(_cover.size.y / 14.0))
		_cover.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.set_anchor(SIDE_LEFT, float(index) / views, true)
		label.set_anchor(SIDE_RIGHT, float(index + 1) / views, true)
	show()
