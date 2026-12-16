import Foundation
import Testing
@testable import FerahCore

private let GB: Int64 = 1_000_000_000
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func days(_ d: Double) -> Date { t0.addingTimeInterval(d * 86400) }

private func folder(_ path: String, _ bytes: Int64, pending: Bool = false, protected: Bool = false, incomplete: Bool = false) -> FolderEntry {
    FolderEntry(url: URL(fileURLWithPath: path), bytes: bytes, isFolder: !protected, isProtected: protected, isPending: pending, isIncomplete: incomplete)
}

private func cache(_ id: String, _ bytes: Int64, category: CleanupCategory = .developer, paths: [String]? = nil) -> CleanupItem {
    let paths = paths ?? ["/tmp/\(id)"]
    return CleanupItem(id: id, title: id, detail: "", category: category, safety: .safe,
                       entries: paths.map { CleanupEntry(url: URL(fileURLWithPath: $0), bytes: bytes / Int64(paths.count)) })
}

@Suite("Boyut geçmişi")
struct SizeHistoryTests {
    @Test func diskSamplesCollapseWithinAnHour() {
        let hour = Calendar.current.dateInterval(of: .hour, for: t0)!.start
        var history = SizeHistory()
        let first = history.recordDisk(used: 5 * GB, at: hour.addingTimeInterval(5 * 60))
        let sameHour = history.recordDisk(used: 6 * GB, at: hour.addingTimeInterval(40 * 60))
        #expect(first)
        #expect(!sameHour)
        #expect(history.disk.count == 1)
        #expect(history.disk[0].bytes == 6 * GB)
        let nextHour = history.recordDisk(used: 7 * GB, at: hour.addingTimeInterval(61 * 60))
        #expect(nextHour)
        #expect(history.disk.count == 2)
    }

    @Test func outOfOrderSampleIsIgnored() {
        var history = SizeHistory()
        let later = history.recordDisk(used: 5 * GB, at: days(2))
        let earlier = history.recordDisk(used: 9 * GB, at: days(1))
        #expect(later)
        #expect(!earlier)
        #expect(history.disk.count == 1)
        #expect(history.disk[0].bytes == 5 * GB)
    }

    @Test func changeNeedsTwelveHours() {
        // İki farklı gün, ama aralarında yalnızca 6 saat var
        let start = Calendar.current.startOfDay(for: t0)
        let a = start.addingTimeInterval(21 * 3600)
        let b = start.addingTimeInterval(27 * 3600)
        var history = SizeHistory()
        history.recordDisk(used: 5 * GB, at: a)
        history.recordDisk(used: 8 * GB, at: b)
        history.recordFolders([folder("/u/A", 1 * GB)], at: a)
        history.recordFolders([folder("/u/A", 5 * GB)], at: b)
        #expect(history.items["folder:/u/A"]?.samples.count == 2)
        #expect(history.diskChange(days: 7, now: b) == nil)
        #expect(history.topGrowth(days: 7, limit: 5, now: b).isEmpty)
    }

    @Test func windowUsesFirstSampleInsideWindow() {
        var history = SizeHistory()
        history.recordDisk(used: 5 * GB, at: days(-20))
        history.recordDisk(used: 8 * GB, at: days(-6))
        history.recordDisk(used: 9 * GB, at: days(0))
        #expect(history.diskChange(days: 7, now: days(0)) == 1 * GB)
        #expect(history.diskChange(days: 30, now: days(0)) == 4 * GB)
    }

    @Test func topGrowthSortsAndFilters() {
        var history = SizeHistory()
        history.recordFolders([folder("/u/A", 10 * GB), folder("/u/B", 5 * GB)], at: days(-3))
        history.recordFolders([folder("/u/A", 13 * GB), folder("/u/B", 5 * GB + 50_000_000)], at: days(0))
        history.recordCaches([cache("C", 2 * GB)], at: days(-3))
        history.recordCaches([cache("C", 4 * GB)], at: days(0))
        let growth = history.topGrowth(days: 7, limit: 5, now: days(0))
        #expect(growth.map(\.id) == ["folder:/u/A", "cache:C"])
        #expect(growth.map(\.delta) == [3 * GB, 2 * GB])
        #expect(growth.first?.title == "A")
        #expect(growth.first?.path == "/u/A")
        #expect(growth.last?.kind == .cache(.developer))
    }

