extends RefCounted

const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const INPUT_TIMEOUT_MS := 300

signal state_changed
signal center_requested
signal pause_requested
signal maneuver_requested(action: Protocol.ControlEvent)
signal command_received(command: Protocol.HostCommand)
signal state_published(packet: PackedByteArray)

var pairing_code := ""
var advertising: bool:
	get:
		return _active and (_native_status == "advertising" if _native != null or _mac != null else not connected)
var connected := false

var _native: Object
var _mac: FileAccess
var _mac_pid := 0
var _mac_pending := ""
var _native_status := ""
var _connection_id := 0
var _active := false
var _last_sequence := -1
var _last_event_sequence := -1
var _last_command_sequence := -1
var _received_at_ms := 0
var _axes := Vector2.ZERO
var _pedals := Vector2.ZERO
var _buttons := 0
var _calibration := 0
var _calibrated_until := 0
var _input_enabled := false
var _state_sequence := 0
var _published_state := PackedByteArray()


func _init() -> void:
	if Engine.has_singleton("WtfcBleHost"):
		_native = Engine.get_singleton("WtfcBleHost")
	elif OS.has_feature("android") or OS.has_feature("ios"):
		_native_status = "error"


func start(code: String) -> void:
	_active = true
	pairing_code = code
	if _native != null:
		_native.start(code)
	elif OS.has_feature("macos") and _mac == null and OS.get_cmdline_user_args().has("--vr-ble"):
		var program := ProjectSettings.globalize_path("res://build/macos/WtfcBleHost")
		var process := OS.execute_with_pipe(program, [code], false)
		if process.is_empty():
			_set_status("error")
			return
		_mac = process.stdio
		_mac_pid = process.pid
		_mac.store_line(_published_state.hex_encode())


func stop() -> void:
	_active = false
	if _native != null:
		_native.stop()
	if _mac != null:
		_mac.close()
		_mac = null
		_mac_pending = ""
		_native_status = ""
	set_connected(false)


func suspend() -> void:
	if _native == null or OS.has_feature("ios"):
		stop()
	else:
		set_connected(false)


func poll() -> void:
	if not _active:
		return
	if _mac != null:
		_poll_mac()
		return
	if _native == null:
		return
	var update: Dictionary = _native.pollUpdate()
	if not update.is_empty():
		_apply_transport_update(update)
	while connected:
		var packet: PackedByteArray = _native.takeCommand(_connection_id)
		if packet.is_empty():
			break
		receive_command(packet)


func _apply_transport_update(update: Dictionary) -> void:
	if _connection_id != update["connection_id"]:
		_connection_id = update["connection_id"]
		_clear_input()
	_set_status(update["status"])
	if connected and update.has("packet"):
		receive_control(update["packet"], Time.get_ticks_msec() - int(update["age_ms"]))


func _poll_mac() -> void:
	if not OS.is_process_running(_mac_pid):
		_mac.close()
		_mac = null
		_mac_pending = ""
		_set_status("error")
		return
	var available := _mac.get_length()
	if available == 0:
		return
	var lines := (_mac_pending + _mac.get_buffer(available).get_string_from_ascii()).split("\n")
	_mac_pending = lines[-1]
	for index in lines.size() - 1:
		var fields := lines[index].split(" ", false, 1)
		if fields.size() == 1:
			_set_status(fields[0])
		elif fields.size() == 2 and fields[0].is_valid_int() and fields[1].is_valid_hex_number():
			var packet := fields[1].hex_decode()
			if packet.size() == Protocol.COMMAND_SIZE:
				receive_command(packet)
			else:
				var age_ms := maxi(0, int(Time.get_unix_time_from_system() * 1000) - fields[0].to_int())
				receive_control(packet, Time.get_ticks_msec() - age_ms)


func _set_status(status: String) -> void:
	var previous_status := _native_status
	var was_connected := connected
	_native_status = status
	set_connected(status == "connected")
	if connected == was_connected and status != previous_status:
		state_changed.emit()


func status_text() -> String:
	if connected:
		return "BLE CONNECTED"
	match _native_status:
		"advertising":
			return "BLE ADVERTISING"
		"unsupported":
			return "BLE UNSUPPORTED"
		"advertising_unavailable":
			return "BLE CAN'T ADVERTISE"
		"permission_required":
			return "BLE NEEDS ACCESS"
		"bluetooth_off":
			return "BLUETOOTH OFF"
		"error":
			return "BLE UNAVAILABLE"
	return "BLE DISCONNECTED"


