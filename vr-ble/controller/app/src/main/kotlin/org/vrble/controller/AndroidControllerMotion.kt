package org.vrble.controller

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager

internal class AndroidControllerMotion(
    context: Context,
    private val rotationDegrees: () -> Int,
) : SensorEventListener {
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val quaternion = FloatArray(4)
    private var sensor: Sensor? = null
    private var onSample: ((FloatArray, Int, Long) -> Unit)? = null

    fun start(source: TiltSource, callback: (FloatArray, Int, Long) -> Unit): Boolean {
        check(sensor == null)
        val manager = sensors ?: return false
        val type = when (source) {
            TiltSource.GAME_ROTATION_VECTOR -> {
                if (manager.getDefaultSensor(Sensor.TYPE_GYROSCOPE) == null) return false
                Sensor.TYPE_GAME_ROTATION_VECTOR
            }
            TiltSource.GRAVITY -> Sensor.TYPE_GRAVITY
            TiltSource.ACCELEROMETER -> Sensor.TYPE_ACCELEROMETER
        }
        val selected = manager.getDefaultSensor(type) ?: return false
        if (!manager.registerListener(this, selected, 10_000)) return false
        sensor = selected
        onSample = callback
        return true
    }

    fun stop() {
        if (sensor == null) return
        sensor = null
        onSample = null
        checkNotNull(sensors).unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor != sensor) return
        val rotation = rotationDegrees()
        val sample = if (event.sensor.type == Sensor.TYPE_GAME_ROTATION_VECTOR) {
            SensorManager.getQuaternionFromVector(quaternion, event.values)
            quaternion
        } else {
            event.values
        }
        checkNotNull(onSample)(sample, rotation, event.timestamp)
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
}