    @Test func cleanedCacheRecordsZeroAndIsNotGrowth() {
        var history = SizeHistory()
        history.recordCaches([cache("npm", 10 * GB)], at: days(0))
        history.recordCaches([], at: days(1))
        #expect(history.items["cache:npm"]?.samples.last?.bytes == 0)
        #expect(history.topGrowth(days: 7, limit: 5, now: days(1)).isEmpty)
    }

    @Test func unmeasuredFoldersAreNotRecorded() {
        var history = SizeHistory()
        history.recordFolders([folder("/u/P", 0, pending: true), folder("/u/Q", 0, protected: true)], at: days(0))
        #expect(history.items.isEmpty)
        history.recordFolders([folder("/u/A", 3 * GB)], at: days(0))
        history.recordFolders([], at: days(1))
        #expect(history.items["folder:/u/A"]?.samples.count == 1)
        #expect(history.lastFolderRecord == days(1))
    }

    @Test func projectsAndDownloadsAreNotTracked() {
        var history = SizeHistory()
        history.recordCaches([
            cache("p", GB, category: .projects),
            cache("d", GB, category: .downloads),
            cache("x", GB, category: .ai),
        ], at: days(0))
        #expect(Set(history.items.keys) == ["cache:x"])
    }

    @Test func pruneDropsOldSamples() {
        var history = SizeHistory()
        history.recordDisk(used: GB, at: days(-40))
        history.recordDisk(used: 2 * GB, at: days(0))
        history.recordFolders([folder("/u/old", GB), folder("/u/A", GB)], at: days(-40))
        history.recordFolders([folder("/u/A", 2 * GB)], at: days(0))
        history.prune(now: days(0))
        #expect(history.disk.count == 1)
        #expect(history.items["folder:/u/old"] == nil)
        #expect(history.items["folder:/u/A"]?.samples.count == 1)
    }

    @Test func forecastFromSevenDayRate() {
        var fast = SizeHistory()
        for d in 0...7 { fast.recordDisk(used: 100 * GB + Int64(d) * 2 * GB, at: days(Double(d - 7))) }
        #expect(fast.daysUntilFull(available: 10 * GB, now: days(0)) == 5)

        var slow = SizeHistory()
        for d in 0...7 { slow.recordDisk(used: 100 * GB + Int64(d) * 100_000_000, at: days(Double(d - 7))) }
        #expect(slow.daysUntilFull(available: 10 * GB, now: days(0)) == nil)
    }

    @Test func roundTripsThroughJSON() throws {
        var history = SizeHistory()
        history.recordDisk(used: 5 * GB, at: t0)
        history.recordFolders([folder("/u/A", GB)], at: t0)
        history.recordCaches([cache("C", 2 * GB, category: .ai)], at: t0)
        let data = try history.encoded()
        #expect(SizeHistory.decode(data) == history)
    }

    @Test func garbageDecodesToNil() {
        #expect(SizeHistory.decode(Data("bozuk".utf8)) == nil)
        #expect(SizeHistory.decode(Data()) == nil)
    }

    @Test func incompleteFoldersAreNotRecorded() {
        // iCloud takıldığında okunamayan klasör 0 diye yazılırsa ertesi gün sahte büyüme görünür
        var history = SizeHistory()
        history.recordFolders([folder("/u/Documents", 0, incomplete: true), folder("/u/A", GB)], at: days(0))
        #expect(Set(history.items.keys) == ["folder:/u/A"])
    }

    @Test func dailyRecordIsDue() {
        #expect(SizeHistory.isDue(since: nil, now: days(0)))
        #expect(!SizeHistory.isDue(since: days(0).addingTimeInterval(-19 * 3600), now: days(0)))
        #expect(SizeHistory.isDue(since: days(0).addingTimeInterval(-21 * 3600), now: days(0)))
        #expect(SizeHistory.isDue(since: days(2), now: days(0)))  // saat geri alınmış
        var history = SizeHistory()
        history.recordCaches([cache("C", GB)], at: days(0))
        #expect(history.lastCacheRecord == days(0))
    }

