import Foundation

public struct AcronymStore: Sendable {
    public let acronyms: [Acronym]

    public init(acronyms: [Acronym]) {
        self.acronyms = acronyms
    }

    public init(json: Data) throws {
        self.init(acronyms: try JSONDecoder().decode([Acronym].self, from: json))
    }

    /// The data compiled into the binary.
    public static func embedded() throws -> AcronymStore {
        try AcronymStore(json: Data(embeddedAcronymsJSON.utf8))
    }

    /// All meanings of an acronym, ignoring case. Punctuation is ignored only when
    /// nothing matches exactly, so "ID" doesn't also return "I+D".
    public func lookup(_ query: String) -> [Acronym] {
        let exact = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = acronyms.filter { $0.acronym.lowercased() == exact }
        if !matches.isEmpty { return matches }

        let key = Self.normalize(query)
        guard !key.isEmpty else { return [] }
        return acronyms.filter { Self.normalize($0.acronym) == key }
    }

    /// Distinct acronyms that start with the query, in alphabetical order.
    public func suggestions(for query: String, limit: Int = 5) -> [String] {
        let key = Self.normalize(query)
        guard !key.isEmpty else { return [] }
        var seen = Set<String>()
        var result: [String] = []
        for entry in acronyms where result.count < limit {
            if Self.normalize(entry.acronym).hasPrefix(key),
                seen.insert(entry.acronym.lowercased()).inserted
            {
                result.append(entry.acronym)
            }
        }
        return result
    }

    static func normalize(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}
