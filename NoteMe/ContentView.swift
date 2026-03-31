import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @EnvironmentObject var notesLibrary: NotesLibrary
    @StateObject private var tabManager = TabManager()
    @State private var windowID = UUID()
    @State private var showSidebar = false
    @State private var hasRestoredTempFiles = false
    @State private var showShortcuts = false
    
    private var activeNote: NoteManager? {
        tabManager.activeTab
    }
    
    var body: some View {
        ZStack {
            // Full background
            themeManager.backgroundColor
                .ignoresSafeArea()
            
            HStack(spacing: 0) {
                // Sidebar
                if showSidebar {
                    SidebarView(
                        notesLibrary: notesLibrary,
                        onSelectNote: { url in
                            tabManager.newTab(fileURL: url, isTemporary: false)
                        },
                        onClose: { showSidebar = false },
                        activeFileURL: activeNote?.fileURL
                    )
                    .frame(width: 220)
                    .transition(.move(edge: .leading))
                }
                
                // Main Content
                VStack(spacing: 0) {
                    if let note = activeNote {
                        // Spacer for title bar
                        Color.clear.frame(height: themeManager.isFloating ? 0 : 52)
                        
                        TabStripView(
                            tabs: tabManager.tabs,
                            activeTabID: tabManager.activeTabID,
                            onSelect: { tabManager.selectTab($0.id) },
                            onNewTab: { tabManager.newTab() },
                            onCloseTab: { id in
                                let wasLastTab = tabManager.closeTab(id)
                                // Only close window if it was the last tab and sidebar is not open
                                if wasLastTab && !showSidebar {
                                    NSApplication.shared.keyWindow?.close()
                                }
                            },
                            onRenameTab: { tabID, newName in
                                renameTab(tabID, newName: newName)
                            }
                        )
                        
                        // Main Editor Area
                        EditorView(
                            text: Binding(
                                get: { note.noteText },
                                set: { newValue in
                                    note.noteText = newValue
                                }
                            ),
                            onType: note.userDidType
                        )
                        .id(note.id)
                        .padding(.bottom, themeManager.showStatusBar ? 0 : 20)
                        
                        // Status Bar
                        if themeManager.showStatusBar {
                            StatusBarView(noteManager: note)
                        }
                    } else {
                        Color.clear.frame(height: themeManager.isFloating ? 0 : 52)
                        
                        TabStripView(
                            tabs: tabManager.tabs,
                            activeTabID: tabManager.activeTabID,
                            onSelect: { tabManager.selectTab($0.id) },
                            onNewTab: { tabManager.newTab() }
                        )
                        VStack {
                            Text("No open tabs")
                                .foregroundColor(themeManager.secondaryTextColor)
                                .padding()
                            Button("New Tab") {
                                tabManager.newTab()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            
            // Overlay title bar on top (full width, always centered)
            VStack(spacing: 0) {
                if let note = activeNote {
                    TitleBarView(
                        note: note,
                        showSidebar: $showSidebar,
                        onSave: { saveCurrentNote() },
                        onSaveAs: { saveCurrentNoteAs() },
                        onRename: { newName in
                            renameCurrentNote(newName)
                        }
                    )
                    .opacity(themeManager.isFloating ? 0 : 1)
                } else {
                    // Empty title bar for "no tabs" state
                    ZStack {
                        HStack {
                            Spacer()
                            ThemeToggleButton()
                                .padding(.trailing, 16)
                                .padding(.top, 10)
                        }
                    }
                    .frame(height: 52)
                    .background(WindowDragArea())
                    .opacity(themeManager.isFloating ? 0 : 1)
                }
                Spacer()
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(themeManager.currentTheme.colorScheme)
        .background(WindowAccessor(windowID: windowID))
        .onAppear {
            if !hasRestoredTempFiles {
                tabManager.notesLibrary = notesLibrary
                tabManager.restoreTempFiles()
                hasRestoredTempFiles = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .newTab)) { notification in
            guard isKeyWindow() else { return }
            tabManager.newTab()
        }
        .onReceive(NotificationCenter.default.publisher(for: .nextTab)) { notification in
            guard isKeyWindow() else { return }
            tabManager.nextTab()
        }
        .onReceive(NotificationCenter.default.publisher(for: .closeTab)) { notification in
            guard isKeyWindow() else { return }
            let wasLastTab = tabManager.closeTab(tabManager.activeTabID)
            // Only close window if it was the last tab and sidebar is not open
            if wasLastTab && !showSidebar {
                NSApplication.shared.keyWindow?.close()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .saveNote)) { _ in
            guard isKeyWindow() else { return }
            saveCurrentNote()
        }
        .onReceive(NotificationCenter.default.publisher(for: .saveNoteAs)) { _ in
            guard isKeyWindow() else { return }
            saveCurrentNoteAs()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openNote)) { _ in
            guard isKeyWindow() else { return }
            openNote()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSidebar)) { _ in
            guard isKeyWindow() else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                showSidebar.toggle()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleTheme)) { _ in
            guard isKeyWindow() else { return }
            themeManager.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleFloat)) { _ in
            guard isKeyWindow() else { return }
            themeManager.isFloating.toggle()
            updateWindowLevel()
        }
        .onReceive(NotificationCenter.default.publisher(for: .showShortcuts)) { _ in
            guard isKeyWindow() else { return }
            showShortcuts = true
        }
        .sheet(isPresented: $showShortcuts) {
            ShortcutsView()
                .environmentObject(themeManager)
        }
        .onAppear {
            // Set initial window level based on saved state
            updateWindowLevel()
            // Hide the window title next to traffic lights
            if let window = NSApplication.shared.keyWindow {
                window.title = ""
            }
        }
    }
    
    private func updateWindowLevel() {
        guard let window = NSApplication.shared.keyWindow else { return }
        
        // Always hide the window title
        window.title = ""
        
        if themeManager.isFloating {
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.borderless)
            
            // Hide traffic light buttons
            window.standardWindowButton(.closeButton)?.isHidden = true
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
        } else {
            window.level = .normal
            window.collectionBehavior = []
            window.titlebarAppearsTransparent = false
            window.titleVisibility = .visible
            window.styleMask.remove(.borderless)
            
            // Show traffic light buttons
            window.standardWindowButton(.closeButton)?.isHidden = false
            window.standardWindowButton(.miniaturizeButton)?.isHidden = false
            window.standardWindowButton(.zoomButton)?.isHidden = false
        }
    }
    
    private func isKeyWindow() -> Bool {
        return NSApplication.shared.keyWindow?.contentView?.identifier?.rawValue == windowID.uuidString
    }
    
    private func saveCurrentNote() {
        guard let note = activeNote else { return }
        
        if let fileURL = note.fileURL, !note.isTemporary {
            // Already saved to a permanent location, just update it
            note.saveNote(to: fileURL)
            notesLibrary.loadSavedNotes()
        } else {
            // Either temp file or no file - do Save As
            saveCurrentNoteAs()
        }
    }
    
    private func saveCurrentNoteAs() {
        guard let note = activeNote else { return }
        
        // If it's a temp file, delete it after saving
        let oldTempURL = note.isTemporary ? note.fileURL : nil
        
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        
        // Generate smart default name from content
        let defaultName = notesLibrary.generateUniqueFileName(from: note.noteText)
        panel.nameFieldStringValue = defaultName + ".txt"
        panel.directoryURL = notesLibrary.defaultDirectory
        panel.message = "Save your note"
        
        if panel.runModal() == .OK, let url = panel.url {
            note.saveNote(to: url)
            
            // Delete old temp file if it existed
            if let oldURL = oldTempURL {
                notesLibrary.deleteTempFile(at: oldURL)
            }
            
            notesLibrary.loadSavedNotes()
        }
    }
    
    private func openNote() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText]
        panel.allowsMultipleSelection = false
        panel.message = "Open a note"
        
        if panel.runModal() == .OK, let url = panel.url {
            tabManager.newTab(fileURL: url, isTemporary: false)
        }
    }
    
    private func renameCurrentNote(_ newName: String) {
        guard let note = activeNote, let oldURL = note.fileURL, !note.isTemporary else { return }
        
        let success = notesLibrary.renameNote(at: oldURL, newName: newName)
        if success {
            // Update the note's file URL and name
            let newURL = oldURL.deletingLastPathComponent().appendingPathComponent(newName).appendingPathExtension(oldURL.pathExtension)
            note.fileURL = newURL
            note.fileName = newName
        }
    }
    
    private func renameTab(_ tabID: UUID, newName: String) {
        guard let tab = tabManager.tabs.first(where: { $0.id == tabID }),
              let oldURL = tab.fileURL, !tab.isTemporary else { return }
        
        let success = notesLibrary.renameNote(at: oldURL, newName: newName)
        if success {
            // Update the tab's file URL and name
            let newURL = oldURL.deletingLastPathComponent().appendingPathComponent(newName).appendingPathExtension(oldURL.pathExtension)
            tab.fileURL = newURL
            tab.fileName = newName
        }
    }
}

