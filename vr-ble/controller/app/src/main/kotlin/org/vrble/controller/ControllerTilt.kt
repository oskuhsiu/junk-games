package org.vrble.controller

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.roundToInt

internal data class TiltInput(val steering: Int, val pitch: Int)

internal class ControllerTilt {
    var invertPitch = false

    private var latestGravity: Vector3? = null
    private var neutralGravity: Vector3? = null
    private var filteredSteering = 0.0
    private var filteredPitch = 0.0
    private var lastTimestampNanos: Long? = null

    fun reset() {
        latestGravity = null
        lastTimestampNanos = null
        zero()
    }

    fun zero() {
        neutralGravity = latestGravity
        filteredSteering = 0.0
        filteredPitch = 0.0
    }

    fun rotationVector(
        x: Float,
        y: Float,
        z: Float,
        w: Float,
        rotationDegrees: Int,
        timestampNanos: Long,
    ): TiltInput? {
        val qx = x.toDouble()
        val qy = y.toDouble()
        val qz = z.toDouble()
        val qw = w.toDouble()
        val lengthSquared = qx * qx + qy * qy + qz * qz + qw * qw
        if (!lengthSquared.isFinite() || lengthSquared == 0.0) return null
        val scale = 2.0 / lengthSquared
        val gravity = Vector3(
            scale * (qx * qz - qw * qy),
            scale * (qy * qz + qw * qx),
            1.0 - scale * (qx * qx + qy * qy),
        )
        return trackGravity(gravity, rotationDegrees, timestampNanos, accelerometer = false)
    }

    fun gravity(
        x: Float,
        y: Float,
        z: Float,
        rotationDegrees: Int,
        timestampNanos: Long,
        accelerometer: Boolean,
    ): TiltInput? {
        val sample = Vector3(x.toDouble(), y.toDouble(), z.toDouble())
        val lengthSquared = sample.lengthSquared()
        if (!lengthSquared.isFinite() || lengthSquared == 0.0) return null
        return trackGravity(sample, rotationDegrees, timestampNanos, accelerometer)
    }

    private fun trackGravity(
        sample: Vector3,
        rotationDegrees: Int,
        timestampNanos: Long,
        accelerometer: Boolean,
    ): TiltInput? {
        val weight = sampleWeight(timestampNanos) ?: return null
        val screenGravity = sample.inScreen(rotationDegrees)
        val previousGravity = latestGravity ?: screenGravity
        val gravity = if (accelerometer) previousGravity + (screenGravity - previousGravity) * weight else screenGravity
        if (gravity.lengthSquared() == 0.0) return null
        latestGravity = gravity
        val neutral = neutralGravity ?: gravity.also { neutralGravity = it }
        return input(gravity, neutral, if (accelerometer) 1.0 else weight)
    }

    private fun sampleWeight(timestampNanos: Long): Double? {
        val previous = lastTimestampNanos
        if (previous != null && timestampNanos <= previous) return null
        lastTimestampNanos = timestampNanos
        if (previous == null) return 1.0
        val seconds = (timestampNanos - previous) / 1_000_000_000.0
        return 1.0 - exp(-2.0 * PI * FILTER_HZ * seconds)
    }

    private fun input(vertical: Vector3, neutral: Vector3, weight: Double): TiltInput {
        val steering = vertical.bankRadians() - neutral.bankRadians()
        val pitch = atan2(
            vertical.y * neutral.z - vertical.z * neutral.y,
            vertical.y * neutral.y + vertical.z * neutral.z,
        )
        filteredSteering += weight * (Math.toDegrees(steering) - filteredSteering)
        filteredPitch += weight * (Math.toDegrees(pitch) - filteredPitch)
        return TiltInput(
            steering = quantizeAxis(filteredSteering, deadZone = 5.0, fullTilt = 35.0),
            pitch = quantizeAxis(if (invertPitch) -filteredPitch else filteredPitch, deadZone = 6.0, fullTilt = 30.0),
        )
    }

    private fun quantizeAxis(degrees: Double, deadZone: Double, fullTilt: Double): Int {
        val magnitude = ((abs(degrees) - deadZone) / (fullTilt - deadZone)).coerceIn(0.0, 1.0)
        return if (degrees < 0) -(magnitude * 32768).roundToInt() else (magnitude * 32767).roundToInt()
    }

    private data class Vector3(val x: Double, val y: Double, val z: Double) {
        fun lengthSquared() = x * x + y * y + z * z

        fun bankRadians() = atan2(-x, hypot(y, z))

        fun inScreen(rotationDegrees: Int) = when (rotationDegrees) {
            0 -> this
            90 -> Vector3(-y, x, z)
            180 -> Vector3(-x, -y, z)
            270 -> Vector3(y, -x, z)
            else -> error("Invalid screen rotation: $rotationDegrees")
        }

        operator fun plus(other: Vector3) = Vector3(x + other.x, y + other.y, z + other.z)

        operator fun minus(other: Vector3) = Vector3(x - other.x, y - other.y, z - other.z)

        operator fun times(scale: Double) = Vector3(x * scale, y * scale, z * scale)
    }

    companion object {
        private const val FILTER_HZ = 8.0
        private const val MIN_PROJECTION = 0.18
        private const val ANGLE_PRECISION = 0.0000001
        private val flipAngle = Math.toRadians(120.0)

        fun shouldFlip(x: Float, y: Float, z: Float, rotationDegrees: Int): Boolean {
            val up = Vector3(x.toDouble(), y.toDouble(), z.toDouble()).inScreen(rotationDegrees)
            val projectionSquared = up.x * up.x + up.y * up.y
            if (projectionSquared <= MIN_PROJECTION * MIN_PROJECTION * up.lengthSquared()) return false
            return abs(atan2(up.x, up.y)) > flipAngle + ANGLE_PRECISION
        }
    }
}
