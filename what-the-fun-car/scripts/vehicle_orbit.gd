extends Control

const INITIAL_YAW := -0.65
const ELEVATION := 0.29

var yaw := INITIAL_YAW
var bounds: AABB
var _finger := -1
var _mouse_held := false


func frame_vehicle(car: ArcadeCar) -> void:
	car.visible = true
	var inverse := car.global_transform.affine_inverse()
	bounds = AABB()
	for part: VisualInstance3D in car.model.find_children("*", "VisualInstance3D", true, false):
		if (part is MeshInstance3D or part is MultiMeshInstance3D) and part.is_visible_in_tree():
			var box: AABB = (inverse * part.global_transform) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	reset_angle()


func reset_angle() -> void:
	yaw = INITIAL_YAW


func place_camera(camera: Camera3D, car: ArcadeCar, roll: float) -> void:
	var target := car.global_transform * bounds.get_center()
	var forward := -car.global_basis.z.slide(Vector3.UP).normalized()
	var bearing := forward.rotated(Vector3.UP, yaw)
	var offset := bearing * cos(ELEVATION) + Vector3.UP * sin(ELEVATION)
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
	camera.global_position = target + offset * distance
	camera.look_at(target, Vector3.UP)
	camera.rotate_object_local(Vector3.BACK, roll)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var drag := 0.0
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
		elif not event.pressed and _finger == event.index:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		drag = event.relative.x
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_held = event.pressed
	elif event is InputEventMouseMotion and _mouse_held:
		drag = event.relative.x
	else:
		return
	yaw = wrapf(yaw - TAU * drag / size.x, -PI, PI)
	accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_finger = -1
		_mouse_held = false
