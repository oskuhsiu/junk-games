package org.vrble.controller

import org.vrble.protocol.WireProtocol

internal interface ControllerIo {
    fun startScan(): Boolean
    fun stopScan()
    fun connect(address: String): Boolean
    fun disconnect()
    fun discoverServices(): Boolean
    fun requestHighPriority()
    fun subscribeHostState(): Boolean
    fun readHostState(): Boolean
    fun writeHostCommand(packet: ByteArray): Boolean
    fun writeControl(packet: ByteArray): Boolean
    fun startTilt(source: TiltSource, onSample: (FloatArray, Int, Long) -> Unit): Boolean
    fun stopTilt()
    fun rememberedHeadset(): RememberedHeadset?
    fun remember(headset: RememberedHeadset?)
}

internal enum class TiltSource {
    GAME_ROTATION_VECTOR, GRAVITY, ACCELEROMETER,
}

internal data class Headset(val address: String, val code: String, val rssi: Int)

internal data class RememberedHeadset(val address: String, val code: String)

internal enum class LinkStatus {
    STOPPED, SCANNING, CONNECTING, DISCOVERING, CONNECTED, SCAN_FAILED, CONNECTION_FAILED,
}

internal enum class ControllerMode { PURE, PARENT }

internal data class ControllerView(
    val status: LinkStatus,
    val selected: Headset?,
    val nearby: List<Headset>,
    val mode: ControllerMode = ControllerMode.PURE,
    val parentAvailable: Boolean = false,
    val hostState: WireProtocol.HostState? = null,
    val controlIntervalMs: Long? = null,
)

