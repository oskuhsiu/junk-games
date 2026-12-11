extends RefCounted

const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const INPUT_TIMEOUT_MS := 300

signal state_changed
signal center_requested
signal pause_requested
signal command_received(command: Protocol.HostCommand)
signal state_published(packet: PackedByteArray)

var pairing_code := ""
var advertising: bool:
	get:
		return _active and (_native_status == "advertising" if OS.has_feature("android") else not connected)
var connected := false

var _native: Object
var _native_status := ""
var _connection_id := 0
var _active := false
var _last_sequence := -1
var _last_event_sequence := -1
var _last_command_sequence := -1
var _received_at_ms := 0
var _axes := Vector2.ZERO
var _input_enabled := false
var _state_sequence := 0
var _published_state := PackedByteArray()


func _init() -> void:
	if Engine.has_singleton("WtfcBleHost"):
		_native = Engine.get_singleton("WtfcBleHost")
	elif OS.has_feature("android"):
		_native_status = "error"


func start(code: String) -> void:
	_active = true
	pairing_code = code
	if _native != null:
		_native.start(code)


func stop() -> void:
	_active = false
	if _native != null:
		_native.stop()
	set_connected(false)


func suspend() -> void:
	if _native == null:
		stop()
	else:
		set_connected(false)


func poll() -> void:
	if not _active or _native == null:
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
	var previous_status := _native_status
	var was_connected := connected
	_native_status = update["status"]
	set_connected(_native_status == "connected")
	if connected == was_connected and _native_status != previous_status:
		state_changed.emit()
	if connected and update.has("packet"):
		receive_control(update["packet"], Time.get_ticks_msec() - int(update["age_ms"]))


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
	_received_at_ms = received_at_ms
	_input_enabled = (control.flags & Protocol.FLIGHT_INPUT_ENABLED) != 0
	_axes = control.axes
	if control.event_code == Protocol.ControlEvent.NONE or control.event_sequence == _last_event_sequence:
		return
	_last_event_sequence = control.event_sequence
	match control.event_code:
		Protocol.ControlEvent.CENTER: center_requested.emit()
		Protocol.ControlEvent.TOGGLE_PAUSE: pause_requested.emit()


func axes() -> Vector2:
	return _axes if remote_input_active() else Vector2.ZERO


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
	state_published.emit(packet)
