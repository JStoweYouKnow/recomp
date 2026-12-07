import SwiftUI
import SwiftData
import RefactorKit

/// Pushed destinations that used to be segments of the Meals screen.
enum MealsDestination: Hashable {
    case pantry, mealPrep, recipes
}

struct MealsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.syncEngine) private var syncEngine
    @State private var planService = PlanService()
    @State private var selectedDate = Date.now
    @State private var showAddMeal = false
    @State private var addMealPrefill: MealRecommendation?
    @State private var recTab: RecommendationCategory = .meal
    @State private var mealEditToken: EditableMealToken?
    @State private var activeMacroDetail: MacroDetail?
    @State private var refreshError: String?

    @Query(sort: \MealEntry.loggedAt, order: .reverse)
    private var allMeals: [MealEntry]

    private var mealsForDate: [MealEntry] {
        let dateStr = DateHelpers.dateString(from: selectedDate)
        return allMeals
            .filter { DateHelpers.calendarDay(from: $0.date) == dateStr }
            .sorted { $0.loggedAt < $1.loggedAt }
    }

    private var mealDates: Set<String> {
        Set(allMeals.map { DateHelpers.calendarDay(from: $0.date) })
    }

    private var recommendationResult: MemoryRecommendationsResult {
        let consumed = mealsForDate.reduce(Macros.zero) { $0.adding($1.macros) }
        let targets = planService.targets(for: selectedDate, context: context)
        return MemoryMealRecommender.recommend(
            meals: allMeals,
            targets: targets,
            consumed: consumed
        )
    }

    var body: some View {
        NavigationStack(path: Bindable(coordinator).mealsPath) {
            // One List owns the whole screen so calendar, macros, picks, and meals
            // share a single scroll rather than a nested List fighting a VStack.
            List {
                Section {
                    CalendarStripView(selectedDate: $selectedDate, dotDates: mealDates)
                        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 4, trailing: 8))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                Section {
                    MacroPillsView(
                        consumed: mealsForDate.reduce(Macros.zero) { $0.adding($1.macros) },
                        target: planService.personalTargets(for: selectedDate, plan: planService.currentPlan(context: context)) ?? .zero,
                        showsTargets: planService.personalTargets(for: selectedDate, plan: planService.currentPlan(context: context)) != nil,
                        activeMacro: $activeMacroDetail
                    )
                    .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 8, trailing: 8))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }

                if !recommendationResult.meals.isEmpty || !recommendationResult.snacks.isEmpty {
                    recommendationsSection
                }

                Section {
                    if mealsForDate.isEmpty {
                        EmptyStateView(
                            icon: "fork.knife",
                            title: "No Meals",
                            subtitle: "Tap + to log your first meal for this day",
                            actionTitle: "Add Meal"
                        ) {
                            showAddMeal = true
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .frame(minHeight: 220)
                    } else {
                        ForEach(mealsForDate, id: \.syncKey) { meal in
                            Button {
                                mealEditToken = EditableMealToken(meal)
                            } label: {
                                MealRow(meal: meal)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(meal.name), \(meal.macros.calories) calories")
                            .accessibilityHint("Opens meal editor")
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteMeal(meal)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                } header: {
                    Text(mealsForDate.isEmpty ? "Meals" : "Logged (\(mealsForDate.count))")
                }
            }
            .listStyle(.plain)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Meals")
            .coachToolbarItem()
            .onAppear(perform: consumeMealRouting)
            .onChange(of: coordinator.openAddMeal) { _, _ in consumeMealRouting() }
            .onChange(of: coordinator.openSavedRecipes) { _, _ in consumeMealRouting() }
            .navigationDestination(for: MealsDestination.self) { destination in
                switch destination {
                case .pantry:   PantryView().navigationTitle("Pantry")
                case .mealPrep: MealPrepView().navigationTitle("Meal Prep")
                case .recipes:  SavedRecipesView().navigationTitle("Saved Recipes")
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddMeal = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Add meal")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        NavigationLink(value: MealsDestination.pantry) {
                            Label("Pantry", systemImage: "cabinet")
                        }
                        NavigationLink(value: MealsDestination.mealPrep) {
                            Label("Meal Prep", systemImage: "takeoutbag.and.cup.and.straw")
                        }
                        NavigationLink(value: MealsDestination.recipes) {
                            Label("Saved Recipes", systemImage: "book")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("More meal tools")
                }
            }
            .sheet(isPresented: $showAddMeal) {
                AddMealSheet(
                    date: DateHelpers.dateString(from: selectedDate),
                    prefill: addMealPrefill
                )
            }
            .onChange(of: showAddMeal) { _, open in
                if !open { addMealPrefill = nil }
            }
            .sheet(item: $mealEditToken) { token in
                EditMealSheet(meal: token.meal)
            }
            .refreshable {
                guard let engine = syncEngine else { return }
                do {
                    try await engine.fetchAndApply()
                    refreshError = nil
                } catch {
                    refreshError = error.localizedDescription
                }
            }
            .alert("Couldn't refresh meals", isPresented: Binding(
                get: { refreshError != nil },
                set: { if !$0 { refreshError = nil } }
            )) {
                Button("Try Again") {
                    Task {
                        guard let engine = syncEngine else { return }
                        do {
                            try await engine.fetchAndApply()
                            refreshError = nil
                        } catch {
                            refreshError = error.localizedDescription
                        }
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text(refreshError ?? "")
            }
            .macroDetailOverlay($activeMacroDetail)
        }
    }

    @ViewBuilder
    private var recommendationsSection: some View {
        let result = recommendationResult
        let items = recTab == .meal ? result.meals : result.snacks

        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Recommended for you")
                            .font(.subheadline.weight(.semibold))
                        Text("From your history · \(result.budget.calories) cal left")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("Category", selection: $recTab) {
                        Text("Meals").tag(RecommendationCategory.meal)
                        Text("Snacks").tag(RecommendationCategory.snack)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 180)
                }

                if items.isEmpty {
                    Text(recTab == .snack
                         ? "Log a few snacks to get picks here."
                         : "No meal matches right now.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(items) { item in
                                Button {
                                    addMealPrefill = item
                                    showAddMeal = true
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.name)
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        Text("\(item.macros.calories) cal · P \(Int(item.macros.protein))g")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(item.fitReason)
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                            .lineLimit(1)
                                    }
                                    .frame(width: 150, alignment: .leading)
                                    .padding(10)
                                    .frame(minHeight: 44, alignment: .topLeading)
                                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(item.name), \(item.macros.calories) calories")
                                .accessibilityHint("Logs this recommendation")
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 4)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
    }

    private func consumeMealRouting() {
        if coordinator.openAddMeal {
            showAddMeal = true
            coordinator.openAddMeal = false
        }
        if coordinator.openSavedRecipes {
            coordinator.mealsPath.append(MealsDestination.recipes)
            coordinator.openSavedRecipes = false
        }
    }

    private func deleteMeal(_ meal: MealEntry) {
        PendingMealDeletions.record(id: meal.id, date: meal.date)
        context.delete(meal)
        do {
            try context.save()
            Task { @MainActor in
                await syncEngine?.markDirty()
            }
            Task { @MainActor in
                await Task.yield()
                Haptics.impact(.rigid)
                MealChangeNotifier.postLocalMealsChanged()
                ToastCenter.show("Meal deleted", type: .info)
            }
        } catch {
            context.rollback()
            Haptics.error()
            ToastCenter.show("Couldn't delete that meal — try again", type: .error)
        }
    }
}

struct MealRow: View {
    let meal: MealEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(meal.mealType.rawValue.capitalized)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.appAccent.opacity(0.1), in: Capsule())

                Spacer()

                Text("\(meal.macros.calories) cal")
                    .font(.subheadline.weight(.medium))

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }

            Text(meal.name)
                .font(.body)
                .multilineTextAlignment(.leading)

            HStack(spacing: 12) {
                Text("P: \(Int(meal.macros.protein))g")
                Text("C: \(Int(meal.macros.carbs))g")
                Text("F: \(Int(meal.macros.fat))g")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let notes = meal.notes, !notes.isEmpty {
                Text(notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
