package org.vrble.controller

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.roundToInt
import kotlin.math.sqrt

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
        neutralGravity = latestGravity?.unit()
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
        val previousGravity = latestGravity ?: sample
        val gravity = if (accelerometer) previousGravity + (sample - previousGravity) * weight else sample
        if (gravity.lengthSquared() == 0.0) return null
        latestGravity = gravity
        val vertical = gravity.unit()
        val neutral = neutralGravity ?: vertical.also { neutralGravity = it }
        return input(
            vertical.inScreen(rotationDegrees),
            neutral.inScreen(rotationDegrees),
            if (accelerometer) 1.0 else weight,
        )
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
        val bankAroundScreenY = abs(neutral.z) >= MIN_SCREEN_NORMAL_COMPONENT
        val neutralBankUp = if (bankAroundScreenY) neutral.z else neutral.y
        val bankPlaneRadiusSquared = neutral.x * neutral.x + neutralBankUp * neutralBankUp
        val bankPlaneRadius = sqrt(bankPlaneRadiusSquared)
        val bankedRight = vertical.x.coerceIn(-bankPlaneRadius, bankPlaneRadius)
        val bankedUp = sqrt((bankPlaneRadiusSquared - bankedRight * bankedRight).coerceAtLeast(0.0))
        val steering = atan2(
            neutral.x * bankedUp - abs(neutralBankUp) * bankedRight,
            neutral.x * bankedRight + abs(neutralBankUp) * bankedUp,
        )
        val signedBankedUp = Math.copySign(bankedUp, neutralBankUp)
        val bankedY = if (bankAroundScreenY) neutral.y else signedBankedUp
        val bankedZ = if (bankAroundScreenY) signedBankedUp else neutral.z
        val pitch = atan2(
            vertical.y * bankedZ - vertical.z * bankedY,
            vertical.y * bankedY + vertical.z * bankedZ,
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

        fun unit() = this * (1.0 / sqrt(lengthSquared()))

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

    private companion object {
        const val FILTER_HZ = 8.0
        const val MIN_SCREEN_NORMAL_COMPONENT = 0.2
    }
}
