import SwiftUI

/// The cover and the bars sit beside the notch, and move into place when it opens.
struct MusicView: View {
    static let height: CGFloat = 112
    /// With files below it, everything fits in one row.
    static let compactHeight: CGFloat = 56

    let music: Music
    let notch: CGSize
    let width: CGFloat
    let isOpen: Bool
    let isCompact: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            if isOpen {
                details.transition(.opacity)
            }
            cover
                .frame(width: coverSize, height: coverSize)
                .clipShape(.rect(cornerRadius: isOpen ? (isCompact ? 8 : 10) : 5))
                .offset(x: isOpen ? 24 : (width - notch.width) / 4 - 7, y: isOpen ? notch.height + 6 : (notch.height - coverSize) / 2)
            Bars(isPlaying: music.track.isPlaying && !reduceMotion)
                .frame(width: Bars.size.width, height: Bars.size.height)
                .offset(
                    x: isOpen ? width - 28 - Bars.size.width : width - (width - notch.width) / 4 - 11,
                    y: (notch.height - Bars.size.height) / 2
                )
                .accessibilityHidden(true)
        }
    }

    private var coverSize: CGFloat { isOpen ? (isCompact ? 44 : 84) : min(20, notch.height - 6) }

    @ViewBuilder private var cover: some View {
        if let image = music.cover {
            Image(nsImage: image).resizable().scaledToFill()
        } else {
            Image(systemName: "music.note")
                .font(.system(size: coverSize * 0.45))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.12))
        }
    }

    /// Text and icons keep their size: animating that costs 50 MB of graphics memory.
    private var details: some View {
        let layout = isCompact ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return layout {
            VStack(alignment: .leading, spacing: 1) {
                Text(music.track.title ?? "")
                    .font(.system(size: 13, weight: .semibold))
                Text(music.track.artist ?? "")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isCompact ? .leading : .topLeading)
            HStack(spacing: isCompact ? 0 : 8) {
                if music.track.canGoBack { button("Previous", "backward.fill", size: 14, .previous) }
                button(
                    music.track.isPlaying ? "Pause" : "Play",
                    music.track.isPlaying ? "pause.fill" : "play.fill", size: 20, .playPause
                )
                if music.track.canSkip { button("Next", "forward.fill", size: 14, .next) }
            }
            .padding(isCompact ? .trailing : .leading, -10)
        }
        .frame(height: coverSize)
        .padding(EdgeInsets(top: notch.height + 6, leading: 24 + coverSize + 12, bottom: 0, trailing: 28))
    }

    private func button(_ name: String, _ symbol: String, size: CGFloat, _ command: Music.Command) -> some View {
        Button(name, systemImage: symbol) { music.send(command) }
            .labelStyle(.iconOnly)
            .font(.system(size: size))
            .contentTransition(.symbolEffect(.replace))
            .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    var width: CGFloat? = 40
    var height: CGFloat = 34

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: width, height: height)
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

/// Dollop moves the bars itself. Core Animation can do it too, but as soon as anything else animates,
/// such as the bars on a second screen, macOS draws at full speed and that costs half a core.
private struct Bars: NSViewRepresentable {
    static let size = CGSize(width: 16, height: 14)

    let isPlaying: Bool

    func makeNSView(context: Context) -> BarsView { BarsView() }
    func updateNSView(_ view: BarsView, context: Context) { view.isPlaying = isPlaying }

    final class BarsView: NSView {
        var isPlaying = false {
            didSet { if isPlaying != oldValue { update() } }
        }

        private var moving: Task<Void, Never>?

        private let bars = (0..<4).map { index in
            let bar = CALayer()
            bar.backgroundColor = .white
            bar.cornerRadius = 1.25
            bar.frame = CGRect(x: CGFloat(index) * 4.5, y: 5.5, width: 2.5, height: 3)
            return bar
        }

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            bars.forEach { layer?.addSublayer($0) }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        private func update() {
            moving?.cancel()
            guard isPlaying else { return bars.forEach { $0.bounds.size.height = 3 } }
            moving = Task { [weak self] in
                while !Task.isCancelled, let self {
                    self.move()
                    try? await Task.sleep(for: .seconds(1.0 / 15))
                }
            }
        }

        private func move() {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for (bar, beat) in zip(bars, [0.42, 0.56, 0.48, 0.64]) {
                bar.bounds.size.height = 9 - 5 * cos(CACurrentMediaTime() * .pi / beat)
            }
            CATransaction.commit()
        }
    }
}
