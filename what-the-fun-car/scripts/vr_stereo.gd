extends Control

const LENS_SHADER := preload("res://assets/vr_lens.gdshader")
const LENS_PROFILES := [Vector2.ZERO, Vector2(0.12, 0.025), Vector2(0.24, 0.055)]
const DEFAULT_IPD_MM := 64.0
const MIN_IPD_MM := 50.0
const MAX_IPD_MM := 74.0
const VERTICAL_FOV := 72.0
const NEAR := 0.05
const FAR := 2200.0
const RENDER_SCALE := 0.75
const MAX_EYE_SIZE := Vector2(576.0, 640.0)

enum LensDistortion { NONE, LIGHT, STANDARD }

var flight_viewport: SubViewport
var road_world: World3D
var single_view := false
var graphics_quality := DrivingPreferences.GraphicsQuality.STANDARD
var ipd_mm := DEFAULT_IPD_MM:
	set(value):
		ipd_mm = value
		if is_node_ready():
			set_eye_pose(_eye_pose)
var distortion := LensDistortion.NONE:
	set(value):
		distortion = value
		if is_node_ready():
			_update_lens()

var _viewports: Array[SubViewport] = []
var _cameras: Array[Camera3D] = []
var _displays: Array[TextureRect] = []
var _countdowns: Array[Label] = []
var _countdown := 0
var _lens := ShaderMaterial.new()
var _eye_pose := Transform3D.IDENTITY


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not single_view:
		_lens.shader = LENS_SHADER
	var views := 1 if single_view else 2
	for index in views:
		var viewport := SubViewport.new()
		viewport.name = "FollowView" if single_view else ("LeftEye" if index == 0 else "RightEye")
		if index == 0:
			flight_viewport = viewport
			if road_world == null:
				viewport.own_world_3d = true
			else:
				viewport.world_3d = road_world
		else:
			viewport.world_3d = flight_viewport.find_world_3d()
		viewport.gui_disable_input = true
		add_child(viewport)
		_viewports.append(viewport)

		var camera := Camera3D.new()
		camera.name = "FollowCamera" if single_view else "EyeCamera"
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.set_perspective(64.0 if single_view else VERTICAL_FOV, NEAR, FAR)
		viewport.add_child(camera)
		camera.make_current()
		_cameras.append(camera)

		var display := TextureRect.new()
		display.name = "GameDisplay" if single_view else ("LeftDisplay" if index == 0 else "RightDisplay")
		display.texture = viewport.get_texture()
		display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		display.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(display)
		display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		display.set_anchor(SIDE_LEFT, float(index) / views, true)
		display.set_anchor(SIDE_RIGHT, float(index + 1) / views, true)
		_displays.append(display)

		var countdown := Label.new()
		countdown.name = "CenterCountdown"
		countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		countdown.add_theme_font_override("font", AppLocale.title_font())
		countdown.add_theme_font_size_override("font_size", 54)
		countdown.add_theme_constant_override("outline_size", 10)
		countdown.add_theme_color_override("font_outline_color", Color("152d35"))
		countdown.hide()
		display.add_child(countdown)
		countdown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_countdowns.append(countdown)
	resized.connect(_resize_eyes)
	_resize_eyes()
	if not single_view:
		_update_lens()


func set_eye_pose(pose: Transform3D) -> void:
	_eye_pose = pose
	for index in _cameras.size():
		var offset := 0.0 if single_view else (index - 0.5) * ipd_mm * 0.001
		_cameras[index].global_transform = pose.translated_local(Vector3(offset, 0.0, 0.0))
		_viewports[index].render_target_update_mode = SubViewport.UPDATE_ONCE


func set_countdown(seconds: int) -> void:
	if _countdown == seconds:
		return
	_countdown = seconds
	for countdown in _countdowns:
		countdown.text = str(seconds)
		countdown.visible = seconds > 0


func _resize_eyes() -> void:
	if single_view:
		var viewport := get_viewport()
		flight_viewport.size = get_window().size.max(Vector2i(2, 2))
		flight_viewport.scaling_3d_scale = viewport.scaling_3d_scale
		flight_viewport.msaa_3d = viewport.msaa_3d
		flight_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var eye_size := Vector2(size.x * 0.5, size.y).max(Vector2.ONE)
	var max_size := MAX_EYE_SIZE
	if graphics_quality == DrivingPreferences.GraphicsQuality.LOW:
		max_size = Vector2(384.0, 432.0)
	elif graphics_quality == DrivingPreferences.GraphicsQuality.STANDARD and OS.has_feature("android"):
		max_size = Vector2(480.0, 540.0)
	var scale_factor := minf(RENDER_SCALE, minf(max_size.x / eye_size.x, max_size.y / eye_size.y))
	var render_size := Vector2i((eye_size * scale_factor).round()).max(Vector2i(2, 2))
	for viewport in _viewports:
		viewport.size = render_size
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_lens.set_shader_parameter(&"eye_aspect", eye_size.aspect())


func _update_lens() -> void:
	_lens.set_shader_parameter(&"coefficients", LENS_PROFILES[distortion])
	for display in _displays:
		display.material = null if distortion == LensDistortion.NONE else _lens
