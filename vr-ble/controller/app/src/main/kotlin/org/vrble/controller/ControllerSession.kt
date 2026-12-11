package org.vrble.controller

import org.vrble.protocol.WireProtocol

internal interface ControllerIo {
    fun startScan(): Boolean
    fun stopScan()
    fun connect(address: String): Boolean
    fun disconnect()
    fun discoverServices(): Boolean
    fun requestHighPriority()
    fun writeControl(packet: ByteArray): Boolean
    fun rememberedAddress(): String?
    fun remember(address: String?)
}

internal data class Headset(val address: String, val code: String, val rssi: Int)

internal enum class LinkStatus {
    STOPPED, SCANNING, CONNECTING, DISCOVERING, CONNECTED, SCAN_FAILED, CONNECTION_FAILED,
}

internal data class ControllerView(
    val status: LinkStatus,
    val selected: Headset?,
    val nearby: List<Headset>,
)

internal class ControllerSession(
    private val io: ControllerIo,
    private val viewChanged: (ControllerView) -> Unit,
) {
    private companion object {
        const val WRITE_TIMEOUT_MS = 80L
        const val HEARTBEAT_INTERVAL_MS = 80L
        const val EVENT_INTERVAL_MS = 16L
        const val EVENT_FRAME_COUNT = 6
    }

    private data class PendingEvent(
        val sequence: Int,
        val event: WireProtocol.Event,
        var frames: Int = EVENT_FRAME_COUNT,
    )

    private data class PendingWrite(val startedMs: Long, val event: PendingEvent?)

    private var status = LinkStatus.STOPPED
    private var selected: Headset? = null
    private var autoConnect = false
    private val devices = mutableMapOf<String, Headset>()
    private val events = ArrayDeque<PendingEvent>()
    private var pending: PendingWrite? = null
    private var packetSequence = 0
    private var eventSequence = 0
    private var sendAfterMs = 0L
    private var lastView: ControllerView? = null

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
        if (status != LinkStatus.SCANNING) return
        val code = WireProtocol.installationCode(serviceData, name) ?: return
        devices[address] = Headset(address, code, rssi)
        if (autoConnect && address == io.rememberedAddress()) {
            chooseDevice(address)
        } else {
            publish()
        }
    }

    fun chooseDevice(address: String) {
        if (status != LinkStatus.SCANNING) return
        val device = devices[address] ?: return
        selected = device
        status = LinkStatus.CONNECTING
        io.stopScan()
        publish()
        if (!io.connect(address)) failConnection()
    }

    fun onScanFailed() {
        if (status != LinkStatus.SCANNING) return
        status = LinkStatus.SCAN_FAILED
        io.stopScan()
        publish()
    }

    fun onConnected() {
        if (status != LinkStatus.CONNECTING) return
        status = LinkStatus.DISCOVERING
        publish()
        if (!io.discoverServices()) failConnection()
    }

    fun onServicesDiscovered(usable: Boolean) {
        if (status != LinkStatus.DISCOVERING) return
        if (!usable) {
            failConnection()
            return
        }
        io.requestHighPriority()
        io.remember(checkNotNull(selected).address)
        status = LinkStatus.CONNECTED
        publish()
    }

    fun onDisconnected() {
        when (status) {
            LinkStatus.CONNECTED -> scan(reconnect = true)
            LinkStatus.CONNECTING, LinkStatus.DISCOVERING -> failConnection()
            else -> Unit
        }
    }

    fun press(event: WireProtocol.Event) {
        if (status != LinkStatus.CONNECTED) return
        eventSequence = (eventSequence + 1) and 0xff
        events.addLast(PendingEvent(eventSequence, event))
        sendAfterMs = 0
    }

    fun tick(nowMs: Long) {
        if (status != LinkStatus.CONNECTED) return
        val writing = pending
        if (writing != null) {
            if (nowMs - writing.startedMs >= WRITE_TIMEOUT_MS) scan(reconnect = true)
            return
        }
        if (nowMs < sendAfterMs) return
        val event = events.firstOrNull()
        val packet = WireProtocol.encodeControl(
            WireProtocol.Control(
                sequence = packetSequence,
                eventSequence = event?.sequence ?: eventSequence,
                event = event?.event ?: WireProtocol.Event.NONE,
            ),
        )
        pending = PendingWrite(nowMs, event)
        if (io.writeControl(packet)) {
            packetSequence = (packetSequence + 1) and 0xffff
        } else {
            pending = null
        }
        sendAfterMs = nowMs + if (event == null) HEARTBEAT_INTERVAL_MS else EVENT_INTERVAL_MS
    }

    fun onControlWritten(success: Boolean) {
        val writing = pending ?: return
        pending = null
        val event = writing.event ?: return
        if (!success) return
        event.frames -= 1
        if (event.frames == 0) events.removeFirst()
    }

    private fun scan(reconnect: Boolean) {
        status = LinkStatus.SCANNING
        release()
        autoConnect = reconnect
        publish()
        if (!io.startScan()) onScanFailed()
    }

    private fun failConnection() {
        status = LinkStatus.CONNECTION_FAILED
        release()
        publish()
    }

    private fun release() {
        io.stopScan()
        io.disconnect()
        selected = null
        devices.clear()
        events.clear()
        pending = null
        packetSequence = 0
        eventSequence = 0
        sendAfterMs = 0
    }

    private fun publish() {
        val view = ControllerView(
            status,
            selected,
            devices.values.sortedWith(compareByDescending<Headset> { it.rssi }.thenBy { it.code }),
        )
        if (view != lastView) {
            lastView = view
            viewChanged(view)
        }
    }
}
