import AcronymCore
import Testing

@testable import acr

private func entry(_ acronym: String, _ expansion: String, _ description: String? = nil) -> Acronym {
    Acronym(acronym: acronym, expansion: expansion, description: description)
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
    @Test func singleMeaning() {
        let match = entry("AB", "Alpha Beta", "First line that is long enough to wrap.\n  - A bullet that is also long enough to wrap")
        #expect(visible(TerminalRenderer(options: full).matches([match])) == """
            AB  Alpha Beta

              First line that is long enough to
              wrap.
                • A bullet that is also long enough
                  to wrap

              Search Google ↗
            """)
    }

    @Test func wrapsLongNameUnderItself() {
        let match = entry("AB", "Alpha Beta Gamma Delta Epsilon Zeta Eta Theta")
        #expect(visible(TerminalRenderer(options: full).matches([match])).hasPrefix("""
            AB  Alpha Beta Gamma Delta Epsilon Zeta
                Eta Theta
            """))
    }

    @Test func severalMeanings() {
        let matches = [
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

    @Test func showsURLWithoutHyperlinksOrColor() {
        let one = entry("AB", "Alpha")
        let two = entry("AB", "Beta")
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

    @Test func linksToGoogle() {
        let match = entry("AB", "Alpha")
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
    @Test func matches() {
        let one = entry("AB", "Alpha", "Text\n  - item")
        let two = entry("AB", "Beta")
        #expect(PlainRenderer.matches([one, two]) == "Alpha — Text\n  - item\n\(one.googleURL)\n\nBeta\n\(two.googleURL)")
    }

    @Test func notFound() {
        #expect(PlainRenderer.notFound("X", suggestions: ["XA"], url: "u") == "No acronym found for \"X\".\nDid you mean: XA?\nu")
    }
}

@Suite struct PrivateAcronymTests {
    let own = entry("AB", "Alpha", "Text")
    let builtIn = entry("AB", "Beta")

    @Test func plainHasNoLink() {
        #expect(PlainRenderer.matches([own, builtIn], userIDs: [own.id]) == "Alpha — Text\n\nBeta\n\(builtIn.googleURL)")
    }

    @Test(arguments: [full, noColor])
    func singleHasNoLink(options: RenderOptions) {
        let text = TerminalRenderer(options: options, userIDs: [own.id]).matches([own])
        #expect(visible(text) == "AB  Alpha\n\n  Text")
        #expect(!text.contains("google"))
    }

    @Test(arguments: [full, noColor])
    func listLinksOnlyBuiltIn(options: RenderOptions) {
        let text = TerminalRenderer(options: options, userIDs: [own.id]).matches([own, builtIn])
        #expect(!text.contains(own.googleURL))
        #expect(text.contains(builtIn.googleURL))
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
