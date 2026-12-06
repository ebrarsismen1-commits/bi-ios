import SwiftUI

/// "bi' ile konuş": a short conversation about sleep, stress, food and habits.
struct ChatView: View {
    @Environment(AppModel.self) private var model
    @State private var chat: ChatModel
    @State private var draft = ""
    @State private var showsConsent = false
    @FocusState private var focused: Bool

    init(assistant: Assistant) {
        _chat = State(initialValue: ChatModel(assistant: assistant))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    intro
                    ForEach(chat.turns) { turn in bubble(turn).id(turn.id) }
                    if chat.isSending {
                        ProgressView().padding(.leading, 8)
                            .accessibilityLabel("bi' yazıyor")
                    }
                    if let error = chat.error { failure(error) }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: chat.turns.count) {
                withAnimation { proxy.scrollTo(chat.turns.last?.id, anchor: .bottom) }
            }
        }
        .safeAreaInset(edge: .bottom) { composer }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("bi' ile konuş")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsConsent) { AssistantConsentView(onAllow: send) }
        .onAppear { if !model.assistantAllowed { showsConsent = true } }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Uykun, stresin, öğünlerin ya da yeni bir alışkanlık… Aklına takılanı sor.")
                .font(Theme.text(.body))
            Text("bi' bir doktor ya da diyetisyen değil; yanıtlar genel bilgidir. Acil bir durumda 112'yi ara.")
                .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
        }
        .card(padding: 14, radius: 18)
    }

    private func bubble(_ turn: ChatTurn) -> some View {
        let mine = turn.role == .user
        let text = (try? AttributedString(
            markdown: turn.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(turn.text)
        return HStack {
            if mine { Spacer(minLength: 48) }
            Text(text)
                .font(Theme.text(.body))
                .foregroundStyle(mine ? Color.white : Theme.ink)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(mine ? Theme.teal : Color.white, in: RoundedRectangle(cornerRadius: 18))
            if !mine { Spacer(minLength: 48) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(mine ? "Sen: \(turn.text)" : "bi': \(turn.text)")
    }

    private func failure(_ error: AssistantError) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(error.message).font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            if error != .limitReached {
                Button("Tekrar dene") { Task { await chat.retry() } }
                    .font(Theme.text(.label, .semibold))
                    .foregroundStyle(Theme.teal)
                    .frame(minHeight: 44)
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Bi' şey yaz…", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($focused)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Theme.line, lineWidth: 1.5))
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(Theme.text(.headline, .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
                    .background(Theme.fuchsia.opacity(canSend ? 1 : 0.4), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Gönder")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.ground)
    }

    private var canSend: Bool { ChatModel.canSend(draft) && !chat.isSending }

    private func send() {
        guard canSend else { return }
        guard model.assistantAllowed else {
            showsConsent = true
            return
        }
        let text = draft
        draft = ""
        Task { await chat.send(text) }
    }
}