// MARK: - Window Accessor

struct WindowAccessor: NSViewRepresentable {
    let windowID: UUID
    
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            view.window?.contentView?.identifier = NSUserInterfaceItemIdentifier(windowID.uuidString)
        }
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Title Bar View

struct TitleBarView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @ObservedObject var note: NoteManager
    @Binding var showSidebar: Bool
    var onSave: () -> Void
    var onSaveAs: () -> Void
    var onRename: (String) -> Void
    @State private var showingRenameAlert = false
    @State private var newName = ""
    
    private var displayTitle: String {
        note.displayTitle
    }
    
    var body: some View {
        ZStack {
            // Title with app name
            HStack(spacing: 6) {
                Text("Note Me")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(themeManager.textColor)
                
                // if note.isTemporary {
                //     Circle()
                //         .fill(themeManager.tempIndicatorColor)
                //         .frame(width: 8, height: 8)
                // }
            }
            .padding(.top, 4)
            
            // Theme Toggle (Right side)
            HStack {
                Spacer()
                ThemeToggleButton()
                    .padding(.trailing, 16)
                    .padding(.top, 10)
            }
        }
        .frame(height: 52)
        .background(WindowDragArea())
    }
}

// MARK: - Tab Strip

struct TabStripView: View {
    @EnvironmentObject var themeManager: ThemeManager
    var tabs: [NoteManager]
    var activeTabID: UUID
    var onSelect: (NoteManager) -> Void
    var onNewTab: () -> Void
    var onCloseTab: ((UUID) -> Void)? = nil
    var onRenameTab: ((UUID, String) -> Void)? = nil
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tabs) { tab in
                    TabButton(
                        tab: tab,
                        isActive: tab.id == activeTabID,
                        onSelect: { onSelect(tab) },
                        onClose: { onCloseTab?(tab.id) },
                        onRename: { newName in
                            onRenameTab?(tab.id, newName)
                        }
                    )
                }
                
                Button(action: onNewTab) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(themeManager.backgroundColor.opacity(0.3))
                        .foregroundColor(themeManager.textColor)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 6)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

private struct TabButton: View {
    @EnvironmentObject var themeManager: ThemeManager
    @ObservedObject var tab: NoteManager
    var isActive: Bool
    var onSelect: () -> Void
    var onClose: () -> Void
    var onRename: ((String) -> Void)? = nil
    @State private var isHovered = false
    @State private var showingRenameAlert = false
    @State private var newName = ""
    @State private var draggedOffset: CGSize = .zero
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 6) {
                Text(tab.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                
                // Always reserve the same space - show either close button or temp indicator
                ZStack {
                    if isHovered {
                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.system(size: 8, weight: .medium))
                                .foregroundColor(themeManager.secondaryTextColor.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    } else if tab.isTemporary {
                        Circle()
                            .fill(themeManager.tempIndicatorColor)
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(width: 12, height: 12)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(height: 28)
            .background(isActive ? themeManager.accentColor.opacity(0.16) : themeManager.backgroundColor.opacity(0.3))
            .foregroundColor(isActive ? themeManager.textColor : themeManager.secondaryTextColor)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
        .offset(draggedOffset)
        .onHover { hovering in
            isHovered = hovering
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    draggedOffset = value.translation
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3)) {
                        draggedOffset = .zero
                    }
                }
        )
        .onTapGesture(count: 2) {
            // Double tap to rename (only for saved files)
            if tab.fileURL != nil && !tab.isTemporary {
                newName = tab.fileName
                showingRenameAlert = true
            }
        }
        .contextMenu {
            if tab.fileURL != nil && !tab.isTemporary {
                Button("Rename...") {
                    newName = tab.fileName
                    showingRenameAlert = true
                }
                
                Divider()
            }
            
            Button("Close Tab") {
                onClose()
            }
        }
        .alert("Rename Note", isPresented: $showingRenameAlert) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) { }
            Button("Rename") {
                if !newName.isEmpty, let onRename = onRename {
                    onRename(newName)
                }
            }
        } message: {
            Text("Enter a new name for this note.")
        }
    }
}

// MARK: - Window Drag Area

struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        return WindowDragView()
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}

class WindowDragView: NSView {
    override public func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

// MARK: - Theme Toggle Button

struct ThemeToggleButton: View {
    @EnvironmentObject var themeManager: ThemeManager
    
