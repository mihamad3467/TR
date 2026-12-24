import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @State private var geminiKey = ""
    @State private var githubKey = ""
    @State private var modelInput = ""
    @State private var liveModels: [String] = []
    @State private var status = ""
    @State private var showTools = false

    var body: some View {
        NavigationStack {
            List {
                Section("Google Gemini API (Keychain)") {
                    HStack {
                        Text("الحالة")
                        Spacer()
                        Text(store.apiKeyConfigured ? KeychainStore.masked(KeychainStore.read(for: store.keyGemini)) : "غير مضاف")
                            .font(MT.mono(11)).foregroundColor(MT.muted)
                    }
                    SecureField("ألصق مفتاح Gemini API", text: $geminiKey)
                    Button("حفظ المفتاح في Keychain") {
                        KeychainStore.save(geminiKey.trimmingCharacters(in: .whitespacesAndNewlines), for: store.keyGemini)
                        geminiKey = ""
                        store.refreshSecretsStatus()
                        status = "تم حفظ مفتاح Gemini في Keychain."
                    }.foregroundColor(MT.primary)
                }

                Section("الموديل وBackend Proxy") {
                    TextField("gemini-3.5-flash-lite", text: $modelInput)
                        .autocapitalization(.none).disableAutocorrection(true)
                    TextField("Proxy URL اختياري (لحماية المفتاح)", text: $store.backendProxyURL)
                        .autocapitalization(.none).disableAutocorrection(true)
                    Button("حفظ الإعدادات") {
                        store.geminiModel = modelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.persist()
                        status = "تم الحفظ."
                    }.foregroundColor(MT.primary)
                    Button("جلب الموديلات المتاحة من Google") {
                        Task {
                            do {
                                let k = KeychainStore.read(for: store.keyGemini) ?? ""
                                liveModels = try await store.ai.listModels(apiKey: k, proxyURL: store.backendProxyURL)
                                status = "تم جلب \(liveModels.count) موديل."
                            } catch { status = error.localizedDescription }
                        }
                    }.foregroundColor(MT.primary)
                    ForEach(liveModels.prefix(12), id: \.self) { m in
                        Button {
                            modelInput = m
                            store.geminiModel = m
                            store.persist()
                        } label: {
                            HStack {
                                Text(m).font(MT.mono(11)).foregroundColor(MT.primary)
                                Spacer()
                                if store.geminiModel == m { Image(systemName: "checkmark").foregroundColor(MT.primary) }
                            }
                        }
                    }
                }

                Section("GitHub Token (اختياري)") {
                    HStack {
                        Text("الحالة")
                        Spacer()
                        Text(store.githubTokenConfigured ? KeychainStore.masked(KeychainStore.read(for: store.keyGitHub)) : "غير مضاف")
                            .font(MT.mono(11)).foregroundColor(MT.muted)
                    }
                    SecureField("GitHub Personal Access Token", text: $githubKey)
                    Button("حفظ Token في Keychain") {
                        KeychainStore.save(githubKey.trimmingCharacters(in: .whitespacesAndNewlines), for: store.keyGitHub)
                        githubKey = ""
                        store.refreshSecretsStatus()
                        status = "تم حفظ GitHub Token."
                    }.foregroundColor(MT.primary)
                }

                Section("بيئة Linux والأدوات") {
                    Toggle("استخدام Remote Linux Bridge", isOn: $store.useRemoteLinux)
                        .tint(MT.primary)
                        .onChange(of: store.useRemoteLinux) { _ in store.persist() }
                    Button("إدارة خوادم Linux وGitHub وتقرير الاختبار") { showTools = true }
                        .foregroundColor(MT.primary)
                }

                if !status.isEmpty {
                    Section("الحالة") { Text(status).font(.caption).foregroundColor(MT.primary) }
                }

                Section("حول MAJOR TERMINAL") {
                    Text("تصميم Monochrome أبيض وأسود فقط • بدون مخرجات وهمية.")
                        .font(.caption2).foregroundColor(MT.muted)
                }
            }
            .scrollContentBackground(.hidden)
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { modelInput = store.geminiModel }
            .sheet(isPresented: $showTools) { ToolsHubView() }
        }
    }
}
