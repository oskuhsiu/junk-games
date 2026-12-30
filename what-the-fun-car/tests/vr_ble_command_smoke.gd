extends SceneTree

const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const VrFlight = preload("res://scripts/vr_flight.gd")
const Stereo = preload("res://scripts/vr_stereo.gd")
const VECTORS := "res://../vr-ble/protocol/v1-vectors.json"
const CRAFT_NAMES := ["Biplane", "Seagull", "Pigeon", "Eagle"]
const MODE_NAMES := ["Sightseeing", "HeadSteering", "RemoteControl"]
const LENS_NAMES := ["None", "Light", "Standard"]

var _game: RacingGame
var _snapshots: Array[PackedByteArray] = []
var _next_command := 0
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("vr-ble-command-smoke")
	var vectors: Variant = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(VECTORS).simplify_path()))
	if not _check(storage != null and vectors is Dictionary, "Temporary record and shared wire vectors are available"):
		quit(1)
		return
	_game = preload("res://scenes/main.tscn").instantiate()
	_game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(_game)
	await process_frame
	_game.vr_ble_host.state_published.connect(_record_state)
	await _exercise(vectors)
	_check_snapshot_sequences()
	_game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("VR BLE commands: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _exercise(vectors: Dictionary) -> void:
	_check(not _game.vr_ble_host.advertising and not _game.vr_ble_host.connected, "Garage starts with BLE inactive")
	if not _press(_game.hud, "VRFlight"):
		return
	var selection := _game.hud.find_child("VRSelection", true, false) as Control
	if not _check(selection != null and selection.is_visible_in_tree() and _game.vr_ble_host.advertising, "Garage opens the VR selection and advertises"):
		return
	var code := selection.get_node("PairingCode") as Label
	var status := selection.get_node("BluetoothStatus") as Label
	var pairing_code := code.text
	_game.vr_ble_host.set_connected(true)
	_check(status.text == AppLocale.t("BLE CONNECTED") and pairing_code.begins_with("WTFC-"), "Selection shows the connected controller and pairing code")
	_expect_state(Protocol.Phase.SELECTION, "Paired selection defaults to remote flight", {"subject": 0, "mode": 2, "ipd_mm": 64, "distortion": 0})
	var guide := _game.find_child("VRGuide", true, false) as Control
	var choices := _game.find_child("RemoteDisplay", true, false) as Control
	Input.set_gravity(Vector3.UP * 9.81)
	await process_frame
	await process_frame
	_check(guide.is_visible_in_tree() and guide.get_global_transform_with_canvas().y.y < -0.99
		and choices.get_global_transform_with_canvas().y.y < -0.99, "Paired tickets and display controls flip together before START")
	_select_settings(selection, vectors.command[0])
	_send(Protocol.CommandCode.START)
	var stereo := _game.get_node_or_null("VRStereo") as Stereo
	if not _check(stereo != null and _game.vr_flight != null and root.disable_3d, "START launches the stereo scene from selection"):
		return
	_expect_countdown(stereo, 3)
	Input.set_gravity(Vector3.DOWN * 9.81)
	var left := stereo.get_node("LeftDisplay") as Control
	var right := stereo.get_node("RightDisplay") as Control
	var screen := root.get_visible_rect().size
	_check((left.get_global_transform_with_canvas() * (left.size * 0.5)).is_equal_approx(screen * Vector2(0.75, 0.5))
		and (right.get_global_transform_with_canvas() * (right.size * 0.5)).is_equal_approx(screen * Vector2(0.25, 0.5)),
		"Each eye stays on its wearer's side when the phone is mounted upside down")
	var countdown_vector := String(vectors.state[1].hex).hex_decode()
	if _check(not _snapshots.is_empty(), "START publishes a countdown snapshot"):
		countdown_vector[1] = _snapshots.back()[1]
		_check(_snapshots.back() == countdown_vector, "Starting countdown matches the shared 12-byte wire vector")
	_check_craft(stereo, 0)
	var seagull := _swap(stereo, 0, 1, Protocol.Phase.COUNTDOWN)
	if seagull == null:
		return
	_check_ipd(50, stereo)
	if not await _finish_countdown(stereo):
		return
	if not await _fly(stereo, seagull):
		return
	await _pause_and_resume(stereo)
	_send(Protocol.CommandCode.RETURN_TO_SELECTION)
	_check(guide.get_global_transform_with_canvas().y.y > 0.99 and choices.get_global_transform_with_canvas().y.y > 0.99,
		"Selection follows gravity again on return")
	Input.set_gravity(Vector3.ZERO)
	_check(_game.hud.is_vr_overlay() and not selection.is_visible_in_tree() and code.text == pairing_code and status.text == AppLocale.t("BLE CONNECTED") and _game.vr_ble_host.connected, "RETURN TO SELECTION keeps pairing and connection active")
	_check(_game.vr_flight == null and _game.get_node_or_null("VRStereo") == null and not root.disable_3d, "Return to selection releases VR flight, eyes, and viewport")
	_expect_state(Protocol.Phase.SELECTION, "Return publishes the last selected craft and mode", {"subject": 0, "mode": Protocol.FlightMode.HEAD_STEERING})
	_requery_after_reconnect()
	await _drive_and_land()
	await _ordinary_fly(selection)


func _select_settings(selection: Control, ipd_vector: Dictionary) -> void:
	var raw_command := String(ipd_vector.hex).hex_decode()
	_game.vr_ble_host.receive_command(raw_command)
	_next_command = int(ipd_vector.sequence) + 1
	_check_ipd(74)
	_expect_state(Protocol.Phase.SELECTION, "The shared IPD command accepts its reserved bytes and updates state", {"ipd_mm": 74})
	var publications := _snapshots.size()
	raw_command[3] = 55
	for sequence: int in [7, 6, 135]:
		raw_command[1] = sequence
		_game.vr_ble_host.receive_command(raw_command)
	_check(_snapshots.size() == publications and _game.hud.vr_ipd_mm() == 74.0, "Duplicate, older, and half-range command sequences do not apply or publish")
	for parameter: int in [1, 255, 0]:
		_send(Protocol.CommandCode.SET_IPD, parameter)
		var expected := clampi(parameter, 50, 74)
		_check_ipd(expected)
		_expect_state(Protocol.Phase.SELECTION, "Selection publishes clamped IPD %d" % expected, {"ipd_mm": expected})
	for slot: int in [1, 2, 3, 0]:
		_send(Protocol.CommandCode.SET_SUBJECT, slot)
		_check(_active_choice(selection, CRAFT_NAMES, slot), "Selection highlights " + CRAFT_NAMES[slot])
		_expect_state(Protocol.Phase.SELECTION, "Selection publishes " + CRAFT_NAMES[slot], {"subject": slot})
	for mode: int in [Protocol.FlightMode.HEAD_STEERING, Protocol.FlightMode.REMOTE, Protocol.FlightMode.SIGHTSEEING]:
		_send(Protocol.CommandCode.SET_MODE, mode)
		_check(_active_choice(selection, MODE_NAMES, mode), "Selection highlights " + MODE_NAMES[mode])
		_expect_state(Protocol.Phase.SELECTION, "Selection publishes " + MODE_NAMES[mode], {"mode": mode})


func _fly(stereo: Stereo, seagull: Node3D) -> bool:
	var seagull_distance := await _horizontal_travel(seagull)
	_check(seagull_distance > 0.5, "The seagull moves when the initial countdown ends")
	var biplane := _swap(stereo, 1, 0, Protocol.Phase.FLIGHT)
	if biplane == null:
		return false
	var biplane_distance := await _horizontal_travel(biplane)
	_check(biplane_distance > seagull_distance * 1.2, "Live swap increases cruise speed (%.2f m to %.2f m in 18 ticks)" % [seagull_distance, biplane_distance])
	if _swap(stereo, 0, 2, Protocol.Phase.FLIGHT) == null:
		return false
	_send(Protocol.CommandCode.SET_MODE, Protocol.FlightMode.REMOTE)
	_expect_state(Protocol.Phase.FLIGHT, "Live mode change publishes remote flight", {"subject": 2, "mode": Protocol.FlightMode.REMOTE})
	var control := Protocol.ControlInput.new()
	control.flags = Protocol.FLIGHT_INPUT_ENABLED
	control.axes = Vector2.RIGHT
	_game.vr_ble_host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	await process_frame
	await process_frame
	var remote := _latest_state()
	_check(remote != null and (remote.flags & Protocol.STATE_REMOTE_INPUT) != 0, "Remote flight reports fresh enabled controller input")
	control.sequence += 1
	control.flags = 0
	_game.vr_ble_host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	await process_frame
	await process_frame
	remote = _latest_state()
	_check(remote != null and (remote.flags & Protocol.STATE_REMOTE_INPUT) == 0, "Clearing controller input updates the published flags")
	var look := InputEventMouseMotion.new()
	look.button_mask = MOUSE_BUTTON_MASK_RIGHT
	look.relative = Vector2(110.0, -48.0)
	root.push_input(look)
	await process_frame
	await process_frame
	_check(not _centered(stereo), "Desktop head movement rotates both eye cameras")
	_send(Protocol.CommandCode.CENTER)
	var center_sequence := _next_command - 1
	await process_frame
	await process_frame
	_check(_centered(stereo), "CENTER aligns both eye cameras with the craft's heading")
	root.push_input(look)
	_send(Protocol.CommandCode.CENTER, 0, center_sequence)
	await process_frame
	await process_frame
	_check(not _centered(stereo), "A replayed CENTER leaves subsequent head movement intact")
	return true


func _horizontal_travel(model: Node3D) -> float:
	var start := model.global_position
	for tick in 18:
		await physics_frame
	var displacement := model.global_position - start
	return Vector2(displacement.x, displacement.z).length()


func _pause_and_resume(stereo: Stereo) -> void:
	_send(Protocol.CommandCode.SET_PAUSE, 1)
	var pause_menu := _game.hud.find_child("VRPause", true, false) as Control
	_check(pause_menu.is_visible_in_tree() and _game.vr_flight.paused, "SET_PAUSE opens the real VR pause panel")
	_check(pause_menu.get_global_transform_with_canvas().y.y < 0.0, "Pause keeps the mounted orientation")
	_expect_state(Protocol.Phase.PAUSE, "Pause publishes the frozen flight", {"subject": 2, "countdown": 0})
	_swap(stereo, 2, 3, Protocol.Phase.PAUSE)
	var eagle := _game.vr_flight.get_node(CRAFT_NAMES[3]) as Node3D
	var frozen_pose := eagle.global_transform
	await process_frame
	await process_frame
	_check(eagle.global_transform.is_equal_approx(frozen_pose), "The eagle stays frozen in the pause menu")
	_swap(stereo, 3, 0, Protocol.Phase.PAUSE)
	_send(Protocol.CommandCode.SET_MODE, Protocol.FlightMode.HEAD_STEERING)
	_check(_game.hud._vr_pause_mode.text == AppLocale.t("HEAD STEERING"), "Paused mode change updates the visible caption")
	_expect_state(Protocol.Phase.PAUSE, "Pause publishes its new mode", {"mode": Protocol.FlightMode.HEAD_STEERING})
	_send(Protocol.CommandCode.SET_IPD, 99)
	_check_ipd(74, stereo)
	_expect_state(Protocol.Phase.PAUSE, "Pause publishes its new IPD", {"ipd_mm": 74})
	for profile: int in [Stereo.LensDistortion.LIGHT, Stereo.LensDistortion.STANDARD, Stereo.LensDistortion.NONE]:
		_send(Protocol.CommandCode.SET_DISTORTION, profile)
		_check(_active_choice(pause_menu, LENS_NAMES, profile), "Pause highlights lens setting " + LENS_NAMES[profile])
		for side: String in ["LeftDisplay", "RightDisplay"]:
			var display := stereo.get_node(side) as TextureRect
			var lens := display.material as ShaderMaterial
			var matches: bool = lens == null if profile == Stereo.LensDistortion.NONE else lens != null and lens.get_shader_parameter(&"coefficients") == Stereo.LENS_PROFILES[profile]
			_check(matches, "%s uses lens setting %s" % [side, LENS_NAMES[profile]])
		_expect_state(Protocol.Phase.PAUSE, "Pause publishes lens setting " + LENS_NAMES[profile], {"distortion": profile})
	_send(Protocol.CommandCode.SET_PAUSE, 0)
	_check(not pause_menu.is_visible_in_tree() and _game.vr_flight.paused, "Resume closes the pause panel and holds flight for centering")
	_expect_countdown(stereo, 3)
	await _finish_countdown(stereo)


func _requery_after_reconnect() -> void:
	var publications := _snapshots.size()
	_send(Protocol.CommandCode.REQUEST_STATE)
	_check(_snapshots.size() == publications + 1, "REQUEST STATE publishes a fresh snapshot without a state change")
	_game.vr_ble_host.set_connected(false)
	publications = _snapshots.size()
	_send(Protocol.CommandCode.SET_SUBJECT, 1)
	_check(_snapshots.size() == publications and _game.vr_ble_host.advertising, "Disconnect rejects commands and resumes advertising")
	_game.vr_ble_host.set_connected(true)
	_next_command = 255
	publications = _snapshots.size()
	_send(Protocol.CommandCode.REQUEST_STATE)
	_send(Protocol.CommandCode.REQUEST_STATE)
	_check(_snapshots.size() == publications + 2, "Reconnection accepts a fresh command sequence and wraps from 255 to 0")
	_send(Protocol.CommandCode.REQUEST_STATE, 0, 0)
	_send(Protocol.CommandCode.REQUEST_STATE, 0, 255)
	_check(_snapshots.size() == publications + 2, "Wrapped command sequence rejects duplicate and old state requests")
	_expect_state(Protocol.Phase.SELECTION, "Requery agrees with the preserved selection", {"subject": 0, "mode": Protocol.FlightMode.HEAD_STEERING, "ipd_mm": 74})


func _drive_and_land() -> void:
	var garage_vehicle := _game.car.vehicle_index
	var garage_map := _game.hud.selected_free_drive_map
	var garage_title := _game.hud._vehicle.text
	_send(Protocol.CommandCode.SET_SUBJECT, 4)
	_expect_state(Protocol.Phase.SELECTION, "Car selection publishes remote driving", {"subject": 4, "mode": 2, "vehicle": 20})
	for swipe in 9:
		_send(Protocol.CommandCode.CYCLE_CHOICE, 0)
	_expect_state(Protocol.Phase.SELECTION, "Selection can swipe to a free-drive biplane", {"vehicle": 11})
	_send(Protocol.CommandCode.START)
	var drive := _game.vr_drive
	if not _check(drive != null and root.disable_3d, "Car selection launches VR Drive"):
		return
	var input := Protocol.ControlInput.new()
	input.flags = Protocol.FLIGHT_INPUT_ENABLED
	for tick in 210:
		await physics_frame
		if not drive.paused:
			break
	_check(not drive.paused and _game.car.speed_kph < 0.1, "Countdown releases an idle car")
	await _pedals(input, 1, 5)
	await _pedals(input, 3, 6, Protocol.ControlEvent.TAKEOFF)
	_check(drive.uses_road_controls() and not drive.can_takeoff(), "A low-speed chord does not launch the car")
	for tick in 300:
		await _pedals(input, 9, 1)
		if drive.can_takeoff():
			break
	_check(drive.can_takeoff(), "Holding the right pedal reaches takeoff speed")
	await _pedals(input, 3, 6, Protocol.ControlEvent.TAKEOFF)
	for tick in 100:
		await _pedals(input, 3, 1)
		if not drive.uses_road_controls() and drive.plane.global_position.y > 2.0:
			break
	_check(not drive.uses_road_controls() and drive.plane.global_position.y > 2.0, "The takeoff chord overrides braking while lifting")
	for tick in 150:
		await _pedals(input, 2, 1)
		if drive.can_land() and drive.airspeed > 30.0:
			break
	_check(drive.can_land() and drive.airspeed > 30.0, "The left pedal alone does not brake in the air")
	await _pedals(input, 3, 6, Protocol.ControlEvent.LAND)
	await _pedals(input, 3, 350)
	_check(drive.uses_road_controls() and _game.car.speed_kph < 0.5 and _game.car.global_position.z < 190.0, "Holding both pedals through touchdown stops on the runway")
	await _pedals(input, 1, 30)
	_check(_game.car.speed_kph < 0.5, "Lifting the left finger first after touchdown keeps the accelerator disarmed")
	await _pedals(input, 0, 3)
	await _pedals(input, 1, 35)
	_check(_game.car.speed_kph > 10.0, "A fresh right press drives again")
	_game.vr_ble_host.set_connected(false)
	for tick in 40:
		await physics_frame
	_check(_game.car.speed_kph < 0.5, "Disconnect brakes the moving car")
	_game.vr_ble_host.set_connected(true)
	_send(Protocol.CommandCode.RETURN_TO_SELECTION)
	_check(_game.vr_drive == null and _game.car.model.is_visible_in_tree() and not root.disable_3d, "Leaving VR Drive restores the garage vehicle and camera")
	_check(_game.car.vehicle_index == garage_vehicle and _game.hud._vehicle.text == garage_title and _game.hud.selected_free_drive_map == garage_map, "VR Drive preserves the ordinary Garage vehicle, title and map")
	_expect_state(Protocol.Phase.SELECTION, "The remote still has its own vehicle selection", {"vehicle": 11})


func _pedals(input: Protocol.ControlInput, buttons: int, ticks: int, event := Protocol.ControlEvent.NONE) -> void:
	input.buttons = buttons
	input.throttle = 32767 if (buttons & 3) == 1 else 0
	input.brake = 32767 if (buttons & 2) != 0 else 0
	input.event_code = event
	if event != Protocol.ControlEvent.NONE:
		input.event_sequence += 1
	for tick in ticks:
		input.sequence += 1
		_game.vr_ble_host.receive_control(Protocol.encode_control(input), Time.get_ticks_msec())
		await physics_frame


func _ordinary_fly(selection: Control) -> void:
	_game.vr_ble_host.set_connected(false)
	if not _press(selection, "Garage"):
		return
	_expect_state(Protocol.Phase.GARAGE, "Leaving VR publishes the Garage phase")
	var publications := _snapshots.size()
	_game.vr_ble_host.set_connected(true)
	_send(Protocol.CommandCode.START)
	_check(not _game.vr_ble_host.connected and not _game.vr_ble_host.advertising and _snapshots.size() == publications, "Leaving VR closes BLE and rejects later controller writes")
	if not _press(_game.hud, "Fly"):
		return
	var fly_menu := _game.hud.find_child("FlightSelection", true, false) as Control
	if not _press(fly_menu, "VehicleFlight"):
		return
	await process_frame
	_check(_game.flight != null and _game.flight.camera.is_current() and _game.vr_flight == null and _game.get_node_or_null("VRStereo") == null and not root.disable_3d and not _game.hud.is_vr_overlay(), "Ordinary Fly launches the main camera without VR rendering or HUD")
	_game.hud.pause_requested.emit()
	_game.hud.flight_garage_requested.emit()
	await process_frame
	_check(_game.flight == null and _game.hud._fly_button.is_visible_in_tree() and not _game.vr_ble_host.connected and not _game.vr_ble_host.advertising, "Ordinary Fly returns to Garage with BLE still closed")


func _swap(stereo: Stereo, old_slot: int, new_slot: int, phase: Protocol.Phase) -> Node3D:
	var flight := _game.vr_flight
	var model := flight.get_node_or_null(CRAFT_NAMES[old_slot]) as Node3D
	if not _check(model != null, "Swap starts with the visible " + CRAFT_NAMES[old_slot]):
		return null
	var pose := model.global_transform
	var left_basis := _camera(stereo, "LeftEye").global_basis
	var right_basis := _camera(stereo, "RightEye").global_basis
	_send(Protocol.CommandCode.SET_SUBJECT, new_slot)
	var replacement := _check_craft(stereo, new_slot)
	if replacement != null:
		_check(replacement.global_position.is_equal_approx(pose.origin) and replacement.global_transform.basis.orthonormalized().is_equal_approx(pose.basis.orthonormalized()), "Replacing %s with %s preserves the rendered flight pose" % [CRAFT_NAMES[old_slot], CRAFT_NAMES[new_slot]])
		_check(_camera(stereo, "LeftEye").global_basis.is_equal_approx(left_basis) and _camera(stereo, "RightEye").global_basis.is_equal_approx(right_basis), "Both eye cameras preserve their facing during the swap")
	_expect_state(phase, "Swap publishes " + CRAFT_NAMES[new_slot], {"subject": new_slot})
	return replacement


func _check_craft(stereo: Stereo, slot: int) -> Node3D:
	var flight := _game.vr_flight
	var model := flight.get_node_or_null(CRAFT_NAMES[slot]) as Node3D
	if not _check(model != null and model.is_visible_in_tree() and model.get_child_count() > 0, "Stereo shows the " + CRAFT_NAMES[slot] + " model"):
		return null
	var model_count := 0
	for craft_name: String in CRAFT_NAMES:
		model_count += int(flight.has_node(craft_name))
	_check(model_count == 1, "There is exactly one craft model in the shared stereo world")
	var left := _camera(stereo, "LeftEye")
	var right := _camera(stereo, "RightEye")
	var center := (left.global_position + right.global_position) * 0.5
	var offset := Basis(Vector3.UP, model.rotation.y).inverse() * (center - model.global_position)
	var seat: Vector3 = VrFlight.COCKPIT if slot == 0 else VrFlight.BIRD_SEATS[slot - 1]
	var world := model.get_world_3d()
	_check(offset.distance_to(seat) < 0.001 and left.is_current() and right.is_current() and left.get_world_3d() == world and right.get_world_3d() == world, "Both eye cameras share the correct seat and world for " + CRAFT_NAMES[slot])
	return model


func _finish_countdown(stereo: Stereo) -> bool:
	var elapsed := 0.0
	for seconds in [2, 1, 0]:
		var budget := 120
		while budget > 0:
			await process_frame
			elapsed += _game.get_process_delta_time()
			var state := _latest_state()
			if state != null and state.countdown == seconds:
				break
			budget -= 1
		if not _check(budget > 0, "Stereo countdown reaches %d on schedule" % seconds):
			return false
		_expect_countdown(stereo, seconds)
	var tolerance := 2.0 * _game.get_process_delta_time()
	return _check(not _game.vr_flight.paused and absf(elapsed - 3.0) <= tolerance, "Flight starts after %.2f simulated seconds" % elapsed)


func _expect_countdown(stereo: Stereo, seconds: int) -> void:
	var phase := Protocol.Phase.COUNTDOWN if seconds > 0 else Protocol.Phase.FLIGHT
	_expect_state(phase, "Stereo publishes countdown value %d" % seconds, {"countdown": seconds})
	for side: String in ["LeftDisplay", "RightDisplay"]:
		var label := stereo.get_node(side + "/CenterCountdown") as Label
		_check(label.is_visible_in_tree() == (seconds > 0) and (seconds == 0 or label.text == str(seconds)), "%s agrees with published countdown %d" % [side, seconds])
		_check(label.get_global_transform_with_canvas().y.y < -0.99, "%s keeps its orientation through countdown and flight" % side)


func _check_ipd(mm: int, stereo: Stereo = null) -> void:
	var pause_menu := _game.hud.find_child("VRPause", true, false) as Control
	var slider := pause_menu.get_node("IPD") as HSlider
	var readout := pause_menu.get_node("IPDValue") as Label
	_check(int(slider.value) == mm and readout.text == AppLocale.t("%d mm" % mm), "VR pause slider and readout show %d mm" % mm)
	if stereo != null:
		var left := _camera(stereo, "LeftEye")
		var right := _camera(stereo, "RightEye")
		_check(absf(left.global_position.distance_to(right.global_position) * 1000.0 - mm) < 0.03, "Eye camera spacing is %d mm" % mm)


func _centered(stereo: Stereo) -> bool:
	var model := _game.vr_flight.get_node(CRAFT_NAMES[2]) as Node3D
	var heading := Basis(Vector3.UP, model.rotation.y)
	return _camera(stereo, "LeftEye").global_basis.is_equal_approx(heading) and _camera(stereo, "RightEye").global_basis.is_equal_approx(heading)


func _camera(stereo: Stereo, eye: String) -> Camera3D:
	return stereo.get_node(eye + "/EyeCamera") as Camera3D


func _active_choice(parent: Control, names: Array, selected: int) -> bool:
	for index in names.size():
		var choice := parent.get_node(names[index]) as Button
		if choice.button_pressed != (index == selected):
			return false
	return true


func _press(parent: Control, button_name: String) -> bool:
	var button := parent.find_child(button_name, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree(), button_name + " is available in the HUD"):
		return false
	button.pressed.emit()
	return true


func _send(opcode: Protocol.CommandCode, parameter := 0, sequence := -1) -> void:
	var command := Protocol.HostCommand.new()
	command.opcode = opcode
	command.parameter = parameter
	command.sequence = sequence if sequence >= 0 else _next_command
	if sequence < 0:
		_next_command = (_next_command + 1) & 0xff
	_game.vr_ble_host.receive_command(Protocol.encode_command(command))


func _record_state(packet: PackedByteArray) -> void:
	_snapshots.append(packet.duplicate())


func _latest_state() -> Protocol.HostState:
	return null if _snapshots.is_empty() else Protocol.decode_state(_snapshots.back())


func _expect_state(phase: Protocol.Phase, label: String, fields := {}) -> void:
	var state := _latest_state()
	var matches := state != null and state.phase == phase and state.reserved == 0
	for field in fields:
		matches = matches and state.get(field) == fields[field]
	_check(matches, label)


func _check_snapshot_sequences() -> void:
	var valid := not _snapshots.is_empty()
	var previous := -1
	for packet: PackedByteArray in _snapshots:
		var state := Protocol.decode_state(packet)
		if state == null or (previous >= 0 and state.sequence != ((previous + 1) & 0xff)):
			valid = false
			break
		previous = state.sequence
	_check(valid, "%d published 12-byte snapshots have consecutive wire sequences" % _snapshots.size())


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	_failures += int(not condition)
	print("%s %s" % ["PASS" if condition else "FAIL", label])
	return condition