    var body: some View {
        ZStack {
            // Background pill
            Capsule()
                .fill(themeManager.currentTheme == .dark ?
                    Color.white.opacity(0.1) : Color.black.opacity(0.08))
                .frame(width: 62, height: 30)
            
            // Selection indicator circle
            HStack {
                if themeManager.currentTheme == .dark {
                    Spacer()
                }
                Circle()
                    .fill(themeManager.currentTheme == .dark ?
                        Color.white.opacity(0.2) : Color.black.opacity(0.1))
                    .frame(width: 26, height: 26)
                    .padding(.horizontal, 2)
                if themeManager.currentTheme == .light {
                    Spacer()
                }
            }
            .frame(width: 62)
            
            // Icons - centered in each half
            HStack(spacing: 0) {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        themeManager.currentTheme = .light
                    }
                }) {
                    ZStack {
                        Color.clear
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 16))
                            .foregroundColor(themeManager.currentTheme == .light ?
                                themeManager.backgroundColor : themeManager.secondaryTextColor.opacity(0.5))
                    }
                    .frame(width: 31, height: 30)
                }
                .buttonStyle(.plain)
                
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        themeManager.currentTheme = .dark
                    }
                }) {
                    ZStack {
                        Color.clear
                        Image(systemName: "moon.fill")
                            .font(.system(size: 16))
                            .foregroundColor(themeManager.currentTheme == .dark ?
                                themeManager.textColor : themeManager.secondaryTextColor.opacity(0.5))
                    }
                    .frame(width: 31, height: 30)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 62, height: 30)
    }
}

// MARK: - Editor View

struct EditorView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @Binding var text: String
    var onType: () -> Void
    
    var body: some View {
        CustomTextEditor(
            text: $text,
            textColor: themeManager.textColor,
            cursorColor: themeManager.cursorColor,
            lineSpacing: themeManager.lineSpacing,
            fontSize: themeManager.fontSize,
            enableLigatures: themeManager.enableLigatures,
            smartBullets: themeManager.smartBullets,
            smartCheckboxes: themeManager.smartCheckboxes,
            showScrollbar: themeManager.showScrollbar,
            onType: onType
        )
        .padding(.horizontal, 48)
        .padding(.top, 22)
        .padding(.bottom, 8)
    }
}

// MARK: - Thin Scroller

class ThinScroller: NSScroller {
    override class func scrollerWidth(for controlSize: NSControl.ControlSize, scrollerStyle: NSScroller.Style) -> CGFloat {
        return 10
    }
    
    override func drawKnob() {
        var knobRect = rect(for: .knob)
        // Make it thinner and add padding from edge
        knobRect = NSRect(x: knobRect.maxX - 8, y: knobRect.minY + 2, width: 6, height: knobRect.height - 4)
        
        // Use a subtle color that matches the UI
        NSColor.white.withAlphaComponent(0.2).setFill()
        let path = NSBezierPath(roundedRect: knobRect, xRadius: 3, yRadius: 3)
        path.fill()
    }
    
    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {
        // Don't draw the slot background for cleaner look
    }
}

// MARK: - Custom Text Editor with cursor customization

struct CustomTextEditor: NSViewRepresentable {
    @Binding var text: String
    var textColor: Color
    var cursorColor: Color
    var lineSpacing: CGFloat
    var fontSize: CGFloat
    var enableLigatures: Bool
    var smartBullets: Bool
    var smartCheckboxes: Bool
    var showScrollbar: Bool
    var onType: () -> Void
    
    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = showScrollbar
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.scrollerStyle = .overlay
        
        // Use custom thin scroller
        let thinScroller = ThinScroller()
        thinScroller.scrollerStyle = .overlay
        scrollView.verticalScroller = thinScroller
        
        let contentSize = scrollView.contentSize
        
        let textStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)
        
        let textContainer = NSTextContainer(size: NSSize(width: contentSize.width, height: CGFloat.greatestFiniteMagnitude))
        textContainer.widthTracksTextView = true
        textContainer.containerSize = NSSize(width: contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        layoutManager.addTextContainer(textContainer)
        
        let textView = SmartTextView(frame: NSRect(x: 0, y: 0, width: contentSize.width, height: contentSize.height), textContainer: textContainer)
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.font = NSFont.systemFont(ofSize: fontSize, weight: .regular)
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 0, height: 8)
        textView.enableLigatures = enableLigatures
        textView.smartBullets = smartBullets
        textView.smartCheckboxes = smartCheckboxes
        textView.minSize = NSSize(width: 0, height: contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        
        // Set cursor color
        textView.insertionPointColor = NSColor(cursorColor)
        
        // Set default paragraph style with line spacing
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = lineSpacing
        textView.defaultParagraphStyle = paragraphStyle
        textView.typingAttributes[.paragraphStyle] = paragraphStyle
        
        scrollView.documentView = textView
        
        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }
        
        return scrollView
    }
    
    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? SmartTextView else { return }
        
        // Update scrollbar visibility
        scrollView.hasVerticalScroller = showScrollbar
        
        textView.insertionPointColor = NSColor(cursorColor)
        textView.textColor = NSColor(textColor)
        textView.enableLigatures = enableLigatures
        textView.smartBullets = smartBullets
        textView.smartCheckboxes = smartCheckboxes
        
        // Update font size
        let newFont = NSFont.systemFont(ofSize: fontSize, weight: .regular)
        textView.font = newFont
        textView.typingAttributes[.font] = newFont
        
        // Update line spacing
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = lineSpacing
        textView.defaultParagraphStyle = paragraphStyle
        textView.typingAttributes[.paragraphStyle] = paragraphStyle
        
        // Apply font and paragraph style to existing text
        if let textStorage = textView.textStorage, textStorage.length > 0 {
            let fullRange = NSRange(location: 0, length: textStorage.length)
            textStorage.addAttribute(.paragraphStyle, value: paragraphStyle, range: fullRange)
            textStorage.addAttribute(.font, value: newFont, range: fullRange)
        }
        
        if textView.string != text {
            textView.string = text
            // Reapply attributes after setting text
            if let textStorage = textView.textStorage, textStorage.length > 0 {
                let fullRange = NSRange(location: 0, length: textStorage.length)
                textStorage.addAttribute(.paragraphStyle, value: paragraphStyle, range: fullRange)
                textStorage.addAttribute(.font, value: newFont, range: fullRange)
            }
            // Detect and style links after loading text
            textView.detectAndStyleLinks()
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CustomTextEditor
        
        init(_ parent: CustomTextEditor) {
            self.parent = parent
        }
        
        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            parent.onType()
        }
    }
}

class SmartTextView: NSTextView {
    private let caretWidth: CGFloat = 3.0
    private let caretRadius: CGFloat = 1.5
    
