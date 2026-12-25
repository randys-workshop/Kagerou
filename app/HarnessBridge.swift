import Foundation

/// Summary of a specialist bot reported by `kagerou bots`.
public struct BotSummary: Codable, Equatable, Identifiable, Sendable {
    public let name: String
    public let workflow: String
    public let model: String
    public let permission: String
    public let memoryScope: String

    public var id: String { name }

    public init(name: String, workflow: String, model: String, permission: String, memoryScope: String) {
        self.name = name
        self.workflow = workflow
        self.model = model
        self.permission = permission
        self.memoryScope = memoryScope
    }
}

/// Alternative candidate returned inside `RoutePreview.alternatives`.
public struct RouteAlternative: Codable, Equatable, Sendable {
    public let bot: String
    public let workflow: String
    public let score: Int
    public let matchedKeywords: [String]

    enum CodingKeys: String, CodingKey {
        case bot
        case workflow
        case score
        case matchedKeywords = "matched_keywords"
    }

    public init(bot: String, workflow: String, score: Int, matchedKeywords: [String]) {
        self.bot = bot
        self.workflow = workflow
        self.score = score
        self.matchedKeywords = matchedKeywords
    }
}

/// Transparent routing decision returned by `kagerou route "<prompt>"`.
public struct RoutePreview: Codable, Equatable, Sendable {
    public let bot: String
    public let workflow: String
    public let permission: String?
    public let memoryScope: String?
    public let reason: String
    public let confidence: Double?
    public let alternatives: [RouteAlternative]?

    enum CodingKeys: String, CodingKey {
        case bot
        case workflow
        case permission
        case memoryScope = "memory_scope"
        case reason
        case confidence
        case alternatives
    }

    public init(
        bot: String,
        workflow: String,
        permission: String? = nil,
        memoryScope: String? = nil,
        reason: String,
        confidence: Double? = nil,
        alternatives: [RouteAlternative]? = nil
    ) {
        self.bot = bot
        self.workflow = workflow
        self.permission = permission
        self.memoryScope = memoryScope
        self.reason = reason
        self.confidence = confidence
        self.alternatives = alternatives
    }
}

/// Memory record returned by `kagerou memory search <scope> <query>`.
public struct MemoryEntry: Codable, Equatable, Identifiable, Sendable {
    public let id: Int64
    public let scope: String
    public let key: String
    public let content: String
    public let source: String
    public let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case scope
        case key
        case content
        case source
        case updatedAt = "updated_at"
    }

    public init(id: Int64, scope: String, key: String, content: String, source: String, updatedAt: String) {
        self.id = id
        self.scope = scope
        self.key = key
        self.content = content
        self.source = source
        self.updatedAt = updatedAt
    }
}

/// Result of `kagerou health [url]`.
public struct HarnessHealth: Equatable, Sendable {
    public let healthy: Bool
    public let message: String

    public init(healthy: Bool, message: String) {
        self.healthy = healthy
        self.message = message
    }
}

public enum HarnessBridgeError: Error, LocalizedError, Sendable {
    case binaryNotFound(searched: [String])
    case executionFailed(arguments: [String], status: Int32, stderr: String)
    case invalidOutput(arguments: [String], detail: String)

    public var errorDescription: String? {
        switch self {
        case .binaryNotFound(let paths):
            return "kagerou CLI binary not found (searched: \(paths.joined(separator: ", ")))"
        case .executionFailed(let args, let status, let stderr):
            let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            return "kagerou \(args.joined(separator: " ")) failed with exit \(status)\(detail.isEmpty ? "" : ": \(detail)")"
        case .invalidOutput(let args, let detail):
            return "Invalid output from kagerou \(args.joined(separator: " ")): \(detail)"
        }
    }
}

/// Lightweight bridge from Kagerou Studio to the headless Rust `kagerou` CLI.
/// Delegates all routing, memory, and provider checks to the CLI with no duplicated logic.
public struct HarnessBridge: Sendable {
    public let binaryPath: String

