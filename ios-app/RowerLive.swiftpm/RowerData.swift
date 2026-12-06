import Foundation

/// One snapshot of rower metrics. Every field is optional because each rower
/// only sends the fields it supports (the FTMS flags say which ones are present).
struct RowerMetrics: Equatable {
    var strokeRate: Double?          // strokes per minute
    var strokeCount: Int?
    var averageStrokeRate: Double?
    var totalDistance: Int?          // metres
    var instantaneousPace: Int?      // seconds per 500 m
    var averagePace: Int?            // seconds per 500 m
    var instantaneousPower: Int?     // watts
    var averagePower: Int?           // watts
    var resistanceLevel: Int?
    var totalEnergy: Int?            // kcal
    var energyPerHour: Int?          // kcal/h
    var energyPerMinute: Int?        // kcal/min
    var heartRate: Int?              // bpm
    var metabolicEquivalent: Double?
    var elapsedTime: Int?            // seconds
    var remainingTime: Int?          // seconds

    /// Rowers often split metrics across several notifications.
    /// Merge keeps the latest value of each field.
    mutating func merge(_ other: RowerMetrics) {
        strokeRate = other.strokeRate ?? strokeRate
        strokeCount = other.strokeCount ?? strokeCount
        averageStrokeRate = other.averageStrokeRate ?? averageStrokeRate
        totalDistance = other.totalDistance ?? totalDistance
        instantaneousPace = other.instantaneousPace ?? instantaneousPace
        averagePace = other.averagePace ?? averagePace
        instantaneousPower = other.instantaneousPower ?? instantaneousPower
        averagePower = other.averagePower ?? averagePower
        resistanceLevel = other.resistanceLevel ?? resistanceLevel
        totalEnergy = other.totalEnergy ?? totalEnergy
        energyPerHour = other.energyPerHour ?? energyPerHour
        energyPerMinute = other.energyPerMinute ?? energyPerMinute
        heartRate = other.heartRate ?? heartRate
        metabolicEquivalent = other.metabolicEquivalent ?? metabolicEquivalent
        elapsedTime = other.elapsedTime ?? elapsedTime
        remainingTime = other.remainingTime ?? remainingTime
    }
}

/// Parser for the Bluetooth FTMS "Rower Data" characteristic (UUID 0x2AD1),
/// per the Fitness Machine Service 1.0 spec. All values are little-endian.
enum RowerDataParser {
    private struct Reader {
        let bytes: [UInt8]
        var offset = 0

        mutating func u8() -> Int? {
            guard offset + 1 <= bytes.count else { return nil }
            defer { offset += 1 }
            return Int(bytes[offset])
        }
        mutating func u16() -> Int? {
            guard offset + 2 <= bytes.count else { return nil }
            defer { offset += 2 }
            return Int(bytes[offset]) | Int(bytes[offset + 1]) << 8
        }
        mutating func s16() -> Int? {
            guard let raw = u16() else { return nil }
            return Int(Int16(bitPattern: UInt16(raw)))
        }
        mutating func u24() -> Int? {
            guard offset + 3 <= bytes.count else { return nil }
            defer { offset += 3 }
            return Int(bytes[offset]) | Int(bytes[offset + 1]) << 8 | Int(bytes[offset + 2]) << 16
        }
    }

    static func parse(_ data: Data) -> RowerMetrics? {
        var r = Reader(bytes: [UInt8](data))
        guard let flags = r.u16() else { return nil }
        func has(_ bit: Int) -> Bool { flags & (1 << bit) != 0 }

        var m = RowerMetrics()

        // Bit 0 is "More Data". It is inverted: 0 means stroke rate and stroke count ARE present.
        if !has(0) {
            m.strokeRate = r.u8().map { Double($0) / 2 }   // unit 0.5 spm
            m.strokeCount = r.u16()
        }
        if has(1) { m.averageStrokeRate = r.u8().map { Double($0) / 2 } }
        if has(2) { m.totalDistance = r.u24() }
        if has(3) { m.instantaneousPace = r.u16() }
        if has(4) { m.averagePace = r.u16() }
        if has(5) { m.instantaneousPower = r.s16() }
        if has(6) { m.averagePower = r.s16() }
        if has(7) { m.resistanceLevel = r.s16() }
        if has(8) {
            m.totalEnergy = r.u16()
            m.energyPerHour = r.u16()
            m.energyPerMinute = r.u8()
        }
        if has(9) { m.heartRate = r.u8() }
        if has(10) { m.metabolicEquivalent = r.u8().map { Double($0) / 10 } }
        if has(11) { m.elapsedTime = r.u16() }
        if has(12) { m.remainingTime = r.u16() }

        // FTMS uses all-ones as "not available" for several fields.
        if m.totalEnergy == 0xFFFF { m.totalEnergy = nil }
        if m.energyPerHour == 0xFFFF { m.energyPerHour = nil }
        if m.energyPerMinute == 0xFF { m.energyPerMinute = nil }
        if m.heartRate == 0 { m.heartRate = nil }
        if m.instantaneousPace == 0 || m.instantaneousPace == 0xFFFF { m.instantaneousPace = nil }
        if m.averagePace == 0 || m.averagePace == 0xFFFF { m.averagePace = nil }

        return m
    }
}

/// Parser for the standard Heart Rate Measurement characteristic (0x2A37),
/// used when a chest strap is connected directly.
enum HeartRateParser {
    static func parse(_ data: Data) -> Int? {
        let bytes = [UInt8](data)
        guard bytes.count >= 2 else { return nil }
        if bytes[0] & 0x01 == 0 { return Int(bytes[1]) }
        guard bytes.count >= 3 else { return nil }
        return Int(bytes[1]) | Int(bytes[2]) << 8
    }
}
