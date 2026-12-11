package org.vrble.protocol

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import java.util.UUID

object WireProtocol {
    const val VERSION = 1
    const val FLIGHT_INPUT_ENABLED = 1
    const val TILT_CALIBRATED = 2
    const val HOST_COMMAND_BYTES = 8
    const val HOST_STATE_BYTES = 12
    val serviceUuid: UUID = UUID.fromString("77746663-0001-4b54-9a42-5652424c4500")
    val controlUuid: UUID = UUID.fromString("77746663-0002-4b54-9a42-5652424c4500")
    val hostCommandUuid: UUID = UUID.fromString("77746663-0003-4b54-9a42-5652424c4500")
    val hostStateUuid: UUID = UUID.fromString("77746663-0004-4b54-9a42-5652424c4500")

    private val hexadecimalCode = Regex("[0-9A-F]{4}")
    private val legacyNameCode = Regex("(?:^|-)([0-9A-Fa-f]{4})$")

    enum class Event(val wireValue: Int) {
        NONE(0), CENTER(1), TOGGLE_PAUSE(2), RESERVED_HORN(3),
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
}