    @Test func cacheGrowthInsideAFolderIsNotCountedTwice() {
        let adobe = ["/u/Library/Caches/Adobe/a", "/u/Library/Caches/Adobe/b"]
        var history = SizeHistory()
        history.recordFolders([folder("/u/Movies", 10 * GB), folder("/u/Library", 100 * GB), folder("/u/.ollama", 1_500_000_000)], at: days(-3))
        history.recordFolders([folder("/u/Movies", 16 * GB), folder("/u/Library", 103 * GB), folder("/u/.ollama", 5_550_000_000)], at: days(0))
        history.recordCaches([cache("ollama", GB, paths: ["/u/.ollama/models"]), cache("adobe", 6 * GB, paths: adobe)], at: days(-3))
        history.recordCaches([cache("ollama", 5 * GB, paths: ["/u/.ollama/models"]), cache("adobe", 8 * GB, paths: adobe)], at: days(0))
        #expect(history.items["cache:adobe"]?.path == "/u/Library/Caches/Adobe")

        let growth = history.topGrowth(days: 7, limit: 5, now: days(0))
        // ~/.ollama'nın büyümesini önbellek açıklıyor: gizlenir. ~/Library'den önbellek payı düşülür.
        #expect(growth.map(\.id) == ["folder:/u/Movies", "cache:ollama", "cache:adobe", "folder:/u/Library"])
        #expect(growth.map(\.delta) == [6 * GB, 4 * GB, 2 * GB, 1 * GB])
        #expect(growth.last?.explained == 2 * GB)
        #expect(growth.last?.from == 100 * GB)
        #expect(growth.last?.to == 103 * GB)
    }

    @Test func newItemsCreatedSinceLastRecordCountAsGrowth() {
        // "Ollama'yı kurdum, 20 GB nereye gitti?" sorusunun cevabı listede olmalı
        var history = SizeHistory()
        history.recordFolders([folder("/u/A", GB)], at: days(-3))
        history.recordCaches([cache("C", GB)], at: days(-3))
        let created: (String) -> Date? = { _ in days(-1) }
        history.recordFolders([folder("/u/A", GB), folder("/u/.lmstudio", 12 * GB)], at: days(0), createdAt: created)
        history.recordCaches([cache("C", GB), cache("hf", 3 * GB, paths: ["/u/.cache/huggingface"])], at: days(0), createdAt: created)
        #expect(history.items["folder:/u/.lmstudio"]?.samples.map(\.bytes) == [0, 12 * GB])
        #expect(history.items["folder:/u/.lmstudio"]?.samples.first?.date == days(-3))
        #expect(history.topGrowth(days: 7, limit: 5, now: days(0)).map(\.id) == ["folder:/u/.lmstudio", "cache:hf"])
    }

    @Test func newItemsThatExistedBeforeAreNotGrowth() {
        // Daha önce ölçülemeyen ya da eşiğin altında kalan eski bir konum ilk kez görününce büyüme sayılmaz
        var history = SizeHistory()
        history.recordFolders([folder("/u/A", GB)], at: days(-3))
        history.recordCaches([cache("C", GB)], at: days(-3))
        let old: (String) -> Date? = { _ in days(-400) }
        history.recordFolders([folder("/u/A", GB), folder("/u/Documents", 60 * GB)], at: days(0), createdAt: old)
        history.recordCaches([cache("C", GB), cache("hf", 3 * GB)], at: days(0), createdAt: old)
        #expect(history.items["folder:/u/Documents"]?.samples.count == 1)
        #expect(history.topGrowth(days: 7, limit: 5, now: days(0)).isEmpty)

        // İlk kayıtta karşılaştıracak önceki kayıt yok
        var first = SizeHistory()
        first.recordFolders([folder("/u/B", 5 * GB)], at: days(0), createdAt: { _ in days(-1) })
        #expect(first.items["folder:/u/B"]?.samples.count == 1)
    }

