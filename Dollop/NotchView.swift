import SwiftUI

enum NotchState { case closed, peek, open }

struct NotchView: View {
    /// The window reaches this far above the screen: a pointer pushed to the top sits exactly on the edge.
    static let overhang: CGFloat = 1
    /// Room on each side of the notch for the cover and the bars.
    private static let wing: CGFloat = 40

    static let pillGap: CGFloat = 2
    /// How close something dragged has to be before the notch leans towards it.
    static let leanDistance: CGFloat = 240

    let screen: NSScreen
    let notch: CGSize
    let isPill: Bool
    let music: Music
    let shelf: Shelf
    let awake: KeepAwake
    let drags: DragWatch
    /// The shelf left the notch and came to the pointer.
    let isCalled: Bool
    @AppStorage("hoverDelay") private var hoverDelay = 0.5
    @AppStorage("usesMusic") private var usesMusic = true
    @AppStorage("usesShelf") private var usesShelf = true
    @AppStorage("usesAwake") private var usesAwake = true
    @State private var ownState = NotchState.closed
    @State private var isDropping = false
    /// How long to keep the screen on.
    @State private var isChoosing = false
    @State private var isFullScreen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            shape.fill(.black)
            if isChoosing {
                AwakeChoices(awake: awake) { isChoosing = false }
                    .offset(y: notch.height)
                    .transition(.opacity)
            } else if hasTrack, showsMusic || state == .open {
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
            if state == .open, showsShelf, !isChoosing {
                ShelfView(shelf: shelf, isDropping: isDropping)
                    .offset(y: notch.height + (hasTrack ? MusicView.compactHeight : 0))
                    .transition(.opacity)
            }
            if state == .open, !isCalled, usesAwake {
                AwakeButton(awake: awake) { isChoosing.toggle() }
                    .frame(height: notch.height)
                    .offset(x: 16)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .overlay {
            // Half of it is cut off by the shape.
            shape.stroke(.white.opacity(showsLine ? 0.2 : 0), lineWidth: 4)
            shape.trim(from: 0, to: showsLine ? awake.part : 0).stroke(.orange, lineWidth: 4)
            // Light on the side of what is coming. Also makes it visible on black.
            shape.stroke(
                RadialGradient(
                    colors: [.white.opacity(0.75), .white.opacity(0.06)],
                    center: UnitPoint(x: 0.5 + lean.direction * 0.3, y: 1), startRadius: 0, endRadius: 110
                ), lineWidth: 3
            )
            .opacity(showsLine ? 0 : lean.pull)
        }
        .clipShape(shape)
        .overlay { if isCalled { RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.2)) } } // black on black would have no edge
        .id(reduceMotion ? layout : nil) // a new identity fades instead of moving
        .opacity(isPill && state == .closed && !showsMusic && !showsLine && lean.pull == 0 ? 0 : 1)
        .padding(.top, Self.overhang + (isPill ? Self.pillGap : 0))
        .background(alignment: .top) {
            // Dragged files only reach a window where something is drawn, however faint.
            if isPill { Color.black.opacity(0.01).frame(height: Self.overhang + Self.pillGap + 2) }
        }
        .contentShape(.rect)
        .background(PointerArea(shelf: shelf, takesDrops: usesShelf) { inside in
            ownState = inside ? (state == .closed ? .peek : state) : .closed
        } onDrag: { inside, isNew in
            ownState = inside ? .open : .closed
            isDropping = inside && isNew
            isChoosing = false
        })
        .offset(x: lean.direction * lean.pull * 12)
        .animation(.spring(duration: 0.35, bounce: 0.15), value: lean)
        .onTapGesture { ownState = .open }
        .contextMenu { SettingsMenu(awake: awake) }
        .task(id: state) {
            if state == .closed { isChoosing = false } else { shelf.tidy() }
            guard state == .peek, hoverDelay > 0 else { return }
            try? await Task.sleep(for: .seconds(hoverDelay))
            if !Task.isCancelled { ownState = .open }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.4, bounce: 0), value: layout)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)) { _ in
            isFullScreen = screen.isShowingFullScreen
        }
        .onAppear { isFullScreen = screen.isShowingFullScreen }
        .onChange(of: isCalled) { ownState = .closed }
        .onChange(of: usesMusic, initial: true) { music.isOn = usesMusic }
        .onChange(of: usesShelf, initial: true) { drags.isOn = usesShelf }
        .onChange(of: usesAwake) { awake.hours = nil }
    }

    private struct Layout: Hashable {
        let state: NotchState, showsMusic: Bool, hasTrack: Bool, showsShelf: Bool, showsLine: Bool
        let isAwake: Bool, isChoosing: Bool
    }

    private var layout: Layout {
        Layout(
            state: state, showsMusic: showsMusic, hasTrack: hasTrack, showsShelf: showsShelf, showsLine: showsLine,
            isAwake: awake.hours != nil, isChoosing: isChoosing
        )
    }

    private struct Lean: Hashable {
        /// From -1, left, to 1, right.
        var direction: CGFloat = 0
        /// From 0, far away, to 1, there.
        var pull: CGFloat = 0
    }

    /// Towards something being dragged.
    private var lean: Lean {
        guard state == .closed, !reduceMotion, !isFullScreen, let pointer = drags.pointer, screen.frame.contains(pointer)
        else { return Lean() }
        let x = pointer.x - screen.frame.midX, y = screen.frame.maxY - notch.height - pointer.y
        let near = max(1 - hypot(max(abs(x) - notch.width / 2, 0), max(y, 0)) / Self.leanDistance, 0)
        return Lean(direction: min(max(x / notch.width, -1), 1), pull: near * near * (3 - 2 * near))
    }

    private var state: NotchState { isCalled ? .open : ownState }
    private var hasTrack: Bool { music.track.title != nil && !isCalled }
    private var showsShelf: Bool { isCalled || isDropping || usesShelf && !shelf.files.isEmpty }

    /// A film in full screen should not have anything moving above it.
    private var showsMusic: Bool { music.isActive && !(isFullScreen && state == .closed) }

    /// The time left to keep the screen on, as a line around the notch.
    private var showsLine: Bool { awake.hours != nil && state != .open && !(isFullScreen && state == .closed) }

    private var size: CGSize {
        guard lean.pull > 0 else { return restingSize }
        let resting = showsMusic || showsLine && !isPill ? restingSize : notch
        return CGSize(width: resting.width + 50 * lean.pull, height: resting.height + 30 * lean.pull)
    }

    private var restingSize: CGSize {
        let wings = showsMusic ? 2 * Self.wing : 0
        return switch state {
        case .closed where showsMusic: CGSize(width: notch.width + wings, height: notch.height + (showsLine ? 3 : 0))
        case .closed where isPill && showsLine: CGSize(width: 120, height: 5)
        case .closed where isPill: CGSize(width: 160, height: 2)
        case .closed where showsLine: CGSize(width: notch.width + 7, height: notch.height + 3)
        case .closed: CGSize(width: notch.width - 2, height: notch.height - 2) // hidden behind the real notch
        case .peek: CGSize(width: notch.width + wings + 28, height: notch.height + 6)
        case .open where isChoosing: CGSize(width: 400, height: notch.height + AwakeChoices.height)
        case .open where !hasTrack && !showsShelf: CGSize(width: awake.hours == nil ? 300 : 400, height: notch.height + 48)
        case .open where !showsShelf: CGSize(width: 400, height: notch.height + MusicView.height)
        case .open: CGSize(width: 400, height: notch.height + (hasTrack ? MusicView.compactHeight : 0) + ShelfView.height)
        }
    }

    private var shape: NotchShape {
        switch state {
        case .closed:
            NotchShape(
                topRadius: max(showsMusic ? 6 : 0, 10 * lean.pull), bottomRadius: isPill ? min(size.height, notch.height) / 2 : 10,
                belly: lean.pull, lowest: 0.5 + lean.direction * 0.2, isPill: isPill
            )
        case .peek: NotchShape(topRadius: 6, bottomRadius: isPill ? size.height / 2 : 12, isPill: isPill)
        case .open: NotchShape(topRadius: 10, bottomRadius: 28, isPill: isPill)
        }
    }
}

