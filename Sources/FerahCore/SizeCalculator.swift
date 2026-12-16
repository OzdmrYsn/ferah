import Foundation

/// Klasör boyutlarını diskte kapladıkları gerçek alanla (allocated size) hesaplar.
public enum SizeCalculator {
    public struct Summary: Sendable, Equatable {
        public var bytes: Int64
        public var files: Int
        public var newest: Date?
        /// Okuma tam mı? Klasörün kendisi okunamadıysa ya da içinde geçici bir hata çıktıysa
        /// (ör. takılan iCloud'da EINTR) `false`: boyut eksik, 0 ya da küçük çıkmış olabilir.
        public var isComplete: Bool

        public init(bytes: Int64 = 0, files: Int = 0, newest: Date? = nil, isComplete: Bool = true) {
            self.bytes = bytes
            self.files = files
            self.newest = newest
            self.isComplete = isComplete
        }
    }

    /// Her ölçümde aynı sonucu veren okuma hatası mı (izin yok, dosya ölçüm sırasında silinmiş)?
    /// Bunlar boyutu her gün aynı ölçüde etkiler; geri kalanı (EINTR, zaman aşımı…) geçicidir.
    static func isStableReadError(_ error: Error) -> Bool {
        let ns = error as NSError
        let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError
        let posix = [underlying, ns].compactMap { $0 }.first { $0.domain == NSPOSIXErrorDomain }?.code
        if let posix {
            return [EACCES, EPERM, ENOENT, ENOTDIR, ELOOP].map(Int.init).contains(posix)
        }
        return ns.domain == NSCocoaErrorDomain
            && [NSFileReadNoPermissionError, NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(ns.code)
    }

    private static let keys: [URLResourceKey] = [
        .isRegularFileKey,
        .isSymbolicLinkKey,
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .contentModificationDateKey,
    ]

    /// Bir dosyanın ya da klasörün toplam boyutu. Sembolik bağlantıların hedefi sayılmaz.
    /// - Parameter skipping: içine girilmeyecek klasörlerin tam yolları (macOS korumalı alanlar).
    public static func summary(of url: URL, trackNewest: Bool = false, skipping: Set<String> = [], isCancelled: () -> Bool = { false }) -> Summary {
        let fm = FileManager.default
        var result = Summary()

        guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
            result.isComplete = false
            return result
        }
        if values.isSymbolicLink == true { return result }
        if values.isRegularFile == true {
            result.bytes = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
            result.files = 1
            result.newest = values.contentModificationDate
            return result
        }

        // Hata olsa da sayım sürer; ama klasörün kendisi okunamadıysa ya da geçici bir hata
        // çıktıysa sonuç "eksik" işaretlenir, 0 ya da küçük boyut gerçek sanılmasın.
        let rootPath = url.standardizedFileURL.resolvingSymlinksInPath().path
        let errors = ErrorFlag()
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { failed, error in
                if failed.standardizedFileURL.resolvingSymlinksInPath().path == rootPath || !isStableReadError(error) {
                    errors.raise()
                }
                return true
            }
        ) else {
            result.isComplete = false
            return result
        }

        // Yollar sembolik bağlantı üzerinden de gelebilir (/var → /private/var); ikisini de tanı
        let skipping = skipping.isEmpty ? skipping : skipping.union(skipping.map {
            $0.hasPrefix("/private/") ? String($0.dropFirst("/private".count)) : "/private" + $0
        })
        var counter = 0
        for case let item as URL in enumerator {
            counter += 1
            if counter % 2048 == 0, isCancelled() { break }
            if !skipping.isEmpty, skipping.contains(item.path) {
                enumerator.skipDescendants()
                continue
            }
            guard let v = try? item.resourceValues(forKeys: Set(keys)) else { continue }
            if v.isSymbolicLink == true { continue }
            guard v.isRegularFile == true else { continue }
            result.bytes += Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
            result.files += 1
            if trackNewest, let m = v.contentModificationDate {
                if result.newest == nil || m > result.newest! { result.newest = m }
            }
        }
        if errors.isRaised { result.isComplete = false }
        return result
    }

    /// Hata işleyicisi kaçan bir closure: tek iş parçacığında, sayımla aynı yerde çağrılır.
    private final class ErrorFlag: @unchecked Sendable {
        private(set) var isRaised = false
        func raise() { isRaised = true }
    }

    public static func size(of url: URL) -> Int64 {
        summary(of: url).bytes
    }

    /// Birden çok yolu paralel ölçer.
    public static func sizes(of urls: [URL]) async -> [URL: Int64] {
        await withTaskGroup(of: (URL, Int64).self) { group in
            for url in urls {
                group.addTask(priority: .utility) {
                    (url, SizeCalculator.size(of: url))
                }
            }
            var out: [URL: Int64] = [:]
            for await (url, bytes) in group { out[url] = bytes }
            return out
        }
    }
}
