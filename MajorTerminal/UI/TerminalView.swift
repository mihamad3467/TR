import SwiftUI
import UIKit

struct TerminalView: View {
    @EnvironmentObject var store: AppStore
    @State private var cmdInput = ""
    @State private var running = false

    private var sessionIndex: Int {
        store.terminalSessions.firstIndex(where: { $0.id == store.activeTerminalID }) ?? 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(store.terminalSessions) { s in
                                Button {
                                    store.activeTerminalID = s.id
                                } label: {
                                    Text(s.title)
                                        .font(MT.mono(11, weight: .bold))
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(store.activeTerminalID == s.id ? MT.primary : MT.surfaceHigh)
                                        .foregroundColor(store.activeTerminalID == s.id ? MT.onPrimary : MT.primary)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                            Button {
                                let n = store.terminalSessions.count + 1
                                let s = MTTerminalSession(title: "bash-\(n)")
                                store.terminalSessions.append(s)
                                store.activeTerminalID = s.id
                            } label: {
                                Image(systemName: "plus")
                                    .font(.caption.weight(.bold))
                                    .padding(6).mtCard(radius: 8)
                            }
                        }
                    }

                    Button {
                        store.useRemoteLinux.toggle()
                        store.persist()
                    } label: {
                        MTBadge(text: store.useRemoteLinux ? "REMOTE LINUX" : "LOCAL iOS", inverted: store.useRemoteLinux)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(MT.surface)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            if store.terminalSessions.indices.contains(sessionIndex) {
                                let entries = store.terminalSessions[sessionIndex].entries
                                if entries.isEmpty {
                                    Text("MAJOR TERMINAL • اكتب help لعرض الأوامر المحلية الحقيقية، أو فعّل REMOTE LINUX لتشغيل Linux الكامل.")
                                        .font(MT.mono(12))
                                        .foregroundColor(MT.muted)
                                }
                                ForEach(entries) { e in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("major@\(store.useRemoteLinux ? "linux" : "ios")$ \(e.command)")
                                            .font(MT.mono(12, weight: .bold))
                                            .foregroundColor(MT.primary)
                                        if !e.output.isEmpty {
                                            Text(e.output)
                                                .font(MT.mono(12))
                                                .foregroundColor(e.isError ? Color(white: 0.78) : MT.muted)
                                                .textSelection(.enabled)
                                        }
                                        HStack {
                                            Text("exit \(e.exitCode)")
                                                .font(MT.mono(9))
                                                .foregroundColor(MT.dim)
                                            Spacer()
                                            Button {
                                                UIPasteboard.general.string = e.output
                                            } label: {
                                                Image(systemName: "doc.on.doc").font(.caption2).foregroundColor(MT.dim)
                                            }
                                        }
                                    }
                                    .id(e.id)
                                }
                            }
                        }
                        .padding(12)
                    }
                    .background(MT.bg)
                    .onChange(of: store.terminalSessions.indices.contains(sessionIndex) ? store.terminalSessions[sessionIndex].entries.count : 0) { _ in
                        if store.terminalSessions.indices.contains(sessionIndex),
                           let last = store.terminalSessions[sessionIndex].entries.last?.id {
                            withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        keyButton("ls") { cmdInput = "ls"; runNow() }
                        keyButton("help") { cmdInput = "help"; runNow() }
                        keyButton("uname") { cmdInput = "uname"; runNow() }
                        keyButton("clear") { cmdInput = "clear"; runNow() }
                        keyButton("js") { cmdInput = "js console.log('OK')" }
                        keyButton("Tab") { cmdInput += "    " }
                        keyButton("Esc") { cmdInput = "" }
                        keyButton("Ctrl+C") { cmdInput = "" }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .background(MT.surface)

                HStack(spacing: 8) {
                    Text("$").font(MT.mono(16, weight: .bold)).foregroundColor(MT.primary)
                    TextField("اكتب أمر Terminal...", text: $cmdInput)
                        .font(MT.mono(13))
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .foregroundColor(MT.primary)
                        .submitLabel(.go)
                        .onSubmit { runNow() }
                    if running {
                        ProgressView().tint(MT.primary)
                    } else {
                        Button(action: runNow) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundColor(MT.primary)
                        }
                    }
                }
                .padding(12)
                .background(MT.surfaceHigh)
            }
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("الطرفية (Terminal)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func keyButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(MT.mono(11, weight: .semibold))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .mtCard(radius: 6)
                .foregroundColor(MT.primary)
        }
    }

    private func runNow() {
        let cmd = cmdInput
        guard !cmd.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        cmdInput = ""
        running = true
        Task {
            _ = await store.runTerminalCommand(cmd)
            running = false
        }
    }
}