internal class ControllerSession(
    private val io: ControllerIo,
    private val clockMs: () -> Long,
    private val tiltChanged: (TiltInput?) -> Unit = {},
    private val viewChanged: (ControllerView) -> Unit,
) {
    private companion object {
        const val WRITE_TIMEOUT_MS = 80L
        const val HEARTBEAT_INTERVAL_MS = 80L
        const val EVENT_INTERVAL_MS = 16L
        const val EVENT_FRAME_COUNT = 6
        const val TILT_TICKS_PER_MS = 60L
        const val TILT_INTERVAL_TICKS = 1_000L
        const val RECONNECT_DISCOVERY_MS = 400L
        const val RECONNECT_BACKOFF_MS = 7_000L
        const val SCAN_OBSERVATION_TTL_MS = 3_000L
    }

    private data class PendingEvent(
        val sequence: Int,
        val event: WireProtocol.Event,
        var frames: Int = EVENT_FRAME_COUNT,
    )

    private enum class Operation { SUBSCRIBE, READ_STATE, COMMAND, CONTROL }

    private data class PendingOperation(
        val operation: Operation,
        val startedMs: Long,
        val event: PendingEvent? = null,
    )

    private data class Observation(val device: Headset, val seenMs: Long)

    private data class ReconnectCandidate(val address: String, val readyAtMs: Long)

    private var status = LinkStatus.STOPPED
    private var selected: Headset? = null
    private var reconnectTarget: RememberedHeadset? = null
    private var reconnectCandidate: ReconnectCandidate? = null
    private var scanRestartAtMs: Long? = null
    private var automaticAttempt = false
    private val devices = mutableMapOf<String, Observation>()
    private val events = ArrayDeque<PendingEvent>()
    private val commands = ArrayDeque<ByteArray>()
    private var pending: PendingOperation? = null
    private var failureBeganMs: Long? = null
    private var packetSequence = 0
    private var eventSequence = 0
    private var commandSequence = 0
    private var sendAfterMs = 0L
    private var mode = ControllerMode.PURE
    private var parentSupported = false
    private var parentSetup: Operation? = null
    private val parentAvailable get() = parentSupported && parentSetup == null
    private var hostState: WireProtocol.HostState? = null
    private var lastControlWrittenMs: Long? = null
    private var controlIntervalMs: Long? = null
    private val motion = ControllerTilt()
    private var tiltRegistration: Any? = null
    private var tilt: TiltInput? = null
    private var tiltSendAfterTicks = 0L
    private var lastView: ControllerView? = null

    var invertPitch: Boolean
        get() = motion.invertPitch
        set(value) { motion.invertPitch = value }

    fun start() {
        if (status == LinkStatus.STOPPED) scan(reconnect = true)
    }

    fun stop() {
        if (status == LinkStatus.STOPPED) return
        status = LinkStatus.STOPPED
        release()
        publish()
    }

    fun retry() = scan(reconnect = true)

    fun changeDevice() {
        io.remember(null)
        scan(reconnect = false)
    }

    fun onAdvertisement(address: String, rssi: Int, serviceData: ByteArray?, name: String?) {
        if (status != LinkStatus.SCANNING || scanRestartAtMs != null) return
        val code = WireProtocol.installationCode(serviceData, name) ?: return
        val device = Headset(address, code, rssi)
        devices[address] = Observation(device, clockMs())
        val target = reconnectTarget
        if (target?.address == address && target.code == code) {
            connect(device, automatic = true)
        } else {
            publish()
        }
    }

    fun chooseDevice(address: String) {
        if (status != LinkStatus.SCANNING) return
        val observation = devices[address] ?: return
        if (clockMs() - observation.seenMs >= SCAN_OBSERVATION_TTL_MS) {
            devices.remove(address)
            publish()
            return
        }
        connect(observation.device, automatic = false)
    }

    private fun connect(device: Headset, automatic: Boolean) {
        selected = device
        automaticAttempt = automatic
        status = LinkStatus.CONNECTING
        io.stopScan()
        publish()
        if (!io.connect(device.address)) connectionInterrupted()
    }

    fun onScanFailed() {
        if (status != LinkStatus.SCANNING || scanRestartAtMs != null) return
        status = LinkStatus.SCAN_FAILED
        io.stopScan()
        publish()
    }

    fun onConnected() {
        if (status != LinkStatus.CONNECTING) return
        status = LinkStatus.DISCOVERING
        publish()
        if (!io.discoverServices()) connectionInterrupted()
    }

    fun onServicesDiscovered(usable: Boolean, parentSupported: Boolean = false) {
        if (status != LinkStatus.DISCOVERING) return
        if (!usable) {
            failConnection()
            return
        }
        io.requestHighPriority()
        val device = checkNotNull(selected)
        io.remember(RememberedHeadset(device.address, device.code))
        this.parentSupported = parentSupported
        parentSetup = if (parentSupported) Operation.SUBSCRIBE else null
        if (!parentSupported) mode = ControllerMode.PURE
        status = LinkStatus.CONNECTED
        publish()
    }

    fun onDisconnected() {
        when (status) {
            LinkStatus.CONNECTED -> scan(reconnect = true)
            LinkStatus.CONNECTING, LinkStatus.DISCOVERING -> connectionInterrupted()
            else -> Unit
        }
    }

    fun press(event: WireProtocol.Event) {
        if (status != LinkStatus.CONNECTED || mode != ControllerMode.PURE) return
        eventSequence = (eventSequence + 1) and 0xff
        events.addLast(PendingEvent(eventSequence, event))
        if (tilt == null) sendAfterMs = 0
    }

    fun setMode(mode: ControllerMode) {
        if (this.mode == mode || (mode == ControllerMode.PARENT && !parentAvailable)) return
        this.mode = mode
        if (mode == ControllerMode.PARENT) {
            stopMotion()
            sendAfterMs = 0
        }
        publish()
    }

    fun sendCommand(opcode: WireProtocol.HostCommandCode, parameter: Int = 0) {
        if (opcode == WireProtocol.HostCommandCode.RETURN_TO_SELECTION) return
        queueCommand(opcode, parameter)
    }

    fun returnToSelection() = queueCommand(WireProtocol.HostCommandCode.RETURN_TO_SELECTION, 0)

    private fun queueCommand(opcode: WireProtocol.HostCommandCode, parameter: Int) {
        if (status != LinkStatus.CONNECTED || !parentAvailable || mode != ControllerMode.PARENT) return
        commands.addLast(WireProtocol.encodeHostCommand(commandSequence, opcode, parameter))
        commandSequence = (commandSequence + 1) and 0xff
    }

    fun startMotion(): Boolean {
        if (status != LinkStatus.CONNECTED || mode != ControllerMode.PURE) return false
        if (tiltRegistration != null) return true
        for (source in TiltSource.entries) {
            val registration = Any()
            val started = io.startTilt(source) { values, rotationDegrees, timestampNanos ->
                if (tiltRegistration === registration) {
                    val input = when (source) {
                        TiltSource.GAME_ROTATION_VECTOR -> motion.rotationVector(
                            values[1], values[2], values[3], values[0], rotationDegrees, timestampNanos,
                        )
                        TiltSource.GRAVITY, TiltSource.ACCELEROMETER -> motion.gravity(
                            values[0], values[1], values[2], rotationDegrees, timestampNanos,
                            accelerometer = source == TiltSource.ACCELEROMETER,
                        )
                    }
                    updateTilt(input)
                }
            }
            if (started) {
                tiltRegistration = registration
                return true
            }
        }
        return false
    }

    fun stopMotion() {
        if (tiltRegistration != null) {
            tiltRegistration = null
            io.stopTilt()
        }
        motion.reset()
        updateTilt(null)
    }

    fun zeroTilt() {
        if (tilt == null) return
        motion.zero()
        updateTilt(TiltInput(0, 0))
    }

    fun updateTilt(input: TiltInput?) {
        if (input == tilt || (input != null && (status != LinkStatus.CONNECTED || mode != ControllerMode.PURE))) return
        if ((input == null) != (tilt == null)) {
            sendAfterMs = 0
            tiltSendAfterTicks = 0
        }
        tilt = input
        tiltChanged(input)
    }

    fun tick(): Long? {
        val nowMs = clockMs()
        if (status == LinkStatus.SCANNING) {
            val restartAt = scanRestartAtMs
            if (restartAt != null) {
                if (nowMs >= restartAt) beginScan()
                return null
            }
            if (devices.values.removeAll { nowMs - it.seenMs >= SCAN_OBSERVATION_TTL_MS }) publish()
            reconnectNewAddress(nowMs)
            return null
        }
        if (status != LinkStatus.CONNECTED) return null
        val failedAt = failureBeganMs
        val writing = pending
        if ((failedAt != null && nowMs - failedAt >= WRITE_TIMEOUT_MS) ||
            (writing != null && nowMs - writing.startedMs >= WRITE_TIMEOUT_MS)
        ) {
            scan(reconnect = true)
            return null
        }
        val input = tilt
        val nowTicks = nowMs * TILT_TICKS_PER_MS
        val tiltDue = input != null && nowTicks >= tiltSendAfterTicks
        if (tiltDue) {
            val deadline = if (tiltSendAfterTicks == 0L) nowTicks else tiltSendAfterTicks
            val skippedFrames = (nowTicks - deadline + TILT_INTERVAL_TICKS / 2) / TILT_INTERVAL_TICKS
            tiltSendAfterTicks = deadline + (skippedFrames + 1) * TILT_INTERVAL_TICKS
        }
        val nextTickMs = if (input == null) null else {
            (tiltSendAfterTicks - nowTicks + TILT_TICKS_PER_MS - 1) / TILT_TICKS_PER_MS
        }
        if (writing != null) return nextTickMs
        val parentOperation = parentSetup ?: if (commands.isNotEmpty()) Operation.COMMAND else null
        if (parentOperation != null) {
            pending = PendingOperation(parentOperation, nowMs)
            val initiated = when (parentOperation) {
                Operation.SUBSCRIBE -> io.subscribeHostState()
                Operation.READ_STATE -> io.readHostState()
                Operation.COMMAND -> io.writeHostCommand(commands.first())
                Operation.CONTROL -> error("Control uses its own cadence")
            }
            if (!initiated) completeOperation(parentOperation, success = false)
            return nextTickMs
        }
        val readyToWrite = if (input == null) nowMs >= sendAfterMs else tiltDue
        if (!readyToWrite) return nextTickMs
        val event = events.firstOrNull()
        val packet = WireProtocol.encodeControl(
            WireProtocol.Control(
                sequence = packetSequence,
                flags = if (input == null) 0 else WireProtocol.FLIGHT_INPUT_ENABLED or WireProtocol.TILT_CALIBRATED,
                steering = input?.steering ?: 0,
                pitch = input?.pitch ?: 0,
                eventSequence = event?.sequence ?: eventSequence,
                event = event?.event ?: WireProtocol.Event.NONE,
            ),
        )
        pending = PendingOperation(Operation.CONTROL, nowMs, event)
        if (input == null) {
            sendAfterMs = nowMs + if (event == null) HEARTBEAT_INTERVAL_MS else EVENT_INTERVAL_MS
        }
        if (io.writeControl(packet)) {
            packetSequence = (packetSequence + 1) and 0xffff
        } else {
            completeOperation(Operation.CONTROL, success = false)
        }
        return nextTickMs
    }

    fun onControlWritten(success: Boolean) {
        completeOperation(Operation.CONTROL, success)
    }

    fun onHostStateSubscribed(success: Boolean) {
        completeOperation(Operation.SUBSCRIBE, success)
    }

    fun onHostStateRead(success: Boolean, packet: ByteArray?) {
        if (pending?.operation != Operation.READ_STATE) return
        completeOperation(Operation.READ_STATE, success)
        if (!success) return
        if (packet != null) onHostStateChanged(packet)
        publish()
    }

    fun onHostCommandWritten(success: Boolean) {
        completeOperation(Operation.COMMAND, success)
    }

    fun onHostStateChanged(packet: ByteArray) {
        if (!parentSupported) return
        val state = WireProtocol.decodeHostState(packet) ?: return
        val previous = hostState
        if (previous != null && ((state.sequence - previous.sequence) and 0xff) !in 1..127) return
        hostState = state
        publish()
    }

    private fun completeOperation(operation: Operation, success: Boolean) {
        val writing = pending ?: return
        if (writing.operation != operation) return
        pending = null
        if (!success) {
            recordWriteFailure(writing.startedMs)
            return
        }
        failureBeganMs = null
        when (operation) {
            Operation.SUBSCRIBE -> parentSetup = Operation.READ_STATE
            Operation.READ_STATE -> parentSetup = null
            Operation.COMMAND -> commands.removeFirst()
            Operation.CONTROL -> {
                val writtenAt = clockMs()
                controlIntervalMs = lastControlWrittenMs?.let { writtenAt - it }
                lastControlWrittenMs = writtenAt
                val event = writing.event
                if (event != null) {
                    event.frames -= 1
                    if (event.frames == 0) events.removeFirst()
                }
                if (mode == ControllerMode.PARENT) publish()
            }
        }
    }

    private fun scan(reconnect: Boolean, delayMs: Long = 0) {
        status = LinkStatus.SCANNING
        release()
        reconnectTarget = if (reconnect) io.rememberedHeadset() else null
        scanRestartAtMs = if (delayMs > 0) clockMs() + delayMs else null
        publish()
        if (scanRestartAtMs == null) beginScan()
    }

    private fun beginScan() {
        scanRestartAtMs = null
        if (!io.startScan()) onScanFailed()
    }

    private fun reconnectNewAddress(nowMs: Long) {
        val target = reconnectTarget ?: return
        val candidate = devices.values.singleOrNull { it.device.code == target.code }?.device
        if (candidate == null) {
            reconnectCandidate = null
            return
        }
        val reconnect = reconnectCandidate
        if (reconnect?.address != candidate.address) {
            reconnectCandidate = ReconnectCandidate(candidate.address, nowMs + RECONNECT_DISCOVERY_MS)
        } else if (nowMs >= reconnect.readyAtMs) {
            connect(candidate, automatic = true)
        }
    }

    private fun connectionInterrupted() {
        if (automaticAttempt) scan(reconnect = true, delayMs = RECONNECT_BACKOFF_MS)
        else failConnection()
    }

    private fun recordWriteFailure(startedMs: Long) {
        failureBeganMs = failureBeganMs ?: startedMs
        sendAfterMs = minOf(sendAfterMs, startedMs + EVENT_INTERVAL_MS)
    }

    private fun failConnection() {
        status = LinkStatus.CONNECTION_FAILED
        release()
        publish()
    }

    private fun release() {
        stopMotion()
        io.stopScan()
        io.disconnect()
        selected = null
        devices.clear()
        events.clear()
        commands.clear()
        pending = null
        failureBeganMs = null
        reconnectTarget = null
        reconnectCandidate = null
        scanRestartAtMs = null
        automaticAttempt = false
        packetSequence = 0
        eventSequence = 0
        commandSequence = 0
        sendAfterMs = 0
        parentSupported = false
        parentSetup = null
        hostState = null
        lastControlWrittenMs = null
        controlIntervalMs = null
    }

    private fun publish() {
        val view = ControllerView(
            status,
            selected,
            devices.values.map { it.device }.sortedWith(compareByDescending<Headset> { it.rssi }.thenBy { it.code }),
            mode,
            parentAvailable,
            hostState,
            controlIntervalMs,
        )
        if (view != lastView) {
            lastView = view
            viewChanged(view)
        }
    }
}
