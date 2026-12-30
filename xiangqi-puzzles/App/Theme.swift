import SwiftUI

/// The player's choice of light or dark, or whatever the iPhone is using.
enum Appearance: String, CaseIterable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: "Same as iPhone"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum Theme {
    static let red = Color(red: 0.72, green: 0.15, blue: 0.13)
    /// Red for text on the app's own background, light enough to read in Dark Mode.
    static let textRed = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.45, blue: 0.41, alpha: 1)
            : UIColor(red: 0.72, green: 0.15, blue: 0.13, alpha: 1)
    })
    static let ink = Color(red: 0.13, green: 0.12, blue: 0.11)
    static let board = Color(red: 0.93, green: 0.80, blue: 0.58)
    static let boardLine = Color(red: 0.42, green: 0.27, blue: 0.13)
    static let piece = Color(red: 0.99, green: 0.95, blue: 0.86)
    static let hint = Color(red: 0.13, green: 0.45, blue: 0.80)
}
