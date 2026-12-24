import AppKit
import SwiftUI

/// Stays at the largest size it needs. Only the shape inside it animates,
/// and clicks on the transparent part go to whatever is behind.
final class NotchPanel: NSPanel {
    private static let size = CGSize(width: 480, height: 200)

    private let music: Music
    private let shelf: Shelf

    init(music: Music, shelf: Shelf) {
        self.music = music
        self.shelf = shelf
        super.init(
            contentRect: CGRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    func place(on screen: NSScreen) {
        let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
        // Without a notch it is a pill that floats in the menu bar.
        var notch = CGSize(width: 100, height: max(menuBar, 24) - 2 * NotchView.pillGap)
        var isPill = true
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            // The menu bar can be a little taller than the notch. Stopping short of it leaves a bright line.
            notch = CGSize(width: screen.frame.width - left.width - right.width, height: max(menuBar, left.height))
            isPill = false
        }
        let view = NotchView(screen: screen, notch: notch, isPill: isPill, music: music, shelf: shelf)
        if let host = contentView as? NSHostingView<NotchView> {
            host.rootView = view
        } else {
            let host = NSHostingView(rootView: view)
            host.safeAreaRegions = []
            host.sizingOptions = []
            contentView = host
        }
        setFrame(
            CGRect(
                x: screen.frame.midX - Self.size.width / 2,
                y: screen.frame.maxY - Self.size.height + NotchView.overhang,
                width: Self.size.width, height: Self.size.height
            ),
            display: true
        )
        orderFrontRegardless()
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

extension NSScreen {
    /// macOS has no public way to ask this, so it comes from a private call that may disappear one day.
    var isShowingFullScreen: Bool {
        typealias Connection = @convention(c) () -> Int32
        typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
        let everywhere = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let connection = dlsym(everywhere, "CGSMainConnectionID"),
              let copySpaces = dlsym(everywhere, "CGSCopyManagedDisplaySpaces"),
              let displayID = cgDirectDisplayID,
              let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue()
        else { return false }
        let id = CFUUIDCreateString(nil, uuid) as String
        let client = unsafeBitCast(connection, to: Connection.self)()
        let spaces = unsafeBitCast(copySpaces, to: CopySpaces.self)(client)?.takeRetainedValue()
        let displays = spaces as? [[String: Any]] ?? []
        // There is only one entry, called "Main", when displays share their Spaces.
        let display = displays.first { $0["Display Identifier"] as? String == id } ?? displays.first
        let space = display?["Current Space"] as? [String: Any]
        return space?["type"] as? Int == 4
    }
}
