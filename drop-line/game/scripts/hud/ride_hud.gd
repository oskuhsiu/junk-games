extends Control

const Rider := preload("res://scripts/rider/rider.gd")
const TouchControls := preload("res://scripts/hud/touch_controls.gd")
const WHITE := Color("#f5fcfd")
const ALTIMETER := Color("#d0e7ed")

var _rider: Rider
var _digits: SystemFont
var _text: SystemFont
var _cue := ""
var _cue_time := 0.0
var _stage := 1
var _stage_count := 10
var _stage_time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_digits = SystemFont.new()
	_digits.font_names = PackedStringArray(["DIN Alternate", "Avenir Next Condensed", "Helvetica Neue"])
	_digits.font_weight = 700
	_text = SystemFont.new()
	_text.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Arial"])
	_text.font_weight = 600

func setup(rider: Rider) -> void:
	_rider = rider

func set_stage(stage_num: int, count: int, announce: bool = true) -> void:
	_stage = stage_num
	_stage_count = count
	_stage_time = 1.25 if announce else 0.0
	_cue = ""
	_cue_time = 0.0
	queue_redraw()

func cue(text: String, duration: float) -> void:
	_cue = text
	_cue_time = duration
	queue_redraw()

func flash_reset() -> void:
	_stage_time = 1.25
	queue_redraw()

func _process(delta: float) -> void:
	_cue_time = maxf(0.0, _cue_time - delta)
	_stage_time = maxf(0.0, _stage_time - delta)
	queue_redraw()

func _draw() -> void:
	if _rider == null:
		return
	var bounds := TouchControls.content_rect(self)
	var margin := clampf(bounds.size.x * 0.04, 18.0, 34.0)
	var compact := bounds.size.x < 520.0
	var speed_size := 44 if compact else 58
	var altitude_size := 24 if compact else 29
	var kmh := str(roundi(_rider.speed_mps * 3.6))
	var speed_baseline := bounds.position.y + 74.0
	var speed_width := _digits.get_string_size(kmh, HORIZONTAL_ALIGNMENT_LEFT, -1, speed_size).x
	_ink(_digits, Vector2(bounds.position.x + margin, speed_baseline), kmh, speed_size, WHITE)
	_ink(_text, Vector2(bounds.position.x + margin + speed_width + 8.0, speed_baseline - 2.0), "km/h", 13 if compact else 15, ALTIMETER)

	var altitude := "%d m" % roundi(_rider.position.y)
	var upper_right := bounds.end.x - margin
	_right_ink(_digits, Vector2(upper_right, bounds.position.y + 54.0), altitude, altitude_size, WHITE)
	_right_ink(_text, Vector2(upper_right, bounds.position.y + 81.0), "S%d/%d" % [_stage, _stage_count], 16, ALTIMETER)

	if _stage_time > 0.0:
		var tint := WHITE
		tint.a = smoothstep(0.0, 0.24, _stage_time)
		_right_ink(_text, Vector2(upper_right, bounds.position.y + 114.0), "STAGE %d" % _stage, 20, tint)
	if _rider.phase == Rider.Phase.FINISH and _stage == _stage_count:
		var message_clearance := 264.0 if bounds.size.y > bounds.size.x else 168.0
		_center_ink(bounds.end.y - (message_clearance if _has_touch_controls() else 43.0), "LINE COMPLETE", 23, WHITE)

	if get_tree().paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.019, 0.054, 0.082, 0.38))
		_center_ink(size.y * 0.51, "Paused", 34, WHITE)
	if _cue_time > 0.0:
		var tint := WHITE
		tint.a = smoothstep(0.0, 0.22, _cue_time)
		_right_ink(_text, Vector2(upper_right, bounds.end.y - (138.0 if _has_touch_controls() else 33.0)), _cue, 17, tint)

func _has_touch_controls() -> bool:
	return get_parent().has_node(^"TouchControls")

func _right_ink(font: Font, right_bottom: Vector2, value: String, point_size: int, tint: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x
	_ink(font, right_bottom - Vector2(width, 0), value, point_size, tint)

func _center_ink(baseline: float, value: String, point_size: int, tint: Color) -> void:
	var width := _text.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x
	_ink(_text, Vector2((size.x - width) * 0.5, baseline), value, point_size, tint)

func _ink(font: Font, origin: Vector2, value: String, point_size: int, tint: Color) -> void:
	var shade := Color(0.02, 0.064, 0.11, tint.a * 0.55)
	draw_string_outline(font, origin + Vector2(0, 1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, 3, shade)
	draw_string(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, tint)
