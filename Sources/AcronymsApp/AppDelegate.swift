import AcronymCore
import AppKit
import CoreSpotlight
import SwiftUI

@main
enum Main {
    @MainActor static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}

/// The app starts in one of three ways: opened normally, which shows the window; with `--sync`
/// from the CLI, which updates Spotlight and quits; or by choosing a result in Spotlight.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var model: AcronymsModel?
    private var didOpenResult = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--sync") {
            syncAndQuit()
        } else if notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool ?? true {
            if !didOpenResult { showWindow() }
        } else {
            // A Spotlight result should follow. If it doesn't, don't keep running out of sight.
            Task {
                try? await Task.sleep(for: .seconds(2))
                if !didOpenResult { showWindow() }
            }
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model?.reload()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func application(
        _ application: NSApplication, continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any NSUserActivityRestoring]) -> Void
    ) -> Bool {
        guard userActivity.activityType == CSSearchableItemActionType else { return false }
        didOpenResult = true
        let identifier = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String
        let result = identifier.flatMap { try? SpotlightIndex.entry(forItem: $0) }
        // The user's own acronyms may be confidential, so they never go to Google from here.
        guard let result, !result.isUsers, let url = URL(string: result.acronym.googleURL) else {
            showWindow()
            if let result { model?.show(result.acronym.id) }
            return true
        }
        NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in
            Task { @MainActor in
                if self.window == nil { NSApp.terminate(nil) }
            }
        }
        return true
    }

    private func syncAndQuit() {
        Task {
            var status: Int32 = 0
            do {
                let changed = try await SpotlightIndex.sync()
                print(changed ? "Spotlight updated" : "Spotlight was up to date")
            } catch {
                FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
                status = 1
            }
            // The user may have opened the app in the meantime.
            if window == nil { exit(status) }
        }
    }

    // MARK: - Window

    private func showWindow() {
        if window == nil {
            do {
                let model = try AcronymsModel()
                let window = NSWindow(contentViewController: NSHostingController(rootView: AcronymListView(model: model)))
                window.title = "Acronyms"
                window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
                window.setContentSize(NSSize(width: 640, height: 460))
                window.isReleasedWhenClosed = false
                window.isRestorable = false
                window.center()
                window.setFrameAutosaveName("Main")
                self.model = model
                self.window = window
            } catch {
                NSAlert(error: error).runModal()
                NSApp.terminate(nil)
                return
            }
            NSApp.setActivationPolicy(.regular)
            NSApp.mainMenu = makeMenu()
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func addAcronym() {
        model?.editing = .new
    }

    @objc private func importAcronyms() {
        model?.isImporting = true
    }

    private func makeMenu() -> NSMenu {
        func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
            let menu = NSMenu(title: title)
            menu.items = items
            let item = NSMenuItem()
            item.submenu = menu
            return item
        }
        func item(_ title: String, _ action: Selector, _ key: String = "") -> NSMenuItem {
            NSMenuItem(title: title, action: action, keyEquivalent: key)
        }

        let menu = NSMenu()
        menu.items = [
            submenu("Acronyms", [
                item("About Acronyms", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
                .separator(),
                item("Hide Acronyms", #selector(NSApplication.hide(_:)), "h"),
                item("Quit Acronyms", #selector(NSApplication.terminate(_:)), "q"),
            ]),
            submenu("File", [
                item("Add Acronym…", #selector(addAcronym), "n"),
                item("Import…", #selector(importAcronyms), "o"),
                .separator(),
                item("Close", #selector(NSWindow.performClose(_:)), "w"),
            ]),
            // Without these, the keyboard shortcuts don't work in text fields.
            submenu("Edit", [
                item("Undo", Selector(("undo:")), "z"),
                item("Redo", Selector(("redo:")), "Z"),
                .separator(),
                item("Cut", #selector(NSText.cut(_:)), "x"),
                item("Copy", #selector(NSText.copy(_:)), "c"),
                item("Paste", #selector(NSText.paste(_:)), "v"),
                item("Select All", #selector(NSText.selectAll(_:)), "a"),
            ]),
        ]
        return menu
    }
}
