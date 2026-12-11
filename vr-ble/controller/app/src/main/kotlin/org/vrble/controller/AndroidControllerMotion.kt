package org.vrble.controller

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager

internal class AndroidControllerMotion(
    context: Context,
    private val rotationDegrees: () -> Int,
    private val inputChanged: (TiltInput?) -> Unit,
) : SensorEventListener {
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val tilt = ControllerTilt()
    private val quaternion = FloatArray(4)
    private var sensor: Sensor? = null
    private var lastInput: TiltInput? = null

    var invertPitch: Boolean
        get() = tilt.invertPitch
        set(value) { tilt.invertPitch = value }

    fun start(): Boolean {
        if (sensor != null) return true
        val manager = sensors ?: return false
        val rotationVector = if (manager.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null) {
            manager.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
        } else null
        val sources = listOfNotNull(
            rotationVector,
            manager.getDefaultSensor(Sensor.TYPE_GRAVITY),
            manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER),
        )
        sensor = sources.firstOrNull { manager.registerListener(this, it, 10_000) }
        return sensor != null
    }

    fun stop() {
        if (sensor == null) return
        sensor = null
        sensors?.unregisterListener(this)
        tilt.reset()
        publish(null)
    }

    fun zero() {
        if (lastInput == null) return
        tilt.zero()
        publish(TiltInput(0, 0))
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor != sensor) return
        val rotation = rotationDegrees()
        val values = event.values
        val input = if (event.sensor.type == Sensor.TYPE_GAME_ROTATION_VECTOR) {
            SensorManager.getQuaternionFromVector(quaternion, values)
            tilt.rotationVector(quaternion[1], quaternion[2], quaternion[3], quaternion[0], rotation, event.timestamp)
        } else {
            tilt.gravity(values[0], values[1], values[2], rotation, event.timestamp, event.sensor.type == Sensor.TYPE_ACCELEROMETER)
        }
        publish(input)
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit

    private fun publish(input: TiltInput?) {
        if (lastInput == input) return
        lastInput = input
        inputChanged(input)
    }
}
