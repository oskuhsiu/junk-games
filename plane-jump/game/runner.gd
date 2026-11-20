extends CharacterBody3D

signal on_surface(index: int)
signal jumped
signal landed

const RUN_SPEED := 7.5
const JUMP_SPEED := 8.4
const SPRING_SPEED := 12.2
const GRAVITY := 21.0
const EYE_PITCH := -0.16

var camera := Camera3D.new()
var drive := 0.0
var active := false
var floor_index := -1
var crosswind := Vector3.ZERO
var takeoff_speed := JUMP_SPEED
var _below := RayCast3D.new()
var _shadow := MeshInstance3D.new()
var _jump_buffer := 0.0
var _ledge_time := 0.0
var _finger_aim := -1
var _mouse_aim := false
var _screen_right := Vector3.DOWN

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	floor_snap_length = 0.16
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.72
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	add_child(collider)
	camera.name = "Eyes"
	camera.position.y = 1.57
	camera.fov = 77.0
	camera.near = 0.055
	camera.far = 1600.0
	add_child(camera)
	camera.current = true
	_below.target_position = Vector3.DOWN * 7.0
	_below.enabled = false
	add_child(_below)
	var ink := Gradient.new()
	ink.colors = PackedColorArray([Color(0.06, 0.14, 0.16, 0.58), Color(0.06, 0.14, 0.16, 0.0)])
	var disk := GradientTexture2D.new()
	disk.gradient = ink
	disk.fill = GradientTexture2D.FILL_RADIAL
	disk.fill_from = Vector2(0.5, 0.5)
	disk.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = disk
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.95, 0.95)
	plane.material = material
	_shadow.mesh = plane
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	_shadow.hide()
	add_child(_shadow)

func relocate(feet: Vector3, yaw: float) -> void:
	global_position = feet
	velocity = Vector3.ZERO
	floor_index = -1
	crosswind = Vector3.ZERO
	takeoff_speed = JUMP_SPEED
	_shadow.hide()
	_ledge_time = 0.0
	clear_input()
	center(yaw)
	reset_physics_interpolation()

func clear_input() -> void:
	drive = 0.0
	_jump_buffer = 0.0
	_finger_aim = -1
	_mouse_aim = false

func center(yaw: float) -> void:
	rotation.y = yaw
	camera.rotation.x = EYE_PITCH

func turn_view(yaw_delta: float, pitch_delta: float) -> void:
	rotation.y = wrapf(rotation.y + yaw_delta, -PI, PI)
	camera.rotation.x = clampf(camera.rotation.x + pitch_delta, deg_to_rad(-76.0), deg_to_rad(67.0))

func apply_motion(rate: Vector3, gravity: Vector3, elapsed: float) -> void:
	if gravity.length_squared() < 1.0 or elapsed > 0.1:
		return
	var up := -gravity.normalized()
	var horizontal := up.cross(Vector3.BACK)
	if horizontal.length_squared() > 0.04:
		_screen_right = horizontal.normalized()
	var yaw_rate := rate.dot(up)
	var pitch_rate := rate.dot(_screen_right)
	turn_view(
		yaw_rate * elapsed * 1.55 if absf(yaw_rate) > 0.008 else 0.0,
		pitch_rate * elapsed * 1.1 if absf(pitch_rate) > 0.008 else 0.0
	)

func press_jump() -> void:
	if active:
		_jump_buffer = 0.14

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("jump"):
		press_jump()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled and _finger_aim == -1:
			_finger_aim = event.index
		elif _finger_aim == event.index and (not event.pressed or event.canceled):
			_finger_aim = -1
	elif event is InputEventScreenDrag and _finger_aim == event.index:
		turn_view(-event.relative.x * 0.004, -event.relative.y * 0.004)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_aim = event.pressed
	elif event is InputEventMouseMotion and _mouse_aim and event.device != InputEvent.DEVICE_ID_EMULATION:
		turn_view(-event.relative.x * 0.004, -event.relative.y * 0.004)

func _physics_process(delta: float) -> void:
	if not active:
		return
	if OS.has_feature("ios"):
		apply_motion(Input.get_gyroscope(), Input.get_gravity(), delta)
	turn_view(Input.get_axis("look_right", "look_left") * 2.1 * delta, 0.0)
	var throttle := clampf(drive + Input.get_axis("run_back", "run_forward"), -1.0, 1.0)
	var target := -transform.basis.z * (throttle * RUN_SPEED)
	if floor_index == -1:
		target += crosswind
	var acceleration := 45.0 if floor_index >= 0 else 33.0
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	velocity.y -= GRAVITY * delta
	if _jump_buffer > 0.0 and _ledge_time > 0.0:
		velocity.y = takeoff_speed
		_jump_buffer = 0.0
		_ledge_time = 0.0
		jumped.emit()
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_ledge_time = maxf(0.0, _ledge_time - delta)
	var impact := velocity.y
	var previous_floor := floor_index
	move_and_slide()
	floor_index = -1
	if is_on_floor():
		_shadow.hide()
		for slide in get_slide_collision_count():
			var collision := get_slide_collision(slide)
			for contact in collision.get_collision_count():
				var body := collision.get_collider(contact)
				if collision.get_normal(contact).y > 0.8 and body.has_meta("index"):
					floor_index = body.get_meta("index")
					break
			if floor_index >= 0:
				break
		_ledge_time = 0.10
		if previous_floor == -1 and impact < -2.0:
			landed.emit()
		if floor_index >= 0 and floor_index != previous_floor:
			on_surface.emit(floor_index)
	else:
		_below.force_raycast_update()
		_shadow.visible = _below.is_colliding() and _below.get_collision_normal().y > 0.8
		if _shadow.visible:
			_shadow.global_position = _below.get_collision_point() + Vector3.UP * 0.045
