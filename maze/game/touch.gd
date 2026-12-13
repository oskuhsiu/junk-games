extends Control

const SIDE := 178.0
const DEAD_ZONE := 14.0
const CREAM := Color("fff2d4")
const INK := Color("382b30c0")

var controls
var mouse: CharacterBody3D
var paper: Camera3D
var tools: VBoxContainer
var center: Vector2
var safe: Rect2
var height := preload("res://player_record.gd").DEFAULT_HEIGHT
var _origin: Vector2
var _tutorial := false
var _shown: Array[bool] = [false, false]
var _gesture := preload("res://art/swipe.svg")
var stick := Vector2.ZERO
var held := Vector2.ZERO
var driver := -1
var turner := -1
var last_x: float

func _init(input, player: CharacterBody3D, camera: Camera3D, buttons: VBoxContainer) -> void:
	controls = input
	mouse = player
	paper = camera
	tools = buttons
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = tools.visible
	tools.visibility_changed.connect(func(): visible = tools.visible)

func fit_paper(grid: Vector2i) -> void:
	var viewport := get_viewport()
	var screen := viewport.get_visible_rect()
	safe = screen
	if OS.has_feature("ios"):
		safe = viewport.get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
	var cell := minf((safe.size.x - 2 * SIDE) / (grid.x + 1), safe.size.y / (grid.y + 1))
	var offset := (safe.get_center() - screen.get_center()) / cell
	paper.size = screen.size.y / cell
	paper.h_offset = -offset.x
	paper.v_offset = offset.y
	tools.position = Vector2(safe.end.x - tools.size.x - 16, safe.position.y + 18)
	center = pad_center(height)
	queue_redraw()

func pad_center(percent: int) -> Vector2:
	return Vector2(safe.position.x + SIDE / 2, safe.position.y + safe.size.y * percent / 100.0)

func begin_round(tutorial: bool) -> void:
	_tutorial = tutorial
	_shown.fill(false)
	queue_redraw()

func clear() -> void:
	driver = -1
	stick = Vector2.ZERO
	switch_view()

func switch_view() -> void:
	turner = -1
	held = stick.normalized()
	queue_redraw()

func _drive(offset: Vector2) -> void:
	stick = offset.limit_length(48)
	queue_redraw()
	if stick.length() < DEAD_ZONE:
		stick = Vector2.ZERO
	elif held.dot(stick.normalized()) > cos(PI / 9):
		return
	held = Vector2.ZERO
	if not paper.current and absf(stick.y) < DEAD_ZONE:
		controls.steer(Vector2.ZERO, false, mouse)
	else:
		controls.steer(stick, paper.current, mouse)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if event.index == driver:
				driver = -1
				_drive(Vector2.ZERO)
			elif event.index == turner:
				turner = -1
		else:
			for button: Button in tools.get_children():
				if button.visible and not button.disabled and button.get_global_rect().has_point(event.position):
					button.pressed.emit()
					get_viewport().set_input_as_handled()
					return
			var on_pad := center.distance_to(event.position) <= SIDE / 2
			if driver == -1 and (on_pad or paper.current):
				driver = event.index
				_origin = center if on_pad else event.position
				_drive(event.position - _origin)
			elif turner == -1 and not paper.current and not on_pad:
				turner = event.index
				last_x = event.position.x
	elif event is InputEventScreenDrag:
		if event.index == driver:
			_drive(event.position - _origin)
			if paper.current and not stick.is_zero_approx():
				_shown[0] = true
		elif event.index == turner:
			var delta: float = event.position.x - last_x
			if absf(delta) >= 3:
				controls.rotate(mouse, -delta * PI / 300)
				last_x = event.position.x
				_shown[1] = true
				queue_redraw()
	elif not (event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION):
		return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	draw_pad(self, center, stick, paper.current, driver != -1)
	if _tutorial and not _shown[0 if paper.current else 1]:
		var point := Vector2(safe.end.x - SIDE / 2, safe.get_center().y)
		draw_texture_rect(_gesture, Rect2(point - Vector2(65, 45), Vector2(130, 90)), false)

static func draw_pad(canvas: CanvasItem, at: Vector2, offset: Vector2, overhead: bool, pressed: bool) -> void:
	canvas.draw_circle(at, 73, INK, true, -1, true)
	canvas.draw_circle(at, 71, CREAM, false, 3, true)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if overhead or direction.y != 0:
			var tip := at + direction * 58
			var edge := at + direction * 46
			var side := direction.orthogonal() * 11
			canvas.draw_polyline([edge + side, tip, edge - side], CREAM, 5, true)
	canvas.draw_circle(at + offset, 25, Color("f9af46") if pressed else CREAM, true, -1, true)
