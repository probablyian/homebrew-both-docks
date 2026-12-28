import CoreGraphics
import Testing

@testable import BothDocksCore

// Cocoa coordinates (origin bottom-left): a laptop display with a wider one stacked above it.
private let laptop = CGRect(x: 0, y: 0, width: 2056, height: 1329)
private let external = CGRect(x: -709, y: 1329, width: 3360, height: 1890)
private let stacked = [laptop, external]

private func tile(_ bundleID: String?, _ url: String?) -> [String: Any] {
    var data: [String: Any] = [:]
    if let bundleID { data["bundle-identifier"] = bundleID }
    if let url { data["file-data"] = ["_CFURLString": url] }
    return ["tile-type": "file-tile", "tile-data": data]
}

@Suite struct PinnedApps {
    @Test func readsAppsFromFileURLs() {
        let value = [
            tile("com.brave.Browser", "file:///Applications/Brave%20Browser.app/"),
            tile("com.apple.mail", "file:///System/Applications/Mail.app/"),
        ]
        #expect(pinnedApps(fromPersistentApps: value) == [
            DockApp(bundleID: "com.brave.Browser", path: "/Applications/Brave Browser.app"),
            DockApp(bundleID: "com.apple.mail", path: "/System/Applications/Mail.app"),
        ])
    }

    @Test func readsPlainPaths() {
        let value = [tile("com.tinyspeck.slackmacgap", "/Applications/Slack.app")]
        #expect(pinnedApps(fromPersistentApps: value) == [DockApp(bundleID: "com.tinyspeck.slackmacgap", path: "/Applications/Slack.app")])
    }

    @Test func skipsTilesWithoutAFileOrBundleID() {
        let value = [
            tile(nil, nil),
            tile("com.example.NoFile", nil),
            tile(nil, "file:///Applications/NoID.app/"),
            tile("com.tinyspeck.slackmacgap", "file:///Applications/Slack.app/"),
        ]
        #expect(pinnedApps(fromPersistentApps: value).map(\.bundleID) == ["com.tinyspeck.slackmacgap"])
    }

    @Test func missingPreferenceGivesNoApps() {
        #expect(pinnedApps(fromPersistentApps: nil) == [])
    }
}

@Suite struct Items {
    private let finder = DockApp(bundleID: "com.apple.finder", path: "/System/Library/CoreServices/Finder.app")
    private let slack = DockApp(bundleID: "com.tinyspeck.slackmacgap", path: "/Applications/Slack.app")
    private let mail = DockApp(bundleID: "com.apple.mail", path: "/System/Applications/Mail.app")
    private let xcode = DockApp(bundleID: "com.apple.dt.Xcode", path: "/Applications/Xcode.app")

    @Test func finderComesFirstThenPinnedThenOtherRunningApps() {
        let items = dockItems(finder: finder, pinned: [slack, mail], running: [xcode, mail, finder])
        #expect(items == [
            DockItem(app: finder, isRunning: true),
            DockItem(app: slack, isRunning: false),
            DockItem(app: mail, isRunning: true),
            DockItem(app: xcode, isRunning: true),
        ])
    }

    @Test func anAppRunningTwiceIsListedOnce() {
        let items = dockItems(finder: finder, pinned: [], running: [xcode, xcode])
        #expect(items.map(\.app) == [finder, xcode])
    }

    @Test func aPinnedAppRunningFromAnotherPathIsOneRunningItem() {
        let safariPinned = DockApp(bundleID: "com.apple.Safari", path: "/Applications/Safari.app")
        let safariRunning = DockApp(bundleID: "com.apple.Safari", path: "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app")
        let items = dockItems(finder: finder, pinned: [safariPinned], running: [safariRunning])
        #expect(items == [DockItem(app: finder, isRunning: false), DockItem(app: safariPinned, isRunning: true)])
    }
}

@Suite struct AppleDockLocation {
    // Quartz coordinates (origin top-left), as the window list reports them.
    private let laptopQuartz = CGRect(x: 0, y: 0, width: 2056, height: 1329)
    private let externalQuartz = CGRect(x: -709, y: -1890, width: 3360, height: 1890)

    @Test func theScreenHoldingTheDockWindowHasAppleDock() {
        #expect(hasAppleDock(screen: laptopQuartz, dockWindows: [laptopQuartz]))
    }

    @Test func theOtherScreenDoesNot() {
        #expect(!hasAppleDock(screen: externalQuartz, dockWindows: [laptopQuartz]))
    }

    @Test func aDockStripAlongAnEdgeCountsForItsScreen() {
        let strip = CGRect(x: -709, y: -1200, width: 50, height: 400)
        #expect(hasAppleDock(screen: externalQuartz, dockWindows: [strip]))
        #expect(!hasAppleDock(screen: laptopQuartz, dockWindows: [strip]))
    }

    @Test func noDockWindowMeansNoAppleDock() {
        #expect(!hasAppleDock(screen: laptopQuartz, dockWindows: []))
    }
}

@Suite struct Visibility {
    private func visible(_ x: CGFloat, _ y: CGFloat, on screen: CGRect, screens: [CGRect] = stacked, isVisible: Bool = false) -> Bool {
        dockShouldBeVisible(pointer: CGPoint(x: x, y: y), screen: screen, allScreens: screens, isVisible: isVisible, stripWidth: 60)
    }

    @Test func pointerAtTheLeftEdgeRevealsTheDock() {
        #expect(visible(-709, 2000, on: external))
        #expect(visible(0, 500, on: laptop))
    }

    @Test func pointerAwayFromTheEdgeDoesNotReveal() {
        #expect(!visible(-700, 2000, on: external))
    }

    @Test func pointerOnAnotherScreenDoesNotReveal() {
        // x = 0 is the laptop's left edge, but at this height the pointer is on the external display.
        #expect(!visible(0, 2000, on: laptop))
        #expect(!visible(0, 2000, on: external))
    }

    @Test func aShownDockStaysWhileThePointerIsOverItsStrip() {
        #expect(visible(-660, 2000, on: external, isVisible: true))
        #expect(!visible(-640, 2000, on: external, isVisible: true))
    }

    @Test func anEdgeSharedWithAScreenToTheLeftDoesNotReveal() {
        let left = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let right = CGRect(x: 1000, y: 0, width: 1000, height: 800)
        #expect(!visible(1000, 400, on: right, screens: [left, right]))
        #expect(visible(0, 400, on: left, screens: [left, right]))
    }
}

@Suite struct Placement {
    @Test func theDockSitsOnTheLeftEdgeCenteredVertically() {
        let origin = dockOrigin(panelSize: CGSize(width: 50, height: 300), screen: external)
        let frame = CGRect(origin: origin, size: CGSize(width: 50, height: 300))
        #expect(frame.minX >= external.minX && frame.minX <= external.minX + 8)
        #expect(frame.midY == external.midY)
    }
}
