import Foundation

/// Bir andaki boyut.
public struct SizeSample: Codable, Sendable, Equatable {
    public var date: Date
    public var bytes: Int64

    public init(date: Date, bytes: Int64) {
        self.date = date
        self.bytes = bytes
    }
}

/// İzlenen şeyin türü: bilinen bir önbellek ya da ev klasörünün üst düzeyindeki bir öğe.
public enum TrackedKind: Codable, Sendable, Equatable, Hashable {
    case cache(CleanupCategory)
    case folder
}

/// Zaman içinde boyutu kaydedilen bir konum.
public struct TrackedSize: Codable, Sendable, Equatable {
    public var title: String
    public var kind: TrackedKind
    public var path: String?
    public var samples: [SizeSample]
}

/// Bir zaman aralığında bir konumun boyutundaki değişim.
public struct SizeChange: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var kind: TrackedKind
    public var path: String?
    public var from: Int64
    public var to: Int64
    /// Klasörün içindeki, listede ayrıca görünen önbelleklerin büyümesi: iki kez sayılmasın
    /// diye klasörün artışından düşülür.
    public var explained: Int64 = 0

    public var delta: Int64 { to - from - explained }
}

/// "Ne büyüdü?" için boyut geçmişi: diskin kullanılan alanı (saatte bir örnek) ve
/// izlenen konumlar (günde bir örnek). Yalnızca bu Mac'te saklanır.
public struct SizeHistory: Codable, Sendable, Equatable {
    /// Bundan eski örnekler atılır.
    public static let retention: TimeInterval = 35 * 86400
    /// Karşılaştırma için iki örnek arasında gereken en kısa süre.
    public static let minimumSpan: TimeInterval = 12 * 3600
    /// Tahmin için gereken en kısa süre: bir öğleden sonraki indirmeler tahmini savurmasın.
    public static let minimumForecastSpan: TimeInterval = 2 * 86400
    /// Bundan az büyüyenler listelenmez.
    public static let minimumGrowth: Int64 = 100_000_000
    /// Günlük artış bundan azsa dolma tahmini yapılmaz.
    public static let minimumDailyGrowth: Double = 200_000_000
    public static let maximumForecastDays = 365
    /// Önbellekler ve ev klasörü bu kadar sürede bir yeniden kaydedilir ("günde bir").
    public static let recordInterval: TimeInterval = 20 * 3600
    /// Bundan daha ileri tarihli örnekler saat yanlışken alınmıştır; budanır.
    static let futureTolerance: TimeInterval = 3600
    /// Konum değil aday listesi oldukları için izlenmeyen kategoriler.
    static let untrackedCategories: Set<CleanupCategory> = [.projects, .downloads]

    public var disk: [SizeSample] = []
    public var items: [String: TrackedSize] = [:]
    /// Ev klasörünün en son kaydedildiği an (günlük ölçümün zamanı geldi mi?).
    public var lastFolderRecord: Date?
    /// Önbelleklerin en son kaydedildiği an.
    public var lastCacheRecord: Date?

    public init() {}

    /// Son kayıttan bu yana günlük kaydın zamanı geldi mi? Hiç kayıt yoksa ya da son kayıt
    /// ileri bir tarihteyse (saat geri alınmış) evet.
    public static func isDue(since last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= recordInterval || last > now.addingTimeInterval(futureTolerance)
    }

    // MARK: Kayıt

    /// Diskin kullanılan alanını kaydeder. Aynı saatteki örneğin üstüne yazar; saati
    /// geriye alınmış bir saatten gelen örneği yok sayar. Yeni bir saat eklendiyse `true`.
    @discardableResult
    public mutating func recordDisk(used: Int64, at date: Date) -> Bool {
        Self.record(SizeSample(date: date, bytes: used), into: &disk, sameAs: .hour)
    }

