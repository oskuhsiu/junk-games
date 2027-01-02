package org.vrble.protocol

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import java.util.UUID

object WireProtocol {
    const val VERSION = 1
    const val FLIGHT_INPUT_ENABLED = 1
    const val TILT_CALIBRATED = 2
    const val BUTTON_ACCELERATE = 1
    const val BUTTON_BRAKE = 2
    const val BUTTON_FAST = 4
    const val BUTTON_MAX = 8
    const val BUTTON_SECOND = 16
    const val BUTTON_FOURTH = 32
    const val SINGLE_VIEW = 8
    const val STATE_FIVE_GEARS = 16
    const val STATE_CAN_SET_DISPLAY = 32
    const val CAR = 4
    const val HOST_COMMAND_BYTES = 8
    const val HOST_STATE_BYTES = 12
    const val MIN_IPD_MM = 50
    const val MAX_IPD_MM = 74
    val serviceUuid: UUID = UUID.fromString("77746663-0001-4b54-9a42-5652424c4500")
    val controlUuid: UUID = UUID.fromString("77746663-0002-4b54-9a42-5652424c4500")
    val hostCommandUuid: UUID = UUID.fromString("77746663-0003-4b54-9a42-5652424c4500")
    val hostStateUuid: UUID = UUID.fromString("77746663-0004-4b54-9a42-5652424c4500")

    private val hexadecimalCode = Regex("[0-9A-F]{4}")
    private val legacyNameCode = Regex("(?:^|-)([0-9A-Fa-f]{4})$")

    enum class Event(val wireValue: Int) {
        NONE(0), CENTER(1), TOGGLE_PAUSE(2), RESERVED_HORN(3), TAKEOFF(4), LAND(5), CALIBRATE(6),
    }

    enum class HostCommandCode(val wireValue: Int) {
        CENTER(1), SET_PAUSE(2), SET_IPD(3), SET_DISTORTION(4), SET_SUBJECT(5),
        SET_MODE(6), START(7), RETURN_TO_SELECTION(8), REQUEST_STATE(9),
        CYCLE_CHOICE(10), OPERATE(11), CANCEL_WORK(12), SET_SINGLE_VIEW(13),
    }

    enum class HostPhase(val wireValue: Int) {
        GARAGE(0), SELECTION(1), COUNTDOWN(2), FLIGHT(3), PAUSE(4),
    }

    enum class FlightMode(val wireValue: Int) {
        SIGHTSEEING(0), HEAD_STEERING(1), REMOTE(2),
    }

    enum class Interaction(val wireValue: Int) {
        NORMAL(0), READY(1), TOOL(2), BUSY(3), FLYABLE(4),
    }

    data class Control(
        val sequence: Int,
        val flags: Int = 0,
        val steering: Int = 0,
        val pitch: Int = 0,
        val throttle: Int = 0,
        val brake: Int = 0,
        val buttons: Int = 0,
        val eventSequence: Int = 0,
        val event: Event = Event.NONE,
    ) {
        init {
            require(sequence in 0..0xffff && buttons in 0..0xffff) { "Control sequence and buttons must be unsigned 16-bit values" }
            require(flags in 0..0xff && eventSequence in 0..0xff) { "Control flags and event sequence must be unsigned bytes" }
            val axis = Short.MIN_VALUE.toInt()..Short.MAX_VALUE.toInt()
            require(steering in axis && pitch in axis && throttle in axis && brake in axis) { "Control axes must be signed 16-bit values" }
        }
    }

    data class HostState(
        val sequence: Int,
        val phase: HostPhase,
        val subject: Int,
        val mode: FlightMode,
        val ipdMm: Int,
        val distortion: Int,
        val countdown: Int,
        val flags: Int,
        val vehicle: Int,
        val interaction: Interaction,
    ) {
        val singleView: Boolean get() = flags and SINGLE_VIEW != 0
        val fiveGears: Boolean get() = flags and STATE_FIVE_GEARS != 0
        val canSetDisplay: Boolean get() = flags and STATE_CAN_SET_DISPLAY != 0
    }

    fun installationCode(serviceData: ByteArray?, advertisingName: String?): String? {
        if (serviceData == null) {
            return advertisingName?.let { legacyNameCode.find(it)?.groupValues?.get(1) }
                ?.uppercase(Locale.ROOT)
        }
        if (serviceData.size != 5 || serviceData[0].toInt() != VERSION) return null
        val code = String(serviceData, 1, 4, Charsets.US_ASCII)
        return code.takeIf(hexadecimalCode::matches)
    }

    fun encodeControl(control: Control): ByteArray = ByteBuffer.allocate(16)
        .order(ByteOrder.LITTLE_ENDIAN)
        .put(VERSION.toByte())
        .put(control.flags.toByte())
        .putShort(control.sequence.toShort())
        .putShort(control.steering.toShort())
        .putShort(control.pitch.toShort())
        .putShort(control.throttle.toShort())
        .putShort(control.brake.toShort())
        .putShort(control.buttons.toShort())
        .put(control.eventSequence.toByte())
        .put(control.event.wireValue.toByte())
        .array()

    fun encodeHostCommand(
        sequence: Int,
        opcode: HostCommandCode,
        parameter: Int = 0,
        reserved: UInt = 0u,
    ): ByteArray {
        require(sequence in 0..0xff && parameter in 0..0xff) { "Host command sequence and parameter must be unsigned bytes" }
        return ByteBuffer.allocate(HOST_COMMAND_BYTES)
            .order(ByteOrder.LITTLE_ENDIAN)
            .put(VERSION.toByte())
            .put(sequence.toByte())
            .put(opcode.wireValue.toByte())
            .put(parameter.toByte())
            .putInt(reserved.toInt())
            .array()
    }

    fun decodeHostState(packet: ByteArray): HostState? {
        if (packet.size != HOST_STATE_BYTES || packet[0].toInt() != VERSION) return null
        val phase = HostPhase.entries.firstOrNull { it.wireValue == packet[2].toInt() } ?: return null
        val mode = FlightMode.entries.firstOrNull { it.wireValue == packet[4].toInt() } ?: return null
        val ipdMm = packet[5].toInt() and 0xff
        val distortion = packet[6].toInt() and 0xff
        val vehicle = packet[9].toInt()
        val interaction = Interaction.entries.firstOrNull { it.wireValue == packet[10].toInt() } ?: return null
        if (ipdMm !in MIN_IPD_MM..MAX_IPD_MM || distortion !in 0..2 || vehicle !in 0..34) return null
        return HostState(
            sequence = packet[1].toInt() and 0xff,
            phase = phase,
            subject = packet[3].toInt() and 0xff,
            mode = mode,
            ipdMm = ipdMm,
            distortion = distortion,
            countdown = packet[7].toInt() and 0xff,
            flags = packet[8].toInt() and 0xff,
            vehicle = vehicle,
            interaction = interaction,
        )
    }
}