    var enableLigatures: Bool = true
    var smartBullets: Bool = true
    var smartCheckboxes: Bool = true
    
    private var linkDetector: NSDataDetector?
    
    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        setupLinkDetector()
        setupObservers()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupLinkDetector()
        setupObservers()
    }
    
    private func setupLinkDetector() {
        linkDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    }
    
    private var bulletObserver: NSObjectProtocol?
    private var checkboxObserver: NSObjectProtocol?
    private var numberedListObserver: NSObjectProtocol?
    private var moveLineUpObserver: NSObjectProtocol?
    private var moveLineDownObserver: NSObjectProtocol?
    private var copyLineUpObserver: NSObjectProtocol?
    private var copyLineDownObserver: NSObjectProtocol?
    
    private func setupObservers() {
        bulletObserver = NotificationCenter.default.addObserver(
            forName: .toggleBullet, object: nil, queue: .main
        ) { [weak self] _ in
            self?.toggleBulletOnCurrentLine()
        }
        
        checkboxObserver = NotificationCenter.default.addObserver(
            forName: .toggleCheckbox, object: nil, queue: .main
        ) { [weak self] _ in
            self?.toggleCheckboxOnCurrentLine()
        }
        
        numberedListObserver = NotificationCenter.default.addObserver(
            forName: .toggleNumberedList, object: nil, queue: .main
        ) { [weak self] _ in
            self?.toggleNumberedListOnCurrentLine()
        }
        
        moveLineUpObserver = NotificationCenter.default.addObserver(
            forName: .moveLineUp, object: nil, queue: .main
        ) { [weak self] _ in
            self?.moveLineUp()
        }
        
        moveLineDownObserver = NotificationCenter.default.addObserver(
            forName: .moveLineDown, object: nil, queue: .main
        ) { [weak self] _ in
            self?.moveLineDown()
        }
        
        copyLineUpObserver = NotificationCenter.default.addObserver(
            forName: .copyLineUp, object: nil, queue: .main
        ) { [weak self] _ in
            self?.copyLineUp()
        }
        
        copyLineDownObserver = NotificationCenter.default.addObserver(
            forName: .copyLineDown, object: nil, queue: .main
        ) { [weak self] _ in
            self?.copyLineDown()
        }
    }
    
    deinit {
        if let observer = bulletObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = checkboxObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = numberedListObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = moveLineUpObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = moveLineDownObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = copyLineUpObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = copyLineDownObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    // MARK: - Toggle functions
    
    private func toggleBulletOnCurrentLine() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let lineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        let lineText = text.substring(with: lineRange).trimmingCharacters(in: .newlines)
        
        if lineText.hasPrefix("- ") {
            // Remove bullet
            let removeRange = NSRange(location: lineRange.location, length: 2)
            textStorage.replaceCharacters(in: removeRange, with: "")
            setSelectedRange(NSRange(location: max(lineRange.location, cursorLocation - 2), length: 0))
        } else if lineText.hasPrefix("[ ] ") || lineText.hasPrefix("[x] ") || lineText.hasPrefix("[X] ") {
            // Convert checkbox to bullet
            let removeRange = NSRange(location: lineRange.location, length: 4)
            textStorage.replaceCharacters(in: removeRange, with: "- ")
            setSelectedRange(NSRange(location: cursorLocation - 2, length: 0))
        } else if let match = try? NSRegularExpression(pattern: "^\\d+\\.\\s", options: []).firstMatch(in: lineText, options: [], range: NSRange(location: 0, length: lineText.count)) {
            // Convert numbered list to bullet
            let removeRange = NSRange(location: lineRange.location, length: match.range.length)
            textStorage.replaceCharacters(in: removeRange, with: "- ")
            setSelectedRange(NSRange(location: lineRange.location + 2, length: 0))
        } else {
            // Add bullet
            textStorage.replaceCharacters(in: NSRange(location: lineRange.location, length: 0), with: "- ")
            setSelectedRange(NSRange(location: cursorLocation + 2, length: 0))
        }
        didChangeText()
    }
    
    private func toggleCheckboxOnCurrentLine() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let lineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        let lineText = text.substring(with: lineRange).trimmingCharacters(in: .newlines)
        
        if lineText.hasPrefix("[ ] ") {
            // Toggle to checked
            let checkRange = NSRange(location: lineRange.location, length: 3)
            textStorage.replaceCharacters(in: checkRange, with: "[x]")
            setSelectedRange(NSRange(location: cursorLocation, length: 0))
        } else if lineText.hasPrefix("[x] ") || lineText.hasPrefix("[X] ") {
            // Remove checkbox
            let removeRange = NSRange(location: lineRange.location, length: 4)
            textStorage.replaceCharacters(in: removeRange, with: "")
            setSelectedRange(NSRange(location: max(lineRange.location, cursorLocation - 4), length: 0))
        } else if lineText.hasPrefix("- ") {
            // Convert bullet to checkbox
            let removeRange = NSRange(location: lineRange.location, length: 2)
            textStorage.replaceCharacters(in: removeRange, with: "[ ] ")
            setSelectedRange(NSRange(location: cursorLocation + 2, length: 0))
        } else if let match = try? NSRegularExpression(pattern: "^\\d+\\.\\s", options: []).firstMatch(in: lineText, options: [], range: NSRange(location: 0, length: lineText.count)) {
            // Convert numbered list to checkbox
            let removeRange = NSRange(location: lineRange.location, length: match.range.length)
            textStorage.replaceCharacters(in: removeRange, with: "[ ] ")
            setSelectedRange(NSRange(location: lineRange.location + 4, length: 0))
        } else {
            // Add checkbox
            textStorage.replaceCharacters(in: NSRange(location: lineRange.location, length: 0), with: "[ ] ")
            setSelectedRange(NSRange(location: cursorLocation + 4, length: 0))
        }
        didChangeText()
    }
    
    private func toggleNumberedListOnCurrentLine() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let lineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        let lineText = text.substring(with: lineRange).trimmingCharacters(in: .newlines)
        
        if let match = try? NSRegularExpression(pattern: "^\\d+\\.\\s", options: []).firstMatch(in: lineText, options: [], range: NSRange(location: 0, length: lineText.count)) {
            // Remove numbered list
            let removeRange = NSRange(location: lineRange.location, length: match.range.length)
            textStorage.replaceCharacters(in: removeRange, with: "")
            setSelectedRange(NSRange(location: max(lineRange.location, cursorLocation - match.range.length), length: 0))
        } else if lineText.hasPrefix("- ") {
            // Convert bullet to numbered list
            let removeRange = NSRange(location: lineRange.location, length: 2)
            textStorage.replaceCharacters(in: removeRange, with: "1. ")
            setSelectedRange(NSRange(location: cursorLocation + 1, length: 0))
        } else if lineText.hasPrefix("[ ] ") || lineText.hasPrefix("[x] ") || lineText.hasPrefix("[X] ") {
            // Convert checkbox to numbered list
            let removeRange = NSRange(location: lineRange.location, length: 4)
            textStorage.replaceCharacters(in: removeRange, with: "1. ")
            setSelectedRange(NSRange(location: cursorLocation - 1, length: 0))
        } else {
            // Add numbered list
            textStorage.replaceCharacters(in: NSRange(location: lineRange.location, length: 0), with: "1. ")
            setSelectedRange(NSRange(location: cursorLocation + 3, length: 0))
        }
        didChangeText()
    }
    
    // MARK: - Line manipulation functions
    
    private func moveLineUp() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let currentLineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        
        // If first line, create a new line above
        if currentLineRange.location == 0 {
            let currentLine = text.substring(with: currentLineRange)
            let lineWithoutNewline = currentLine.trimmingCharacters(in: .newlines)
            
            // Insert empty line above and move content up
            textStorage.replaceCharacters(in: currentLineRange, with: lineWithoutNewline + "\n\n")
            
            let cursorOffsetInLine = cursorLocation - currentLineRange.location
            setSelectedRange(NSRange(location: cursorOffsetInLine, length: 0))
            didChangeText()
            return
        }
        
        let previousLineRange = text.lineRange(for: NSRange(location: currentLineRange.location - 1, length: 0))
        let currentLine = text.substring(with: currentLineRange)
        let previousLine = text.substring(with: previousLineRange)
        
        // Calculate new cursor position
        let cursorOffsetInLine = cursorLocation - currentLineRange.location
        let newCursorLocation = previousLineRange.location + cursorOffsetInLine
        
        // Swap lines
        let combinedRange = NSRange(location: previousLineRange.location, length: currentLineRange.location + currentLineRange.length - previousLineRange.location)
        textStorage.replaceCharacters(in: combinedRange, with: currentLine + previousLine)
        
        setSelectedRange(NSRange(location: newCursorLocation, length: 0))
        didChangeText()
    }
    
    private func moveLineDown() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let currentLineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        
        // If last line or no next line, create a new line below
        let nextLocation = currentLineRange.location + currentLineRange.length
        if nextLocation >= text.length {
            let currentLine = text.substring(with: currentLineRange)
            let lineWithoutNewline = currentLine.trimmingCharacters(in: .newlines)
            
            // Add empty line below and move content down
            textStorage.replaceCharacters(in: currentLineRange, with: "\n" + lineWithoutNewline + "\n")
            
            let cursorOffsetInLine = cursorLocation - currentLineRange.location
            let newCursorLocation = currentLineRange.location + 1 + cursorOffsetInLine
            setSelectedRange(NSRange(location: newCursorLocation, length: 0))
            didChangeText()
            return
        }
        
        let nextLineRange = text.lineRange(for: NSRange(location: nextLocation, length: 0))
        let currentLine = text.substring(with: currentLineRange)
        let nextLine = text.substring(with: nextLineRange)
        
        // Calculate new cursor position
        let cursorOffsetInLine = cursorLocation - currentLineRange.location
        let newCursorLocation = nextLineRange.location + cursorOffsetInLine
        
        // Swap lines
        let combinedRange = NSRange(location: currentLineRange.location, length: nextLineRange.location + nextLineRange.length - currentLineRange.location)
        textStorage.replaceCharacters(in: combinedRange, with: nextLine + currentLine)
        
        setSelectedRange(NSRange(location: newCursorLocation, length: 0))
        didChangeText()
    }
    
    private func copyLineUp() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let currentLineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        let currentLine = text.substring(with: currentLineRange)
        
        // Check if the line already ends with newline
        let hasNewline = currentLine.hasSuffix("\n")
        
        // Get the actual content and ensure proper line structure
        let lineContent = hasNewline ? String(currentLine.dropLast()) : currentLine
        let lineToInsert = lineContent + "\n"
        
        // If original line didn't have a newline, we need to add one to it too
        if !hasNewline {
            textStorage.replaceCharacters(in: NSRange(location: currentLineRange.location + currentLineRange.length, length: 0), with: "\n")
        }
        
        // Insert duplicate above
        textStorage.replaceCharacters(in: NSRange(location: currentLineRange.location, length: 0), with: lineToInsert)
        
        // Keep cursor at same position in original line (now moved down)
        let adjustment = hasNewline ? lineToInsert.count : lineToInsert.count + 1
        setSelectedRange(NSRange(location: cursorLocation + adjustment, length: 0))
        didChangeText()
    }
    
    private func copyLineDown() {
        guard window?.firstResponder === self else { return }
        guard let textStorage = textStorage else { return }
        
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let currentLineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        let currentLine = text.substring(with: currentLineRange)
        
        // Check if the line already ends with newline
        let hasNewline = currentLine.hasSuffix("\n")
        
        // Get the actual content and ensure proper line structure
        let lineContent = hasNewline ? String(currentLine.dropLast()) : currentLine
        let lineToInsert = lineContent + "\n"
        
        // Insert location is at the end of current line
        let insertLocation = currentLineRange.location + currentLineRange.length
        
        // If original line didn't have a newline, add one first
        if !hasNewline {
            textStorage.replaceCharacters(in: NSRange(location: insertLocation, length: 0), with: "\n")
        }
        
        // Insert duplicate below
        let actualInsertLocation = insertLocation + (hasNewline ? 0 : 1)
        textStorage.replaceCharacters(in: NSRange(location: actualInsertLocation, length: 0), with: lineToInsert)
        
        // Move cursor to same position in the new line
        let cursorOffsetInLine = cursorLocation - currentLineRange.location
        setSelectedRange(NSRange(location: actualInsertLocation + cursorOffsetInLine, length: 0))
        didChangeText()
    }
    
    // Smart text replacements (longer patterns checked first)
    private let textReplacements: [(String, String)] = [
        ("(tm)", "™"),
        ("...", "…"),
        ("-->", "⟶"),
        ("<--", "⟵"),
        ("1/2", "½"),
        ("1/4", "¼"),
        ("3/4", "¾"),
        ("(c)", "©"),
        ("(r)", "®"),
        ("->", "→"),
        ("<-", "←"),
        ("=>", "⇒"),
        ("--", "—"),
        ("!=", "≠"),
        (">=", "≥"),
        ("<=", "≤"),
        ("+-", "±"),
    ]
    
    private let bulletPrefixes = ["-", "+", "*", "•"]
    private let checkboxPrefixes = ["▢ ", "▣ ", "○ ", "● "]  // Empty square, filled square, empty circle, filled circle
    private let numberedListPattern = try? NSRegularExpression(pattern: "^(\\d+)\\.\\s", options: [])
    
    override var rangeForUserCompletion: NSRange {
        return selectedRange()
    }
    
    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn flag: Bool) {
        var wideRect = rect
        wideRect.size.width = caretWidth
        
        if flag {
            color.setFill()
            let path = NSBezierPath(roundedRect: wideRect, xRadius: caretRadius, yRadius: caretRadius)
            path.fill()
        }
    }
    
    override func setNeedsDisplay(_ rect: NSRect, avoidAdditionalLayout flag: Bool) {
        var wideRect = rect
        wideRect.size.width += caretWidth
        super.setNeedsDisplay(wideRect, avoidAdditionalLayout: flag)
    }
    
    override func insertNewline(_ sender: Any?) {
        guard smartBullets else {
            super.insertNewline(sender)
            return
        }
        
        // Get current line
        let cursorLocation = selectedRange().location
        let text = string as NSString
        let lineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
        let currentLine = text.substring(with: lineRange).trimmingCharacters(in: .newlines)
        
        // Check for bullet points
        for bullet in bulletPrefixes {
            if currentLine.hasPrefix(bullet + " ") {
                // Check if line is just the bullet (empty item)
                let afterBullet = currentLine.dropFirst(2).trimmingCharacters(in: .whitespaces)
                if afterBullet.isEmpty {
                    // Remove the empty bullet and just add newline
                    let deleteRange = NSRange(location: lineRange.location, length: currentLine.count)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: deleteRange, with: "")
                        setSelectedRange(NSRange(location: lineRange.location, length: 0))
                    }
                    super.insertNewline(sender)
                    return
                }
                // Continue bullet on new line
                super.insertNewline(sender)
                insertText(bullet + " ", replacementRange: selectedRange())
                return
            }
        }
        
        // Check for checkbox patterns (new symbol-based)
        for (emptyBox, filledBox) in [("▢ ", "▣ "), ("○ ", "● ")] {
            if currentLine.hasPrefix(emptyBox) || currentLine.hasPrefix(filledBox) {
                let prefix = currentLine.hasPrefix(emptyBox) ? emptyBox : filledBox
                let afterCheckbox = currentLine.dropFirst(2).trimmingCharacters(in: .whitespaces)
                if afterCheckbox.isEmpty {
                    // Remove the empty checkbox and just add newline
                    let deleteRange = NSRange(location: lineRange.location, length: currentLine.count)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: deleteRange, with: "")
                        setSelectedRange(NSRange(location: lineRange.location, length: 0))
                    }
                    super.insertNewline(sender)
                    return
                }
                super.insertNewline(sender)
                // Continue with empty version of the same checkbox type
                let emptyVersion = prefix == filledBox ? emptyBox.prefix(1) + " " : emptyBox
                insertText(String(emptyVersion.prefix(2)), replacementRange: selectedRange())
                return
            }
        }
        
        // Check for legacy checkbox patterns
        if currentLine.hasPrefix("[ ] ") || currentLine.hasPrefix("[x] ") || currentLine.hasPrefix("[X] ") {
            let afterCheckbox = currentLine.dropFirst(4).trimmingCharacters(in: .whitespaces)
            if afterCheckbox.isEmpty {
                // Remove the empty checkbox and just add newline
                let deleteRange = NSRange(location: lineRange.location, length: currentLine.count)
                if let textStorage = textStorage {
                    textStorage.replaceCharacters(in: deleteRange, with: "")
                    setSelectedRange(NSRange(location: lineRange.location, length: 0))
                }
                super.insertNewline(sender)
                return
            }
            super.insertNewline(sender)
            insertText("[ ] ", replacementRange: selectedRange())
            return
        }
        
        // Check for numbered lists
        if let match = numberedListPattern?.firstMatch(in: currentLine, options: [], range: NSRange(location: 0, length: currentLine.count)) {
            let numberRange = Range(match.range(at: 1), in: currentLine)!
            if let number = Int(currentLine[numberRange]) {
                let afterNumber = currentLine.dropFirst(match.range.length).trimmingCharacters(in: .whitespaces)
                if afterNumber.isEmpty {
                    // Remove empty numbered item
                    let deleteRange = NSRange(location: lineRange.location, length: currentLine.count)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: deleteRange, with: "")
                        setSelectedRange(NSRange(location: lineRange.location, length: 0))
                    }
                    super.insertNewline(sender)
                    return
                }
                super.insertNewline(sender)
                insertText("\(number + 1). ", replacementRange: selectedRange())
                return
            }
        }
        
        super.insertNewline(sender)
    }
    
    override func insertText(_ string: Any, replacementRange: NSRange) {
        super.insertText(string, replacementRange: replacementRange)
        
        // Apply smart replacements after inserting text
        if enableLigatures {
            DispatchQueue.main.async { [weak self] in
                self?.applySmartReplacements()
            }
        }
    }
    
    private func applySmartReplacements() {
        guard let textStorage = textStorage else { return }
        let cursorLocation = selectedRange().location
        
        // Look back enough characters to check for the longest pattern
        let lookbackLength = 5
        let startLocation = max(0, cursorLocation - lookbackLength)
        let checkLength = cursorLocation - startLocation
        
        guard checkLength > 0 else { return }
        
        let checkRange = NSRange(location: startLocation, length: checkLength)
        let text = textStorage.string as NSString
        let checkText = text.substring(with: checkRange)
        
        // Check for checkbox patterns first (at start of line)
        if smartCheckboxes {
            // Get line start to check if we're at the beginning
            let lineRange = text.lineRange(for: NSRange(location: cursorLocation, length: 0))
            let distanceFromLineStart = cursorLocation - lineRange.location
            
            // [] at start of line -> square checkbox
            if checkText.hasSuffix("[]") && distanceFromLineStart == 2 {
                let patternRange = NSRange(location: cursorLocation - 2, length: 2)
                if shouldChangeText(in: patternRange, replacementString: "▢ ") {
                    textStorage.replaceCharacters(in: patternRange, with: "▢ ")
                    didChangeText()
                    setSelectedRange(NSRange(location: patternRange.location + 2, length: 0))
                }
                return
            }
            
            // () at start of line -> circle checkbox
            if checkText.hasSuffix("()") && distanceFromLineStart == 2 {
                let patternRange = NSRange(location: cursorLocation - 2, length: 2)
                if shouldChangeText(in: patternRange, replacementString: "○ ") {
                    textStorage.replaceCharacters(in: patternRange, with: "○ ")
                    didChangeText()
                    setSelectedRange(NSRange(location: patternRange.location + 2, length: 0))
                }
                return
            }
        }
        
        // Regular text replacements
        for (pattern, replacement) in textReplacements {
            if checkText.hasSuffix(pattern) {
                let patternRange = NSRange(location: cursorLocation - pattern.count, length: pattern.count)
                
                // Use shouldChangeText for proper undo support
                if shouldChangeText(in: patternRange, replacementString: replacement) {
                    textStorage.replaceCharacters(in: patternRange, with: replacement)
                    didChangeText()
                    setSelectedRange(NSRange(location: patternRange.location + replacement.count, length: 0))
                }
                return
            }
        }
        
        // Detect and style links after replacements
        detectAndStyleLinks()
    }
    
    func detectAndStyleLinks() {
        guard let textStorage = textStorage, let detector = linkDetector else { return }
        
        let text = string as NSString
        let fullRange = NSRange(location: 0, length: text.length)
        
        // Remove existing link attributes
        textStorage.removeAttribute(.link, range: fullRange)
        textStorage.removeAttribute(.underlineStyle, range: fullRange)
        
        // Detect links
        let matches = detector.matches(in: string, options: [], range: fullRange)
        
        // Process matches in reverse order to maintain correct positions
        for match in matches.reversed() {
            if let url = match.url {
                let originalText = text.substring(with: match.range)
                let shortenedText = shortenURL(originalText)
                
                // Only replace if text is different (shortened)
                if shortenedText != originalText {
                    // Replace with shortened version
                    textStorage.replaceCharacters(in: match.range, with: shortenedText)
                    
                    // Calculate new range after replacement
                    let newRange = NSRange(location: match.range.location, length: shortenedText.count)
                    
                    // Apply link styling to shortened text
                    textStorage.addAttribute(.link, value: url, range: newRange)
                    textStorage.addAttribute(.foregroundColor, value: NSColor.systemBlue, range: newRange)
                    textStorage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: newRange)
                    textStorage.addAttribute(.cursor, value: NSCursor.pointingHand, range: newRange)
                } else {
                    // Apply link styling to original text
                    textStorage.addAttribute(.link, value: url, range: match.range)
                    textStorage.addAttribute(.foregroundColor, value: NSColor.systemBlue, range: match.range)
                    textStorage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: match.range)
                    textStorage.addAttribute(.cursor, value: NSCursor.pointingHand, range: match.range)
                }
            }
        }
    }
    
    private func shortenURL(_ urlString: String) -> String {
        guard let url = URL(string: urlString) else { return urlString }
        
        // Get the host (domain)
        var displayText = ""
        
        if let host = url.host {
            // Remove www. prefix
            let cleanHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
            
            // Get path if exists
            let path = url.path
            
            if path.isEmpty || path == "/" {
                // No path, just show domain
                displayText = cleanHost
            } else {
                // Has path, show domain + ...
                displayText = cleanHost + "..."
            }
        } else {
            // Fallback: show first 30 chars + ...
            if urlString.count > 30 {
                displayText = String(urlString.prefix(30)) + "..."
            } else {
                displayText = urlString
            }
        }
        
        return displayText
    }
    
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let charIndex = characterIndexForInsertion(at: point)
        
        // Check if clicked on a link
        if let textStorage = textStorage, charIndex >= 0 && charIndex < textStorage.length {
            let attributes = textStorage.attributes(at: charIndex, effectiveRange: nil)
            if let link = attributes[.link] as? URL {
                NSWorkspace.shared.open(link)
                return
            }
        }
        
        // Check if clicked on a checkbox
        if smartCheckboxes {
            let text = string as NSString
            if charIndex >= 0 && charIndex < text.length {
                let lineRange = text.lineRange(for: NSRange(location: charIndex, length: 0))
                let lineText = text.substring(with: lineRange)
                
                // Square checkboxes: ▢ (empty) <-> ▣ (filled)
                if lineText.hasPrefix("▢ ") {
                    let checkboxRange = NSRange(location: lineRange.location, length: 1)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: checkboxRange, with: "▣")
                        didChangeText()
                        return
                    }
                } else if lineText.hasPrefix("▣ ") {
                    let checkboxRange = NSRange(location: lineRange.location, length: 1)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: checkboxRange, with: "▢")
                        didChangeText()
                        return
                    }
                }
                // Circle checkboxes: ○ (empty) <-> ● (filled)
                else if lineText.hasPrefix("○ ") {
                    let checkboxRange = NSRange(location: lineRange.location, length: 1)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: checkboxRange, with: "●")
                        didChangeText()
                        return
                    }
                } else if lineText.hasPrefix("● ") {
                    let checkboxRange = NSRange(location: lineRange.location, length: 1)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: checkboxRange, with: "○")
                        didChangeText()
                        return
                    }
                }
                // Legacy text checkboxes
                else if lineText.hasPrefix("[ ] ") {
                    let checkboxRange = NSRange(location: lineRange.location, length: 3)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: checkboxRange, with: "[x]")
                        didChangeText()
                        return
                    }
                } else if lineText.hasPrefix("[x] ") || lineText.hasPrefix("[X] ") {
                    let checkboxRange = NSRange(location: lineRange.location, length: 3)
                    if let textStorage = textStorage {
                        textStorage.replaceCharacters(in: checkboxRange, with: "[ ]")
                        didChangeText()
                        return
                    }
                }
            }
        }
        
        super.mouseDown(with: event)
    }
}

