import Foundation

enum Shell {
    static func execute(_ path: String, _ arguments: [String]) -> (status: Int32, output: String) {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return (-1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }

    @discardableResult
    static func run(_ path: String, _ arguments: String...) -> String {
        execute(path, arguments).output
    }

    // Wraps a value in single quotes for use inside a shell command.
    static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    // Runs a shell command as root through AppleScript's `do shell script`.
    @discardableResult
    static func runAsRoot(_ command: String) -> Bool {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \"\(escaped)\" with administrator privileges")?
            .executeAndReturnError(&error)
        return error == nil
    }
}

extension String {
    // Comma-separated entries, trimmed, with empty ones dropped.
    var commaSeparated: [String] {
        split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    // True for host names and IP addresses: letters, numbers, dots, colons, and hyphens.
    var isHostLike: Bool {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".:-"))
        return !isEmpty && unicodeScalars.allSatisfy(allowed.contains)
    }
}
