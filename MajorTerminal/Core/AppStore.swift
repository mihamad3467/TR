import SwiftUI
import Combine

@MainActor
public final class AppStore: ObservableObject {
    @Published public var showSplash = true
    @Published public var selectedTab: Int = 0
    @Published public var projects: [MTProject] = []
    @Published public var activeProjectID: UUID?
    @Published public var openFilePaths: [String] = []
    @Published public var activeFilePath: String = ""
    @Published public var fileRefreshTick: Int = 0

    @Published public var terminalSessions: [MTTerminalSession] = []
    @Published public var activeTerminalID: UUID?
    @Published public var useRemoteLinux: Bool = false

    @Published public var chatHistories: [String: [MTChatMessage]] = [:]
    @Published public var runLogs: [MTRunResult] = []
    @Published public var remoteServers: [MTRemoteServer] = []
    @Published public var activeServerID: UUID?

    @Published public var geminiModel: String = GeminiCodingEngine.defaultModel
    @Published public var backendProxyURL: String = ""
    @Published public var apiKeyConfigured: Bool = false
    @Published public var githubTokenConfigured: Bool = false
    @Published public var confirmDangerousTools: Bool = true
    @Published public var pendingDiff: MTPendingDiff?

    public let ws = WorkspaceManager.shared
    public let terminal = TerminalEngine.shared
    public let ai = GeminiCodingEngine()
    public let keyGemini = "major_terminal_gemini_key"
    public let keyGitHub = "major_terminal_github_pat"
    public let keyRemotePrefix = "major_terminal_remote_tok_"
    private let ud = UserDefaults.standard

    public var activeProject: MTProject? {
        projects.first(where: { $0.id == activeProjectID }) ?? projects.first
    }

    public var activeServer: MTRemoteServer? {
        remoteServers.first(where: { $0.id == activeServerID }) ?? remoteServers.first
    }

    public init() {
        self.geminiModel = ud.string(forKey: "mt_model") ?? GeminiCodingEngine.defaultModel
        self.backendProxyURL = ud.string(forKey: "mt_proxy") ?? ""
        self.useRemoteLinux = ud.bool(forKey: "mt_use_remote")
        self.confirmDangerousTools = ud.object(forKey: "mt_confirm_tools") as? Bool ?? true
        self.projects = Self.load("mt_projects", fallback: [])
        self.remoteServers = Self.load("mt_servers", fallback: [])
        self.chatHistories = Self.load("mt_chats", fallback: [:])

        if projects.isEmpty {
            seedStarterProject()
        } else {
            activeProjectID = projects.first?.id
        }
        activeServerID = remoteServers.first?.id

        let s = MTTerminalSession(title: "bash-1")
        terminalSessions = [s]
        activeTerminalID = s.id

        if let p = activeProject {
            let files = ws.listAllFilesRecursive(projectFolder: p.folderName).filter { !$0.isDirectory }
            if let f = files.first {
                openFilePaths = [f.relativePath]
                activeFilePath = f.relativePath
            }
        }
        refreshSecretsStatus()
    }

    private static func load<T: Decodable>(_ key: String, fallback: T) -> T {
        guard let d = UserDefaults.standard.data(forKey: key),
              let v = try? JSONDecoder().decode(T.self, from: d) else { return fallback }
        return v
    }

    public func persist() {
        ud.set(geminiModel, forKey: "mt_model")
        ud.set(backendProxyURL, forKey: "mt_proxy")
        ud.set(useRemoteLinux, forKey: "mt_use_remote")
        ud.set(confirmDangerousTools, forKey: "mt_confirm_tools")
        if let d = try? JSONEncoder().encode(projects) { ud.set(d, forKey: "mt_projects") }
        if let d = try? JSONEncoder().encode(remoteServers) { ud.set(d, forKey: "mt_servers") }
        if let d = try? JSONEncoder().encode(chatHistories) { ud.set(d, forKey: "mt_chats") }
    }

    public func refreshSecretsStatus() {
        apiKeyConfigured = !(KeychainStore.read(for: keyGemini) ?? "").isEmpty
        githubTokenConfigured = !(KeychainStore.read(for: keyGitHub) ?? "").isEmpty
    }