    /// Bir taramanın bulduğu önbellekleri kaydeder. Önceden izlenip bu taramada çıkmayan
    /// önbellek 0 olarak yazılır (temizlenmiştir).
    /// - Parameter createdAt: bir yolun oluşturulma tarihi. Son kayıttan sonra oluşmuş yeni bir
    ///   önbellek o kayıtta 0'mış gibi yazılır: yeni kurulan 20 GB'lık model de büyüme sayılır.
    public mutating func recordCaches(_ caches: [CleanupItem], at date: Date, createdAt: (String) -> Date? = { _ in nil }) {
        let previousRecord = lastCacheRecord
        var seen: Set<String> = []
        for item in caches where !Self.untrackedCategories.contains(item.category) {
            let key = "cache:" + item.id
            seen.insert(key)
            let path = Self.trackedPath(for: item)
            track(key, title: item.title, kind: .cache(item.category), path: path, bytes: item.bytes, at: date,
                  newSince: previousRecord, createdAt: path.flatMap(createdAt))
        }
        let previous = items
        for (key, tracked) in previous where key.hasPrefix("cache:") && !seen.contains(key) {
            // Zaten 0 ise her gün yeni 0 yazma; eski örnekler zamanla budansın
            guard tracked.samples.last?.bytes != 0 else { continue }
            track(key, title: tracked.title, kind: tracked.kind, path: tracked.path, bytes: 0, at: date)
        }
        lastCacheRecord = date
    }

    /// Ölçülen klasörleri kaydeder. Ölçülemeyenler (bekleyen, korumalı, yarım kalan) yazılmaz;
    /// listede olmayan klasörlere dokunulmaz, sahte bir küçülme ya da büyüme görünmesin.
    public mutating func recordFolders(_ entries: [FolderEntry], at date: Date, createdAt: (String) -> Date? = { _ in nil }) {
        let previousRecord = lastFolderRecord
        for entry in entries where !entry.isPending && !entry.isProtected && !entry.isIncomplete {
            let path = entry.url.path
            track("folder:" + path, title: entry.name, kind: .folder, path: path, bytes: entry.bytes, at: date,
                  newSince: previousRecord, createdAt: createdAt(path))
        }
        lastFolderRecord = date
    }

    /// Saklama süresinden eski örnekleri ve örneği kalmayan konumları atar. Saat yanlışken
    /// alınmış ileri tarihli örnekler de atılır; yoksa sonraki bütün kayıtları engellerler.
    public mutating func prune(now: Date) {
        let cutoff = now.addingTimeInterval(-Self.retention)
        let future = now.addingTimeInterval(Self.futureTolerance)
        let outside: (SizeSample) -> Bool = { $0.date < cutoff || $0.date > future }
        disk.removeAll(where: outside)
        for key in Array(items.keys) {
            items[key]?.samples.removeAll(where: outside)
            if items[key]?.samples.isEmpty == true { items[key] = nil }
        }
        if let last = lastFolderRecord, last > future { lastFolderRecord = nil }
        if let last = lastCacheRecord, last > future { lastCacheRecord = nil }
    }

    // MARK: Karşılaştırma

    /// Son `days` günde diskte kullanılan alanın değişimi; yeterli veri yoksa `nil`.
    public func diskChange(days: Int, now: Date) -> Int64? {
        Self.change(in: disk, days: days, now: now).map { $0.to - $0.from }
    }

    /// Son `days` günde en çok büyüyen konumlar, büyükten küçüğe. Bir klasörün içindeki
    /// önbelleklerin büyümesi klasörün artışından düşülür; geriye kalan azsa klasör gösterilmez.
    public func topGrowth(days: Int, limit: Int, now: Date) -> [SizeChange] {
        var changes = items.compactMap { key, tracked -> SizeChange? in
            guard let change = Self.change(in: tracked.samples, days: days, now: now) else { return nil }
            return SizeChange(id: key, title: tracked.title, kind: tracked.kind, path: tracked.path, from: change.from, to: change.to)
        }
        let cacheGrowth: [(path: String, bytes: Int64)] = changes.compactMap { change in
            guard change.kind != .folder, change.delta > 0, let path = change.path else { return nil }
            return (path, change.delta)
        }
        for index in changes.indices where changes[index].kind == .folder {
            guard let folder = changes[index].path else { continue }
            changes[index].explained = cacheGrowth
                .filter { $0.path == folder || $0.path.hasPrefix(folder + "/") }
                .reduce(0) { $0 + $1.bytes }
        }
        let sorted = changes
            .filter { $0.delta >= Self.minimumGrowth }
            .sorted { $0.delta != $1.delta ? $0.delta > $1.delta : $0.id < $1.id }
        return Array(sorted.prefix(limit))
    }