// MARK: - Status Bar View

struct StatusBarView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @ObservedObject var noteManager: NoteManager
    
    var body: some View {
        HStack(spacing: 16) {
            Spacer()
            
            // Clickable count (toggles between words/characters/lines)
            Button(action: {
                noteManager.toggleCountMode()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: countIcon)
                        .font(.system(size: 11))
                    Text("\(noteManager.currentCount) \(noteManager.countMode.label)")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(themeManager.secondaryTextColor)
            }
            .buttonStyle(.plain)
            
            Text("|")
                .foregroundColor(themeManager.secondaryTextColor.opacity(0.5))
            
            // Clickable time (toggles between elapsed/created/modified)
            Button(action: {
                noteManager.toggleTimeDisplayMode()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: timeIcon)
                        .font(.system(size: 11))
                    Text(timeText)
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(themeManager.secondaryTextColor)
            }
            .buttonStyle(.plain)
            
            Spacer()
        }
        .padding(.vertical, 12)
        .padding(.bottom, 4)
    }
    
    private var countIcon: String {
        switch noteManager.countMode {
        case .words: return "doc.text"
        case .characters: return "character.cursor.ibeam"
        case .lines: return "text.alignleft"
        }
    }
    
    private var timeIcon: String {
        switch noteManager.timeDisplayMode {
        case .elapsed: return "clock"
        case .created: return "calendar.badge.plus"
        case .modified: return "calendar.badge.clock"
        }
    }
    
    private var timeText: String {
        switch noteManager.timeDisplayMode {
        case .elapsed:
            return formatTime(noteManager.elapsedSeconds)
        case .created:
            return "Created " + formatDate(noteManager.createdDate)
        case .modified:
            return "Modified " + formatDate(noteManager.modifiedDate)
        }
    }
    
    private func formatTime(_ seconds: Int) -> String {
        if seconds < 60 {
            return "\(seconds) secs"
        } else if seconds < 3600 {
            let mins = seconds / 60
            let secs = seconds % 60
            return "\(mins) min \(secs) secs"
        } else {
            let hours = seconds / 3600
            let mins = (seconds % 3600) / 60
            return "\(hours) hr \(mins) min"
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(date) {
            formatter.dateFormat = "h:mm a"
            return "today at " + formatter.string(from: date)
        } else if calendar.isDateInYesterday(date) {
            formatter.dateFormat = "h:mm a"
            return "yesterday at " + formatter.string(from: date)
        } else {
            formatter.dateFormat = "MMM d, yyyy"
            return formatter.string(from: date)
        }
    }
}

