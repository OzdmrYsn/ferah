import AppKit
import FerahCore
import Observation
import ServiceManagement
import SwiftUI

enum Section: String, CaseIterable, Identifiable, Hashable {
    case overview, cleanup, largeFiles, folders, projects, ports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Özet"
        case .cleanup: "Temizlik"
        case .largeFiles: "Büyük dosyalar"
        case .folders: "Disk haritası"
        case .projects: "Projeler"
        case .ports: "Çalışan sunucular"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "gauge.with.dots.needle.33percent"
        case .cleanup: "sparkles"
        case .largeFiles: "doc.on.doc"
        case .folders: "chart.bar.doc.horizontal"
        case .projects: "folder.badge.gearshape"
        case .ports: "antenna.radiowaves.left.and.right"
        }
    }
}

/// Uygulamanın tek durum kaynağı.
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    // MARK: Gezinme
    var section: Section = .overview
    var showOnboarding: Bool

    // MARK: Disk
    var disk: DiskInfo?
    var trashBytes: Int64?

    // MARK: Temizlik
    var cleanupItems: [CleanupItem] = []
    var isScanning = false
    var lastScan: Date?
    var selectedPaths: Set<String> = []
    var runningBundleIDs: Set<String> = []
    var lastCleanup: CleanupReport?
    var isCleaning = false
    var cleanupFilter: CleanupCategory?

    // MARK: Projeler
    var projects: [Project] = []
    var isLoadingProjects = false
    var projectsLoadedAt: Date?

    // MARK: Portlar
    var ports: [ListeningPort] = []
    var portsLoadedAt: Date?

    // MARK: Büyük dosyalar
    var largeFiles: [LargeFile] = []
    var isFindingLargeFiles = false
    var largeFilesLoadedAt: Date?

    // MARK: Ne büyüdü?
    var history = SizeHistory()
    @ObservationIgnored var isRecordingHome = false
    @ObservationIgnored var isRecordingCaches = false
    /// Süren taramanın başladığı an: takılan bir tarama günlük kaydı sonsuza dek bekletmesin.
    @ObservationIgnored var scanStartedAt: Date?

    // MARK: Ayarlar
    var settings = Preferences()

    var demoMode = false

    struct CleanupReport: Equatable {
        var bytes: Int64
        var count: Int
        var failures: Int
        var date: Date
        var restorable: [Trash.Restorable] = []
    }

    var isRestoring = false
    /// Geri almanın tamamlanamadığı durumlar için kısa not (Genel bakış'ta gösterilir).
    var restoreNote: String?
    private var rescanWhenDone = false

    /// Tarama sürüyorsa bittiğinde yeniden tarar; sürmüyorsa hemen tarar.
    func rescan() {
        if isScanning { rescanWhenDone = true } else { scan() }
    }

    /// Son temizliği geri alır: taşınanları Çöp Kutusu'ndan eski yerlerine döndürür.
    func undoLastCleanup() {
        guard let report = lastCleanup, !report.restorable.isEmpty, !demoMode, !isRestoring, !isCleaning else { return }
        isRestoring = true
        Task.detached(priority: .userInitiated) {
            let result = Trash.restore(report.restorable)
            await MainActor.run {
                let model = AppModel.shared
                model.isRestoring = false
                model.lastCleanup = nil
                model.settings.totalFreed = max(0, model.settings.totalFreed - result.bytes)
                if result.skipped > 0 {
                    model.restoreNote = result.restored == 0
                        ? "Geri alınamadı: öğeler Çöp Kutusu'nda değil ya da eski yerlerinde yenileri var."
                        : "\(result.restored) öğe geri alındı; \(result.skipped) öğe Çöp Kutusu'nda bulunamadı ya da yerinde yenisi vardı."
                } else {
                    model.restoreNote = nil
                }
                model.refreshDisk()
                model.rescan()
                if model.largeFilesLoadedAt != nil { model.findLargeFiles() }
                model.mapCache = [:]
                if model.section == .folders { model.loadMap() }
                if result.restored > 0 { NSSound(named: "Pop")?.play() }
            }
        }
    }

    // Disk haritası
    var mapPath: [URL] = [FileManager.default.homeDirectoryForCurrentUser]
    var mapCache: [String: [FolderEntry]] = [:]
    var mapLoading: Set<String> = []
    var mapExpected: [String: Int] = [:]
    /// Süren ölçümün başladığı an (yanıt vermeyen klasörleri belirtmek için).
    var mapStartedAt = Date()
    /// Arka planda dosya simgeleri yüklendikçe artar; simge gösteren görünümler yenilenir.
    var iconVersion = 0
    private var mapTask: Task<Void, Never>?
    private var mapGeneration = 0

    /// Ana pencereyi açar; menü çubuğu etiketi tarafından atanır.
    var openMainWindow: (() -> Void)?

    private var portTimer: Timer?
    private var diskTimer: Timer?

    init() {
        showOnboarding = !UserDefaults.standard.bool(forKey: "onboardingDone")
    }

    // MARK: Başlangıç

    func start() {
        guard !demoMode else { return }
        loadHistory()
        refreshDisk()
        diskTimer?.invalidate()
        diskTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshDisk() }
        }
        portTimer?.invalidate()
        portTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshPorts() }
        }
        refreshPorts()
        if !showOnboarding {
            scan()
        }
    }

    func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: "onboardingDone")
        showOnboarding = false
        scan()
    }

    // MARK: Disk

    func refreshDisk() {
        guard !demoMode else { return }
        disk = DiskInfo.current()
        if let disk {
            if history.recordDisk(used: disk.used, at: Date()) { saveHistory() }
            LowSpaceNotifier.shared.check(disk, reclaimable: lastScan == nil ? nil : safeReclaimable)
        }
        recordDailyIfDue()
        Task.detached(priority: .utility) {
            let trash = Trash.size()
            await MainActor.run { AppModel.shared.trashBytes = trash }
        }
    }

    // MARK: Tarama

    var projectRoots: [URL] { settings.projectRoots }

    func scan() {
        guard !isScanning, !demoMode else { return }
        isScanning = true
        scanStartedAt = Date()
        // Proje öğeleri proje listesinden gelir; onları koru, gerisini yeniden tara
        cleanupItems.removeAll { $0.category != .projects }
        refreshRunningApps()
        var scanner = CleanupScanner(projectRoots: projectRoots)
        scanner.inactiveProjectDays = settings.inactiveDays
        scanner.oldDownloadDays = settings.oldDownloadDays
        scanner.includeProjects = false
        let firstScan = lastScan == nil
        let previousSelection = selectedPaths
        loadProjects()
        Task.detached(priority: .userInitiated) {
            await scanner.scan { item in
                Task { @MainActor in
                    AppModel.shared.receive(item, preselect: firstScan, previous: previousSelection)
                }
            }
            await MainActor.run {
                let model = AppModel.shared
                model.isScanning = false
                model.lastScan = Date()
                model.recordCaches(model.cleanupItems)
                model.refreshDisk()  // günlük ev klasörü kaydı da buradan başlar
                // Var olmayan seçimleri temizle
                let valid = Set(model.cleanupItems.flatMap { $0.entries.map(\.id) })
                if !model.isLoadingProjects { model.selectedPaths.formIntersection(valid) }
                if model.rescanWhenDone {
                    model.rescanWhenDone = false
                    model.scan()
                }
            }
        }
    }

    private func receive(_ item: CleanupItem, preselect: Bool, previous: Set<String>) {
        // Tarama sürerken Çöp Kutusu'na taşınanlar geri gelmesin
        var item = item
        item.entries.removeAll { !FileManager.default.fileExists(atPath: $0.url.path) }
        guard !item.entries.isEmpty else { return }
        cleanupItems.removeAll { $0.id == item.id }
        cleanupItems.append(item)
        cleanupItems.sort { $0.bytes > $1.bytes }
        let ids = item.entries.map(\.id)
        if preselect {
            if item.safety == .safe && !isAppRunning(for: item) { selectedPaths.formUnion(ids) }
        } else {
            selectedPaths.formUnion(ids.filter { previous.contains($0) })
        }
    }

    func refreshRunningApps() {
        runningBundleIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    }

    /// Bu öğeyi kullanan uygulama açıksa adını döndürür.
    func runningAppName(for item: CleanupItem) -> String? {
        guard !item.bundlePrefixes.isEmpty else { return nil }
        for app in NSWorkspace.shared.runningApplications {
            guard let id = app.bundleIdentifier else { continue }
            if item.bundlePrefixes.contains(where: { id.hasPrefix($0) }) {
                return app.localizedName ?? id
            }
        }
        return nil
    }

    func isAppRunning(for item: CleanupItem) -> Bool {
        guard !item.bundlePrefixes.isEmpty else { return false }
        return runningBundleIDs.contains { id in item.bundlePrefixes.contains { id.hasPrefix($0) } }
    }

    // MARK: Seçim

    /// Bugüne kadar Çöp Kutusu'na taşınan toplam (demo modunda sabit örnek).
    var totalFreed: Int64 { demoMode ? 18_600_000_000 : settings.totalFreed }

    var totalReclaimable: Int64 { cleanupItems.reduce(0) { $0 + $1.bytes } }

    var safeReclaimable: Int64 {
        cleanupItems.filter { $0.safety == .safe }.reduce(0) { $0 + $1.bytes }
    }

    /// Temizlik listesinde görünen öğeler: kategori filtresi varsa yalnızca o kategori.
    /// Seçim toplamı ve "Çöp Kutusu'na taşı" yalnızca bunlara uygulanır; gizli kalan
    /// seçimler habersizce silinmesin.
    var visibleCleanupItems: [CleanupItem] {
        cleanupItems.filter { cleanupFilter == nil || $0.category == cleanupFilter }
    }

    var selectedBytes: Int64 {
        var total: Int64 = 0
        for item in visibleCleanupItems {
            for entry in item.entries where selectedPaths.contains(entry.id) { total += entry.bytes }
        }
        return total
    }

    var selectedCount: Int {
        visibleCleanupItems.reduce(0) { $0 + $1.entries.filter { selectedPaths.contains($0.id) }.count }
    }

    enum SelectionState { case none, some, all }

    func selectionState(of item: CleanupItem) -> SelectionState {
        let count = item.entries.filter { selectedPaths.contains($0.id) }.count
        if count == 0 { return .none }
        return count == item.entries.count ? .all : .some
    }

    func toggle(_ item: CleanupItem) {
        let ids = item.entries.map(\.id)
        if selectionState(of: item) == .all {
            selectedPaths.subtract(ids)
        } else {
            selectedPaths.formUnion(ids)
        }
    }

    func toggle(_ entry: CleanupEntry) {
        if selectedPaths.contains(entry.id) { selectedPaths.remove(entry.id) } else { selectedPaths.insert(entry.id) }
    }

    func selectSafe() {
        selectedPaths = []
        for item in cleanupItems where item.safety == .safe && !isAppRunning(for: item) {
            selectedPaths.formUnion(item.entries.map(\.id))
        }
    }

    func selectNone() { selectedPaths = [] }

    func bytes(in category: CleanupCategory) -> Int64 {
        cleanupItems.filter { $0.category == category }.reduce(0) { $0 + $1.bytes }
    }

    // MARK: Temizleme

    /// Seçili yolları Çöp Kutusu'na taşır.
    func cleanSelected() {
        guard !isCleaning else { return }
        var urls: [URL] = []
        var sizes: [URL: Int64] = [:]
        for item in visibleCleanupItems {
            for entry in item.entries where selectedPaths.contains(entry.id) {
                urls.append(entry.url)
                sizes[entry.url] = entry.bytes
            }
        }
        guard !urls.isEmpty else { return }
        trash(urls, sizes: sizes)
    }

    func trash(_ urls: [URL], sizes: [URL: Int64]) {
        if demoMode || isCleaning || isRestoring { return }
        isCleaning = true
        Task.detached(priority: .userInitiated) {
            let outcome = Trash.move(urls, sizes: sizes)
            await MainActor.run {
                let model = AppModel.shared
                let movedPaths = Set(outcome.moved.map(\.path))
                model.isCleaning = false
                model.restoreNote = nil
                if !outcome.moved.isEmpty || outcome.failures.count > 0 {
                    // Önceki temizlik hâlâ geri alınabiliyorsa onu kaybetme: birleştir
                    var report = CleanupReport(bytes: outcome.bytes, count: outcome.moved.count, failures: outcome.failures.count, date: Date(), restorable: outcome.restorable)
                    if let previous = model.lastCleanup {
                        report.bytes += previous.bytes
                        report.count += previous.count
                        report.restorable = previous.restorable + report.restorable
                    }
                    model.lastCleanup = report
                }
                model.settings.totalFreed += outcome.bytes
                model.selectedPaths.subtract(movedPaths)
                model.cleanupItems = model.cleanupItems.compactMap { item in
                    var copy = item
                    copy.entries.removeAll { movedPaths.contains($0.id) }
                    return copy.entries.isEmpty ? nil : copy
                }
                model.largeFiles.removeAll { movedPaths.contains($0.id) }
                for url in outcome.moved {
                    FolderMap.applyRemoval(of: url, bytes: sizes[url] ?? 0, to: &model.mapCache)
                }
                model.projects = model.projects.map { project in
                    var p = project
                    p.artifacts.removeAll { movedPaths.contains($0.id) }
                    return p
                }
                model.refreshDisk()
                // Ölçülmekte olan klasör eski boyutlarla bitmesin: yeniden ölç
                if !outcome.moved.isEmpty, !model.mapLoading.isEmpty, model.section == .folders {
                    model.loadMap(force: true)
                }
                if outcome.bytes > 0 {
                    Celebration.notify(bytes: outcome.bytes)
                }
            }
        }
    }

    /// Finder üzerinden Çöp Kutusu'nu boşaltır (kullanıcı onayından sonra çağrılır).
    func emptyTrash() {
        guard !demoMode else { return }
        Task.detached(priority: .userInitiated) {
            let script = NSAppleScript(source: "tell application \"Finder\" to empty trash")
            var error: NSDictionary?
            script?.executeAndReturnError(&error)
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run {
                AppModel.shared.lastCleanup = nil
                AppModel.shared.refreshDisk()
            }
        }
    }

    // MARK: Disk haritası

    var mapFolder: URL { mapPath.last ?? FileManager.default.homeDirectoryForCurrentUser }

    func openMapFolder(_ url: URL) {
        mapPath.append(url)
        loadMap()
    }

    func goToMapLevel(_ index: Int) {
        guard mapPath.indices.contains(index) else { return }
        mapPath = Array(mapPath.prefix(index + 1))
        loadMap()
    }

    func mapUp() {
        guard mapPath.count > 1 else { return }
        mapPath.removeLast()
        loadMap()
    }

    /// Geçerli klasörü ölçer; önbellekte varsa yeniden ölçmez (`force` hariç).
    func loadMap(force: Bool = false) {
        guard !demoMode else { return }
        let folder = mapFolder
        let key = folder.path
        if !force, mapCache[key] != nil || mapLoading.contains(key) { return }
        mapTask?.cancel()
        mapGeneration += 1
        let generation = mapGeneration
        mapLoading = [key]
        mapCache[key] = []
        mapExpected[key] = nil
        mapStartedAt = Date()
        mapTask = Task.detached(priority: .utility) {
            let placeholders = FolderMap.placeholders(for: folder)
            await MainActor.run {
                guard AppModel.shared.mapGeneration == generation else { return }
                AppModel.shared.mapExpected[key] = placeholders.count
                AppModel.shared.mapCache[key] = placeholders
            }
            // Sonuçlar toplanır ve saniyede en fazla beş kez arayüze yazılır;
            // her öğe için ayrı çizim büyük klasörlerde arayüzü yavaşlatıyordu.
            let batcher = EntryBatcher()
            @Sendable func apply(_ batch: [FolderEntry]) async {
                guard !batch.isEmpty else { return }
                await MainActor.run {
                    let model = AppModel.shared
                    guard model.mapGeneration == generation else { return }
                    var list = model.mapCache[key] ?? []
                    var index: [String: Int] = [:]
                    for (i, item) in list.enumerated() { index[item.id] = i }
                    for entry in batch {
                        if let i = index[entry.id] { list[i] = entry } else { list.append(entry) }
                    }
                    model.mapCache[key] = list
                }
            }
            let flusher = Task.detached(priority: .utility) {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                    await apply(await batcher.drain())
                }
            }
            let entries = await FolderMap.measure(folder) { entry in
                await batcher.add(entry)
            }
            flusher.cancel()
            let cancelled = Task.isCancelled
            await MainActor.run {
                let model = AppModel.shared
                guard model.mapGeneration == generation else {
                    // Yerine yenisi başladı; yarım kalan liste önbellekte kalmasın
                    if !model.mapLoading.contains(key), cancelled { model.mapCache[key] = nil }
                    return
                }
                model.mapLoading.remove(key)
                model.mapCache[key] = cancelled ? nil : entries.filter { FileManager.default.fileExists(atPath: $0.url.path) }
                // Ev klasörü ölçüldüyse "Ne büyüdü?" için kaydet (günlük arka plan ölçümünü de erteler)
                if !cancelled, key == FileManager.default.homeDirectoryForCurrentUser.path {
                    model.recordFolders(entries)
                }
            }
        }
    }

    // MARK: Projeler

    func loadProjects() {
        guard !isLoadingProjects, !demoMode else { return }
        isLoadingProjects = true
        let roots = projectRoots
        let inactiveDays = settings.inactiveDays
        let firstLoad = projectsLoadedAt == nil
        let previousSelection = selectedPaths
        Task.detached(priority: .utility) {
            let scanned = await ProjectScanner.scan(roots: roots, includeGit: true, measure: true)
            await MainActor.run {
                let model = AppModel.shared
                // Tarama sürerken Çöp Kutusu'na taşınan klasörler geri gelmesin
                let projects = scanned.map { project in
                    var p = project
                    p.artifacts.removeAll { !FileManager.default.fileExists(atPath: $0.url.path) }
                    return p
                }
                let items = CleanupScanner.items(from: projects, inactiveDays: inactiveDays)
                model.projects = projects
                model.isLoadingProjects = false
                model.projectsLoadedAt = Date()
                model.cleanupItems.removeAll { $0.category == .projects }
                for item in items {
                    model.receive(item, preselect: firstLoad, previous: previousSelection)
                }
            }
        }
    }

    var projectsNeedingAttention: [Project] {
        projects.filter { project in
            guard let git = project.git else { return false }
            return git.changes > 0 || git.untracked > 0 || git.ahead > 0
        }
    }

    // MARK: Portlar

    func refreshPorts() {
        guard !demoMode else { return }
        let roots = projectRoots
        Task.detached(priority: .utility) {
            let ports = PortScanner.scan(projectRoots: roots)
            await MainActor.run {
                if AppModel.shared.ports != ports { AppModel.shared.ports = ports }
                AppModel.shared.portsLoadedAt = Date()
            }
        }
    }

    var devServers: [ListeningPort] { ports.filter(\.looksLikeDevServer) }

    func stop(_ port: ListeningPort, force: Bool = false) {
        guard !demoMode, port.isStoppable else { return }
        Task {
            _ = await PortScanner.stop(pid: port.pid, force: force)
            refreshPorts()
        }
    }

    // MARK: Büyük dosyalar

    func findLargeFiles() {
        guard !isFindingLargeFiles, !demoMode else { return }
        isFindingLargeFiles = true
        let minimum = Int64(settings.largeFileMB) * 1_000_000
        Task.detached(priority: .userInitiated) {
            let files = LargeFileFinder.find(minimumBytes: minimum)
            await MainActor.run {
                AppModel.shared.largeFiles = files.filter { FileManager.default.fileExists(atPath: $0.url.path) }
                AppModel.shared.isFindingLargeFiles = false
                AppModel.shared.largeFilesLoadedAt = Date()
            }
        }
    }
}

