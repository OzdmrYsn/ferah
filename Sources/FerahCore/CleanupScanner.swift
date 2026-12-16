import Foundation

/// Temizlenebilir alanı bulur. Hiçbir şeyi silmez; yalnızca ölçer.
public struct CleanupScanner: Sendable {
    public var home: URL
    public var projectRoots: [URL]
    /// Uygulama önbelleklerinde bu boyutun altındakiler gösterilmez.
    public var minimumCacheBytes: Int64 = 50_000_000
    /// İndirilenler'de bu kadar gündür dokunulmamış dosyalar "eski" sayılır.
    public var oldDownloadDays: Int = 120
    /// Projelerin bu kadar gündür dokunulmamışsa "uykuda" sayılır.
    public var inactiveProjectDays: Int = 30
    /// Proje klasörleri de taransın mı? (Uygulama bunları proje listesinden ayrıca üretir.)
    public var includeProjects = true
    public var now: Date = Date()

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser, projectRoots: [URL]? = nil) {
        self.home = home
        self.projectRoots = projectRoots ?? ProjectScanner.defaultRoots(home: home)
    }

    /// Bütün kaynakları paralel tarar; her bulunan grup `onItem` ile hemen bildirilir.
    public func scan(onItem: @escaping @Sendable (CleanupItem) -> Void) async {
        await withTaskGroup(of: Void.self) { group in
            for rule in CleanupCatalog.rules {
                group.addTask(priority: .utility) {
                    if let item = scanRule(rule) { onItem(item) }
                }
            }
            group.addTask(priority: .utility) {
                for item in await scanAppCaches() { onItem(item) }
            }
            group.addTask(priority: .utility) {
                for item in scanDownloads() { onItem(item) }
            }
            if includeProjects {
                group.addTask(priority: .utility) {
                    for item in await scanProjects() { onItem(item) }
                }
            }
        }
    }

    /// Hepsini toplayıp döndürür (testler ve komut satırı için).
    public func scanAll() async -> [CleanupItem] {
        let box = ItemBox()
        await scan { box.append($0) }
        return box.items.sorted { $0.bytes > $1.bytes }
    }

    // MARK: Kurallar

    public func scanRule(_ rule: CleanupRule) -> CleanupItem? {
        var entries: [CleanupEntry] = []
        let fm = FileManager.default
        for url in rule.urls(home: home) where fm.fileExists(atPath: url.path) {
            if rule.itemizeChildren {
                let children = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
                for child in children {
                    let summary = SizeCalculator.summary(of: child)
                    guard summary.bytes >= 100_000 else { continue }
                    let modified = try? child.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    entries.append(CleanupEntry(url: child, bytes: summary.bytes, modified: modified))
                }
            } else {
                let summary = SizeCalculator.summary(of: url)
                if summary.bytes >= 1_000_000 {
                    entries.append(CleanupEntry(url: url, bytes: summary.bytes))
                }
            }
        }
        guard entries.reduce(0, { $0 + $1.bytes }) >= 1_000_000 else { return nil }
        guard !entries.isEmpty else { return nil }
        if rule.id == "ollama-models", let folder = entries.first?.url {
            let names = OllamaLibrary.modelNames(in: folder)
            if !names.isEmpty { entries[0].label = names.joined(separator: ", ") }
        }
        return CleanupItem(
            id: rule.id,
            title: rule.title,
            detail: rule.detail,
            category: rule.category,
            safety: rule.safety,
            entries: entries,
            bundlePrefixes: rule.bundlePrefixes,
            restore: rule.restore
        )
    }

    // MARK: Uygulama önbellekleri

    public func scanAppCaches() async -> [CleanupItem] {
        let caches = home.appendingPathComponent("Library/Caches", isDirectory: true)
        let children = (try? FileManager.default.contentsOfDirectory(at: caches, includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? []
        let candidates = children.filter { CleanupCatalog.isSuggestableCache($0.lastPathComponent) && ProjectScanner.isDirectory($0) }
        let sizes = await SizeCalculator.sizes(of: candidates)
        var items: [CleanupItem] = []
        for url in candidates {
            let bytes = sizes[url] ?? 0
            guard bytes >= minimumCacheBytes else { continue }
            let name = url.lastPathComponent
            let known = CleanupCatalog.knownCacheNames[name]
            let title = known?.title ?? CacheNaming.displayName(forFolder: name)
            items.append(CleanupItem(
                id: "cache:" + name,
                title: title.localizedCaseInsensitiveContains("önbell") ? title : title + " önbelleği",
                detail: known?.detail ?? "\(title) uygulamasının geçici dosyaları. Uygulama gerektiğinde yeniden oluşturur.",
                category: .apps,
                safety: known?.safety ?? .safe,
                entries: [CleanupEntry(url: url, bytes: bytes)],
                bundlePrefixes: CacheNaming.bundlePrefixes(forFolder: name),
                restore: "Uygulama ihtiyaç duydukça yeniden oluşturur."
            ))
        }
        return items
    }

    // MARK: İndirilenler

    static let installerExtensions: Set<String> = ["dmg", "pkg", "mpkg", "xip", "iso"]
    static let archiveExtensions: Set<String> = ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz"]

    public func scanDownloads() -> [CleanupItem] {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let keys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey, .addedToDirectoryDateKey, .contentAccessDateKey, .isPackageKey]
        guard let children = try? FileManager.default.contentsOfDirectory(at: downloads, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }

        var installers: [CleanupEntry] = []
        var archives: [CleanupEntry] = []
        var old: [CleanupEntry] = []
        let oldLimit = now.addingTimeInterval(-Double(oldDownloadDays) * 86_400)
        let archiveLimit = now.addingTimeInterval(-30 * 86_400)

        for url in children {
            let values = try? url.resourceValues(forKeys: Set(keys))
            let ext = url.pathExtension.lowercased()
            let modified = values?.contentModificationDate
            let added = values?.addedToDirectoryDate
            let accessed = values?.contentAccessDate
            let lastTouch = [modified, added, accessed].compactMap { $0 }.max()

            if Self.installerExtensions.contains(ext) {
                let bytes = SizeCalculator.size(of: url)
                if bytes > 0 { installers.append(CleanupEntry(url: url, bytes: bytes, modified: lastTouch)) }
            } else if Self.archiveExtensions.contains(ext), let lastTouch, lastTouch < archiveLimit {
                let bytes = SizeCalculator.size(of: url)
                if bytes > 0 { archives.append(CleanupEntry(url: url, bytes: bytes, modified: lastTouch)) }
            } else if var lastTouch, lastTouch < oldLimit {
                // Klasörün kendi tarihi içindeki değişiklikleri yansıtmaz: içine de bak
                if values?.isDirectory == true, values?.isPackage != true,
                   let inner = ProjectScanner.newestModification(in: url, excluding: [], depth: 3) {
                    lastTouch = max(lastTouch, inner)
                    if lastTouch >= oldLimit { continue }
                }
                let bytes = SizeCalculator.size(of: url)
                if bytes >= 1_000_000 { old.append(CleanupEntry(url: url, bytes: bytes, modified: lastTouch)) }
            }
        }

        var items: [CleanupItem] = []
        if !installers.isEmpty {
            items.append(CleanupItem(
                id: "downloads:installers",
                title: "Kurulum dosyaları",
                detail: "İndirdiğin .dmg ve .pkg dosyaları. Uygulama kurulduysa bunlara artık gerek yok.",
                category: .downloads, safety: .review, entries: installers,
                restore: "Gerekirse üreticinin sitesinden yeniden indirilebilir."))
        }
        if !archives.isEmpty {
            items.append(CleanupItem(
                id: "downloads:archives",
                title: "Eski arşivler",
                detail: "Bir aydan uzun süredir dokunulmamış .zip ve .rar dosyaları. Çoğu zaten açılmıştır.",
                category: .downloads, safety: .review, entries: archives))
        }
        if !old.isEmpty {
            let months = max(1, oldDownloadDays / 30)
            items.append(CleanupItem(
                id: "downloads:old",
                title: "\(months) aydır açılmamış dosyalar",
                detail: "İndirilenler klasöründe uzun süredir açılmamış dosya ve klasörler. Tek tek göz at.",
                category: .downloads, safety: .review, entries: old))
        }
        return items
    }

    // MARK: Projeler

    public func scanProjects() async -> [CleanupItem] {
        let projects = await ProjectScanner.scan(roots: projectRoots, includeGit: false, measure: true)
        return Self.items(from: projects, inactiveDays: inactiveProjectDays, now: now)
    }

    public static func items(from projects: [Project], inactiveDays: Int, now: Date = Date()) -> [CleanupItem] {
        var sleepingDeps: [CleanupEntry] = []
        var activeDeps: [CleanupEntry] = []
        var builds: [CleanupEntry] = []
        for project in projects {
            let inactive = project.isInactive(days: inactiveDays, now: now)
            for artifact in project.artifacts where artifact.bytes >= 1_000_000 {
                let relative = artifact.url.path.replacingOccurrences(of: project.url.path + "/", with: "")
                let label = project.name + " › " + relative
                let entry = CleanupEntry(url: artifact.url, bytes: artifact.bytes, modified: project.lastActivity, label: label)
                switch artifact.kind {
                case .dependencies:
                    if inactive { sleepingDeps.append(entry) } else { activeDeps.append(entry) }
                case .build:
                    builds.append(entry)
                }
            }
        }
        var items: [CleanupItem] = []
        if !sleepingDeps.isEmpty {
            items.append(CleanupItem(
                id: "projects:sleeping",
                title: "Uykudaki projelerin bağımlılıkları",
                detail: "\(inactiveDays) günden uzun süredir dokunmadığın projelerdeki node_modules ve .venv klasörleri.",
                category: .projects, safety: .safe, entries: sleepingDeps,
                restore: "Projeye döndüğünde npm install (ya da pip install -r requirements.txt) ile geri gelir."))
        }
        if !activeDeps.isEmpty {
            items.append(CleanupItem(
                id: "projects:active",
                title: "Aktif projelerin bağımlılıkları",
                detail: "Son günlerde çalıştığın projelerdeki node_modules ve .venv klasörleri. Silersen bir sonraki çalıştırmada yeniden kurman gerekir.",
                category: .projects, safety: .review, entries: activeDeps,
                restore: "npm install ya da pip install -r requirements.txt"))
        }
        if !builds.isEmpty {
            items.append(CleanupItem(
                id: "projects:builds",
                title: "Derleme çıktıları",
                detail: "dist, out, .next ve benzeri klasörler. İçlerinde paketlenmiş uygulama (.dmg) varsa saklamak isteyebilirsin.",
                category: .projects, safety: .review, entries: builds,
                restore: "npm run build ile yeniden üretilir."))
        }
        return items
    }
}

