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
        val fixture = wireVectors()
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
            val expected = wireBytes(row["hex"] as String)
            assertArrayEquals(expected, WireProtocol.encodeControl(input))
        }
    }

    @Test
    fun hostCommandsAndStateMatchSharedWireVectors() {
        val fixture = wireVectors()
        val uuids = fixture["uuids"] as Map<*, *>
        assertEquals(WireProtocol.hostCommandUuid.toString(), uuids["3"])
        assertEquals(WireProtocol.hostStateUuid.toString(), uuids["4"])
        for (value in fixture["command"] as List<*>) {
            val row = value as Map<*, *>
            val opcode = WireProtocol.HostCommandCode.entries.first { it.wireValue == row["opcode"] }
            val command = WireProtocol.encodeHostCommand(
                sequence = row["sequence"] as Int,
                opcode = opcode,
                parameter = row["parameter"] as Int,
                reserved = row["reserved"].toString().toUInt(),
            )
            assertArrayEquals(wireBytes(row["hex"] as String), command)
        }
        for (value in fixture["state"] as List<*>) {
            val row = value as Map<*, *>
            val expected = WireProtocol.HostState(
                sequence = row["sequence"] as Int,
                phase = WireProtocol.HostPhase.entries.first { it.wireValue == row["phase"] },
                subject = row["subject"] as Int,
                mode = WireProtocol.FlightMode.entries.first { it.wireValue == row["mode"] },
                ipdMm = row["ipd_mm"] as Int,
                distortion = row["distortion"] as Int,
                countdown = row["countdown"] as Int,
                flags = row["flags"] as Int,
                vehicle = row["vehicle"] as Int,
                interaction = WireProtocol.Interaction.entries.first { it.wireValue == row["interaction"] },
            )
            assertEquals(expected, WireProtocol.decodeHostState(wireBytes(row["hex"] as String)))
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
        h.tick(10)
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
        h.tick(0)
        h.session.onAdvertisement("private-b", -40, advertisement("0123"), null)
        h.tick(500)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.session.onAdvertisement("headset", -80, advertisement("0123"), null)
        assertEquals("headset", h.view.selected?.address)

        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        h.session.onDisconnected()
        h.session.onAdvertisement("private-c", -50, advertisement("0123"), null)
        h.tick(600)
        h.tick(1100)
        assertEquals("private-c", h.view.selected?.address)
    }

    @Test
    fun automaticConnectionAndDiscoveryFailuresWaitBeforeRestartingTheScan() {
        val h = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
        h.session.start()
        h.io.allowConnect = false
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.tick(6_999)
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        assertEquals(1, h.io.calls.count { it == "scan" })
        assertEquals(1, h.io.calls.count { it == "connect:saved" })

        h.tick(7_000)
        h.io.allowConnect = true
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        h.session.onDisconnected()
        h.tick(13_999)
        assertEquals(2, h.io.calls.count { it == "scan" })

        h.tick(14_000)
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        h.session.onConnected()
        h.session.onDisconnected()
        h.tick(20_999)
        assertEquals(3, h.io.calls.count { it == "scan" })

        h.tick(21_000)
        h.io.allowDiscover = false
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        h.session.onConnected()
        h.tick(27_999)
        assertEquals(4, h.io.calls.count { it == "scan" })

        h.tick(28_000)
        h.io.allowDiscover = true
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        assertEquals(5, h.io.calls.count { it == "scan" })
        assertEquals(LinkStatus.CONNECTED, h.view.status)
    }

    @Test
    fun missingConnectionOrDiscoveryCallbackReleasesGattAndRetryAcceptsTouches() {
        for (stalled in listOf(LinkStatus.CONNECTING, LinkStatus.DISCOVERING)) {
            val h = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
            h.session.start()
            h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
            if (stalled == LinkStatus.DISCOVERING) h.session.onConnected()
            assertEquals(stalled, h.view.status)
            val disconnects = h.io.calls.count { it == "disconnect" }
            h.tick(12_000)
            assertEquals(LinkStatus.SCANNING, h.view.status)
            assertEquals(disconnects + 1, h.io.calls.count { it == "disconnect" })

            h.tick(19_000)
            h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
            h.session.onConnected()
            h.session.onServicesDiscovered(true, parentSupported = true)
            h.tick(19_000)
            h.completeSubscription()
            h.tick(19_016)
            h.completeStateRead(hostState(0, phase = 1, subject = 4))
            h.touch(1, Pedal.BRAKE, at = 31_000)
            h.touch(1, null)
            h.tick(31_000)
            assertEquals(LinkStatus.CONNECTED, h.view.status)
            assertArrayEquals(wireBytes("0100070000000000"), h.io.commands.single())
        }
    }

    @Test
    fun manualDiscoveryTimeoutShowsRecoveryAndLeavesTheGameUnremembered() {
        val h = Harness()
        h.session.start()
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.chooseDevice("headset")
        h.session.onConnected()
        h.tick(4_000)
        assertEquals(LinkStatus.BLUETOOTH_UNRESPONSIVE, h.view.status)
        assertNull(h.io.rememberedHeadset())
        h.session.retry()
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        assertEquals("headset", h.view.nearby.single().address)
    }

    @Test
    fun repeatedSetupFailuresStopReconnectingUntilRetry() {
        val h = Harness(RememberedHeadset("saved", "AB01"))
        h.session.start()
        repeat(3) { attempt ->
            val start = attempt * 12_000L
            h.tick(start)
            h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
            h.session.onConnected()
            if (attempt == 1) {
                h.session.onServicesDiscovered(true, parentSupported = true)
                h.tick(start)
                h.completeSubscription()
                h.tick(start + 16)
                h.completeStateRead(null, success = false)
            }
            h.tick(start + 4_000)
            assertTrue(h.io.frames.isEmpty())
        }
        h.tick(60_000)
        assertEquals(LinkStatus.BLUETOOTH_UNRESPONSIVE, h.view.status)
        h.session.retry()
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        h.session.onConnected()
        h.tick(64_000)
        assertEquals(LinkStatus.SCANNING, h.view.status)
    }

    @Test
    fun stoppingDuringAnAutomaticConnectionBackoffCancelsTheRestart() {
        val h = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
        h.session.start()
        h.session.onAdvertisement("saved", -70, advertisement("AB01"), null)
        h.session.onDisconnected()
        h.session.stop()
        h.tick(7_000)
        assertEquals(LinkStatus.STOPPED, h.view.status)
        assertEquals(1, h.io.calls.count { it == "scan" })
    }

    @Test
    fun staleSameCodeAddressExpiresWhileCurrentAddressRemainsAvailable() {
        val h = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
        h.session.start()
        h.session.onAdvertisement("expired-address", -55, advertisement("AB01"), null)
        h.tick(200)
        h.session.onAdvertisement("current-address", -40, advertisement("AB01"), null)
        h.tick(1_000)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        assertEquals(listOf("current-address", "expired-address"), h.view.nearby.map { it.address })

        h.tick(2_950)
        h.session.onAdvertisement("current-address", -40, advertisement("AB01"), null)
        h.tick(3_000)
        assertEquals(listOf("current-address"), h.view.nearby.map { it.address })
        h.tick(3_399)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.tick(3_400)
        assertEquals("current-address", h.view.selected?.address)
        assertEquals(LinkStatus.CONNECTING, h.view.status)
    }

    @Test
    fun manualAttemptWithRememberedCodeAndAutomaticIncompatibilityStayFailed() {
        val manual = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
        manual.session.start()
        manual.session.onAdvertisement("rotated", -55, advertisement("AB01"), null)
        manual.session.chooseDevice("rotated")
        manual.session.onDisconnected()
        manual.tick(7_000)
        assertEquals(LinkStatus.CONNECTION_FAILED, manual.view.status)
        assertEquals(1, manual.io.calls.count { it == "scan" })

        val incompatible = Harness(rememberedHeadset = RememberedHeadset("saved", "AB01"))
        incompatible.session.start()
        incompatible.session.onAdvertisement("saved", -55, advertisement("AB01"), null)
        incompatible.session.onConnected()
        incompatible.session.onServicesDiscovered(false)
        incompatible.tick(7_000)
        assertEquals(LinkStatus.CONNECTION_FAILED, incompatible.view.status)
        assertEquals(1, incompatible.io.calls.count { it == "scan" })
    }

    @Test
    fun incompatibleServicesNeverEnterReadyOrRememberTheHeadset() {
        val h = Harness()
        h.session.start()
        h.session.onAdvertisement("candidate", -60, advertisement("BEBE"), null)
        h.session.chooseDevice("candidate")
        h.session.onConnected()
        h.session.onServicesDiscovered(false)
        h.tick(0)
        assertEquals(LinkStatus.CONNECTION_FAILED, h.view.status)
        assertNull(h.io.rememberedHeadset())
        assertTrue(h.io.frames.isEmpty())
        assertFalse(h.io.calls.contains("priority"))
    }

    @Test
    fun heartbeatsUseOneSlotAndWatchdogDropsTheStalledGattBeforeReconnecting() {
        val h = Harness()
        h.connect()
        h.tick(0)
        assertEquals(listOf(0), h.io.frames.map(::sequence))
        h.complete()
        h.tick(79)
        assertEquals(1, h.io.frames.size)
        h.tick(80)
        assertEquals(listOf(0, 1), h.io.frames.map(::sequence))
        h.session.press(WireProtocol.Event.CENTER)
        for (time in 81L..159L) h.tick(time)
        assertEquals(2, h.io.frames.size)
        h.tick(160)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        assertEquals(listOf("disconnect", "scan"), h.io.calls.takeLast(2))
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        h.tick(161)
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
            h.tick(now)
            h.tick(now + 1)
            assertEquals(index + 1, h.io.frames.size)
            h.complete()
        }
        assertEquals((0..11).toList(), h.io.frames.map(::sequence))
        assertEquals(List(6) { 1 } + List(6) { 2 }, h.io.frames.map { it[14].toInt() })
        assertEquals(List(6) { 1 } + List(6) { 2 }, h.io.frames.map { it[15].toInt() })
        h.tick(192)
        assertEquals(0, h.io.frames.last()[15].toInt())
        assertEquals(0, h.io.frames.last()[1].toInt())
    }

    @Test
    fun calibratedTiltReplacesTheHeartbeatWithSixtyHertzControlFrames() {
        val h = Harness()
        h.connect()
        h.tick(0)
        h.complete()
        h.session.updateTilt(TiltInput(12_345, -23_456))

        var nowMs = 5L
        repeat(60) { index ->
            assertEquals(5 + (index * 1_000L + 59) / 60, nowMs)
            val nextDelayMs = checkNotNull(h.tick(nowMs))
            val control = WireProtocol.Control(
                sequence = index + 1,
                flags = 3,
                steering = 12_345,
                pitch = -23_456,
                eventSequence = if (index == 0) 0 else 1,
                event = if (index in 1..6) WireProtocol.Event.CENTER else WireProtocol.Event.NONE,
            )
            assertEquals(index + 2, h.io.frames.size)
            assertArrayEquals(WireProtocol.encodeControl(control), h.io.frames.last())
            h.complete()
            if (index == 0) {
                h.session.press(WireProtocol.Event.CENTER)
                assertEquals(nextDelayMs - 1, h.tick(nowMs + 1))
                assertEquals(2, h.io.frames.size)
            }
            nowMs += nextDelayMs
        }
        assertEquals(1_005L, nowMs)
    }

    @Test
    fun stalledTiltWriteDropsIntermediateInputAndSkipsMissedDeadlines() {
        val h = Harness()
        h.connect()
        h.session.updateTilt(TiltInput(100, 200))
        assertEquals(17L, h.tick(0))
        h.session.updateTilt(TiltInput(300, 400))
        assertEquals(17L, h.tick(17))
        h.session.updateTilt(TiltInput(-12_345, 5_432))
        assertEquals(16L, h.tick(34))
        h.complete()

        assertEquals(15L, h.tick(35))
        assertEquals(1, h.io.frames.size)
        assertEquals(17L, h.tick(50))
        val latest = WireProtocol.Control(sequence = 1, flags = 3, steering = -12_345, pitch = 5_432)
        assertArrayEquals(WireProtocol.encodeControl(latest), h.io.frames.last())
        h.complete()

        assertEquals(18L, h.tick(82))
        h.complete()
        assertEquals(16L, h.tick(84))
        assertEquals(3, h.io.frames.size)

        h.session.updateTilt(null)
        assertEquals(16L, h.tick(84))
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 3)), h.io.frames.last())
        h.complete()
        h.session.updateTilt(TiltInput(12_345, -5_432))
        h.tick(85)
        assertEquals(3, h.io.frames.last()[1].toInt())
        h.session.onDisconnected()
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        assertEquals(16L, h.tick(86))
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 0)), h.io.frames.last())
    }

    @Test
    fun selectionTapsChooseThenStartAndSwipesNeverStartEvenWhenReturningToOrigin() {
        val h = Harness()
        h.connectParent(hostState(0, phase = 1, subject = 4))
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 71)
        h.tick(0)
        assertArrayEquals(wireBytes("01000000000000000000000000000000"), h.io.frames.single())
        h.touch(7, Pedal.ACCELERATE)
        h.touch(7, null)
        h.tick(10)
        assertTrue(h.io.commands.isEmpty())
        h.complete()
        h.tick(17)
        assertArrayEquals(wireBytes("0100050000000000"), h.io.commands.single())
        h.completeCommand()
        h.session.onHostStateChanged(hostState(1, phase = 1, subject = 0))
        h.touch(7, Pedal.ACCELERATE, x = 365f)
        h.session.movePedal(7, 300f, 3f)
        h.touch(7, null, x = 365f)
        h.tick(34)
        assertArrayEquals(wireBytes("01010a0000000000"), h.io.commands.last())
        h.completeCommand()
        h.touch(1, Pedal.BRAKE, x = 30f)
        h.touch(1, null, x = 100f)
        h.tick(51)
        assertArrayEquals(wireBytes("01020a0100000000"), h.io.commands.last())
        h.completeCommand()
        h.touch(1, Pedal.ACCELERATE)
        h.touch(1, null)
        h.tick(68)
        assertArrayEquals(wireBytes("0103070000000000"), h.io.commands.last())
        h.completeCommand()
        h.touch(1, Pedal.BRAKE)
        h.touch(1, null)
        h.tick(85)
        assertArrayEquals(wireBytes("0104050400000000"), h.io.commands.last())
        h.completeCommand()
        h.session.onHostStateChanged(hostState(2, phase = 1, subject = 4))
        h.touch(1, Pedal.BRAKE)
        h.touch(1, null)
        h.tick(102)
        assertArrayEquals(wireBytes("0105070000000000"), h.io.commands.last())
        assertEquals(6, h.io.commands.size)
    }

    @Test
    fun flippingDuringSelectionPreservesTapsAndTheOriginalSwipeDirection() {
        val h = Harness()
        h.connectParent(hostState(0, phase = 1, subject = 4))
        h.touch(1, Pedal.BRAKE, x = 150f, y = 180f)
        h.session.flipPads(800f, 360f)
        h.touch(1, null, x = 650f, y = 180f)
        h.tick(0)
        assertArrayEquals(wireBytes("0100070000000000"), h.io.commands.single())
        h.completeCommand()

        h.touch(1, Pedal.ACCELERATE, x = 500f, y = 180f)
        h.session.flipPads(800f, 360f)
        h.touch(1, null, x = 225f, y = 180f)
        h.tick(17)
        assertArrayEquals(wireBytes("01010a0100000000"), h.io.commands.last())
    }

    @Test
    fun flippingKeepsHeldGearAndTravelDirectionUntilTheNextPress() {
        val h = Harness()
        h.connectParent(hostState(0, subject = 4))
        h.touch(1, Pedal.ACCELERATE, x = 620f, y = 240f)
        h.session.movePedal(1, 620f, 200f)
        assertEquals(Gear.FAST, h.session.gear)
        h.session.flipPads(800f, 360f)
        h.session.movePedal(1, 180f, 160f)
        h.tick(0)
        assertArrayEquals(wireBytes("ff7f00000500"), h.io.frames.single().copyOfRange(8, 14))
        h.complete()
        h.session.movePedal(1, 180f, 210f)
        assertEquals(Gear.MAX, h.session.gear)
        h.touch(1, null, x = 180f, y = 210f)
        assertFalse(h.session.isHeld(Pedal.ACCELERATE))

        h.touch(1, Pedal.ACCELERATE, x = 620f, y = 240f)
        h.session.movePedal(1, 620f, 200f)
        assertEquals(Gear.FAST, h.session.gear)
    }

    @Test
    fun menuTransitionsInvalidatePendingTapsAndRefuseContactsUntilFreshDown() {
        val h = Harness()
        h.connectParent(hostState(0, phase = 1, subject = 4))
        h.tick(0)
        h.touch(3, Pedal.BRAKE)
        h.touch(3, null)
        h.touch(4, Pedal.ACCELERATE)
        h.session.onHostStateChanged(hostState(1, phase = 2, subject = 4))
        h.touch(4, null)
        h.complete()
        h.tick(80)
        assertTrue(h.io.commands.isEmpty())
        assertEquals(0, h.io.frames.last()[1].toInt())
        h.complete()
        h.touch(2, Pedal.ACCELERATE)
        h.session.onHostStateChanged(hostState(2, subject = 4))
        h.touch(9, Pedal.BRAKE, setOf(2))
        h.tick(160)
        assertEquals(0, h.io.frames.last()[12].toInt())
        h.complete()
        h.touch(2, Pedal.ACCELERATE)
        h.tick(177)
        assertEquals(1, h.io.frames.last()[12].toInt())
        h.complete()
        h.session.onHostStateChanged(hostState(3, phase = 4, subject = 4))
        h.tick(194)
        assertArrayEquals(wireBytes("01000400000000000000000000000000"), h.io.frames.last())
    }

    @Test
    fun drivingGearsUseTravelFromEachPressAndBrakeStillWins() {
        val h = Harness()
        h.connectParent(hostState(0, subject = 4))
        h.touch(6, Pedal.ACCELERATE, y = 240f)
        for ((index, pair) in listOf(
            240f to "ff7f00000100", 208f to "ff7f00000500", 156f to "ff7f00000900",
            272f to "008000000100", 240f to "ff7f00000100",
        ).withIndex()) {
            h.session.movePedal(6, 5f, pair.first)
            h.tick(index * 17L)
            assertArrayEquals(wireBytes(pair.second), h.io.frames.last().copyOfRange(8, 14))
            h.complete()
        }
        h.touch(2, Pedal.BRAKE, setOf(6), at = 300)
        h.tick(300)
        assertArrayEquals(wireBytes("0000ff7f03000000"), h.io.frames.last().copyOfRange(8, 16))
        h.complete()
        h.touch(2, null, setOf(6))
        h.touch(6, null)
        h.touch(4, Pedal.ACCELERATE, y = 100f)
        h.tick(317)
        assertArrayEquals(wireBytes("ff7f00000100"), h.io.frames.last().copyOfRange(8, 14))
    }

    @Test
    fun fiveSpeedPedalSendsEachGearAtItsThresholdAndKeepsReverseAndBrakePriority() {
        val h = Harness()
        h.connectParent(wireBytes("01000304024001001d010000"))
        h.touch(6, Pedal.ACCELERATE, y = 128f)
        for ((index, pair) in listOf(
            0f to "ff7f00000100", 31.9f to "ff7f00000100",
            32f to "ff7f00001100", 57.5f to "ff7f00001100",
            57.6f to "ff7f00000500", 83.1f to "ff7f00000500",
            83.2f to "ff7f00002100", 108.7f to "ff7f00002100",
            108.8f to "ff7f00000900", -32f to "008000000100", 90f to "ff7f00002100",
        ).withIndex()) {
            h.session.movePedal(6, 0f, 128f - pair.first)
            h.tick(index * 17L)
            assertArrayEquals("Travel ${pair.first} dp", wireBytes(pair.second), h.io.frames.last().copyOfRange(8, 14))
            h.complete()
        }
        h.touch(2, Pedal.BRAKE, setOf(6), at = 300)
        h.tick(300)
        assertArrayEquals(wireBytes("0000ff7f0300"), h.io.frames.last().copyOfRange(8, 14))
        h.complete()
        h.touch(2, null, setOf(6))
        h.tick(317)
        assertArrayEquals(wireBytes("ff7f00002100"), h.io.frames.last().copyOfRange(8, 14))
    }

    @Test
    fun switchingToThreeGearsOrAnOlderHostDropsTheHeldGearAndRestoresFast() {
        for (legacy in listOf(false, true)) {
            val h = Harness()
            h.connectParent(wireBytes("010003040240010010000400"))
            h.touch(1, Pedal.ACCELERATE, y = 180f)
            h.session.movePedal(1, 0f, 140f)
            h.tick(0)
            assertEquals(17, h.io.frames.single()[12].toInt())
            h.complete()
            if (legacy) {
                h.session.onDisconnected()
                h.connect()
            } else {
                h.session.onHostStateChanged(wireBytes("010103040240010000000400"))
            }
            h.session.movePedal(1, 0f, 60f)
            h.tick(17)
            assertArrayEquals(wireBytes("000000000000"), h.io.frames.last().copyOfRange(8, 14))
            h.complete()
            h.touch(2, Pedal.ACCELERATE, y = 180f)
            h.session.movePedal(2, 0f, 140f)
            h.tick(34)
            assertArrayEquals(wireBytes("ff7f00000500"), h.io.frames.last().copyOfRange(8, 14))
        }
    }

    @Test
    fun workUsesFreshReadyTapsAndDistinguishesToolTapsFromHoldsAndBusy() {
        val h = Harness()
        h.connectParent(hostState(0, subject = 4))
        h.touch(0, Pedal.ACCELERATE)
        h.session.onHostStateChanged(hostState(1, subject = 4, interaction = 1))
        h.touch(0, null)
        h.tick(0)
        assertArrayEquals(wireBytes("01000000000000000000000000000000"), h.io.frames.single())
        h.complete()
        h.touch(1, Pedal.BRAKE)
        h.touch(1, null)
        h.tick(16)
        assertArrayEquals(wireBytes("01000c0000000000"), h.io.commands.single())
        h.completeCommand()
        h.touch(2, Pedal.ACCELERATE)
        h.touch(2, null)
        h.tick(32)
        assertArrayEquals(wireBytes("01010b0000000000"), h.io.commands.last())
        h.session.onHostStateChanged(hostState(2, subject = 4, interaction = 2))
        h.completeCommand()
        h.touch(2, Pedal.ACCELERATE, at = 40)
        h.touch(2, null, at = 264)
        h.tick(264)
        assertArrayEquals(wireBytes("01020b0000000000"), h.io.commands.last())
        h.completeCommand()
        h.touch(2, Pedal.ACCELERATE, at = 300)
        h.tick(300)
        assertEquals(0, h.io.frames.last()[1].toInt())
        h.complete()
        h.tick(525)
        assertArrayEquals(wireBytes("ff7f000001000000"), h.io.frames.last().copyOfRange(8, 16))
        h.complete()
        h.touch(0, Pedal.BRAKE, setOf(2))
        h.tick(542)
        assertArrayEquals(wireBytes("0000ff7f03000000"), h.io.frames.last().copyOfRange(8, 16))
        h.complete()
        h.session.onHostStateChanged(hostState(3, subject = 4, interaction = 3))
        h.touch(8, Pedal.ACCELERATE)
        h.tick(560)
        assertEquals(0, h.io.frames.last()[1].toInt())
        h.complete()
        h.tick(640)
        assertEquals(6, h.io.frames.size)
        assertEquals(3, h.io.commands.size)
    }

    @Test
    fun failedWorkWriteDoesNotRetryAfterReturningToDriving() {
        val h = Harness()
        h.connectParent(hostState(0, subject = 4, interaction = 1))
        h.touch(1, Pedal.ACCELERATE)
        h.touch(1, null)
        h.tick(0)
        assertArrayEquals(wireBytes("01000b0000000000"), h.io.commands.single())
        h.session.onHostStateChanged(hostState(1, subject = 4))
        h.completeCommand(success = false)
        h.tick(17)
        assertEquals(1, h.io.commands.size)
        assertEquals(0, h.io.frames.single()[12].toInt())
    }

    @Test
    fun movingFromOneHeldPedalToAnotherDoesNotRearmCalibration() {
        val h = Harness()
        h.connectParent(hostState(0, subject = 4))
        h.touch(1, Pedal.ACCELERATE)
        h.touch(2, Pedal.BRAKE, setOf(1), at = 300)
        h.touch(1, null, setOf(2), at = 330)
        h.touch(3, Pedal.ACCELERATE, setOf(2), at = 360)
        h.tick(360)
        assertArrayEquals(wireBytes("01010000000000000000ff7f03000000"), h.io.frames.single())
    }

    @Test
    fun simultaneousHoldsSendNeutralProgressThenRezeroAndRepeatOneCalibration() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GRAVITY
        h.connectParent(hostState(0, subject = 4, interaction = 4))
        assertTrue(h.session.startMotion())
        val sample = checkNotNull(h.io.tiltSample)
        sample(floatArrayOf(1f, 0f, 0f), 90, 0)
        val grip = floatArrayOf(1f, 1f, 0f)
        h.touch(3, Pedal.ACCELERATE)
        h.touch(4, Pedal.BRAKE, setOf(3), at = 200)
        for (index in 0..9) {
            val now = 200L + index * 500L
            sample(grip, 90, now * 1_000_000L)
            h.tick(now)
            val packet = WireProtocol.Control(index, flags = (index + 1) shl 4)
            assertArrayEquals(WireProtocol.encodeControl(packet), h.io.frames.last())
            h.complete()
        }
        sample(grip, 90, 5_199_000_000L)
        var nextSend = 5_199 + checkNotNull(h.tick(5_199))
        assertEquals(0, h.io.frames.last()[15].toInt())
        h.complete()
        for (i in 1..7) {
            nextSend += checkNotNull(h.tick(nextSend))
            val packet = h.io.frames.last()
            assertEquals(0, packet[1].toInt())
            assertEquals(1, packet[14].toInt())
            assertEquals(if (i <= 6) 6 else 0, packet[15].toInt())
            h.complete()
        }
        assertEquals(TiltInput(0, 0), h.tiltInputs.last())
        h.touch(4, null, setOf(3))
        h.tick(5_335)
        assertEquals(0, h.io.frames.last()[1].toInt())
        h.complete()
        h.touch(3, null)
        sample(grip, 90, 5_350_000_000L)
        h.tick(5_352)
        assertEquals(3, h.io.frames.last()[1].toInt())
        assertArrayEquals(ByteArray(10), h.io.frames.last().copyOfRange(4, 14))
    }

    @Test
    fun workKeepsTheFiveSecondGripCalibrationWithoutSendingTilt() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GRAVITY
        h.connectParent(hostState(0, subject = 4))
        h.session.startMotion()
        val grip = floatArrayOf(1f, 0.3f, 0f)
        val turned = floatArrayOf(1f, 2f, 1f)
        val sample = checkNotNull(h.io.tiltSample)
        sample(floatArrayOf(1f, -1f, 0f), 90, 0)
        h.touch(1, Pedal.BRAKE)
        h.touch(2, Pedal.ACCELERATE, setOf(1), at = 50)
        sample(grip, 90, 5_050_000_000L)
        h.tick(5_050)
        assertEquals(6, h.io.frames.last()[15].toInt())
        h.complete()
        h.touch(2, null, setOf(1))
        h.touch(1, null)
        sample(turned, 90, 5_200_000_000L)
        h.tick(5_200)
        val beforeWork = h.io.frames.last().copyOfRange(4, 8)
        assertFalse(beforeWork.contentEquals(ByteArray(4)))
        h.complete()

        for (interaction in 1..3) {
            val now = 5_200L + interaction * 100L
            h.session.onHostStateChanged(hostState(interaction, subject = 4, interaction = interaction))
            h.session.startMotion()
            checkNotNull(h.io.tiltSample)(turned, 90, now * 1_000_000L)
            h.tick(now)
            assertEquals(0, h.io.frames.last()[1].toInt())
            assertArrayEquals(ByteArray(4), h.io.frames.last().copyOfRange(4, 8))
            h.complete()
        }
        h.session.onHostStateChanged(hostState(4, subject = 4))
        h.session.startMotion()
        val resumed = checkNotNull(h.io.tiltSample)
        resumed(turned, 90, 5_600_000_000L)
        h.tick(5_600)
        val afterWork = h.io.frames.last().copyOfRange(4, 8)
        h.complete()
        resumed(grip, 90, 5_750_000_000L)
        h.tick(5_750)
        assertEquals(3, h.io.frames.last()[1].toInt())
        assertArrayEquals(ByteArray(4), h.io.frames.last().copyOfRange(4, 8))
        assertArrayEquals(beforeWork, afterWork)
    }

    @Test
    fun interruptedCalibrationDoesNotActivateTheRemainingFinger() {
        val h = Harness()
        h.connectParent(hostState(0, subject = 4, interaction = 4))
        h.touch(1, Pedal.BRAKE)
        h.touch(2, Pedal.ACCELERATE, setOf(1), at = 20)
        h.tick(520)
        assertEquals(32, h.io.frames.last()[1].toInt())
        h.complete()
        h.touch(1, null, setOf(2))
        h.tick(5_520)
        assertArrayEquals(wireBytes("01000100000000000000000000000000"), h.io.frames.last())
        h.complete()
        h.session.releaseControls()
        h.touch(2, null)
        h.touch(3, Pedal.ACCELERATE)
        h.tick(5_537)
        assertArrayEquals(wireBytes("0101020000000000ff7f000001000000"), h.io.frames.last())
    }

    @Test
    fun newSingleFingerGestureCannotTakeOffAfterAnInterruptedSwipe() {
        val h = Harness()
        h.connectParent(hostState(0, interaction = 4))
        h.touch(0, Pedal.ACCELERATE, emptySet())
        h.tick(0)
        h.complete()
        h.tick(13_000)
        assertEquals(1, h.io.frames.last()[12].toInt())
        h.complete()
        h.touch(1, Pedal.BRAKE, emptySet())
        h.tick(13_017)
        assertArrayEquals(wireBytes("01010200000000000000ff7f02000000"), h.io.frames.last())
    }

    @Test
    fun aPointerMissingFromTheCurrentTouchCannotCompleteAChord() {
        val h = Harness()
        h.connect()
        h.touch(9, Pedal.ACCELERATE, emptySet())
        h.tick(0)
        h.complete()
        h.touch(1, Pedal.BRAKE, setOf(5))
        h.tick(17)
        assertArrayEquals(wireBytes("01000100000000000000000000000000"), h.io.frames.last())
    }

    @Test
    fun terminalUpReleasesEveryPedalEvenAfterAPointerUpWasLost() {
        val h = Harness()
        h.connect()
        h.touch(0, Pedal.ACCELERATE, emptySet())
        h.touch(1, Pedal.ACCELERATE, setOf(0))
        h.tick(0)
        h.complete()
        h.touch(1, null, emptySet())
        h.tick(17)
        assertArrayEquals(wireBytes("01000100000000000000000000000000"), h.io.frames.last())
    }

    @Test
    fun brakingOverridesHeldAccelerationUntilTheLastBrakePointerLifts() {
        val h = Harness()
        h.connectParent(hostState(0, interaction = 4))
        h.touch(12, Pedal.at(900f, 1000), emptySet())
        assertEquals(17L, h.tick(220))
        assertArrayEquals(wireBytes("0101000000000000ff7f000001000000"), h.io.frames.single())
        h.touch(7, Pedal.at(20f, 1000), setOf(12))
        h.touch(2, Pedal.at(499f, 1000), setOf(12, 7))
        h.tick(237)
        assertEquals(1, h.io.frames.size)
        h.complete()
        h.touch(7, null, setOf(2, 12))
        h.tick(254)
        assertArrayEquals(wireBytes("01010100000000000000ff7f03000104"), h.io.frames.last())
        h.complete()
        h.touch(2, null, setOf(12))
        h.tick(270)
        assertArrayEquals(wireBytes("0101020000000000ff7f000001000104"), h.io.frames.last())
        h.complete()
        h.session.cancelPedals()
        h.tick(286)
        assertArrayEquals(wireBytes("01000300000000000000000000000100"), h.io.frames.last())
    }

    @Test
    fun shortSecondPedalTapsSurviveUntilSixFramesAndExtraFingersDoNotRetrigger() {
        for ((first, second, code) in listOf(
            Triple(Pedal.ACCELERATE, Pedal.BRAKE, 4),
            Triple(Pedal.BRAKE, Pedal.ACCELERATE, 5),
        )) {
            val h = Harness()
            h.connectParent(hostState(0, interaction = 4))
            h.touch(1, first, emptySet())
            h.touch(2, first, setOf(1))
            h.tick(201)
            assertEquals(if (code == 4) 1 else 2, h.io.frames.single()[12].toInt())
            assertEquals(0, h.io.frames.single()[15].toInt())
            h.complete()
            h.touch(3, second, setOf(1, 2))
            h.touch(4, second, setOf(1, 2, 3))
            h.touch(3, null, setOf(1, 2, 4))
            h.touch(4, null, setOf(1, 2))
            for (index in 1..7) {
                h.tick(201 + index * 17L)
                val packet = h.io.frames[index]
                assertEquals(if (code == 4) 1 else 2, packet[12].toInt())
                assertEquals(1, packet[14].toInt())
                assertEquals(if (index <= 6) code else 0, packet[15].toInt())
                h.complete()
            }
            h.touch(5, second, setOf(1, 2))
            h.tick(337)
            assertEquals(3, h.io.frames.last()[12].toInt())
            assertEquals(2, h.io.frames.last()[14].toInt())
            assertEquals(code, h.io.frames.last()[15].toInt())
        }
    }

    @Test
    fun cancellationAndBackgroundDiscardQueuedGesturesEvenAfterTheLastFingerLifted() {
        val h = Harness()
        h.connectParent(hostState(0, interaction = 4))
        h.touch(1, Pedal.ACCELERATE, emptySet())
        h.touch(2, Pedal.BRAKE, setOf(1), at = 220)
        h.touch(2, null, setOf(1))
        h.touch(1, null, emptySet())
        h.session.cancelPedals()
        h.tick(220)
        assertArrayEquals(wireBytes("01000000000000000000000000000100"), h.io.frames.single())
        h.complete()
        h.touch(1, Pedal.BRAKE, emptySet())
        h.touch(2, Pedal.ACCELERATE, setOf(1), at = 440)
        h.session.press(WireProtocol.Event.TOGGLE_PAUSE)
        h.session.pause()
        h.tick(440)
        assertArrayEquals(wireBytes("01000100000000000000000000000300"), h.io.frames.last())
    }

    @Test
    fun wheelAndPedalCombineButOnlyThePedalSurvivesAStalledSensor() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GRAVITY
        h.connect()
        h.session.startMotion()
        val sample = checkNotNull(h.io.tiltSample)
        sample(floatArrayOf(1f, 0f, 0f), 90, 0)
        sample(floatArrayOf(1f, -1f, 0f), 90, 100_000_000)
        h.touch(5, Pedal.BRAKE, emptySet())
        h.tick(100)
        assertArrayEquals(wireBytes("01030000008000000000ff7f02000000"), h.io.frames.single())
        h.complete()
        h.tick(400)
        assertArrayEquals(wireBytes("01010100000000000000ff7f02000000"), h.io.frames.last())
        h.complete()
        h.session.releaseControls()
        h.tick(416)
        assertArrayEquals(wireBytes("01000200000000000000000000000000"), h.io.frames.last())
    }

    @Test
    fun leavingTheWheelDiscardsHeldPedalsAndSettingsStillSendButtonEvents() {
        for (mode in listOf(ControllerMode.OPTIONS, ControllerMode.PARENT)) {
            val h = Harness()
            h.connectParent(hostState(0, interaction = 4))
            h.touch(0, Pedal.ACCELERATE, emptySet())
            h.tick(220)
            h.complete()
            h.touch(1, Pedal.BRAKE, setOf(0))
            h.session.setMode(mode)
            h.touch(1, Pedal.BRAKE, emptySet())
            h.session.press(WireProtocol.Event.CENTER)
            h.tick(236)
            val expected = if (mode == ControllerMode.OPTIONS) "01000100000000000000000000000201"
                else "01000100000000000000000000000100"
            assertArrayEquals(wireBytes(expected), h.io.frames.last())
            h.complete()
            h.session.setMode(ControllerMode.PURE)
            h.tick(320)
            assertEquals(0, h.io.frames.last()[1].toInt())
            h.complete()

            h.touch(2, Pedal.BRAKE, emptySet())
            h.touch(3, Pedal.ACCELERATE, setOf(2), at = 540)
            h.session.onDisconnected()
            h.connect()
            h.tick(556)
            assertArrayEquals(wireBytes("01000000000000000000000000000000"), h.io.frames.last())
        }
    }

    @Test
    fun displayChoiceWaitsForHostConfirmationAndIgnoresLateSelectionUpdates() {
        val h = Harness()
        val stereo = wireBytes("010001040240010020000000")
        h.connectParent(stereo)
        h.session.setMode(ControllerMode.PARENT)
        assertTrue(checkNotNull(h.view.hostState).canSetDisplay)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_SINGLE_VIEW, 1)
        h.tick(0)
        h.complete()
        h.tick(16)
        assertArrayEquals(wireBytes("01000d0100000000"), h.io.commands.single())
        h.completeCommand()
        assertFalse(checkNotNull(h.view.hostState).singleView)

        h.session.onHostStateChanged(wireBytes("010101040240010028000000"))
        h.session.onHostStateChanged(stereo)
        assertTrue(checkNotNull(h.view.hostState).singleView)
        h.session.onHostStateChanged(wireBytes("010202040240010308000000"))
        assertFalse(checkNotNull(h.view.hostState).canSetDisplay)
    }

    @Test
    fun displayFlagChangesKeepThePedalHeldAndUseCenterForTheFollowCamera() {
        val h = Harness()
        h.connectParent(wireBytes("01000304024001000d210000"))
        val singleView = checkNotNull(h.view.hostState)
        assertTrue(singleView.singleView)
        assertEquals(33, singleView.vehicle)
        h.touch(1, Pedal.ACCELERATE)
        h.tick(0)
        assertArrayEquals(wireBytes("0101000000000000ff7f000001000000"), h.io.frames.single())
        h.complete()
        h.session.onHostStateChanged(wireBytes("010103040240010005210000"))
        assertFalse(checkNotNull(h.view.hostState).singleView)
        h.tick(17)
        assertArrayEquals(wireBytes("0101010000000000ff7f000001000000"), h.io.frames.last())
        h.complete()
        h.session.setMode(ControllerMode.PARENT)
        h.session.onHostStateChanged(wireBytes("010203040240010008210000"))
        assertTrue(checkNotNull(h.view.hostState).singleView)
        h.session.sendCommand(WireProtocol.HostCommandCode.CENTER)
        h.tick(34)
        h.complete()
        h.tick(50)
        assertArrayEquals(wireBytes("0100010000000000"), h.io.commands.single())
    }

    @Test
    fun carSelectionAndDrivingStateUseTheVehicleSlotOnTheExistingWireFormat() {
        val h = Harness()
        h.connectParent()
        h.session.onHostStateChanged(wireBytes("010101000040010005000000"))
        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_SUBJECT, 4)
        h.tick(0)
        h.complete()
        h.tick(16)
        assertArrayEquals(wireBytes("0100050400000000"), h.io.commands.single())
        h.completeCommand()
        h.session.onHostStateChanged(wireBytes("010203040240010005000000"))
        val state = checkNotNull(h.view.hostState)
        assertEquals(4, state.subject)
        assertEquals(WireProtocol.FlightMode.REMOTE, state.mode)
        assertEquals(WireProtocol.HostPhase.FLIGHT, state.phase)
    }

    @Test
    fun stalledMotionStopsSteeringAndRecalibratesWhenSamplesResume() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GRAVITY
        h.connect()
        assertTrue(h.session.startMotion())
        val sample = checkNotNull(h.io.tiltSample)
        sample(floatArrayOf(1f, 0f, 0f), 90, 0)
        h.tick(100)
        h.complete()
        sample(floatArrayOf(1f, 1f, 0f), 90, 100_000_000)
        h.tick(200)
        h.complete()
        sample(floatArrayOf(1f, 1f, 0f), 90, 200_000_000)
        h.tick(499)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(2, 3, 32_767)), h.io.frames.last())
        h.complete()

        h.tick(500)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(3)), h.io.frames.last())
        assertNull(h.tiltInputs.last())
        h.complete()
        sample(floatArrayOf(1f, -1f, 0f), 90, 510_000_000)
        h.tick(510)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(4, 3)), h.io.frames.last())
    }

    @Test
    fun sensorFallbackConvertsRawSamplesAndStopsSendingTilt() {
        for (source in listOf(TiltSource.GRAVITY, TiltSource.ACCELEROMETER)) {
            val h = Harness()
            h.io.availableTilt = source
            h.connect()
            assertTrue(h.session.startMotion())
            assertTrue(h.session.startMotion())
            assertEquals(TiltSource.entries.take(source.ordinal + 1), h.io.tiltAttempts)

            val sample = checkNotNull(h.io.tiltSample)
            sample(floatArrayOf(0f, 0f, 1f), 90, 0)
            sample(floatArrayOf(0f, 0f, 1f), 90, 10_000_000)
            sample(floatArrayOf(0f, 1f, 1f), 90, 1_000_000_000)
            assertEquals(listOf(TiltInput(0, 0), TiltInput(32_767, 0)), h.tiltInputs)
            h.tick(0)
            val active = WireProtocol.Control(sequence = 0, flags = 3, steering = 32_767)
            assertArrayEquals(WireProtocol.encodeControl(active), h.io.frames.last())
            h.complete()

            h.session.releaseControls()
            assertNull(h.io.tiltSample)
            assertTrue(h.session.startMotion())
            sample(floatArrayOf(0f, 1f, 1f), 90, 2_000_000_000)
            assertEquals(listOf(TiltInput(0, 0), TiltInput(32_767, 0), null), h.tiltInputs)
            assertEquals(16L, h.tick(1))
            assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 1)), h.io.frames.last())
            h.session.onDisconnected()
            assertNull(h.io.tiltSample)
        }
    }

    @Test
    fun backgroundSendsOneNeutralAfterThePendingWriteAndSleepsUntilFreshInput() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GRAVITY
        h.connectParent()
        assertTrue(h.session.startMotion())
        val sample = checkNotNull(h.io.tiltSample)
        sample(floatArrayOf(1f, 0f, 0f), 90, 0)
        sample(floatArrayOf(1f, -1f, 0f), 90, 100_000_000)
        h.touch(1, Pedal.ACCELERATE)
        h.tick(100)
        assertEquals(1, h.io.frames.single()[12].toInt())
        val linkCalls = h.io.calls.toList()

        h.session.pause()
        assertNull(h.io.tiltSample)
        assertFalse(h.session.isHeld(Pedal.ACCELERATE))
        assertEquals(16L, h.tick(101))
        assertEquals(1, h.io.frames.size)
        h.complete()
        assertEquals(16L, h.tick(101))
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(1)), h.io.frames.last())
        h.complete()
        assertNull(h.tick(102))
        assertFalse(h.session.startMotion())
        h.touch(1, Pedal.ACCELERATE)
        sample(floatArrayOf(1f, 1f, 0f), 90, 110_000_000)
        h.session.pause()
        assertNull(h.tick(10_000))
        assertEquals(2, h.io.frames.size)

        h.session.start()
        assertEquals(linkCalls, h.io.calls)
        assertEquals(LinkStatus.CONNECTED, h.view.status)
        assertTrue(h.session.startMotion())
        checkNotNull(h.io.tiltSample)(floatArrayOf(1f, 1f, 0f), 90, 10_001_000_000)
        h.tick(10_001)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(2, flags = 3)), h.io.frames.last())
        h.complete()
        h.touch(2, Pedal.BRAKE)
        h.tick(10_018)
        assertEquals(2, h.io.frames.last()[12].toInt())
    }

    @Test
    fun backgroundDiscardsQueuedActionsButKeepsThePanelAndHostUpdates() {
        val h = Harness()
        h.connectParent()
        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.CENTER)
        h.tick(0)
        h.session.pause()
        h.complete()
        h.session.returnToSelection()
        h.session.onHostStateChanged(hostState(sequence = 1, phase = 4))
        assertNull(h.tick(16))
        assertTrue(h.io.commands.isEmpty())
        assertNull(h.tick(64))
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(0)), h.io.frames.single())
        h.session.start()
        assertEquals(ControllerMode.PARENT, h.view.mode)
        assertEquals(WireProtocol.HostPhase.PAUSE, h.view.hostState?.phase)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_PAUSE, 0)
        h.tick(80)
        assertTrue(h.io.commands.isEmpty())
        h.complete()
        h.tick(96)
        assertArrayEquals(wireBytes("0100020000000000"), h.io.commands.single())
    }

    @Test
    fun backgroundCompletesSetupAndKeepsTheSubscriptionWithoutPolling() {
        val h = Harness()
        h.connect(parentSupported = true)
        h.tick(0)
        h.session.pause()
        assertEquals(16L, h.tick(1))
        h.completeSubscription()
        h.tick(2)
        h.completeStateRead(hostState(0))
        h.tick(3)
        h.complete()
        assertEquals(LinkStatus.CONNECTED, h.view.status)
        assertNull(h.tick(4))
        h.session.onHostStateChanged(hostState(1, phase = 4))
        assertNull(h.tick(8_000))
        assertEquals(WireProtocol.HostPhase.PAUSE, h.view.hostState?.phase)
        assertEquals(listOf("subscribe", "read", "control"), h.io.gattCalls)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(0)), h.io.frames.single())
    }

    @Test
    fun backgroundedScansAndLostLinksOnlyResumeDiscoveryOnReturn() {
        val scanning = Harness(RememberedHeadset("headset", "0123")).apply {
            session.start()
            session.pause()
        }
        val disconnected = Harness().apply {
            connect()
            session.pause()
            session.onDisconnected()
        }
        val stalled = Harness().apply {
            connect()
            session.pause()
            tick(0)
            tick(80)
        }
        val stalledSetup = Harness().apply {
            connect(parentSupported = true)
            tick(0)
            session.pause()
            tick(1_000)
        }
        for (h in listOf(scanning, disconnected, stalled, stalledSetup)) {
            assertNull(h.tick(10_000))
            h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
            assertEquals(LinkStatus.STOPPED, h.view.status)
            assertEquals(1, h.io.calls.count { it == "scan" })
            h.session.start()
            h.session.start()
            assertEquals(2, h.io.calls.count { it == "scan" })
            h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
            assertEquals(LinkStatus.CONNECTING, h.view.status)
        }
    }

    @Test
    fun stoppingClosesTheLinkAndTheNextSessionKeepsTheLastSuccessfulHeadset() {
        val h = Harness()
        h.connect()
        h.tick(0)
        h.session.stop()
        assertEquals(LinkStatus.STOPPED, h.view.status)
        for (time in 1L..200L) h.tick(time)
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
        h.tick(0)
        assertTrue(h.io.frames.isEmpty())
        h.io.rejectWrite = false
        h.tick(16)
        h.complete(success = false)
        for (index in 2..7) {
            h.tick(index * 16L)
            h.complete()
        }
        assertEquals(List(7) { 1 }, h.io.frames.map { it[15].toInt() })
        h.tick(128)
        assertEquals(0, h.io.frames.last()[15].toInt())
    }

    @Test
    fun repeatedWriteRejectionsAndFailuresReconnectInsteadOfDisplayingADeadLink() {
        val rejected = Harness()
        rejected.connect()
        rejected.io.rejectWrite = true
        for (now in 0L..80L step 16) rejected.tick(now)
        assertEquals(LinkStatus.SCANNING, rejected.view.status)
        assertTrue(rejected.io.frames.isEmpty())

        val failed = Harness()
        failed.connect()
        for (now in 0L..64L step 16) {
            failed.tick(now)
            failed.complete(success = false)
        }
        assertEquals(5, failed.io.frames.size)
        failed.tick(80)
        assertEquals(LinkStatus.SCANNING, failed.view.status)
    }

    @Test
    fun subscriptionPrecedesTheInitialReadAndNeitherOverlapsControl() {
        val h = Harness()
        h.connect(parentSupported = true)
        assertFalse(h.view.parentAvailable)
        h.tick(0)
        h.session.setMode(ControllerMode.PARENT)
        assertEquals(ControllerMode.PURE, h.view.mode)
        h.session.sendCommand(WireProtocol.HostCommandCode.CENTER)
        h.session.onHostStateChanged(hostState(sequence = 255, ipd = 64))
        h.tick(16)
        assertEquals(listOf("subscribe"), h.io.gattCalls)
        h.completeSubscription()

        h.tick(16)
        h.session.onHostCommandWritten(success = true)
        h.tick(32)
        assertEquals(listOf("subscribe", "read"), h.io.gattCalls)
        assertFalse(h.view.parentAvailable)
        h.completeStateRead(hostState(sequence = 254, ipd = 59))

        assertTrue(h.view.parentAvailable)
        assertEquals(255, h.view.hostState?.sequence)
        assertEquals(64, h.view.hostState?.ipdMm)
        h.session.onHostStateChanged(hostState(sequence = 255, ipd = 59))
        assertEquals(64, h.view.hostState?.ipdMm)
        h.session.onHostStateChanged(hostState(sequence = 0, ipd = 70))
        assertEquals(70, h.view.hostState?.ipdMm)
        h.session.setMode(ControllerMode.PARENT)
        h.tick(32)
        assertEquals(listOf("subscribe", "read", "control"), h.io.gattCalls)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 0)), h.io.frames.single())
    }

    @Test
    fun malformedStateIsIgnoredAndStateIsClearedWhenTheLinkCloses() {
        val h = Harness()
        h.connect(parentSupported = true)
        h.tick(0)
        h.completeSubscription()
        h.tick(16)
        h.session.onHostStateChanged(byteArrayOf(1, 9, 3))
        assertFalse(h.view.parentAvailable)
        assertNull(h.view.hostState)

        val valid = hostState(sequence = 9, ipd = 64)
        val malformed = listOf(0 to 2, 2 to 5, 4 to 3, 5 to 49, 5 to 75, 6 to 3, 9 to 35, 10 to 5)
        for ((offset, value) in malformed) {
            h.session.onHostStateChanged(valid.copyOf().apply { this[offset] = value.toByte() })
            assertNull(h.view.hostState)
            assertFalse(h.view.parentAvailable)
        }
        val scooter = WireProtocol.decodeHostState(valid.copyOf().apply { this[9] = 34.toByte() })
        assertEquals(34, scooter?.vehicle)
        h.completeStateRead(valid)
        assertEquals(9, h.view.hostState?.sequence)
        assertTrue(h.view.parentAvailable)

        h.session.setMode(ControllerMode.PARENT)
        h.session.onDisconnected()
        h.session.onHostStateChanged(hostState(sequence = 10, ipd = 72))
        assertFalse(h.view.parentAvailable)
        assertNull(h.view.hostState)
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        assertEquals(ControllerMode.PURE, h.view.mode)
        assertFalse(h.view.parentAvailable)
        h.tick(32)
        assertEquals(listOf("subscribe", "read", "control"), h.io.gattCalls)
    }

    @Test
    fun parentTransitionAndCommandHeartbeatsPrecedeCommandsAndDiscardEarlierPureEvents() {
        val h = Harness()
        h.connectParent()
        h.session.updateTilt(TiltInput(300, 600))
        h.session.press(WireProtocol.Event.TOGGLE_PAUSE)
        h.tick(0)
        assertArrayEquals(
            WireProtocol.encodeControl(WireProtocol.Control(0, 3, 300, 600, eventSequence = 1, event = WireProtocol.Event.TOGGLE_PAUSE)),
            h.io.frames.single(),
        )

        h.session.setMode(ControllerMode.PARENT)
        h.session.updateTilt(TiltInput(100, 200))
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_PAUSE, 1)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_DISTORTION, 2)
        h.session.sendCommand(WireProtocol.HostCommandCode.CENTER)
        h.tick(10)
        assertTrue(h.io.commands.isEmpty())
        h.complete()

        h.tick(16)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(1, eventSequence = 1)), h.io.frames.last())
        assertTrue(h.io.commands.isEmpty())
        h.complete()
        h.tick(32)
        assertArrayEquals(wireBytes("0100020100000000"), h.io.commands.single())
        h.tick(64)
        assertEquals(2, h.io.frames.size)
        h.completeCommand()
        h.tick(64)
        assertEquals(1, h.io.commands.size)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(2, eventSequence = 1)), h.io.frames.last())
        h.complete()
        h.tick(80)
        assertArrayEquals(wireBytes("0101040200000000"), h.io.commands.last())
        h.tick(112)
        h.completeCommand()
        h.tick(112)
        assertEquals(2, h.io.commands.size)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(3, eventSequence = 1)), h.io.frames.last())
        h.complete()
        assertEquals(48L, h.view.controlIntervalMs)
        h.tick(128)
        assertArrayEquals(wireBytes("0102010000000000"), h.io.commands.last())
    }

    @Test
    fun waitingCommandsTakeTurnsWithSuccessfulSlowParentHeartbeats() {
        val h = Harness()
        h.connectParent()
        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 70)
        h.session.sendCommand(WireProtocol.HostCommandCode.CENTER)
        h.tick(0)
        h.tick(70)
        assertEquals(listOf("subscribe", "read", "control"), h.io.gattCalls)
        h.complete()
        h.tick(70)
        assertArrayEquals(wireBytes("0100034600000000"), h.io.commands.single())
        h.tick(80)
        h.completeCommand()

        h.tick(80)
        h.tick(150)
        assertEquals(1, h.io.commands.size)
        h.complete()
        h.tick(150)
        assertArrayEquals(wireBytes("0101010000000000"), h.io.commands.last())
        assertEquals(listOf("control", "command", "control", "command"), h.io.gattCalls.drop(2))
    }

    @Test
    fun firstCommandAfterAnIdleNeutralGetsAFreshNeutralBeforeItsResponseWindow() {
        val h = Harness()
        h.connectParent()
        h.session.setMode(ControllerMode.PARENT)
        h.tick(0)
        h.complete()
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_PAUSE, 1)
        h.tick(48)
        assertTrue(h.io.commands.isEmpty())
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 1)), h.io.frames.last())
        h.complete()

        h.tick(64)
        assertArrayEquals(wireBytes("0100020100000000"), h.io.commands.single())
        h.tick(128)
        assertEquals(2, h.io.frames.size)
        h.completeCommand()
        h.tick(128)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 2)), h.io.frames.last())
        h.complete()
        assertEquals(80L, h.view.controlIntervalMs)
    }

    @Test
    fun rapidModeSwitchKeepsTransitionNeutralAndPreservesOnlyNewPureEvents() {
        val h = Harness()
        h.connectParent()
        h.session.updateTilt(TiltInput(300, 600))
        h.session.press(WireProtocol.Event.TOGGLE_PAUSE)
        for (time in listOf(0L, 17L, 34L, 50L, 67L)) {
            h.tick(time)
            h.complete()
        }
        h.tick(84)
        assertEquals(List(6) { 2 }, h.io.frames.map { it[15].toInt() })

        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_PAUSE, 0)
        h.session.setMode(ControllerMode.PURE)
        h.session.updateTilt(TiltInput(500, 800))
        h.session.press(WireProtocol.Event.CENTER)
        h.complete()
        h.tick(100)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(6, eventSequence = 2)), h.io.frames.last())
        h.complete(success = false)
        h.tick(117)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(7, eventSequence = 2)), h.io.frames.last())
        assertTrue(h.io.commands.isEmpty())
        h.complete()

        h.session.updateTilt(TiltInput(700, 900))
        h.tick(134)
        assertArrayEquals(wireBytes("0100020000000000"), h.io.commands.single())
        h.completeCommand()
        assertEquals(8, h.io.frames.size)

        h.tick(150)
        assertArrayEquals(
            WireProtocol.encodeControl(WireProtocol.Control(8, 3, 700, 900, eventSequence = 2, event = WireProtocol.Event.CENTER)),
            h.io.frames.last(),
        )
        h.complete()
        for (time in listOf(167L, 184L, 200L, 217L, 234L)) {
            h.tick(time)
            h.complete()
        }
        assertEquals(List(6) { 1 }, h.io.frames.drop(8).map { it[15].toInt() })
        h.tick(250)
        assertEquals(0, h.io.frames.last()[15].toInt())
    }

    @Test
    fun unsentAdjacentIpdCommandsCoalesceWithoutRewritingAttemptedOrSeparatedCommands() {
        val h = Harness()
        h.connectParent()
        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 62)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 64)
        h.tick(0)
        h.complete()
        h.tick(16)
        assertArrayEquals(wireBytes("0100034000000000"), h.io.commands.single())
        h.completeCommand(success = false)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 68)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 70)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_DISTORTION, 2)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 72)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_IPD, 73)

        h.tick(32)
        h.complete()
        h.tick(48)
        assertArrayEquals(h.io.commands.first(), h.io.commands.last())
        h.completeCommand()
        h.tick(64)
        h.complete()
        h.tick(80)
        assertArrayEquals(wireBytes("0101034600000000"), h.io.commands.last())
        h.completeCommand()
        h.tick(96)
        h.complete()
        h.tick(112)
        assertArrayEquals(wireBytes("0102040200000000"), h.io.commands.last())
        h.completeCommand()
        h.tick(128)
        h.complete()
        h.tick(144)
        assertArrayEquals(wireBytes("0103034900000000"), h.io.commands.last())
        h.completeCommand()
        h.tick(160)
        assertEquals(5, h.io.commands.size)
    }

    @Test
    fun parentModeInvalidatesOldSamplesAndPureModeCalibratesFromTheCurrentPose() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GRAVITY
        h.connectParent()
        assertTrue(h.session.startMotion())
        val oldSample = checkNotNull(h.io.tiltSample)
        oldSample(floatArrayOf(0f, 0f, 1f), 90, 0)
        oldSample(floatArrayOf(0f, 1f, 1f), 90, 1_000_000_000)
        h.tick(0)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(0, 3, 32_767)), h.io.frames.last())

        h.session.setMode(ControllerMode.PARENT)
        assertNull(h.io.tiltSample)
        assertFalse(h.session.startMotion())
        oldSample(floatArrayOf(0f, -1f, 1f), 90, 2_000_000_000)
        h.tick(16)
        assertEquals(1, h.io.frames.size)
        h.complete()
        h.tick(32)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(1)), h.io.frames.last())
        h.complete()

        h.session.setMode(ControllerMode.PURE)
        assertTrue(h.session.startMotion())
        val freshSample = checkNotNull(h.io.tiltSample)
        oldSample(floatArrayOf(0f, 0f, 1f), 90, 3_000_000_000)
        assertNull(h.tiltInputs.last())
        freshSample(floatArrayOf(0f, -1f, 1f), 90, 4_000_000_000)
        assertEquals(TiltInput(0, 0), h.tiltInputs.last())
        h.tick(33)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(2, 3)), h.io.frames.last())
    }

    @Test
    fun gameRotationCalibratesAfterOneStartupIdentity() {
        val h = Harness()
        h.io.availableTilt = TiltSource.GAME_ROTATION_VECTOR
        h.connect()
        assertTrue(h.session.startMotion())
        val identity = floatArrayOf(1f, 0f, 0f, 0f)
        val sample = checkNotNull(h.io.tiltSample)
        sample(identity, 90, 115_000_000)
        assertNull(h.tiltInputs.lastOrNull())
        h.tick(0)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(0)), h.io.frames.last())
        h.complete()

        sample(floatArrayOf(0.008196f, 0.000021f, -0.999963f, -0.002567f), 90, 125_053_000)
        assertEquals(TiltInput(0, 0), h.tiltInputs.last())
        h.tick(16)
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(1, 3)), h.io.frames.last())
        h.complete()

        h.session.releaseControls()
        assertTrue(h.session.startMotion())
        val restarted = checkNotNull(h.io.tiltSample)
        restarted(identity, 90, 145_053_000)
        assertNull(h.tiltInputs.last())
        restarted(identity, 90, 155_053_000)
        assertEquals(TiltInput(0, 0), h.tiltInputs.last())
    }

    @Test
    fun returnToSelectionRequiresTheConfirmedAction() {
        val h = Harness()
        h.connectParent()
        h.session.returnToSelection()
        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.RETURN_TO_SELECTION)
        h.tick(0)
        assertTrue(h.io.commands.isEmpty())
        h.complete()

        h.session.returnToSelection()
        h.tick(16)
        assertTrue(h.io.commands.isEmpty())
        h.complete()
        h.tick(32)
        assertArrayEquals(wireBytes("0100080000000000"), h.io.commands.single())
    }

    @Test
    fun stalledCommandReleasesTheGattAndDoesNotReplayAfterReconnect() {
        val h = Harness()
        h.connectParent()
        h.session.setMode(ControllerMode.PARENT)
        h.session.sendCommand(WireProtocol.HostCommandCode.CENTER)
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_PAUSE, 1)
        h.tick(0)
        h.complete()
        h.tick(16)
        h.tick(96)
        assertEquals(LinkStatus.CONNECTED, h.view.status)
        h.tick(1_015)
        assertEquals(1, h.io.commands.size)
        h.tick(1_016)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        assertEquals(listOf("disconnect", "scan"), h.io.calls.takeLast(2))
        h.session.onHostCommandWritten(success = true)

        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true, parentSupported = true)
        h.tick(1_017)
        h.completeSubscription()
        h.tick(1_018)
        h.completeStateRead(hostState(sequence = 0))
        h.tick(1_019)
        assertEquals(1, h.io.commands.size)
        h.complete()
        h.session.sendCommand(WireProtocol.HostCommandCode.SET_MODE, 2)
        h.tick(1_020)
        assertEquals(1, h.io.commands.size)
        h.complete()
        h.tick(1_021)
        assertArrayEquals(wireBytes("0100060200000000"), h.io.commands.last())
    }

    @Test
    fun slowSubscriptionAndReadUseTheResponseDeadlineAndAcceptAnEarlyNotification() {
        val h = Harness()
        h.connect(parentSupported = true)
        assertEquals(LinkStatus.DISCOVERING, h.view.status)
        assertEquals("priority", h.io.calls[h.io.calls.indexOf("discover") + 1])
        h.tick(0)
        h.tick(500)
        assertEquals(LinkStatus.DISCOVERING, h.view.status)
        h.session.onHostStateChanged(hostState(sequence = 11))
        assertFalse(h.view.parentAvailable)
        h.completeSubscription()
        h.tick(512)
        h.tick(700)
        assertEquals(LinkStatus.DISCOVERING, h.view.status)
        assertEquals(listOf("subscribe", "read"), h.io.gattCalls)
        h.completeStateRead(null, success = false)
        assertEquals(LinkStatus.CONNECTED, h.view.status)
        assertTrue(h.view.parentAvailable)
        assertEquals(11, h.view.hostState?.sequence)
        h.tick(700)
        assertEquals(listOf("subscribe", "read", "control"), h.io.gattCalls)
        h.complete()
        h.tick(780)
        assertEquals(2, h.io.frames.size)
    }

    @Test
    fun aDisconnectDuringParentSetupRescansForTheDiscoveredHeadset() {
        val h = Harness()
        h.connect(parentSupported = true)
        h.tick(0)
        h.session.onDisconnected()

        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        assertEquals(LinkStatus.CONNECTING, h.view.status)
    }

    @Test
    fun failedSubscriptionReconnectsAndRequiresSubscriptionBeforeControls() {
        for (reject in listOf(true, false)) {
            val h = Harness()
            h.connect(parentSupported = true)
            h.io.rejectWrite = reject
            h.tick(0)
            h.io.rejectWrite = false
            if (!reject) h.completeSubscription(success = false)
            assertEquals(LinkStatus.SCANNING, h.view.status)
            h.session.onHostStateChanged(hostState(sequence = 0))
            h.tick(16)
            assertTrue(h.io.frames.isEmpty())
            assertFalse(h.view.parentAvailable)
            assertNull(h.view.hostState)
            h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
            h.session.onConnected()
            h.session.onServicesDiscovered(true, parentSupported = true)
            h.tick(32)
            assertEquals("subscribe", h.io.gattCalls.last())
            assertEquals(LinkStatus.DISCOVERING, h.view.status)
            h.completeSubscription()
            h.tick(48)
            h.completeStateRead(hostState(sequence = 1))
            h.tick(64)
            assertEquals(LinkStatus.CONNECTED, h.view.status)
            assertEquals(1, h.io.frames.size)
            assertTrue(h.view.parentAvailable)
        }
    }

    @Test
    fun setupTimeoutNeverBypassesSubscriptionOnReconnect() {
        val h = Harness()
        h.connect(parentSupported = true)
        h.tick(0)
        h.tick(1_000)
        assertEquals(LinkStatus.SCANNING, h.view.status)
        h.connect(parentSupported = true)
        h.tick(1_001)
        assertEquals(listOf("subscribe", "subscribe"), h.io.gattCalls)
        h.completeSubscription()
        h.tick(1_016)
        h.tick(2_015)
        assertEquals(LinkStatus.DISCOVERING, h.view.status)
        h.tick(2_016)
        assertEquals(LinkStatus.SCANNING, h.view.status)

        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true, parentSupported = true)
        h.session.onHostStateRead(success = true, packet = hostState(sequence = 1))
        h.tick(2_017)
        assertEquals(listOf("subscribe", "subscribe", "read", "subscribe"), h.io.gattCalls)
        assertFalse(h.view.parentAvailable)
        assertNull(h.view.hostState)
        assertEquals(ControllerMode.PURE, h.view.mode)

        h.completeSubscription()
        h.tick(2_019)
        h.completeStateRead(hostState(sequence = 0))
        assertTrue(h.view.parentAvailable)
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

    private fun wireVectors(): Map<*, *> {
        val source = checkNotNull(javaClass.getResourceAsStream("/v1-vectors.json"))
        return source.bufferedReader().use { JsonSlurper().parse(it) } as Map<*, *>
    }

    private fun wireBytes(hex: String): ByteArray = hex.chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    private fun hostState(sequence: Int, ipd: Int = 64, phase: Int = 3, subject: Int = 2, interaction: Int = 0): ByteArray =
        byteArrayOf(1, sequence.toByte(), phase.toByte(), subject.toByte(), 2, ipd.toByte(), 1, 0, 5, 0, interaction.toByte(), 0)

    private fun sequence(frame: ByteArray): Int =
        (frame[2].toInt() and 0xff) or ((frame[3].toInt() and 0xff) shl 8)

    private inner class Harness(rememberedHeadset: RememberedHeadset? = null) {
        val io = FakeIo(rememberedHeadset)
        val tiltInputs = mutableListOf<TiltInput?>()
        var view = ControllerView(LinkStatus.STOPPED, null, emptyList())
        private var nowMs = 0L
        val session = ControllerSession(io, { nowMs }, tiltChanged = { tiltInputs.add(it) }) { view = it }

        fun tick(timeMs: Long): Long? {
            nowMs = timeMs
            return session.tick()
        }

        fun connect(parentSupported: Boolean = false) {
            session.start()
            session.onAdvertisement("headset", -70, advertisement("0123"), null)
            session.chooseDevice("headset")
            session.onConnected()
            session.onServicesDiscovered(true, parentSupported)
        }

        fun touch(id: Int, side: Pedal?, others: Set<Int> = emptySet(), x: Float = 0f, y: Float = 0f, at: Long = nowMs) {
            nowMs = at
            session.setPedal(id, side, others, x, y)
        }

        fun connectParent(initial: ByteArray = hostState(sequence = 0)) {
            connect(parentSupported = true)
            tick(0)
            completeSubscription()
            tick(0)
            completeStateRead(initial)
        }

        fun complete(success: Boolean = true) {
            io.writing = false
            session.onControlWritten(success)
        }

        fun completeSubscription(success: Boolean = true) {
            io.writing = false
            session.onHostStateSubscribed(success)
        }

        fun completeStateRead(packet: ByteArray?, success: Boolean = true) {
            io.writing = false
            session.onHostStateRead(success, packet)
        }

        fun completeCommand(success: Boolean = true) {
            io.writing = false
            session.onHostCommandWritten(success)
        }
    }

    private class FakeIo(private var remembered: RememberedHeadset?) : ControllerIo {
        val calls = mutableListOf<String>()
        val frames = mutableListOf<ByteArray>()
        val commands = mutableListOf<ByteArray>()
        val gattCalls = mutableListOf<String>()
        val tiltAttempts = mutableListOf<TiltSource>()
        var tiltSample: ((FloatArray, Int, Long) -> Unit)? = null
            private set
        var availableTilt: TiltSource? = null
        var writing = false
        var rejectWrite = false
        var allowConnect = true
        var allowDiscover = true

        override fun startScan(): Boolean = calls.add("scan")
        override fun stopScan() { calls.add("stopScan") }
        override fun connect(address: String): Boolean {
            calls.add("connect:$address")
            return allowConnect
        }
        override fun disconnect() {
            calls.add("disconnect")
            writing = false
        }
        override fun discoverServices(): Boolean {
            calls.add("discover")
            return allowDiscover
        }
        override fun requestHighPriority() { calls.add("priority") }

        override fun subscribeHostState(): Boolean = beginOperation("subscribe")

        override fun readHostState(): Boolean = beginOperation("read")

        override fun writeHostCommand(packet: ByteArray): Boolean {
            if (!beginOperation("command")) return false
            commands.add(packet.copyOf())
            return true
        }

        override fun writeControl(packet: ByteArray): Boolean {
            if (!beginOperation("control")) return false
            frames.add(packet.copyOf())
            return true
        }

        private fun beginOperation(operation: String): Boolean {
            assertFalse(writing)
            if (rejectWrite) return false
            writing = true
            gattCalls.add(operation)
            return true
        }

        override fun startTilt(source: TiltSource, onSample: (FloatArray, Int, Long) -> Unit): Boolean {
            tiltAttempts.add(source)
            if (source != availableTilt) return false
            assertNull(tiltSample)
            tiltSample = onSample
            return true
        }

        override fun stopTilt() { tiltSample = null }

        override fun rememberedHeadset(): RememberedHeadset? = remembered
        override fun remember(headset: RememberedHeadset?) {
            remembered = headset
            calls.add("remember:${headset?.address}")
        }

        fun connectionCalls(): List<String> = calls.filter { it !in setOf("scan", "stopScan", "disconnect") }
    }
}
