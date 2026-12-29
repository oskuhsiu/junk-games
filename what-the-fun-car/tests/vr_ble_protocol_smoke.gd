extends SceneTree

const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const BleHost = preload("res://scripts/vr_ble_host.gd")
const VECTORS := "res://../vr-ble/protocol/v1-vectors.json"
const CONTROL_FIELDS := ["flags", "sequence", "throttle", "brake", "buttons", "event_sequence", "event_code"]
const COMMAND_FIELDS := ["sequence", "opcode", "parameter", "reserved"]
const STATE_FIELDS := ["sequence", "phase", "subject", "mode", "ipd_mm", "distortion", "countdown", "flags", "vehicle", "interaction", "reserved"]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	var path := ProjectSettings.globalize_path(VECTORS).simplify_path()
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null:
		push_error("Unable to read %s: %s" % [path, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	var document := JSON.new()
	if document.parse(source.get_as_text()) != OK or not document.data is Dictionary:
		push_error("Expected a JSON object in " + path)
		quit(1)
		return
	var vectors: Dictionary = document.data
	if vectors.get("version") != Protocol.VERSION:
		push_error("Expected protocol version %d in %s" % [Protocol.VERSION, path])
		quit(1)
		return
	for section: String in ["control", "command", "state"]:
		var rows: Variant = vectors.get(section)
		if not rows is Array or rows.is_empty():
			push_error("Expected a nonempty %s array in %s" % [section, path])
			quit(1)
			return
	for row: Variant in vectors.control:
		var wire := _read_vector(row, Protocol.CONTROL_SIZE, CONTROL_FIELDS + ["steering", "pitch"], path)
		if wire.is_empty():
			return
		var control := Protocol.decode_control(wire)
		_check(_fields(control, row, CONTROL_FIELDS), "Control fields " + row.hex)
		if control != null:
			var axes := Vector2(_normalized(row.steering), _normalized(row.pitch))
			_check(control.axes.is_equal_approx(axes) and Protocol.encode_control(control) == wire, "Signed control axes and LE round trip")
		wire[0] = 2
		_check(Protocol.decode_control(wire) == null, "Unknown Control Input version is ignored")
	for row: Variant in vectors.command:
		var wire := _read_vector(row, Protocol.COMMAND_SIZE, COMMAND_FIELDS, path)
		if wire.is_empty():
			return
		var command := Protocol.decode_command(wire)
		_check(_fields(command, row, COMMAND_FIELDS) and Protocol.encode_command(command) == wire, "Host Command LE round trip")
		wire[2] = 0xff
		_check(Protocol.decode_command(wire) == null, "Unknown command opcode is ignored")
		wire[2] = int(row.opcode)
		wire[0] = 2
		_check(Protocol.decode_command(wire) == null, "Unknown Host Command version is ignored")
	for row: Variant in vectors.state:
		var wire := _read_vector(row, Protocol.STATE_SIZE, STATE_FIELDS, path)
		if wire.is_empty():
			return
		var state := Protocol.decode_state(wire)
		_check(_fields(state, row, STATE_FIELDS) and Protocol.encode_state(state) == wire, "Host State LE round trip")
		wire[2] = 0xff
		_check(Protocol.decode_state(wire) == null, "Unknown Host State phase is ignored")
		wire[2] = int(row.phase)
		wire[4] = 0xff
		_check(Protocol.decode_state(wire) == null, "Unknown Host State mode is ignored")
		wire[4] = int(row.mode)
		wire[0] = 2
		_check(Protocol.decode_state(wire) == null, "Unknown Host State version is ignored")
	_check(Protocol.decode_control(PackedByteArray()) == null and Protocol.decode_command(PackedByteArray([1])) == null and Protocol.decode_state(PackedByteArray([1])) == null, "Truncated packets are ignored")
	_check_transport()
	print("VR BLE protocol: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _read_vector(row: Variant, size: int, keys: Array, path: String) -> PackedByteArray:
	var wire := PackedByteArray()
	if row is Dictionary:
		var hex: Variant = row.get("hex")
		if hex is String and hex.length() == size * 2 and hex.is_valid_hex_number():
			wire = hex.hex_decode()
		for key: String in keys:
			var value: Variant = row.get(key)
			if not (value is int or (value is float and is_finite(value) and value == floorf(value))):
				wire.clear()
				break
	if wire.size() == size:
		return wire
	push_error("Expected a %d-byte vector with integer fields in %s" % [size, path])
	quit(1)
	return PackedByteArray()


func _check_transport() -> void:
	var host := BleHost.new()
	var events: Array[String] = []
	host.center_requested.connect(func() -> void: events.append("center"))
	host.pause_requested.connect(func() -> void: events.append("pause"))
	host.start("WTFC-00AB")
	_check(host.advertising and not host.connected, "Active VR advertises while disconnected")
	host.set_connected(true)
	_check(not host.advertising and host.connected, "Connection stops advertising")
	var control := Protocol.ControlInput.new()
	control.flags = Protocol.FLIGHT_INPUT_ENABLED
	control.axes = Vector2.RIGHT
	control.event_sequence = 255
	control.event_code = Protocol.ControlEvent.CENTER
	for index in range(6):
		control.sequence = (0xffff + index) & 0xffff
		host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	_check(host.axes().is_equal_approx(Vector2.RIGHT) and events == ["center"], "Wrapped sequence accepts six fresh frames and triggers their event once")
	control.axes = Vector2.LEFT
	control.event_sequence = 0
	control.event_code = Protocol.ControlEvent.TOGGLE_PAUSE
	for sequence in [4, 2, 0xfffe, 0x8004]:
		control.sequence = sequence
		host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	_check(host.axes().is_equal_approx(Vector2.RIGHT) and events == ["center"], "Duplicate, old, and ambiguous sequence values do not move the aircraft or replay events")
	control.sequence = 5
	var unsupported := Protocol.encode_control(control)
	unsupported[15] = 0xff
	host.receive_control(unsupported, Time.get_ticks_msec())
	_check(host.axes().is_equal_approx(Vector2.RIGHT) and events == ["center"], "Unknown event does not consume the control or action sequence")
	host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	_check(host.axes().is_equal_approx(Vector2.LEFT) and events == ["center", "pause"], "Next valid packet changes axes and wraps the event sequence")
	control.sequence = 6
	control.flags = 0
	host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	_check(host.axes() == Vector2.ZERO, "Disabled flight input is neutral even when packet axes are nonzero")
	control.sequence = 7
	control.flags = Protocol.FLIGHT_INPUT_ENABLED
	control.event_sequence = 1
	events.clear()
	host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec() - BleHost.INPUT_TIMEOUT_MS - 1)
	_check(host.axes() == Vector2.ZERO and events.is_empty(), "Input older than the 300 ms limit is neutral and cannot dispatch a delayed event")
	host.set_connected(false)
	_check(host.advertising and not host.connected and host.axes() == Vector2.ZERO, "Disconnect clears axes and resumes advertising")
	host.set_connected(true)
	control.sequence = 0
	host.receive_control(Protocol.encode_control(control), Time.get_ticks_msec())
	_check(host.axes().is_equal_approx(Vector2.LEFT), "A fresh connection starts its own sequence")
	host.stop()
	host.set_connected(true)
	_check(not host.advertising and not host.connected and host.axes() == Vector2.ZERO, "Garage release stops advertising and ignores later connection events")


func _fields(packet: RefCounted, row: Dictionary, keys: Array) -> bool:
	if packet == null:
		return false
	for key: String in keys:
		if packet.get(key) != int(row[key]):
			return false
	return true


func _normalized(value: float) -> float:
	return value / (32768.0 if value < 0.0 else 32767.0)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	_failures += int(not condition)
	print("%s %s" % ["PASS" if condition else "FAIL", label])
