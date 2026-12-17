import AcronymCore

// The user's own acronyms may be confidential, so they get no Google link in either renderer.

/// Output for pipes and files: no layout, colours or wrapping.
enum PlainRenderer {
    static func matches(_ matches: [Acronym], userIDs: Set<String> = []) -> String {
        matches.map { match in
            let title = match.description.map { "\(match.expansion) — \($0)" } ?? match.expansion
            return userIDs.contains(match.id) ? title : "\(title)\n\(match.googleURL)"
        }.joined(separator: "\n\n")
    }

    static func notFound(_ query: String, suggestions: [String], url: String) -> String {
        var lines = ["No acronym found for \"\(query)\"."]
        if !suggestions.isEmpty {
            lines.append("Did you mean: \(suggestions.joined(separator: ", "))?")
        }
        return (lines + [url]).joined(separator: "\n")
    }
}

/// Output for people reading it in a terminal.
struct TerminalRenderer {
    enum Style: String {
        case acronym = "1;36"
        case name = "1"
        case dim = "2"
        case warning = "33"
    }

    let options: RenderOptions
    var userIDs: Set<String> = []

    func matches(_ matches: [Acronym]) -> String {
        let lines = matches.count == 1 ? single(matches[0]) : list(matches)
        return lines.joined(separator: "\n")
    }

    func notFound(_ query: String, suggestions: [String], url: String) -> String {
        var lines = [styled("No acronym found for \"\(query)\"", .warning)]
        if !suggestions.isEmpty {
            lines.append("  Did you mean: \(suggestions.joined(separator: ", "))?")
        }
        lines.append("  " + link("Search Google ↗", to: url))
        return lines.joined(separator: "\n")
    }

    // MARK: - Layouts

    private func single(_ match: Acronym) -> [String] {
        let indent = match.acronym.count + 2
        var lines = Self.wrap(match.expansion, width: options.width - indent)
            .map { spaces(indent) + styled($0, .name) }
        lines[0] = styled(match.acronym, .acronym) + "  " + lines[0].dropFirst(indent)
        if let description = match.description {
            lines += [""] + body(description, indent: 2)
        }
        if !userIDs.contains(match.id) {
            lines += ["", "  " + link("Search Google ↗", to: match.googleURL)]
        }
        return lines
    }

    private func list(_ matches: [Acronym]) -> [String] {
        // Spelling can differ between meanings, such as SAFe and SAFE.
        var spellings: [String] = []
        for match in matches where !spellings.contains(match.acronym) {
            spellings.append(match.acronym)
        }

        let label = "Search ↗"
        let numberWidth = String(matches.count).count
        let indent = 2 + numberWidth + 2
        // Room for a name with its link on the same line. Without clickable links the URL goes below.
        let room = options.hyperlinks ? options.width - indent - 3 - label.count : 0
        let column = matches.map(\.expansion.count).filter { $0 <= room }.max() ?? 0

        var lines = [
            styled(spellings.joined(separator: " / "), .acronym) + "  "
                + styled("\(matches.count) meanings", .dim)
        ]
        var previousWasTall = true
        for (index, match) in matches.enumerated() {
            let name = match.expansion
            var block = Self.wrap(name, width: options.width - indent)
                .map { spaces(indent) + styled($0, .name) }
            let number = String(index + 1)
            block[0] =
                spaces(2 + numberWidth - number.count) + styled(number, .dim) + "  "
                + block[0].dropFirst(indent)

            let hasLink = !userIDs.contains(match.id)
            let isInline = name.count <= room
            if hasLink && isInline {
                block[0] += spaces(column - name.count + 3) + link(label, to: match.googleURL)
            }
            if let description = match.description {
                block += body(description, indent: indent)
            }
            if hasLink && !isInline {
                block.append(spaces(indent) + link(label, to: match.googleURL))
            }

            let isTall = block.count > 1
            if previousWasTall || isTall { lines.append("") }
            lines += block
            previousWasTall = isTall
        }
        return lines
    }

    /// Wraps a description, turning its "  - " lines into bullets.
    private func body(_ description: String, indent: Int) -> [String] {
        description.split(separator: "\n").flatMap { line -> [String] in
            let isBullet = line.hasPrefix("  - ")
            let first = spaces(indent) + (isBullet ? "  • " : "")
            let rest = spaces(first.count)
            let text = isBullet ? line.dropFirst(4) : line
            return Self.wrap(String(text), width: options.width - first.count)
                .enumerated()
                .map { ($0.offset == 0 ? first : rest) + $0.element }
        }
    }

    // MARK: - Text

    /// Breaks text at spaces. A word longer than the width gets its own line. Never returns an empty array.
    static func wrap(_ text: String, width: Int) -> [String] {
        var lines: [String] = []
        var current = ""
        for word in text.split(separator: " ") {
            if current.isEmpty {
                current = String(word)
            } else if current.count + 1 + word.count <= width {
                current += " " + word
            } else {
                lines.append(current)
                current = String(word)
            }
        }
        return lines + [current]
    }

    private func spaces(_ count: Int) -> String {
        String(repeating: " ", count: count)
    }

    private func styled(_ text: String, _ style: Style) -> String {
        options.color ? "\u{1B}[\(style.rawValue)m\(text)\u{1B}[0m" : text
    }

    private func link(_ label: String, to url: String) -> String {
        guard options.hyperlinks else { return styled(url, .dim) }
        return "\u{1B}]8;;\(url)\u{1B}\\\(styled(label, .dim))\u{1B}]8;;\u{1B}\\"
    }
}
