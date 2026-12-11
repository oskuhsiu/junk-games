package org.vrble.controller

import groovy.json.JsonSlurper
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.vrble.protocol.WireProtocol

class ControllerSessionTest {
    @Test
    fun controlEncodingMatchesSharedWireVectors() {
        val source = checkNotNull(javaClass.getResourceAsStream("/v1-vectors.json"))
        val fixture = source.bufferedReader().use { JsonSlurper().parse(it) } as Map<*, *>
        assertEquals(WireProtocol.VERSION, fixture["version"])
        val uuids = fixture["uuids"] as Map<*, *>
        assertEquals(WireProtocol.serviceUuid.toString(), uuids["1"])
        assertEquals(WireProtocol.controlUuid.toString(), uuids["2"])
        for (value in fixture["control"] as List<*>) {
            val row = value as Map<*, *>
            val input = WireProtocol.Control(
                sequence = row["sequence"] as Int,
                flags = row["flags"] as Int,
                steering = row["steering"] as Int,
                pitch = row["pitch"] as Int,
                throttle = row["throttle"] as Int,
                brake = row["brake"] as Int,
                buttons = row["buttons"] as Int,
                eventSequence = row["event_sequence"] as Int,
                event = WireProtocol.Event.entries.first { it.wireValue == row["event_code"] },
            )
            val expected = (row["hex"] as String).chunked(2).map { it.toInt(16).toByte() }.toByteArray()
            assertArrayEquals(expected, WireProtocol.encodeControl(input))
        }
    }

    @Test
    fun scanUsesServiceDataBeforeLegacyNameAndSortsBySignal() {
        val h = Harness()
        h.session.start()
        h.session.onAdvertisement("weak", -85, advertisement("00A1"), "Widget-9999")
        h.session.onAdvertisement("strong", -57, null, "WTFC-Ba79")
        h.session.onAdvertisement("wrong-version", -20, advertisement("0000", version = 2), "WTFC-ABCD")
        h.session.onAdvertisement("bad-code", -20, advertisement("E#E0"), null)
        assertEquals(
            listOf(Headset("strong", "BA79", -57), Headset("weak", "00A1", -85)),
            h.view.nearby,
        )
        h.session.onAdvertisement("weak", -42, advertisement("00A1"), null)
        assertEquals(listOf("weak", "strong"), h.view.nearby.map { it.address })
        assertEquals(LinkStatus.SCANNING, h.view.status)
    }

