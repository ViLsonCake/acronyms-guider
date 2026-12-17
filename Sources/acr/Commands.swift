import AcronymCore
import Foundation

/// The options that manage the user's own acronyms.
struct Commands {
    struct UsageError: Error {
        let message: String
    }

    let user: UserAcronyms

    static let names: Set<String> = ["--add", "--import", "--list", "--remove"]

    /// Returns the text to print.
    func run(_ name: String, _ arguments: [String]) throws -> String {
        switch name {
        case "--add":
            guard (2...3).contains(arguments.count) else {
                throw UsageError(message: "Usage: acr --add <acronym> \"<full name>\" [\"<description>\"]")
            }
            return try add(
                Acronym(
                    acronym: arguments[0], expansion: arguments[1],
                    description: arguments.count == 3 ? arguments[2] : nil))
        case "--import":
            guard arguments.count == 1 else {
                throw UsageError(message: "Usage: acr --import <file.json>")
            }
            return try importFile(arguments[0])
        case "--remove":
            guard (1...2).contains(arguments.count) else {
                throw UsageError(message: "Usage: acr --remove <acronym> [\"<full name>\"]")
            }
            return try remove(arguments[0], expansion: arguments.count == 2 ? arguments[1] : nil)
        default:
            guard arguments.isEmpty else { throw UsageError(message: "Usage: acr --list") }
            return try list()
        }
    }

    private func add(_ entry: Acronym) throws -> String {
        let title = Self.title(entry)
        switch try user.add(entry) {
        case .added: return "Added \(title)"
        case .updated: return "Updated \(title)"
        case .unchanged: return "Already there: \(title)"
        }
    }

    private func importFile(_ path: String) throws -> String {
        let data: Data
        do {
            data = try Data(contentsOf: URL(fileURLWithPath: path))
        } catch {
            throw UserAcronyms.Failure(message: "Can't read \(path).")
        }
        let summary = try user.importJSON(data)
        return "Imported \(path): \(summary.added) added, \(summary.updated) updated, \(summary.unchanged) unchanged"
    }

    private func list() throws -> String {
        let entries = try user.load()
        guard !entries.isEmpty else {
            return "You haven't added any acronyms yet. Try: acr --add <acronym> \"<full name>\""
        }
        let width = entries.map(\.acronym.count).max() ?? 0
        return entries.map { entry in
            entry.acronym + String(repeating: " ", count: width - entry.acronym.count + 2) + entry.expansion
        }.joined(separator: "\n")
    }

    private func remove(_ acronym: String, expansion: String?) throws -> String {
        var matches = AcronymStore(acronyms: try user.load()).lookup(acronym)
        if let expansion {
            let name = Acronym.normalize(expansion)
            matches = matches.filter { Acronym.normalize($0.expansion) == name }
        }
        guard let match = matches.first else {
            throw UserAcronyms.Failure(
                message: "\"\(acronym)\" isn't one of your acronyms. Built-in ones can't be removed.")
        }
        guard matches.count == 1 else {
            let names = matches.map { "  \($0.expansion)" }.joined(separator: "\n")
            throw UserAcronyms.Failure(
                message: "You have \(matches.count) meanings for \"\(acronym)\". Add the full name:\n\(names)")
        }
        try user.remove(ids: [match.id])
        return "Removed \(Self.title(match))"
    }

    private static func title(_ entry: Acronym) -> String {
        "\(entry.acronym) — \(entry.expansion)"
    }
}

enum SpotlightSync {
    /// Asks the Mac app, when installed, to update Spotlight in the background.
    static func request() {
        #if os(macOS)
        // A separate data file is for testing and must not end up in Spotlight.
        guard ProcessInfo.processInfo.environment[UserAcronyms.fileOverrideVariable] == nil else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", "-g", "-j", "-b", "dev.acronyms-guider.app", "--args", "--sync"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
        #endif
    }
}