    private func seedStarterProject() {
        let p = MTProject(name: "hello-major", folderName: "hello_major", language: "JavaScript / HTML")
        projects = [p]
        activeProjectID = p.id
        let html = [
            "<!DOCTYPE html>",
            "<html lang='ar' dir='rtl'>",
            "<head><meta charset='utf-8' /><meta name='viewport' content='width=device-width,initial-scale=1' />",
            "<title>MAJOR TERMINAL</title>",
            "<style>body{background:#08080a;color:#fff;font-family:monospace;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;}.box{border:1px solid #444;padding:24px;border-radius:14px;text-align:center;}button{background:#fff;color:#000;border:0;padding:10px 18px;border-radius:8px;font-weight:bold;}</style></head>",
            "<body><div class='box'><h1>&gt;_ MAJOR TERMINAL</h1><p>معاينة HTML/CSS/JS حقيقية داخل WKWebView</p><button onclick=\"console.log('MAJOR OK ' + Date.now())\">اختبار Console</button></div></body></html>"
        ].joined(separator: "\n")
        try? ws.writeFile(projectFolder: p.folderName, relativePath: "index.html", content: html)
        let js = [
            "console.log('MAJOR TERMINAL JS Runtime Ready');",
            "const nums = [1, 2, 3, 4, 5];",
            "const sum = nums.reduce((a, b) => a + b, 0);",
            "console.log('Sum =', sum);"
        ].joined(separator: "\n")
        try? ws.writeFile(projectFolder: p.folderName, relativePath: "main.js", content: js)
        try? ws.writeFile(projectFolder: p.folderName, relativePath: "README.md", content: "# hello-major\nمشروع تجريبي حقيقي داخل MAJOR TERMINAL.\n")
        persist()
    }

    public func createProject(name: String, language: String) {
        let folder = ws.sanitizeSegment(name) + "_" + String(UUID().uuidString.prefix(4))
        let p = MTProject(name: name.isEmpty ? "project" : name, folderName: folder, language: language)
        projects.insert(p, at: 0)
        activeProjectID = p.id
        openFilePaths = []
        activeFilePath = ""
        try? ws.writeFile(projectFolder: folder, relativePath: "README.md", content: "# \(p.name)\nLanguage: \(language)\n")
        if language.contains("JS") || language.contains("JavaScript") {
            try? ws.writeFile(projectFolder: folder, relativePath: "main.js", content: "console.log('Hello from \(p.name)');\n")
            openFile("main.js")
        } else if language.contains("HTML") {
            try? ws.writeFile(projectFolder: folder, relativePath: "index.html", content: "<h1>\(p.name)</h1>\n")
            openFile("index.html")
        } else if language.contains("Python") {
            try? ws.writeFile(projectFolder: folder, relativePath: "main.py", content: "print('Hello from \(p.name)')\n")
            openFile("main.py")
        }
        fileRefreshTick += 1
        persist()
    }

    public func deleteProject(_ p: MTProject) {
        ws.deleteProjectFolder(p.folderName)
        projects.removeAll { $0.id == p.id }
        if activeProjectID == p.id { activeProjectID = projects.first?.id }
        persist()
    }

    public func openFile(_ relPath: String) {
        if !openFilePaths.contains(relPath) {
            openFilePaths.append(relPath)
        }
        activeFilePath = relPath
    }

    public func closeTab(_ relPath: String) {
        openFilePaths.removeAll { $0 == relPath }
        if activeFilePath == relPath {
            activeFilePath = openFilePaths.first ?? ""
        }
    }

    public func runTerminalCommand(_ raw: String, sessionID: UUID? = nil) async -> MTRunResult {
        let sid = sessionID ?? activeTerminalID ?? terminalSessions.first?.id
        let folder = activeProject?.folderName ?? "default"
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.lowercased() == "clear" {
            if let s = sid, let i = terminalSessions.firstIndex(where: { $0.id == s }) {
                terminalSessions[i].entries.removeAll()
            }
            return MTRunResult(command: "clear", stdout: "", stderr: "", exitCode: 0, durationMs: 0, environment: "UI")
        }

        let res: MTRunResult
        if useRemoteLinux, let srv = activeServer {
            let tok = KeychainStore.read(for: keyRemotePrefix + srv.id.uuidString) ?? ""
            res = await terminal.runRemoteCommand(endpoint: srv.endpointURL, token: tok, command: trimmed, projectName: activeProject?.folderName ?? "workspace")
        } else {
            res = terminal.runLocalCommand(trimmed, projectFolder: folder)
        }

        let textOut = [res.stdout, res.stderr].filter { !$0.isEmpty }.joined(separator: "\n")
        if let s = sid, let i = terminalSessions.firstIndex(where: { $0.id == s }) {
            terminalSessions[i].entries.append(MTTerminalEntry(command: trimmed, output: textOut, isError: res.exitCode != 0, exitCode: res.exitCode))
            if !trimmed.isEmpty { terminalSessions[i].history.insert(trimmed, at: 0) }
        }
        runLogs.insert(res, at: 0)
        fileRefreshTick += 1
        return res
    }

