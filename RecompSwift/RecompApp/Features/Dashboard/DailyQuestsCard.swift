import SwiftUI
import SwiftData
import RefactorKit

struct DailyQuestsCard: View {
    @Environment(\.modelContext) private var context
    @Environment(AppCoordinator.self) private var coordinator
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var allMeals: [MealEntry]
    @State private var planService = PlanService()
    @State private var waterLogged = false

    private var todaysMeals: [MealEntry] {
        let today = DateHelpers.todayString()
        return allMeals.filter { DateHelpers.calendarDay(from: $0.date) == today }
    }

    private var quests: [(id: String, title: String, done: Bool)] {
        let consumed = todaysMeals.reduce(Macros.zero) { $0.adding($1.macros) }
        let targets = planService.todaysTargets(context: context)
        let workoutDone = workoutCompletedToday

        return [
            ("meals", "Log 3 meals", todaysMeals.count >= 3),
            ("protein", "Hit protein target", consumed.protein >= targets.protein),
            ("water", "Drink 2L water", waterLogged),
            ("workout", "Complete workout", workoutDone),
        ]
    }

    private var workoutCompletedToday: Bool {
        let todayKey = DateHelpers.todayString()
        guard let plan = planService.currentPlan(context: context),
              let idx = planService.todaysWorkoutPlanIndex(context: context),
              let day = planService.todaysWorkout(context: context)
        else { return false }
        return WorkoutService.shared.isWorkoutDayFullyComplete(day, dayKey: todayKey, planIndex: idx, planId: plan.id)
    }

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(quests, id: \.id) { quest in
                    Button {
                        handleQuestTap(quest.id)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: quest.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(quest.done ? Color.appSuccess : Color.secondary)
                                .font(.caption)

                            Text(quest.title)
                                .font(.caption)
                                .strikethrough(quest.done)
                                .foregroundStyle(quest.done ? .secondary : .primary)

                            Spacer(minLength: 0)

                            if quest.id == "meals" {
                                Text("\(todaysMeals.count)/3")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            } else if !quest.done {
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(quest.title)
                    .accessibilityValue(quest.done ? "Completed" : "Not completed")
                    .accessibilityHint(questHint(quest.id))
                }
            }
        } label: {
            Label("Daily Quests", systemImage: "star")
                .font(.caption.weight(.medium))
        }
    }

    private func handleQuestTap(_ id: String) {
        switch id {
        case "meals", "protein":
            coordinator.navigate(to: .meals)
        case "workout":
            coordinator.navigate(to: .workouts)
        case "water":
            withAnimation { waterLogged.toggle() }
        default:
            break
        }
    }

    private func questHint(_ id: String) -> String {
        switch id {
        case "meals", "protein": return "Opens Meals"
        case "workout": return "Opens Workouts"
        case "water": return "Marks water goal complete"
        default: return ""
        }
    }
}
