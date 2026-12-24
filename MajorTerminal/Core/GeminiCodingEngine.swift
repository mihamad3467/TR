import Foundation

public struct GeminiToolCall {
    public let name: String
    public let args: [String: Any]
}

public enum GeminiEngineError: LocalizedError {
    case missingKey
    case api(Int, String)
    public var errorDescription: String? {
        switch self {
        case .missingKey: return "مفتاح Gemini API غير مضاف. أضفه من شاشة الإعدادات (يُحفظ داخل Keychain)."
        case .api(let code, let msg): return "خطأ Gemini API (HTTP \(code)): \(msg)"
        }
    }
}

public final class GeminiCodingEngine {
    public static let defaultModel = "gemini-3.5-flash-lite"
    public static let fallbackModels = ["gemini-3.5-flash-lite", "gemini-2.5-flash-lite", "gemini-2.0-flash"]

    private let systemPrompt = [
        "You are MAJOR, the SINGLE autonomous AI software engineer inside MAJOR TERMINAL on iOS.",
        "You have REAL tools connected to the user's actual project workspace and execution environment.",
        "1. Always act using your tools (list_files, read_file, write_file, create_directory, delete_file, rename_file, search_files, run_js, run_terminal_command) — NEVER pretend a file was created or a command was run unless you actually called the tool and inspected the returned output.",
        "2. When creating a project, write real complete files into the workspace, run them using run_js (for JavaScript) or run_terminal_command, inspect stdout/stderr/exitCode, fix any error, and re-run to verify.",
        "3. Be completely honest about iOS sandbox limits: local execution supports JavaScriptCore (.js) and WKWebView (.html/.css/.js) plus workspace file commands. Full Linux (python3, node, pip, npm, apt, git) runs ONLY when a Remote Linux Bridge is connected.",
        "4. Reply clearly in Arabic (matching the user's language) with concise, verified results."
    ].joined(separator: "\n")

    private var toolDeclarations: [[String: Any]] {
        [
            ["name": "list_files", "description": "List all files and folders in the active project workspace.", "parameters": ["type": "OBJECT", "properties": [:] as [String: Any]]],
            ["name": "read_file", "description": "Read UTF-8 content of a file in the active project.", "parameters": ["type": "OBJECT", "properties": ["path": ["type": "STRING", "description": "Relative file path"]], "required": ["path"]]],
            ["name": "write_file", "description": "Create or overwrite a real file inside the active project workspace.", "parameters": ["type": "OBJECT", "properties": ["path": ["type": "STRING"], "content": ["type": "STRING"]], "required": ["path", "content"]]],
            ["name": "create_directory", "description": "Create a directory inside the active project.", "parameters": ["type": "OBJECT", "properties": ["path": ["type": "STRING"]], "required": ["path"]]],
            ["name": "delete_file", "description": "Delete a file or directory inside the active project.", "parameters": ["type": "OBJECT", "properties": ["path": ["type": "STRING"]], "required": ["path"]]],
            ["name": "rename_file", "description": "Rename or move a file inside the active project.", "parameters": ["type": "OBJECT", "properties": ["old_path": ["type": "STRING"], "new_path": ["type": "STRING"]], "required": ["old_path", "new_path"]]],
            ["name": "search_files", "description": "Search text across all files in the active project.", "parameters": ["type": "OBJECT", "properties": ["query": ["type": "STRING"]], "required": ["query"]]],
            ["name": "run_js", "description": "Execute JavaScript locally in iOS JavaScriptCore and return stdout, stderr, exitCode.", "parameters": ["type": "OBJECT", "properties": ["code": ["type": "STRING"]], "required": ["code"]]],
            ["name": "run_terminal_command", "description": "Run a real terminal command in the active environment (local workspace shell or Remote Linux Bridge if connected).", "parameters": ["type": "OBJECT", "properties": ["command": ["type": "STRING"]], "required": ["command"]]]
        ]
    }

