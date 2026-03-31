import SwiftUI

enum AppTheme: String, CaseIterable {
    case light
    case dark
    
    var colorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark: return .dark
        }
    }
}

class ThemeManager: ObservableObject {
    @AppStorage("selectedTheme") private var storedTheme: String = AppTheme.dark.rawValue
    @AppStorage("lineSpacing") private var storedLineSpacing: Double = 8.0
    @AppStorage("fontSize") private var storedFontSize: Double = 16.0
    @AppStorage("enableLigatures") private var storedLigatures: Bool = true
    @AppStorage("smartBullets") private var storedSmartBullets: Bool = true
    @AppStorage("smartCheckboxes") private var storedSmartCheckboxes: Bool = true
    @AppStorage("showScrollbar") private var storedShowScrollbar: Bool = true
    @AppStorage("isFloating") private var storedIsFloating: Bool = false
    @AppStorage("showStatusBar") private var storedShowStatusBar: Bool = true
    
    @Published var currentTheme: AppTheme = .dark {
        didSet {
            storedTheme = currentTheme.rawValue
        }
    }
    
    @Published var lineSpacing: CGFloat = 8.0 {
        didSet {
            storedLineSpacing = Double(lineSpacing)
        }
    }
    
    @Published var fontSize: CGFloat = 16.0 {
        didSet {
            storedFontSize = Double(fontSize)
        }
    }
    
    @Published var enableLigatures: Bool = true {
        didSet {
            storedLigatures = enableLigatures
        }
    }
    
    @Published var smartBullets: Bool = true {
        didSet {
            storedSmartBullets = smartBullets
        }
    }
    
    @Published var smartCheckboxes: Bool = true {
        didSet {
            storedSmartCheckboxes = smartCheckboxes
        }
    }
    
    @Published var showScrollbar: Bool = true {
        didSet {
            storedShowScrollbar = showScrollbar
        }
    }
    
    @Published var isFloating: Bool = false {
        didSet {
            storedIsFloating = isFloating
        }
    }
    
    @Published var showStatusBar: Bool = true {
        didSet {
            storedShowStatusBar = showStatusBar
        }
    }
    
    init() {
        currentTheme = AppTheme(rawValue: storedTheme) ?? .dark
        lineSpacing = CGFloat(storedLineSpacing)
        fontSize = CGFloat(storedFontSize)
        enableLigatures = storedLigatures
        smartBullets = storedSmartBullets
        smartCheckboxes = storedSmartCheckboxes
        showScrollbar = storedShowScrollbar
        isFloating = storedIsFloating
        showStatusBar = storedShowStatusBar
    }
    
    func toggle() {
        currentTheme = currentTheme == .dark ? .light : .dark
    }
    
    // MARK: - Line Spacing
    
    func increaseLineSpacing() {
        lineSpacing = min(lineSpacing + 2, 24)
    }
    
    func decreaseLineSpacing() {
        lineSpacing = max(lineSpacing - 2, 0)
    }
    
    func resetLineSpacing() {
        lineSpacing = 8.0
    }
    
    // MARK: - Font Size
    
    func increaseFontSize() {
        fontSize = min(fontSize + 2, 48)
    }
    
    func decreaseFontSize() {
        fontSize = max(fontSize - 2, 10)
    }
    
    func resetFontSize() {
        fontSize = 16.0
    }
    
    // MARK: - Theme Colors
    
    // Dark theme: Adobe RGB(48, 49, 52) = #303134
    // Light theme: Adobe RGB(237, 238, 240) = #EDEEF0
    private let darkUnified = "303134"
    private let lightUnified = "EDEEF0"
    
    var backgroundColor: Color {
        currentTheme == .dark ? Color(hex: darkUnified) : Color(hex: lightUnified)
    }
    
    var textColor: Color {
        currentTheme == .dark ? Color(hex: "E0E0E0") : Color(hex: "2D2D2D")
    }
    
    var secondaryTextColor: Color {
        currentTheme == .dark ? Color(hex: "888888") : Color(hex: "555555")
    }
    
    var titleBarColor: Color {
        currentTheme == .dark ? Color(hex: darkUnified) : Color(hex: lightUnified)
    }
    
    var statusBarColor: Color {
        currentTheme == .dark ? Color(hex: darkUnified) : Color(hex: lightUnified)
    }
    
    var cursorColor: Color {
        Color(hex: "FF6634") // Vibrant orange
    }
    
    var accentColor: Color {
        Color(hex: "FF6B6B")
    }
    
    var tempIndicatorColor: Color {
        currentTheme == .dark ? Color(hex: "666666") : Color(hex: "999999")
    }
}

// MARK: - Color Extension for Hex Support

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
