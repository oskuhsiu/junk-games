extends Node3D

signal garage_requested

const Network = preload("res://scripts/alder_rail_network.gd")
const Landscape = preload("res://scripts/alder_rail_landscape.gd")
const Stock = preload("res://scripts/alder_rail_stock.gd")
const Look = preload("res://scripts/alder_rail_look.gd")
const RailHud = preload("res://scripts/alder_rail_hud.gd")
const LINE_SPEEDS := [21.0, 28.0, 35.0]
const REVERSE_SPEED := 12.0
const BRAKING := 4.5

var controls: MotionControls
var network := Network.new()
var look := Look.new()
var landscape: Landscape
var stock: Stock
var hud: RailHud
var camera: Camera3D
var speed_mps := 0.0
var reverse := false
var paused := false
var cab_view := false


func _ready() -> void:
	landscape = Landscape.new()
	landscape.name = "Vale"
	add_child(landscape)
	landscape.build(network)
	stock = Stock.new()
	stock.name = "PassengerTrain27"
	add_child(stock)
	stock.build()
	camera = Camera3D.new()
	camera.name = "TrainCamera"
	camera.near = 0.07
	camera.far = 1450.0
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = RailHud.new()
	layer.add_child(hud)
	hud.setup(network)
	hud.points_requested.connect(_throw_points)
	hud.horn_requested.connect(_horn)
	hud.view_requested.connect(_change_view)
	hud.pause_requested.connect(_pause)
	hud.restart_requested.connect(_restart)
	hud.center_requested.connect(_centre_view)
	hud.garage_requested.connect(func() -> void: garage_requested.emit())
	_restart()
	hud.toast("TILT TO LOOK   ·   POINTS SET YOUR ROUTE" if OS.has_feature("mobile") else "A / D   LOOK   ·   F   SWITCH POINTS")


func _physics_process(delta: float) -> void:
	if paused:
		return
	var previous := speed_mps
	var previous_reverse := reverse
	if controls.brake > 0.0:
		speed_mps = move_toward(speed_mps, 0.0, controls.brake * BRAKING * delta)
	elif not is_zero_approx(controls.throttle):
		var requested_reverse := controls.throttle < 0.0
		var strength := absf(controls.throttle)
		if speed_mps > 0.0 and reverse != requested_reverse:
			speed_mps = move_toward(speed_mps, 0.0, strength * BRAKING * delta)
			if speed_mps == 0.0:
				reverse = requested_reverse
		else:
			reverse = requested_reverse
			var limit: float = REVERSE_SPEED if reverse else LINE_SPEEDS[controls.drive_tier - 1]
			var acceleration := 2.0 if reverse else 2.0 + 0.6 * (controls.drive_tier - 1)
			var rate := acceleration * (1.0 - 0.45 * minf(speed_mps / limit, 1.0))
			speed_mps = move_toward(speed_mps, limit, strength * rate * delta)
	else:
		speed_mps = move_toward(speed_mps, 0.0, (0.09 + 0.0045 * speed_mps) * delta)
	var distance := (speed_mps + previous) * 0.5 * delta
	if distance > 0.0:
		var travel_reverse := previous_reverse if previous > 0.0 else reverse
		network.move_train(-distance if travel_reverse else distance)
	if distance > 0.0 or reverse != previous_reverse:
		_sync_train()


func _process(delta: float) -> void:
	var gravity := controls.sample(delta)
	hud.set_opposite_bottom(controls.opposite_bottom)
	if controls.device_active:
		var gyro := Input.get_gyroscope()
		if OS.has_feature("ios"):
			gyro = MotionControls.ipad_screen_vector(gyro)
		look.sample_gravity(gravity, gyro, controls.opposite_bottom, delta)
	elif not OS.has_feature("mobile"):
		var elevation := float(Input.is_physical_key_pressed(KEY_I)) - float(Input.is_physical_key_pressed(KEY_K))
		look.sample_desktop(controls.steering, elevation, delta)
	_update_camera()
	stock.update_audio(speed_mps, not paused)


func _sync_train() -> void:
	stock.update_pose(network)
	var next := network.upcoming(reverse)
	landscape.update_points(network, next.id)
	hud.set_status(speed_mps * 3.6, reverse, network.edge_at(), next, network.pose_at(), cab_view)
	_update_camera()


func _update_camera() -> void:
	var frame := stock.coach.global_transform if reverse else stock.locomotive.global_transform
	var eye: Vector3
	var sight: Vector3
	if cab_view:
		eye = frame * (Stock.OBSERVATION_EYE if reverse else Stock.CAB_EYE)
		sight = (frame.basis.z if reverse else -frame.basis.z) + Vector3.DOWN * 0.055
	else:
		if reverse:
			frame.basis = frame.basis.rotated(Vector3.UP, PI)
		eye = frame * Vector3(7.4 if reverse else -7.4, 6.3, 15.0)
		sight = frame * Vector3(0.0, 1.0, -6.5) - eye
	var base := Basis.looking_at(sight.normalized(), Vector3.UP)
	base = base.rotated(Vector3.UP, -look.yaw)
	base = base.rotated(base.x, look.pitch)
	camera.global_transform = Transform3D(base.rotated(base.z, controls.visual_roll), eye)
	camera.fov = 73.0 if cab_view else 60.0


func _throw_points() -> void:
	if paused:
		return
	network.throw_points(reverse)
	stock.clack_points()
	_sync_train()


func _horn() -> void:
	if not paused:
		stock.ring_horn()


func _change_view() -> void:
	if not paused:
		cab_view = not cab_view
		_sync_train()


func _pause() -> void:
	paused = not paused
	landscape.set_active(not paused)
	hud.set_paused(paused)
	stock.update_audio(speed_mps, not paused)


func _restart() -> void:
	network.reset()
	speed_mps = 0.0
	reverse = false
	paused = false
	landscape.set_active(true)
	hud.set_paused(false)
	controls.sample(0.0)
	look.center()
	_sync_train()


func _centre_view() -> void:
	look.center()
	_update_camera()
	hud.toast("VIEW CENTRED")


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F: _throw_points()
		KEY_H, KEY_B: _horn()
		KEY_C: _change_view()
		KEY_ESCAPE, KEY_P: _pause()
		KEY_R: _restart()
		KEY_T: _centre_view()
		_: return
	get_viewport().set_input_as_handled()
