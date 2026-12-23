import Foundation

/// Beta and stable share one app identity and data; a build setting chooses the release stream.
enum ReleaseChannel: Sendable {
    case stable
    case beta
    /// A local build. It has no release stream, and never updates itself.
    case development

    init(bundleID: String?, releaseChannel: String? = nil) {
        guard bundleID == "app.larchcast" else {
            self = .development
            return
        }
        switch releaseChannel {
        // Released 0.1.0 predates the Info.plist key and is the stable channel.
        case nil, "stable": self = .stable
        case "beta": self = .beta
        default: self = .development
        }
    }

    var updatesItself: Bool { self != .development }

    /// Beta ships as a GitHub prerelease and stable does not; neither ever sees the other's.
    func accepts(prerelease: Bool) -> Bool {
        switch self {
        case .stable: return !prerelease
        case .beta: return prerelease
        case .development: return false
        }
    }
}
