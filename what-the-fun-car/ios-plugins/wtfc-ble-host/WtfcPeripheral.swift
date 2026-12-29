import CoreBluetooth
import Foundation

@objcMembers public final class WtfcPeripheral: NSObject {
    private var host: BleHost?
    private var manager: CBPeripheralManager?
    private var snapshot: Data?
    private var commands = [Data]()
    private var changed = false
    private var receivedAt: UInt64 = 0
    public private(set) var status = "idle"
    public private(set) var connectionID: Int64 = 0
    public private(set) var control: Data?

    public var ageMillis: Int64 {
        Int64((DispatchTime.now().uptimeNanoseconds - receivedAt) / 1_000_000)
    }

    public func start(_ code: String) {
        guard host?.name != code else { return }
        stop()
        guard let snapshot else { return setStatus("error") }
        let host = BleHost(name: code, snapshot: snapshot, statusChanged: { [weak self] in
            self?.setStatus($0)
        }) { [weak self] in
            self?.receive($0)
        }
        self.host = host
        setStatus("starting")
        manager = CBPeripheralManager(delegate: host, queue: nil,
                                      options: [CBPeripheralManagerOptionShowPowerAlertKey: false])
    }

    public func stop() {
        manager?.delegate = nil
        if let manager, manager.state == .poweredOn {
            manager.stopAdvertising()
            manager.removeAllServices()
        }
        manager = nil
        host = nil
        setStatus("idle")
    }

    @nonobjc func setStatus(_ value: String) {
        status = value
        changed = true
        control = nil
        commands.removeAll()
        if value == "connected" { connectionID += 1 }
    }

    @nonobjc func receive(_ data: Data) {
        if data.count == 8 {
            commands.append(data)
        } else {
            control = data
            receivedAt = DispatchTime.now().uptimeNanoseconds
            changed = true
        }
    }

    public func pollUpdate() -> Bool {
        defer { changed = false }
        return changed
    }

    public func takeCommand(_ id: Int64) -> Data? {
        guard id == connectionID, !commands.isEmpty else { return nil }
        return commands.removeFirst()
    }

    public func publishState(_ packet: Data) {
        snapshot = packet
        if let host, let manager { host.publish(packet, on: manager) }
    }
}
