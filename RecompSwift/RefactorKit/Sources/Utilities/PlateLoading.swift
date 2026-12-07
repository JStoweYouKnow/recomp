import Foundation

/// How to load a barbell for a target weight: which plates go on each side.
public enum PlateLoading {
    public struct Plate: Sendable, Equatable {
        public let weight: Double
        public let countPerSide: Int
    }

    public struct Result: Sendable, Equatable {
        public let barWeight: Double
        /// Heaviest plate first.
        public let platesPerSide: [Plate]
        /// Bar plus both sides. This is what the lifter should log.
        public let loadedWeight: Double
        /// `target - loadedWeight`. Zero when the bar can hit the target exactly.
        public let remainder: Double
    }

    public static func availablePlates(unit: MassUnit, includeSecondaryPlate: Bool = true) -> [Double] {
        switch unit {
        case .pounds:
            return includeSecondaryPlate ? [45, 35, 25, 10, 5, 2.5] : [45, 25, 10, 5, 2.5]
        case .kilograms:
            return includeSecondaryPlate ? [25, 20, 15, 10, 5, 2.5, 1.25] : [25, 20, 10, 5, 2.5, 1.25]
        }
    }

    public static func defaultBar(unit: MassUnit) -> Double {
        switch unit {
        case .pounds: return 45
        case .kilograms: return 20
        }
    }

    public static func barOptions(unit: MassUnit) -> [Double] {
        switch unit {
        case .pounds: return [45, 35, 15]
        case .kilograms: return [20, 15, 10]
        }
    }

    /// `target`, `bar`, and `availablePlates` share one unit. Plates are paired, one count per side.
    public static func load(target: Double, bar: Double, availablePlates: [Double]) -> Result {
        let plates = availablePlates.filter { $0 > 0 }.sorted(by: >)
        let perSide = (target - bar) / 2
        guard perSide > 0.001 else {
            return Result(barWeight: bar, platesPerSide: [], loadedWeight: bar, remainder: target - bar)
        }

        var remaining = perSide
        var used: [Plate] = []
        for plate in plates {
            let count = Int(((remaining + 0.001) / plate).rounded(.down))
            guard count > 0 else { continue }
            used.append(Plate(weight: plate, countPerSide: count))
            remaining -= Double(count) * plate
        }
        if remaining < 0.001 { remaining = 0 }

        let loaded = bar + (perSide - remaining) * 2
        return Result(
            barWeight: bar,
            platesPerSide: used,
            loadedWeight: loaded,
            remainder: target - loaded
        )
    }

    /// Plate weights include quarters (1.25). A one-decimal formatter turns that into 1.3.
    public static func label(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
