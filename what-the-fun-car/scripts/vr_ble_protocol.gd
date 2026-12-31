extends RefCounted

const VERSION := 1
const CONTROL_SIZE := 16
const COMMAND_SIZE := 8
const STATE_SIZE := 12
const FLIGHT_INPUT_ENABLED := 1
const TILT_CALIBRATED := 2
const STATE_REMOTE_INPUT := 1
const STATE_AIRSPACE_PROTECTION := 2
const STATE_HEAD_MOTION := 4
const STATE_SINGLE_VIEW := 8
const STATE_FIVE_GEARS := 16
const STATE_CAN_SET_DISPLAY := 32
const CAR_SUBJECT := 4
const ACCELERATOR_HELD := 1
const BRAKE_HELD := 2
const FAST := 4
const MAX_SPEED := 8
const SECOND := 16
const FOURTH := 32

enum FlightMode { SIGHTSEEING, HEAD_STEERING, REMOTE }
enum ControlEvent { NONE, CENTER, TOGGLE_PAUSE, HORN, TAKEOFF, LAND, CALIBRATE }
enum Phase { GARAGE, SELECTION, COUNTDOWN, FLIGHT, PAUSE }
enum Interaction { NORMAL, READY, TOOL, BUSY, FLYABLE }
enum CommandCode {
	CENTER = 1,
	SET_PAUSE,
	SET_IPD,
	SET_DISTORTION,
	SET_SUBJECT,
	SET_MODE,
	START,
	RETURN_TO_SELECTION,
	REQUEST_STATE,
	CYCLE_CHOICE,
	OPERATE,
	CANCEL_WORK,
	SET_SINGLE_VIEW,
}

class ControlInput:
	var flags := 0
	var sequence := 0
	var axes := Vector2.ZERO
	var throttle := 0
	var brake := 0
	var buttons := 0
	var event_sequence := 0
	var event_code := ControlEvent.NONE

class HostCommand:
	var sequence := 0
	var opcode := CommandCode.CENTER
	var parameter := 0
	var reserved := 0

class HostState:
	var sequence := 0
	var phase := Phase.GARAGE
	var subject := 0
	var mode := FlightMode.SIGHTSEEING
	var ipd_mm := 64
	var distortion := 0
	var countdown := 0
	var flags := 0
	var vehicle := 0
	var interaction := Interaction.NORMAL
	var reserved := 0


static func encode_control(control: ControlInput) -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(CONTROL_SIZE)
	packet[0] = VERSION
	packet[1] = control.flags
	packet.encode_u16(2, control.sequence)
	packet.encode_s16(4, _encode_axis(control.axes.x))
	packet.encode_s16(6, _encode_axis(control.axes.y))
	packet.encode_s16(8, control.throttle)
	packet.encode_s16(10, control.brake)
	packet.encode_u16(12, control.buttons)
	packet[14] = control.event_sequence
	packet[15] = control.event_code
	return packet


static func decode_control(packet: PackedByteArray) -> ControlInput:
	if not _valid_header(packet, CONTROL_SIZE) or packet[15] > ControlEvent.CALIBRATE:
		return null
	var control := ControlInput.new()
	control.flags = packet[1]
	control.sequence = packet.decode_u16(2)
	control.axes = Vector2(decode_axis(packet.decode_s16(4)), decode_axis(packet.decode_s16(6)))
	control.throttle = packet.decode_s16(8)
	control.brake = packet.decode_s16(10)
	control.buttons = packet.decode_u16(12)
	control.event_sequence = packet[14]
	control.event_code = packet[15] as ControlEvent
	return control


static func encode_command(command: HostCommand) -> PackedByteArray:
	var packet := PackedByteArray([VERSION, command.sequence, command.opcode, command.parameter])
	packet.resize(COMMAND_SIZE)
	packet.encode_u32(4, command.reserved)
	return packet


static func decode_command(packet: PackedByteArray) -> HostCommand:
	if not _valid_header(packet, COMMAND_SIZE) or packet[2] < CommandCode.CENTER or packet[2] > CommandCode.SET_SINGLE_VIEW:
		return null
	var command := HostCommand.new()
	command.sequence = packet[1]
	command.opcode = packet[2] as CommandCode
	command.parameter = packet[3]
	command.reserved = packet.decode_u32(4)
	return command


static func encode_state(state: HostState) -> PackedByteArray:
	return PackedByteArray([
		VERSION, state.sequence, state.phase, state.subject, state.mode,
		state.ipd_mm, state.distortion, state.countdown, state.flags,
		state.vehicle, state.interaction, state.reserved,
	])


static func decode_state(packet: PackedByteArray) -> HostState:
	if not _valid_header(packet, STATE_SIZE) or packet[2] > Phase.PAUSE or packet[4] > FlightMode.REMOTE:
		return null
	if packet[10] > Interaction.FLYABLE:
		return null
	var state := HostState.new()
	state.sequence = packet[1]
	state.phase = packet[2] as Phase
	state.subject = packet[3]
	state.mode = packet[4] as FlightMode
	state.ipd_mm = packet[5]
	state.distortion = packet[6]
	state.countdown = packet[7]
	state.flags = packet[8]
	state.vehicle = packet[9]
	state.interaction = packet[10] as Interaction
	state.reserved = packet[11]
	return state


static func _valid_header(packet: PackedByteArray, size: int) -> bool:
	return packet.size() == size and packet[0] == VERSION


static func _encode_axis(value: float) -> int:
	return roundi(clampf(value, -1.0, 1.0) * (32768.0 if value < 0.0 else 32767.0))


static func decode_axis(value: int) -> float:
	return value / (32768.0 if value < 0 else 32767.0)
