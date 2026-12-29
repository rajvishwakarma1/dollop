import Foundation
import IOKit.pwr_mgt

/// Keeps the screen on. Looks at the clock once a minute, and only while there is time to count.
@Observable
final class KeepAwake {
    /// For how many hours. 0 is until switched off, nil is off.
    var hours: Double? { didSet { start() } }
    /// Rounded up, so it starts at "4h" and ends at "1m".
    private var minutesLeft = 0
    @ObservationIgnored private var request = IOPMAssertionID(0)
    @ObservationIgnored private var clock: Task<Void, Never>?

    /// "3h 59m", or nil when off.
    var timeLeft: String? {
        guard let hours else { return nil }
        return hours == 0 ? "∞" : Duration.seconds(minutesLeft * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    /// From 1 down to 0.
    var part: Double {
        guard let hours else { return 0 }
        return hours == 0 ? 1 : Double(minutesLeft) / (hours * 60)
    }

    private func start() {
        clock?.cancel()
        IOPMAssertionRelease(request)
        request = 0
        guard let hours else { return }
        IOPMAssertionCreateWithName(
            kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Keep Awake" as CFString, &request
        )
        guard hours > 0 else { return }
        let end = Date.now + hours * 3600
        minutesLeft = Int(hours * 60)
        clock = Task {
            while !Task.isCancelled, end > .now {
                minutesLeft = Int((end.timeIntervalSinceNow / 60).rounded(.up))
                try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow - Double(minutesLeft - 1) * 60))
            }
            if !Task.isCancelled { self.hours = nil }
        }
    }
}
