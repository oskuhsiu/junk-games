package org.wtfc.ble

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.BluetoothStatusCodes
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import android.os.SystemClock
import android.util.Log
import org.godotengine.godot.Dictionary
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import org.vrble.protocol.WireProtocol
import java.util.UUID
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

@SuppressLint("MissingPermission")
class WtfcBleHost(godot: Godot) : GodotPlugin(godot) {
    private companion object {
        const val TAG = "WtfcBleHost"
        const val PERMISSION_REQUEST = 7703
        const val CONTROL_BYTES = 16
        const val CODE_PREFIX = "WTFC-"
        const val NOTIFICATION_RETRY_MS = 100L
        val CLIENT_CONFIG_UUID: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
        val EMPTY_COMMAND = ByteArray(0)
    }

    private class Link(val session: Session, val device: BluetoothDevice) {
        val commands = ConcurrentLinkedQueue<ByteArray>()
        var notificationsEnabled = false
        var notificationInFlight = false
        var notificationPending = false
        var notificationRetryAvailable = false
        var notificationRetry: Runnable? = null
    }

    private data class Snapshot(
        val status: String,
        val connectionId: Long,
        val link: Link? = null,
        val packet: ByteArray? = null,
        val receivedAtNanos: Long = 0,
    )

    private val appContext = godot.context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val gattOpener = Executors.newSingleThreadExecutor { operation -> Thread(operation, "$TAG-GattOpen") }
    private val serviceUuid = ParcelUuid(WireProtocol.serviceUuid)
    private val requiredPermissions = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        arrayOf(Manifest.permission.BLUETOOTH_ADVERTISE, Manifest.permission.BLUETOOTH_CONNECT)
    } else {
        emptyArray()
    }
    private val snapshot = AtomicReference(Snapshot("idle", 0))
    private var hostState: ByteArray? = null
    private var lastPolled: Snapshot? = null
    private var desiredServiceData: ByteArray? = null
    private var permissionRequested = false
    private var resumed = false
    private var destroyed = false
    @Volatile private var session: Session? = null

    private val bluetoothStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == BluetoothAdapter.ACTION_STATE_CHANGED) refresh()
        }
    }

    override fun getPluginName(): String = TAG

    @UsedByGodot
    fun start(code: String) {
        main.post {
            if (destroyed) return@post
            val serviceData = byteArrayOf(WireProtocol.VERSION.toByte()) +
                code.removePrefix(CODE_PREFIX).toByteArray(Charsets.US_ASCII)
            if (!code.startsWith(CODE_PREFIX) || WireProtocol.installationCode(serviceData, null) == null) {
                leave("error")
                return@post
            }
            if (serviceData.contentEquals(desiredServiceData)) return@post
            if (desiredServiceData == null) {
                val filter = IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    appContext.registerReceiver(bluetoothStateReceiver, filter, Context.RECEIVER_EXPORTED)
                } else {
                    appContext.registerReceiver(bluetoothStateReceiver, filter)
                }
            }
            desiredServiceData = serviceData
            if (session != null) closeRadio("starting")
            refresh()
        }
    }

    @UsedByGodot
    fun stop() {
        main.post { leave() }
    }

    @UsedByGodot
    fun pollUpdate(): Dictionary {
        val current = snapshot.get()
        val update = Dictionary()
        if (current === lastPolled) return update

        lastPolled = current
        update["status"] = current.status
        update["connection_id"] = current.connectionId
        val packet = current.packet
        if (packet != null) {
            update["packet"] = packet
            update["age_ms"] = TimeUnit.NANOSECONDS.toMillis(SystemClock.elapsedRealtimeNanos() - current.receivedAtNanos)
        }
        return update
    }

    @UsedByGodot
    fun takeCommand(connectionId: Long): ByteArray {
        val current = snapshot.get()
        if (current.connectionId != connectionId) return EMPTY_COMMAND
        val link = current.link ?: return EMPTY_COMMAND
        val packet = link.commands.poll() ?: return EMPTY_COMMAND
        return if (snapshot.get().link === link) packet else EMPTY_COMMAND
    }

    @UsedByGodot
    fun publishState(packet: ByteArray) {
        require(packet.size == WireProtocol.HOST_STATE_BYTES)
        val state = packet.copyOf()
        main.post {
            if (destroyed) return@post
            hostState = state
            val link = snapshot.get().link ?: return@post
            if (!link.notificationsEnabled) return@post
            link.session.queueStateNotification(link)
        }
    }

    override fun onMainResume() {
        resumed = true
        refresh()
    }

    override fun onMainPause() {
        resumed = false
        closeRadio("idle")
    }

    override fun onMainDestroy() {
        destroyed = true
        resumed = false
        leave()
        gattOpener.shutdown()
    }

    override fun onMainRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (requestCode == PERMISSION_REQUEST) refresh()
    }

    private fun leave(status: String = "idle") {
        if (desiredServiceData != null) appContext.unregisterReceiver(bluetoothStateReceiver)
        desiredServiceData = null
        permissionRequested = false
        closeRadio(status)
    }

    private fun hasPermissions(): Boolean = requiredPermissions.all {
        appContext.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    private fun refresh() {
        val serviceData = desiredServiceData ?: return
        if (!resumed) return

        val manager = appContext.getSystemService(BluetoothManager::class.java)
        val adapter = manager?.adapter
        if (adapter == null || !appContext.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            closeRadio("unsupported")
            return
        }
        if (!hasPermissions()) {
            closeRadio("permission_required")
            val host = activity
            if (!permissionRequested && host != null) {
                permissionRequested = true
                callBluetooth { host.requestPermissions(requiredPermissions, PERMISSION_REQUEST) }
            }
            return
        }

        val checkedAdapter = callBluetooth {
            if (!adapter.isEnabled) {
                closeRadio("bluetooth_off")
                return
            }
            if (session != null) return
            val advertiser = adapter.bluetoothLeAdvertiser
            if (advertiser == null) {
                closeRadio(if (adapter.isEnabled) "unsupported" else "bluetooth_off")
                return
            }

            val opening = Session(advertiser, serviceData)
            session = opening
            publishStatus("starting")
            gattOpener.execute {
                if (session !== opening) return@execute
                var server: BluetoothGattServer? = null
                callBluetooth { server = manager.openGattServer(appContext, opening) }
                val openedServer = server
                if (!main.post { completeOpen(opening, adapter, openedServer) } && openedServer != null) {
                    callBluetooth { openedServer.close() }
                }
            }
        }
        if (!checkedAdapter) radioFailed()
    }

    private fun completeOpen(opening: Session, adapter: BluetoothAdapter, server: BluetoothGattServer?) {
        if (session !== opening) {
            if (server != null) callBluetooth { server.close() }
            return
        }
        opening.server = server
        val registered = callBluetooth {
            if (!hasPermissions()) {
                closeRadio("permission_required")
                return
            }
            if (!adapter.isEnabled) {
                closeRadio("bluetooth_off")
                return
            }
            if (server == null) {
                radioFailed()
                return
            }

            val control = BluetoothGattCharacteristic(
                WireProtocol.controlUuid,
                BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE,
                BluetoothGattCharacteristic.PERMISSION_WRITE,
            )
            val service = BluetoothGattService(WireProtocol.serviceUuid, BluetoothGattService.SERVICE_TYPE_PRIMARY)
            service.addCharacteristic(control)
            service.addCharacteristic(BluetoothGattCharacteristic(
                WireProtocol.hostCommandUuid,
                BluetoothGattCharacteristic.PROPERTY_WRITE,
                BluetoothGattCharacteristic.PERMISSION_WRITE,
            ))
            service.addCharacteristic(opening.stateCharacteristic)
            if (!server.addService(service)) radioFailed()
        }
        if (!registered) radioFailed()
    }

    private fun publishStatus(status: String) {
        val previous = snapshot.get()
        if (previous.status != status || previous.link != null) {
            snapshot.set(Snapshot(status, previous.connectionId))
        }
    }

    private fun closeRadio(status: String, disconnect: Boolean = true) {
        val previous = session
        val link = snapshot.get().link
        session = null
        publishStatus(status)
        if (link != null) {
            link.commands.clear()
            link.session.cancelNotificationRetry(link)
        }
        if (previous == null) return

        previous.stopAdvertising()
        val server = previous.server ?: return
        if (disconnect && link != null) callBluetooth { server.cancelConnection(link.device) }
        callBluetooth { server.close() }
    }

    private fun radioFailed(status: String = "error") {
        closeRadio(if (hasPermissions()) status else "permission_required")
    }

    private inline fun callBluetooth(operation: () -> Unit): Boolean {
        try {
            operation()
            return true
        } catch (failure: SecurityException) {
            Log.w(TAG, "Bluetooth permission unavailable", failure)
        } catch (failure: IllegalStateException) {
            Log.w(TAG, "Bluetooth operation failed", failure)
        }
        return false
    }

    private inner class Session(private val advertiser: BluetoothLeAdvertiser, private val serviceData: ByteArray) :
        BluetoothGattServerCallback() {
        @Volatile var server: BluetoothGattServer? = null
        val stateCharacteristic = BluetoothGattCharacteristic(
            WireProtocol.hostStateUuid,
            BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_NOTIFY,
            BluetoothGattCharacteristic.PERMISSION_READ,
        ).apply {
            addDescriptor(BluetoothGattDescriptor(
                CLIENT_CONFIG_UUID,
                BluetoothGattDescriptor.PERMISSION_READ or BluetoothGattDescriptor.PERMISSION_WRITE,
            ))
        }
        private var advertisingRequested = false

        private val advertisingCallback = object : AdvertiseCallback() {
            override fun onStartSuccess(settingsInEffect: AdvertiseSettings) {
                main.post {
                    if (session === this@Session && advertisingRequested) publishStatus("advertising")
                }
            }

            override fun onStartFailure(errorCode: Int) {
                main.post {
                    if (session !== this@Session || !advertisingRequested) return@post
                    advertisingRequested = false
                    Log.w(TAG, "Advertising failed with status $errorCode")
                    radioFailed(when (errorCode) {
                        ADVERTISE_FAILED_FEATURE_UNSUPPORTED -> "unsupported"
                        ADVERTISE_FAILED_TOO_MANY_ADVERTISERS -> "advertising_unavailable"
                        else -> "error"
                    })
                }
            }
        }

        override fun onServiceAdded(status: Int, service: BluetoothGattService) {
            main.post {
                if (session !== this || server == null || service.uuid != WireProtocol.serviceUuid) return@post
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    Log.w(TAG, "GATT service registration failed with status $status")
                    radioFailed()
                    return@post
                }

                val settings = AdvertiseSettings.Builder()
                    .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
                    .setConnectable(true)
                    .build()
                val primary = AdvertiseData.Builder().addServiceUuid(serviceUuid).build()
                val response = AdvertiseData.Builder().addServiceData(serviceUuid, serviceData).build()
                advertisingRequested = true
                if (!callBluetooth { advertiser.startAdvertising(settings, primary, response, advertisingCallback) }) {
                    radioFailed()
                }
            }
        }

        fun stopAdvertising(): Boolean {
            if (!advertisingRequested) return true
            advertisingRequested = false
            return callBluetooth { advertiser.stopAdvertising(advertisingCallback) }
        }

        override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
            main.post {
                if (session !== this) return@post
                val server = server ?: return@post
                val current = snapshot.get()
                if (status == BluetoothGatt.GATT_SUCCESS && newState == BluetoothProfile.STATE_CONNECTED) {
                    if (current.link?.device == device) return@post
                    if (current.link != null || !advertisingRequested) {
                        callBluetooth { server.cancelConnection(device) }
                        return@post
                    }
                    snapshot.set(Snapshot("connected", current.connectionId + 1, Link(this, device)))
                    if (!stopAdvertising()) radioFailed()
                } else if (current.link?.device == device &&
                    (status != BluetoothGatt.GATT_SUCCESS || newState == BluetoothProfile.STATE_DISCONNECTED)
                ) {
                    closeRadio("starting", disconnect = false)
                    refresh()
                }
            }
        }

        override fun onCharacteristicWriteRequest(
            device: BluetoothDevice,
            requestId: Int,
            characteristic: BluetoothGattCharacteristic,
            preparedWrite: Boolean,
            responseNeeded: Boolean,
            offset: Int,
            value: ByteArray,
        ) {
            val receivedAtNanos = SystemClock.elapsedRealtimeNanos()
            val isCommand = characteristic.uuid == WireProtocol.hostCommandUuid
            val packetBytes = if (isCommand) WireProtocol.HOST_COMMAND_BYTES else CONTROL_BYTES
            val status = when {
                !isCommand && characteristic.uuid != WireProtocol.controlUuid -> BluetoothGatt.GATT_WRITE_NOT_PERMITTED
                isCommand && characteristic.service?.uuid != WireProtocol.serviceUuid -> BluetoothGatt.GATT_WRITE_NOT_PERMITTED
                preparedWrite -> BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED
                offset != 0 -> BluetoothGatt.GATT_INVALID_OFFSET
                value.size != packetBytes -> BluetoothGatt.GATT_INVALID_ATTRIBUTE_LENGTH
                responseNeeded != isCommand -> BluetoothGatt.GATT_WRITE_NOT_PERMITTED
                else -> BluetoothGatt.GATT_SUCCESS
            }
            if (status != BluetoothGatt.GATT_SUCCESS) {
                if (responseNeeded) reject(device, requestId, status)
                return
            }

            if (isCommand) {
                val packet = value.copyOf()
                acknowledgeWrite(device, requestId) { link -> link.commands.add(packet) }
                return
            }

            var current = snapshot.get()
            val link = current.link ?: return
            if (link.session !== this || link.device != device) return

            val packet = value.copyOf()
            while (current.link === link && receivedAtNanos >= current.receivedAtNanos) {
                val updated = current.copy(packet = packet, receivedAtNanos = receivedAtNanos)
                if (snapshot.compareAndSet(current, updated)) return
                current = snapshot.get()
            }
        }

        override fun onCharacteristicReadRequest(
            device: BluetoothDevice,
            requestId: Int,
            offset: Int,
            characteristic: BluetoothGattCharacteristic,
        ) {
            main.post {
                val state = hostState
                when {
                    !isHostState(characteristic) -> respond(device, requestId, BluetoothGatt.GATT_READ_NOT_PERMITTED)
                    acceptedLink(device) == null -> respond(device, requestId, BluetoothGatt.GATT_INSUFFICIENT_AUTHORIZATION)
                    state == null -> respond(device, requestId, BluetoothGatt.GATT_FAILURE)
                    else -> respondRead(device, requestId, offset, state)
                }
            }
        }

        override fun onDescriptorReadRequest(
            device: BluetoothDevice,
            requestId: Int,
            offset: Int,
            descriptor: BluetoothGattDescriptor,
        ) {
            main.post {
                val link = acceptedLink(device)
                when {
                    !isClientConfig(descriptor) -> respond(device, requestId, BluetoothGatt.GATT_READ_NOT_PERMITTED)
                    link == null -> respond(device, requestId, BluetoothGatt.GATT_INSUFFICIENT_AUTHORIZATION)
                    else -> {
                        val value = if (link.notificationsEnabled) {
                            BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                        } else {
                            BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE
                        }
                        respondRead(device, requestId, offset, value)
                    }
                }
            }
        }

        override fun onDescriptorWriteRequest(
            device: BluetoothDevice,
            requestId: Int,
            descriptor: BluetoothGattDescriptor,
            preparedWrite: Boolean,
            responseNeeded: Boolean,
            offset: Int,
            value: ByteArray,
        ) {
            if (!responseNeeded) return
            val enabled = value.contentEquals(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE)
            val status = when {
                !isClientConfig(descriptor) -> BluetoothGatt.GATT_WRITE_NOT_PERMITTED
                preparedWrite -> BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED
                offset != 0 -> BluetoothGatt.GATT_INVALID_OFFSET
                value.size != BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE.size -> BluetoothGatt.GATT_INVALID_ATTRIBUTE_LENGTH
                !enabled && !value.contentEquals(BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE) -> BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED
                else -> BluetoothGatt.GATT_SUCCESS
            }
            if (status != BluetoothGatt.GATT_SUCCESS) {
                reject(device, requestId, status)
                return
            }

            acknowledgeWrite(device, requestId) { link ->
                link.notificationsEnabled = enabled
                if (enabled) {
                    queueStateNotification(link)
                } else {
                    link.notificationPending = false
                    cancelNotificationRetry(link)
                }
            }
        }

        fun queueStateNotification(link: Link) {
            link.notificationPending = true
            link.notificationRetryAvailable = true
            cancelNotificationRetry(link)
            notifyState(link)
        }

        @Suppress("DEPRECATION")
        private fun notifyState(link: Link) {
            if (!link.notificationPending || link.notificationInFlight || link.notificationRetry != null) return
            val state = hostState ?: return
            val server = checkNotNull(server)
            callBluetooth {
                link.notificationInFlight = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val status = server.notifyCharacteristicChanged(link.device, stateCharacteristic, false, state)
                    status == BluetoothStatusCodes.SUCCESS
                } else {
                    stateCharacteristic.value = state
                    server.notifyCharacteristicChanged(link.device, stateCharacteristic, false)
                }
            }
            if (link.notificationInFlight) {
                link.notificationPending = false
            } else {
                scheduleNotificationRetry(link)
            }
        }

        override fun onNotificationSent(device: BluetoothDevice, status: Int) {
            main.post {
                val link = acceptedLink(device) ?: return@post
                if (!link.notificationInFlight) return@post
                link.notificationInFlight = false
                if (!link.notificationsEnabled) return@post
                if (status != BluetoothGatt.GATT_SUCCESS && !link.notificationPending) {
                    link.notificationPending = true
                    scheduleNotificationRetry(link)
                } else {
                    notifyState(link)
                }
            }
        }

        private fun scheduleNotificationRetry(link: Link) {
            if (!link.notificationRetryAvailable) return
            link.notificationRetryAvailable = false
            val retry = Runnable {
                link.notificationRetry = null
                if (acceptedLink(link.device) === link && link.notificationsEnabled) notifyState(link)
            }
            link.notificationRetry = retry
            main.postDelayed(retry, NOTIFICATION_RETRY_MS)
        }

        fun cancelNotificationRetry(link: Link) {
            val retry = link.notificationRetry ?: return
            main.removeCallbacks(retry)
            link.notificationRetry = null
        }

        override fun onExecuteWrite(device: BluetoothDevice, requestId: Int, execute: Boolean) {
            reject(device, requestId, BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED)
        }

        private fun acceptedLink(device: BluetoothDevice): Link? = snapshot.get().link?.takeIf {
            it.session === this && it.device == device
        }

        private fun isHostState(characteristic: BluetoothGattCharacteristic?): Boolean =
            characteristic != null && characteristic.uuid == WireProtocol.hostStateUuid &&
                characteristic.service?.uuid == WireProtocol.serviceUuid

        private fun isClientConfig(descriptor: BluetoothGattDescriptor): Boolean =
            descriptor.uuid == CLIENT_CONFIG_UUID && isHostState(descriptor.characteristic)

        private fun respondRead(device: BluetoothDevice, requestId: Int, offset: Int, value: ByteArray) {
            if (offset in 0..value.size) {
                respond(device, requestId, BluetoothGatt.GATT_SUCCESS, offset, value.copyOfRange(offset, value.size))
            } else {
                respond(device, requestId, BluetoothGatt.GATT_INVALID_OFFSET)
            }
        }

        private fun acknowledgeWrite(device: BluetoothDevice, requestId: Int, accept: (Link) -> Unit) {
            val link = acceptedLink(device)
            if (link == null) {
                main.post {
                    val connected = acceptedLink(device)
                    if (connected == null) {
                        respond(device, requestId, BluetoothGatt.GATT_INSUFFICIENT_AUTHORIZATION)
                    } else if (respond(device, requestId, BluetoothGatt.GATT_SUCCESS)) {
                        accept(connected)
                    }
                }
                return
            }
            synchronized(link) {
                if (acceptedLink(device) !== link || !respond(device, requestId, BluetoothGatt.GATT_SUCCESS)) return
                main.post {
                    if (acceptedLink(device) === link) accept(link)
                }
            }
        }

        private fun reject(device: BluetoothDevice, requestId: Int, status: Int) {
            main.post { respond(device, requestId, status) }
        }

        private fun respond(
            device: BluetoothDevice,
            requestId: Int,
            status: Int,
            offset: Int = 0,
            value: ByteArray? = null,
        ): Boolean {
            if (session !== this) return false
            val server = server ?: return false
            callBluetooth { return server.sendResponse(device, requestId, status, offset, value) }
            return false
        }
    }
}
