import SwiftUI
import AppKit

class NotesLibrary: ObservableObject {
    @AppStorage("notesDirectory") private var storedDirectory: String = ""
    @Published var savedNotes: [SavedNote] = []
    @Published var defaultDirectory: URL
    var tempDirectory: URL {
        defaultDirectory.appendingPathComponent(".temp")
    }
    
    init() {
        // Initialize defaultDirectory first
        if let storedPath = UserDefaults.standard.string(forKey: "notesDirectory"), !storedPath.isEmpty {
            defaultDirectory = URL(fileURLWithPath: storedPath)
        } else {
            defaultDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Note Me Notes")
        }
        
        createDefaultDirectoryIfNeeded()
        createTempDirectoryIfNeeded()
        loadSavedNotes()
    }
    
    private func createDefaultDirectoryIfNeeded() {
        if !FileManager.default.fileExists(atPath: defaultDirectory.path) {
            try? FileManager.default.createDirectory(at: defaultDirectory, withIntermediateDirectories: true)
        }
    }
    
    private func createTempDirectoryIfNeeded() {
        if !FileManager.default.fileExists(atPath: tempDirectory.path) {
            try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        }
    }
    
    func loadSavedNotes() {
        guard let enumerator = FileManager.default.enumerator(
            at: defaultDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            savedNotes = []
            return
        }
        
        var notes: [SavedNote] = []
        for case let fileURL as URL in enumerator {
            if fileURL.pathExtension == "txt" || fileURL.pathExtension == "md" {
                if let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
                   let modificationDate = attributes[.modificationDate] as? Date {
                    
                    let preview = getPreview(from: fileURL)
                    notes.append(SavedNote(
                        url: fileURL,
                        name: fileURL.deletingPathExtension().lastPathComponent,
                        modifiedDate: modificationDate,
                        preview: preview
                    ))
                }
            }
        }
        
        savedNotes = notes.sorted { $0.modifiedDate > $1.modifiedDate }
    }
    
    private func getPreview(from url: URL) -> String {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return ""
        }
        let firstLine = content.components(separatedBy: .newlines).first ?? ""
        let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count > 60 {
            return String(trimmed.prefix(60)) + "..."
        }
        return trimmed
    }
    
    func changeDefaultDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder to save your notes"
        
        if panel.runModal() == .OK, let url = panel.url {
            defaultDirectory = url
            storedDirectory = url.path
            createDefaultDirectoryIfNeeded()
            loadSavedNotes()
        }
    }
    
    func deleteNote(at url: URL) {
        try? FileManager.default.removeItem(at: url)
        loadSavedNotes()
    }
    
    // MARK: - Temp Files Management
    
    func getTempFileURL(for tabID: UUID) -> URL {
        return tempDirectory.appendingPathComponent(tabID.uuidString).appendingPathExtension("txt")
    }
    
    func loadTempFiles() -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: tempDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        
        var tempFiles: [URL] = []
        for case let fileURL as URL in enumerator {
            if fileURL.pathExtension == "txt" {
                tempFiles.append(fileURL)
            }
        }
        return tempFiles
    }
    
    func deleteTempFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
    
    func isInTempDirectory(_ url: URL?) -> Bool {
        guard let url = url else { return false }
        return url.path.hasPrefix(tempDirectory.path)
    }
    
    func renameNote(at url: URL, newName: String) -> Bool {
        let newURL = url.deletingLastPathComponent().appendingPathComponent(newName).appendingPathExtension(url.pathExtension)
        
        // Check if file with new name already exists
        if FileManager.default.fileExists(atPath: newURL.path) {
            let alert = NSAlert()
            alert.messageText = "File Already Exists"
            alert.informativeText = "A note with the name '\(newName)' already exists. Please choose a different name."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return false
        }
        
        do {
            try FileManager.default.moveItem(at: url, to: newURL)
            loadSavedNotes()
            return true
        } catch {
            let alert = NSAlert()
            alert.messageText = "Rename Failed"
            alert.informativeText = "Could not rename the note: \(error.localizedDescription)"
            alert.alertStyle = .critical
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return false
        }
    }
    
    // MARK: - Smart File Naming
    
    func generateUniqueFileName(from text: String) -> String {
        // Extract first few words from content
        let words = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        
        var baseName: String
        if words.isEmpty {
            baseName = "Untitled"
        } else {
            // Take first 3-5 words, max 40 characters
            let selectedWords = words.prefix(5)
            let combined = selectedWords.joined(separator: " ")
            if combined.count > 40 {
                baseName = String(combined.prefix(40)).trimmingCharacters(in: .whitespaces)
            } else {
                baseName = combined
            }
            
            // Remove invalid filename characters
            baseName = baseName.replacingOccurrences(of: "/", with: "-")
            baseName = baseName.replacingOccurrences(of: ":", with: "-")
        }
        
        // Check for conflicts and add number if needed
        var finalName = baseName
        var counter = 1
        let fileExtension = "txt"
        
        while FileManager.default.fileExists(atPath: defaultDirectory.appendingPathComponent(finalName).appendingPathExtension(fileExtension).path) {
            finalName = "\(baseName) \(counter)"
            counter += 1
        }
        
        return finalName
    }
}

struct SavedNote: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let modifiedDate: Date
    let preview: String
}
