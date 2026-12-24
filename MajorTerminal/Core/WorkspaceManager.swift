import Foundation

public final class WorkspaceManager {
    public static let shared = WorkspaceManager()
    private let fm = FileManager.default

    public var rootURL: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = docs.appendingPathComponent("MajorProjects", isDirectory: true)
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    public func projectURL(for folderName: String) -> URL {
        let clean = sanitizeSegment(folderName)
        let url = rootURL.appendingPathComponent(clean, isDirectory: true)
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    public func sanitizeSegment(_ raw: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|")
        let parts = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: bad)
            .filter { !$0.isEmpty && $0 != "." && $0 != ".." }
        return parts.joined(separator: "_").isEmpty ? "project" : parts.joined(separator: "_")
    }

    public func safeFileURL(projectFolder: String, relativePath: String) throws -> URL {
        let base = projectURL(for: projectFolder).standardizedFileURL
        let trimmed = relativePath.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let target = (trimmed.isEmpty ? base : base.appendingPathComponent(trimmed)).standardizedFileURL
        guard target.path == base.path || target.path.hasPrefix(base.path + "/") else {
            throw NSError(domain: "MAJOR", code: 403, userInfo: [NSLocalizedDescriptionKey: "تم رفض المسار خارج مجلد المشروع."])
        }
        return target
    }

    public func listItems(projectFolder: String, subPath: String = "") -> [MTFileItem] {
        guard let dir = try? safeFileURL(projectFolder: projectFolder, relativePath: subPath),
              let names = try? fm.contentsOfDirectory(atPath: dir.path) else {
            return []
        }
        let base = projectURL(for: projectFolder).standardizedFileURL.path
        var items: [MTFileItem] = []
        for name in names.sorted() {
            let full = dir.appendingPathComponent(name)
            var isDir: ObjCBool = false
            fm.fileExists(atPath: full.path, isDirectory: &isDir)
            let attrs = (try? fm.attributesOfItem(atPath: full.path)) ?? [:]
            let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
            let mod = attrs[.modificationDate] as? Date
            let posix = (attrs[.posixPermissions] as? NSNumber)?.intValue ?? 0
            let perm = String(format: "%o", posix)
            var rel = full.standardizedFileURL.path
            if rel.hasPrefix(base + "/") { rel = String(rel.dropFirst(base.count + 1)) }
            items.append(MTFileItem(
                name: name,
                relativePath: rel,
                isDirectory: isDir.boolValue,
                sizeBytes: size,
                modifiedAt: mod,
                permissions: perm
            ))
        }
        return items.sorted {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    public func listAllFilesRecursive(projectFolder: String) -> [MTFileItem] {
        let base = projectURL(for: projectFolder).standardizedFileURL
        guard let enumerator = fm.enumerator(at: base, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]) else {
            return []
        }
        var out: [MTFileItem] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
            let std = url.standardizedFileURL.path
            guard std.hasPrefix(base.path + "/") else { continue }
            let rel = String(std.dropFirst(base.path.count + 1))
            let attrs = (try? fm.attributesOfItem(atPath: std)) ?? [:]
            let posix = (attrs[.posixPermissions] as? NSNumber)?.intValue ?? 0
            out.append(MTFileItem(
                name: url.lastPathComponent,
                relativePath: rel,
                isDirectory: values?.isDirectory ?? false,
                sizeBytes: Int64(values?.fileSize ?? 0),
                modifiedAt: values?.contentModificationDate,
                permissions: String(format: "%o", posix)
            ))
        }
        return out.sorted { $0.relativePath < $1.relativePath }
    }

    public func readFile(projectFolder: String, relativePath: String) throws -> String {
        let url = try safeFileURL(projectFolder: projectFolder, relativePath: relativePath)
        return try String(contentsOf: url, encoding: .utf8)
    }

    public func writeFile(projectFolder: String, relativePath: String, content: String) throws {
        let url = try safeFileURL(projectFolder: projectFolder, relativePath: relativePath)
        let parent = url.deletingLastPathComponent()
        if !fm.fileExists(atPath: parent.path) {
            try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        }
        try content.write(to: url, atomically: true, encoding: .utf8)
    }

    public func createDirectory(projectFolder: String, relativePath: String) throws {
        let url = try safeFileURL(projectFolder: projectFolder, relativePath: relativePath)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
    }

    public func deleteItem(projectFolder: String, relativePath: String) throws {
        let url = try safeFileURL(projectFolder: projectFolder, relativePath: relativePath)
        guard fm.fileExists(atPath: url.path) else { return }
        try fm.removeItem(at: url)
    }

    public func renameItem(projectFolder: String, oldPath: String, newPath: String) throws {
        let src = try safeFileURL(projectFolder: projectFolder, relativePath: oldPath)
        let dst = try safeFileURL(projectFolder: projectFolder, relativePath: newPath)
        let parent = dst.deletingLastPathComponent()
        if !fm.fileExists(atPath: parent.path) {
            try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        }
        if fm.fileExists(atPath: dst.path) {
            try fm.removeItem(at: dst)
        }
        try fm.moveItem(at: src, at: dst)
    }

    public func deleteProjectFolder(_ folderName: String) {
        let url = projectURL(for: folderName)
        try? fm.removeItem(at: url)
    }

    public func searchFiles(projectFolder: String, query: String) -> [(path: String, line: Int, snippet: String)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var hits: [(String, Int, String)] = []
        for item in listAllFilesRecursive(projectFolder: projectFolder) where !item.isDirectory {
            guard item.sizeBytes < 500_000, let content = try? readFile(projectFolder: projectFolder, relativePath: item.relativePath) else { continue }
            for (idx, line) in content.components(separatedBy: "\n").enumerated() {
                if line.localizedCaseInsensitiveContains(q) {
                    hits.append((item.relativePath, idx + 1, line.trimmingCharacters(in: .whitespaces)))
                    if hits.count >= 50 { return hits }
                }
            }
        }
        return hits
    }

    public func exportProjectAsJSON(project: MTProject) -> URL? {
        var map: [String: String] = [:]
        for item in listAllFilesRecursive(projectFolder: project.folderName) where !item.isDirectory {
            if let text = try? readFile(projectFolder: project.folderName, relativePath: item.relativePath) {
                map[item.relativePath] = text
            }
        }
        let payload: [String: Any] = [
            "name": project.name,
            "language": project.language,
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "files": map
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) else { return nil }
        let out = fm.temporaryDirectory.appendingPathComponent("\(project.folderName)_backup.json")
        try? data.write(to: out, options: .atomic)
        return out
    }
}
