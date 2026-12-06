import Foundation

public enum MealAPI: APIEndpoint, Sendable {
    case suggest(profile: UserProfileDTO, date: String)
    case analyzePhoto
    case analyzeReceipt
    case analyzeMenu
    case lookupNutritionWeb(query: String)
    case parseRecipeUrl(url: String)
    case saveRecipeFromUrl(url: String)
    case recipeSuggest(payload: RecipeSuggestPayload)
    case smartSuggest(payload: SmartSuggestPayload)
    case generatePlan(payload: MealPlanPayload)

    public var path: String {
        switch self {
        case .suggest: return "/api/meals/suggest"
        case .analyzePhoto: return "/api/meals/analyze-photo"
        case .analyzeReceipt: return "/api/meals/analyze-receipt"
        case .analyzeMenu: return "/api/meals/analyze-menu"
        case .lookupNutritionWeb: return "/api/meals/lookup-nutrition-web"
        case .parseRecipeUrl: return "/api/meals/parse-recipe-url"
        case .saveRecipeFromUrl: return "/api/recipes/save-from-url"
        case .recipeSuggest: return "/api/recipes/suggest"
        case .smartSuggest: return "/api/meals/smart-suggest"
        case .generatePlan: return "/api/meals/generate-plan"
        }
    }

    public var method: HTTPMethod { .POST }

    public var body: (any Encodable)? {
        switch self {
        case .suggest(let profile, let date):
            return AnyEncodable(MealSuggestPayload(profile: profile, date: date))
        case .lookupNutritionWeb(let query):
            return AnyEncodable(["food": query])
        case .parseRecipeUrl(let url):
            return AnyEncodable(["url": url])
        case .saveRecipeFromUrl(let url):
            return AnyEncodable(["url": url])
        case .recipeSuggest(let payload):
            return AnyEncodable(payload)
        case .smartSuggest(let payload):
            return AnyEncodable(payload)
        case .generatePlan(let payload):
            return AnyEncodable(payload)
        default:
            return nil
        }
    }
}

public struct MealSuggestPayload: Encodable, Sendable {
    let profile: UserProfileDTO
    let date: String
}

public struct SmartSuggestPayload: Encodable, Sendable {
    let profile: UserProfileDTO
    let recentMeals: [String]
    let pantryItems: [String]?
    let date: String
}

public struct MealPlanPayload: Encodable, Sendable {
    let profile: UserProfileDTO
    let preferences: [String: String]?
}

public struct MealSuggestionResponse: Decodable, Sendable {
    public let suggestions: [SuggestedMeal]
}

public struct SuggestedMeal: Decodable, Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    public let description: String?
    public let macros: Macros
    public let mealType: String?
}

public struct PhotoAnalysisResponse: Decodable, Sendable {
    public let meals: [SuggestedMeal]
}

/// A menu item ranked against the user's remaining macros (`/api/meals/analyze-menu`, Rico restaurant picks).
public struct MenuPick: Decodable, Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let description: String?
    public let estimatedMacros: Macros
    /// "official" when from restaurant-published nutrition; otherwise an estimate.
    public let source: String?
    public let fitScore: Int?
    public let fitReason: String?
    /// "Macro approved" — a top pick that fits the remaining budget.
    public let recommended: Bool?

    public var isApproved: Bool { recommended == true }
}

public struct MenuAnalysisResponse: Decodable, Sendable {
    public let items: [MenuPick]
    public let restaurantName: String?
    public let remainingMacros: Macros?
}

public struct RestaurantPicks: Decodable, Hashable, Sendable {
    public let restaurant: String
    public let items: [MenuPick]
}

public struct NutritionLookupResponse: Decodable, Sendable {
    public let name: String
    public let macros: Macros
    public let confidence: String?
    public let source: String?

    enum CodingKeys: String, CodingKey {
        case name, food, macros, nutrition, confidence, source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedName = try c.decodeIfPresent(String.self, forKey: .name)
        let decodedFood = try c.decodeIfPresent(String.self, forKey: .food)
        let trimmedName = decodedName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedFood = decodedFood?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedName, !trimmedName.isEmpty {
            name = trimmedName
        } else if let trimmedFood, !trimmedFood.isEmpty {
            name = trimmedFood
        } else {
            name = "Meal"
        }
        if let macros = try c.decodeIfPresent(Macros.self, forKey: .macros) {
            self.macros = macros
        } else if let nutrition = try c.decodeIfPresent(Macros.self, forKey: .nutrition) {
            self.macros = nutrition
        } else {
            self.macros = .zero
        }
        confidence = try c.decodeIfPresent(String.self, forKey: .confidence)
        source = try c.decodeIfPresent(String.self, forKey: .source)
    }
}

public struct RecipeParseResponse: Decodable, Sendable {
    public let name: String
    public let servings: Int?
    public let macros: Macros
    public let ingredients: [String]?
}

public struct RecipeSuggestPayload: Encodable, Sendable {
    public let macroTargets: Macros
    public let todayMacros: Macros
    public let goal: String?
    public let mealType: String?
    public let includeDiscover: Bool

    public init(
        macroTargets: Macros,
        todayMacros: Macros,
        goal: String? = nil,
        mealType: String? = nil,
        includeDiscover: Bool = true
    ) {
        self.macroTargets = macroTargets
        self.todayMacros = todayMacros
        self.goal = goal
        self.mealType = mealType
        self.includeDiscover = includeDiscover
    }
}

public struct ScoredRecipeSuggestion: Decodable, Identifiable, Sendable {
    public var id: String
    public let name: String
    public let calories: Int
    public let protein: Int
    public let carbs: Int
    public let fat: Int
    public let recipeUrl: String?
    public let source: String?
    public let fitScore: Int
    public let fitReason: String
}

public struct RecipeSuggestResponse: Decodable, Sendable {
    public let suggestions: [ScoredRecipeSuggestion]
}

public struct RecipeSaveResponse: Decodable, Sendable {
    public let recipe: SavedRecipeDTO
    public let savedCount: Int
}
