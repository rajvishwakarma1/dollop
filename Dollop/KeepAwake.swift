import IOKit.pwr_mgt

/// Keeps the screen on. macOS counts the time, so nothing runs in Dollop.
enum KeepAwake {
    private static var request = IOPMAssertionID(0)
    private static var chosen = 0.0

    /// For how many hours. 0 is until switched off, nil is off.
    static var hours: Double? {
        get { IOPMAssertionCopyProperties(request)?.takeRetainedValue() == nil ? nil : chosen }
        set {
            IOPMAssertionRelease(request)
            request = 0
            guard let newValue else { return }
            chosen = newValue
            IOPMAssertionCreateWithDescription(
                kIOPMAssertPreventUserIdleDisplaySleep as CFString, "Keep Awake" as CFString, nil, nil, nil,
                newValue * 3600, kIOPMAssertionTimeoutActionRelease as CFString, &request
            )
        }
    }
}