// MARK: - Sidebar View

struct SidebarView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @ObservedObject var notesLibrary: NotesLibrary
    var onSelectNote: (URL) -> Void
    var onClose: () -> Void
    var activeFileURL: URL?
    
    var body: some View {
        VStack(spacing: 0) {
            // Minimal header
            HStack {
                Text("Notes")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(themeManager.secondaryTextColor)
                
                Spacer()
                
                Button(action: { notesLibrary.loadSavedNotes() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .foregroundColor(themeManager.secondaryTextColor.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 60)
            .padding(.bottom, 16)
            
            // Notes list
            if notesLibrary.savedNotes.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No saved notes")
                        .font(.system(size: 12))
                        .foregroundColor(themeManager.secondaryTextColor.opacity(0.6))
                    Spacer()
                }
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        ForEach(notesLibrary.savedNotes) { note in
                            NoteListItem(
                                note: note,
                                isActive: activeFileURL == note.url,
                                onSelect: { onSelectNote(note.url) },
                                onRename: { newName in
                                    _ = notesLibrary.renameNote(at: note.url, newName: newName)
                                }
                            )
                        }
                    }
                }
            }
            
            Spacer()
        }
        .frame(maxHeight: .infinity)
        .background(themeManager.backgroundColor)
    }
}

struct NoteListItem: View {
    @EnvironmentObject var themeManager: ThemeManager
    @EnvironmentObject var notesLibrary: NotesLibrary
    let note: SavedNote
    var isActive: Bool = false
    var onSelect: () -> Void
    var onRename: (String) -> Void
    @State private var isHovered = false
    @State private var showingRenameAlert = false
    @State private var showingDeleteConfirmation = false
    @State private var newName = ""
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(note.name)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(themeManager.textColor)
                        .lineLimit(1)
                    
