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
        const val CONTROL_TIMEOUT_MS = 80L
        const val RESPONSE_TIMEOUT_MS = 1_000L
        const val HEARTBEAT_INTERVAL_MS = 80L
        const val PARENT_HEARTBEAT_INTERVAL_MS = 64L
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

    private data class QueuedCommand(
        val opcode: WireProtocol.HostCommandCode,
        var parameter: Int,
        var firstAttemptMs: Long? = null,
    )

    private enum class Operation(val timeoutMs: Long) {
        SUBSCRIBE(RESPONSE_TIMEOUT_MS), READ_STATE(RESPONSE_TIMEOUT_MS), COMMAND(RESPONSE_TIMEOUT_MS), CONTROL(CONTROL_TIMEOUT_MS),
    }

    private data class PendingOperation(
        val operation: Operation,
        val startedMs: Long,
        val event: PendingEvent? = null,
        val transitionNeutral: Boolean = false,
        val preparesParentCommand: Boolean = false,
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
    private val commands = ArrayDeque<QueuedCommand>()
    private var pending: PendingOperation? = null
    private var controlFailureBeganMs: Long? = null
    private var packetSequence = 0
    private var eventSequence = 0
    private var commandSequence = 0
    private var sendAfterMs = 0L
    private var mode = ControllerMode.PURE
    private var transitionNeutralRequired = false
    private var parentCommandReady = false
    private var parentSupported = false
    private var parentSetup: Operation? = null
    private var parentSetupTimedOutFor: String? = null
    private val parentAvailable get() = parentSupported && parentSetup == null && hostState != null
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
        if (status != LinkStatus.STOPPED) return
        parentSetupTimedOutFor = null
        scan(reconnect = true)
    }

    fun stop() {
        if (status == LinkStatus.STOPPED) return
        status = LinkStatus.STOPPED
        release()
        publish()
    }

    fun retry() {
        parentSetupTimedOutFor = null
        scan(reconnect = true)
    }

    fun changeDevice() {
        parentSetupTimedOutFor = null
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
        if (!automatic) parentSetupTimedOutFor = null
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
        if (status != LinkStatus.DISCOVERING || parentSetup != null) return
        if (!usable) {
            failConnection()
            return
        }
        io.requestHighPriority()
        val device = checkNotNull(selected)
        io.remember(RememberedHeadset(device.address, device.code))
        val skipParentSetup = parentSetupTimedOutFor == device.code
        if (skipParentSetup) parentSetupTimedOutFor = null
        this.parentSupported = parentSupported && !skipParentSetup
        if (this.parentSupported) {
            parentSetup = Operation.SUBSCRIBE
        } else {
            finishParentSetup()
        }
    }

    fun onDisconnected() {
        when (status) {
            LinkStatus.CONNECTED -> scan(reconnect = true)
            LinkStatus.CONNECTING, LinkStatus.DISCOVERING -> {
                if (parentSetup != null) scan(reconnect = true) else connectionInterrupted()
            }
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
            events.clear()
            transitionNeutralRequired = true
            parentCommandReady = false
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
        val tail = commands.lastOrNull()
        if (opcode == WireProtocol.HostCommandCode.SET_IPD && tail?.opcode == opcode && tail.firstAttemptMs == null) {
            tail.parameter = parameter
        } else {
            commands.addLast(QueuedCommand(opcode, parameter))
        }
    }

    fun startMotion(): Boolean {
        if (status != LinkStatus.CONNECTED || mode != ControllerMode.PURE) return false
        if (tiltRegistration != null) return true
        for (source in TiltSource.entries) {
            val registration = Any()
            var firstSample = true
            val started = io.startTilt(source) { values, rotationDegrees, timestampNanos ->
                if (tiltRegistration === registration) {
                    val input = when (source) {
                        TiltSource.GAME_ROTATION_VECTOR -> {
                            val startupIdentity = firstSample && values[0] == 1f &&
                                values[1] == 0f && values[2] == 0f && values[3] == 0f
                            if (startupIdentity) null else motion.rotationVector(
                                values[1], values[2], values[3], values[0], rotationDegrees, timestampNanos,
                            )
                        }
                        TiltSource.GRAVITY, TiltSource.ACCELEROMETER -> motion.gravity(
                            values[0], values[1], values[2], rotationDegrees, timestampNanos,
                            accelerometer = source == TiltSource.ACCELEROMETER,
                        )
                    }
                    firstSample = false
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
        if (status != LinkStatus.CONNECTED && parentSetup == null) return null
        val writing = pending
        val controlFailure = controlFailureBeganMs
        val commandAttempt = commands.firstOrNull()?.firstAttemptMs
        if (writing != null && nowMs - writing.startedMs >= writing.operation.timeoutMs) {
            if (writing.operation == Operation.SUBSCRIBE || writing.operation == Operation.READ_STATE) {
                parentSetupTimedOutFor = checkNotNull(selected).code
                mode = ControllerMode.PURE
            }
            scan(reconnect = true)
            return null
        }
        if ((controlFailure != null && nowMs - controlFailure >= CONTROL_TIMEOUT_MS) ||
            (commandAttempt != null && nowMs - commandAttempt >= RESPONSE_TIMEOUT_MS)) {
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
        val transitionNeutral = transitionNeutralRequired
        val preparesParentCommand = mode == ControllerMode.PARENT && commands.isNotEmpty() && !parentCommandReady
        val commandDue = !transitionNeutral && !preparesParentCommand && commands.isNotEmpty()
        val parentOperation = parentSetup ?: if (commandDue) Operation.COMMAND else null
        if (parentOperation != null) {
            pending = PendingOperation(parentOperation, nowMs)
            val initiated = when (parentOperation) {
                Operation.SUBSCRIBE -> io.subscribeHostState()
                Operation.READ_STATE -> io.readHostState()
                Operation.COMMAND -> {
                    parentCommandReady = false
                    val command = commands.first()
                    if (command.firstAttemptMs == null) command.firstAttemptMs = nowMs
                    io.writeHostCommand(WireProtocol.encodeHostCommand(commandSequence, command.opcode, command.parameter))
                }
                Operation.CONTROL -> error("Control uses its own cadence")
            }
            if (!initiated) completeOperation(parentOperation, success = false)
            return nextTickMs
        }
        val readyToWrite = transitionNeutral || preparesParentCommand || if (input == null) nowMs >= sendAfterMs else tiltDue
        if (!readyToWrite) return nextTickMs
        val neutral = transitionNeutral || mode == ControllerMode.PARENT
        val control = if (neutral) null else input
        val event = if (neutral) null else events.firstOrNull()
        val packet = WireProtocol.encodeControl(
            WireProtocol.Control(
                sequence = packetSequence,
                flags = if (control == null) 0 else WireProtocol.FLIGHT_INPUT_ENABLED or WireProtocol.TILT_CALIBRATED,
                steering = control?.steering ?: 0,
                pitch = control?.pitch ?: 0,
                eventSequence = event?.sequence ?: eventSequence,
                event = event?.event ?: WireProtocol.Event.NONE,
            ),
        )
        pending = PendingOperation(Operation.CONTROL, nowMs, event, transitionNeutral, preparesParentCommand)
        if (input == null) {
            sendAfterMs = nowMs + when {
                mode == ControllerMode.PARENT -> PARENT_HEARTBEAT_INTERVAL_MS
                events.isNotEmpty() -> EVENT_INTERVAL_MS
                else -> HEARTBEAT_INTERVAL_MS
            }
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
        completeOperation(Operation.READ_STATE, success, packet)
    }

    fun onHostCommandWritten(success: Boolean) {
        completeOperation(Operation.COMMAND, success)
    }

    fun onHostStateChanged(packet: ByteArray) {
        receiveHostState(packet)
    }

    private fun receiveHostState(packet: ByteArray, publishChange: Boolean = true) {
        if (!parentSupported) return
        val state = WireProtocol.decodeHostState(packet) ?: return
        val previous = hostState
        if (previous != null && ((state.sequence - previous.sequence) and 0xff) !in 1..127) return
        hostState = state
        if (publishChange) publish()
    }

    private fun completeOperation(operation: Operation, success: Boolean, packet: ByteArray? = null) {
        val writing = pending ?: return
        if (writing.operation != operation) return
        pending = null
        when (operation) {
            Operation.SUBSCRIBE -> {
                if (success) {
                    parentSetup = Operation.READ_STATE
                } else {
                    parentSupported = false
                    hostState = null
                    finishParentSetup()
                }
            }
            Operation.READ_STATE -> {
                if (success && packet != null) receiveHostState(packet, publishChange = false)
                finishParentSetup()
            }
            Operation.COMMAND -> if (success) {
                commands.removeFirst()
                commandSequence = (commandSequence + 1) and 0xff
            }
            Operation.CONTROL -> {
                if (!success) {
                    controlFailureBeganMs = controlFailureBeganMs ?: writing.startedMs
                    sendAfterMs = minOf(sendAfterMs, writing.startedMs + EVENT_INTERVAL_MS)
                    return
                }
                controlFailureBeganMs = null
                if (writing.transitionNeutral) transitionNeutralRequired = false
                if (writing.preparesParentCommand) parentCommandReady = true
                val writtenAt = clockMs()
                controlIntervalMs = lastControlWrittenMs?.let { writtenAt - it }
                lastControlWrittenMs = writtenAt
                val event = writing.event
                if (event != null && events.firstOrNull() === event) {
                    event.frames -= 1
                    if (event.frames == 0) events.removeFirst()
                }
                if (mode == ControllerMode.PARENT) publish()
            }
        }
    }

    private fun finishParentSetup() {
        parentSetup = null
        if (!parentAvailable) mode = ControllerMode.PURE
        status = LinkStatus.CONNECTED
        publish()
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
        controlFailureBeganMs = null
        reconnectTarget = null
        reconnectCandidate = null
        scanRestartAtMs = null
        automaticAttempt = false
        packetSequence = 0
        eventSequence = 0
        commandSequence = 0
        sendAfterMs = 0
        transitionNeutralRequired = false
        parentCommandReady = false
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
