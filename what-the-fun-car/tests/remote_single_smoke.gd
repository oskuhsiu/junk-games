extends "res://tests/vr_ble_command_smoke.gd"

const Command = Protocol.CommandCode
var _input_packet := Protocol.ControlInput.new()
var _pictures := ""


func _exercise(_vectors: Dictionary) -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--pictures="):
			_pictures = argument.trim_prefix("--pictures=")
			if not _check(DirAccess.make_dir_recursive_absolute(_pictures) == OK, "Camera capture directory ready"):
				return
		if argument == "--zh":
			var preferences := DrivingPreferences.new()
			preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
			_game.hud.preferences_applied.emit(preferences)
	_input_packet.flags = Protocol.FLIGHT_INPUT_ENABLED | Protocol.TILT_CALIBRATED
	await _capture("garage")
	if not _press(_game.hud, "VRFlight"):
		return
	await process_frame
	var single := _game.find_child("SingleView", true, false) as Button
	var stereo := _game.find_child("StereoVR", true, false) as Button
	_tap(single)
	_check(single.button_pressed and _single_view_state(), "Single view is selectable and advertised before connection")
	await _capture("waiting")
	_game.vr_ble_host.set_connected(true)
	await process_frame
	_tap(stereo)
	_check(stereo.button_pressed and not _single_view_state(), "Automatic pairing leaves the display choices accessible")
	_check((_latest_state().flags & Protocol.STATE_CAN_SET_DISPLAY) != 0, "Selection offers display switching to the controller")
	_send(Command.SET_MODE, Protocol.FlightMode.HEAD_STEERING)
	_send(Command.SET_SINGLE_VIEW, 1)
	_check(single.button_pressed and _single_view_state(), "The controller switches the host and its display buttons to Single View")
	_send(Command.SET_SINGLE_VIEW, 2)
	_check(_single_view_state(), "Invalid display choices leave Single View active")
	_send(Command.SET_MODE, Protocol.FlightMode.HEAD_STEERING)
	_send(Command.SET_IPD, 51)
	_send(Command.SET_DISTORTION, 2)
	var state := _latest_state()
	_check(_single_view_state() and state.mode == Protocol.FlightMode.REMOTE and state.ipd_mm == 64 and state.distortion == 0,
		"Single view excludes stored head steering, remote head steering and headset optics")
	await _capture("selection")
	_send(Command.SET_SUBJECT, Protocol.CAR_SUBJECT)
	await _capture("tug")
	_send(Command.START)
	await process_frame
	_send(Command.SET_SINGLE_VIEW, 0)
	_check(not (_latest_state().flags & Protocol.STATE_CAN_SET_DISPLAY) and _single_view_state(), "Countdown locks the display even for late controller commands")
	var display := _game.get_node("RemoteView/GameDisplay") as TextureRect
	var viewport := _game.get_node("RemoteView/FollowView") as SubViewport
	var camera := viewport.get_camera_3d()
	_check(display.get_global_rect().size.is_equal_approx(root.get_visible_rect().size) and viewport.size == root.size and display.material == null,
		"The undistorted image fills the screen")
	_check(_game.find_children("*", "SubViewport", true, false).size() == 1 and not has_group(&"stereo_view"),
		"One full-screen 3D view is active")
	await _capture("countdown")
	await _wait_for_start()
	var car := _game.car
	var level := camera.global_transform
	_check(car.model.is_visible_in_tree() and camera.is_position_in_frustum(car.global_position), "The chase camera frames the tug")
	var look := InputEventMouseMotion.new()
	look.button_mask = MOUSE_BUTTON_MASK_RIGHT
	look.relative = Vector2(400, -150)
	root.push_input(look)
	Input.action_press("ui_right")
	Input.set_gyroscope(Vector3(0.2, 0.4, 0.5))
	Input.set_gravity(Vector3.RIGHT * 9.81)
	await _pedals(_input_packet, 0, 12)
	_check(level.basis.is_equal_approx(camera.global_basis) and not (_latest_state().flags & Protocol.STATE_HEAD_MOTION), "Tablet motion and head input leave the stationary camera alone")
	Input.action_release("ui_right")
	Input.set_gyroscope(Vector3.ZERO)
	Input.set_gravity(Vector3.ZERO)
	await _capture("chase")
	await _pedals(_input_packet, 1, 250)
	await _pedals(_input_packet, 2, 55)
	_check(_latest_state().interaction == Protocol.Interaction.READY and car.speed_kph < 1, "The same brake and task rules work in single view")
	await _capture("ready")
	_send(Command.OPERATE)
	await _pedals(_input_packet, 0, 90)
	_check(_game.duty.work_done == 1 and camera.is_position_in_frustum(car.global_position), "The tug and first baggage cart stay in play")
	await _capture("coupled")
	var forward_height := camera.global_position.y
	_input_packet.buttons = 1
	_input_packet.throttle = -32768
	for tick in 75:
		_input_packet.sequence += 1
		_game.vr_ble_host.receive_control(Protocol.encode_control(_input_packet), Time.get_ticks_msec())
		await physics_frame
	_check(car.reverse_gear and camera.global_position.y > forward_height + 1.0 and camera.is_position_in_frustum(car.global_position),
		"Reverse lifts the view while keeping the car visible")
	await _capture("reverse")
	await _pedals(_input_packet, 2, 60)
	_send(Command.SET_PAUSE, 1)
	_check(not _game.hud.find_child("VRPause", true, false).get_node("IPD").is_visible_in_tree(), "Single-view pause omits headset optics")
	_send(Command.SET_SINGLE_VIEW, 0)
	_check(_single_view_state(), "A paused game keeps its display")
	await _capture("pause")
	_send(Command.RETURN_TO_SELECTION)
	_send(Command.SET_SINGLE_VIEW, 0)
	_check(stereo.button_pressed and not _single_view_state(), "Returning to selection restores remote access to Stereo VR")
	_send(Command.SET_SINGLE_VIEW, 1)
	_send(Command.SET_SUBJECT, 0)
	_send(Command.START)
	await _wait_for_start()
	for slot in 4:
		_send(Command.SET_SUBJECT, slot)
		await _pedals(_input_packet, 0, 12)
		var flight_camera := (_game.get_node("RemoteView/FollowView") as SubViewport).get_camera_3d()
		var craft := _game.vr_flight.get_node(CRAFT_NAMES[slot]) as Node3D
		_check(craft.is_visible_in_tree() and flight_camera.is_position_in_frustum(craft.global_position)
			and absf(flight_camera.global_basis.x.y) < 0.0001, "Level flight camera follows " + CRAFT_NAMES[slot])
		await _capture("flight-" + CRAFT_NAMES[slot])
	Input.set_gravity(Vector3.UP * 9.81)
	_send(Command.RETURN_TO_SELECTION)
	_check(single.get_global_transform_with_canvas().y.y < -0.99, "Display choices follow the new bottom edge on return")
	_tap(stereo)
	_check(not _single_view_state(), "The flipped stereo button accepts touch at its visible position")
	_check(_latest_state().mode == Protocol.FlightMode.HEAD_STEERING, "Returning to stereo restores the chosen head steering")
	_tap(single)
	_send(Command.START)
	Input.set_gravity(Vector3.DOWN * 9.81)
	await _wait_for_start()
	var flight_display := _game.get_node("RemoteView/GameDisplay") as TextureRect
	_check(flight_display.get_global_transform_with_canvas().y.y < -0.99, "Single view retains the orientation chosen before countdown")
	_send(Command.RETURN_TO_SELECTION)
	Input.set_gravity(Vector3.ZERO)
	var exit_button := _game.find_child("RemoteGarage", true, false) as Button
	_check(exit_button.is_visible_in_tree(), "Paired single-view selection offers Garage")
	_tap(exit_button)
	await process_frame
	_check(not _game.vr_ble_host.connected and not _game.vr_ble_host.advertising, "The tablet can return to the Garage and end the remote session")
	_check(not root.disable_3d and _game.camera.is_current() and _game.car.vehicle_index == 0 and not single.is_visible_in_tree(), "Garage restores the ordinary camera and vehicle")
	await _capture("returned")


func _single_view_state() -> bool:
	return (_latest_state().flags & Protocol.STATE_SINGLE_VIEW) != 0


func _tap(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = pressed
		root.push_input(touch, true)


func _wait_for_start() -> void:
	for tick in 450:
		await physics_frame
		if _latest_state().phase == Protocol.Phase.PAUSE:
			_send(Command.SET_PAUSE, 0)
		if _latest_state().phase == Protocol.Phase.FLIGHT:
			break
	_check(_latest_state().phase == Protocol.Phase.FLIGHT, "Countdown starts play")


func _capture(label: String) -> void:
	if not _pictures.is_empty():
		await process_frame
		RenderingServer.force_draw(false)
		_check(root.get_texture().get_image().save_png(_pictures.path_join(label + ".png")) == OK, "Captured " + label)
