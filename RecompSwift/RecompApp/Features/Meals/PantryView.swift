import SwiftUI
import SwiftData
import RefactorKit

struct PantryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.syncEngine) private var syncEngine
    @Query(sort: \PantryItem.addedAt, order: .reverse)
    private var items: [PantryItem]

    @State private var showAdd = false
    @State private var newName = ""
    @AppStorage("pantryLastCategory") private var lastCategoryRaw: String = PantryCategory.protein.rawValue
    @State private var newCategory: PantryCategory = .protein
    @State private var saveError: String?

    var body: some View {
        Group {
            if items.isEmpty {
                EmptyStateView(
                    icon: "refrigerator",
                    title: "Pantry Empty",
                    subtitle: "Add items to get personalized meal suggestions",
                    actionTitle: "Add Item"
                ) { showAdd = true }
            } else {
                List {
                    ForEach(PantryCategory.allCases) { category in
                        let categoryItems = items.filter { $0.category == category }
                        if !categoryItems.isEmpty {
                            Section(category.displayName) {
                                ForEach(categoryItems, id: \.id) { item in
                                    HStack {
                                        Text(item.name)
                                        Spacer()
                                        if let exp = item.expiresAt {
                                            Text(exp, style: .date)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel("\(item.name), \(category.displayName)")
                                }
                                .onDelete { indices in
                                    for i in indices { context.delete(categoryItems[i]) }
                                    do { try context.save() } catch { saveError = error.localizedDescription }
                                    Task { await syncEngine?.markDirty() }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Add pantry item")
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    Section("Item") {
                        TextField("Name", text: $newName)
                            .textInputAutocapitalization(.words)
                    }
                    Section("Category") {
                        Picker("Category", selection: $newCategory) {
                            ForEach(PantryCategory.allCases) { category in
                                Text(category.displayName).tag(category)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                }
                .navigationTitle("Add Pantry Item")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            newName = ""
                            showAdd = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            context.insert(PantryItem(name: trimmed, category: newCategory))
                            lastCategoryRaw = newCategory.rawValue
                            newName = ""
                            showAdd = false
                            do { try context.save() } catch { saveError = error.localizedDescription }
                            Task { await syncEngine?.markDirty() }
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .onAppear {
                newCategory = PantryCategory(rawValue: lastCategoryRaw) ?? .protein
            }
        }
        .alert("Save Failed", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }
}

private extension PantryCategory {
    var displayName: String {
        switch self {
        case .protein: return "Protein"
        case .carb: return "Carbs"
        case .fat: return "Fats"
        case .produce: return "Produce"
        case .dairy: return "Dairy"
        case .spice: return "Spices"
        case .other: return "Other"
        }
    }
}