/// Önbellek klasör adlarını okunur uygulama adlarına çevirir.
public enum CacheNaming {
    public static func displayName(forFolder name: String) -> String {
        // com.spotify.client -> Spotify ; com.adobe.PremierePro.27 -> Premierepro
        let parts = name.split(separator: ".")
        if parts.count >= 3, ["com", "org", "net", "io", "app", "dev", "co"].contains(parts[0].lowercased()) {
            // Sürüm numarası gibi duran son parçaları at
            var useful = parts.dropFirst(2).filter { Int($0) == nil }
            if useful.isEmpty { useful = [parts[1]] }
            let candidate = useful.first.map(String.init) ?? String(parts[1])
            if ["client", "app", "desktop", "mac", "macos", "helper"].contains(candidate.lowercased()) {
                return prettify(String(parts[1]))
            }
            return prettify(candidate)
        }
        return name
    }

    static func prettify(_ word: String) -> String {
        guard let first = word.first else { return word }
        if word.contains(where: { $0.isUppercase }) {
            // PremierePro -> Premiere Pro
            var out = ""
            var previous: Character?
            for ch in word {
                if let p = previous, ch.isUppercase, p.isLowercase { out.append(" ") }
                out.append(ch)
                previous = ch
            }
            return out
        }
        return first.uppercased() + word.dropFirst()
    }

    /// "com.spotify.client" -> ["com.spotify.client"] ; düz adlarda uyarı denetimi yapılmaz.
    public static func bundlePrefixes(forFolder name: String) -> [String] {
        let parts = name.split(separator: ".")
        guard parts.count >= 2 else {
            switch name {
            case "Google": return ["com.google.Chrome"]
            case "ollama": return ["com.electron.ollama", "ai.ollama"]
            case "Firefox": return ["org.mozilla.firefox"]
            default: return []
            }
        }
        return [name]
    }
}

private final class ItemBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [CleanupItem] = []
    func append(_ item: CleanupItem) { lock.lock(); storage.append(item); lock.unlock() }
    var items: [CleanupItem] { lock.lock(); defer { lock.unlock() }; return storage }
}
