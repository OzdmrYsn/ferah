import Foundation

/// Ferah hiçbir şeyi kalıcı silmez: her şey Çöp Kutusu'na gider ve Finder'dan geri alınabilir.
public enum Trash {
    public struct Outcome: Sendable {
        public var moved: [URL] = []
        public var bytes: Int64 = 0
        public var failures: [(URL, String)] = []

        public init() {}
    }

    /// Yolları Çöp Kutusu'na taşır. `sizes` verilirse kazanılan alan hesaplanır.
    public static func move(_ urls: [URL], sizes: [URL: Int64] = [:]) -> Outcome {
        var outcome = Outcome()
        let fm = FileManager.default
        for url in urls {
            guard isAllowed(url) else {
                outcome.failures.append((url, "Bu konum korunuyor"))
                continue
            }
            guard fm.fileExists(atPath: url.path) else { continue }
            do {
                try fm.trashItem(at: url, resultingItemURL: nil)
                outcome.moved.append(url)
                outcome.bytes += sizes[url] ?? 0
            } catch {
                outcome.failures.append((url, (error as NSError).localizedDescription))
            }
        }
        return outcome
    }

    /// Asla dokunulmayacak yollar için son savunma hattı.
    public static func isAllowed(_ url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let homePath = home.standardizedFileURL.resolvingSymlinksInPath().path
        guard path.hasPrefix(homePath + "/") else { return false }
        let relative = String(path.dropFirst(homePath.count + 1))
        let forbidden: Set<String> = [
            "Library", "Library/Caches", "Library/Application Support", "Library/Developer", "Library/Logs",
            "Documents", "Downloads", "Desktop", "Movies", "Music", "Pictures", "Applications", ".Trash",
            "Library/Mobile Documents", ".ssh", ".gnupg", "Library/Keychains",
        ]
        if forbidden.contains(relative) { return false }
        let forbiddenPrefixes = ["Library/Keychains/", ".ssh/", ".gnupg/", "Library/Mobile Documents/"]
        if forbiddenPrefixes.contains(where: { relative.hasPrefix($0) }) { return false }
        return true
    }

    public static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
    }

    /// Çöp Kutusu'nun boyutu. İzin yoksa nil.
    public static func size() -> Int64? {
        guard (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil else { return nil }
        return SizeCalculator.size(of: url)
    }
}
