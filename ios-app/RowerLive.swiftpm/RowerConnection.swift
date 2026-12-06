import Foundation
import CoreBluetooth
import Observation

/// A Bluetooth device found during a scan.
struct DiscoveredDevice: Identifiable, Equatable {
    let id: UUID
    let name: String
    var rssi: Int
    let advertisesRower: Bool       // advertises FTMS (Fitness Machine Service)
    let advertisesHeartRate: Bool   // advertises the standard Heart Rate service
    let peripheral: CBPeripheral

    static func == (a: Self, b: Self) -> Bool { a.id == b.id && a.rssi == b.rssi }
}

enum ConnectionState: Equatable {
    case bluetoothOff
    case unauthorized
    case idle
    case scanning
    case connecting(String)
    case connected(String)
    case demo
}

/// Talks to the rower over Bluetooth Low Energy using the standard
/// Fitness Machine Service (FTMS). Most modern rowers (and many older ones
/// with a Bluetooth console) speak FTMS. A heart-rate strap can be connected too.
@Observable
final class RowerConnection: NSObject {
    // FTMS UUIDs (Bluetooth SIG assigned numbers)
    static let ftmsService = CBUUID(string: "1826")
    static let rowerDataChar = CBUUID(string: "2AD1")
    static let controlPointChar = CBUUID(string: "2AD9")
    static let machineStatusChar = CBUUID(string: "2ADA")
    // Heart Rate
    static let heartRateService = CBUUID(string: "180D")
    static let heartRateMeasurementChar = CBUUID(string: "2A37")

    private(set) var state: ConnectionState = .idle
    private(set) var devices: [DiscoveredDevice] = []
    private(set) var metrics = RowerMetrics()
    private(set) var strapHeartRate: Int?
    private(set) var lastUpdate: Date?
    private(set) var lastError: String?
    private(set) var rowerName: String?
    private(set) var heartRateName: String?

    /// Shows devices that don't advertise FTMS too (some rowers only reveal it after connecting).
    var showAllDevices = false

    /// Heart rate from a strap wins over the rower's own value.
    var heartRate: Int? { strapHeartRate ?? metrics.heartRate }

    var visibleDevices: [DiscoveredDevice] {
        devices
            .filter { showAllDevices || $0.advertisesRower || $0.advertisesHeartRate }
            .sorted {
                if $0.advertisesRower != $1.advertisesRower { return $0.advertisesRower }
                return $0.rssi > $1.rssi
            }
    }

    @ObservationIgnored private var central: CBCentralManager!
    @ObservationIgnored private var rower: CBPeripheral?
    @ObservationIgnored private var strap: CBPeripheral?
    @ObservationIgnored private var demoTimer: Timer?
    @ObservationIgnored private var demoStart = Date()
    @ObservationIgnored private var wantsScan = false

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: Actions

    func startScan() {
        lastError = nil
        wantsScan = true
        guard central.state == .poweredOn else { return }
        devices.removeAll()
        // Scan for everything: some rowers don't put the FTMS UUID in their advertisement.
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        state = .scanning
    }

    func stopScan() {
        wantsScan = false
        central.stopScan()
        if state == .scanning { state = .idle }
    }

    func connect(_ device: DiscoveredDevice) {
        stopScan()
        if device.advertisesHeartRate && !device.advertisesRower {
            strap = device.peripheral
            heartRateName = device.name
        } else {
            rower = device.peripheral
            rowerName = device.name
            state = .connecting(device.name)
        }
        device.peripheral.delegate = self
        central.connect(device.peripheral)
    }

    func disconnect() {
        stopDemo()
        if let rower { central.cancelPeripheralConnection(rower) }
        if let strap { central.cancelPeripheralConnection(strap) }
        rower = nil
        strap = nil
        rowerName = nil
        heartRateName = nil
        strapHeartRate = nil
        metrics = RowerMetrics()
        state = central.state == .poweredOn ? .idle : .bluetoothOff
    }

    func resetMetrics() {
        metrics = RowerMetrics()
        demoStart = Date()
    }

    // MARK: Demo mode (lets you see the screen without the rower)

