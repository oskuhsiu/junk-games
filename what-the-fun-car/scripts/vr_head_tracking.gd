extends RefCounted

const DESKTOP_PITCH_LIMIT := deg_to_rad(85.0)
const KEY_SPEED := deg_to_rad(80.0)
const MOUSE_SENSITIVITY := 0.0035

var angles := Vector3.ZERO


func update(delta: float) -> void:
	var direction := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	_turn(direction * KEY_SPEED * delta)


func look_delta(relative: Vector2) -> void:
	_turn(relative * MOUSE_SENSITIVITY)


func _turn(motion: Vector2) -> void:
	angles.x = clampf(angles.x - motion.y, -DESKTOP_PITCH_LIMIT, DESKTOP_PITCH_LIMIT)
	angles.y = wrapf(angles.y - motion.x, -PI, PI)
