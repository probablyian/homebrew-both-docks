# BothDocks

A Dock for the display macOS leaves without one. macOS shows its Dock on one display at a time. BothDocks adds its own on the other displays, so there is a Dock wherever the pointer is.

## Install

```
brew install --cask probablyian/both-docks/both-docks
```

Needs an Apple silicon Mac with macOS 26 or later.

If macOS blocks the first launch, the build isn't notarized. Go to System Settings > Privacy & Security and choose **Open Anyway**.

Open BothDocks from Applications. To start it automatically, turn on **Open at Login** in its menu bar menu.

`brew upgrade` picks up new versions.

### Build from source

Needs Xcode 26 or later.

```
./build.sh --install   # build, copy to Applications and launch
./build.sh --zip       # build build/BothDocks.zip instead
swift test             # run the tests
```

## Use

- Move the pointer to the left edge of a display that doesn't have Apple's Dock. The dock appears, and hides when the pointer moves away
- It shows Finder, the apps pinned in Apple's Dock and any other running apps, at your Dock's icon size
- Click an app to open it or bring it forward
- The menu bar icon has **Open at Login** and **Quit BothDocks**. There is no Dock icon

## Limits

- Left edge only, and it always hides when the pointer leaves
- No badges, folders, Trash, minimized windows or right-click menus
- An edge with another display directly to its left doesn't show the dock, because the pointer passes through it

## Uninstall

Turn off **Open at Login**, then run `brew uninstall --cask both-docks`. If you built it from source, quit it and delete it from Applications.

## Release a new version

Change the number in `VERSION` and push to `main`. The **Release** workflow tests and builds the app, publishes the `.zip`, and updates the cask.

## Privacy

BothDocks reads Apple's Dock settings, the list of running apps and the position of the Dock's window. It makes no network connections and asks for no permissions.

## License

[MIT](LICENSE). BothDocks is unofficial and not affiliated with Apple.