/// Reports the pointer and dragged files. `onHover` stays silent while another app is active, which is always the case here.
private struct PointerArea: NSViewRepresentable {
    let shelf: Shelf
    let takesDrops: Bool
    let onHover: (Bool) -> Void
    /// Whether something is being dragged over it, and whether that comes from outside the shelf.
    let onDrag: (_ inside: Bool, _ isNew: Bool) -> Void

    func makeNSView(context: Context) -> AreaView { AreaView() }
    func updateNSView(_ view: AreaView, context: Context) {
        view.area = self
        view.takesDrops = takesDrops
    }

    final class AreaView: NSView {
        var area: PointerArea?
        var takesDrops = false {
            didSet {
                guard takesDrops != oldValue else { return }
                if takesDrops { registerForDraggedTypes(Shelf.types) } else { unregisterDraggedTypes() }
            }
        }

        init() {
            super.init(frame: .zero)
            addTrackingArea(NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
            ))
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
    /// From 0, a straight bottom edge with round corners, to 1, one curve from side to side.
    var belly: CGFloat = 0
    /// Where that curve is lowest, from the left side at 0 to the right side at 1.
    var lowest: CGFloat = 0.5
    @AnimatableIgnored var isPill: Bool

    /// Flares out where it meets the top of the screen, rounded at the bottom. Has no line along the top.
    func path(in rect: CGRect) -> Path {
        let left = rect.minX + (isPill ? 0 : topRadius), right = rect.maxX - (isPill ? 0 : topRadius)
        let radius = isPill ? bottomRadius : topRadius, inset = isPill ? bottomRadius : 0
        let corner = min(bottomRadius, rect.height / 2, (right - left) / 2)
        func grown(to end: CGFloat) -> CGFloat { corner + (end - corner) * belly }
        let toLowest = grown(to: (right - left) * lowest), fromLowest = grown(to: (right - left) * (1 - lowest))
        let tall = grown(to: rect.height - radius)
        let bend = 0.55 + 0.31 * belly // 0.55 is a quarter of a circle, 1 a sharp corner
        return Path { p in
            p.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
            p.addArc(tangent1End: CGPoint(x: left, y: rect.minY), tangent2End: CGPoint(x: left, y: rect.maxY), radius: radius)
            p.addLine(to: CGPoint(x: left, y: rect.maxY - tall))
            p.addCurve(
                to: CGPoint(x: left + toLowest, y: rect.maxY),
                control1: CGPoint(x: left, y: rect.maxY - tall * (1 - bend)), control2: CGPoint(x: left + toLowest * (1 - bend), y: rect.maxY)
            )
            p.addLine(to: CGPoint(x: right - fromLowest, y: rect.maxY))
            p.addCurve(
                to: CGPoint(x: right, y: rect.maxY - tall),
                control1: CGPoint(x: right - fromLowest * (1 - bend), y: rect.maxY), control2: CGPoint(x: right, y: rect.maxY - tall * (1 - bend))
            )
            p.addArc(tangent1End: CGPoint(x: right, y: rect.minY), tangent2End: CGPoint(x: rect.maxX - inset, y: rect.minY), radius: radius)
            p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        }
    }
}
