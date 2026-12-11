# VR BLE protocol v1

A handheld controller is the BLE central. A game is the BLE peripheral and accepts one controller at a time. V1 uses unbonded GATT and works with the default ATT MTU. The [shared test vectors](v1-vectors.json) contain wire bytes and their decoded fields for independent implementations.

The [Kotlin codec](kotlin/src/main/kotlin/org/vrble/protocol/WireProtocol.kt) uses the JVM standard library and can be included directly in a Kotlin application.

## Discovery and service

The primary legacy advertisement includes the service UUID. The scan response includes service data for the same UUID, with a one-byte protocol version followed by four uppercase ASCII hex digits identifying the installation. An app can display those digits with its own prefix.

| Purpose | UUID | GATT access |
| --- | --- | --- |
| Service | `77746663-0001-4b54-9a42-5652424c4500` | Primary service |
| Control Input | `77746663-0002-4b54-9a42-5652424c4500` | Write without response |
| Host Command | `77746663-0003-4b54-9a42-5652424c4500` | Write with response |
| Host State | `77746663-0004-4b54-9a42-5652424c4500` | Read and notify, with CCCD |

The first byte of every characteristic value is the protocol version, `1`. Reject a value if its version or length differs or it contains an unknown event, operation, phase, or flight mode. Multibyte integers use little-endian byte order. Payload layouts below use zero-based byte offsets.

## Control Input

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 1 | Version |
| 1 | 1 | Flags, with bit 0 enabling flight input and bit 1 indicating a calibrated controller |
| 2 | 2 | Unsigned packet sequence |
| 4 | 2 | Signed horizontal axis, positive for right |
| 6 | 2 | Signed vertical axis, positive for climb |
| 8 | 2 | Signed throttle axis, reserved for flight |
| 10 | 2 | Signed brake axis, reserved for flight |
| 12 | 2 | Unsigned held-button mask |
| 14 | 1 | Instantaneous event sequence |
| 15 | 1 | Event code |

Axes map `-32768` to `-1`, zero to zero, and `32767` to `1`, linearly on either side of zero. A new connection starts a fresh sequence. After the first packet, accept an unsigned modular sequence difference from 1 through 32767 and reject duplicates, older packets, and the ambiguous half-range.

Event code `0` means none, `1` centres the view, `2` toggles pause, and `3` is reserved for a horn. The sender repeats an event code and sequence in six consecutive packets. The host triggers the same event sequence once. Discard packets that arrived more than 300 ms ago before updating the axes or dispatching events. Axes become neutral when the connection closes, the enable bit is clear, or more than 300 ms have elapsed since the last accepted packet.

## Host Command

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 1 | Version |
| 1 | 1 | Idempotent command sequence |
| 2 | 1 | Operation code |
| 3 | 1 | Primary parameter |
| 4 | 4 | Reserved extension parameter |

Operation codes 1 through 9 are centre view, set pause or resume, set IPD, set distortion, set subject, set mode, start, return to selection, and request state. For pause, parameter `0` resumes and `1` pauses. IPD is in millimetres from 50 through 74. Distortion values 0, 1, and 2 are none, light, and standard. Subjects are game-defined slots. Mode values 0, 1, and 2 are sightseeing, head steering, and remote control.

A new connection starts a fresh command sequence. After accepting the first command, the host accepts forward unsigned modular sequence differences from 1 through 127 and ignores duplicates and older commands.

## Host State

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 1 | Version |
| 1 | 1 | State sequence |
| 2 | 1 | Phase, with 0 for outside VR, 1 for selection, 2 for countdown, 3 for flight, and 4 for pause |
| 3 | 1 | Subject slot |
| 4 | 1 | Flight mode |
| 5 | 1 | IPD in millimetres |
| 6 | 1 | Distortion setting |
| 7 | 1 | Countdown in seconds |
| 8 | 1 | Flags, with bits 0, 1, and 2 for active remote input, airspace protection, and working head sensors |
| 9 | 3 | Reserved |

The host publishes a state snapshot when the controller subscribes, when a state field changes, or when the controller requests state.
