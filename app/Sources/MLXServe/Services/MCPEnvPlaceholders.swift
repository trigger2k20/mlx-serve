import Foundation

/// `${NAME}` in an mcp.json entry's `env` values and `headers`, filled when the server
/// connects: from the app's environment, else from the login shell's (where a `.zshrc`
/// that loads Keychain items puts them), so a secret need not sit in mcp.json.
enum MCPEnvPlaceholders {
    struct UnsetVariable: LocalizedError {
        let name: String
        var errorDescription: String? {
            "mcp.json uses ${\(name)}, but \(name) is set neither in the app's environment nor in your login shell."
        }
    }

    private static let pattern = try! NSRegularExpression(pattern: #"\$\{([A-Za-z_][A-Za-z0-9_]*)\}"#)

    static func names(in entry: MCPServerEntry) -> [String] {
        let texts = Array((entry.env ?? [:]).values) + Array((entry.headers ?? [:]).values)
        var found = Set<String>()
        for text in texts {
            for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let r = Range(match.range(at: 1), in: text) { found.insert(String(text[r])) }
            }
        }
        return found.sorted()
    }

    static func expand(_ entry: MCPServerEntry, values: [String: String]) throws -> MCPServerEntry {
        func fill(_ text: String) throws -> String {
            var out = text
            for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
                guard let whole = Range(match.range, in: out), let nameRange = Range(match.range(at: 1), in: text)
                else { continue }
                let name = String(text[nameRange])
                guard let value = values[name] else { throw UnsetVariable(name: name) }
                out.replaceSubrange(whole, with: value)
            }
            return out
        }
        var out = entry
        out.env = try entry.env?.mapValues(fill)
        out.headers = try entry.headers?.mapValues(fill)
        return out
    }

    /// The process environment first; the shell is asked only for what it lacks.
    static func lookup(_ names: [String], process: [String: String],
                       shell: ([String]) -> [String: String]) -> [String: String] {
        var values = process.filter { names.contains($0.key) }
        let missing = names.filter { values[$0] == nil }
        if !missing.isEmpty {
            for (name, value) in shell(missing) where missing.contains(name) { values[name] = value }
        }
        return values
    }

    /// The entry with its placeholders filled. Spawns the login shell (off the main
    /// thread) only when the entry has a placeholder the app's environment lacks.
    static func resolved(_ entry: MCPServerEntry) async throws -> MCPServerEntry {
        let names = names(in: entry)
        guard !names.isEmpty else { return entry }
        let values = await Task.detached {
            lookup(names, process: ProcessInfo.processInfo.environment, shell: LoginShellEnv.values(of:))
        }.value
        return try expand(entry, values: values)
    }
}
