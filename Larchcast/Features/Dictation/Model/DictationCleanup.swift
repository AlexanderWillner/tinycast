import Foundation

enum DictationCleanup: String, CaseIterable, Identifiable, Sendable {
    case off
    case light
    case medium

    var id: Self { self }

    var title: String {
        switch self {
        case .off: String(localized: "Off")
        case .light: String(localized: "Light cleanup")
        case .medium: String(localized: "Medium cleanup")
        }
    }
}
