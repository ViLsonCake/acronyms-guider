import Foundation

public struct Acronym: Codable, Hashable, Sendable, Identifiable {
    public let acronym: String
    public let expansion: String
    public let description: String?
    public let sources: [String]

    public init(acronym: String, expansion: String, description: String? = nil, sources: [String] = []) {
        self.acronym = acronym
        self.expansion = expansion
        self.description = description
        self.sources = sources
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        acronym = try container.decode(String.self, forKey: .acronym)
        expansion = try container.decode(String.self, forKey: .expansion)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        sources = try container.decodeIfPresent([String].self, forKey: .sources) ?? []
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(acronym, forKey: .acronym)
        try container.encode(expansion, forKey: .expansion)
        try container.encodeIfPresent(description, forKey: .description)
        if !sources.isEmpty { try container.encode(sources, forKey: .sources) }
    }

    private enum CodingKeys: String, CodingKey {
        case acronym, expansion, description, sources
    }

    /// Two entries with the same id are the same meaning, whatever their case and punctuation.
    public var id: String {
        "\(Self.idPart(acronym))|\(Self.idPart(expansion))"
    }

    private static func idPart(_ text: String) -> String {
        let normalized = normalize(text)
        return normalized.isEmpty ? text.lowercased() : normalized
    }

    /// Lowercase letters and digits only: "CI/CD" becomes "cicd".
    public static func normalize(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    public var googleURL: String {
        Self.googleURL(for: "\(acronym) \(expansion)")
    }

    public static func googleURL(for query: String) -> String {
        // Only ASCII letters and digits stay as they are: "&" and "+" have a meaning in a query.
        let allowed = CharacterSet(
            charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        return "https://www.google.com/search?q=\(encoded)"
    }
}
