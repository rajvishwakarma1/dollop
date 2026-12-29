import AppKit
import Observation

/// What any app is playing, reported by the helper in NowPlaying.m.
@Observable
final class Music {
    struct Track: Decodable {
        var title: String?
        var artist: String?
        var cover: Data?
        var isPlaying = false
        var canSkip = false
        var canGoBack = false
    }

    enum Command: Int { case playPause = 2, next = 4, previous = 5 }

    private(set) var track = Track()
    private(set) var cover: NSImage?
    /// True while playing and for a moment after, so skipping a song doesn't close the notch.
    private(set) var isActive = false

    /// The helper only runs while this is on.
    @ObservationIgnored var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            listening?.cancel()
            helper?.terminate()
            if isOn { return listening = Task { await keepListening() } }
            settle?.cancel()
            show(Track())
            isActive = false
        }
    }

    @ObservationIgnored private var listening: Task<Void, Never>?
    @ObservationIgnored private var helper: Process?
    @ObservationIgnored private var input: FileHandle?
    @ObservationIgnored private var settle: Task<Void, Never>?
    @ObservationIgnored private var dropCover: Task<Void, Never>?

    init() {
        signal(SIGPIPE, SIG_IGN) // the helper may be gone when a button is pressed
    }

    private func keepListening() async {
        while !Task.isCancelled {
            try? await listen()
            if Task.isCancelled { return }
            update(Track())
            try? await Task.sleep(for: .seconds(30))
        }
    }

    func send(_ command: Command) {
        try? input?.write(contentsOf: Data("\(command.rawValue)\n".utf8))
    }

    private func listen() async throws {
        let helper = Process(), stdin = Pipe(), stdout = Pipe()
        helper.executableURL = URL(filePath: "/usr/bin/perl")
        helper.arguments = [
            "-MDynaLoader", "-e",
            "DynaLoader::dl_install_xsub('main::run', DynaLoader::dl_find_symbol(DynaLoader::dl_load_file($ARGV[0]), 'run')); run()",
            Bundle.main.privateFrameworksPath! + "/NowPlaying.dylib",
        ]
        helper.standardInput = stdin
        helper.standardOutput = stdout
        try helper.run()
        self.helper = helper
        input = stdin.fileHandleForWriting
        for try await line in stdout.fileHandleForReading.bytes.lines {
            try Task.checkCancellation()
            update(try JSONDecoder().decode(Track.self, from: Data(line.utf8)))
        }
    }

    private func update(_ new: Track) {
        settle?.cancel()
        if new.isPlaying {
            show(new)
            isActive = true
            return
        }
        track.isPlaying = false
        if new.title != nil { show(new) }
        settle = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            show(new)
            isActive = false
        }
    }

    private func show(_ new: Track) {
        track = new
        dropCover?.cancel()
        if let data = new.cover {
            cover = NSImage(data: data)
        } else {
            // A new song's cover arrives just after its title.
            dropCover = Task {
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { cover = nil }
            }
        }
    }
}
