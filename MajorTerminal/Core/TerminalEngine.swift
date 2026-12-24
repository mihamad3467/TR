import Foundation

public final class TerminalEngine {
    public static let shared = TerminalEngine()
    private let ws = WorkspaceManager.shared

    public func runLocalCommand(_ raw: String, projectFolder: String) -> MTRunResult {
        let start = Date()
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return MTRunResult(command: "", stdout: "", stderr: "", exitCode: 0, durationMs: 0, environment: "iOS Local Workspace")
        }

        let parts = trimmed.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true).map(String.init)
        let cmd = parts[0].lowercased()
        let arg = parts.count > 1 ? parts[1] : ""

        func done(_ out: String = "", _ err: String = "", _ code: Int = 0) -> MTRunResult {
            MTRunResult(command: trimmed, stdout: out, stderr: err, exitCode: code, durationMs: Int(Date().timeIntervalSince(start) * 1000), environment: "iOS Local Workspace")
        }

        switch cmd {
        case "help":
            let helpLines = [
                "الأوامر المحلية الحقيقية داخل مساحة العمل:",
                "  ls [path]         عرض الملفات والمجلدات الفعلية",
                "  cat <file>        قراءة محتوى ملف",
                "  touch <file>      إنشاء ملف فارغ",
                "  mkdir <dir>       إنشاء مجلد",
                "  rm <path>         حذف ملف أو مجلد",
                "  mv <old> <new>    إعادة تسمية أو نقل",
                "  grep <text>       البحث داخل ملفات المشروع",
                "  echo <text>       طباعة نص",
                "  js <code>         تشغيل JavaScript حقيقي عبر JavaScriptCore",
                "  run <file.js>     تشغيل ملف JS داخل المشروع",
                "  pwd / whoami      عرض مسار المشروع",
                "  uname             عرض معلومات بيئة iOS",
                "  clear             مسح الشاشة",
                "",
                "لتشغيل Linux حقيقي (python3, node, pip, npm, apt, git, bash):",
                "أضف رابط خادم major_linux_bridge.py من الإعدادات أو الأدوات."
            ]
            return done(helpLines.joined(separator: "\n"))
        case "pwd":
            return done(ws.projectURL(for: projectFolder).path)
        case "whoami":
            return done("major@ios-sandbox")
        case "uname":
            return done("iOS Sandbox (arm64) • Local JS: JavaScriptCore • Full Linux: عبر Remote Linux Bridge")
        case "echo":
            return done(arg)
        case "ls":
            let items = ws.listItems(projectFolder: projectFolder, subPath: arg)
            if items.isEmpty { return done("(مجلد فارغ)") }
            let lines = items.map { it in
                let tag = it.isDirectory ? "d" : "-"
                return "\(tag)\(it.permissions)  \(String(format: "%6lld", it.sizeBytes))  \(it.name)\(it.isDirectory ? "/" : "")"
            }
            return done(lines.joined(separator: "\n"))
        case "cat":
            guard !arg.isEmpty else { return done("", "الاستخدام: cat <filename>", 1) }
            do { return done(try ws.readFile(projectFolder: projectFolder, relativePath: arg)) }
            catch { return done("", error.localizedDescription, 1) }
        case "touch":
            guard !arg.isEmpty else { return done("", "الاستخدام: touch <filename>", 1) }
            do { try ws.writeFile(projectFolder: projectFolder, relativePath: arg, content: ""); return done("تم إنشاء: \(arg)") }
            catch { return done("", error.localizedDescription, 1) }
        case "mkdir":
            guard !arg.isEmpty else { return done("", "الاستخدام: mkdir <folder>", 1) }
            do { try ws.createDirectory(projectFolder: projectFolder, relativePath: arg); return done("تم إنشاء المجلد: \(arg)") }
            catch { return done("", error.localizedDescription, 1) }
        case "rm":
            guard !arg.isEmpty else { return done("", "الاستخدام: rm <path>", 1) }
            do { try ws.deleteItem(projectFolder: projectFolder, relativePath: arg); return done("تم الحذف: \(arg)") }
            catch { return done("", error.localizedDescription, 1) }
        case "mv":
            let pair = arg.split(separator: " ", maxSplits: 1).map(String.init)
            guard pair.count == 2 else { return done("", "الاستخدام: mv <old> <new>", 1) }
            do { try ws.renameItem(projectFolder: projectFolder, oldPath: pair[0], newPath: pair[1]); return done("تم النقل إلى: \(pair[1])") }
            catch { return done("", error.localizedDescription, 1) }
        case "grep":
            let hits = ws.searchFiles(projectFolder: projectFolder, query: arg)
            if hits.isEmpty { return done("لا توجد نتائج.") }
            return done(hits.map { "\($0.path):\($0.line): \($0.snippet)" }.joined(separator: "\n"))
        case "js":
            return JSRuntimeEngine.shared.execute(code: arg)
        case "run":
            guard !arg.isEmpty else { return done("", "الاستخدام: run <file.js>", 1) }
            if arg.lowercased().hasSuffix(".js") {
                do {
                    let code = try ws.readFile(projectFolder: projectFolder, relativePath: arg)
                    return JSRuntimeEngine.shared.execute(code: code)
                } catch {
                    return done("", error.localizedDescription, 1)
                }
            }
            return done("", "تشغيل '\(arg)' يحتاج بيئة Linux بعيدة (Remote Linux Bridge). محلياً يدعم iOS تشغيل ملفات .js و .html فقط.", 126)
        case "python", "python3", "pip", "pip3", "node", "npm", "npx", "apt", "apt-get", "apk", "pkg", "git", "bash", "sh", "gcc", "g++", "clang", "cargo", "go":
            return done("", "الأمر '\(cmd)' غير متوفر داخل iOS Sandbox المحلي. فعّل Remote Linux Bridge في الإعدادات (باستخدام backend/major_linux_bridge.py) لتشغيل Linux الحقيقي بدون أي محاكاة.", 127)
        default:
            return done("", "أمر غير معروف محلياً: '\(cmd)'. اكتب help لعرض الأوامر المتاحة، أو اربط Remote Linux Bridge لتشغيل أوامر Linux الكاملة.", 127)
        }
    }

    public func runRemoteCommand(endpoint: String, token: String, command: String, projectName: String) async -> MTRunResult {
        let start = Date()
        let base = endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: "\(base)/exec") else {
            return MTRunResult(command: command, stdout: "", stderr: "رابط Remote Linux Bridge غير صالح.", exitCode: 1, durationMs: 0, environment: "Remote Linux")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let body: [String: Any] = ["command": command, "project": projectName]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                let raw = String(data: data, encoding: .utf8) ?? ""
                return MTRunResult(command: command, stdout: raw, stderr: code >= 400 ? "HTTP \(code)" : "", exitCode: code >= 400 ? 1 : 0, durationMs: Int(Date().timeIntervalSince(start) * 1000), environment: "Remote Linux")
            }
            return MTRunResult(
                command: command,
                stdout: json["stdout"] as? String ?? "",
                stderr: json["stderr"] as? String ?? "",
                exitCode: json["exit_code"] as? Int ?? (code >= 400 ? 1 : 0),
                durationMs: Int(Date().timeIntervalSince(start) * 1000),
                environment: "Remote Linux (\(base))"
            )
        } catch {
            return MTRunResult(command: command, stdout: "", stderr: "فشل الاتصال بخادم Linux: \(error.localizedDescription)", exitCode: 1, durationMs: Int(Date().timeIntervalSince(start) * 1000), environment: "Remote Linux")
        }
    }

    public func checkRemoteHealth(endpoint: String, token: String) async -> String {
        let base = endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: "\(base)/health") else { return "رابط غير صالح" }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let os = json["os"] as? String ?? "Linux"
                return "متصل • \(os)"
            }
            return "HTTP \(code)"
        } catch {
            return "فشل الاتصال"
        }
    }
}
