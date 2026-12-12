extends Node3D

@onready var board := $Board
@onready var mouse: CharacterBody3D = $Mouse
@onready var eye: Camera3D = $Mouse/EyeCamera
@onready var paper: Camera3D = $PaperCamera

func _ready() -> void:
	var body := board.sticker(mouse, preload("res://art/mouse.svg"), 0.72, board.PAPER) as Sprite3D
	body.position = Vector3(0, 0.12, 0.10)
	body.rotate_y(PI / 2)
	get_viewport().size_changed.connect(_fit_paper)
	_fit_paper()
	set_view(true)

func _fit_paper() -> void:
	var size := get_viewport().get_visible_rect().size
	paper.size = maxf(10.4, 14.4 * size.y / size.x)

func set_view(overhead: bool) -> void:
	if overhead:
		paper.make_current()
		board.cookie.rotation = Vector3(-PI / 2, 0, 0)
		board.cookie.scale = Vector3.ONE * 0.37
	else:
		eye.make_current()
		board.cookie.scale = Vector3.ONE * 0.18
		board.cookie.look_at(eye.global_position, Vector3.UP, true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		set_view(not paper.current)

func _physics_process(delta: float) -> void:
	var direction := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	).normalized()
	if paper.current:
		mouse.velocity = Vector3(direction.x, 0, direction.y) * 2
		if not direction.is_zero_approx():
			mouse.look_at(mouse.position + mouse.velocity)
	else:
		mouse.rotate_y(-direction.x * PI / 1.5 * delta)
		mouse.velocity = mouse.basis.z * direction.y * 2
	mouse.move_and_slide()
	if eye.current:
		board.cookie.look_at(eye.global_position, Vector3.UP, true)