    @Test func futureSamplesArePrunedSoRecordingResumes() {
        // Saat bir kez ileri kaymışsa o örnekler sonraki bütün kayıtları engellemesin
        var history = SizeHistory()
        history.recordDisk(used: GB, at: days(365))
        history.recordFolders([folder("/u/A", GB)], at: days(365))
        history.recordCaches([cache("C", GB)], at: days(365))
        history.prune(now: days(0))
        #expect(history.disk.isEmpty)
        #expect(history.items.isEmpty)
        #expect(history.lastFolderRecord == nil)
        #expect(history.lastCacheRecord == nil)
        let resumed = history.recordDisk(used: 2 * GB, at: days(0))
        #expect(resumed)
    }

    // MARK: Eksik ölçüm

    @Test func unreadableFolderIsIncomplete() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("ferah-unreadable-\(UUID().uuidString)")
        let locked = root.appendingPathComponent("locked")
        let open = root.appendingPathComponent("open")
        let inner = open.appendingPathComponent("inner")
        try fm.createDirectory(at: locked, withIntermediateDirectories: true)
        try fm.createDirectory(at: inner, withIntermediateDirectories: true)
        try Data(count: 50_000).write(to: locked.appendingPathComponent("x.bin"))
        try Data(count: 50_000).write(to: open.appendingPathComponent("y.bin"))
        try Data(count: 50_000).write(to: inner.appendingPathComponent("z.bin"))
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: inner.path)
        defer {
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: inner.path)
            try? fm.removeItem(at: root)
        }

        let lockedSummary = SizeCalculator.summary(of: locked)
        #expect(!lockedSummary.isComplete)
        #expect(lockedSummary.bytes == 0)
        // İçerideki izin hatası her gün aynıdır: ölçüm tutarlı, tam sayılır
        let openSummary = SizeCalculator.summary(of: open)
        #expect(openSummary.isComplete)
        #expect(openSummary.bytes > 0)

        let entries = await FolderMap.measure(root) { _ in }
        #expect(entries.first { $0.name == "locked" }?.isIncomplete == true)
        #expect(entries.first { $0.name == "open" }?.isIncomplete == false)
    }

    @Test func interruptedReadIsNotStable() {
        // Takılan iCloud: NSCocoaErrorDomain 256, altında POSIX EINTR
        let interrupted = NSError(domain: NSCocoaErrorDomain, code: 256,
                                  userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(EINTR))])
        #expect(!SizeCalculator.isStableReadError(interrupted))
        #expect(SizeCalculator.isStableReadError(NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)))
        #expect(SizeCalculator.isStableReadError(NSError(domain: NSPOSIXErrorDomain, code: Int(EACCES))))
        #expect(SizeCalculator.isStableReadError(NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoSuchFileError)))
    }

    // MARK: Süre sınırlı ölçüm

    @Test func measureWithinReturnsEntries() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-within-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("a"), withIntermediateDirectories: true)
        try Data("abc".utf8).write(to: root.appendingPathComponent("a/x.txt"))
        try Data("hello".utf8).write(to: root.appendingPathComponent("b.txt"))
        defer { try? FileManager.default.removeItem(at: root) }

        let started = Date()
        let entries = await FolderMap.measureWithin(root, seconds: 5)
        #expect(Date().timeIntervalSince(started) < 5)
        #expect(entries.map(\.name).sorted() == ["a", "b.txt"])
        #expect(entries.allSatisfy { !$0.isPending && $0.bytes > 0 })
    }

    @Test func collectStopsAtDeadlineWhenAFolderNeverAnswers() async {
        let started = Date()
        let entries = await FolderMap.collect(within: 1) { onEntry in
            await onEntry(FolderEntry(url: URL(fileURLWithPath: "/u/hazir"), bytes: GB, isFolder: true))
            // iCloud'da takılan klasör: iptale de yanıt vermez
            await withCheckedContinuation { (_: CheckedContinuation<Void, Never>) in }
        }
        #expect(Date().timeIntervalSince(started) < 3)
        #expect(entries.map(\.name) == ["hazir"])
    }
}
