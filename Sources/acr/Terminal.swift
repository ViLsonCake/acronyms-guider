import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

struct RenderOptions: Equatable {
    var width = 80
    var color = false
    var hyperlinks = false
}

enum Terminal {
    /// How to draw on this stream, or nil when it isn't a terminal and the output should be plain.
    static func options(
        for fileDescriptor: Int32,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> RenderOptions? {
        guard let columns = columns(of: fileDescriptor) else { return nil }
        return options(columns: columns, environment: environment)
    }

    static func options(columns: Int, environment: [String: String]) -> RenderOptions {
        let color = environment["NO_COLOR", default: ""].isEmpty && environment["TERM"] != "dumb"
        return RenderOptions(
            width: columns > 0 ? min(max(columns, 40), 80) : 80,
            color: color,
            hyperlinks: color && supportsHyperlinks(environment))
    }

    /// There is no way to ask a terminal about OSC 8 links, so this lists the ones known to have them.
    private static func supportsHyperlinks(_ environment: [String: String]) -> Bool {
        let term = environment["TERM", default: ""]
        // Multiplexers inherit the variables of the terminal around them.
        if environment["TMUX"] != nil || term.hasPrefix("screen") || term.hasPrefix("tmux") {
            return false
        }
        if ["iTerm.app", "WezTerm", "ghostty", "vscode"].contains(environment["TERM_PROGRAM"]) {
            return true
        }
        return ["xterm-kitty", "xterm-ghostty"].contains(term)
            || environment["WT_SESSION"] != nil
            || Int(environment["VTE_VERSION", default: ""]).map { $0 >= 5000 } ?? false
    }

    /// nil when not a terminal, 0 when the width is unknown.
    private static func columns(of fileDescriptor: Int32) -> Int? {
        #if os(Windows)
        return nil
        #else
        guard isatty(fileDescriptor) == 1 else { return nil }
        var size = winsize()
        guard ioctl(fileDescriptor, UInt(TIOCGWINSZ), &size) == 0 else { return 0 }
        return Int(size.ws_col)
        #endif
    }
}
