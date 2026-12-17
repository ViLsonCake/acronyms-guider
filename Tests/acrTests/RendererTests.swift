import AcronymCore
import Foundation
import Testing

@testable import acr

private func entry(_ acronym: String, _ expansion: String, _ description: String? = nil) throws -> Acronym {
    let store = try AcronymStore(json: JSONEncoder().encode([
        Fields(acronym: acronym, expansion: expansion, description: description, sources: [])
    ]))
    return store.acronyms[0]
}

private struct Fields: Encodable {
    let acronym, expansion: String
    let description: String?
    let sources: [String]
}

/// Removes colours and link targets, leaving what is visible on screen.
private func visible(_ text: String) -> String {
    text.replacing(#/\u{1B}\[[0-9;]*m/#, with: "")
        .replacing(#/\u{1B}\]8;;[^\u{1B}]*\u{1B}\\/#, with: "")
}

private let full = RenderOptions(width: 40, color: true, hyperlinks: true)
private let noColor = RenderOptions(width: 40)

@Suite struct WrapTests {
    @Test func breaksAtSpaces() {
        #expect(TerminalRenderer.wrap("aa bb cc", width: 5) == ["aa bb", "cc"])
    }

    @Test func keepsLongWordsWhole() {
        #expect(TerminalRenderer.wrap("a abcdefgh b", width: 4) == ["a", "abcdefgh", "b"])
    }
}

@Suite struct TerminalRendererTests {
    @Test func singleMeaning() throws {
        let match = try entry("AB", "Alpha Beta", "First line that is long enough to wrap.\n  - A bullet that is also long enough to wrap")
        #expect(visible(TerminalRenderer(options: full).matches([match])) == """
            AB  Alpha Beta

              First line that is long enough to
              wrap.
                • A bullet that is also long enough
                  to wrap

              Search Google ↗
            """)
    }

    @Test func wrapsLongNameUnderItself() throws {
        let match = try entry("AB", "Alpha Beta Gamma Delta Epsilon Zeta Eta Theta")
        #expect(visible(TerminalRenderer(options: full).matches([match])).hasPrefix("""
            AB  Alpha Beta Gamma Delta Epsilon Zeta
                Eta Theta
            """))
    }

    @Test func severalMeanings() throws {
        let matches = try [
            entry("AB", "Alpha Beta", "Described."),
            entry("AB", "Able Baker Co"),
            entry("Ab", "Abacus"),
            entry("AB", "A name too long to share its line"),
        ]
        #expect(visible(TerminalRenderer(options: full).matches(matches)) == """
            AB / Ab  4 meanings

              1  Alpha Beta      Search ↗
                 Described.

              2  Able Baker Co   Search ↗
              3  Abacus          Search ↗

              4  A name too long to share its line
                 Search ↗
            """)
    }

    @Test func showsURLWithoutHyperlinksOrColor() throws {
        let one = try entry("AB", "Alpha")
        let two = try entry("AB", "Beta")
        let renderer = TerminalRenderer(options: noColor)
        #expect(renderer.matches([one]) == "AB  Alpha\n\n  \(one.googleURL)")
        #expect(renderer.matches([one, two]) == """
            AB  2 meanings

              1  Alpha
                 \(one.googleURL)

              2  Beta
                 \(two.googleURL)
            """)
    }

    @Test func linksToGoogle() throws {
        let match = try entry("AB", "Alpha")
        #expect(TerminalRenderer(options: full).matches([match]).contains("\u{1B}]8;;\(match.googleURL)\u{1B}\\"))
    }

    @Test func notFound() {
        let text = TerminalRenderer(options: full).notFound("SOX", suggestions: ["SOXA", "SOXB"], url: "u")
        #expect(visible(text) == """
            No acronym found for "SOX"
              Did you mean: SOXA, SOXB?
              Search Google ↗
            """)
    }
}

@Suite struct PlainRendererTests {
    @Test func matches() throws {
        let one = try entry("AB", "Alpha", "Text\n  - item")
        let two = try entry("AB", "Beta")
        #expect(PlainRenderer.matches([one, two]) == "Alpha — Text\n  - item\n\(one.googleURL)\n\nBeta\n\(two.googleURL)")
    }

    @Test func notFound() {
        #expect(PlainRenderer.notFound("X", suggestions: ["XA"], url: "u") == "No acronym found for \"X\".\nDid you mean: XA?\nu")
    }
}

@Suite struct TerminalTests {
    @Test(arguments: [(0, 80), (20, 40), (60, 60), (200, 80)])
    func limitsWidth(columns: Int, expected: Int) {
        #expect(Terminal.options(columns: columns, environment: [:]).width == expected)
    }

    @Test(arguments: [
        (["TERM_PROGRAM": "iTerm.app"], true, true),
        (["TERM": "xterm-kitty"], true, true),
        (["VTE_VERSION": "7600"], true, true),
        (["VTE_VERSION": "4000"], true, false),
        (["TERM_PROGRAM": "Apple_Terminal"], true, false),
        (["TERM_PROGRAM": "iTerm.app", "TMUX": "/tmp/x"], true, false),
        (["TERM_PROGRAM": "iTerm.app", "NO_COLOR": "1"], false, false),
        (["TERM_PROGRAM": "iTerm.app", "NO_COLOR": ""], true, true),
        (["TERM": "dumb"], false, false),
    ])
    func detectsFeatures(environment: [String: String], color: Bool, hyperlinks: Bool) {
        let options = Terminal.options(columns: 80, environment: environment)
        #expect(options.color == color)
        #expect(options.hyperlinks == hyperlinks)
    }
}
