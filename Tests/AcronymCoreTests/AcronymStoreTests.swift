import Foundation
import Testing

@testable import AcronymCore

private func entry(_ acronym: String, _ expansion: String) -> Acronym {
    Acronym(acronym: acronym, expansion: expansion, description: nil, sources: [])
}

@Suite struct LookupTests {
    let store = AcronymStore(acronyms: [
        entry("CI/CD", "Continuous Integration/Continuous Delivery"),
        entry("I+D", "Investigación y Desarrollo"),
        entry("ID", "Identifier"),
        entry("SOC", "Security Operations Center"),
        entry("SOC", "System on Chip"),
        entry("SOCKS", "Socket Secure"),
    ])

    @Test func ignoresCase() {
        #expect(store.lookup(" soc ").map(\.expansion) == ["Security Operations Center", "System on Chip"])
    }

    @Test func ignoresPunctuationWhenNothingMatchesExactly() {
        #expect(store.lookup("cicd").map(\.acronym) == ["CI/CD"])
        #expect(store.lookup("ci-cd").map(\.acronym) == ["CI/CD"])
    }

    @Test func exactMatchWinsOverPunctuationMatch() {
        #expect(store.lookup("id").map(\.acronym) == ["ID"])
        #expect(store.lookup("i+d").map(\.acronym) == ["I+D"])
    }

    @Test(arguments: ["", "  ", "&", "nope"])
    func findsNothing(query: String) {
        #expect(store.lookup(query).isEmpty)
    }

    @Test func suggestsDistinctAcronymsByPrefix() {
        #expect(store.suggestions(for: "so") == ["SOC", "SOCKS"])
        #expect(store.suggestions(for: "so", limit: 1) == ["SOC"])
        #expect(store.suggestions(for: "&").isEmpty)
    }

    @Test func encodesGoogleURL() {
        #expect(Acronym.googleURL(for: "R&D a+b é") == "https://www.google.com/search?q=R%26D%20a%2Bb%20%C3%A9")
    }
}

@Suite struct CombinedTests {
    let builtIn = AcronymStore(acronyms: [
        Acronym(acronym: "SLA", expansion: "Service Level Agreement", description: "Built in"),
        entry("SLO", "Service Level Objective"),
    ])

    @Test func userEntriesComeFirst() {
        let store = builtIn.combined(user: [entry("SLA", "Our Meaning")])
        #expect(store.lookup("sla").map(\.expansion) == ["Our Meaning", "Service Level Agreement"])
        #expect(store.suggestions(for: "s") == ["SLA", "SLO"])
    }

    @Test func userEntryReplacesSameMeaning() {
        let own = Acronym(acronym: "Sla", expansion: "service-level agreement", description: "Mine")
        #expect(builtIn.combined(user: [own]).lookup("SLA") == [own])
    }

    @Test func keepsBuiltInDescription() {
        let store = builtIn.combined(user: [entry("SLA", "Service-Level Agreement")])
        #expect(store.lookup("SLA").map(\.description) == ["Built in"])
    }
}

@Suite struct EmbeddedDataTests {
    @Test func idsAreUnique() throws {
        let acronyms = try AcronymStore.embedded().acronyms
        #expect(Set(acronyms.map(\.id)).count == acronyms.count)
    }

    @Test func matchesDataFile() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("data/acronyms.json")
        let fromFile = try AcronymStore(json: Data(contentsOf: file)).acronyms
        #expect(try AcronymStore.embedded().acronyms == fromFile, "Run scripts/embed.sh")
    }

    @Test func descriptionIsOptional() throws {
        let store = try AcronymStore.embedded()
        #expect(store.lookup("SLA").first?.description?.isEmpty == false)
        let tls = try #require(store.lookup("TLS").first)
        #expect(tls.expansion == "Transport Layer Security")
        #expect(tls.description == nil)
    }
}
