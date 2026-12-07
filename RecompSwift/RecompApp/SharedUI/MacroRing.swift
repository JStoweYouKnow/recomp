import SwiftUI
import RefactorKit

// MARK: - Macro detail model

struct MacroDetail: Identifiable, Equatable {
    var id: String { label }
    let label: String
    let current: Double
    let target: Double
    let unit: String
    let color: Color

    var progress: Double { target > 0 ? min(current / target, 1.0) : 0 }
    var pct: Int { Int((progress * 100).rounded()) }
    var remaining: Double { max(target - current, 0) }
    var overBy: Double { max(current - target, 0) }
    var isOver: Bool { current > target && target > 0 }
}

// MARK: - Ring

struct MacroRing: View {
    let current: Double
    let target: Double
    let color: Color
    let label: String
    let unit: String
    var onTap: (() -> Void)? = nil

    @ScaledMetric(relativeTo: .body) private var ringSize: CGFloat = 70
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var progress: Double {
        guard target > 0 else { return 0 }
        return min(current / target, 1.0)
    }

    private var isOverTarget: Bool { current > target && target > 0 }
    private var pct: Int { Int((progress * 100).rounded()) }

    private var spokenValue: String {
        let currentText = "\(Int(current.rounded()))"
        let targetText = "\(Int(target.rounded()))"
        if isOverTarget {
            return "\(currentText) of \(targetText) \(unit), \(pct) percent, over target"
        }
        return "\(currentText) of \(targetText) \(unit), \(pct) percent"
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                compactLayout
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue)
        .accessibilityAddTraits(onTap != nil ? .isButton : [])
        .accessibilityHint(onTap != nil ? "Shows macro details" : "")
        .onTapGesture { onTap?() }
    }

    private var compactLayout: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.15), lineWidth: 7)
                    .frame(width: ringSize, height: ringSize)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        isOverTarget ? Color.appError : color,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: ringSize, height: ringSize)
                    .shadow(color: (isOverTarget ? Color.appError : color).opacity(0.35), radius: 3)

                VStack(spacing: 1) {
                    Text("\(Int(current.rounded()))")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(isOverTarget ? Color.appError : Color.primary)
                    Text(unit)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: ringSize, height: ringSize)
            .clipShape(Circle())
            .contentShape(Circle())

            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    /// Stacked card for AX sizes so rings do not shrink into unreadable chrome.
    private var accessibilityLayout: some View {
        HStack(spacing: 12) {
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    isOverTarget ? Color.appError : color,
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .background(Circle().stroke(color.opacity(0.15), lineWidth: 6))
                .rotationEffect(.degrees(-90))
                .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                Text("\(Int(current.rounded())) / \(Int(target.rounded())) \(unit)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
            Text("\(pct)%")
                .font(.headline.monospacedDigit())
                .foregroundStyle(isOverTarget ? Color.appError : Color.primary)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(Color.recompSurface, in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
    }
}

// MARK: - Detail panel (overlay — avoids iOS 26 full-screen sheet expansion)

struct MacroDetailPanel: View {
    let detail: MacroDetail
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 12) {
                macroMiniRing
                VStack(alignment: .leading, spacing: 2) {
                    Text(detail.label)
                        .font(.title3.weight(.bold))
                    Text(detail.isOver ? "Over target" : "\(detail.pct)% of daily goal")
                        .font(.subheadline)
                        .foregroundStyle(detail.isOver ? Color.appError : Color.secondary)
                }
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Divider()

            HStack(spacing: 0) {
                statCell(
                    title: "Consumed",
                    value: formatted(detail.current),
                    unit: detail.unit,
                    color: detail.isOver ? .appError : detail.color
                )
                Divider().frame(height: 44)
                statCell(
                    title: "Target",
                    value: formatted(detail.target),
                    unit: detail.unit,
                    color: .secondary
                )
                Divider().frame(height: 44)
                if detail.isOver {
                    statCell(
                        title: "Over by",
                        value: formatted(detail.overBy),
                        unit: detail.unit,
                        color: .appError
                    )
                } else {
                    statCell(
                        title: "Remaining",
                        value: formatted(detail.remaining),
                        unit: detail.unit,
                        color: .appSuccess
                    )
                }
            }
        }
        .padding(24)
        .frame(maxWidth: 420)
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 16, y: 8)
        .accessibilityElement(children: .contain)
    }

    private var macroMiniRing: some View {
        ZStack {
            Circle()
                .stroke(detail.color.opacity(0.2), lineWidth: 5)
                .frame(width: 48, height: 48)
            Circle()
                .trim(from: 0, to: detail.progress)
                .stroke(
                    detail.isOver ? Color.appError : detail.color,
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 48, height: 48)
        }
        .frame(width: 48, height: 48)
        .clipShape(Circle())
    }

    private func statCell(title: String, value: String, unit: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .tracking(0.5)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(.title3, design: .rounded, weight: .black))
                    .monospacedDigit()
                    .foregroundStyle(color)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(color.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func formatted(_ value: Double) -> String {
        value >= 10 ? "\(Int(value.rounded()))" : String(format: "%.1f", value)
    }
}

