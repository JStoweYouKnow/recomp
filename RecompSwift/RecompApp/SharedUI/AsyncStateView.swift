import SwiftUI

/// Shared loading / error / retry chrome used across Research, Groups, Adjust, sync, etc.
struct AsyncStateView: View {
    enum Kind {
        case loading(message: String = "Loading…")
        case error(message: String, retryTitle: String = "Try Again", retry: (() -> Void)?)
    }

    let kind: Kind

    var body: some View {
        switch kind {
        case .loading(let message):
            VStack(spacing: 12) {
                ProgressView()
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding()
            .accessibilityElement(children: .combine)
            .accessibilityLabel(message)

        case .error(let message, let retryTitle, let retry):
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.appError)
                    .accessibilityHidden(true)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let retry {
                    Button(retryTitle, action: retry)
                        .buttonStyle(.borderedProminent)
                        .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding()
            .accessibilityElement(children: .contain)
        }
    }
}
