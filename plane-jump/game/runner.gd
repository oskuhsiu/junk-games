extends CharacterBody3D

signal on_surface(index: int)
signal jumped
signal landed

const RUN_SPEED := 7.5
const JUMP_SPEED := 8.4
const SPRING_SPEED := 12.2
const GRAVITY := 21.0
const EYE_PITCH := -0.16
const BASE_FOV := 77.0
const BOUNCE_SPEED := 12.8
const CATAPULT_UP_SPEED := 10.6
const CATAPULT_SPEED := 13.8
const GEYSER_SPEED := 13.4
const GLIDE_SPEED := 9.6
const MAGMA_FALL_SPEED := 14.0
const KEYBOARD_YAW_SPEED := 2.1

var camera := Camera3D.new()
var drive := 0.0
var active := false
var floor_index := -1
var crosswind := Vector3.ZERO
var takeoff_speed := JUMP_SPEED
var surface_kind: StringName = &""
var tilt_drift := Vector3.ZERO
var falling := false
var fall_intensity := 0.0
var _below := RayCast3D.new()
var _shadow := MeshInstance3D.new()
var _jump_buffer := 0.0
var _ledge_time := 0.0
var _finger_aim := -1
var _mouse_aim := false
var _screen_right := Vector3.DOWN
var _auto_centering := false
var _auto_target: Node3D = null
var _auto_yaw := 0.0
var _boosting := false
var _boost_hold := 0.0
var _gliding := false
var _fall_route: StringName = &""
var _fall_hazard := false
var _fall_clock := 0.0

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
	camera.fov = BASE_FOV
	camera.near = 0.055
	camera.far = 1600.0
	add_child(camera)
	camera.current = true
	_below.target_position = Vector3.DOWN * 7.0
	_below.enabled = false
	add_child(_below)
	var ink := Gradient.new()
	ink.offsets = PackedFloat32Array([0.0, 0.14, 0.18, 0.28, 0.32, 0.48, 0.54, 0.78, 1.0])
	ink.colors = PackedColorArray([
		Color(1.0, 0.96, 0.86, 0.94),
		Color(1.0, 0.96, 0.86, 0.92),
		Color(0.06, 0.14, 0.16, 0.84),
		Color(0.06, 0.14, 0.16, 0.84),
		Color(0.96, 0.74, 0.27, 0.92),
		Color(0.96, 0.74, 0.27, 0.88),
		Color(0.06, 0.14, 0.16, 0.64),
		Color(0.06, 0.14, 0.16, 0.26),
		Color(0.06, 0.14, 0.16, 0.0)
	])
	var disk := GradientTexture2D.new()
	disk.width = 128
	disk.height = 128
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
	surface_kind = &""
	tilt_drift = Vector3.ZERO
	_boosting = false
	_boost_hold = 0.0
	_gliding = false
	falling = false
	fall_intensity = 0.0
	_fall_clock = 0.0
	_fall_route = &""
	_fall_hazard = false
	collision_mask = 1
	camera.fov = BASE_FOV
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.rotation.z = 0.0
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
	_auto_centering = false
	_auto_target = null
	rotation.y = yaw
	camera.rotation.x = EYE_PITCH

func smooth_center_towards(target_pad: Node3D) -> void:
	if target_pad == null:
		return
	_auto_target = target_pad
	var direction := target_pad.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		_auto_yaw = atan2(-direction.x, -direction.z)
	_auto_centering = true

func smooth_center(target_yaw: float) -> void:
	_auto_target = null
	_auto_yaw = wrapf(target_yaw, -PI, PI)
	_auto_centering = true

func turn_view(yaw_delta: float, pitch_delta: float) -> void:
	_auto_centering = false
	_auto_target = null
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
	if _auto_centering and absf(yaw_rate) < 0.65 and absf(pitch_rate) < 0.65:
		return
	var yaw_step := yaw_rate * elapsed * 1.55 if absf(yaw_rate) > 0.008 else 0.0
	var pitch_step := pitch_rate * elapsed * 1.1 if absf(pitch_rate) > 0.008 else 0.0
	if not is_zero_approx(yaw_step) or not is_zero_approx(pitch_step):
		turn_view(yaw_step, pitch_step)

func press_jump() -> void:
	if active and not falling:
		_jump_buffer = 0.14

func launch(up_speed: float, forward := Vector3.ZERO, buffer_bonus := 0.0) -> void:
	velocity.y = up_speed + (buffer_bonus if _jump_buffer > 0.0 else 0.0)
	if forward != Vector3.ZERO:
		velocity.x = forward.x * CATAPULT_SPEED
		velocity.z = forward.z * CATAPULT_SPEED
		_boosting = true
		_boost_hold = 0.24
	_jump_buffer = 0.0
	_ledge_time = 0.0
	jumped.emit()

