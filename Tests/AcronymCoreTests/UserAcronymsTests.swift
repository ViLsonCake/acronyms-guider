import Foundation
import Testing

@testable import AcronymCore

@Suite final class UserAcronymsTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let user: UserAcronyms

    init() {
        user = UserAcronyms(
            fileURL: folder.appendingPathComponent("nested/acronyms.json"),
            builtIn: AcronymStore(acronyms: [
                Acronym(acronym: "SLA", expansion: "Service Level Agreement", description: "Built in")
            ]))
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    private func importing(_ json: String) throws -> UserAcronyms.ImportSummary {
        try user.importJSON(Data(json.utf8))
    }

    @Test func addsThenUpdates() throws {
        #expect(try user.load().isEmpty)
        #expect(try user.add(Acronym(acronym: " ABC ", expansion: "Our\n Team", description: " ")) == .added)
        #expect(try user.load() == [Acronym(acronym: "ABC", expansion: "Our Team")])
        #expect(try user.add(Acronym(acronym: "abc", expansion: "Our-Team", description: "Text")) == .updated)
        #expect(try user.add(Acronym(acronym: "abc", expansion: "Our-Team")) == .unchanged)
        #expect(try user.load() == [Acronym(acronym: "abc", expansion: "Our-Team", description: "Text")])
    }

    @Test func skipsWhatIsBuiltIn() throws {
        #expect(try user.add(Acronym(acronym: "SLA", expansion: "Service Level Agreement")) == .unchanged)
        #expect(try user.add(Acronym(acronym: "SLA", expansion: "Service Level Agreement", description: "Mine")) == .added)
    }

    @Test func rejectsMissingText() {
        #expect(throws: UserAcronyms.Failure.self) { try user.add(Acronym(acronym: " ", expansion: "x")) }
        #expect(throws: UserAcronyms.Failure.self) { try user.add(Acronym(acronym: "x", expansion: "")) }
    }

    @Test func dropsControlCharacters() throws {
        try user.add(Acronym(acronym: "X\u{1B}[31m", expansion: "Y\u{7}", description: "a\u{1B}b\n  - c"))
        #expect(try user.load() == [Acronym(acronym: "X[31m", expansion: "Y", description: "ab\n  - c")])
    }

    @Test func replacesAndRemoves() throws {
        let a = Acronym(acronym: "A", expansion: "Alpha", description: "d")
        let b = Acronym(acronym: "B", expansion: "Beta")
        try user.add(a)
        try user.add(b)
        try user.replace(id: a.id, with: Acronym(acronym: "A", expansion: "Able"))
        #expect(try user.load().map(\.expansion) == ["Able", "Beta"])
        try user.replace(id: b.id, with: Acronym(acronym: "A", expansion: "able", description: "merged"))
        #expect(try user.load() == [Acronym(acronym: "A", expansion: "able", description: "merged")])
        try user.remove(ids: [Acronym(acronym: "a", expansion: "ABLE").id])
        #expect(try user.load().isEmpty)
    }

    @Test func importsList() throws {
        try user.add(Acronym(acronym: "OLD", expansion: "Old One", description: "keep"))
        let json = """
            [{"acronym": "NEW", "expansion": "New One", "sources": ["team"]},
             {"acronym": "OLD", "expansion": "Old one"},
             {"acronym": "SLA", "expansion": "Service Level Agreement"}]
            """
        #expect(try importing(json) == .init(added: 1, updated: 1, unchanged: 1))
        #expect(try importing(json) == .init(added: 0, updated: 0, unchanged: 3))
        #expect(try user.load() == [
            Acronym(acronym: "NEW", expansion: "New One", sources: ["team"]),
            Acronym(acronym: "OLD", expansion: "Old one", description: "keep"),
        ])
    }

    @Test(arguments: [
        (#"[{"acronym": "A", "expansion": "B"}, {"acronym": "C"}]"#, "Entry 2: The full name (expansion) is missing."),
        (#"[{"acronym": "A", "expansion": "B"}, {"acronym": 5, "expansion": "B"}]"#, "Entry 2 (acronym) has the wrong type."),
        (#"[{"acronym": "A", "expansion": "B"}, "C"]"#, "Entry 2 has the wrong type."),
        (#"{"acronym": "A", "expansion": "B"}"#, "Expected a JSON list of acronyms."),
        ("nope", "This isn't valid JSON."),
    ])
    func importsNothingWhenInvalid(json: String, message: String) throws {
        #expect(throws: UserAcronyms.Failure(message: message)) { try importing(json) }
        #expect(try user.load().isEmpty)
    }

    @Test func neverOverwritesDamagedFile() throws {
        try FileManager.default.createDirectory(
            at: user.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: user.fileURL)
        #expect(throws: UserAcronyms.Failure.self) { try user.load() }
        #expect(throws: UserAcronyms.Failure.self) { try user.add(Acronym(acronym: "A", expansion: "B")) }
        #expect(throws: UserAcronyms.Failure.self) { try importing("[]") }
        #expect(throws: UserAcronyms.Failure.self) { try user.remove(ids: []) }
        #expect(try String(contentsOf: user.fileURL, encoding: .utf8) == "broken")
    }
}
