import Foundation

/// Türkçe biçimlendirme yardımcıları. Boyutlar Finder gibi 1000 tabanlı gösterilir.
public enum Format {
    private static let units = ["bayt", "KB", "MB", "GB", "TB", "PB"]

    /// 12_400_000_000 -> "12,4 GB"
    public static func bytes(_ value: Int64) -> String {
        if value <= 0 { return "0 bayt" }
        var size = Double(value)
        var index = 0
        while size >= 1000 && index < units.count - 1 {
            size /= 1000
            index += 1
        }
        if index == 0 { return "\(value) bayt" }
        let digits: Int
        switch size {
        case ..<10: digits = 1
        default: digits = 0
        }
        // MB altı için ondalık gereksiz
        let useDigits = index <= 1 ? 0 : digits
        return number(size, digits: useDigits) + " " + units[index]
    }

    /// Sadece sayı kısmı ve birim ayrı lazım olduğunda (büyük göstergeler için).
    public static func bytesParts(_ value: Int64) -> (number: String, unit: String) {
        let text = bytes(value)
        guard let space = text.lastIndex(of: " ") else { return (text, "") }
        return (String(text[..<space]), String(text[text.index(after: space)...]))
    }

    public static func number(_ value: Double, digits: Int) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }

    public static func percent(_ fraction: Double) -> String {
        "%" + number(max(0, min(1, fraction)) * 100, digits: 0)
    }

    /// "3 gün önce", "2 ay önce", "bugün"
    public static func relative(_ date: Date?, now: Date = Date()) -> String {
        guard let date else { return "bilinmiyor" }
        let seconds = now.timeIntervalSince(date)
        if seconds < 0 { return "az önce" }
        let minutes = seconds / 60
        let hours = minutes / 60
        let days = hours / 24
        if minutes < 1 { return "az önce" }
        if minutes < 60 { return "\(Int(minutes)) dk önce" }
        if hours < 24 { return "\(Int(hours)) saat önce" }
        if days < 2 { return "dün" }
        if days < 30 { return "\(Int(days)) gün önce" }
        if days < 365 { return "\(Int(days / 30)) ay önce" }
        let years = Int(days / 365)
        return "\(years) yıl önce"
    }

    /// Bir yolu ev klasörüne göre kısaltır: /Users/ali/Library -> ~/Library
    public static func shortPath(_ url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String {
        let path = url.standardizedFileURL.path
        let homePath = home.standardizedFileURL.path
        if path == homePath { return "~" }
        if path.hasPrefix(homePath + "/") {
            return "~" + path.dropFirst(homePath.count)
        }
        return path
    }

    /// "5 öğe" gibi sayım metinleri.
    public static func count(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)"
    }
}
