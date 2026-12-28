import SwiftUI

enum NotchState { case closed, peek, open }

struct NotchView: View {
    /// The window reaches this far above the screen: a pointer pushed to the top sits exactly on the edge.
    static let overhang: CGFloat = 1
    /// Room on each side of the notch for the cover and the bars.
    private static let wing: CGFloat = 40

    static let pillGap: CGFloat = 2

    let screen: NSScreen
    let notch: CGSize
    let isPill: Bool
    let music: Music
    let shelf: Shelf
    @AppStorage("hoverDelay") private var hoverDelay = 0.5
    @State private var state = NotchState.closed
    @State private var isDropping = false
    @State private var isFullScreen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            shape.fill(.black)
            if hasTrack, showsMusic || state == .open {
                MusicView(music: music, notch: notch, width: size.width, isOpen: state == .open, isCompact: showsShelf)
                    .transition(.opacity)
            } else if state == .open, !showsShelf {
                Text("Dollop")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, notch.height)
                    .transition(.opacity)
            }
            if state == .open, showsShelf {
                ShelfView(shelf: shelf, isDropping: isDropping)
                    .offset(y: notch.height + (hasTrack ? MusicView.compactHeight : 0))
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .id(reduceMotion ? layout : nil) // a new identity fades instead of moving
        .opacity(isPill && state == .closed && !showsMusic ? 0 : 1)
        .padding(.top, Self.overhang + (isPill ? Self.pillGap : 0))
        .background(alignment: .top) {
            // Dragged files only reach a window where something is drawn, however faint.
            if isPill { Color.black.opacity(0.01).frame(height: Self.overhang + Self.pillGap + 2) }
        }
        .contentShape(.rect)
        .background(PointerArea(shelf: shelf) { inside in
            state = inside ? (state == .closed ? .peek : state) : .closed
        } onDrag: { inside, isNew in
            state = inside ? .open : .closed
            isDropping = inside && isNew
        })
        .onTapGesture { state = .open }
        .contextMenu { SettingsMenu() }
        .task(id: state) {
            if state != .closed { shelf.tidy() }
            guard state == .peek, hoverDelay > 0 else { return }
            try? await Task.sleep(for: .seconds(hoverDelay))
            if !Task.isCancelled { state = .open }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.4, bounce: 0), value: layout)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)) { _ in
            isFullScreen = screen.isShowingFullScreen
        }
        .onAppear { isFullScreen = screen.isShowingFullScreen }
    }

    private struct Layout: Hashable { let state: NotchState, showsMusic: Bool, hasTrack: Bool, showsShelf: Bool }

    private var layout: Layout {
        Layout(state: state, showsMusic: showsMusic, hasTrack: hasTrack, showsShelf: showsShelf)
    }

    private var hasTrack: Bool { music.track.title != nil }
    private var showsShelf: Bool { isDropping || !shelf.files.isEmpty }

    /// A film in full screen should not have anything moving above it.
    private var showsMusic: Bool { music.isActive && !(isFullScreen && state == .closed) }

    private var size: CGSize {
        let wings = showsMusic ? 2 * Self.wing : 0
        return switch state {
        case .closed where showsMusic: CGSize(width: notch.width + wings, height: notch.height)
        case .closed where isPill: CGSize(width: 160, height: 2)
        case .closed: CGSize(width: notch.width - 2, height: notch.height - 2) // hidden behind the real notch
        case .peek: CGSize(width: notch.width + wings + 28, height: notch.height + 6)
        case .open where !hasTrack && !showsShelf: CGSize(width: 260, height: notch.height + 48)
        case .open where !showsShelf: CGSize(width: 400, height: notch.height + MusicView.height)
        case .open: CGSize(width: 400, height: notch.height + (hasTrack ? MusicView.compactHeight : 0) + ShelfView.height)
        }
    }

    private var shape: NotchShape {
        switch state {
        case .closed: NotchShape(topRadius: showsMusic ? 6 : 0, bottomRadius: isPill ? size.height / 2 : 10, isPill: isPill)
        case .peek: NotchShape(topRadius: 6, bottomRadius: isPill ? size.height / 2 : 12, isPill: isPill)
        case .open: NotchShape(topRadius: 10, bottomRadius: 28, isPill: isPill)
        }
    }
}

/// Reports the pointer and dragged files. `onHover` stays silent while another app is active, which is always the case here.
private struct PointerArea: NSViewRepresentable {
    let shelf: Shelf
    let onHover: (Bool) -> Void
    /// Whether something is being dragged over it, and whether that comes from outside the shelf.
    let onDrag: (_ inside: Bool, _ isNew: Bool) -> Void

    func makeNSView(context: Context) -> AreaView { AreaView() }
    func updateNSView(_ view: AreaView, context: Context) { view.area = self }

    final class AreaView: NSView {
        var area: PointerArea?

        init() {
            super.init(frame: .zero)
            addTrackingArea(NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
            ))
            registerForDraggedTypes([.fileURL, .URL, .string] + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) })
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func mouseEntered(with event: NSEvent) { area?.onHover(true) }
        override func mouseExited(with event: NSEvent) { area?.onHover(isPointerInside) }

        override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
            let isNew = !(sender.draggingSource is Shelf)
            area?.onDrag(true, isNew)
            return isNew ? .copy : []
        }

        override func draggingExited(_ sender: (any NSDraggingInfo)?) { area?.onDrag(isPointerInside, false) }

        override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
            area?.onDrag(true, false)
            return area?.shelf.add(from: sender.draggingPasteboard) ?? false
        }

        /// Exits also come from a menu closing, or from a drag let go here that wasn't accepted.
        private var isPointerInside: Bool {
            guard let window else { return false }
            return bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        }
    }
}

@Animatable
nonisolated struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat
    @AnimatableIgnored var isPill: Bool

    /// Flares out where it meets the top of the screen, rounded at the bottom.
    func path(in rect: CGRect) -> Path {
        if isPill { return Path(roundedRect: rect, cornerRadius: bottomRadius) }
        let left = rect.minX + topRadius, right = rect.maxX - topRadius
        return Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addArc(tangent1End: CGPoint(x: left, y: rect.minY), tangent2End: CGPoint(x: left, y: rect.maxY), radius: topRadius)
            p.addArc(tangent1End: CGPoint(x: left, y: rect.maxY), tangent2End: CGPoint(x: right, y: rect.maxY), radius: bottomRadius)
            p.addArc(tangent1End: CGPoint(x: right, y: rect.maxY), tangent2End: CGPoint(x: right, y: rect.minY), radius: bottomRadius)
            p.addArc(tangent1End: CGPoint(x: right, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: topRadius)
            p.closeSubpath()
        }
    }
}
