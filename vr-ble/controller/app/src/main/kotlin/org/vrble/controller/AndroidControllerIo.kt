package org.vrble.controller

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.BluetoothStatusCodes
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.ParcelUuid
import org.vrble.protocol.WireProtocol

internal class AndroidControllerIo(
    private val context: Context,
    private val main: Handler,
    rotationDegrees: () -> Int,
    private val publish: (ControllerSession.() -> Unit) -> Unit,
) : ControllerIo {
    private val adapter get() = context.getSystemService(BluetoothManager::class.java)?.adapter
    private val preferences = context.getSharedPreferences("controller", Context.MODE_PRIVATE)
    private val service = ParcelUuid(WireProtocol.serviceUuid)
    private val motion = AndroidControllerMotion(context, rotationDegrees)
    private var scanner: BluetoothLeScanner? = null
    private var scanCallback: ScanCallback? = null
    private var connectedGatt: BluetoothGatt? = null
    private var control: BluetoothGattCharacteristic? = null

    val permissions: Array<String>
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    val hasRequiredPermissions: Boolean
        get() = permissions.all { context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    override fun startTilt(source: TiltSource, onSample: (FloatArray, Int, Long) -> Unit): Boolean =
        motion.start(source, onSample)

    override fun stopTilt() = motion.stop()

    enum class Availability { READY, UNAVAILABLE, PERMISSION_REQUIRED, BLUETOOTH_OFF, LOCATION_OFF }

    @SuppressLint("MissingPermission")
    fun availability(): Availability {
        if (!context.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            return Availability.UNAVAILABLE
        }
        if (!hasRequiredPermissions) return Availability.PERMISSION_REQUIRED
        val radio = adapter ?: return Availability.UNAVAILABLE
        if (!withRadio(false) { radio.isEnabled }) return Availability.BLUETOOTH_OFF
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && !legacyLocationEnabled()) {
            return Availability.LOCATION_OFF
        }
        return Availability.READY
    }

    @Suppress("DEPRECATION")
    private fun legacyLocationEnabled(): Boolean {
        val location = context.getSystemService(LocationManager::class.java) ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) location.isLocationEnabled
        else location.isProviderEnabled(LocationManager.NETWORK_PROVIDER) ||
            location.isProviderEnabled(LocationManager.GPS_PROVIDER)
    }

    @SuppressLint("MissingPermission")
    override fun startScan(): Boolean {
        val activeScanner = withRadio(null) { adapter?.bluetoothLeScanner } ?: return false
        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult) {
                main.post {
                    if (scanCallback !== this) return@post
                    val record = result.scanRecord ?: return@post
                    val address = withRadio(null) { result.device.address } ?: return@post
                    val serviceData = record.getServiceData(service)
                    publish { onAdvertisement(address, result.rssi, serviceData, record.deviceName) }
                }
            }

            override fun onScanFailed(errorCode: Int) {
                main.post {
                    if (scanCallback === this) publish { onScanFailed() }
                }
            }
        }
        scanner = activeScanner
        scanCallback = callback
        val filter = ScanFilter.Builder().setServiceUuid(service).build()
        val settings = ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build()
        val started = withRadio(false) {
            activeScanner.startScan(listOf(filter), settings, callback)
            true
        }
        if (!started) stopScan()
        return started
    }

    @SuppressLint("MissingPermission")
    override fun stopScan() {
        val previousScanner = scanner
        val previousCallback = scanCallback
        scanner = null
        scanCallback = null
        if (previousScanner != null && previousCallback != null) {
            withRadio(Unit) { previousScanner.stopScan(previousCallback) }
        }
    }

    private val gattCallback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            main.post {
                if (connectedGatt !== gatt) return@post
                if (status == BluetoothGatt.GATT_SUCCESS && newState == BluetoothProfile.STATE_CONNECTED) {
                    publish { onConnected() }
                } else if (status != BluetoothGatt.GATT_SUCCESS || newState == BluetoothProfile.STATE_DISCONNECTED) {
                    publish { onDisconnected() }
                }
            }
        }

        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            main.post {
                if (connectedGatt !== gatt) return@post
                control = gatt.getService(WireProtocol.serviceUuid)?.getCharacteristic(WireProtocol.controlUuid)
                val available = status == BluetoothGatt.GATT_SUCCESS &&
                    (control?.properties?.and(BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) ?: 0) != 0
                publish { onServicesDiscovered(available) }
            }
        }

        override fun onCharacteristicWrite(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            status: Int,
        ) {
            main.post {
                if (connectedGatt === gatt && characteristic.uuid == WireProtocol.controlUuid) {
                    publish { onControlWritten(status == BluetoothGatt.GATT_SUCCESS) }
                }
            }
        }
    }

    @SuppressLint("MissingPermission")
    override fun connect(address: String): Boolean {
        val gatt = withRadio(null) {
            adapter?.getRemoteDevice(address)?.connectGatt(context, false, gattCallback, BluetoothDevice.TRANSPORT_LE)
        } ?: return false
        connectedGatt = gatt
        return true
    }

    @SuppressLint("MissingPermission")
    override fun disconnect() {
        val previous = connectedGatt ?: return
        connectedGatt = null
        control = null
        withRadio(Unit) { previous.disconnect() }
        withRadio(Unit) { previous.close() }
    }

    @SuppressLint("MissingPermission")
    override fun discoverServices(): Boolean = withRadio(false) { connectedGatt?.discoverServices() == true }

    @SuppressLint("MissingPermission")
    override fun requestHighPriority() {
        withRadio(Unit) { connectedGatt?.requestConnectionPriority(BluetoothGatt.CONNECTION_PRIORITY_HIGH) }
    }

    @SuppressLint("MissingPermission")
    @Suppress("DEPRECATION")
    override fun writeControl(packet: ByteArray): Boolean {
        val gatt = connectedGatt ?: return false
        val characteristic = control ?: return false
        return withRadio(false) {
            val writeType = BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                gatt.writeCharacteristic(characteristic, packet, writeType) == BluetoothStatusCodes.SUCCESS
            } else {
                characteristic.writeType = writeType
                characteristic.value = packet
                gatt.writeCharacteristic(characteristic)
            }
        }
    }

    override fun rememberedHeadset(): RememberedHeadset? {
        val address = preferences.getString("headset_address", null) ?: return null
        val code = preferences.getString("headset_code", null) ?: return null
        return RememberedHeadset(address, code)
    }

    override fun remember(headset: RememberedHeadset?) {
        preferences.edit()
            .putString("headset_address", headset?.address)
            .putString("headset_code", headset?.code)
            .apply()
    }

    private inline fun <T> withRadio(unavailable: T, operation: () -> T): T =
        try {
            operation()
        } catch (_: SecurityException) {
            unavailable
        } catch (_: IllegalStateException) {
            unavailable
        }
}
