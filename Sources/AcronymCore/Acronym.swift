import Foundation

public struct Acronym: Codable, Hashable, Sendable {
    public let acronym: String
    public let expansion: String
    public let description: String?
    public let sources: [String]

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
