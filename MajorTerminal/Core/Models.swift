import Foundation

public struct MTProject: Identifiable, Codable, Equatable {
    public var id: UUID = UUID()
    public var name: String
    public var folderName: String
    public var language: String
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
}

public struct MTFileItem: Identifiable, Equatable {
    public var id: String { relativePath }
    public let name: String
    public let relativePath: String
    public let isDirectory: Bool
    public let sizeBytes: Int64
    public let modifiedAt: Date?
    public let permissions: String
}

public struct MTRunResult: Identifiable, Equatable {
    public var id: UUID = UUID()
    public let command: String
    public let stdout: String
    public let stderr: String
    public let exitCode: Int
    public let durationMs: Int
    public let environment: String
    public let timestamp: Date = Date()
}

public struct MTTerminalEntry: Identifiable, Equatable {
    public var id: UUID = UUID()
    public let command: String
    public let output: String
    public let isError: Bool
    public let exitCode: Int
    public let timestamp: Date = Date()
}

public struct MTTerminalSession: Identifiable, Equatable {
    public var id: UUID = UUID()
    public var title: String
    public var workingDir: String = "."
    public var entries: [MTTerminalEntry] = []
    public var history: [String] = []
}

public struct MTToolStep: Identifiable, Codable, Equatable {
    public var id: UUID = UUID()
    public let toolName: String
    public let summary: String
    public let outputPreview: String
    public let succeeded: Bool
}

public struct MTChatMessage: Identifiable, Codable, Equatable {
    public var id: UUID = UUID()
    public let role: String
    public let text: String
    public var steps: [MTToolStep] = []
    public var modelUsed: String = ""
    public var timestamp: Date = Date()
}

public struct MTRemoteServer: Identifiable, Codable, Equatable {
    public var id: UUID = UUID()
    public var name: String
    public var endpointURL: String
    public var hostLabel: String
    public var lastStatus: String = "غير مفحوص"
}

public struct MTPendingDiff: Identifiable {
    public var id: UUID = UUID()
    public let path: String
    public let oldContent: String
    public let newContent: String
}

public struct MTTestItem: Identifiable {
    public var id: String { name }
    public let name: String
    public let status: String
    public let detail: String
}