                    if !note.preview.isEmpty {
                        Text(note.preview)
                            .font(.system(size: 10))
                            .foregroundColor(themeManager.secondaryTextColor.opacity(0.7))
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                if isHovered {
                    Button(action: { showingDeleteConfirmation = true }) {
                        Image(systemName: "trash")
                            .font(.system(size: 10, weight: .regular))
                            .foregroundColor(themeManager.secondaryTextColor.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            isActive ? themeManager.accentColor.opacity(0.12) : 
            (isHovered ? themeManager.secondaryTextColor.opacity(0.05) : Color.clear)
        )
        .onHover { hovering in
            isHovered = hovering
        }
        .contextMenu {
            Button("Open") {
                onSelect()
            }
            
            Button("Rename...") {
                newName = note.name
                showingRenameAlert = true
            }
            
            Divider()
            
            Button("Delete") {
                showingDeleteConfirmation = true
            }
            
            Divider()
            
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([note.url])
            }
        }
        .confirmationDialog("Delete '\(note.name)'?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                notesLibrary.deleteNote(at: note.url)
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This action cannot be undone.")
        }
        .alert("Rename Note", isPresented: $showingRenameAlert) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) { }
            Button("Rename") {
                if !newName.isEmpty {
                    onRename(newName)
                }
            }
        } message: {
            Text("Enter a new name for this note.")
        }
    }
}

