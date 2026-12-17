import Foundation

/// The acronyms the user added, stored in one JSON file shared by the CLI and the app.
public struct UserAcronyms: Sendable {
    public enum Change: Equatable, Sendable {
        case added, updated, unchanged
    }

    public struct ImportSummary: Equatable, Sendable {
        public var added = 0
        public var updated = 0
        public var unchanged = 0
    }

    public struct Failure: LocalizedError, Equatable {
        public let message: String
        public var errorDescription: String? { message }

        public init(message: String) {
            self.message = message
        }
    }

    public let fileURL: URL
    private let builtIn: [String: Acronym]

    public init(fileURL: URL = UserAcronyms.defaultFileURL, builtIn: AcronymStore) {
        self.fileURL = fileURL
        self.builtIn = Dictionary(
            builtIn.acronyms.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public static let fileOverrideVariable = "ACR_DATA_FILE"

    public static var defaultFileURL: URL {
        if let path = ProcessInfo.processInfo.environment[fileOverrideVariable], !path.isEmpty {
            return URL(fileURLWithPath: path)
        }
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return folder.appendingPathComponent("acr/acronyms.json")
    }

    /// Throws when the file exists but can't be read, so that a damaged file is never overwritten.
    public func load() throws -> [Acronym] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            return try AcronymStore(json: Data(contentsOf: fileURL)).acronyms
        } catch {
            throw Failure(message: "Can't read your acronyms in \(fileURL.path). Fix or remove that file.")
        }
    }

    /// Adds an entry, or updates the one with the same meaning.
    @discardableResult
    public func add(_ acronym: Acronym) throws -> Change {
        var entries = try load()
        let change = apply(try Self.cleaned(acronym), to: &entries)
        if change != .unchanged { try save(entries) }
        return change
    }

    /// Replaces an edited entry, whose acronym and expansion may have changed.
    public func replace(id: String, with acronym: Acronym) throws {
        let new = try Self.cleaned(acronym)
        var entries = try load().filter { $0.id != id || $0.id == new.id }
        if let index = entries.firstIndex(where: { $0.id == new.id }) {
            entries[index] = new
        } else {
            entries.append(new)
        }
        try save(entries)
    }

    public func remove(ids: Set<String>) throws {
        try save(try load().filter { !ids.contains($0.id) })
    }

    /// Imports a JSON list. Nothing is saved when any entry is invalid.
    public func importJSON(_ data: Data) throws -> ImportSummary {
        let imported = try Self.parse(data)
        var entries = try load()
        var summary = ImportSummary()
        for entry in imported {
            switch apply(entry, to: &entries) {
            case .added: summary.added += 1
            case .updated: summary.updated += 1
            case .unchanged: summary.unchanged += 1
            }
        }
        if summary.added + summary.updated > 0 { try save(entries) }
        return summary
    }

    // MARK: - Private

    /// An entry without a description doesn't remove the one already there.
    private func apply(_ new: Acronym, to entries: inout [Acronym]) -> Change {
        if let index = entries.firstIndex(where: { $0.id == new.id }) {
            let old = entries[index]
            let merged = Acronym(
                acronym: new.acronym, expansion: new.expansion,
                description: new.description ?? old.description,
                sources: new.sources.isEmpty ? old.sources : new.sources)
            guard merged != old else { return .unchanged }
            entries[index] = merged
            return .updated
        }
        if let known = builtIn[new.id], known.acronym == new.acronym, known.expansion == new.expansion,
            new.description == nil || new.description == known.description
        {
            return .unchanged
        }
        entries.append(new)
        return .added
    }

    private func save(_ entries: [Acronym]) throws {
        let sorted = entries.sorted {
            ($0.acronym.lowercased(), $0.expansion.lowercased())
                < ($1.acronym.lowercased(), $1.expansion.lowercased())
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // An atomic write would replace a symbolic link instead of the file it points to.
        let target = fileURL.resolvingSymlinksInPath()
        try FileManager.default.createDirectory(
            at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(sorted).write(to: target, options: .atomic)
    }

    private struct ImportedEntry: Decodable {
        let acronym, expansion, description: String?
        let sources: [String]?
    }

    private static func parse(_ data: Data) throws -> [Acronym] {
        let raw: [ImportedEntry]
        do {
            raw = try JSONDecoder().decode([ImportedEntry].self, from: data)
        } catch DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context) {
            guard let index = context.codingPath.first?.intValue else {
                throw Failure(message: "Expected a JSON list of acronyms.")
            }
            let field = context.codingPath.dropFirst().first.map { " (\($0.stringValue))" } ?? ""
            throw Failure(message: "Entry \(index + 1)\(field) has the wrong type.")
        } catch {
            throw Failure(message: "This isn't valid JSON.")
        }
        return try raw.enumerated().map { index, entry in
            do {
                return try cleaned(
                    Acronym(
                        acronym: entry.acronym ?? "", expansion: entry.expansion ?? "",
                        description: entry.description, sources: entry.sources ?? []))
            } catch let failure as Failure {
                throw Failure(message: "Entry \(index + 1): \(failure.message)")
            }
        }
    }

    /// Trims the text and drops control characters, which could otherwise reach the terminal.
    private static func cleaned(_ entry: Acronym) throws -> Acronym {
        let acronym = singleLine(entry.acronym)
        let expansion = singleLine(entry.expansion)
        guard !acronym.isEmpty else { throw Failure(message: "The acronym is missing.") }
        guard !expansion.isEmpty else { throw Failure(message: "The full name (expansion) is missing.") }
        let description = (entry.description ?? "")
            .components(separatedBy: .newlines)
            .map { withoutControls($0.replacingOccurrences(of: "\t", with: " ")) }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Acronym(
            acronym: acronym, expansion: expansion,
            description: description.isEmpty ? nil : description, sources: entry.sources)
    }

    private static func singleLine(_ text: String) -> String {
        withoutControls(text.split(whereSeparator: \.isWhitespace).joined(separator: " "))
    }

    private static func withoutControls(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { $0.properties.generalCategory != .control }))
    }
}
