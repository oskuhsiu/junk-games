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
var aim: Vector2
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

func fit_paper() -> void:
	var viewport := get_viewport()
	var screen := viewport.get_visible_rect()
	var safe := screen
	if OS.has_feature("ios"):
		safe = viewport.get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
	var cell := minf((safe.size.x - 2 * SIDE) / 14, safe.size.y / 10)
	var offset := (safe.get_center() - screen.get_center()) / cell
	paper.size = screen.size.y / cell
	paper.h_offset = -offset.x
	paper.v_offset = offset.y
	tools.position = Vector2(safe.end.x - tools.size.x - 16, safe.position.y + 18)
	center = Vector2(safe.position.x + SIDE / 2, safe.end.y - 144)
	aim = Vector2(safe.end.x - SIDE / 2, center.y)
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
			if driver == -1 and center.distance_to(event.position) <= SIDE / 2:
				driver = event.index
				_drive(event.position - center)
			elif turner == -1 and not paper.current and event.position.x > (aim.x + center.x) / 2:
				turner = event.index
				last_x = event.position.x
	elif event is InputEventScreenDrag:
		if event.index == driver:
			_drive(event.position - center)
		elif event.index == turner:
			var delta: float = event.position.x - last_x
			if absf(delta) >= 3:
				controls.rotate(mouse, -delta * PI / 300)
				last_x = event.position.x
	elif not (event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION):
		return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	draw_circle(center, 73, INK, true, -1, true)
	draw_circle(center, 71, CREAM, false, 3, true)
	for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if paper.current or direction.y != 0:
			_arrow(center, direction)
	draw_circle(center + stick, 25, Color("f9af46") if driver != -1 else CREAM, true, -1, true)
	if not paper.current:
		draw_line(aim - Vector2(60, 0), aim + Vector2(60, 0), INK, 44, true)
		for direction in [Vector2.LEFT, Vector2.RIGHT]:
			draw_circle(aim + direction * 60, 22, INK, true, -1, true)
			_arrow(aim, direction)
		draw_line(aim - Vector2(32, 0), aim + Vector2(32, 0), CREAM, 5, true)

func _arrow(origin: Vector2, direction: Vector2) -> void:
	var tip := origin + direction * 58
	var edge := origin + direction * 46
	var side := direction.orthogonal() * 11
	draw_polyline([edge + side, tip, edge - side], CREAM, 5, true)
