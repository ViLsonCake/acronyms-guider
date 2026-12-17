import AcronymCore
import Foundation

let version = "0.2.0"
let usage = """
    Usage: acr <acronym>

    Prints every known meaning of an acronym. Built-in ones get a Google search link.
    Case and punctuation don't matter: 'acr cicd' also finds CI/CD.

      acr SLA
      acr PCI DSS
      acr 'R&D'      quote & and ; for the shell, or leave them out: acr rd

    Your own acronyms:
      --add <acronym> "<full name>" ["<description>"]
      --import <file.json>
      --list
      --remove <acronym> ["<full name>"]

    Options:
      -h, --help     Show this help
      --version      Show the version
    """

func printError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

let arguments = Array(CommandLine.arguments.dropFirst())
let builtIn = try AcronymStore.embedded()
let user = UserAcronyms(builtIn: builtIn)

switch arguments.first {
case "-h", "--help":
    print(usage)
    exit(0)
case "--version":
    print(version)
    exit(0)
case let name? where Commands.names.contains(name):
    do {
        print(try Commands(user: user).run(name, Array(arguments.dropFirst())))
        if name != "--list" { SpotlightSync.request() }
        exit(0)
    } catch let error as Commands.UsageError {
        printError(error.message)
        exit(2)
    } catch {
        printError(error.localizedDescription)
        exit(1)
    }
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

var userEntries: [Acronym] = []
do {
    userEntries = try user.load()
} catch {
    printError("Warning: \(error.localizedDescription)\n")
}
let store = builtIn.combined(user: userEntries)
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

let userIDs = Set(userEntries.map(\.id))
if let options = Terminal.options(for: 1) {
    print(TerminalRenderer(options: options, userIDs: userIDs).matches(matches))
} else {
    print(PlainRenderer.matches(matches, userIDs: userIDs))
}
