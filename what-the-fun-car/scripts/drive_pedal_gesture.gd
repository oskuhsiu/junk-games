extends RefCounted

const IDLE := -2
const MOUSE := -1

var action: StringName = &""
var _pointer := IDLE
var _to_local := Transform2D.IDENTITY
var _origin_y := 0.0
var _height := 0.0

func handle(event: InputEvent, pedal_to_viewport: Transform2D, local_hit_rect: Rect2, pedal_height: float) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	var pointer: int
	var position: Vector2
	var begin := false
	var end := false
	if event is InputEventScreenTouch:
		pointer = event.index
		position = event.position
		end = event.canceled or not event.pressed
		begin = not end
	elif event is InputEventScreenDrag:
		pointer = event.index
		position = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer = MOUSE
		position = event.position
		end = event.canceled or not event.pressed
		begin = not end
	elif event is InputEventMouseMotion:
		pointer = MOUSE
		position = event.position
	else:
		return false

	if begin:
		if _pointer != IDLE:
			return false
		var to_local := pedal_to_viewport.affine_inverse()
		var local := to_local * position
		if not local_hit_rect.has_point(local):
			return false
		_pointer = pointer
		_to_local = to_local
		_origin_y = local.y
		_height = pedal_height
	elif pointer != _pointer:
		return false
	elif end:
		clear()
		return true

	var travel := (_origin_y - (_to_local * position).y) / _height
	var next := &"accelerate"
	if travel >= 0.65:
		next = &"accelerate_max"
	elif travel >= 0.25:
		next = &"accelerate_fast"
	elif travel <= -0.25:
		next = &"reverse"
	if next != action:
		if not action.is_empty():
			Input.action_release(action)
		action = next
		Input.action_press(action)
	return true

func clear() -> void:
	if not action.is_empty():
		Input.action_release(action)
		action = &""
	_pointer = IDLE

func caption() -> String:
	match action:
		&"accelerate_fast":
			return "FAST"
		&"accelerate_max":
			return "MAX"
		&"reverse":
			return "REVERSE"
		_:
			return "GO"
