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
    printError("No acronym found for \"\(query)\".")
    let suggestions = store.suggestions(for: query)
    if !suggestions.isEmpty {
        printError("Did you mean: \(suggestions.joined(separator: ", "))?")
    }
    printError(Acronym.googleURL(for: "\(query) acronym"))
    exit(1)
}

let blocks = matches.map { match in
    let title = match.description.map { "\(match.expansion) — \($0)" } ?? match.expansion
    return "\(title)\n\(match.googleURL)"
}
print(blocks.joined(separator: "\n\n"))
