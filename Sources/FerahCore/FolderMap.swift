import Foundation

/// Disk haritasında bir satır: bir klasörün doğrudan içindeki bir öğe.
public struct FolderEntry: Sendable, Identifiable, Hashable {
    public var url: URL
    public var bytes: Int64
    /// İçine girilebilir mi? (Uygulama paketleri ve diğer paketler dosya gibi davranır.)
    public var isFolder: Bool
    public var files: Int

    public var id: String { url.path }
    public var name: String { url.lastPathComponent }

    public init(url: URL, bytes: Int64, isFolder: Bool, files: Int = 0) {
        self.url = url
        self.bytes = bytes
        self.isFolder = isFolder
        self.files = files
    }
}

/// Bir klasörün içindekileri ölçer: "yer nereye gidiyor?" sorusunun genel cevabı.
public enum FolderMap {
    /// Klasörün doğrudan çocukları (gizliler dahil, sembolik bağlantılar hariç).
    public static func children(of folder: URL) -> [URL] {
        let keys: [URLResourceKey] = [.isSymbolicLinkKey]
        let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [])) ?? []
        return items.filter { (try? $0.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true }
    }

    /// İçine girilebilir bir klasör mü? Paketler (.app, .photoslibrary…) hariç.
    public static func isBrowsableFolder(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]) else { return false }
        return values.isDirectory == true && values.isPackage != true
    }

    /// Çocukları paralel ölçer; her biri bitince `onEntry` çağrılır. İptal edilirse erken döner.
    /// - Parameter width: aynı anda ölçülecek en fazla öğe (diski boğmamak için).
    @discardableResult
    public static func measure(
        _ folder: URL,
        width: Int = 6,
        onEntry: @escaping @Sendable (FolderEntry) async -> Void
    ) async -> [FolderEntry] {
        let urls = children(of: folder)
        var results: [FolderEntry] = []
        await withTaskGroup(of: FolderEntry?.self) { group in
            var iterator = urls.makeIterator()
            func addNext() -> Bool {
                guard let url = iterator.next() else { return false }
                group.addTask(priority: .utility) {
                    guard !Task.isCancelled else { return nil }
                    let summary = SizeCalculator.summary(of: url, isCancelled: { Task.isCancelled })
                    guard !Task.isCancelled else { return nil }
                    return FolderEntry(url: url, bytes: summary.bytes, isFolder: isBrowsableFolder(url), files: summary.files)
                }
                return true
            }
            for _ in 0..<max(1, width) where addNext() {}
            for await entry in group {
                if let entry {
                    results.append(entry)
                    await onEntry(entry)
                }
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }
                _ = addNext()
            }
        }
        return results.sorted { $0.bytes > $1.bytes }
    }

    /// Önbellekteki listeleri bir taşımadan sonra günceller: taşınan öğe kaldırılır,
    /// onu içeren üst klasörlerin boyutundan düşülür.
    public static func applyRemoval(of removed: URL, bytes: Int64, to cache: inout [String: [FolderEntry]]) {
        let path = removed.standardizedFileURL.path
        for (key, entries) in cache {
            var updated: [FolderEntry] = []
            var changed = false
            for var entry in entries {
                let entryPath = entry.url.standardizedFileURL.path
                if entryPath == path {
                    changed = true
                    continue
                }
                if path.hasPrefix(entryPath + "/") {
                    entry.bytes = max(0, entry.bytes - bytes)
                    changed = true
                }
                updated.append(entry)
            }
            if changed { cache[key] = updated }
        }
        cache[path] = nil
    }
}
