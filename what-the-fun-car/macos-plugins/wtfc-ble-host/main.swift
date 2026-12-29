import CoreBluetooth
import Foundation

func decodeState(_ line: String) -> Data? {
    guard line.utf8.count == 24 else { return nil }
    let digits = line.compactMap(\.hexDigitValue)
    guard digits.count == 24 else { return nil }
    return Data(stride(from: 0, to: 24, by: 2).map { UInt8(digits[$0] * 16 + digits[$0 + 1]) })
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

let host = BleHost(name: code, snapshot: initial, statusChanged: { print($0) }) { packet in
    let receivedAt = Int64(Date().timeIntervalSince1970 * 1000)
    print(receivedAt, packet.map { String(format: "%02x", $0) }.joined())
}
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
