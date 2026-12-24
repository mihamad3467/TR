import Foundation
import JavaScriptCore

public final class JSRuntimeEngine {
    public static let shared = JSRuntimeEngine()

    public func execute(code: String) -> MTRunResult {
        let start = Date()
        guard let ctx = JSContext() else {
            return MTRunResult(command: "js", stdout: "", stderr: "تعذر تهيئة JavaScriptCore", exitCode: 1, durationMs: 0, environment: "iOS JavaScriptCore")
        }

        var logs: [String] = []
        var errs: [String] = []

        ctx.exceptionHandler = { _, exception in
            if let ex = exception {
                let line = ex.objectForKeyedSubscript("line")?.toInt32() ?? 0
                let msg = ex.toString() ?? "Unknown JS Error"
                errs.append(line > 0 ? "Line \(line): \(msg)" : msg)
            }
        }

        let logBlock: @convention(block) (String) -> Void = { msg in logs.append(msg) }
        let errBlock: @convention(block) (String) -> Void = { msg in errs.append(msg) }
        ctx.setObject(logBlock, forKeyedSubscript: "__mt_log" as NSString)
        ctx.setObject(errBlock, forKeyedSubscript: "__mt_err" as NSString)
        ctx.evaluateScript("var console = { log: function() { var a = Array.prototype.slice.call(arguments).map(function(x){ try { return typeof x === 'object' ? JSON.stringify(x) : String(x); } catch(e) { return String(x); } }); __mt_log(a.join(' ')); }, error: function() { var a = Array.prototype.slice.call(arguments).map(String); __mt_err(a.join(' ')); }, warn: function() { var a = Array.prototype.slice.call(arguments).map(String); __mt_log('[WARN] ' + a.join(' ')); } };")

        let value = ctx.evaluateScript(code)
        if let v = value, !v.isUndefined, logs.isEmpty, errs.isEmpty {
            logs.append(v.toString() ?? "")
        }

        let ms = Int(Date().timeIntervalSince(start) * 1000)
        return MTRunResult(
            command: "jsc",
            stdout: logs.joined(separator: "\n"),
            stderr: errs.joined(separator: "\n"),
            exitCode: errs.isEmpty ? 0 : 1,
            durationMs: ms,
            environment: "iOS JavaScriptCore (Real Local Runtime)"
        )
    }
}
