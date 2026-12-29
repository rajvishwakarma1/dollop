import AppKit
import Observation

/// Files, links and text to pick up again later. Files stay where they are on disk. Everything leaves the shelf once
/// dropped somewhere else.
@Observable
final class Shelf: NSObject, NSDraggingSource {
    /// Things that have no lasting place on disk, such as a link, or a picture dragged from a web page.
    private static let copies = URL.applicationSupportDirectory.appending(path: "Dollop")

    /// The path of each file, and when it was added.
    private var added = UserDefaults.standard.dictionary(forKey: "shelf") as? [String: Date] ?? [:] {
        didSet { UserDefaults.standard.set(added, forKey: "shelf") }
    }
    /// What it takes.
    static let types: [NSPasteboard.PasteboardType] =
        [.fileURL, .URL, .string] + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) }

    /// What is being dragged out right now.
    var dragged: [URL] = []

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
        if !promises.isEmpty { return true }
        for item in (pasteboard.pasteboardItems ?? []).reversed() {
            if let link = item.string(forType: .URL) {
                let title = item.string(forType: Self.linkTitle) ?? URL(string: link)?.host() ?? link
                keep(try? PropertyListEncoder().encode(["URL": link]), named: title, type: "webloc")
            } else if let text = item.string(forType: .string) {
                keep(Data(text.utf8), named: String(text.prefix(200)), type: "text")
            }
        }
        return true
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

    private func keep(_ data: Data?, named title: String, type: String) {
        var name = title.replacing("/", with: "-").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        while name.utf8.count > 200 { name.removeLast() } // a file name can't be longer than 255
        guard !name.isEmpty, let file = try? newFolder().appending(path: "\(name).\(type)"),
              (try? data?.write(to: file)) != nil
        else { return }
        added[file.path] = .now
    }

    private func newFolder() throws -> URL {
        let folder = Self.copies.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // MARK: Links and text

    private static let linkTitle = NSPasteboard.PasteboardType("public.url-name")

    /// Kept as a small file, but opened, shared and dragged out as the link or the text itself.
    static func isClip(_ file: URL) -> Bool {
        file.path.hasPrefix(copies.path + "/") && ["webloc", "text"].contains(file.pathExtension)
    }

    static func name(of file: URL) -> String {
        (isClip(file) ? file.deletingPathExtension() : file).lastPathComponent
    }

    /// The link or the text, or else the file itself.
    static func content(of file: URL) -> any NSPasteboardWriting {
        guard isClip(file) else { return file as NSURL }
        let link = NSDictionary(contentsOf: file)?["URL"] as? String
        return link.flatMap { NSURL(string: $0) } ?? (try? String(contentsOf: file, encoding: .utf8) as NSString) ?? file as NSURL
    }

    /// Many apps only take a link as text.
    static func pasteboardItem(for file: URL) -> any NSPasteboardWriting {
        let content = content(of: file)
        guard let link = content as? URL, !link.isFileURL else { return content }
        let item = NSPasteboardItem()
        item.setString(link.absoluteString, forType: .URL)
        item.setString(link.absoluteString, forType: .string)
        item.setString(name(of: file), forType: linkTitle)
        return item
    }

    // MARK: Dragging out

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        [.copy, .move, .link, .generic] // the same choice Finder gives
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if !operation.isEmpty { remove(dragged) }
    }
}
