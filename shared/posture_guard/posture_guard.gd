extends CanvasLayer

const PAUSE_DEGREES := 25.0
const RESUME_DEGREES := 35.0
const HOLD_SECONDS := 1.0
const REMINDER := "抬頭玩"
const POSTER_SIZE := Vector2(1448, 1086)
const LAYERS := [
	[Vector2(370, 150), 428, 34, -6],
	[Vector2(1150, 1030), 404, 39, -6],
	[Vector2(295, 840), 100, 25, 0],
	[Vector2(1230, 455), 224, 67, -1],
	[Vector2(570, 760), 192, 55, -1],
	[Vector2(1226, 174), 110, 148, 0],
	[Vector2(149, 512), 75, 130, 0],
	[Vector2(237, 957), 128, 152, 0],
	[Vector2(1298, 716), 74, 43, 0],
	[Vector2(1252, 281), 42, 50, 0],
	[Vector2(721, 383), 44, 48, 0],
	[Vector2(164, 670), 36, 45, 0],
	[Vector2(424, 1046), 36, 33, 0],
	[Vector2(1384, 1056), 22, 64, 0],
	[POSTER_SIZE / 2, 282, 255, 0],
]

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
	var hud := get_tree().get_first_node_in_group(&"posture_hud") as Control
	if hud != null and hud.is_visible_in_tree():
		_cover.pivot_offset_ratio = Vector2(0.5, 0.5)
		_cover.rotation = hud.rotation
	var font := FontVariation.new()
	font.base_font = load("res://posture_guard/ReminderTC.ttf")
	font.variation_embolden = 0.22
	var views := 2 if get_tree().has_group(&"stereo_view") else 1
	for index in views:
		var view := Control.new()
		view.clip_contents = true
		_cover.add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view.set_anchor(SIDE_LEFT, float(index) / views, true)
		view.set_anchor(SIDE_RIGHT, float(index + 1) / views, true)
		view.draw.connect(_draw_poster.bind(view, font))
	show()

func _draw_poster(view: Control, font: Font) -> void:
	var scale := view.size / POSTER_SIZE
	for layer in LAYERS:
		var center: Vector2 = layer[0] * scale
		var font_size := roundi(layer[1] * minf(scale.x, scale.y))
		var gray: int = layer[2]
		var angle := deg_to_rad(layer[3])
		var width := font.get_string_size(REMINDER, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) / 2
		view.draw_set_transform(center, angle)
		view.draw_string(font, Vector2(-width / 2, baseline), REMINDER,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.from_rgba8(gray, gray, gray))
