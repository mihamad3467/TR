import SwiftUI
import UIKit

struct MajorChatView: View {
    @EnvironmentObject var store: AppStore
    @State private var input = ""
    @State private var running = false
    @State private var liveSteps: [MTToolStep] = []
    @State private var activeTask: Task<Void, Never>?

    private var key: String { store.activeProject?.id.uuidString ?? "global" }
    private var messages: [MTChatMessage] { store.chatHistories[key] ?? [] }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if messages.isEmpty {
                                VStack(spacing: 10) {
                                    Text(">_").font(MT.mono(30, weight: .bold))
                                        .frame(width: 64, height: 64)
                                        .mtCard(radius: 16)
                                    Text("MAJOR — المساعد الذكي الواحد").font(.headline.weight(.bold)).foregroundColor(MT.primary)
                                    Text("اكتب فكرة مشروع أو أمر تطوير. يقوم MAJOR فعلياً بإنشاء الملفات وتشغيل الكود وفحص المخرجات وإصلاح الأخطاء.")
                                        .font(.caption)
                                        .multilineTextAlignment(.center)
                                        .foregroundColor(MT.muted)
                                        .padding(.horizontal)
                                    HStack(spacing: 6) {
                                        MTBadge(text: "write_file")
                                        MTBadge(text: "run_js")
                                        MTBadge(text: "terminal")
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 28)
                            }

                            ForEach(messages) { msg in
                                MTMessageCard(msg: msg)
                                    .id(msg.id)
                            }

                            if running {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        ProgressView().tint(MT.primary).scaleEffect(0.8)
                                        Text("MAJOR ينفّذ المهمة...")
                                            .font(MT.mono(12, weight: .bold))
                                            .foregroundColor(MT.primary)
                                        Spacer()
                                        Button("إيقاف") { activeTask?.cancel(); running = false }
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(MT.primary)
                                    }
                                    ForEach(liveSteps) { st in
                                        Text("• \(st.toolName): \(st.succeeded ? "تم" : "خطأ")")
                                            .font(MT.mono(10))
                                            .foregroundColor(MT.muted)
                                    }
                                }
                                .padding(12)
                                .mtCard()
                                .id("live_box")
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last?.id { withAnimation { proxy.scrollTo(last, anchor: .bottom) } }
                    }
                }

                HStack(spacing: 8) {
                    TextField("اكتب طلبك لـ MAJOR...", text: $input, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(MT.surface)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MT.border, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundColor(MT.primary)
                    Button(action: send) {
                        Image(systemName: running ? "stop.circle.fill" : "arrow.up.circle.fill")
                            .font(.title2)
                            .foregroundColor(MT.primary)
                    }
                }
                .padding()
                .background(MT.bg)
            }
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("المساعد الذكي — MAJOR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        store.chatHistories[key] = []
                        store.persist()
                    } label: { Image(systemName: "trash").foregroundColor(MT.primary) }
                }
            }
        }
    }

    private func send() {
        if running {
            activeTask?.cancel()
            running = false
            return
        }
        let prompt = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        input = ""
        liveSteps = []

        var hist = messages
        hist.append(MTChatMessage(role: "user", text: prompt))
        store.chatHistories[key] = hist
        store.persist()
        running = true

        activeTask = Task {
            let apiKey = KeychainStore.read(for: store.keyGemini) ?? ""
            let filesList = store.activeProject.map { store.ws.listAllFilesRecursive(projectFolder: $0.folderName).map { $0.relativePath }.joined(separator: ", ") } ?? "none"
            let ctx = "Active project: \(store.activeProject?.name ?? "none"). Remote Linux enabled: \(store.useRemoteLinux). Files: \(filesList)"
            do {
                let res = try await store.ai.runAutonomousLoop(
                    apiKey: apiKey,
                    model: store.geminiModel,
                    proxyURL: store.backendProxyURL,
                    projectContext: ctx,
                    userPrompt: prompt,
                    history: Array(hist.dropLast()),
                    onToolStep: { step in liveSteps.append(step) },
                    executeTool: { call in await store.executeAITool(call) }
                )
                hist.append(MTChatMessage(role: "assistant", text: res.text, steps: liveSteps, modelUsed: res.modelUsed))
            } catch {
                hist.append(MTChatMessage(role: "error", text: error.localizedDescription))
            }
            store.chatHistories[key] = hist
            store.persist()
            running = false
        }
    }
}

struct MTMessageCard: View {
    let msg: MTChatMessage
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(msg.role == "user" ? "أنت" : (msg.role == "error" ? "خطأ" : ">_ MAJOR"))
                    .font(MT.mono(11, weight: .bold))
                    .foregroundColor(msg.role == "user" ? MT.muted : MT.primary)
                Spacer()
                if !msg.modelUsed.isEmpty {
                    Text(msg.modelUsed).font(MT.mono(9)).foregroundColor(MT.dim)
                }
                if msg.role == "assistant" {
                    Button { UIPasteboard.general.string = msg.text } label: {
                        Image(systemName: "doc.on.doc").font(.caption2).foregroundColor(MT.muted)
                    }
                }
            }

            if !msg.steps.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(msg.steps) { st in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: st.succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle")
                                .font(.caption2)
                                .foregroundColor(st.succeeded ? MT.primary : MT.muted)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(st.toolName) (\(st.summary))")
                                    .font(MT.mono(10, weight: .bold))
                                    .foregroundColor(MT.primary)
                                Text(st.outputPreview)
                                    .font(MT.mono(9))
                                    .foregroundColor(MT.muted)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                .padding(8)
                .background(MT.bg)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Text(msg.text)
                .font(.callout)
                .foregroundColor(msg.role == "error" ? Color(white: 0.85) : MT.primary)
                .textSelection(.enabled)
        }
        .padding(12)
        .background(msg.role == "user" ? MT.surfaceHigh : MT.surface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(MT.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
