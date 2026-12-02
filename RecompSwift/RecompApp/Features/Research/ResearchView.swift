import SwiftUI
import RefactorKit

struct ResearchView: View {
    @State private var researchService = ResearchService()
    @State private var query = ""
    @State private var searchError: String?
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                TextField("Search nutrition & fitness research...", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .focused($isSearchFocused)
                    .submitLabel(.search)
                    .onSubmit { search() }
                    .accessibilityLabel("Research search")

                Button {
                    search()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Search research")
                .disabled(query.isEmpty || researchService.isSearching)
            }
            .padding(.horizontal)

            if researchService.isSearching {
                AsyncStateView(kind: .loading(message: "Searching research…"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else if let error = searchError {
                AsyncStateView(kind: .error(message: error, retryTitle: "Try Again", retry: { search() }))
                    .frame(maxHeight: .infinity)
            } else if let result = researchService.result {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(result.answer)
                            .font(.body)

                        if let sources = result.sources, !sources.isEmpty {
                            Divider()
                            Text("Sources")
                                .font(.headline)
                            ForEach(sources) { source in
                                if let url = URL(string: source.url) {
                                    Link(destination: url) {
                                        HStack {
                                            Text(source.title)
                                                .font(.subheadline)
                                                .foregroundStyle(Color.appAccent)
                                            Spacer()
                                            Image(systemName: "arrow.up.right.square")
                                                .font(.caption)
                                        }
                                        .frame(minHeight: 44)
                                    }
                                    .accessibilityLabel("Source: \(source.title)")
                                    .accessibilityHint("Opens in browser")
                                }
                            }
                        }
                    }
                    .padding()
                }
            } else {
                EmptyStateView(
                    icon: "globe",
                    title: "Research",
                    subtitle: "Search for nutrition tips, exercise science, and fitness guidelines"
                )
            }
        }
        .navigationTitle("Research")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isSearchFocused = false }
            }
        }
    }

    private func search() {
        searchError = nil
        Task {
            do {
                try await researchService.search(query: query)
            } catch {
                searchError = error.localizedDescription
            }
        }
    }
}
