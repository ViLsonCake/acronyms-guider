import AcronymCore
import Foundation

let version = "0.1.0"
let usage = """
    Usage: acr <acronym>

    Prints every known meaning of an acronym, with a Google search link.
    Case and punctuation don't matter: 'acr cicd' also finds CI/CD.

      acr SLA
      acr PCI DSS
      acr 'R&D'      quote & and ; for the shell, or leave them out: acr rd

    Options:
      -h, --help     Show this help
      --version      Show the version
    """

func printError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

let arguments = Array(CommandLine.arguments.dropFirst())

switch arguments.first {
case "-h", "--help":
    print(usage)
    exit(0)
case "--version":
    print(version)
    exit(0)
case let option? where option.hasPrefix("-"):
    printError("Unknown option: \(option)\n\n\(usage)")
    exit(2)
default:
    break
}

let query = arguments.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
guard !query.isEmpty else {
    printError(usage)
    exit(2)
}

let store = try AcronymStore.embedded()
let matches = store.lookup(query)

guard !matches.isEmpty else {
    let suggestions = store.suggestions(for: query)
    let url = Acronym.googleURL(for: "\(query) IT acronym")
    if let options = Terminal.options(for: 2) {
        printError(TerminalRenderer(options: options).notFound(query, suggestions: suggestions, url: url))
    } else {
        printError(PlainRenderer.notFound(query, suggestions: suggestions, url: url))
    }
    exit(1)
}

if let options = Terminal.options(for: 1) {
    print(TerminalRenderer(options: options).matches(matches))
} else {
    print(PlainRenderer.matches(matches))
}
