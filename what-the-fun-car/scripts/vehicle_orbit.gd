extends Control

const INITIAL_YAW := -0.65
const INITIAL_ELEVATION := 0.29

var yaw := INITIAL_YAW
var bounds: AABB
var elevation := INITIAL_ELEVATION
var zoom := 1.0
var _photo := false
var _contacts: Dictionary[int, Vector2]
var _mouse_held := false


func frame_vehicle(car: ArcadeCar, photo: bool) -> void:
	_photo = photo
	car.visible = true
	var inverse := car.global_transform.affine_inverse()
	bounds = AABB()
	for part: VisualInstance3D in car.model.find_children("*", "VisualInstance3D", true, false):
		if (part is MeshInstance3D or part is MultiMeshInstance3D) and part.is_visible_in_tree():
			var box: AABB = (inverse * part.global_transform) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	reset_view()


func reset_view() -> void:
	yaw = INITIAL_YAW
	elevation = INITIAL_ELEVATION
	zoom = 1.0


func place_camera(camera: Camera3D, car: ArcadeCar, roll: float) -> void:
	var target := car.global_transform * bounds.get_center()
	var forward := -car.global_basis.z.slide(Vector3.UP).normalized()
	var bearing := forward.rotated(Vector3.UP, yaw)
	var offset := bearing * cos(elevation) + Vector3.UP * sin(elevation)
	camera.fov = 43.0
	var viewport := get_viewport_rect().size
	var tangent := tan(deg_to_rad(camera.fov * 0.5))
	var aspect := viewport.x / viewport.y
	var right := Vector3.UP.cross(offset).normalized().rotated(offset, roll)
	var up := offset.cross(right)
	var distance := 0.0
	for index in 8:
		var corner := car.global_transform * bounds.get_endpoint(index) - target
		var horizontal := absf(corner.dot(right)) / (tangent * aspect * 0.80)
		var vertical := absf(corner.dot(up)) / (tangent * 0.69)
		distance = maxf(distance, corner.dot(offset) + maxf(horizontal, vertical))
	camera.global_position = target + offset * distance * zoom
	camera.look_at(target, Vector3.UP)
	camera.rotate_object_local(Vector3.BACK, roll)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var drag := Vector2.ZERO
	if event is InputEventScreenTouch:
		if not event.pressed:
			_contacts.erase(event.index)
		elif _contacts.size() < (2 if _photo else 1):
			_contacts[event.index] = event.position
	elif event is InputEventScreenDrag and _contacts.has(event.index):
		if _contacts.size() == 2:
			var fingers := _contacts.keys()
			var other: int = fingers[1] if fingers[0] == event.index else fingers[0]
			var anchor := _contacts[other]
			var old_span := maxf(1.0, _contacts[event.index].distance_to(anchor))
			var new_span := maxf(1.0, event.position.distance_to(anchor))
			zoom = clampf(zoom * old_span / new_span, 0.55, 2.5)
		else:
			drag = event.relative
		_contacts[event.index] = event.position
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_mouse_held = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if _photo and event.pressed:
					var direction := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
					zoom = clampf(zoom * pow(1.15, direction * event.factor), 0.55, 2.5)
	elif event is InputEventMouseMotion and _mouse_held:
		drag = event.relative
	else:
		return
	yaw = wrapf(yaw - TAU * drag.x / size.x, -PI, PI)
	if _photo:
		elevation = clampf(elevation + PI * drag.y / size.y, 0.08, 1.35)
	accept_event()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_contacts.clear()
		_mouse_held = false
