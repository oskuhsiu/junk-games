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
        assertNull(h.tick(84))
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 3)), h.io.frames.last())
        h.complete()
        h.session.updateTilt(TiltInput(12_345, -5_432))
        h.tick(85)
        assertEquals(3, h.io.frames.last()[1].toInt())
        h.session.onDisconnected()
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true)
        assertNull(h.tick(86))
        assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 0)), h.io.frames.last())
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

            h.session.stopMotion()
            assertNull(h.io.tiltSample)
            assertTrue(h.session.startMotion())
            sample(floatArrayOf(0f, 1f, 1f), 90, 2_000_000_000)
            assertEquals(listOf(TiltInput(0, 0), TiltInput(32_767, 0), null), h.tiltInputs)
            assertNull(h.tick(1))
            assertArrayEquals(WireProtocol.encodeControl(WireProtocol.Control(sequence = 1)), h.io.frames.last())
            h.session.onDisconnected()
            assertNull(h.io.tiltSample)
        }
    }

    @Test
    fun backgroundStopsScanningOrWritesAndTheNextSessionKeepsTheLastSuccessfulHeadset() {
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
        h.completeStateRead(byteArrayOf(1, 9, 3))
        assertFalse(h.view.parentAvailable)
        assertNull(h.view.hostState)

        val valid = hostState(sequence = 9, ipd = 64)
        val malformed = listOf(0 to 2, 2 to 5, 4 to 3, 5 to 49, 5 to 75, 6 to 3)
        for ((offset, value) in malformed) {
            h.session.onHostStateChanged(valid.copyOf().apply { this[offset] = value.toByte() })
            assertNull(h.view.hostState)
            assertFalse(h.view.parentAvailable)
        }
        h.session.onHostStateChanged(valid)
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

        h.session.stopMotion()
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
    fun subscriptionRejectionOrErrorLeavesPureControlOnTheSameGatt() {
        for (reject in listOf(true, false)) {
            val h = Harness()
            h.connect(parentSupported = true)
            h.io.rejectWrite = reject
            h.tick(0)
            h.io.rejectWrite = false
            if (!reject) h.completeSubscription(success = false)
            assertEquals(LinkStatus.CONNECTED, h.view.status)
            h.session.onHostStateChanged(hostState(sequence = 0))
            h.session.setMode(ControllerMode.PARENT)
            h.tick(16)
            assertEquals(listOf("control"), h.io.gattCalls.filter { it != "subscribe" })
            h.complete()
            h.tick(96)
            assertEquals(LinkStatus.CONNECTED, h.view.status)
            assertEquals(ControllerMode.PURE, h.view.mode)
            assertFalse(h.view.parentAvailable)
            assertNull(h.view.hostState)
            assertEquals(2, h.io.frames.size)
            assertEquals(1, h.io.calls.count { it == "scan" })
        }
    }

    @Test
    fun anOutstandingBootstrapTimeoutSkipsOneProbeThenARecoveryReconnectProbesAgain() {
        val h = Harness()
        h.connect(parentSupported = true)
        h.tick(0)
        h.completeSubscription()
        h.tick(16)
        h.tick(1_015)
        assertEquals(LinkStatus.DISCOVERING, h.view.status)
        h.tick(1_016)
        assertEquals(LinkStatus.SCANNING, h.view.status)

        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true, parentSupported = true)
        h.session.onHostStateRead(success = true, packet = hostState(sequence = 1))
        h.tick(1_017)
        assertEquals(listOf("subscribe", "read", "control"), h.io.gattCalls)
        assertFalse(h.view.parentAvailable)
        assertNull(h.view.hostState)
        assertEquals(ControllerMode.PURE, h.view.mode)

        h.complete()
        h.session.onDisconnected()
        h.session.onAdvertisement("headset", -70, advertisement("0123"), null)
        h.session.onConnected()
        h.session.onServicesDiscovered(true, parentSupported = true)
        h.tick(1_018)
        assertEquals(listOf("subscribe", "read", "control", "subscribe"), h.io.gattCalls)
        h.completeSubscription()
        h.tick(1_019)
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

    private fun hostState(sequence: Int, ipd: Int = 64): ByteArray =
        byteArrayOf(1, sequence.toByte(), 3, 2, 2, ipd.toByte(), 1, 0, 5, 0, 0, 0)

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

        fun connectParent() {
            connect(parentSupported = true)
            tick(0)
            completeSubscription()
            tick(0)
            completeStateRead(hostState(sequence = 0))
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
