import SwiftUI
import SwiftData
import RefactorKit

struct CoachChatView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.syncEngine) private var syncEngine
    @Environment(AuthService.self) private var auth
    @State private var coachService = CoachService()
    @State private var planService = PlanService()
    @State private var messageText = ""
    @State private var scrollProxy: ScrollViewProxy?
    @State private var sendError: String?
    @State private var isRegeneratingPlan = false
    @State private var showClearConfirm = false
    @State private var speechTranscription = MealSpeechTranscription()
    @State private var mealEditToken: EditableMealToken?
    @State private var editingReceipt: (messageId: String, id: String, date: String)?
    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if coachService.messages.isEmpty && !coachService.isResponding {
                            emptyCoachState
                                .padding(.top, 48)
                        }

                        ForEach(coachService.messages, id: \.id) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                            if let receipts = coachService.mealReceipts[message.id] {
                                ForEach(receipts) { receipt in
                                    LoggedMealReceiptCard(
                                        receipt: receipt,
                                        onEdit: { beginEdit(receipt, messageId: message.id) },
                                        onUndo: {
                                            coachService.undoLoggedMeal(receipt, messageId: message.id, context: context)
                                        }
                                    )
                                }
                            }
                            if let picks = coachService.restaurantPicks[message.id] {
                                RestaurantPicksCard(
                                    picks: picks,
                                    isLogged: { coachService.loggedPickKeys.contains("\(message.id)#\($0.name)") },
                                    onLog: { pick in
                                        coachService.logRestaurantPick(
                                            pick,
                                            restaurant: picks.restaurant,
                                            messageId: message.id,
                                            context: context
                                        )
                                        ToastCenter.show("Logged \(pick.name)", type: .success)
                                    }
                                )
                            }
                        }

                        if coachService.isResponding {
                            HStack {
                                ProgressView()
                                    .scaleEffect(0.8)
                                Text("Ref is thinking...")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                            .padding(.horizontal)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Ref is thinking")
                        }
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .onAppear { scrollProxy = proxy }
                .onChange(of: coachService.messages.count) { _, _ in
                    if let last = coachService.messages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
            // Attached to the container rather than the inner ScrollView. Keyboard
            // avoidance is driven by the safe area of the view the inset is attached to;
            // hanging it off a ScrollView nested inside a ScrollViewReader is the fragile
            // placement that lets the bar end up behind the keyboard.
            .safeAreaInset(edge: .bottom) {
                inputBar
            }
            .navigationTitle("Ref")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Clear History", role: .destructive) {
                            showClearConfirm = true
                        }
                        .disabled(coachService.messages.isEmpty)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Chat options")
                }
                // Keep this. Removing it to stop the "Done" pill covering the send button
                // regressed something worse: without a keyboard accessory in the responder
                // chain, the bottom input bar ended up *behind* the keyboard, so you could
                // not read what you were typing. The covered button is the lesser bug.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isInputFocused = false }
                }
            }
            .onAppear {
                coachService.loadHistory(context: context)
            }
            .alert("Ref couldn't respond", isPresented: Binding(
                get: { sendError != nil },
                set: { if !$0 { sendError = nil } }
            )) {
                Button("Try Again") {
                    let text = messageText
                    guard !text.isEmpty else {
                        sendError = nil
                        return
                    }
                    sendError = nil
                    Task { await sendCoachMessage(text) }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text(sendError ?? "")
            }
            .sheet(item: $mealEditToken, onDismiss: refreshEditedReceipt) { token in
                EditMealSheet(meal: token.meal)
            }
            .confirmationDialog(
                "Clear chat history?",
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button("Clear History", role: .destructive) {
                    coachService.clearHistory(context: context)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes your conversation with Ref on this device.")
            }
            .overlay {
                if isRegeneratingPlan || planService.isGenerating {
                    ZStack {
                        Color.black.opacity(0.35).ignoresSafeArea()
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("Building your new plan…")
                                .font(.subheadline.weight(.medium))
                            Text("This can take up to a minute.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
        }
    }

    private var emptyCoachState: some View {
        VStack(spacing: 16) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 40))
                .foregroundStyle(Color.appAccent.opacity(0.8))
                .accessibilityHidden(true)
            Text("Ask Ref")
                .font(.title3.weight(.semibold))
            Text("Meal ideas, workout swaps, recovery tips — Ref answers from your plan and history.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 8) {
                suggestionChip("What should I eat next?")
                suggestionChip("Swap today’s workout for home")
                suggestionChip("Am I hitting protein this week?")
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private func suggestionChip(_ text: String) -> some View {
        Button {
            messageText = text
            isInputFocused = true
        } label: {
            Text(text)
                .font(.subheadline)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(.horizontal, 14)
                .background(Color.recompSurface, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Suggested prompt: \(text)")
    }

    private var inputBar: some View {
        VStack(spacing: 4) {
            Divider()

            if let micError = speechTranscription.errorMessage {
                Text(micError)
                    .font(.caption)
                    .foregroundStyle(Color.appError)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 12) {
                Button {
                    if speechTranscription.isRecording {
                        speechTranscription.stopRecording()
                    } else {
                        Task { await speechTranscription.startRecording() }
                    }
                } label: {
                    Image(systemName: speechTranscription.isRecording ? "stop.circle.fill" : "mic.fill")
                        .font(.title3)
                        .foregroundStyle(speechTranscription.isRecording ? Color.appError : Color.appAccent)
                        .symbolEffect(.pulse, isActive: speechTranscription.isRecording)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(speechTranscription.isRecording ? "Stop recording" : "Start voice input")
                .onChange(of: speechTranscription.isRecording) { wasRecording, isNowRecording in
                    if wasRecording && !isNowRecording {
                        let transcript = speechTranscription.transcript
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !transcript.isEmpty {
                            messageText = transcript
                        }
                    }
                }

                TextField("Ask Ref anything...", text: $messageText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(4)
                    .focused($isInputFocused)

                Button {
                    let text = messageText
                    messageText = ""
                    isInputFocused = false
                    Task { await sendCoachMessage(text) }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(messageText.isEmpty ? Color.recompMuted : Color.appAccent)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Send message")
                .disabled(messageText.isEmpty || coachService.isResponding)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(.regularMaterial)
    }

    private func beginEdit(_ receipt: LoggedMealReceipt, messageId: String) {
        let mealId = receipt.id
        let mealDate = receipt.date
        var descriptor = FetchDescriptor<MealEntry>(
            predicate: #Predicate { $0.id == mealId && $0.date == mealDate }
        )
        descriptor.fetchLimit = 1
        guard let meal = (try? context.fetch(descriptor))?.first else { return }
        editingReceipt = (messageId, receipt.id, receipt.date)
        mealEditToken = EditableMealToken(meal)
    }

    private func refreshEditedReceipt() {
        guard let editing = editingReceipt else { return }
        coachService.refreshReceipt(
            id: editing.id,
            date: editing.date,
            messageId: editing.messageId,
            context: context
        )
        editingReceipt = nil
    }

    @MainActor
    private func sendCoachMessage(_ text: String) async {
        do {
            try await coachService.sendMessage(text, context: context)
            if coachService.shouldRegeneratePlan {
                isRegeneratingPlan = true
                defer { isRegeneratingPlan = false }
                _ = try await planService.regeneratePlan(
                    context: context,
                    options: coachService.pendingRegenerateOptions
                )
            }
            await syncEngine?.markDirty()
            _ = await syncEngine?.syncNow()
            try? await syncEngine?.fetchAndApply()
            auth.refreshCurrentUserFromStore()
        } catch {
            sendError =
                (error as? LocalizedError)?.errorDescription
                ?? (error as? APIError)?.errorDescription
                ?? error.localizedDescription
            messageText = text
        }
    }
}

private struct LoggedMealReceiptCard: View {
    let receipt: LoggedMealReceipt
    let onEdit: () -> Void
    let onUndo: () -> Void

    private var dateLabel: String {
        guard let date = DateHelpers.date(from: receipt.date) else { return receipt.date }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private var servingLabel: String {
        receipt.servings == 1 ? "1 serving" : "\(PlateLoading.label(receipt.servings)) servings"
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Logged")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.appAccentText)
                Text(receipt.name)
                    .font(.body.weight(.semibold))
                Text("\(servingLabel) · \(dateLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(receipt.calories) kcal · \(Int(receipt.protein.rounded())) g protein")
                    .font(.subheadline.monospacedDigit())
                if let source = receipt.source, !source.isEmpty {
                    Text(source)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Button("Edit", action: onEdit)
                        .frame(minHeight: 44)
                    Button("Undo", role: .destructive, action: onUndo)
                        .frame(minHeight: 44)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.recompSurface, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityElement(children: .contain)
            Spacer(minLength: 24)
        }
    }
}

struct MessageBubble: View {
    let message: CoachMessage
    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 60) }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(Font.body)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(isUser ? Color.appAccent : Color.recompSurface)
                    .foregroundStyle(isUser ? Color.white : Color.recompForeground)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                Text(message.timestamp, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(isUser ? "You" : "Ref")
            .accessibilityValue(message.content)

            if !isUser { Spacer(minLength: 60) }
        }
    }
}

/// The Ref's ranked picks for a restaurant, each loggable with one tap.
private struct RestaurantPicksCard: View {
    let picks: RestaurantPicks
    let isLogged: (MenuPick) -> Bool
    let onLog: (MenuPick) -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(picks.restaurant)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(picks.items) { pick in
                    MenuPickRow(pick: pick, isLogged: isLogged(pick), onLog: { onLog(pick) })
                    if pick.id != picks.items.last?.id { Divider() }
                }
            }
            .padding(12)
            .background(Color.recompSurface, in: RoundedRectangle(cornerRadius: 14))
            Spacer(minLength: 24)
        }
    }
}
