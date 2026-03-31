import SwiftUI
import Combine
import AppKit

struct TabState: Codable {
    let id: String
    let fileURLPath: String?
    let isTemporary: Bool
}

enum CountMode: String, CaseIterable {
    case words
    case characters
    case lines
    
    var next: CountMode {
        switch self {
        case .words: return .characters
        case .characters: return .lines
        case .lines: return .words
        }
    }
    
    var label: String {
        rawValue
    }
}

enum TimeDisplayMode: String, CaseIterable {
    case elapsed = "time"
    case created = "created"
    case modified = "modified"
    
    var next: TimeDisplayMode {
        switch self {
        case .elapsed: return .created
        case .created: return .modified
        case .modified: return .elapsed
        }
    }
}

class NoteManager: ObservableObject, Identifiable {
    let id: UUID
    
    @Published var noteText: String = "" {
        didSet {
            updateCounts()
            modifiedDate = Date()
            onContentChanged?()
        }
    }
    
    @Published var isTemporary: Bool = true
    @Published var wordCount: Int = 0
    @Published var characterCount: Int = 0
    @Published var lineCount: Int = 0
    @Published var elapsedSeconds: Int = 0
    @Published var countMode: CountMode = .words
    @Published var timeDisplayMode: TimeDisplayMode = .elapsed
    @Published var fileURL: URL?
    @Published var fileName: String = "Untitled"
    @Published var createdDate: Date = Date()
    @Published var modifiedDate: Date = Date()
    
    var onContentChanged: (() -> Void)?
    var onSaved: (() -> Void)?
    
    private var timer: AnyCancellable?
    private var isTimerRunning: Bool = false
    private var typingTimer: AnyCancellable?
    private var autoSaveTimer: AnyCancellable?
    
    init(id: UUID = UUID(), fileURL: URL? = nil, isTemporary: Bool = true) {
        self.id = id
        self.fileURL = fileURL
        self.isTemporary = isTemporary
        
        if let fileURL = fileURL {
            self.fileName = fileURL.deletingPathExtension().lastPathComponent
            loadFromFile(fileURL)
        }
        
        startAutoSaveTimer()
    }
    
    // MARK: - Counts
    
    private func updateCounts() {
        // Word count
        let words = noteText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        wordCount = words.count
        
        // Character count (excluding whitespace)
        characterCount = noteText.filter { !$0.isWhitespace }.count
        
        // Line count
        if noteText.isEmpty {
            lineCount = 0
        } else {
            lineCount = noteText.components(separatedBy: .newlines).count
        }
    }
    
    var currentCount: Int {
        switch countMode {
        case .words: return wordCount
        case .characters: return characterCount
        case .lines: return lineCount
        }
    }
    
    func toggleCountMode() {
        countMode = countMode.next
    }
    
    func toggleTimeDisplayMode() {
        timeDisplayMode = timeDisplayMode.next
    }
    
    // MARK: - Timer (only runs while typing)
    
    func userDidType() {
        // Start or continue the main timer
        if !isTimerRunning && !noteText.isEmpty {
            startTimer()
        }
        
        // Reset the typing inactivity timer
        typingTimer?.cancel()
        typingTimer = Timer.publish(every: 2.0, on: .main, in: .common)
            .autoconnect()
            .first()
            .sink { [weak self] _ in
                self?.pauseTimer()
            }
    }
    