func begin_fall(route: StringName, hazard: bool) -> void:
	falling = true
	_fall_route = route
	_fall_hazard = hazard
	_fall_clock = 0.0
	_auto_centering = false
	_auto_target = null
	_boosting = false
	_gliding = false
	_jump_buffer = 0.0
	_ledge_time = 0.0
	crosswind = Vector3.ZERO
	floor_index = -1
	collision_mask = 0
	_shadow.hide()
	if hazard:
		velocity = transform.basis.z * 3.2 + Vector3.UP * 2.9

func _update_fall_camera(delta: float) -> void:
	_fall_clock += delta
	var speed := maxf(0.0, -velocity.y)
	var magma := _fall_route == &"magma"
	if magma:
		fall_intensity = smoothstep(0.0, MAGMA_FALL_SPEED, speed) * smoothstep(0.0, 0.80, _fall_clock)
		if _fall_hazard:
			fall_intensity = maxf(fall_intensity, 0.85 * exp(-_fall_clock * 2.4))
	else:
		fall_intensity = smoothstep(12.0, 58.0, speed)
	var dip := -0.34 * (1.0 - exp(-20.0 * _fall_clock)) * exp(-4.8 * _fall_clock)
	var shake := fall_intensity * fall_intensity * (0.038 if magma else 0.065)
	var time := _fall_clock
	camera.fov = lerpf(camera.fov, lerpf(BASE_FOV, 96.0 if magma else 112.0, fall_intensity), 1.0 - exp(-6.0 * delta))
	camera.rotation.z = fall_intensity * (0.033 * sin(time * 5.5) + 0.012 * sin(time * 12.8))
	camera.h_offset = shake * (0.65 * sin(time * 83.0) + 0.35 * cos(time * 63.0))
	camera.v_offset = dip + shake * (0.55 * cos(time * 91.0) + 0.45 * sin(time * 47.0))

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
	var look_turn := Input.get_axis("look_right", "look_left")
	if not is_zero_approx(look_turn):
		turn_view(look_turn * KEYBOARD_YAW_SPEED * delta, 0.0)
	if _auto_centering:
		if is_instance_valid(_auto_target):
			var toward := _auto_target.global_position - global_position
			toward.y = 0.0
			if toward.length_squared() > 0.0001:
				_auto_yaw = atan2(-toward.x, -toward.z)
		var yaw_diff := wrapf(_auto_yaw - rotation.y, -PI, PI)
		var pitch_diff := EYE_PITCH - camera.rotation.x
		var step_yaw := move_toward(0.0, yaw_diff, maxf(absf(yaw_diff) * 7.0, 2.4) * delta)
		var step_pitch := move_toward(0.0, pitch_diff, maxf(absf(pitch_diff) * 7.0, 1.8) * delta)
		rotation.y = wrapf(rotation.y + step_yaw, -PI, PI)
		camera.rotation.x = clampf(camera.rotation.x + step_pitch, deg_to_rad(-76.0), deg_to_rad(67.0))
		if absf(wrapf(_auto_yaw - rotation.y, -PI, PI)) <= 0.004 and absf(EYE_PITCH - camera.rotation.x) <= 0.004:
			rotation.y = wrapf(_auto_yaw, -PI, PI)
			camera.rotation.x = EYE_PITCH
			_auto_centering = false
			_auto_target = null
	var throttle := clampf(drive + Input.get_axis("run_back", "run_forward"), -1.0, 1.0)
	var on_glass := floor_index >= 0 and surface_kind == &"slide"
	_gliding = _gliding or on_glass
	var speed := GLIDE_SPEED if _gliding else RUN_SPEED
	var acceleration := 45.0 if floor_index >= 0 else 33.0
	if _gliding:
		acceleration = 7.5 if on_glass else 16.0
	if _boosting:
		speed = CATAPULT_SPEED
		acceleration = 18.0
	var target := -transform.basis.z * (throttle * speed)
	if _boosting and _boost_hold > 0.0:
		_boost_hold -= delta
		if is_zero_approx(throttle):
			target = Vector3(velocity.x, 0.0, velocity.z)
	if floor_index == -1:
		target += crosswind
	else:
		target += tilt_drift
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	velocity.y -= GRAVITY * delta
	if falling and _fall_route == &"magma" and not _fall_hazard:
		velocity.y = maxf(velocity.y, -MAGMA_FALL_SPEED)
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
	if falling:
		_update_fall_camera(delta)
		return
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
		_boosting = false
		_gliding = false
		if previous_floor == -1 and impact < -2.0:
			landed.emit()
		if floor_index >= 0 and floor_index != previous_floor:
			on_surface.emit(floor_index)
	else:
		_below.force_raycast_update()
		_shadow.visible = _below.is_colliding() and _below.get_collision_normal().y > 0.8
		if _shadow.visible:
			_shadow.global_position = _below.get_collision_point() + Vector3.UP * 0.045
