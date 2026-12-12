extends RefCounted

const Touch := preload("res://touch.gd")
const KEYS := {
	KEY_W: Vector2.UP, KEY_UP: Vector2.UP,
	KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT,
	KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT,
}

var movement: Dictionary[int, Vector2] = {}
var turning: Dictionary[int, float] = {}
var intent := Vector3.ZERO
var touch: Touch

func enable_touch(hud: CanvasLayer, mouse: CharacterBody3D, paper: Camera3D) -> void:
	touch = Touch.new(self, mouse, paper, hud.tools)
	hud.add_child(touch)

func switch_view() -> void:
	turning.clear()
	if touch:
		touch.switch_view()

func clear() -> void:
	movement.clear()
	turning.clear()
	intent = Vector3.ZERO
	if touch:
		touch.clear()

func key(code: int, down: bool, overhead: bool, mouse: CharacterBody3D) -> void:
	if not KEYS.has(code):
		return
	var direction: Vector2 = KEYS[code]
	if down:
		if not overhead and direction.x != 0:
			turning[code] = direction.x
			return
		movement[code] = direction
	else:
		turning.erase(code)
		if not movement.erase(code):
			return
	var axes := Vector2.ZERO
	for held in movement.values():
		axes += held
	steer(axes, overhead, mouse)

func steer(axes: Vector2, overhead: bool, mouse: CharacterBody3D) -> void:
	if overhead:
		intent = Vector3(axes.x, 0, axes.y).normalized()
		if not intent.is_zero_approx():
			mouse.look_at(mouse.position + intent)
	else:
		intent = mouse.basis.z * signf(axes.y)

func rotate(mouse: CharacterBody3D, angle: float) -> void:
	var drive := intent.dot(mouse.basis.z)
	mouse.rotate_y(angle)
	intent = mouse.basis.z * signf(drive)

func move(mouse: CharacterBody3D, delta: float) -> void:
	var turn := 0.0
	for value in turning.values():
		turn += value
	if turn != 0:
		rotate(mouse, -signf(turn) * PI / 1.5 * delta)
	mouse.velocity = intent * 2
	mouse.move_and_slide()
