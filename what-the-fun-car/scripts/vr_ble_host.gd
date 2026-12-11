extends RefCounted

const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const INPUT_TIMEOUT_MS := 300

signal connection_changed(connected: bool)
signal center_requested
signal pause_requested

var pairing_code := ""
var advertising := false
var connected := false

var _active := false
var _last_sequence := -1
var _last_event_sequence := -1
var _received_at_ms := 0
var _axes := Vector2.ZERO


func start(code: String) -> void:
	_active = true
	pairing_code = code
	advertising = not connected


func stop() -> void:
	_active = false
	set_connected(false)


func set_connected(value: bool) -> void:
	var was_connected := connected
	connected = _active and value
	advertising = _active and not connected
	if not connected:
		_last_sequence = -1
		_last_event_sequence = -1
		_axes = Vector2.ZERO
	if connected != was_connected:
		connection_changed.emit(connected)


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
	_axes = control.axes if (control.flags & Protocol.FLIGHT_INPUT_ENABLED) != 0 else Vector2.ZERO
	if control.event_code == Protocol.ControlEvent.NONE or control.event_sequence == _last_event_sequence:
		return
	_last_event_sequence = control.event_sequence
	match control.event_code:
		Protocol.ControlEvent.CENTER: center_requested.emit()
		Protocol.ControlEvent.TOGGLE_PAUSE: pause_requested.emit()


func axes() -> Vector2:
	if Time.get_ticks_msec() - _received_at_ms > INPUT_TIMEOUT_MS:
		return Vector2.ZERO
	return _axes
