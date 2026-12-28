import CoreGraphics
import Foundation

public struct DockApp: Equatable, Sendable {
    public let bundleID: String
    public let path: String

    public init(bundleID: String, path: String) {
        self.bundleID = bundleID
        self.path = path
    }
}

public struct DockItem: Equatable, Sendable {
    public let app: DockApp
    public let isRunning: Bool

    public init(app: DockApp, isRunning: Bool) {
        self.app = app
        self.isRunning = isRunning
    }
}

/// Apps from the `persistent-apps` value of the `com.apple.dock` preferences.
public func pinnedApps(fromPersistentApps value: Any?) -> [DockApp] {
    let tiles = value as? [[String: Any]] ?? []
    return tiles.compactMap { tile in
        let data = tile["tile-data"] as? [String: Any]
        let file = data?["file-data"] as? [String: Any]
        guard let bundleID = data?["bundle-identifier"] as? String,
            let string = file?["_CFURLString"] as? String,
            let path = string.hasPrefix("file:") ? URL(string: string)?.path : string
        else { return nil }
        return DockApp(bundleID: bundleID, path: path)
    }
}

/// Finder, then the pinned apps, then running apps that aren't pinned: the order Apple's Dock uses.
/// An app is identified by bundle ID, because the same app can run from a different path than it is pinned at.
public func dockItems(finder: DockApp, pinned: [DockApp], running: [DockApp]) -> [DockItem] {
    var apps: [DockApp] = []
    for app in [finder] + pinned + running where !apps.contains(where: { $0.bundleID == app.bundleID }) {
        apps.append(app)
    }
    return apps.map { app in
        DockItem(app: app, isRunning: running.contains { $0.bundleID == app.bundleID })
    }
}

/// Whether one of the Dock's own windows sits on `screen`. Both in Quartz coordinates.
public func hasAppleDock(screen: CGRect, dockWindows: [CGRect]) -> Bool {
    dockWindows.contains { screen.contains(CGPoint(x: $0.midX, y: $0.midY)) }
}

/// Whether the dock on `screen` should show for this pointer position. Cocoa coordinates.
/// A hidden dock appears when the pointer reaches the screen's left edge; a shown one stays
/// while the pointer is within `stripWidth` of that edge. An edge with another screen
/// directly to its left never triggers, because the pointer passes through it.
public func dockShouldBeVisible(
    pointer: CGPoint, screen: CGRect, allScreens: [CGRect], isVisible: Bool, stripWidth: CGFloat
) -> Bool {
    guard screen.contains(pointer) else { return false }
    let beyondEdge = CGPoint(x: screen.minX - 1, y: pointer.y)
    guard !allScreens.contains(where: { $0.contains(beyondEdge) }) else { return false }
    return pointer.x < screen.minX + (isVisible ? stripWidth : 2)
}

/// Where a dock panel of `panelSize` goes on `screen`: against the left edge, centered vertically.
public func dockOrigin(panelSize: CGSize, screen: CGRect) -> CGPoint {
    CGPoint(x: screen.minX + 4, y: screen.midY - panelSize.height / 2)
}
