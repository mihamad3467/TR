import Foundation

public struct GHRepoFile: Identifiable {
    public var id: String { path }
    public let name: String
    public let path: String
    public let type: String
}

public final class GitHubClient {
    public static let shared = GitHubClient()

    public func listRepoContents(owner: String, repo: String, path: String = "", token: String) async throws -> [GHRepoFile] {
        let cleanPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let urlStr = "https://api.github.com/repos/\(owner)/\(repo)/contents/\(cleanPath)"
        guard let url = URL(string: urlStr) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw NSError(domain: "GitHub", code: code, userInfo: [NSLocalizedDescriptionKey: "GitHub HTTP \(code)"])
        }
        guard let arr = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr.compactMap { obj in
            guard let name = obj["name"] as? String,
                  let p = obj["path"] as? String,
                  let t = obj["type"] as? String else { return nil }
            return GHRepoFile(name: name, path: p, type: t)
        }
    }

    public func fetchFileText(owner: String, repo: String, path: String, token: String) async throws -> String {
        let urlStr = "https://api.github.com/repos/\(owner)/\(repo)/contents/\(path)"
        guard let url = URL(string: urlStr) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let b64 = obj["content"] as? String else {
            throw NSError(domain: "GitHub", code: 400, userInfo: [NSLocalizedDescriptionKey: "تعذر قراءة الملف من GitHub"])
        }
        let clean = b64.replacingOccurrences(of: "\n", with: "")
        guard let raw = Data(base64Encoded: clean), let text = String(data: raw, encoding: .utf8) else {
            throw NSError(domain: "GitHub", code: 400, userInfo: [NSLocalizedDescriptionKey: "فشل فك تشفير Base64"])
        }
        return text
    }
}