func set_connected(value: bool) -> void:
	var was_connected := connected
	connected = _active and value
	if not connected:
		_clear_input()
	if connected != was_connected:
		state_changed.emit()


func _clear_input() -> void:
	_last_sequence = -1
	_last_event_sequence = -1
	_last_command_sequence = -1
	_axes = Vector2.ZERO
	_pedals = Vector2.ZERO
	_buttons = 0
	_calibration = 0
	_calibrated_until = 0
	_input_enabled = false


func receive_control(packet: PackedByteArray, received_at_ms: int) -> void:
	if not connected or Time.get_ticks_msec() - received_at_ms > INPUT_TIMEOUT_MS:
		return
	var control := Protocol.decode_control(packet)
	if control == null:
		return
	var sequence_distance := (control.sequence - _last_sequence) & 0xffff
	if _last_sequence >= 0 and (sequence_distance == 0 or sequence_distance >= 0x8000):
		return
	_last_sequence = control.sequence
	var previous_buttons := _buttons & (Protocol.ACCELERATOR_HELD | Protocol.BRAKE_HELD) if remote_input_active() else 0
	_received_at_ms = received_at_ms
	_input_enabled = (control.flags & Protocol.FLIGHT_INPUT_ENABLED) != 0
	_axes = control.axes
	_buttons = control.buttons
	_calibration = control.flags >> 4
	_pedals.y = maxf(0.0, control.brake / 32767.0)
	_pedals.x = 0.0 if _pedals.y > 0 else Protocol.decode_axis(control.throttle)
	if control.event_code == Protocol.ControlEvent.NONE or control.event_sequence == _last_event_sequence:
		return
	_last_event_sequence = control.event_sequence
	match control.event_code:
		Protocol.ControlEvent.CENTER: center_requested.emit()
		Protocol.ControlEvent.CALIBRATE:
			_calibrated_until = Time.get_ticks_msec() + 900
			center_requested.emit()
		Protocol.ControlEvent.TOGGLE_PAUSE: pause_requested.emit()
		Protocol.ControlEvent.TAKEOFF, Protocol.ControlEvent.LAND:
			var held := Protocol.ACCELERATOR_HELD if control.event_code == Protocol.ControlEvent.TAKEOFF else Protocol.BRAKE_HELD
			if _input_enabled and previous_buttons == held and (_buttons & held) != 0:
				maneuver_requested.emit(control.event_code)


func axes() -> Vector2:
	return _axes if remote_input_active() else Vector2.ZERO


func pedals() -> Vector2:
	return _pedals if remote_input_active() else Vector2.ZERO


func accelerator_held() -> bool:
	return remote_input_active() and (_pedals.x > 0.0 or (_buttons & Protocol.ACCELERATOR_HELD) != 0)


func drive_tier(forward_gears: int) -> int:
	if not remote_input_active():
		return 1
	if _buttons & Protocol.MAX_SPEED:
		return forward_gears
	if forward_gears == 5:
		if _buttons & Protocol.FOURTH:
			return 4
		if _buttons & Protocol.FAST:
			return 3
		return 2 if _buttons & Protocol.SECOND else 1
	return 2 if _buttons & Protocol.FAST else 1


func calibration() -> int:
	var now := Time.get_ticks_msec()
	if now < _calibrated_until:
		return 11
	return _calibration if now - _received_at_ms <= INPUT_TIMEOUT_MS else 0


func remote_input_active() -> bool:
	return connected and _input_enabled and Time.get_ticks_msec() - _received_at_ms <= INPUT_TIMEOUT_MS


func receive_command(packet: PackedByteArray) -> void:
	if not connected:
		return
	var command := Protocol.decode_command(packet)
	if command == null:
		return
	var distance := (command.sequence - _last_command_sequence) & 0xff
	if _last_command_sequence >= 0 and (distance == 0 or distance >= 0x80):
		return
	_last_command_sequence = command.sequence
	command_received.emit(command)


func publish_state(state: Protocol.HostState, force := false) -> void:
	state.sequence = _state_sequence
	if not force and Protocol.encode_state(state) == _published_state:
		return
	_state_sequence = (_state_sequence + 1) & 0xff
	state.sequence = _state_sequence
	var packet := Protocol.encode_state(state)
	_published_state = packet
	if _native != null:
		_native.publishState(packet)
	elif _mac != null:
		_mac.store_line(packet.hex_encode())
	state_published.emit(packet)
