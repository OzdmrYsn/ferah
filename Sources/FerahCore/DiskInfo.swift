import Foundation

/// Başlangıç diskinin kapasite bilgisi.
public struct DiskInfo: Equatable, Sendable {
    public var total: Int64
    /// Kullanıcıya gösterilen boş alan: macOS'un "önemli kullanım için" bildirdiği değer
    /// (temizlenebilir sistem alanı dahil), Finder'daki rakamla aynıdır.
    public var available: Int64
    public var name: String

    public init(total: Int64, available: Int64, name: String) {
        self.total = total
        self.available = available
        self.name = name
    }

    public var used: Int64 { max(0, total - available) }
    public var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    public var freeFraction: Double { total > 0 ? Double(available) / Double(total) : 0 }

    public enum Level: Sendable { case comfortable, tight, critical }

    public var level: Level {
        if available < 15_000_000_000 || freeFraction < 0.05 { return .critical }
        if available < 50_000_000_000 || freeFraction < 0.15 { return .tight }
        return .comfortable
    }

    public static func current(for url: URL = URL(fileURLWithPath: NSHomeDirectory())) -> DiskInfo? {
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeLocalizedNameKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        let total = Int64(values.volumeTotalCapacity ?? 0)
        var available = values.volumeAvailableCapacityForImportantUsage ?? 0
        if available <= 0 { available = Int64(values.volumeAvailableCapacity ?? 0) }
        return DiskInfo(total: total, available: available, name: values.volumeLocalizedName ?? "Macintosh HD")
    }
}
