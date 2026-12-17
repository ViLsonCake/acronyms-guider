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

    /// The user's entries followed by this store's. A user entry replaces the one with the same
    /// meaning, but keeps its description when it has none of its own.
    public func combined(user: [Acronym]) -> AcronymStore {
        let own = Dictionary(acronyms.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let userIDs = Set(user.map(\.id))
        let merged = user.map { entry in
            Acronym(
                acronym: entry.acronym, expansion: entry.expansion,
                description: entry.description ?? own[entry.id]?.description, sources: entry.sources)
        }
        return AcronymStore(acronyms: merged + acronyms.filter { !userIDs.contains($0.id) })
    }

    /// All meanings of an acronym, ignoring case. Punctuation is ignored only when
    /// nothing matches exactly, so "ID" doesn't also return "I+D".
    public func lookup(_ query: String) -> [Acronym] {
        let exact = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = acronyms.filter { $0.acronym.lowercased() == exact }
        if !matches.isEmpty { return matches }

        let key = Acronym.normalize(query)
        guard !key.isEmpty else { return [] }
        return acronyms.filter { Acronym.normalize($0.acronym) == key }
    }

    /// Distinct acronyms that start with the query, in alphabetical order.
    public func suggestions(for query: String, limit: Int = 5) -> [String] {
        let key = Acronym.normalize(query)
        guard !key.isEmpty else { return [] }
        var seen = Set<String>()
        var result: [String] = []
        for entry in acronyms
        where Acronym.normalize(entry.acronym).hasPrefix(key)
            && seen.insert(entry.acronym.lowercased()).inserted
        {
            result.append(entry.acronym)
        }
        return Array(result.sorted { $0.lowercased() < $1.lowercased() }.prefix(limit))
    }
}