    @Test
    fun rememberedHeadsetReconnectsThroughServiceDiscoveryAndPriority() {
        val h = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
        h.session.start()
        h.session.onAdvertisement("louder", -17, advertisement("E3E3"), null)
        h.session.onAdvertisement("saved", -71, advertisement("AB07"), null)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.session.onAdvertisement("saved", -73, advertisement("AB01"), null)
        assertEquals(LinkStatus.CONNECTING, h.view.status)
        assertEquals("saved", h.view.selected?.address)
        h.session.tick(10)
        h.session.onConnected()
        assertTrue(h.io.calls.contains("discover"))
        assertFalse(h.io.calls.contains("priority"))
        assertTrue(h.io.frames.isEmpty())
        h.session.onServicesDiscovered(true)
        assertEquals(LinkStatus.CONNECTED, h.view.status)
        assertEquals(listOf("connect:saved", "discover", "priority", "remember:saved"), h.io.connectionCalls())
        h.session.onDisconnected()
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.session.onAdvertisement("saved", -55, advertisement("AB01"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        assertEquals(2, h.io.calls.count { it == "priority" })
        assertEquals(LinkStatus.CONNECTED, h.view.status)
        h.session.changeDevice()
        assertNull(h.io.rememberedHeadset())
        h.session.onAdvertisement("saved", -50, advertisement("AB01"), null)
        assertEquals(LinkStatus.SCANNING, h.view.status)
    }

    @Test
    fun rememberedInstallationReconnectsAfterAnAddressChangeWithoutChoosingAnAmbiguousCode() {
        val h = Harness()
        h.connect()
        h.session.onDisconnected()
        h.session.onAdvertisement("private-a", -60, advertisement("0123"), null)
        h.session.tick(0)
        h.session.onAdvertisement("private-b", -40, advertisement("0123"), null)
        h.session.tick(500)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.session.onAdvertisement("headset", -80, advertisement("0123"), null)
        assertEquals("headset", h.view.selected?.address)

        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        h.session.onDisconnected()
        h.session.onAdvertisement("private-c", -50, advertisement("0123"), null)
        h.session.tick(600)
        h.session.tick(1100)
        assertEquals("private-c", h.view.selected?.address)
    }

    @Test
    fun incompatibleServicesNeverEnterReadyOrRememberTheHeadset() {
        val h = Harness()
        h.session.start()
        h.session.onAdvertisement("candidate", -60, advertisement("BEBE"), null)
        h.session.chooseDevice("candidate")
        h.session.onConnected()
        h.session.onServicesDiscovered(false)
        h.session.tick(0)
        assertEquals(LinkStatus.CONNECTION_FAILED, h.view.status)
        assertNull(h.io.rememberedHeadset())
        assertTrue(h.io.frames.isEmpty())
        assertFalse(h.io.calls.contains("priority"))
    }

    @Test
    fun heartbeatsUseOneSlotAndWatchdogDropsTheStalledGattBeforeReconnecting() {
        val h = Harness()
        h.connect()
        h.session.tick(0)
        assertEquals(listOf(0), h.io.frames.map(::sequence))
        h.complete()
        h.session.tick(79)
        assertEquals(1, h.io.frames.size)
        h.session.tick(80)
        assertEquals(listOf(0, 1), h.io.frames.map(::sequence))
        h.session.press(WireProtocol.Event.CENTER)
        for (time in 81L..159L) h.session.tick(time)
        assertEquals(2, h.io.frames.size)
        h.session.tick(160)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        assertEquals(listOf("disconnect", "scan"), h.io.calls.takeLast(2))
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        h.session.tick(161)
        assertEquals(0, sequence(h.io.frames.last()))
        assertEquals(0, h.io.frames.last()[15].toInt())
        assertEquals(2, h.io.calls.count { it == "priority" })
    }

    @Test
    fun eachPressOccupiesSixSuccessfulFramesWithoutQueuingAdditionalControlFrames() {
        val h = Harness()
        h.connect()
        h.session.press(WireProtocol.Event.CENTER)
        h.session.press(WireProtocol.Event.TOGGLE_PAUSE)
        for (index in 0 until 12) {
            val now = index * 16L
            h.session.tick(now)
            h.session.tick(now + 1)
            assertEquals(index + 1, h.io.frames.size)
            h.complete()
        }
        assertEquals((0..11).toList(), h.io.frames.map(::sequence))
        assertEquals(List(6) { 1 } + List(6) { 2 }, h.io.frames.map { it[14].toInt() })
        assertEquals(List(6) { 1 } + List(6) { 2 }, h.io.frames.map { it[15].toInt() })
        h.session.tick(192)
        assertEquals(0, h.io.frames.last()[15].toInt())
        assertEquals(0, h.io.frames.last()[1].toInt())
    }

    @Test
    fun backgroundStopsScanningOrWritesAndTheNextSessionKeepsTheLastSuccessfulHeadset() {
        val h = Harness()
        h.connect()
        h.session.tick(0)
        h.session.stop()
        assertEquals(LinkStatus.STOPPED, h.view.status)
        for (time in 1L..200L) h.session.tick(time)
        assertEquals(1, h.io.frames.size)
        assertEquals(listOf("stopScan", "disconnect"), h.io.calls.takeLast(2))
        h.session.start()
        h.session.onAdvertisement("headset", -80, advertisement("0123"), null)
        assertEquals(LinkStatus.CONNECTING, h.view.status)
        assertEquals("headset", h.view.selected?.address)
    }

    @Test
    fun rejectedAndFailedWritesDoNotConsumeARepeatedEventFrame() {
        val h = Harness()
        h.connect()
        h.session.press(WireProtocol.Event.CENTER)
        h.io.rejectWrite = true
        h.session.tick(0)
        assertTrue(h.io.frames.isEmpty())
        h.io.rejectWrite = false
        h.session.tick(16)
        h.complete(success = false)
        for (index in 2..7) {
            h.session.tick(index * 16L)
            h.complete()
        }
        assertEquals(List(7) { 1 }, h.io.frames.map { it[15].toInt() })
        h.session.tick(128)
        assertEquals(0, h.io.frames.last()[15].toInt())
    }

    @Test
    fun repeatedWriteRejectionsAndFailuresReconnectInsteadOfDisplayingADeadLink() {
        val rejected = Harness()
        rejected.connect()
        rejected.io.rejectWrite = true
        for (now in 0L..80L step 16) rejected.session.tick(now)
        assertEquals(LinkStatus.SCANNING, rejected.view.status)
        assertTrue(rejected.io.frames.isEmpty())

        val failed = Harness()
        failed.connect()
        for (now in 0L..64L step 16) {
            failed.session.tick(now)
            failed.complete(success = false)
        }
        assertEquals(5, failed.io.frames.size)
        failed.session.tick(80)
        assertEquals(LinkStatus.SCANNING, failed.view.status)
    }

    @Test
    fun publicWireCodecRejectsValuesOutsideTheWireWidth() {
        assertThrows(IllegalArgumentException::class.java) {
            WireProtocol.Control(sequence = 0, steering = 32768)
        }
        assertThrows(IllegalArgumentException::class.java) {
            WireProtocol.Control(sequence = 65536)
        }
        assertThrows(IllegalArgumentException::class.java) {
            WireProtocol.Control(sequence = 1, eventSequence = -1)
        }
    }

    private fun advertisement(code: String, version: Int = 1): ByteArray =
        byteArrayOf(version.toByte()) + code.toByteArray(Charsets.US_ASCII)

    private fun sequence(frame: ByteArray): Int =
        (frame[2].toInt() and 0xff) or ((frame[3].toInt() and 0xff) shl 8)

    private inner class Harness(rememberedHeadset: RememberedHeadset? = null) {
        val io = FakeIo(rememberedHeadset)
        var view = ControllerView(LinkStatus.STOPPED, null, emptyList())
        val session = ControllerSession(io) { view = it }

        fun connect() {
            session.start()
            session.onAdvertisement("headset", -70, advertisement("0123"), null)
            session.chooseDevice("headset")
            session.onConnected()
            session.onServicesDiscovered(true)
        }

        fun complete(success: Boolean = true) {
            io.writing = false
            session.onControlWritten(success)
        }
    }

    private class FakeIo(private var remembered: RememberedHeadset?) : ControllerIo {
        val calls = mutableListOf<String>()
        val frames = mutableListOf<ByteArray>()
        var writing = false
        var rejectWrite = false

        override fun startScan(): Boolean = calls.add("scan")
        override fun stopScan() { calls.add("stopScan") }
        override fun connect(address: String): Boolean = calls.add("connect:$address")
        override fun disconnect() {
            calls.add("disconnect")
            writing = false
        }
        override fun discoverServices(): Boolean = calls.add("discover")
        override fun requestHighPriority() { calls.add("priority") }

        override fun writeControl(packet: ByteArray): Boolean {
            assertFalse(writing)
            if (rejectWrite) return false
            writing = true
            frames.add(packet.copyOf())
            return true
        }

        override fun rememberedHeadset(): RememberedHeadset? = remembered
        override fun remember(headset: RememberedHeadset?) {
            remembered = headset
            calls.add("remember:${headset?.address}")
        }

        fun connectionCalls(): List<String> = calls.filter { it !in setOf("scan", "stopScan", "disconnect") }
    }
}