    /// Son 7 günün artış hızıyla disk kaç günde dolar? Hız düşükse ya da veri azsa `nil`.
    public func daysUntilFull(available: Int64, now: Date) -> Int? {
        let start = now.addingTimeInterval(-7 * 86400)
        guard let baseline = disk.first(where: { $0.date >= start }), let latest = disk.last else { return nil }
        let span = latest.date.timeIntervalSince(baseline.date)
        guard span >= Self.minimumForecastSpan else { return nil }
        let perDay = Double(latest.bytes - baseline.bytes) / (span / 86400)
        guard perDay >= Self.minimumDailyGrowth else { return nil }
        let days = (Double(max(0, available)) / perDay).rounded(.up)
        guard days <= Double(Self.maximumForecastDays) else { return nil }
        return max(1, Int(days))
    }

    // MARK: Saklama

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Bozuk ya da boş veride `nil`: uygulama boş geçmişle başlar.
    public static func decode(_ data: Data) -> SizeHistory? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(SizeHistory.self, from: data)
    }

    // MARK: Yardımcılar

    /// - Parameters:
    ///   - newSince: önceki kaydın zamanı. Konum yeniyse ve ondan sonra oluşturulmuşsa
    ///     (`createdAt`), o zamana 0'lık bir başlangıç örneği eklenir.
    private mutating func track(_ key: String, title: String, kind: TrackedKind, path: String?, bytes: Int64, at date: Date,
                                newSince previousRecord: Date? = nil, createdAt: Date? = nil) {
        var tracked = items[key] ?? TrackedSize(title: title, kind: kind, path: path, samples: [])
        if tracked.samples.isEmpty, let previousRecord, let createdAt, previousRecord < date, createdAt > previousRecord {
            tracked.samples.append(SizeSample(date: previousRecord, bytes: 0))
        }
        tracked.title = title
        if let path { tracked.path = path }
        _ = Self.record(SizeSample(date: date, bytes: bytes), into: &tracked.samples, sameAs: .day)
        items[key] = tracked
    }

    /// Bir önbelleğin geçmişteki yolu: girdilerinin ortak üst klasörü.
    public static func trackedPath(for item: CleanupItem) -> String? {
        commonAncestor(item.entries.map { $0.url.path })
    }

    /// Yolların ortak üst klasörü ("/a/b/c" ve "/a/b/d" → "/a/b").
    static func commonAncestor(_ paths: [String]) -> String? {
        guard var common = paths.first.map({ URL(fileURLWithPath: $0).standardizedFileURL.pathComponents }) else { return nil }
        for path in paths.dropFirst() {
            let components = URL(fileURLWithPath: path).standardizedFileURL.pathComponents
            common = Array(zip(common, components).prefix { $0 == $1 }.map(\.0))
        }
        guard !common.isEmpty else { return nil }
        return NSString.path(withComponents: common)
    }

    /// Örneği ekler; aynı saat/gün içindeyse sonuncunun üstüne yazar, daha eskiyse yok sayar.
    private static func record(_ sample: SizeSample, into samples: inout [SizeSample], sameAs bucket: Calendar.Component) -> Bool {
        if let last = samples.last {
            if sample.date < last.date { return false }
            if Calendar.current.isDate(last.date, equalTo: sample.date, toGranularity: bucket) {
                samples[samples.count - 1] = sample
                return false
            }
        }
        samples.append(sample)
        return true
    }

    /// Pencere içindeki ilk örnek ile son örnek; aralarında `minimumSpan` yoksa `nil`.
    private static func change(in samples: [SizeSample], days: Int, now: Date) -> (from: Int64, to: Int64)? {
        let start = now.addingTimeInterval(-Double(days) * 86400)
        guard let baseline = samples.first(where: { $0.date >= start }), let latest = samples.last,
              latest.date.timeIntervalSince(baseline.date) >= minimumSpan else { return nil }
        return (baseline.bytes, latest.bytes)
    }
}
