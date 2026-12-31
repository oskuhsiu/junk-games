package org.vrble.controller

import kotlin.math.abs
import org.vrble.protocol.WireProtocol
import org.vrble.protocol.WireProtocol.Event
import org.vrble.protocol.WireProtocol.HostCommandCode
import org.vrble.protocol.WireProtocol.HostPhase
import org.vrble.protocol.WireProtocol.Interaction

internal enum class PadMode(val steering: Boolean = false) {
    LOCKED, CHOOSE_DRIVE, CHOOSE_FLIGHT, READY, TOOL, DRIVE(true), FLIGHT(true), FLYABLE(true);

    companion object {
        fun from(state: WireProtocol.HostState) = when (state.phase) {
            HostPhase.SELECTION -> if (state.subject == WireProtocol.CAR) CHOOSE_DRIVE else CHOOSE_FLIGHT
            HostPhase.FLIGHT -> when (state.interaction) {
                Interaction.NORMAL -> if (state.subject == WireProtocol.CAR) DRIVE else FLIGHT
                Interaction.FLYABLE -> FLYABLE
                Interaction.READY -> READY
                Interaction.TOOL -> TOOL
                Interaction.BUSY -> LOCKED
            }
            HostPhase.GARAGE, HostPhase.COUNTDOWN, HostPhase.PAUSE -> LOCKED
        }
    }
}

internal enum class Gear(val fiveSpeedNumber: Int, val button: Int = 0, val throttle: Int = 32_767) {
    GO(1), SECOND(2, WireProtocol.BUTTON_SECOND), FAST(3, WireProtocol.BUTTON_FAST),
    FOURTH(4, WireProtocol.BUTTON_FOURTH), MAX(5, WireProtocol.BUTTON_MAX), REVERSE(-1, throttle = -32_768),
}

internal class ControllerPads(
    private val fiveGears: () -> Boolean,
    private val command: (HostCommandCode, Int) -> Unit,
    private val event: (Event) -> Unit,
) {
    private companion object {
        const val CHORD_MS = 200L
        const val TOOL_HOLD_MS = 225L
        const val PEDAL_TRAVEL_DP = 128f
    }

    private class Contact(val side: Pedal, val startMs: Long, var startX: Float, var startY: Float) {
        var direction = 1f
        var tapped = true
        var swipe: Int? = null
        var gear = Gear.GO
    }

    private val contacts = mutableMapOf<Int, Contact>()
    private val right get() = contacts.values.firstOrNull { it.side == Pedal.ACCELERATE }
    private var gestureStart = 0L
    private var calibrationStart: Long? = null
    var mode = PadMode.LOCKED
    var calibrationStep = 0
        private set
    val calibrating get() = calibrationStart != null
    val gear get() = right?.gear ?: Gear.GO
    val active get() = contacts.isNotEmpty() && (mode.steering || mode == PadMode.TOOL)

    fun isHeld(side: Pedal) = contacts.values.any { it.side == side }

    fun flip(widthDp: Float, heightDp: Float) {
        for (touch in contacts.values) {
            touch.startX = widthDp - touch.startX
            touch.startY = heightDp - touch.startY
            touch.direction = -touch.direction
        }
    }

    fun cancel() {
        contacts.clear()
        calibrationStart = null
        calibrationStep = 0
    }

    fun touch(id: Int, side: Pedal?, others: Set<Int>, x: Float, y: Float, now: Long) {
        if (mode == PadMode.LOCKED) return
        val lifted = if (side == null) contacts[id] else null
        if (lifted != null) move(id, x, y)
        contacts.keys.retainAll(others)
        if (others.isNotEmpty() && contacts.isEmpty()) {
            cancel()
            return
        }
        if (calibrating) {
            updateCalibration(now)
            if (contacts.isEmpty()) cancel()
            else if (!isHeld(Pedal.BRAKE) || !isHeld(Pedal.ACCELERATE)) calibrationStep = 0
            return
        }
        if (side == null) {
            if (lifted != null && others.isEmpty()) release(lifted, now - lifted.startMs)
            return
        }
        if (contacts.isNotEmpty() && !mode.steering && mode != PadMode.TOOL) {
            cancel()
            return
        }
        if (contacts.isEmpty()) {
            gestureStart = now
        } else if (!isHeld(side)) {
            if (mode.steering && now - gestureStart <= CHORD_MS) {
                calibrationStart = now
                calibrationStep = 1
            } else if (mode == PadMode.FLYABLE) {
                event(side.eventWhenPressedSecond)
            }
        }
        contacts[id] = Contact(side, now, x, y)
    }

    fun move(id: Int, x: Float, y: Float) {
        val touch = contacts[id] ?: return
        val dx = (x - touch.startX) * touch.direction
        val dy = (touch.startY - y) * touch.direction
        if (abs(dx) > 16f || abs(dy) > 16f) touch.tapped = false
        if (touch.swipe == null && abs(dx) >= 48f && abs(dx) > abs(dy)) touch.swipe = if (dx > 0) 1 else 0
        if (touch.side == Pedal.ACCELERATE && (mode == PadMode.DRIVE || mode == PadMode.FLYABLE)) {
            val travel = dy / PEDAL_TRAVEL_DP
            touch.gear = when {
                travel <= -0.25f -> Gear.REVERSE
                travel < 0.25f -> Gear.GO
                !fiveGears() -> if (travel < 0.65f) Gear.FAST else Gear.MAX
                travel < 0.45f -> Gear.SECOND
                travel < 0.65f -> Gear.FAST
                travel < 0.85f -> Gear.FOURTH
                else -> Gear.MAX
            }
        }
    }

    private fun release(touch: Contact, heldMs: Long) {
        val drive = touch.side == Pedal.BRAKE
        when (mode) {
            PadMode.CHOOSE_DRIVE, PadMode.CHOOSE_FLIGHT -> {
                val swipe = touch.swipe
                when {
                    swipe != null -> command(HostCommandCode.CYCLE_CHOICE, swipe)
                    !touch.tapped -> return
                    drive == (mode == PadMode.CHOOSE_DRIVE) -> command(HostCommandCode.START, 0)
                    else -> command(HostCommandCode.SET_SUBJECT, if (drive) WireProtocol.CAR else 0)
                }
            }
            PadMode.READY -> if (touch.tapped) command(if (drive) HostCommandCode.CANCEL_WORK else HostCommandCode.OPERATE, 0)
            PadMode.TOOL -> if (!drive && touch.tapped && heldMs < TOOL_HOLD_MS) command(HostCommandCode.OPERATE, 0)
            else -> Unit
        }
    }

    fun updateCalibration(now: Long) {
        val start = calibrationStart ?: return
        if (calibrationStep !in 1..10) return
        calibrationStep = (1 + (now - start) / 500).coerceAtMost(11).toInt()
        if (calibrationStep == 11) event(Event.CALIBRATE)
    }

    fun buttons(now: Long): Int {
        if (!active || calibrating) return 0
        val rightTouch = right
        val accelerate = rightTouch != null && (mode != PadMode.TOOL || now - rightTouch.startMs >= TOOL_HOLD_MS)
        val brake = isHeld(Pedal.BRAKE)
        var mask = if (brake) WireProtocol.BUTTON_BRAKE else 0
        if (accelerate) {
            mask = mask or WireProtocol.BUTTON_ACCELERATE
            if (!brake) mask = mask or gear.button
        }
        return mask
    }
}
