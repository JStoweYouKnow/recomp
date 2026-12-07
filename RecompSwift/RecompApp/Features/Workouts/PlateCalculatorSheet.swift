import SwiftUI
import RefactorKit

/// Shows the plates to put on each side of the bar for a target weight, and can write
/// the loadable weight back into the set the lifter is logging.
struct PlateCalculatorSheet: View {
    let unit: MassUnit
    let initialTarget: Double?
    let setCount: Int
    let onApply: (_ setIndex: Int, _ weight: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var targetText = ""
    @State private var barWeight: Double
    @State private var includeSecondaryPlate = true
    @State private var setIndex: Int

    init(
        unit: MassUnit,
        initialTarget: Double?,
        setCount: Int,
        initialSetIndex: Int,
        onApply: @escaping (_ setIndex: Int, _ weight: String) -> Void
    ) {
        self.unit = unit
        self.initialTarget = initialTarget
        self.setCount = max(setCount, 1)
        self.onApply = onApply
        _barWeight = State(initialValue: PlateLoading.defaultBar(unit: unit))
        _setIndex = State(initialValue: min(max(initialSetIndex, 0), max(setCount, 1) - 1))
        if let initialTarget {
            _targetText = State(initialValue: PlateLoading.label(initialTarget))
        }
    }

    private var target: Double? {
        let normalized = targetText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else { return nil }
        return value
    }

    private var result: PlateLoading.Result? {
        guard let target else { return nil }
        return PlateLoading.load(
            target: target,
            bar: barWeight,
            availablePlates: PlateLoading.availablePlates(unit: unit, includeSecondaryPlate: includeSecondaryPlate)
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Target") {
                    TextField("Weight (\(unit.label))", text: $targetText)
                        .keyboardType(.decimalPad)
                        .accessibilityLabel("Target weight in \(unit.label)")
                    Picker("Apply to", selection: $setIndex) {
                        ForEach(0..<setCount, id: \.self) { index in
                            Text("Set \(index + 1)").tag(index)
                        }
                    }
                }

                Section("Bar") {
                    Picker("Bar weight", selection: $barWeight) {
                        ForEach(PlateLoading.barOptions(unit: unit), id: \.self) { option in
                            Text("\(PlateLoading.label(option)) \(unit.label)").tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle(secondaryPlateTitle, isOn: $includeSecondaryPlate)
                }

                Section("Each side") {
                    if let result {
                        if result.platesPerSide.isEmpty {
                            Text(result.remainder < -0.05
                                 ? "The bar is already heavier than the target."
                                 : "Empty bar.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(result.platesPerSide, id: \.weight) { plate in
                                LabeledContent {
                                    Text("\(plate.countPerSide)")
                                        .monospacedDigit()
                                        .fontWeight(.semibold)
                                } label: {
                                    Text("\(PlateLoading.label(plate.weight)) \(unit.label)")
                                }
                                .accessibilityLabel("\(PlateLoading.label(plate.weight)) \(unit.label) plates")
                                .accessibilityValue("\(plate.countPerSide) per side")
                            }
                        }

                        LabeledContent("On the bar") {
                            Text("\(PlateLoading.label(result.loadedWeight)) \(unit.label)")
                                .monospacedDigit()
                                .fontWeight(.semibold)
                        }
                        if result.remainder >= 0.05 {
                            Text("\(PlateLoading.label(result.remainder)) \(unit.label) under the target. This is the heaviest load that does not go over.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else if result.remainder <= -0.05 {
                            Text("The bar alone is \(PlateLoading.label(abs(result.remainder))) \(unit.label) over the target.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Enter a weight to see the plates.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Plate calculator")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(applyTitle) {
                        guard let result else { return }
                        onApply(setIndex, PlateLoading.label(result.loadedWeight))
                    }
                    .disabled(result == nil)
                }
            }
        }
    }

    private var applyTitle: String {
        guard let result else { return "Use weight" }
        return "Use \(PlateLoading.label(result.loadedWeight)) \(unit.label) for set \(setIndex + 1)"
    }

    private var secondaryPlateTitle: String {
        switch unit {
        case .pounds: return "Gym has 35 lb plates"
        case .kilograms: return "Gym has 15 kg plates"
        }
    }
}
