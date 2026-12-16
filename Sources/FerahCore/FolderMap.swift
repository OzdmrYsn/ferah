import Foundation

/// Disk haritasında bir satır: bir klasörün doğrudan içindeki bir öğe.
public struct FolderEntry: Sendable, Identifiable, Hashable {
    public var url: URL
    public var bytes: Int64
    /// İçine girilebilir mi? (Uygulama paketleri ve diğer paketler dosya gibi davranır.)
    public var isFolder: Bool
    public var files: Int
    /// macOS'un koruduğu ve Ferah'ın ölçmediği klasör (diğer uygulamaların verileri, Mail…).
    public var isProtected: Bool = false
    /// Henüz ölçülmedi (liste ölçüm sürerken önceden doldurulur).
    public var isPending: Bool = false
    /// Okuma yarım kaldı (ör. takılan iCloud): boyut eksik olabilir, geçmişe yazılmaz.
    public var isIncomplete: Bool = false

    public var id: String { url.path }
    public var name: String { url.lastPathComponent }

    public init(url: URL, bytes: Int64, isFolder: Bool, files: Int = 0, isProtected: Bool = false, isPending: Bool = false, isIncomplete: Bool = false) {
        self.url = url
        self.bytes = bytes
        self.isFolder = isFolder
        self.files = files
        self.isProtected = isProtected
        self.isPending = isPending
        self.isIncomplete = isIncomplete
    }
}

/// Bir klasörün içindekileri ölçer: "yer nereye gidiyor?" sorusunun genel cevabı.
public enum FolderMap {
    /// Okunması macOS'ta izin penceresi açan ya da Tam Disk Erişimi isteyen klasörler.
    /// Ferah bunları ölçmez, haritada "macOS korumalı" olarak gösterir.
    public static let protectedRelativePaths = [
        "Library/Containers", "Library/Group Containers", "Library/Mail", "Library/Messages",
        "Library/Safari", "Library/Suggestions", "Library/Biome", "Library/Metadata/CoreSpotlight",
        "Library/Daemon Containers", "Library/Accounts", "Library/HomeKit", "Library/IdentityServices",
        "Library/Calendars", "Library/Reminders", "Library/Sharing", "Library/Cookies",
        "Library/Application Support/MobileSync", "Library/Application Support/AddressBook",
        "Library/Application Support/CallHistoryDB", "Library/Application Support/com.apple.TCC",
        "Library/Application Support/Knowledge", "Library/PersonalizationPortrait", "Library/Trial",
        "Library/Autosave Information", "Library/Photos", ".Trash",
    ]

    public static func protectedPaths(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Set<String> {
        Set(protectedRelativePaths.map { home.appendingPathComponent($0).path })
    }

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

    /// Yalnızca `stat` ile klasör mü diye bakar. Paket kontrolü (`isPackage`) genişletilmiş
    /// öznitelik okur ve iCloud Drive yanıt vermediğinde takılabilir; liste onu beklemesin.
    static func isDirectoryFast(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// Ölçüm başlamadan gösterilecek satırlar: her çocuk "ölçülüyor" olarak.
    public static func placeholders(for folder: URL) -> [FolderEntry] {
        let skipping = protectedPaths()
        return children(of: folder).map { url in
            skipping.contains(url.path)
                ? FolderEntry(url: url, bytes: 0, isFolder: false, isProtected: true)
                : FolderEntry(url: url, bytes: 0, isFolder: isDirectoryFast(url), isPending: true)
        }
    }

    /// Çocukları paralel ölçer; her biri bitince `onEntry` çağrılır. İptal edilirse erken döner.
    /// - Parameter width: aynı anda ölçülecek en fazla öğe (diski boğmamak için).
    /// - Parameter priority: ölçen alt görevlerin önceliği (günlük arka plan kaydı `.background`).
    @discardableResult
    public static func measure(
        _ folder: URL,
        width: Int = 6,
        priority: TaskPriority = .utility,
        onEntry: @escaping @Sendable (FolderEntry) async -> Void
    ) async -> [FolderEntry] {
        let all = children(of: folder)
        let skipping = protectedPaths()
        var results: [FolderEntry] = []

        // Dosyalar ve korumalı klasörler anında biter; önce onları bildir ki
        // büyük klasörler ölçülürken liste boş kalmasın.
        var urls: [URL] = []
        for url in all {
            if Task.isCancelled { return results }
            if skipping.contains(url.path) {
                let entry = FolderEntry(url: url, bytes: 0, isFolder: false, isProtected: true)
                results.append(entry)
                await onEntry(entry)
            } else if !isDirectoryFast(url) {
                let summary = SizeCalculator.summary(of: url)
                let entry = FolderEntry(url: url, bytes: summary.bytes, isFolder: false, files: summary.files, isIncomplete: !summary.isComplete)
                results.append(entry)
                await onEntry(entry)
            } else {
                urls.append(url)
            }
        }

        await withTaskGroup(of: FolderEntry?.self) { group in
            var iterator = urls.makeIterator()
            func addNext() -> Bool {
                guard let url = iterator.next() else { return false }
                group.addTask(priority: priority) {
                    guard !Task.isCancelled else { return nil }
                    let summary = SizeCalculator.summary(of: url, skipping: skipping, isCancelled: { Task.isCancelled })
                    guard !Task.isCancelled else { return nil }
                    return FolderEntry(url: url, bytes: summary.bytes, isFolder: isBrowsableFolder(url), files: summary.files,
                                       isIncomplete: !summary.isComplete)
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

    /// Klasörü en fazla `seconds` saniye ölçer ve o ana kadar ölçülebilenleri döndürür.
    /// Yanıt vermeyen bir klasör (ör. takılan iCloud Drive) sonucu bekletmez.
    public static func measureWithin(_ folder: URL, seconds: TimeInterval, width: Int = 2) async -> [FolderEntry] {
        await collect(within: seconds) { onEntry in
            _ = await measure(folder, width: width, priority: .background, onEntry: onEntry)
        }
    }

    /// `work`'ün bildirdiği öğeleri toplar; iş bitince ya da süre dolunca döner. İşin
    /// kendisi beklenmez (iptale yanıt vermeyen bir sistem çağrısında takılı olabilir).
    static func collect(
        within seconds: TimeInterval,
        _ work: @escaping @Sendable (_ onEntry: @escaping @Sendable (FolderEntry) async -> Void) async -> Void
    ) async -> [FolderEntry] {
        let collector = EntryCollector()
        let task = Task.detached(priority: .background) {
            await work { await collector.add($0) }
            await collector.finish()
        }
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline, await !collector.isDone {
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        task.cancel()
        return await collector.entries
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

/// Süre sınırlı ölçümün sonuçlarını toplar.
private actor EntryCollector {
    private(set) var entries: [FolderEntry] = []
    private(set) var isDone = false

    func add(_ entry: FolderEntry) { entries.append(entry) }
    func finish() { isDone = true }
}
