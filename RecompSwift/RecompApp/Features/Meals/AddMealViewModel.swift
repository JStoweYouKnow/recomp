import Foundation
import RefactorKit

/// Owns the networking / AI-analysis orchestration for `AddMealSheet`, keeping the
/// view focused on form bindings. Loading flags, results, and per-mode error strings
/// live here; form fields (name/macros) stay in the view since they drive `TextField`s,
/// so the field-populating methods return their results for the view to apply.
@MainActor
@Observable
final class AddMealViewModel {
    private let mealService = MealService()

    var analysisResults: [SuggestedMeal] = []

    /// Per-mode loading so Photo analyzing doesn't disable Voice Parse, etc.
    var isAnalyzingPhoto = false
    var isAnalyzingMenu = false
    var isAnalyzingReceipt = false
    var isLookingUpNutrition = false
    var isParsingRecipe = false
    var isParsingVoice = false
    var isFetchingSuggestions = false

    /// Any capture mode currently in flight (toolbar / shared busy indicators).
    var isBusy: Bool {
        isAnalyzingPhoto
            || isAnalyzingMenu
            || isAnalyzingReceipt
            || isLookingUpNutrition
            || isParsingRecipe
            || isParsingVoice
            || isFetchingSuggestions
    }

    /// Legacy alias used by older call sites that only need "something is running".
    var isAnalyzing: Bool { isBusy }

    var voiceParseError: String?
    var recipeParseError: String?
    var foodSearchError: String?
    var suggestError: String?
    var menuScanError: String?
    var receiptScanError: String?
    var photoParseError: String?

    /// Ranked menu items from the last menu scan (separate from `analysisResults` so they
    /// can carry "macro approved" badges and one-tap logging).
    var menuPicks: [MenuPick] = []
    var menuRestaurant: String?

    func analyzePhoto(data: Data) async {
        isAnalyzingPhoto = true
        photoParseError = nil
        defer { isAnalyzingPhoto = false }
        do {
            analysisResults = try await mealService.analyzePhoto(imageData: data)
            if analysisResults.isEmpty {
                photoParseError = "Couldn't identify food in that photo. Try a clearer shot."
            }
        } catch {
            analysisResults = []
            photoParseError = Self.userFacing(error, fallback: "Photo analysis failed")
        }
    }

    func analyzeMenu(data: Data, remaining: Macros?, date: String) async {
        isAnalyzingMenu = true
        menuPicks = []
        menuRestaurant = nil
        menuScanError = nil
        defer { isAnalyzingMenu = false }
        do {
            let response = try await mealService.analyzeMenu(imageData: data, remaining: remaining, date: date)
            menuPicks = response.items
            menuRestaurant = response.restaurantName
            if response.items.isEmpty {
                menuScanError = "Couldn't read any menu items. Try a clearer screenshot."
            }
        } catch {
            menuScanError = Self.userFacing(error, fallback: "Menu scan failed")
        }
    }

    func analyzeReceipt(data: Data) async {
        isAnalyzingReceipt = true
        receiptScanError = nil
        defer { isAnalyzingReceipt = false }
        do {
            analysisResults = try await mealService.analyzeReceipt(imageData: data)
            if analysisResults.isEmpty {
                receiptScanError = "Couldn't read items from that receipt."
            }
        } catch {
            analysisResults = []
            receiptScanError = Self.userFacing(error, fallback: "Receipt scan failed")
        }
    }

    /// Returns the looked-up nutrition so the view can populate its macro fields; `nil` on error.
    func lookupNutrition(query: String) async -> NutritionLookupResponse? {
        isLookingUpNutrition = true
        foodSearchError = nil
        defer { isLookingUpNutrition = false }
        do {
            return try await mealService.lookupNutrition(query: query)
        } catch {
            foodSearchError = Self.userFacing(error, fallback: "Nutrition lookup failed")
            return nil
        }
    }

    /// Returns the parsed recipe so the view can populate its macro fields; `nil` on error.
    func parseRecipe(url: String) async -> RecipeParseResponse? {
        isParsingRecipe = true
        recipeParseError = nil
        defer { isParsingRecipe = false }
        do {
            return try await mealService.parseRecipeUrl(url)
        } catch {
            recipeParseError = Self.userFacing(error, fallback: "Couldn't parse that recipe")
            return nil
        }
    }

    func parseVoiceTranscript(_ transcript: String) async {
        voiceParseError = nil
        isParsingVoice = true
        defer { isParsingVoice = false }
        do {
            let meals = try await mealService.parseVoiceMeals(transcript: transcript)
            analysisResults = meals
            if meals.isEmpty {
                voiceParseError = "No meals returned. Try adding more detail (food names and amounts)."
            }
        } catch {
            analysisResults = []
            voiceParseError = Self.userFacing(error, fallback: "Couldn't parse that transcript")
        }
    }

    func fetchSuggestions(profile: UserProfileDTO, date: String) async {
        isFetchingSuggestions = true
        suggestError = nil
        defer { isFetchingSuggestions = false }
        do {
            try await mealService.fetchSuggestions(profile: profile, date: date)
            analysisResults = mealService.suggestions
        } catch {
            suggestError = Self.userFacing(error, fallback: "Couldn't load suggestions")
        }
    }

    private static func userFacing(_ error: Error, fallback: String) -> String {
        if let api = error as? APIError {
            if api.isConnectivityFailure {
                return "You're offline — reconnect and try again."
            }
            return api.errorDescription ?? fallback
        }
        if let url = error as? URLError, url.code == .notConnectedToInternet || url.code == .timedOut {
            return "You're offline — reconnect and try again."
        }
        return (error as? LocalizedError)?.errorDescription ?? fallback
    }
}