    private func startTimer() {
        guard !isTimerRunning else { return }
        isTimerRunning = true
        timer = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.elapsedSeconds += 1
            }
    }
    
    private func pauseTimer() {
        timer?.cancel()
        timer = nil
        isTimerRunning = false
    }
    
    func stopTimer() {
        pauseTimer()
        typingTimer?.cancel()
        typingTimer = nil
        autoSaveTimer?.cancel()
        autoSaveTimer = nil
    }
    
    func resetTimer() {
        stopTimer()
        elapsedSeconds = 0
    }
    
    // MARK: - Persistence
    
    func saveNote(to url: URL? = nil) {
        let targetURL = url ?? fileURL
        guard let targetURL = targetURL else { return }
        
        do {
            try noteText.write(to: targetURL, atomically: true, encoding: .utf8)
            fileURL = targetURL
            fileName = targetURL.deletingPathExtension().lastPathComponent
            isTemporary = false
        } catch {
            print("Failed to save note: \(error)")
        }
    }
    
    func saveToTemp(_ url: URL) {
        do {
            try noteText.write(to: url, atomically: true, encoding: .utf8)
            onSaved?()
        } catch {
            print("Failed to save temp note: \(error)")
        }
    }
    
    private func startAutoSaveTimer() {
        autoSaveTimer = Timer.publish(every: 30.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.onContentChanged?()
            }
    }
    
    func loadFromFile(_ url: URL) {
        do {
            noteText = try String(contentsOf: url, encoding: .utf8)
            fileURL = url
            fileName = url.deletingPathExtension().lastPathComponent
            
            // Load file dates
            if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) {
                if let created = attributes[.creationDate] as? Date {
                    createdDate = created
                }
                if let modified = attributes[.modificationDate] as? Date {
                    modifiedDate = modified
                }
            }
        } catch {
            noteText = ""
        }
    }
    
    func clearNote() {
        noteText = ""
        resetTimer()
        fileURL = nil
        fileName = "Untitled"
        isTemporary = true
    }
    
    // MARK: - Tab Metadata
    
    var displayTitle: String {
        // For temporary files, always show content preview
        if isTemporary {
            let firstLine = noteText.components(separatedBy: .newlines).first ?? ""
            let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return "Untitled" }
            if trimmed.count > 24 {
                return String(trimmed.prefix(24)) + "..."
            }
            return trimmed
        }
        
        // For saved files, show the file name
        return fileName
    }
}

class TabManager: ObservableObject {
    @Published var tabs: [NoteManager]
    @Published var activeTabID: UUID
    var notesLibrary: NotesLibrary?
    
    init() {
        let firstTab = NoteManager()
        tabs = [firstTab]
        activeTabID = firstTab.id
        setupAutoSave(for: firstTab)
    }
    
    private func setupAutoSave(for note: NoteManager) {
        note.onContentChanged = { [weak self, weak note] in
            guard let self = self, let note = note, let library = self.notesLibrary else { return }
            
            if note.isTemporary {
                // For temporary files, save to temp directory
                let tempURL = library.getTempFileURL(for: note.id)
                note.fileURL = tempURL
                note.saveToTemp(tempURL)
            } else if let fileURL = note.fileURL {
                // For permanent files, auto-save to their location
                note.saveToTemp(fileURL)
            }
        }
        
        note.onSaved = { [weak self] in
            // Reload sidebar after save to show updated preview
            self?.notesLibrary?.loadSavedNotes()
        }
    }
    
    var activeTab: NoteManager? {
        tabs.first(where: { $0.id == activeTabID })
    }
    
    func selectTab(_ id: UUID) {
        guard activeTabID != id else { return }
        // Save current tab before switching
        activeTab?.onContentChanged?()
        activeTab?.stopTimer()
        activeTabID = id
    }
    
    func newTab(fileURL: URL? = nil, isTemporary: Bool = true) {
        activeTab?.stopTimer()
        
        // Check if this file is already open in a tab
        if let fileURL = fileURL {
            if let existingTab = tabs.first(where: { $0.fileURL == fileURL }) {
                // Switch to existing tab instead of creating new one
                activeTabID = existingTab.id
                return
            }
        }
        
        let newID = UUID()
        let newTab = NoteManager(id: newID, fileURL: fileURL, isTemporary: isTemporary)
        setupAutoSave(for: newTab)
        tabs.append(newTab)
        activeTabID = newID
        
        // Save tab states
        saveTabStates()
    }