/// Kalıcı ayarlar.
struct Preferences {
    private let defaults = UserDefaults.standard

    var projectRoots: [URL] {
        get {
            if let paths = defaults.stringArray(forKey: "projectRoots") {
                return paths.map { URL(fileURLWithPath: $0, isDirectory: true) }
            }
            return ProjectScanner.defaultRoots()
        }
        set { defaults.set(newValue.map(\.path), forKey: "projectRoots") }
    }

    var inactiveDays: Int {
        get { defaults.object(forKey: "inactiveDays") as? Int ?? 30 }
        set { defaults.set(newValue, forKey: "inactiveDays") }
    }

    var oldDownloadDays: Int {
        get { defaults.object(forKey: "oldDownloadDays") as? Int ?? 120 }
        set { defaults.set(newValue, forKey: "oldDownloadDays") }
    }

    var largeFileMB: Int {
        get { defaults.object(forKey: "largeFileMB") as? Int ?? 500 }
        set { defaults.set(newValue, forKey: "largeFileMB") }
    }

    var lowSpaceAlerts: Bool {
        get { defaults.object(forKey: "lowSpaceAlerts") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "lowSpaceAlerts") }
    }

    /// Ferah'ın bugüne kadar Çöp Kutusu'na taşıdığı toplam boyut.
    var totalFreed: Int64 {
        get { (defaults.object(forKey: "totalFreed") as? NSNumber)?.int64Value ?? 0 }
        set { defaults.set(NSNumber(value: newValue), forKey: "totalFreed") }
    }

    var menuBarStyle: MenuBarStyle {
        get { MenuBarStyle(rawValue: defaults.string(forKey: "menuBarStyle") ?? "") ?? .free }
        set { defaults.set(newValue.rawValue, forKey: "menuBarStyle") }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Ferah: oturum açılışı ayarlanamadı: \(error)")
            }
        }
    }
}

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case free, percent, icon
    var id: String { rawValue }
    var title: String {
        switch self {
        case .free: "Boş alan (48 GB)"
        case .percent: "Doluluk (%91)"
        case .icon: "Yalnızca simge"
        }
    }
}

/// Disk haritası ölçümlerini toplu halde arayüze aktarmak için ara bellek.
private actor EntryBatcher {
    private var pending: [FolderEntry] = []

    func add(_ entry: FolderEntry) {
        pending.append(entry)
    }

    func drain() -> [FolderEntry] {
        defer { pending = [] }
        return pending
    }
}
