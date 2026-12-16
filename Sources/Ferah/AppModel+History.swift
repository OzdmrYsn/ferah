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

    /// Ev klasörünün üst düzeyini günde bir kez arka planda ölçüp kaydeder. En fazla
    /// 10 dakika bekler; yanıt vermeyen klasörler (ör. takılan iCloud Drive) atlanır.
    func recordHomeIfDue() {
        guard !demoMode, !isRecordingHome else { return }
        if let last = history.lastFolderRecord, Date().timeIntervalSince(last) < 20 * 3600 { return }
        isRecordingHome = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        Task.detached(priority: .background) {
            let entries = await FolderMap.measureWithin(home, seconds: 600, width: 2)
            await MainActor.run {
                let model = AppModel.shared
                model.isRecordingHome = false
                model.history.recordFolders(entries, at: Date())
                model.saveHistory()
            }
        }
    }
}
