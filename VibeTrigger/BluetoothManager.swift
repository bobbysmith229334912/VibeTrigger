import Foundation
import UIKit
import CoreBluetooth
import Combine

protocol BluetoothPresenceDelegate {
    func didDetectFriend(_ friend: Friend)
}

class BluetoothManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralManagerDelegate {

    @Published var nearbyIDs: [String] = []

    private var centralManager: CBCentralManager!
    private var peripheralManager: CBPeripheralManager!

    private let serviceUUID = CBUUID(string: "D33D3E37-7C4E-4A07-AF1A-123456789999")
    private var cooldowns: [String: Date] = [:]

    var delegate: BluetoothPresenceDelegate?
    var friendManager: FriendManager?

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
        peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
    }

    func refreshAdvertising() {
        peripheralManager.stopAdvertising()
        advertiseSelf()
    }

    private func advertiseSelf() {
        let id = UserDefaults.standard.string(forKey: "triggerID") ?? UIDevice.current.name

        peripheralManager.startAdvertising([
            CBAdvertisementDataLocalNameKey: id,
            CBAdvertisementDataServiceUUIDsKey: [serviceUUID]
        ])
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            centralManager.scanForPeripherals(
                withServices: [serviceUUID],
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        }
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        if peripheral.state == .poweredOn {
            advertiseSelf()
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String else { return }

        if !nearbyIDs.contains(name) {
            DispatchQueue.main.async { self.nearbyIDs.append(name) }
        }

        guard let fm = friendManager else { return }
        guard let friend = fm.friendForTriggerID(name) else { return }

        let threshold = fm.proximitySetting.rssiThreshold
        if RSSI.intValue < threshold { return }

        if shouldTrigger(name: name) {
            cooldowns[name] = Date()
            delegate?.didDetectFriend(friend)
        }
    }

    private func shouldTrigger(name: String) -> Bool {
        if let last = cooldowns[name] {
            return Date().timeIntervalSince(last) > 180
        }
        return true
    }
}