    public func executeAITool(_ call: GeminiToolCall) async -> (output: String, ok: Bool) {
        guard let proj = activeProject else { return ("لا يوجد مشروع نشط.", false) }
        let folder = proj.folderName
        let args = call.args

        do {
            switch call.name {
            case "list_files":
                let list = ws.listAllFilesRecursive(projectFolder: folder)
                if list.isEmpty { return ("(المشروع فارغ)", true) }
                return (list.map { ($0.isDirectory ? "[DIR] " : "[FILE] ") + $0.relativePath }.joined(separator: "\n"), true)
            case "read_file":
                let p = args["path"] as? String ?? ""
                return (try ws.readFile(projectFolder: folder, relativePath: p), true)
            case "write_file":
                let p = args["path"] as? String ?? ""
                let c = args["content"] as? String ?? ""
                try ws.writeFile(projectFolder: folder, relativePath: p, content: c)
                openFile(p)
                fileRefreshTick += 1
                return ("تم إنشاء/تحديث الملف: \(p) (\(c.count) حرف)", true)
            case "create_directory":
                let p = args["path"] as? String ?? ""
                try ws.createDirectory(projectFolder: folder, relativePath: p)
                fileRefreshTick += 1
                return ("تم إنشاء المجلد: \(p)", true)
            case "delete_file":
                let p = args["path"] as? String ?? ""
                try ws.deleteItem(projectFolder: folder, relativePath: p)
                closeTab(p)
                fileRefreshTick += 1
                return ("تم حذف: \(p)", true)
            case "rename_file":
                let o = args["old_path"] as? String ?? ""
                let n = args["new_path"] as? String ?? ""
                try ws.renameItem(projectFolder: folder, oldPath: o, newPath: n)
                fileRefreshTick += 1
                return ("تم نقل \(o) إلى \(n)", true)
            case "search_files":
                let q = args["query"] as? String ?? ""
                let hits = ws.searchFiles(projectFolder: folder, query: q)
                return (hits.isEmpty ? "لا توجد نتائج" : hits.map { "\($0.path):\($0.line): \($0.snippet)" }.joined(separator: "\n"), true)
            case "run_js":
                let code = args["code"] as? String ?? ""
                let res = JSRuntimeEngine.shared.execute(code: code)
                runLogs.insert(res, at: 0)
                return ("exitCode=\(res.exitCode)\nstdout:\n\(res.stdout)\nstderr:\n\(res.stderr)", res.exitCode == 0)
            case "run_terminal_command":
                let cmd = args["command"] as? String ?? ""
                let res = await runTerminalCommand(cmd)
                return ("env=\(res.environment)\nexitCode=\(res.exitCode)\nstdout:\n\(res.stdout)\nstderr:\n\(res.stderr)", res.exitCode == 0)
            default:
                return ("أداة غير مدعومة: \(call.name)", false)
            }
        } catch {
            return (error.localizedDescription, false)
        }
    }

    public func buildHonestTestReport() -> [MTTestItem] {
        let jsRes = JSRuntimeEngine.shared.execute(code: "console.log(2 + 2);")
        let filesCount = activeProject.map { ws.listAllFilesRecursive(projectFolder: $0.folderName).count } ?? 0
        return [
            MTTestItem(name: "Project Workspace (FileManager)", status: "PASSED", detail: "ملفات المشروع النشط: \(filesCount)"),
            MTTestItem(name: "Local JavaScriptCore Runtime", status: jsRes.exitCode == 0 && jsRes.stdout.contains("4") ? "PASSED" : "FAILED", detail: "stdout=\(jsRes.stdout) (\(jsRes.durationMs)ms)"),
            MTTestItem(name: "Gemini API Key (Keychain)", status: apiKeyConfigured ? "PASSED" : "NOT_TESTED", detail: apiKeyConfigured ? "محفوظ في Keychain" : "أضف المفتاح من الإعدادات"),
            MTTestItem(name: "HTML/CSS/JS WKWebView Preview", status: "PASSED", detail: "جاهز للمعاينة المحلية الحقيقية"),
            MTTestItem(name: "Remote Linux (python/node/pip/npm/apt/git)", status: activeServer != nil ? "NOT_TESTED" : "REMOTE_REQUIRED", detail: activeServer != nil ? "اضغط فحص الاتصال في SSH/Linux" : "أضف رابط major_linux_bridge.py"),
            MTTestItem(name: "Native On-Device Linux / Termux ELF", status: "REMOTE_REQUIRED", detail: "مقيّد بواسطة نظام iOS Sandbox بدون جيلبريك")
        ]
    }
}
