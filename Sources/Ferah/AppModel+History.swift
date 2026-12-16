import FerahCore
import Foundation

/// "Ne büyüdü?": boyut geçmişinin kaydı ve saklanması. Kayıt yalnızca bu Mac'te tutulur.
extension AppModel {
    static var historyURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Ferah", isDirectory: true)
            .appendingPathComponent("history.json")
    }

    /// Yazmalar sırayla yapılsın: eski bir kayıt yenisinin üstüne yazılmasın.
    nonisolated static let historyQueue = DispatchQueue(label: "com.ozdmrysn.ferah.history", qos: .utility)

    /// Kayıtlı geçmişi okur; dosya yoksa ya da bozuksa boş geçmişle başlar.
    func loadHistory() {
        guard !demoMode else { return }
        guard let data = try? Data(contentsOf: Self.historyURL), var loaded = SizeHistory.decode(data) else { return }
        loaded.prune(now: Date())
        history = loaded
    }

    func saveHistory() {
        guard !demoMode else { return }
        history.prune(now: Date())
        guard let data = try? history.encoded() else { return }
        let url = Self.historyURL
        Self.historyQueue.async {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Ayarlar'dan: geçmişi bellekten ve diskten siler.
    func clearHistory() {
        history = SizeHistory()
        guard !demoMode else { return }
        let url = Self.historyURL
        Self.historyQueue.async {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Günlük kayıt

    /// Disk zamanlayıcısından (dakikada bir) çağrılır: elle tarama yapılmasa da önbellekler ve
    /// ev klasörü günde bir kaydedilir. Açılıştaki tarama bitmeden başlamaz; ama 10 dakikadır
    /// süren (takılan) bir tarama ev klasörü kaydını bekletmez.
    func recordDailyIfDue() {
        guard !demoMode else { return }
        if isScanning {
            if let started = scanStartedAt, Date().timeIntervalSince(started) > 600 { recordHomeIfDue() }
            return
        }
        guard lastScan != nil else { return }
        recordHomeIfDue()
        recordCachesIfDue()
    }

    /// Ev klasörünün üst düzeyini arka planda ölçüp kaydeder. En fazla 10 dakika bekler;
    /// yanıt vermeyen ya da yarım okunan klasörler (ör. takılan iCloud Drive) yazılmaz.
    func recordHomeIfDue() {
        guard !demoMode, !isRecordingHome, SizeHistory.isDue(since: history.lastFolderRecord, now: Date()) else { return }
        isRecordingHome = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        Task.detached(priority: .background) {
            let entries = await FolderMap.measureWithin(home, seconds: 600, width: 2)
            await AppModel.shared.recordFolders(entries) { AppModel.shared.isRecordingHome = false }
        }
    }

    /// Son kayıttan bu yana tarama yapılmadıysa önbellekleri arayüze dokunmadan ölçüp kaydeder.
    func recordCachesIfDue() {
        guard !demoMode, !isScanning, !isRecordingCaches,
              SizeHistory.isDue(since: history.lastCacheRecord, now: Date()) else { return }
        isRecordingCaches = true
        var scanner = CleanupScanner(projectRoots: projectRoots)
        scanner.includeProjects = false
        Task.detached(priority: .background) {
            let items = await scanner.scanAll()
            await AppModel.shared.recordCaches(items)
        }
    }

    /// Önbellekleri kaydeder. Geçmişte olmayanların oluşturulma tarihleri ana iş parçacığı
    /// dışında okunur: son kayıttan sonra kurulan bir şey büyüme sayılsın.
    func recordCaches(_ items: [CleanupItem]) {
        guard !demoMode else { return }
        isRecordingCaches = true
        let newPaths = items
            .filter { history.items["cache:" + $0.id] == nil }
            .compactMap(SizeHistory.trackedPath(for:))
        Task.detached(priority: .utility) {
            let created = AppModel.creationDates(of: newPaths)
            await MainActor.run {
                let model = AppModel.shared
                model.history.recordCaches(items, at: Date(), createdAt: { created[$0] })
                model.saveHistory()
                model.isRecordingCaches = false
            }
        }
    }

    /// Ölçülen klasörleri kaydeder; yeni konumların oluşturulma tarihleri ana iş parçacığı
    /// dışında okunur. `done` kayıt yazıldıktan sonra çağrılır.
    func recordFolders(_ entries: [FolderEntry], done: @escaping @MainActor () -> Void = {}) {
        guard !demoMode else { return done() }
        let newPaths = entries
            .filter { !$0.isPending && !$0.isProtected && !$0.isIncomplete && history.items["folder:" + $0.url.path] == nil }
            .map(\.url.path)
        Task.detached(priority: .utility) {
            let created = AppModel.creationDates(of: newPaths)
            await MainActor.run {
                let model = AppModel.shared
                model.history.recordFolders(entries, at: Date(), createdAt: { created[$0] })
                model.saveHistory()
                done()
            }
        }
    }

    nonisolated static func creationDates(of paths: [String]) -> [String: Date] {
        var dates: [String: Date] = [:]
        for path in paths {
            dates[path] = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.creationDateKey]).creationDate
        }
        return dates
    }
}