// MARK: - Pills row

struct MacroPillsView: View {
    let consumed: Macros
    let target: Macros
    var showsTargets: Bool = true
    @Binding var activeMacro: MacroDetail?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if !showsTargets {
                Text("\(consumed.calories) kcal eaten. Macro targets appear with your plan.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("\(consumed.calories) calories eaten. No personal macro targets yet.")
            } else if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    ringCalories
                    ringProtein
                    ringCarbs
                    ringFat
                }
            } else {
                HStack(spacing: 0) {
                    ringCalories
                    Spacer()
                    ringProtein
                    Spacer()
                    ringCarbs
                    Spacer()
                    ringFat
                }
            }
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
    }

    private var ringCalories: some View {
        MacroRing(current: Double(consumed.calories), target: showsTargets ? Double(target.calories) : 0, color: .appWarm, label: "Cal", unit: "kcal") {
            presentDetail(MacroDetail(label: "Calories", current: Double(consumed.calories), target: Double(target.calories), unit: "kcal", color: .appWarm))
        }
    }

    private var ringProtein: some View {
        MacroRing(current: consumed.protein, target: showsTargets ? target.protein : 0, color: .appAccent, label: "Protein", unit: "g") {
            presentDetail(MacroDetail(label: "Protein", current: consumed.protein, target: target.protein, unit: "g", color: .appAccent))
        }
    }

    private var ringCarbs: some View {
        MacroRing(current: consumed.carbs, target: showsTargets ? target.carbs : 0, color: .appSage, label: "Carbs", unit: "g") {
            presentDetail(MacroDetail(label: "Carbs", current: consumed.carbs, target: target.carbs, unit: "g", color: .appSage))
        }
    }

    private var ringFat: some View {
        MacroRing(current: consumed.fat, target: showsTargets ? target.fat : 0, color: .appTerracotta, label: "Fat", unit: "g") {
            presentDetail(MacroDetail(label: "Fat", current: consumed.fat, target: target.fat, unit: "g", color: .appTerracotta))
        }
    }

    private func presentDetail(_ detail: MacroDetail) {
        Task { @MainActor in
            await Task.yield()
            if activeMacro?.id == detail.id {
                activeMacro = nil
            } else {
                activeMacro = detail
            }
        }
    }
}

extension View {
    /// Compact macro breakdown — custom overlay instead of `.sheet` (full-screen on first tap on iOS 26).
    func macroDetailOverlay(_ activeMacro: Binding<MacroDetail?>) -> some View {
        overlay {
            if let detail = activeMacro.wrappedValue {
                ZStack {
                    Color.black.opacity(0.35)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.2)) { activeMacro.wrappedValue = nil }
                        }
                        .accessibilityLabel("Dismiss macro details")
                        .accessibilityAddTraits(.isButton)

                    MacroDetailPanel(detail: detail) {
                        withAnimation(.easeOut(duration: 0.2)) { activeMacro.wrappedValue = nil }
                    }
                    .padding(.horizontal, 16)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
                .zIndex(50)
            }
        }
        .animation(.spring(duration: 0.28, bounce: 0.15), value: activeMacro.wrappedValue?.id)
    }
}

#Preview {
    @Previewable @State var active: MacroDetail?
    MacroPillsView(
        consumed: Macros(calories: 1200, protein: 80, carbs: 120, fat: 40),
        target: Macros(calories: 2000, protein: 150, carbs: 200, fat: 65),
        activeMacro: $active
    )
    .macroDetailOverlay($active)
    .padding()
}
