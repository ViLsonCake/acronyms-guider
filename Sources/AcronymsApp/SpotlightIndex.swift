import AcronymCore
import CoreSpotlight
import CryptoKit
import Foundation

/// Keeps Spotlight in step with the built-in and the user's acronyms.
enum SpotlightIndex {
    private static let userDomain = "user"
    private static let builtInDomain = "builtin"
    /// Raise this when the way items look in Spotlight changes, so that they are indexed again.
    private static let format = 1

    /// Runs one update at a time, across processes. Returns false when Spotlight was up to date.
    @discardableResult
    static func sync() async throws -> Bool {
        // A separate data file is for testing and must not end up in Spotlight.
        guard ProcessInfo.processInfo.environment[UserAcronyms.fileOverrideVariable] == nil else { return false }
        let lock = try await FileLock(
            url: UserAcronyms.defaultFileURL.deletingLastPathComponent().appendingPathComponent("spotlight.lock"))
        defer { lock.unlock() }

        // Read only after getting the lock, so that the last update always has the latest data.
        let builtIn = try AcronymStore.embedded()
        let user = try UserAcronyms(builtIn: builtIn).load()
        let userIDs = Set(user.map(\.id))
        let all = builtIn.combined(user: user).acronyms
        let userItems = all.filter { userIDs.contains($0.id) }
        let builtInItems = all.filter { !userIDs.contains($0.id) }

        // Named, because the default index can't remember what it contains (its "client state").
        let index = CSSearchableIndex(name: "acronyms")
        let state = try Data("\(digest(userItems)) \(digest(builtInItems))".utf8)
        if let current = try? await index.fetchLastClientState(), current == state { return false }

        try await index.deleteSearchableItems(withDomainIdentifiers: [userDomain, builtInDomain])
        index.beginBatch()
        try await index.indexSearchableItems(
            userItems.map { item($0, domain: userDomain) } + builtInItems.map { item($0, domain: builtInDomain) })
        try await index.endBatch(withClientState: state)
        return true
    }

    /// Finds the entry behind a Spotlight result.
    static func entry(forItem identifier: String) throws -> (acronym: Acronym, isUsers: Bool)? {
        let parts = identifier.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        let builtIn = try AcronymStore.embedded()
        let user = try UserAcronyms(builtIn: builtIn).load()
        guard let match = builtIn.combined(user: user).acronyms.first(where: { $0.id == parts[1] }) else {
            return nil
        }
        return (match, user.contains { $0.id == match.id })
    }

    private static func item(_ entry: Acronym, domain: String) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .text)
        let title = "\(entry.acronym) — \(entry.expansion)"
        attributes.title = title
        attributes.displayName = title
        attributes.contentDescription = entry.description?.replacingOccurrences(of: "\n  - ", with: "\n• ")
        attributes.keywords = [entry.acronym, Acronym.normalize(entry.acronym), entry.expansion]
        attributes.rankingHint = domain == userDomain ? 100 : 90
        let item = CSSearchableItem(
            uniqueIdentifier: "\(domain):\(entry.id)", domainIdentifier: domain, attributeSet: attributes)
        item.expirationDate = .distantFuture
        return item
    }

    private static func digest(_ entries: [Acronym]) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let hash = SHA256.hash(data: try encoder.encode(entries) + Data("v\(format)".utf8))
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}

/// An exclusive lock between processes.
private final class FileLock: Sendable {
    private let descriptor: Int32

    init(url: URL) async throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        descriptor = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
        while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    func unlock() {
        close(descriptor)
    }
}
