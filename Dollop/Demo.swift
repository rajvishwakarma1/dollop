import SwiftUI
import UniformTypeIdentifiers

/// Shows what Dollop does, over and over, while its window is the active one.
struct Demo: View {
    private enum Step: CaseIterable { case hello, music, pick, lean, shelf, send, awake }

    private static let notch = CGSize(width: 140, height: 24)

    @State private var step = Step.hello
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appearsActive) private var isActive

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(red: 0.17, green: 0.44, blue: 0.95), Color(red: 0.04, green: 0.25, blue: 0.84)], startPoint: .top, endPoint: .bottom)
            Color.black.opacity(0.15).frame(height: Self.notch.height)
            shape.fill(.black)
                .overlay { shape.stroke(.orange, lineWidth: 4).opacity(step == .awake ? 1 : 0) }
                .overlay { content }
                .clipShape(shape)
                .frame(width: size.width, height: size.height)
                .offset(x: step == .lean ? 6 : 0)
            Image(nsImage: NSWorkspace.shared.icon(for: .pdf)).resizable()
                .frame(width: 34, height: 34)
                .scaleEffect(isHolding ? 1 : 0.6)
                .opacity(isHolding ? 1 : 0)
                .offset(x: pointer.x - 14, y: pointer.y - 16)
            Image(nsImage: NSCursor.arrow.image)
                .offset(x: pointer.x, y: pointer.y)
            Text(caption)
                .font(.headline)
                .foregroundStyle(.white)
                .id(caption)
                .transition(.opacity)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 22)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement()
        .accessibilityLabel("Dollop shows your music in the notch, keeps files, sends them on and keeps the screen on.")
        .task(id: isActive) {
            while isActive, (try? await Task.sleep(for: .seconds(seconds))) != nil {
                let next = Step.allCases.firstIndex(of: step)! + 1
                withAnimation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0)) {
                    step = Step.allCases[next % Step.allCases.count]
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .music:
            HStack {
                RoundedRectangle(cornerRadius: 4).fill(LinearGradient(colors: [.pink, .purple], startPoint: .top, endPoint: .bottom)).frame(width: 16, height: 16)
                Spacer()
                Image(systemName: "waveform").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
            }
            .padding(.horizontal, 14)
            .transition(.opacity)
        case .shelf, .send:
            HStack {
                VStack(spacing: 3) {
                    Image(nsImage: NSWorkspace.shared.icon(for: .pdf)).resizable().frame(width: 34, height: 34)
                    Text("Invoice.pdf").font(.system(size: 9)).foregroundStyle(.white)
                }
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "paperplane").scaleEffect(step == .send ? 1.3 : 1)
                    Image(systemName: "trash")
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
            }
            .padding(EdgeInsets(top: Self.notch.height, leading: 26, bottom: 6, trailing: 26))
            .transition(.opacity)
        case .hello, .pick, .lean, .awake:
            EmptyView()
        }
    }

    private var isHolding: Bool { step == .pick || step == .lean }

    private var seconds: Double {
        switch step {
        case .pick, .lean: 1.1
        case .shelf: 2
        case .hello, .music, .send, .awake: 2.6
        }
    }

    private var caption: String {
        switch step {
        case .hello: "Dollop lives in your notch"
        case .music: "Your music, beside the notch"
        case .pick, .lean: "Drag a file to the notch"
        case .shelf: "It waits there until you need it"
        case .send: "Send it on with one click"
        case .awake: "Keep the screen on for a while"
        }
    }

    /// From the middle of the top edge.
    private var pointer: CGPoint {
        switch step {
        case .hello, .music, .awake: CGPoint(x: 150, y: 130)
        case .pick: CGPoint(x: 110, y: 120)
        case .lean: CGPoint(x: 40, y: 62)
        case .shelf: CGPoint(x: 30, y: 70)
        case .send: CGPoint(x: 122, y: 42)
        }
    }

    private var size: CGSize {
        switch step {
        case .music: CGSize(width: 204, height: 24)
        case .pick: CGSize(width: 146, height: 27)
        case .lean: CGSize(width: 180, height: 48)
        case .shelf, .send: CGSize(width: 300, height: 88)
        case .hello: Self.notch
        case .awake: CGSize(width: 146, height: 27)
        }
    }

    private var shape: NotchShape {
        switch step {
        case .music: NotchShape(topRadius: 5, bottomRadius: 8, isPill: false)
        case .pick: NotchShape(topRadius: 2, bottomRadius: 8, belly: 0.2, isPill: false)
        case .lean: NotchShape(topRadius: 8, bottomRadius: 8, belly: 0.9, lowest: 0.6, isPill: false)
        case .shelf, .send: NotchShape(topRadius: 8, bottomRadius: 22, isPill: false)
        case .hello, .awake: NotchShape(topRadius: 0, bottomRadius: 8, isPill: false)
        }
    }
}