    func nextTab() {
        guard !tabs.isEmpty else { return }
        guard let index = tabs.firstIndex(where: { $0.id == activeTabID }) else { return }
        let nextIndex = (index + 1) % tabs.count
        selectTab(tabs[nextIndex].id)
    }
    
    func closeTab(_ id: UUID) -> Bool {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return false }
        
        let tab = tabs[index]
        
        // Stop timer for the tab being closed
        tab.stopTimer()
        
        // Delete temp file if it exists
        if tab.isTemporary, let fileURL = tab.fileURL, let library = notesLibrary {
            library.deleteTempFile(at: fileURL)
        }
        
        // Check if this is the last tab
        let isLastTab = tabs.count == 1
        
        // Remove the tab
        tabs.remove(at: index)
        
        // Select a new active tab if needed
        if activeTabID == id && !tabs.isEmpty {
            if index < tabs.count {
                activeTabID = tabs[index].id
            } else {
                activeTabID = tabs[tabs.count - 1].id
            }
        }
        
        // Save tab states after closing
        saveTabStateAfterClose()
        
        // Return whether this was the last tab
        return isLastTab
    }
    
    private func saveTabStateAfterClose() {
        // Save tab states after a short delay to ensure UI updates
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.saveTabStates()
        }
    }
    
    func restoreTempFiles() {
        guard let library = notesLibrary else { return }
        
        // Remove the initial empty tab
        if tabs.count == 1, tabs[0].noteText.isEmpty, tabs[0].isTemporary {
            if let tempURL = tabs[0].fileURL {
                library.deleteTempFile(at: tempURL)
            }
            tabs.removeAll()
        }
        
        // First, restore all tabs from saved state
        if let savedStates = loadTabStates() {
            for state in savedStates {
                let tabID = UUID(uuidString: state.id) ?? UUID()
                if let urlPath = state.fileURLPath {
                    let fileURL = URL(fileURLWithPath: urlPath)
                    if FileManager.default.fileExists(atPath: fileURL.path) {
                        let newTab = NoteManager(id: tabID, fileURL: fileURL, isTemporary: state.isTemporary)
                        setupAutoSave(for: newTab)
                        tabs.append(newTab)
                    }
                }
            }
        }
        
        // Additionally, scan temp directory for any files not in saved states
        let tempDir = library.tempDirectory
        if let tempFiles = try? FileManager.default.contentsOfDirectory(
            at: tempDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) {
            let restoredPaths = Set(tabs.map { $0.fileURL?.path }.compactMap { $0 })
            
            for tempURL in tempFiles where tempURL.pathExtension == "txt" {
                // Only restore temp files that aren't already restored
                if !restoredPaths.contains(tempURL.path) {
                    // Extract UUID from filename if possible
                    let filename = tempURL.deletingPathExtension().lastPathComponent
                    let tabID = UUID(uuidString: filename) ?? UUID()
                    
                    let newTab = NoteManager(id: tabID, fileURL: tempURL, isTemporary: true)
                    setupAutoSave(for: newTab)
                    tabs.append(newTab)
                }
            }
        }
        
        // Create a new tab if there are no tabs
        if tabs.isEmpty {
            let newTab = NoteManager()
            setupAutoSave(for: newTab)
            tabs.append(newTab)
            activeTabID = newTab.id
        } else {
            activeTabID = tabs[0].id
        }
    }
    
    func saveTabStates() {
        let states = tabs.compactMap { tab -> TabState? in
            guard let fileURL = tab.fileURL else { return nil }
            return TabState(
                id: tab.id.uuidString,
                fileURLPath: fileURL.path,
                isTemporary: tab.isTemporary
            )
        }
        
        if let encoded = try? JSONEncoder().encode(states) {
            UserDefaults.standard.set(encoded, forKey: "savedTabStates")
        }
    }
    
    private func loadTabStates() -> [TabState]? {
        guard let data = UserDefaults.standard.data(forKey: "savedTabStates"),
              let states = try? JSONDecoder().decode([TabState].self, from: data) else {
            return nil
        }
        return states
    }
}