    public func listModels(apiKey: String, proxyURL: String) async throws -> [String] {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw GeminiEngineError.missingKey }
        let base = proxyURL.isEmpty ? "https://generativelanguage.googleapis.com" : proxyURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: "\(base)/v1beta/models?key=\(key)") else { throw URLError(.badURL) }
        let (data, resp) = try await URLSession.shared.data(from: url)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw GeminiEngineError.api(code, String(data: data, encoding: .utf8) ?? "")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = json["models"] as? [[String: Any]] else { return Self.fallbackModels }
        let names = models.compactMap { m -> String? in
            guard let n = m["name"] as? String else { return nil }
            return n.replacingOccurrences(of: "models/", with: "")
        }.filter { $0.contains("gemini") }
        return names.isEmpty ? Self.fallbackModels : names
    }

    public func runAutonomousLoop(
        apiKey: String,
        model: String,
        proxyURL: String,
        projectContext: String,
        userPrompt: String,
        history: [MTChatMessage],
        onToolStep: @escaping @MainActor (MTToolStep) -> Void,
        executeTool: @escaping (GeminiToolCall) async -> (output: String, ok: Bool)
    ) async throws -> (text: String, modelUsed: String) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw GeminiEngineError.missingKey }

        var contents: [[String: Any]] = []
        for m in history.suffix(10) where m.role == "user" || m.role == "assistant" {
            contents.append([
                "role": m.role == "user" ? "user" : "model",
                "parts": [["text": m.text]]
            ])
        }
        contents.append(["role": "user", "parts": [["text": userPrompt]]])

        let candidates = ([model] + Self.fallbackModels).filter { !$0.isEmpty }
        var usedModel = candidates.first ?? Self.defaultModel
        let sysText = systemPrompt + "\n\n" + projectContext

        for _ in 0..<8 {
            if Task.isCancelled { break }
            let body: [String: Any] = [
                "system_instruction": ["parts": [["text": sysText]]],
                "contents": contents,
                "tools": [["functionDeclarations": toolDeclarations]],
                "generationConfig": ["temperature": 0.2]
            ]
            let (respJSON, actualModel) = try await postWithFallback(key: key, proxyURL: proxyURL, models: candidates, body: body)
            usedModel = actualModel

            guard let cands = respJSON["candidates"] as? [[String: Any]],
                  let first = cands.first,
                  let content = first["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]] else {
                return ("لم يصل رد من Gemini.", usedModel)
            }

            var calls: [GeminiToolCall] = []
            var texts: [String] = []
            for p in parts {
                if let fc = p["functionCall"] as? [String: Any], let name = fc["name"] as? String {
                    calls.append(GeminiToolCall(name: name, args: fc["args"] as? [String: Any] ?? [:]))
                } else if let t = p["text"] as? String {
                    texts.append(t)
                }
            }

            if calls.isEmpty {
                return (texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), usedModel)
            }

            contents.append(["role": "model", "parts": parts])
            var responseParts: [[String: Any]] = []
            for c in calls {
                let res = await executeTool(c)
                let summary = c.args.map { "\($0.key)=\(String(describing: $0.value).prefix(24))" }.joined(separator: ", ")
                let step = MTToolStep(
                    toolName: c.name,
                    summary: summary,
                    outputPreview: String(res.output.prefix(240)),
                    succeeded: res.ok
                )
                await onToolStep(step)
                responseParts.append([
                    "functionResponse": [
                        "name": c.name,
                        "response": ["ok": res.ok, "output": String(res.output.prefix(4000))]
                    ]
                ])
            }
            contents.append(["role": "user", "parts": responseParts])
        }

        return ("وصلت للحد الأقصى من خطوات التنفيذ التلقائي لهذه المهمة. راجع الملفات والمخرجات.", usedModel)
    }

    private func postWithFallback(key: String, proxyURL: String, models: [String], body: [String: Any]) async throws -> ([String: Any], String) {
        let base = proxyURL.isEmpty ? "https://generativelanguage.googleapis.com" : proxyURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let payload = try JSONSerialization.data(withJSONObject: body)
        var lastErr: Error = GeminiEngineError.api(0, "Unknown error")
        var tried = Set<String>()

        for m in models {
            if tried.contains(m) { continue }
            tried.insert(m)
            guard let url = URL(string: "\(base)/v1beta/models/\(m):generateContent?key=\(key)") else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 45
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = payload
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    return (json, m)
                }
                let raw = String(data: data, encoding: .utf8) ?? ""
                lastErr = GeminiEngineError.api(code, String(raw.prefix(400)))
                if code == 404 || code == 429 || code >= 500 { continue }
                throw lastErr
            } catch {
                lastErr = error
            }
        }
        throw lastErr
    }
}
