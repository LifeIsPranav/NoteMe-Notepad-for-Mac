import SwiftUI

extension Notification.Name {
    static let newTab = Notification.Name("newTab")
    static let nextTab = Notification.Name("nextTab")
    static let closeTab = Notification.Name("closeTab")
    static let closeWindow = Notification.Name("closeWindow")
    static let saveNote = Notification.Name("saveNote")
    static let saveNoteAs = Notification.Name("saveNoteAs")
    static let openNote = Notification.Name("openNote")
    static let toggleSidebar = Notification.Name("toggleSidebar")
    static let toggleBullet = Notification.Name("toggleBullet")
    static let toggleCheckbox = Notification.Name("toggleCheckbox")
    static let toggleNumberedList = Notification.Name("toggleNumberedList")
    static let moveLineUp = Notification.Name("moveLineUp")
    static let moveLineDown = Notification.Name("moveLineDown")
    static let copyLineUp = Notification.Name("copyLineUp")
    static let copyLineDown = Notification.Name("copyLineDown")
    static let toggleFloat = Notification.Name("toggleFloat")
    static let toggleTheme = Notification.Name("toggleTheme")
    static let showShortcuts = Notification.Name("showShortcuts")
}

@main
struct NoteMeApp: App {
    @StateObject private var themeManager = ThemeManager()
    @StateObject private var notesLibrary = NotesLibrary()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(themeManager)
                .environmentObject(notesLibrary)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 800, height: 600)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open...") {
                    NotificationCenter.default.post(name: .openNote, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command])
                
                Divider()
                
                Button("Save") {
                    NotificationCenter.default.post(name: .saveNote, object: nil)
                }
                .keyboardShortcut("s", modifiers: [.command])
                
                Button("Save As...") {
                    NotificationCenter.default.post(name: .saveNoteAs, object: nil)
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                
                Divider()
                
                Button("New Tab") {
                    NotificationCenter.default.post(name: .newTab, object: nil)
                }
                .keyboardShortcut("t", modifiers: [.command])
                
                Button("Next Tab") {
                    NotificationCenter.default.post(name: .nextTab, object: nil)
                }
                .keyboardShortcut(.tab, modifiers: [.control])
                
                Button("Close Tab") {
                    NotificationCenter.default.post(name: .closeTab, object: nil)
                }
                .keyboardShortcut("w", modifiers: [.command])
            }
            
            CommandGroup(after: .sidebar) {
                Button("Toggle Sidebar") {
                    NotificationCenter.default.post(name: .toggleSidebar, object: nil)
                }
                .keyboardShortcut("b", modifiers: [.command])
                
                Divider()
                
                Button("Toggle Theme") {
                    NotificationCenter.default.post(name: .toggleTheme, object: nil)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                
                Divider()
                
                Button("Float on Top") {
                    NotificationCenter.default.post(name: .toggleFloat, object: nil)
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
            
            // Remove "Show Tab Bar" and "Show All Tabs" from View menu
            CommandGroup(replacing: .toolbar) { }
            
            CommandMenu("Settings") {
                Toggle("Smart Text Replacements", isOn: $themeManager.enableLigatures)
                Toggle("Smart Bullets", isOn: $themeManager.smartBullets)
                Toggle("Interactive Checkboxes", isOn: $themeManager.smartCheckboxes)
                
                Divider()
                
                Toggle("Show Scrollbar", isOn: $themeManager.showScrollbar)
                Toggle("Show Status Bar", isOn: $themeManager.showStatusBar)
                
                Divider()
                
                Button("Change Notes Directory...") {
                    notesLibrary.changeDefaultDirectory()
                }
            }
            
            // Format menu for text size and line spacing
            CommandMenu("Format") {
                // Bullet/list section
                Button("Toggle Bullet Point") {
                    NotificationCenter.default.post(name: .toggleBullet, object: nil)
                }
                .keyboardShortcut("8", modifiers: [.command, .shift])
                
                Button("Toggle Checkbox") {
                    NotificationCenter.default.post(name: .toggleCheckbox, object: nil)
                }
                
                Button("Toggle Numbered List") {
                    NotificationCenter.default.post(name: .toggleNumberedList, object: nil)
                }
                .keyboardShortcut("7", modifiers: [.command, .shift])
                
                Divider()
                
                // Line manipulation section
                Button("Move Line Up") {
                    NotificationCenter.default.post(name: .moveLineUp, object: nil)
                }
                .keyboardShortcut(.upArrow, modifiers: [.option])
                
                Button("Move Line Down") {
                    NotificationCenter.default.post(name: .moveLineDown, object: nil)
                }
                .keyboardShortcut(.downArrow, modifiers: [.option])
                
                Button("Copy Line Up") {
                    NotificationCenter.default.post(name: .copyLineUp, object: nil)
                }
                .keyboardShortcut(.upArrow, modifiers: [.option, .shift])
                
                Button("Copy Line Down") {
                    NotificationCenter.default.post(name: .copyLineDown, object: nil)
                }
                .keyboardShortcut(.downArrow, modifiers: [.option, .shift])
                
                Divider()
                
                // Text Size section
                Button("Increase Text Size") {
                    themeManager.increaseFontSize()
                }
                .keyboardShortcut("+", modifiers: [.command])
                
                Button("Decrease Text Size") {
                    themeManager.decreaseFontSize()
                }
                .keyboardShortcut("-", modifiers: [.command])
                
                Button("Reset Text Size") {
                    themeManager.resetFontSize()
                }
                .keyboardShortcut("0", modifiers: [.command])
                
                Divider()
                
                // Line Spacing section
                Button("Increase Line Spacing") {
                    themeManager.increaseLineSpacing()
                }
                
                Button("Decrease Line Spacing") {
                    themeManager.decreaseLineSpacing()
                }
                
                Button("Reset Line Spacing") {
                    themeManager.resetLineSpacing()
                }
            }
            
            CommandGroup(after: .help) {
                Button("Keyboard Shortcuts") {
                    NotificationCenter.default.post(name: .showShortcuts, object: nil)
                }
                .keyboardShortcut("/", modifiers: [.command])
            }
        }
    }
}
