import AcronymCore
import Foundation

/// The user's acronyms as shown in the window, kept in step with the file and with Spotlight.
@MainActor
final class AcronymsModel: ObservableObject {
    struct Message: Identifiable {
        let id = UUID()
        let title: String
        let text: String
    }

    enum Editing: Identifiable {
        case new
        case existing(Acronym)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let entry): entry.id
            }
        }
    }

    @Published private(set) var entries: [Acronym] = []
    @Published var selection: Set<String> = []
    @Published var search = ""
    @Published var editing: Editing?
    @Published var isImporting = false
    @Published var message: Message?

    private let user: UserAcronyms
    private var folderWatcher: (any DispatchSourceFileSystemObject)?
    private var lastLoadError: String?

    init() throws {
        user = UserAcronyms(builtIn: try AcronymStore.embedded())
        reload()
        watchFolder()
    }

    var visibleEntries: [Acronym] {
        let text = search.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return entries }
        return entries.filter {
            $0.acronym.localizedStandardContains(text) || $0.expansion.localizedStandardContains(text)
                || $0.description?.localizedStandardContains(text) == true
        }
    }

    /// Reads the file again. Also runs when the CLI changes it.
    func reload() {
        do {
            let loaded = try user.load()
            lastLoadError = nil
            if loaded != entries { entries = loaded }
            selection.formIntersection(loaded.map(\.id))
            Task {
                do {
                    try await SpotlightIndex.sync()
                } catch {
                    message = Message(title: "Spotlight wasn't updated", text: error.localizedDescription)
                }
            }
        } catch {
            // Reloading happens often: report the same problem only once.
            guard lastLoadError != error.localizedDescription else { return }
            lastLoadError = error.localizedDescription
            message = Message(title: "Can't load your acronyms", text: error.localizedDescription)
        }
    }

    func show(_ id: String) {
        search = ""
        selection = [id]
    }

    /// Saves the form. Throws a message to show in it.
    func save(_ entry: Acronym, replacing old: Acronym?) throws {
        if let old {
            try user.replace(id: old.id, with: entry)
        } else if try user.add(entry) == .unchanged {
            throw UserAcronyms.Failure(message: "This acronym is already there, with the same full name.")
        }
        reload()
        show(entry.id)
    }

    func delete(_ ids: Set<String>) {
        do {
            try user.remove(ids: ids)
        } catch {
            message = Message(title: "Can't delete", text: error.localizedDescription)
        }
        reload()
    }

    func importFile(_ result: Result<URL, any Error>) {
        do {
            let summary = try user.importJSON(Data(contentsOf: result.get()))
            message = Message(
                title: "Import finished",
                text: "\(summary.added) added, \(summary.updated) updated, \(summary.unchanged) unchanged")
        } catch {
            message = Message(title: "Nothing was imported", text: error.localizedDescription)
        }
        reload()
    }

    /// Watches the folder, because saving replaces the file itself.
    private func watchFolder() {
        let folder = user.fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let watcher = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: .write, queue: .main)
        watcher.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.reload() }
        }
        watcher.setCancelHandler { close(descriptor) }
        watcher.resume()
        folderWatcher = watcher
    }
}
