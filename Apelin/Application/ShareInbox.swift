import Foundation

/// What the share extension left in the App Group container for Apelin to
/// pick up: `ShareInbox/<batch UUID>/<item UUID>/<file>`.
enum ShareInbox {
    struct Item {
        let batch: UUID
        let id: UUID
        let url: URL
    }

    private static var directory: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.wiki.qaq.apelin")?
            .appendingPathComponent("ShareInbox", isDirectory: true)
    }

    /// Only descends into actual directories, never links supplied by a provider.
    private static func children(_ parent: URL) -> [URL] {
        var info = stat()
        guard lstat(parent.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else { return [] }
        return (try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil)) ?? []
    }

    static func items() -> [Item] {
        guard let directory else { return [] }
        var result: [Item] = []
        for batch in children(directory) {
            guard let batchID = UUID(uuidString: batch.lastPathComponent) else { continue }
            for item in children(batch) {
                guard let id = UUID(uuidString: item.lastPathComponent), let file = children(item).first else { continue }
                var info = stat()
                guard lstat(file.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { continue }
                result.append(Item(batch: batchID, id: id, url: file))
            }
        }
        return result
    }

    /// Removes one imported item from its batch; idempotent after a crash.
    static func acknowledge(_ item: Item) {
        guard let directory else { return }
        let parent = directory.appendingPathComponent(item.batch.uuidString)
        let box = parent.appendingPathComponent(item.id.uuidString)
        for file in children(box) { unlink(file.path) }
        rmdir(box.path)
        rmdir(parent.path)
    }
}
