import SwiftUI

struct ProjectsExplorerView: View {
    @EnvironmentObject var store: AppStore
    @State private var newFileName = ""
    @State private var showNewFile = false
    @State private var showNewFolder = false
    @State private var showNewProject = false
    @State private var newProjectName = ""
    @State private var showEditor = false
    @State private var showRunDebug = false
    @State private var showTools = false
    @State private var searchQuery = ""
    @State private var shareURL: URL?

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack {
                    Menu {
                        ForEach(store.projects) { p in
                            Button(p.name) {
                                store.activeProjectID = p.id
                                store.openFilePaths = []
                                store.activeFilePath = ""
                                store.fileRefreshTick += 1
                            }
                        }
                        Divider()
                        Button("مشروع جديد +") { showNewProject = true }
                    } label: {
                        HStack {
                            Image(systemName: "folder.fill")
                            Text(store.activeProject?.name ?? "بدون مشروع")
                                .font(MT.mono(14, weight: .bold))
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                        .foregroundColor(MT.primary)
                    }
                    Spacer()
                    Button { showNewFile = true } label: { Image(systemName: "doc.badge.plus").foregroundColor(MT.primary) }
                    Button { showNewFolder = true } label: { Image(systemName: "folder.badge.plus").foregroundColor(MT.primary) }
                    Button {
                        if let p = store.activeProject { shareURL = store.ws.exportProjectAsJSON(project: p) }
                    } label: { Image(systemName: "square.and.arrow.up").foregroundColor(MT.primary) }
                }
                .padding(.horizontal)

                if let proj = store.activeProject {
                    let _ = store.fileRefreshTick
                    let items = store.ws.listAllFilesRecursive(projectFolder: proj.folderName)
                        .filter { searchQuery.isEmpty || $0.relativePath.localizedCaseInsensitiveContains(searchQuery) }

                    List {
                        if items.isEmpty {
                            Text("المشروع فارغ — أضف ملفاً أو اطلب من MAJOR بناءه.")
                                .font(.caption)
                                .foregroundColor(MT.muted)
                                .listRowBackground(MT.surface)
                        }
                        ForEach(items) { item in
                            Button {
                                if !item.isDirectory {
                                    store.openFile(item.relativePath)
                                    showEditor = true
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.text")
                                        .foregroundColor(MT.primary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.relativePath)
                                            .font(MT.mono(13, weight: .medium))
                                            .foregroundColor(MT.primary)
                                        Text("\(item.sizeBytes) B • perm \(item.permissions)")
                                            .font(MT.mono(10))
                                            .foregroundColor(MT.muted)
                                    }
                                    Spacer()
                                    if !item.isDirectory {
                                        Image(systemName: "chevron.left").font(.caption2).foregroundColor(MT.dim)
                                    }
                                }
                            }
                            .listRowBackground(MT.surface)
                            .swipeActions(edge: .trailing) {
                                Button("حذف", role: .destructive) {
                                    try? store.ws.deleteItem(projectFolder: proj.folderName, relativePath: item.relativePath)
                                    store.closeTab(item.relativePath)
                                    store.fileRefreshTick += 1
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .searchable(text: $searchQuery, prompt: "بحث في ملفات المشروع...")
                }

                HStack(spacing: 10) {
                    Button { showEditor = true } label: {
                        Label("المحرر", systemImage: "curlybraces")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .mtCard(radius: 10)
                    }
                    Button { showRunDebug = true } label: {
                        Label("تشغيل", systemImage: "play.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .background(MT.primary).foregroundColor(MT.onPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    Button { showTools = true } label: {
                        Label("Git / SSH", systemImage: "server.rack")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .mtCard(radius: 10)
                    }
                }
                .foregroundColor(MT.primary)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("الملفات والمشاريع")
            .navigationBarTitleDisplayMode(.inline)
            .alert("ملف جديد", isPresented: $showNewFile) {
                TextField("مثال: app.py أو utils.js", text: $newFileName)
                Button("إنشاء") {
                    if let p = store.activeProject, !newFileName.isEmpty {
                        try? store.ws.writeFile(projectFolder: p.folderName, relativePath: newFileName, content: "")
                        store.openFile(newFileName)
                        store.fileRefreshTick += 1
                        newFileName = ""
                        showEditor = true
                    }
                }
                Button("إلغاء", role: .cancel) { newFileName = "" }
            }
            .alert("مجلد جديد", isPresented: $showNewFolder) {
                TextField("مثال: src أو tests", text: $newFileName)
                Button("إنشاء") {
                    if let p = store.activeProject, !newFileName.isEmpty {
                        try? store.ws.createDirectory(projectFolder: p.folderName, relativePath: newFileName)
                        store.fileRefreshTick += 1
                        newFileName = ""
                    }
                }
                Button("إلغاء", role: .cancel) { newFileName = "" }
            }
            .alert("مشروع جديد", isPresented: $showNewProject) {
                TextField("اسم المشروع", text: $newProjectName)
                Button("إنشاء") {
                    if !newProjectName.isEmpty {
                        store.createProject(name: newProjectName, language: "JavaScript / HTML")
                        newProjectName = ""
                    }
                }
                Button("إلغاء", role: .cancel) { newProjectName = "" }
            }
            .sheet(isPresented: $showEditor) { CodeEditorView() }
            .sheet(isPresented: $showRunDebug) { RunDebugView() }
            .sheet(isPresented: $showTools) { ToolsHubView() }
            .sheet(isPresented: Binding(get: { shareURL != nil }, set: { if !$0 { shareURL = nil } })) {
                if let u = shareURL { MTShareSheet(items: [u]) }
            }
        }
    }
}

struct MTShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
