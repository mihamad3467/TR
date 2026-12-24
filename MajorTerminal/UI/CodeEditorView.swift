import SwiftUI

struct CodeEditorView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var code: String = ""
    @State private var findText: String = ""
    @State private var replaceText: String = ""
    @State private var showFind = false
    @State private var runOutput: String = ""
    @State private var runExit: Int?
    @State private var showPreview = false

    private var lineCount: Int { max(1, code.components(separatedBy: "\n").count) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(store.openFilePaths, id: \.self) { path in
                            HStack(spacing: 6) {
                                Button {
                                    saveCurrent()
                                    store.activeFilePath = path
                                    loadCurrent()
                                } label: {
                                    Text((path as NSString).lastPathComponent)
                                        .font(MT.mono(12, weight: store.activeFilePath == path ? .bold : .regular))
                                        .foregroundColor(store.activeFilePath == path ? MT.onPrimary : MT.primary)
                                }
                                Button {
                                    store.closeTab(path)
                                    loadCurrent()
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(store.activeFilePath == path ? MT.onPrimary : MT.muted)
                                }
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(store.activeFilePath == path ? MT.primary : MT.surfaceHigh)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
                .background(MT.surface)

                if showFind {
                    HStack(spacing: 6) {
                        TextField("بحث", text: $findText).textFieldStyle(.roundedBorder)
                        TextField("استبدال", text: $replaceText).textFieldStyle(.roundedBorder)
                        Button("استبدال الكل") {
                            guard !findText.isEmpty else { return }
                            code = code.replacingOccurrences(of: findText, with: replaceText)
                            saveCurrent()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundColor(MT.primary)
                    }
                    .padding(8)
                    .background(MT.surfaceHigh)
                }

                HStack(alignment: .top, spacing: 0) {
                    ScrollView {
                        VStack(alignment: .trailing, spacing: 2) {
                            ForEach(1...min(lineCount, 400), id: \.self) { n in
                                Text("\(n)")
                                    .font(MT.mono(11))
                                    .foregroundColor(MT.dim)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                    }
                    .frame(width: 40)
                    .background(MT.surface)

                    TextEditor(text: $code)
                        .font(MT.mono(13))
                        .scrollContentBackground(.hidden)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .foregroundColor(MT.primary)
                        .padding(6)
                        .background(MT.bg)
                        .onChange(of: code) { _ in saveCurrent() }
                }

                if !runOutput.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("المخرجات (Exit: \(runExit ?? 0))")
                                .font(MT.mono(10, weight: .bold))
                                .foregroundColor(MT.muted)
                            Spacer()
                            Button("مسح") { runOutput = "" }.font(.caption2).foregroundColor(MT.muted)
                        }
                        ScrollView {
                            Text(runOutput)
                                .font(MT.mono(11))
                                .foregroundColor(runExit == 0 ? MT.primary : Color(white: 0.82))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(maxHeight: 110)
                    }
                    .padding(10)
                    .background(MT.surface)
                    .overlay(Rectangle().frame(height: 1).foregroundColor(MT.border), alignment: .top)
                }

                HStack(spacing: 10) {
                    Button {
                        saveCurrent()
                        runActiveFile()
                    } label: {
                        Label("Run", systemImage: "play.fill")
                            .font(MT.mono(12, weight: .bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(MT.primary).foregroundColor(MT.onPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    Button { showPreview = true } label: {
                        Label("Preview", systemImage: "globe")
                            .font(MT.mono(12))
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .mtCard(radius: 8)
                    }
                    Button { showFind.toggle() } label: {
                        Image(systemName: "magnifyingglass")
                            .padding(9).mtCard(radius: 8)
                    }
                    Spacer()
                    Text("\(lineCount) سطر")
                        .font(MT.mono(10))
                        .foregroundColor(MT.muted)
                }
                .foregroundColor(MT.primary)
                .padding(10)
                .background(MT.surface)
            }
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle(store.activeFilePath.isEmpty ? "المحرر" : (store.activeFilePath as NSString).lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { saveCurrent(); dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("حفظ") { saveCurrent() } }
            }
            .onAppear { loadCurrent() }
            .sheet(isPresented: $showPreview) { RunDebugView() }
        }
    }

    private func loadCurrent() {
        guard let p = store.activeProject, !store.activeFilePath.isEmpty else { code = ""; return }
        code = (try? store.ws.readFile(projectFolder: p.folderName, relativePath: store.activeFilePath)) ?? ""
    }

    private func saveCurrent() {
        guard let p = store.activeProject, !store.activeFilePath.isEmpty else { return }
        try? store.ws.writeFile(projectFolder: p.folderName, relativePath: store.activeFilePath, content: code)
    }

    private func runActiveFile() {
        let lower = store.activeFilePath.lowercased()
        if lower.hasSuffix(".js") {
            let res = JSRuntimeEngine.shared.execute(code: code)
            runExit = res.exitCode
            runOutput = [res.stdout, res.stderr].filter { !$0.isEmpty }.joined(separator: "\n")
            if runOutput.isEmpty { runOutput = "(انتهى بدون مخرجات)" }
            store.runLogs.insert(res, at: 0)
        } else if lower.hasSuffix(".html") {
            showPreview = true
        } else {
            Task {
                let res = await store.runTerminalCommand("run \(store.activeFilePath)")
                runExit = res.exitCode
                runOutput = [res.stdout, res.stderr].filter { !$0.isEmpty }.joined(separator: "\n")
            }
        }
    }
}