    func startDemo() {
        stopScan()
        resetMetrics()
        rowerName = "Demo rower"
        state = .demo
        demoTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tickDemo()
        }
    }

    private func stopDemo() {
        demoTimer?.invalidate()
        demoTimer = nil
    }

    private func tickDemo() {
        let t = Date().timeIntervalSince(demoStart)
        let rate = 24 + 3 * sin(t / 20)
        let pace = Int(125 + 6 * sin(t / 15))       // ~2:05 /500m
        let watts = Int(2.80 / pow(Double(pace) / 500, 3))
        var m = RowerMetrics()
        m.strokeRate = (rate * 2).rounded() / 2
        m.strokeCount = Int(t * 24 / 60)
        m.totalDistance = Int(t * 500 / 125)
        m.instantaneousPace = pace
        m.instantaneousPower = watts
        m.elapsedTime = Int(t)
        m.totalEnergy = Int(t / 6)
        m.heartRate = min(165, 95 + Int(t / 4))
        metrics.merge(m)
        lastUpdate = Date()
    }
}

// MARK: - CBCentralManagerDelegate

extension RowerConnection: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if state == .bluetoothOff || state == .unauthorized { state = .idle }
            if wantsScan { startScan() }
        case .unauthorized:
            state = .unauthorized
        case .poweredOff, .resetting, .unsupported, .unknown:
            if state != .demo { state = .bluetoothOff }
        @unknown default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name
        guard let name, !name.isEmpty else { return }
        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []

        if let i = devices.firstIndex(where: { $0.id == peripheral.identifier }) {
            devices[i].rssi = RSSI.intValue
        } else {
            devices.append(DiscoveredDevice(
                id: peripheral.identifier,
                name: name,
                rssi: RSSI.intValue,
                advertisesRower: services.contains(Self.ftmsService),
                advertisesHeartRate: services.contains(Self.heartRateService),
                peripheral: peripheral
            ))
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.ftmsService, Self.heartRateService])
        if peripheral == rower { state = .connected(rowerName ?? "Rower") }
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        lastError = "Couldn't connect to \(peripheral.name ?? "device"): \(error?.localizedDescription ?? "unknown error")"
        if peripheral == rower { rower = nil; state = .idle }
        if peripheral == strap { strap = nil; heartRateName = nil }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if peripheral == rower {
            if let error { lastError = "Rower disconnected: \(error.localizedDescription)" }
            // Try to reconnect automatically; the rower may have gone to sleep.
            if error != nil {
                state = .connecting(rowerName ?? "Rower")
                central.connect(peripheral)
            } else {
                rower = nil
                state = .idle
            }
        }
        if peripheral == strap {
            strapHeartRate = nil
            if error != nil { central.connect(peripheral) } else { strap = nil; heartRateName = nil }
        }
    }
}

// MARK: - CBPeripheralDelegate

extension RowerConnection: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let services = peripheral.services ?? []
        if services.isEmpty {
            lastError = "\(peripheral.name ?? "This device") doesn't offer the standard Fitness Machine (FTMS) or Heart Rate service."
        }
        for service in services {
            switch service.uuid {
            case Self.ftmsService:
                peripheral.discoverCharacteristics(
                    [Self.rowerDataChar, Self.controlPointChar, Self.machineStatusChar], for: service)
            case Self.heartRateService:
                peripheral.discoverCharacteristics([Self.heartRateMeasurementChar], for: service)
            default:
                break
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        let chars = service.characteristics ?? []
        if service.uuid == Self.ftmsService && !chars.contains(where: { $0.uuid == Self.rowerDataChar }) {
            lastError = "This machine speaks FTMS but has no Rower Data characteristic. It may be a bike or treadmill profile."
        }
        for c in chars where c.properties.contains(.notify) || c.properties.contains(.indicate) {
            peripheral.setNotifyValue(true, for: c)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        // Some rowers only start streaming after the app "requests control" (opcode 0x00).
        if c.uuid == Self.controlPointChar, c.isNotifying {
            peripheral.writeValue(Data([0x00]), for: c, type: .withResponse)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard let data = c.value else { return }
        switch c.uuid {
        case Self.rowerDataChar:
            if let m = RowerDataParser.parse(data) {
                metrics.merge(m)
                lastUpdate = Date()
            }
        case Self.heartRateMeasurementChar:
            if let hr = HeartRateParser.parse(data), hr > 0 {
                if peripheral == strap { strapHeartRate = hr } else { metrics.heartRate = hr }
            }
        default:
            break
        }
    }
}
