import Foundation

/// Ferah hiçbir şeyi kalıcı silmez: her şey Çöp Kutusu'na gider ve Finder'dan geri alınabilir.
public enum Trash {
    public struct Outcome: Sendable {
        public var moved: [URL] = []
        public var bytes: Int64 = 0
        public var failures: [(URL, String)] = []
        /// Geri almak için: her öğenin eski yeri ve Çöp Kutusu'ndaki yeni yeri.
        public var restorable: [Restorable] = []

        public init() {}
    }

    /// Çöp Kutusu'ndan eski yerine döndürülebilecek bir öğe.
    public struct Restorable: Sendable, Equatable {
        public var original: URL
        public var inTrash: URL
        /// Taşınırken kazanılan alan (geri alınınca toplamdan düşülür).
        public var bytes: Int64
        /// Çöp Kutusu'ndaki öğenin dosya numarası. Çöp Kutusu boşaltılıp aynı adla başka
        /// bir şey atılırsa yanlış öğeyi geri getirmemek için.
        public var fileNumber: Int?

        public init(original: URL, inTrash: URL, bytes: Int64 = 0, fileNumber: Int? = nil) {
            self.original = original
            self.inTrash = inTrash
            self.bytes = bytes
            self.fileNumber = fileNumber
        }
    }

    static func fileNumber(of url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? NSNumber)?.intValue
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
                var resulting: NSURL?
                try fm.trashItem(at: url, resultingItemURL: &resulting)
                outcome.moved.append(url)
                outcome.bytes += sizes[url] ?? 0
                if let resulting = resulting as URL? {
                    outcome.restorable.append(Restorable(original: url, inTrash: resulting, bytes: sizes[url] ?? 0, fileNumber: fileNumber(of: resulting)))
                }
            } catch {
                outcome.failures.append((url, (error as NSError).localizedDescription))
            }
        }
        return outcome
    }

    /// Taşınan öğeleri eski yerlerine döndürür. Eski yerinde artık bir şey varsa
    /// (ör. araç klasörü yeniden oluşturduysa) o öğeye dokunmaz.
    @discardableResult
    public static func restore(_ items: [Restorable]) -> (restored: Int, skipped: Int, bytes: Int64) {
        let fm = FileManager.default
        var restored = 0
        var skipped = 0
        var bytes: Int64 = 0
        for item in items {
            guard fm.fileExists(atPath: item.inTrash.path), !fm.fileExists(atPath: item.original.path) else {
                skipped += 1
                continue
            }
            // Çöp Kutusu'ndaki öğe, taşıdığımız öğe değilse dokunma
            if let expected = item.fileNumber, fileNumber(of: item.inTrash) != expected {
                skipped += 1
                continue
            }
            do {
                try fm.createDirectory(at: item.original.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.moveItem(at: item.inTrash, to: item.original)
                restored += 1
                bytes += item.bytes
            } catch {
                skipped += 1
            }
        }
        return (restored, skipped, bytes)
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
        let forbiddenPrefixes = ["Library/Keychains/", ".ssh/", ".gnupg/", "Library/Mobile Documents/", ".Trash/"]
        if forbiddenPrefixes.contains(where: { relative.hasPrefix($0) }) { return false }
        // Kişisel veriler, diğer uygulamaların verileri ve bulut klasörleri: içleri dahil.
        // (iPhone yedekleri bilerek hariç: Ferah onları tek tek önerir.)
        let personal = FolderMap.protectedRelativePaths.filter { $0 != "Library/Application Support/MobileSync" && $0 != ".Trash" }
            + ["Library/Preferences", "Library/CloudStorage", "Library/Application Support/iCloud"]
        let lowered = relative.lowercased()
        for protected in personal {
            let p = protected.lowercased()
            if lowered == p || lowered.hasPrefix(p + "/") { return false }
        }
        // Fotoğraflar arşivi ve benzeri kitaplıklar, nerede olursa olsun
        let libraries = [".photoslibrary", ".musiclibrary", ".tvlibrary", ".photolibrary"]
        if relative.split(separator: "/").contains(where: { part in libraries.contains { part.lowercased().hasSuffix($0) } }) {
            return false
        }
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
