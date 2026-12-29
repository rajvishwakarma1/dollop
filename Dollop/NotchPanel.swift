import AppKit
import SwiftUI

/// Stays at the largest size it needs. Only the shape inside it animates,
/// and clicks on the transparent part go to whatever is behind.
final class NotchPanel: NSPanel {
    private static let size = CGSize(width: 480, height: 200)

    private let music: Music
    private let shelf: Shelf
    private let awake: KeepAwake
    private let drags: DragWatch
    private(set) var home: NSScreen?
    /// Where the shelf is while it is with the pointer instead of in the notch.
    private(set) var spot: CGRect?

    init(music: Music, shelf: Shelf, awake: KeepAwake, drags: DragWatch) {
        self.music = music
        self.shelf = shelf
        self.awake = awake
        self.drags = drags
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
        home = screen
        spot = nil
        show(on: screen)
        setFrame(homeFrame(on: screen), display: true)
        orderFrontRegardless()
    }

    /// The shelf leaves the notch and opens around the pointer.
    func call(to pointer: CGPoint) {
        guard let home, spot == nil else { return }
        let area = home.visibleFrame.insetBy(dx: 210, dy: 50)
        let x = min(max(pointer.x, area.minX), area.maxX), y = min(max(pointer.y, area.minY), area.maxY)
        let spot = CGRect(origin: CGPoint(x: x - Self.size.width / 2, y: y + 44 - Self.size.height), size: Self.size)
        self.spot = spot
        show(on: home)
        fly(to: spot)
    }

    func goHome() {
        guard let home, spot != nil else { return }
        spot = nil
        show(on: home)
        fly(to: homeFrame(on: home))
    }

    private func fly(to frame: CGRect) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.35
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            animator().setFrame(frame, display: true)
        }
    }

    private func homeFrame(on screen: NSScreen) -> CGRect {
        CGRect(
            x: screen.frame.midX - Self.size.width / 2,
            y: screen.frame.maxY - Self.size.height + NotchView.overhang,
            width: Self.size.width, height: Self.size.height
        )
    }

    private func show(on screen: NSScreen) {
        let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
        // Without a notch it is a pill that floats in the menu bar.
        var notch = CGSize(width: 100, height: max(menuBar, 24) - 2 * NotchView.pillGap)
        var isPill = true
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            // The menu bar can be a little taller than the notch. Stopping short of it leaves a bright line.
            notch = CGSize(width: screen.frame.width - left.width - right.width, height: max(menuBar, left.height))
            isPill = false
        }
        if spot != nil {
            notch.height = 10
            isPill = true
        }
        let view = NotchView(
            screen: screen, notch: notch, isPill: isPill, music: music, shelf: shelf, awake: awake, drags: drags,
            isCalled: spot != nil
        )
        if let host = contentView as? NSHostingView<NotchView> {
            host.rootView = view
        } else {
            let host = NSHostingView(rootView: view)
            host.safeAreaRegions = []
            host.sizingOptions = []
            contentView = host
        }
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
