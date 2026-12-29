import SwiftUI

/// The cup beside the notch, with the time left.
struct AwakeButton: View {
    let awake: KeepAwake
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "cup.and.saucer.fill")
                if let timeLeft = awake.timeLeft { Text(timeLeft).monospacedDigit() }
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(awake.hours == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange))
            .padding(.horizontal, 8) // easier to hit
        }
        .buttonStyle(PressStyle(width: nil))
        .accessibilityLabel("Keep Awake")
        .accessibilityValue(awake.timeLeft ?? "Off")
    }
}

/// For how long.
struct AwakeChoices: View {
    static let height: CGFloat = 52

    let awake: KeepAwake
    let onChoose: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text("Keep Awake")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if awake.hours != nil { choice("Off", nil) }
            ForEach([1.0, 2, 4, 8], id: \.self) { choice("\(Int($0))h", $0) }
            choice("∞", 0)
        }
        .padding(EdgeInsets(top: 2, leading: 24, bottom: 12, trailing: 20))
        .frame(height: Self.height)
    }

    private func choice(_ name: String, _ hours: Double?) -> some View {
        Button {
            awake.hours = hours
            onChoose()
        } label: {
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(hours != nil && awake.hours == hours ? .black : .white)
                .frame(width: 38, height: 28)
                .background(hours != nil && awake.hours == hours ? AnyShapeStyle(.orange) : AnyShapeStyle(.white.opacity(0.14)), in: .capsule)
        }
        .buttonStyle(PressStyle(width: nil))
        .accessibilityLabel(hours == 0 ? "Until I turn it off" : name)
    }
}
