import Foundation

/// What Ref actually saved, shown under the reply so a suggestion and a log are not the same thing.
public struct LoggedMealReceipt: Codable, Sendable, Identifiable, Equatable {
    public var id: String
    public var name: String
    public var date: String
    public var mealType: String
    public var servings: Double
    public var calories: Int
    public var protein: Double
    /// Where the numbers came from: a previous log, a nutrition lookup, or an estimate.
    public var source: String?

    public init(
        id: String,
        name: String,
        date: String,
        mealType: String,
        servings: Double = 1,
        calories: Int,
        protein: Double,
        source: String?
    ) {
        self.id = id
        self.name = name
        self.date = date
        self.mealType = mealType
        self.servings = servings
        self.calories = calories
        self.protein = protein
        self.source = source
    }
}

/// Receipts outlive the chat session without a SwiftData migration.
public enum MealReceiptStore {
    private static let key = "recomp_meal_receipts_v1"

    public static func load() -> [String: [LoggedMealReceipt]] {
        guard let data = RecompAppGroupDefaults.shared.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: [LoggedMealReceipt]].self, from: data)
        else { return [:] }
        return decoded
    }

    public static func save(_ receipts: [String: [LoggedMealReceipt]]) {
        if receipts.isEmpty {
            RecompAppGroupDefaults.shared.removeObject(forKey: key)
            return
        }
        guard let data = try? JSONEncoder().encode(receipts) else { return }
        RecompAppGroupDefaults.shared.set(data, forKey: key)
    }
}
