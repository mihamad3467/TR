import SwiftUI

struct ToolsHubView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var srvName = ""
    @State private var srvURL = ""
    @State private var srvToken = ""
    @State private var status = ""

    @State private var ghOwner = ""
    @State private var ghRepo = ""
    @State private var ghFiles: [GHRepoFile] = []

    var body: some View {
        NavigationStack {
            List {
                Section("بيئة Linux الحقيقية (Remote Linux Bridge)") {
                    TextField("اسم السيرفر (مثال: My VPS Linux)", text: $srvName)
                    TextField("https://your-linux-bridge.com", text: $srvURL)
                        .autocapitalization(.none).disableAutocorrection(true)
                    SecureField("Bearer Token (يُحفظ في Keychain)", text: $srvToken)
                    Button("إضافة وفحص الاتصال") {
                        guard !srvName.isEmpty, srvURL.hasPrefix("http") else {
                            status = "أدخل اسماً ورابط HTTP/HTTPS صحيحاً."
                            return
                        }
                        let srv = MTRemoteServer(name: srvName, endpointURL: srvURL, hostLabel: srvURL)
                        KeychainStore.save(srvToken, for: store.keyRemotePrefix + srv.id.uuidString)
                        store.remoteServers.append(srv)
                        store.activeServerID = srv.id
                        store.useRemoteLinux = true
                        store.persist()
                        srvName = ""; srvURL = ""; srvToken = ""
                        Task {
                            let st = await store.terminal.checkRemoteHealth(endpoint: srv.endpointURL, token: KeychainStore.read(for: store.keyRemotePrefix + srv.id.uuidString) ?? "")
                            if let idx = store.remoteServers.firstIndex(where: { $0.id == srv.id }) {
                                store.remoteServers[idx].lastStatus = st
                                store.persist()
                            }
                            status = st
                        }
                    }
                    .foregroundColor(MT.primary)

                    ForEach(store.remoteServers) { s in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.subheadline.weight(.bold)).foregroundColor(MT.primary)
                                Text(s.endpointURL).font(MT.mono(10)).foregroundColor(MT.muted)
                                Text(s.lastStatus).font(MT.mono(10)).foregroundColor(MT.primary)
                            }
                            Spacer()
                            Button("حذف", role: .destructive) {
                                KeychainStore.save("", for: store.keyRemotePrefix + s.id.uuidString)
                                store.remoteServers.removeAll { $0.id == s.id }
                                store.persist()
                            }.font(.caption)
                        }
                    }
                }

                Section("GitHub — استيراد مستودع") {
                    TextField("Owner (مثال: mihamad3467)", text: $ghOwner).autocapitalization(.none).disableAutocorrection(true)
                    TextField("Repository name", text: $ghRepo).autocapitalization(.none).disableAutocorrection(true)
                    Button("جلب ملفات المستودع") {
                        Task {
                            do {
                                let pat = KeychainStore.read(for: store.keyGitHub) ?? ""
                                ghFiles = try await GitHubClient.shared.listRepoContents(owner: ghOwner, repo: ghRepo, token: pat)
                                status = "تم جلب \(ghFiles.count) عنصر من GitHub."
                            } catch {
                                status = error.localizedDescription
                            }
                        }
                    }.foregroundColor(MT.primary)

                    ForEach(ghFiles) { f in
                        HStack {
                            Text("\(f.type == "dir" ? "📁" : "📄") \(f.path)").font(MT.mono(11)).foregroundColor(MT.primary)
                            Spacer()
                            if f.type == "file" {
                                Button("استيراد") {
                                    Task {
                                        do {
                                            let pat = KeychainStore.read(for: store.keyGitHub) ?? ""
                                            let txt = try await GitHubClient.shared.fetchFileText(owner: ghOwner, repo: ghRepo, path: f.path, token: pat)
                                            if let p = store.activeProject {
                                                try store.ws.writeFile(projectFolder: p.folderName, relativePath: f.path, content: txt)
                                                store.openFile(f.path)
                                                store.fileRefreshTick += 1
                                                status = "تم استيراد \(f.path)"
                                            }
                                        } catch { status = error.localizedDescription }
                                    }
                                }.font(.caption.weight(.bold)).foregroundColor(MT.primary)
                            }
                        }
                    }
                }

                Section("تقرير الفحص الحقيقي (Test Report)") {
                    ForEach(store.buildHonestTestReport()) { t in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.name).font(.caption.weight(.bold)).foregroundColor(MT.primary)
                                Text(t.detail).font(MT.mono(9)).foregroundColor(MT.muted)
                            }
                            Spacer()
                            MTBadge(text: t.status, inverted: t.status == "PASSED")
                        }
                    }
                }

                if !status.isEmpty {
                    Section("الحالة") { Text(status).font(.caption).foregroundColor(MT.primary) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("Git • SSH • Linux • الاختبار")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } } }
        }
    }
}
