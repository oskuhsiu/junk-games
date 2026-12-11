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

    private var latestRotation: Rotation? = null
    private var neutralRotation: Rotation? = null
    private var latestGravity: Vector3? = null
    private var neutralGravity: Vector3? = null
    private var filteredX = 0.0
    private var filteredY = 0.0
    private var lastTimestampNanos: Long? = null

    fun reset() {
        latestRotation = null
        latestGravity = null
        lastTimestampNanos = null
        zero()
    }

    fun zero() {
        neutralRotation = latestRotation
        neutralGravity = latestGravity
        filteredX = 0.0
        filteredY = 0.0
    }

    fun rotationVector(
        x: Float,
        y: Float,
        z: Float,
        w: Float,
        rotationDegrees: Int,
        timestampNanos: Long,
    ): TiltInput? {
        val vector = Vector3(x.toDouble(), y.toDouble(), z.toDouble())
        val scalar = w.toDouble()
        val lengthSquared = vector.dot(vector) + scalar * scalar
        if (!lengthSquared.isFinite() || lengthSquared == 0.0) return null
        val weight = sampleWeight(timestampNanos) ?: return null

        val rotation = Rotation(vector, scalar)
        latestRotation = rotation
        val neutral = neutralRotation ?: rotation.also { neutralRotation = it }
        val relativeScalar = neutral.scalar * scalar + neutral.vector.dot(vector)
        val relativeVector = vector * neutral.scalar - neutral.vector * scalar - neutral.vector.cross(vector)
        val halfAngle = atan2(relativeVector.length(), abs(relativeScalar))
        val signedAngle = if (relativeScalar < 0.0) -2 * halfAngle else 2 * halfAngle
        return input(relativeVector, signedAngle, rotationDegrees, weight)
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
        val lengthSquared = sample.dot(sample)
        if (!lengthSquared.isFinite() || lengthSquared == 0.0) return null
        val weight = sampleWeight(timestampNanos) ?: return null

        val previousGravity = latestGravity ?: sample
        val gravity = if (accelerometer) previousGravity + (sample - previousGravity) * weight else sample
        latestGravity = gravity
        val neutral = neutralGravity ?: gravity.also { neutralGravity = it }
        val axis = gravity.cross(neutral)
        val angle = atan2(axis.length(), gravity.dot(neutral))
        return input(axis, angle, rotationDegrees, if (accelerometer) 1.0 else weight)
    }

    private fun sampleWeight(timestampNanos: Long): Double? {
        val previous = lastTimestampNanos
        if (previous != null && timestampNanos <= previous) return null
        lastTimestampNanos = timestampNanos
        if (previous == null) return 1.0
        val seconds = (timestampNanos - previous) / 1_000_000_000.0
        return 1.0 - exp(-2.0 * PI * FILTER_HZ * seconds)
    }

    private fun input(axis: Vector3, angle: Double, rotationDegrees: Int, weight: Double): TiltInput {
        val length = axis.length()
        val degreesPerComponent = if (length == 0.0) 0.0 else Math.toDegrees(angle) / length
        filteredX += weight * (axis.x * degreesPerComponent - filteredX)
        filteredY += weight * (axis.y * degreesPerComponent - filteredY)
        return when (rotationDegrees) {
            0 -> quantize(filteredY, filteredX)
            90 -> quantize(filteredX, -filteredY)
            180 -> quantize(-filteredY, -filteredX)
            270 -> quantize(-filteredX, filteredY)
            else -> error("Invalid screen rotation: $rotationDegrees")
        }
    }

    private fun quantize(steering: Double, pitch: Double): TiltInput = TiltInput(
        steering = quantizeAxis(steering, deadZone = 5.0, fullTilt = 35.0),
        pitch = quantizeAxis(if (invertPitch) -pitch else pitch, deadZone = 6.0, fullTilt = 30.0),
    )

    private fun quantizeAxis(degrees: Double, deadZone: Double, fullTilt: Double): Int {
        val magnitude = ((abs(degrees) - deadZone) / (fullTilt - deadZone)).coerceIn(0.0, 1.0)
        return if (degrees < 0) -(magnitude * 32768).roundToInt() else (magnitude * 32767).roundToInt()
    }

    private data class Rotation(val vector: Vector3, val scalar: Double)

    private data class Vector3(val x: Double, val y: Double, val z: Double) {
        fun dot(other: Vector3) = x * other.x + y * other.y + z * other.z

        fun cross(other: Vector3) = Vector3(
            y * other.z - z * other.y,
            z * other.x - x * other.z,
            x * other.y - y * other.x,
        )

        fun length() = sqrt(dot(this))

        operator fun plus(other: Vector3) = Vector3(x + other.x, y + other.y, z + other.z)

        operator fun minus(other: Vector3) = Vector3(x - other.x, y - other.y, z - other.z)

        operator fun times(scale: Double) = Vector3(x * scale, y * scale, z * scale)
    }

    private companion object {
        const val FILTER_HZ = 8.0
    }
}