    public static var defaultSearchPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            "/Users/randy/Development/Kagerou/harness/target/release/kagerou",
            "harness/target/release/kagerou",
            "\(home)/.kagerou/bin/kagerou",
        ]
    }

    public static func detectBinaryPath(searchPaths: [String] = defaultSearchPaths) -> String? {
        let fm = FileManager.default
        return searchPaths.first { fm.isExecutableFile(atPath: $0) }
    }

    public init(binaryPath: String? = nil) {
        if let explicit = binaryPath, !explicit.isEmpty {
            self.binaryPath = explicit
        } else {
            self.binaryPath = Self.detectBinaryPath() ?? Self.defaultSearchPaths[0]
        }
    }

    public var isAvailable: Bool {
        FileManager.default.isExecutableFile(atPath: binaryPath)
    }

    /// Runs `kagerou health [url]` and returns status without throwing on unhealthy endpoints.
    public func health(url: String? = nil) -> HarnessHealth {
        var args = ["health"]
        if let url, !url.isEmpty { args.append(url) }
        do {
            let result = try run(args)
            let output = (result.stdout.isEmpty ? result.stderr : result.stdout)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return HarnessHealth(healthy: result.exitCode == 0, message: output)
        } catch {
            return HarnessHealth(healthy: false, message: error.localizedDescription)
        }
    }

    /// Runs `kagerou bots` and parses the registered specialist summaries.
    public func listBots() throws -> [BotSummary] {
        let args = ["bots"]
        let result = try runChecked(args)
        return result.stdout
            .split(whereSeparator: \.isNewline)
            .compactMap { Self.parseBotLine(String($0)) }
    }

    /// Runs `kagerou route "<prompt>"` and decodes its JSON `RoutePreview`.
    public func previewRoute(prompt: String) throws -> RoutePreview {
        let args = ["route", prompt]
        let result = try runChecked(args)
        guard let data = result.stdout.data(using: .utf8) else {
            throw HarnessBridgeError.invalidOutput(arguments: args, detail: "stdout is not valid UTF-8")
        }
        do {
            return try JSONDecoder().decode(RoutePreview.self, from: data)
        } catch {
            throw HarnessBridgeError.invalidOutput(arguments: args, detail: error.localizedDescription)
        }
    }

    /// Runs `kagerou memory search <scope> <query>` and decodes matching entries.
    public func searchMemory(scope: String, query: String) throws -> [MemoryEntry] {
        let args = ["memory", "search", scope, query]
        let result = try runChecked(args)
        guard let data = result.stdout.data(using: .utf8) else {
            throw HarnessBridgeError.invalidOutput(arguments: args, detail: "stdout is not valid UTF-8")
        }
        do {
            return try JSONDecoder().decode([MemoryEntry].self, from: data)
        } catch {
            throw HarnessBridgeError.invalidOutput(arguments: args, detail: error.localizedDescription)
        }
    }

    // MARK: - Private helpers

    private func runChecked(_ arguments: [String]) throws -> (exitCode: Int32, stdout: String, stderr: String) {
        let result = try run(arguments)
        guard result.exitCode == 0 else {
            throw HarnessBridgeError.executionFailed(
                arguments: arguments,
                status: result.exitCode,
                stderr: result.stderr
            )
        }
        return result
    }

    private func run(_ arguments: [String]) throws -> (exitCode: Int32, stdout: String, stderr: String) {
        guard FileManager.default.isExecutableFile(atPath: binaryPath) else {
            throw HarnessBridgeError.binaryNotFound(searched: [binaryPath] + Self.defaultSearchPaths)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: binaryPath)
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()

        let group = DispatchGroup()
        var stdoutData = Data()
        var stderrData = Data()

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        group.wait()
        process.waitUntilExit()

        let stdout = String(data: stdoutData, encoding: .utf8) ?? ""
        let stderr = String(data: stderrData, encoding: .utf8) ?? ""
        return (process.terminationStatus, stdout, stderr)
    }

    private static func parseBotLine(_ line: String) -> BotSummary? {
        let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let name = tokens.first else { return nil }

        var fields: [String: String] = [:]
        for token in tokens.dropFirst() {
            if let eq = token.firstIndex(of: "=") {
                let key = String(token[..<eq])
                let value = String(token[token.index(after: eq)...])
                fields[key] = value
            }
        }

        guard
            let workflow = fields["workflow"],
            let model = fields["model"],
            let permission = fields["perm"],
            let scope = fields["scope"]
        else {
            return nil
        }

        return BotSummary(
            name: name,
            workflow: workflow,
            model: model,
            permission: permission,
            memoryScope: scope
        )
    }
}
