import CoreBluetooth
import Foundation

func decodeState(_ line: String) -> Data? {
    guard line.utf8.count == 24 else { return nil }
    let digits = line.compactMap(\.hexDigitValue)
    guard digits.count == 24 else { return nil }
    return Data(stride(from: 0, to: 24, by: 2).map { UInt8(digits[$0] * 16 + digits[$0 + 1]) })
}

final class BleHost: NSObject, CBPeripheralManagerDelegate {
    private let name: String
    private let service = CBMutableService(type: CBUUID(string: "77746663-0001-4b54-9a42-5652424c4500"), primary: true)
    private let control = CBMutableCharacteristic(
        type: CBUUID(string: "77746663-0002-4b54-9a42-5652424c4500"),
        properties: .writeWithoutResponse, value: nil, permissions: .writeable)
    private let command = CBMutableCharacteristic(
        type: CBUUID(string: "77746663-0003-4b54-9a42-5652424c4500"),
        properties: .write, value: nil, permissions: .writeable)
    private let state = CBMutableCharacteristic(
        type: CBUUID(string: "77746663-0004-4b54-9a42-5652424c4500"),
        properties: [.read, .notify], value: nil, permissions: .readable)
    private var snapshot: Data
    private var controller: CBCentral?
    private var notificationPending = false

    init(name: String, snapshot: Data) {
        self.name = name
        self.snapshot = snapshot
        super.init()
        service.characteristics = [control, command, state]
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        controller = nil
        notificationPending = false
        switch peripheral.state {
        case .poweredOn:
            if peripheral.isAdvertising { peripheral.stopAdvertising() }
            peripheral.removeAllServices()
            peripheral.add(service)
        case .poweredOff: print("bluetooth_off")
        case .unauthorized: print("permission_required")
        case .unsupported: print("unsupported")
        case .unknown, .resetting: print("disconnected")
        @unknown default: print("error")
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        guard error == nil else { return print("error") }
        advertise(peripheral)
    }

    private func advertise(_ peripheral: CBPeripheralManager) {
        peripheral.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [service.uuid],
            CBAdvertisementDataLocalNameKey: name
        ])
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        guard controller == nil else { return }
        print(error == nil ? "advertising" : "advertising_unavailable")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral,
                           didSubscribeTo characteristic: CBCharacteristic) {
        guard characteristic.uuid == state.uuid, controller == nil else { return }
        controller = central
        peripheral.stopAdvertising()
        print("connected")
        notify(peripheral)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral,
                           didUnsubscribeFrom characteristic: CBCharacteristic) {
        guard characteristic.uuid == state.uuid, central.identifier == controller?.identifier else { return }
        controller = nil
        notificationPending = false
        print("disconnected")
        if peripheral.state == .poweredOn { advertise(peripheral) }
    }

    func publish(_ data: Data, on peripheral: CBPeripheralManager) {
        snapshot = data
        if !notificationPending { notify(peripheral) }
    }

    private func notify(_ peripheral: CBPeripheralManager) {
        guard let controller else { return }
        notificationPending = !peripheral.updateValue(snapshot, for: state, onSubscribedCentrals: [controller])
    }

    func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        if notificationPending { notify(peripheral) }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        guard request.central.identifier == controller?.identifier else {
            return peripheral.respond(to: request, withResult: .insufficientAuthorization)
        }
        guard request.characteristic.uuid == state.uuid else {
            return peripheral.respond(to: request, withResult: .readNotPermitted)
        }
        guard request.offset <= snapshot.count else {
            return peripheral.respond(to: request, withResult: .invalidOffset)
        }
        request.value = snapshot.dropFirst(request.offset)
        peripheral.respond(to: request, withResult: .success)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        let receivedAt = Int64(Date().timeIntervalSince1970 * 1000)
        var packets = [Data]()
        for request in requests {
            guard request.central.identifier == controller?.identifier else {
                return peripheral.respond(to: request, withResult: .insufficientAuthorization)
            }
            guard request.offset == 0 else {
                return peripheral.respond(to: request, withResult: .invalidOffset)
            }
            let length: Int
            switch request.characteristic.uuid {
            case control.uuid: length = 16
            case command.uuid: length = 8
            default: return peripheral.respond(to: request, withResult: .writeNotPermitted)
            }
            guard let data = request.value, data.count == length else {
                return peripheral.respond(to: request, withResult: .invalidAttributeValueLength)
            }
            packets.append(data)
        }
        peripheral.respond(to: requests[0], withResult: .success)
        for data in packets {
            print(receivedAt, data.map { String(format: "%02x", $0) }.joined())
        }
    }
}

setbuf(stdout, nil)
guard CommandLine.arguments.count == 2,
      let code = CommandLine.arguments.last, code.hasPrefix("WTFC-"), code.count == 9,
      code.suffix(4).allSatisfy({ "0123456789ABCDEF".contains($0) }) else {
    print("error")
    exit(1)
}
guard let first = readLine() else { exit(0) }
guard let initial = decodeState(first) else {
    print("error")
    exit(1)
}

let host = BleHost(name: code, snapshot: initial)
let manager = CBPeripheralManager(delegate: host, queue: nil, options: [CBPeripheralManagerOptionShowPowerAlertKey: false])
DispatchQueue.global().async {
    while let line = readLine() {
        guard let packet = decodeState(line) else {
            print("error")
            exit(1)
        }
        DispatchQueue.main.async { host.publish(packet, on: manager) }
    }
    DispatchQueue.main.async {
        if manager.state == .poweredOn {
            manager.stopAdvertising()
            manager.removeAllServices()
        }
        exit(0)
    }
}
dispatchMain()