// MARK: - Keyboard Shortcuts View

struct ShortcutsView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) var dismiss
    
    let shortcuts = [
        ("File", [
            ("New Window", "⌘N"),
            ("New Tab", "⌘T"),
            ("Next Tab", "⌃⇥"),
            ("Close Tab", "⌘W"),
            ("Open...", "⌘O"),
            ("Save", "⌘S"),
            ("Save As...", "⇧⌘S")
        ]),
        ("View", [
            ("Toggle Sidebar", "⌘B"),
            ("Toggle Theme", "⇧⌘T"),
            ("Float on Top", "⇧⌘F")
        ]),
        ("Format", [
            ("Toggle Bullet Point", "⇧⌘8"),
            ("Toggle Numbered List", "⇧⌘7"),
            ("Move Line Up", "⌥↑"),
            ("Move Line Down", "⌥↓"),
            ("Copy Line Up", "⇧⌥↑"),
            ("Copy Line Down", "⇧⌥↓"),
            ("Increase Text Size", "⌘+"),
            ("Decrease Text Size", "⌘-"),
            ("Reset Text Size", "⌘0")
        ]),
        ("Help", [
            ("Keyboard Shortcuts", "⌘/")
        ])
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Keyboard Shortcuts")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(themeManager.textColor)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(themeManager.secondaryTextColor)
                }
                .buttonStyle(.plain)
            }
            .padding(20)
            .background(themeManager.backgroundColor)
            
            Divider()
                .background(themeManager.secondaryTextColor.opacity(0.2))
            
            // Shortcuts List
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(shortcuts, id: \.0) { section in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(section.0)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(themeManager.secondaryTextColor)
                                .textCase(.uppercase)
                                .tracking(0.5)
                            
                            VStack(spacing: 8) {
                                ForEach(section.1, id: \.0) { shortcut in
                                    HStack {
                                        Text(shortcut.0)
                                            .font(.system(size: 14))
                                            .foregroundColor(themeManager.textColor)
                                        Spacer()
                                        Text(shortcut.1)
                                            .font(.system(size: 13, design: .monospaced))
                                            .foregroundColor(themeManager.secondaryTextColor)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(themeManager.secondaryTextColor.opacity(0.1))
                                            .cornerRadius(4)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(themeManager.backgroundColor)
        }
        .frame(width: 500, height: 600)
        .background(themeManager.backgroundColor)
        .preferredColorScheme(themeManager.currentTheme.colorScheme)
    }
}
