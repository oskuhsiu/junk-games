package org.vrble.controller

import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.roundToInt
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ControllerTiltTest {
    @Test
    fun rotationVectorMapsBothLandscapeOrientations() {
        for ((rotation, sign) in listOf(90 to 1, 270 to -1)) {
            val tilt = ControllerTilt()
            assertEquals(TiltInput(0, 0), identity.sample(tilt, rotation, 0))
            assertEquals(TiltInput(21845, 0), xRotation(25.0 * sign).sample(tilt, rotation, SECOND))
            assertEquals(TiltInput(0, 21845), yRotation(-22.0 * sign).sample(tilt, rotation, 2 * SECOND))
            assertEquals(TiltInput(-21845, 0), xRotation(-25.0 * sign).sample(tilt, rotation, 3 * SECOND))
            assertEquals(TiltInput(0, -21845), yRotation(22.0 * sign).sample(tilt, rotation, 4 * SECOND))
        }
    }

    @Test
    fun appliesDeadZonesAndSignedWireLimits() {
        val tilt = ControllerTilt()
        identity.sample(tilt, 90, 0)
        assertEquals(TiltInput(0, 0), xRotation(5.0).sample(tilt, 90, SECOND))
        assertEquals(TiltInput(0, 0), xRotation(-5.0).sample(tilt, 90, 2 * SECOND))
        assertEquals(TiltInput(0, 0), yRotation(6.0).sample(tilt, 90, 3 * SECOND))
        assertEquals(TiltInput(0, 0), yRotation(-6.0).sample(tilt, 90, 4 * SECOND))
        assertEquals(TiltInput(32767, 0), xRotation(35.0).sample(tilt, 90, 5 * SECOND))
        assertEquals(TiltInput(-32768, 0), xRotation(-85.0).sample(tilt, 90, 6 * SECOND))
        assertEquals(TiltInput(0, 32767), yRotation(-30.0).sample(tilt, 90, 7 * SECOND))
        assertEquals(TiltInput(0, -32768), yRotation(85.0).sample(tilt, 90, 8 * SECOND))
    }

    @Test
    fun zeroCalibratesAgainstTheLatestPoseAndResetCapturesAFreshPose() {
        val tilt = ControllerTilt()
        val neutral = Quaternion(0.2, 0.4, 0.4, 0.8)
        val climb = neutral * yRotation(-22.0)
        tilt.zero()
        assertEquals(TiltInput(0, 0), neutral.sample(tilt, 90, 0))
        assertEquals(TiltInput(21845, 0), (neutral * xRotation(25.0)).sample(tilt, 90, SECOND))
        assertEquals(TiltInput(0, 21845), climb.sample(tilt, 90, 2 * SECOND))
        tilt.invertPitch = true
        assertEquals(TiltInput(0, -21845), (climb * -1.0).sample(tilt, 90, 3 * SECOND))
        tilt.zero()
        assertEquals(TiltInput(0, 0), climb.sample(tilt, 90, 3 * SECOND + 1))
        assertEquals(TiltInput(0, 21845), neutral.sample(tilt, 90, 4 * SECOND))
        tilt.reset()
        assertEquals(TiltInput(0, 0), neutral.sample(tilt, 90, 0))
        assertEquals(TiltInput(0, -21845), climb.sample(tilt, 90, SECOND))
    }

    @Test
    fun rotationFilterUsesElapsedTimeAtEightHertz() {
        val stepped = ControllerTilt()
        val combined = ControllerTilt()
        val steering = xRotation(40.0)
        identity.sample(stepped, 90, 0)
        identity.sample(combined, 90, 0)
        val weight = 1.0 - exp(-2.0 * PI * 8.0 * 0.01)
        val expected = ((40.0 * weight - 5.0) / 30.0 * 32767).roundToInt()
        assertEquals(TiltInput(expected, 0), steering.sample(stepped, 90, 10_000_000))
        assertEquals(
            steering.sample(combined, 90, 20_000_000),
            steering.sample(stepped, 90, 20_000_000),
        )
        assertEquals(TiltInput(0, 0), identity.sample(stepped, 90, SECOND))
    }

    @Test
    fun gravityMapsMeasuredTiltAndIgnoresRotationAboutGravity() {
        for ((rotation, sign) in listOf(90 to 1, 270 to -1)) {
            val tilt = ControllerTilt()
            val steering = Math.toRadians(25.0)
            val pitch = Math.toRadians(22.0)
            assertEquals(TiltInput(0, 0), tilt.gravity(0f, 0f, 1f, rotation, 0, accelerometer = false))
            assertEquals(
                TiltInput(21845, 0),
                tilt.gravity(0f, (sin(steering) * sign).toFloat(), cos(steering).toFloat(), rotation, SECOND, false),
            )
            assertEquals(
                TiltInput(0, 21845),
                tilt.gravity((sin(pitch) * sign).toFloat(), 0f, cos(pitch).toFloat(), rotation, 2 * SECOND, false),
            )
        }
        val upright = ControllerTilt()
        assertEquals(TiltInput(0, 0), upright.gravity(1f, 0f, 0f, 90, 0, accelerometer = false))
        assertEquals(TiltInput(0, 0), upright.gravity(2f, 0f, 0f, 90, SECOND, accelerometer = false))
    }

    @Test
    fun accelerometerFiltersBeforeConvertingToTilt() {
        val tilt = ControllerTilt()
        assertEquals(TiltInput(0, 0), tilt.gravity(0f, 0f, 1f, 90, 0, accelerometer = true))
        val weight = 1.0 - exp(-2.0 * PI * 8.0 * 0.01)
        val degrees = Math.toDegrees(atan2(weight, 1.0))
        val expected = ((degrees - 5.0) / 30.0 * 32767).roundToInt()
        assertEquals(
            TiltInput(expected, 0),
            tilt.gravity(0f, 1f, 1f, 90, 10_000_000, accelerometer = true),
        )
        tilt.zero()
        assertEquals(
            TiltInput(0, 0),
            tilt.gravity(0f, weight.toFloat(), 1f, 90, SECOND, accelerometer = true),
        )
        assertEquals(TiltInput(32767, 0), tilt.gravity(0f, 2f, 1f, 90, 2 * SECOND, accelerometer = true))
    }

    @Test
    fun unusableSamplesDoNotChangeCalibrationOrFilterTiming() {
        val tilt = ControllerTilt()
        assertNull(tilt.rotationVector(0f, 0f, 0f, 0f, 90, 2 * SECOND))
        assertEquals(TiltInput(0, 0), identity.sample(tilt, 90, 0))
        assertNull(tilt.rotationVector(Float.NaN, 0f, 0f, 1f, 90, 2 * SECOND))
        val steering = xRotation(25.0)
        assertEquals(TiltInput(21845, 0), steering.sample(tilt, 90, SECOND))
        assertNull(identity.sample(tilt, 90, SECOND))
        tilt.zero()
        assertEquals(TiltInput(0, 0), steering.sample(tilt, 90, SECOND + 1))
        tilt.reset()
        assertNull(tilt.gravity(0f, 0f, 0f, 90, SECOND, accelerometer = true))
        assertEquals(TiltInput(0, 0), tilt.gravity(0f, 0f, 1f, 90, 0, accelerometer = true))
    }

    private data class Quaternion(val x: Double, val y: Double, val z: Double, val w: Double) {
        fun sample(tilt: ControllerTilt, rotation: Int, timestamp: Long) =
            tilt.rotationVector(x.toFloat(), y.toFloat(), z.toFloat(), w.toFloat(), rotation, timestamp)

        operator fun times(other: Quaternion) = Quaternion(
            w * other.x + x * other.w + y * other.z - z * other.y,
            w * other.y - x * other.z + y * other.w + z * other.x,
            w * other.z + x * other.y - y * other.x + z * other.w,
            w * other.w - x * other.x - y * other.y - z * other.z,
        )

        operator fun times(scale: Double) = Quaternion(x * scale, y * scale, z * scale, w * scale)
    }

    private fun xRotation(degrees: Double): Quaternion {
        val halfAngle = Math.toRadians(degrees) / 2
        return Quaternion(sin(halfAngle), 0.0, 0.0, cos(halfAngle))
    }

    private fun yRotation(degrees: Double): Quaternion {
        val halfAngle = Math.toRadians(degrees) / 2
        return Quaternion(0.0, sin(halfAngle), 0.0, cos(halfAngle))
    }

    private companion object {
        const val SECOND = 1_000_000_000L
        val identity = Quaternion(0.0, 0.0, 0.0, 1.0)
    }
}
