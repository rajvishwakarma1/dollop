import AppKit
import Observation

/// Files to pick up again later. They stay where they are on disk, and leave the shelf once dropped somewhere else.
@Observable
final class Shelf: NSObject, NSDraggingSource {
    /// Copies of things that have no lasting place on disk, such as a picture dragged from a web page.
    private static let copies = URL.applicationSupportDirectory.appending(path: "Dollop")

    /// The path of each file, and when it was added.
    private var added = UserDefaults.standard.dictionary(forKey: "shelf") as? [String: Date] ?? [:] {
        didSet { UserDefaults.standard.set(added, forKey: "shelf") }
    }

    /// Newest first.
    var files: [URL] { added.sorted { $0.value > $1.value }.map { URL(filePath: $0.key) } }

    override init() {
        super.init()
        tidy()
        // Old copies go now and not when they leave the shelf, because an app may still be reading one.
        let folders = try? FileManager.default.contentsOfDirectory(at: Self.copies, includingPropertiesForKeys: nil)
        for folder in folders ?? [] where !files.contains(where: { $0.path.hasPrefix(folder.path + "/") }) {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    func add(from pasteboard: NSPasteboard) -> Bool {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if !urls.isEmpty {
            urls.reversed().forEach(add)
            return true
        }
        let promises = pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
        for promise in promises {
            guard let folder = try? newFolder() else { return false }
            promise.receivePromisedFiles(atDestination: folder, operationQueue: OperationQueue()) { @Sendable url, error in
                guard error == nil else { return }
                Task { @MainActor in self.add(url) }
            }
        }
        return !promises.isEmpty
    }

    func remove(_ urls: [URL]) {
        let paths = urls.map(\.path)
        added = added.filter { !paths.contains($0.key) }
    }

    /// Lets go of files that are gone from the disk, or have been here for longer than the user wants.
    func tidy() {
        let hours = UserDefaults.standard.double(forKey: "keepHours")
        if hours > 0 {
            for (path, date) in added where date < .now - hours * 3600 {
                added[path] = nil
                if path.hasPrefix(Self.copies.path + "/") { try? FileManager.default.removeItem(atPath: path) }
            }
        }
        added = added.filter { FileManager.default.fileExists(atPath: $0.key) }
    }

    private func add(_ url: URL) {
        var url = url
        // The screenshot thumbnail, for one, hands over a file that is deleted soon after.
        if url.resolvingSymlinksInPath().path.hasPrefix(URL.temporaryDirectory.resolvingSymlinksInPath().path) {
            guard let copy = try? newFolder().appending(path: url.lastPathComponent),
                  (try? FileManager.default.copyItem(at: url, to: copy)) != nil
            else { return }
            url = copy
        }
        added[url.path] = .now
    }

    private func newFolder() throws -> URL {
        let folder = Self.copies.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // MARK: Dragging out

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        [.copy, .move, .link, .generic] // the same choice Finder gives
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        guard !operation.isEmpty else { return }
        remove(session.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] ?? [])
    }
}
