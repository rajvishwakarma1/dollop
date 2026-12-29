import AppKit

/// Follows what is dragged anywhere on the screens. macOS only calls while a mouse button is down, so it costs nothing
/// the rest of the time, and it needs no permission.
@Observable
final class DragWatch {
    /// Where the pointer is, while something the shelf takes is dragged near the top of a screen.
    private(set) var pointer: CGPoint?

    @ObservationIgnored var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = isOn ? NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
                self?.follow(event)
            } : nil
        }
    }
    @ObservationIgnored var onShake: (CGPoint) -> Void = { _ in }
    @ObservationIgnored var onMove: (CGPoint) -> Void = { _ in }
    @ObservationIgnored var onEnd: () -> Void = {}

    @ObservationIgnored private var monitor: Any?
    private let pasteboard = NSPasteboard(name: .drag)
    @ObservationIgnored private var lastDrag = 0
    @ObservationIgnored private var isDragging = false
    @ObservationIgnored private var shake = Shake()

    private func follow(_ event: NSEvent) {
        if event.type == .leftMouseDown { lastDrag = pasteboard.changeCount }
        if event.type != .leftMouseDragged {
            guard isDragging else { return }
            isDragging = false
            pointer = nil
            onEnd()
            return
        }
        if !isDragging {
            // Selecting text or moving a window doesn't touch this pasteboard.
            guard pasteboard.changeCount != lastDrag else { return }
            lastDrag = pasteboard.changeCount
            isDragging = pasteboard.availableType(from: Shelf.types) != nil
            shake = Shake()
        }
        guard isDragging else { return }
        let point = NSEvent.mouseLocation
        let isNear = NSScreen.screens.contains { $0.frame.contains(point) && $0.frame.maxY - point.y < NotchView.leanDistance * 1.5 }
        if isNear || pointer != nil { pointer = isNear ? point : nil }
        onMove(point)
        if shake.isShaken(at: point.x, time: event.timestamp) { onShake(CGPoint(x: shake.middle, y: point.y)) }
    }
}

/// Three quick turns, left and right.
nonisolated struct Shake {
    private var edge: CGFloat?
    private var direction: CGFloat = 0
    private var turns: [TimeInterval] = []
    private var lastTurn: CGFloat = 0
    private(set) var middle: CGFloat = 0

    mutating func isShaken(at x: CGFloat, time: TimeInterval) -> Bool {
        let end = edge ?? x, moved = x - end
        if edge == nil || moved * direction > 0 { edge = x }
        guard abs(moved) > 30, moved * direction <= 0 else { return false }
        if direction != 0 { turns = turns.filter { time - $0 < 0.6 } + [time] }
        middle = (lastTurn + end) / 2
        lastTurn = end
        direction = moved > 0 ? 1 : -1
        edge = x
        guard turns.count >= 3 else { return false }
        turns = []
        return true
    }
}
