import AppKit
import BothDocksCore
import ServiceManagement

private let dockPreferences = "com.apple.dock" as CFString

/// One icon in the dock: opens or brings forward its app when clicked.
final class Tile: NSView {
    private let path: String

    init(item: DockItem, size: CGFloat) {
        path = item.app.path
        super.init(frame: .zero)

        let button = NSButton(image: NSWorkspace.shared.icon(forFile: path), target: self, action: #selector(open))
        button.isBordered = false
        button.imageScaling = .scaleProportionallyUpOrDown
        button.toolTip = (FileManager.default.displayName(atPath: path) as NSString).deletingPathExtension

        let runningDot = NSView()
        runningDot.wantsLayer = true
        runningDot.layer?.backgroundColor = NSColor.labelColor.cgColor
        runningDot.layer?.cornerRadius = 2
        runningDot.isHidden = !item.isRunning

        for view in [button, runningDot] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            runningDot.widthAnchor.constraint(equalToConstant: 4),
            runningDot.heightAnchor.constraint(equalToConstant: 4),
            runningDot.leadingAnchor.constraint(equalTo: leadingAnchor),
            runningDot.centerYAnchor.constraint(equalTo: centerYAnchor),
            button.leadingAnchor.constraint(equalTo: runningDot.trailingAnchor, constant: 3),
            button.trailingAnchor.constraint(equalTo: trailingAnchor),
            button.topAnchor.constraint(equalTo: topAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor),
            button.widthAnchor.constraint(equalToConstant: size),
            button.heightAnchor.constraint(equalToConstant: size),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func open() {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration())
    }
}

/// The dock window: a glass strip of tiles on a screen's left edge.
@MainActor
final class DockPanel {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let stack = NSStackView()

    var width: CGFloat { panel.frame.width }

    init() {
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.allowsToolTipsWhenApplicationIsInactive = true

        stack.orientation = .vertical
        stack.spacing = 4
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 3, bottom: 8, right: 8)

        let glass = NSGlassEffectView()
        glass.cornerRadius = 16
        glass.contentView = stack
        panel.contentView = glass
    }

    func show(_ items: [DockItem], tileSize: CGFloat, on screen: NSScreen) {
        stack.setViews(items.map { Tile(item: $0, size: tileSize) }, in: .top)
        let size = stack.fittingSize
        panel.setFrame(CGRect(origin: dockOrigin(panelSize: size, screen: screen.frame), size: size), display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let dock = DockPanel()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let openAtLoginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleOpenAtLogin), keyEquivalent: "")
    private var shownScreen: NSScreen?
    private var lastEdgeScreen: NSScreen?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "BothDocks")
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(openAtLoginItem)
        menu.addItem(NSMenuItem(title: "Quit BothDocks", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
        statusItem.menu = menu

        let timer = Timer(timeInterval: 0.05, target: self, selector: #selector(followPointer), userInfo: nil, repeats: true)
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(refresh), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(refresh), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
    }

    /// Shows the dock when the pointer reaches the left edge of a screen Apple's Dock isn't on,
    /// and hides it when the pointer moves away.
    @objc private func followPointer() {
        let pointer = NSEvent.mouseLocation
        let screens = NSScreen.screens
        let frames = screens.map(\.frame)
        func wantsDock(_ screen: NSScreen, isVisible: Bool) -> Bool {
            dockShouldBeVisible(pointer: pointer, screen: screen.frame, allScreens: frames, isVisible: isVisible, stripWidth: dock.width + 8)
        }

        if let shown = shownScreen {
            if screens.contains(shown), wantsDock(shown, isVisible: true) { return }
            dock.hide()
            shownScreen = nil
        }

        let edgeScreen = screens.first { wantsDock($0, isVisible: false) }
        defer { lastEdgeScreen = edgeScreen }
        // Look up Apple's Dock only when the pointer arrives at an edge, not on every tick it rests there.
        guard let edgeScreen, edgeScreen != lastEdgeScreen, !appleDockIsOn(edgeScreen) else { return }
        shownScreen = edgeScreen
        refresh()
    }

    @objc private func refresh() {
        guard let shownScreen else { return }
        CFPreferencesAppSynchronize(dockPreferences)
        let tileSize = CFPreferencesCopyAppValue("tilesize" as CFString, dockPreferences) as? CGFloat ?? 48
        dock.show(currentItems(), tileSize: tileSize, on: shownScreen)
    }

    private func currentItems() -> [DockItem] {
        let pinned = pinnedApps(fromPersistentApps: CFPreferencesCopyAppValue("persistent-apps" as CFString, dockPreferences))
        let running = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> DockApp? in
                guard let bundleID = app.bundleIdentifier, let path = app.bundleURL?.path else { return nil }
                return DockApp(bundleID: bundleID, path: path)
            }
        let finder = DockApp(bundleID: "com.apple.finder", path: "/System/Library/CoreServices/Finder.app")
        return dockItems(finder: finder, pinned: pinned, running: running)
    }

    private func appleDockIsOn(_ screen: NSScreen) -> Bool {
        guard let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
            let dockPID = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier
        else { return false }
        let dockLevel = Int(CGWindowLevelForKey(.dockWindow))
        let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] ?? []
        let dockWindows = windows
            .filter { $0[kCGWindowOwnerPID as String] as? pid_t == dockPID && $0[kCGWindowLayer as String] as? Int == dockLevel }
            .compactMap { window in
                (window[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
            }
        return hasAppleDock(screen: CGDisplayBounds(displayID), dockWindows: dockWindows)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        openAtLoginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func toggleOpenAtLogin() {
        let service = SMAppService.mainApp
        try? service.status == .enabled ? service.unregister() : service.register()
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
