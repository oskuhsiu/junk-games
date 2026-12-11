package org.wtfc.ble

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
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
    }

    private class Link(val session: Session, val device: BluetoothDevice)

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
        val device = snapshot.get().link?.device
        session = null
        publishStatus(status)
        if (previous == null) return

        previous.stopAdvertising()
        val server = previous.server ?: return
        if (disconnect && device != null) callBluetooth { server.cancelConnection(device) }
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
        var server: BluetoothGattServer? = null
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
            val status = when {
                characteristic.uuid != WireProtocol.controlUuid -> BluetoothGatt.GATT_WRITE_NOT_PERMITTED
                preparedWrite -> BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED
                offset != 0 -> BluetoothGatt.GATT_INVALID_OFFSET
                value.size != CONTROL_BYTES -> BluetoothGatt.GATT_INVALID_ATTRIBUTE_LENGTH
                responseNeeded -> BluetoothGatt.GATT_WRITE_NOT_PERMITTED
                else -> BluetoothGatt.GATT_SUCCESS
            }
            if (status != BluetoothGatt.GATT_SUCCESS) {
                if (responseNeeded) reject(device, requestId, status)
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

        override fun onExecuteWrite(device: BluetoothDevice, requestId: Int, execute: Boolean) {
            reject(device, requestId, BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED)
        }

        private fun reject(device: BluetoothDevice, requestId: Int, status: Int) {
            main.post {
                if (session !== this) return@post
                val server = server ?: return@post
                callBluetooth { server.sendResponse(device, requestId, status, 0, null) }
            }
        }
    }
}
