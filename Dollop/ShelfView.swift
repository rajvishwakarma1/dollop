import ImageIO
import SwiftUI

struct ShelfView: View {
    static let height: CGFloat = 72

    let shelf: Shelf
    let isDropping: Bool
    @AppStorage("shareApp") private var shareApp = "AirDrop"
    @State private var copied: [URL]?

    var body: some View {
        HStack(spacing: 4) {
            if shelf.files.isEmpty {
                Text("Drop to keep here")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 2) {
                        if shelf.files.count > 1 { FileTile(files: shelf.files, shelf: shelf) }
                        ForEach(shelf.files, id: \.self) { FileTile(files: [$0], shelf: shelf) }
                    }
                }
                .scrollIndicators(.never)
                VStack(spacing: 0) {
                    if let name = Share.name(of: shareApp) {
                        let hasToPaste = !Share.canOpen(shelf.files, in: shareApp)
                        let isCopied = hasToPaste && copied == shelf.files
                        let icon = shareApp == "AirDrop" ? "dot.radiowaves.left.and.right" : "paperplane"
                        Button(name, systemImage: isCopied ? "checkmark" : icon) {
                            Share.send(shelf.files, to: shareApp)
                            copied = shelf.files
                        }
                        .hint(isCopied ? "Copied. Press ⌘V in \(name)" : hasToPaste ? "Copy for \(name)" : name)
                    }
                    Button("Clear", systemImage: "trash") { shelf.remove(shelf.files) }
                        .hint("Clear")
                }
                .labelStyle(.iconOnly)
                .font(.system(size: 13, weight: .medium))
                .buttonStyle(PressStyle(height: 28))
            }
        }
        .frame(height: 58)
        .overlayPreferenceValue(Hint.self) { HintLabel(hints: $0) }
        .background(.white.opacity(isDropping ? 0.15 : 0), in: .rect(cornerRadius: 12))
        .padding(EdgeInsets(top: 2, leading: 16, bottom: 12, trailing: 18))
    }
}

/// One file, or all of them to drag out together.
private struct FileTile: View {
    let files: [URL]
    let shelf: Shelf
    @AppStorage("shareApp") private var shareApp = "AirDrop"
    @State private var thumbnail: NSImage?

    var body: some View {
        VStack(spacing: 3) {
            Group {
                if files.count > 1 {
                    Image(systemName: "square.stack.3d.up.fill").font(.system(size: 21)).foregroundStyle(.secondary)
                } else if let thumbnail {
                    Image(nsImage: thumbnail).resizable().scaledToFit()
                }
            }
            .frame(width: 38, height: 38)
            Text(files.count > 1 ? "All \(files.count)" : Shelf.name(of: files[0]))
                .font(.system(size: 10))
                .lineLimit(1)
                .truncationMode(Shelf.isClip(files[0]) ? .tail : .middle)
                .frame(width: 62)
                .hint(files.count > 1 ? "Drag all \(files.count)" : Shelf.name(of: files[0]), height: 54)
        }
        .overlay(DragSource(files: files, shelf: shelf))
        .contextMenu {
            if let name = Share.name(of: shareApp) {
                Button(Share.canOpen(files, in: shareApp) ? "Share with \(name)" : "Copy for \(name)") {
                    Share.send(files, to: shareApp)
                }
            }
            Button("Remove") { shelf.remove(files) }
        }
        .task {
            guard files.count == 1 else { return }
            thumbnail = await Self.preview(of: files[0]) ?? NSWorkspace.shared.icon(forFile: files[0].path)
        }
    }

    /// Quick Look would make macOS ask for access to the whole folder the file is in.
    @concurrent nonisolated private static func preview(of file: URL) async -> NSImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 76,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { return nil }
        return NSImage(cgImage: image, size: .zero)
    }
}

/// SwiftUI's `draggable` can't carry several files, or say where they ended up.
private struct DragSource: NSViewRepresentable {
    let files: [URL]
    let shelf: Shelf

    func makeNSView(context: Context) -> SourceView { SourceView() }

    func updateNSView(_ view: SourceView, context: Context) {
        view.files = files
        view.shelf = shelf
    }

    final class SourceView: NSView {
        var files: [URL] = []
        var shelf: Shelf?

        /// Without this the drag never gets here.
        override func mouseDown(with event: NSEvent) {
            guard event.clickCount == 2, files.count == 1 else { return }
            NSWorkspace.shared.open(Shelf.content(of: files[0]) as? URL ?? files[0])
        }

        override func mouseDragged(with event: NSEvent) {
            guard let shelf else { return }
            let items = files.enumerated().map { index, file in
                let item = NSDraggingItem(pasteboardWriter: Shelf.pasteboardItem(for: file))
                let shift = CGFloat(min(index, 3)) * 4
                item.setDraggingFrame(
                    CGRect(x: 12 + shift, y: bounds.height - 38 - shift, width: 38, height: 38),
                    contents: NSWorkspace.shared.icon(forFile: file.path)
                )
                return item
            }
            shelf.dragged = files
            beginDraggingSession(with: items, event: event, source: shelf)
        }
    }
}

/// The full name of whatever is under the pointer. The tooltips of macOS get stuck in an app that is never active.
private struct HintLabel: View {
    let hints: [Hint]
    @State private var pointer: CGPoint?

    var body: some View {
        GeometryReader { proxy in
            // The last one, because files can scroll out of sight behind the buttons.
            let hint = hints.last { hint in
                let label = proxy[hint.label]
                let area = CGRect(x: label.minX, y: label.maxY - hint.height, width: label.width, height: hint.height)
                return pointer.map(area.contains) ?? false
            }
            if let hint {
                let label = proxy[hint.label], limit = proxy.size.width - 44 // up to the buttons
                Text(hint.text)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6))
                    .background(Color(white: 0.22), in: .rect(cornerRadius: 5))
                    .visualEffect { text, own in
                        text.offset(
                            x: max(min(label.midX - own.size.width / 2, limit - own.size.width), 0),
                            y: label.midY - own.size.height / 2
                        )
                    }
                    .frame(maxWidth: limit, alignment: .leading)
            }
        }
        .background(PointerPosition { pointer = $0 })
        .allowsHitTesting(false)
    }
}

private struct Hint: PreferenceKey {
    let text: String
    let label: Anchor<CGRect>
    /// How far up from the bottom of the label the pointer counts.
    let height: CGFloat

    static var defaultValue: [Hint] { [] }
    static func reduce(value: inout [Hint], nextValue: () -> [Hint]) { value += nextValue() }
}

private extension View {
    func hint(_ text: String, height: CGFloat = 28) -> some View {
        anchorPreference(key: Hint.self, value: .bounds) { [Hint(text: text, label: $0, height: height)] }
    }
}

private struct PointerPosition: NSViewRepresentable {
    let onMove: (CGPoint?) -> Void

    func makeNSView(context: Context) -> AreaView { AreaView() }
    func updateNSView(_ view: AreaView, context: Context) { view.onMove = onMove }

    final class AreaView: NSView {
        var onMove: ((CGPoint?) -> Void)?

        init() {
            super.init(frame: .zero)
            clipsToBounds = true // or the visible part is the whole window
            addTrackingArea(NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self
            ))
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override var isFlipped: Bool { true }
        override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
        override func mouseMoved(with event: NSEvent) { onMove?(convert(event.locationInWindow, from: nil)) }
        override func mouseExited(with event: NSEvent) { onMove?(nil) }
    }
}
