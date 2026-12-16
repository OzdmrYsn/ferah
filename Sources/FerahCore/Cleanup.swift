import Foundation

public enum CleanupCategory: String, CaseIterable, Sendable, Identifiable, Codable {
    case developer, creative, ai, projects, apps, downloads, system

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .developer: "Geliştirici araçları"
        case .creative: "Video ve tasarım"
        case .ai: "Yapay zekâ modelleri"
        case .projects: "Proje klasörleri"
        case .apps: "Uygulama önbellekleri"
        case .downloads: "İndirilenler"
        case .system: "Sistem"
        }
    }

    public var symbol: String {
        switch self {
        case .developer: "hammer"
        case .creative: "film.stack"
        case .ai: "brain"
        case .projects: "shippingbox"
        case .apps: "square.stack.3d.up"
        case .downloads: "arrow.down.circle"
        case .system: "gearshape.2"
        }
    }

    public var subtitle: String {
        switch self {
        case .developer: "npm, pip, Homebrew, Xcode ve tarayıcı test motorlarının önbellekleri"
        case .creative: "Premiere, After Effects ve DaVinci Resolve'un yeniden oluşturduğu dosyalar"
        case .ai: "LM Studio, Ollama ve Hugging Face'in indirdiği yerel modeller"
        case .projects: "node_modules, .venv ve derleme çıktıları: bir komutla geri gelir"
        case .apps: "Uygulamaların geçici dosyaları. Uygulama gerektiğinde yeniden oluşturur"
        case .downloads: "Kurulumu bitmiş disk görüntüleri ve uzun süredir açılmamış dosyalar"
        case .system: "Günlükler, eski cihaz yedekleri ve güncelleme dosyaları"
        }
    }
}

public enum Safety: String, Sendable, Codable {
    /// Kendiliğinden yeniden oluşur, silmek hiçbir şeyi bozmaz.
    case safe
    /// Geri getirilebilir ama içine bakmak gerekir (indirilen dosyalar, modeller, yedekler).
    case review

    public var title: String {
        switch self {
        case .safe: "Güvenli"
        case .review: "Göz at"
        }
    }
}

/// Bilinen bir temizlik hedefi.
public struct CleanupRule: Sendable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String
    public let category: CleanupCategory
    public let safety: Safety
    /// "~/" ile başlayan yollar.
    public let paths: [String]
    /// Bu uygulamalardan biri açıksa uyar (paket kimliği öneki).
    public let bundlePrefixes: [String]
    /// Silinince nasıl geri gelir?
    public let restore: String?
    /// Klasörün kendisi yerine içindekiler ayrı ayrı önerilsin mi? (Günlükler, yedekler.)
    public let itemizeChildren: Bool

    public init(id: String, title: String, detail: String, category: CleanupCategory, safety: Safety, paths: [String], bundlePrefixes: [String] = [], restore: String? = nil, itemizeChildren: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.category = category
        self.safety = safety
        self.paths = paths
        self.bundlePrefixes = bundlePrefixes
        self.restore = restore
        self.itemizeChildren = itemizeChildren
    }

    /// Yolların gerçek konumları. "/*" ile biten bir yol, o klasörün (gizli olmayan)
    /// alt klasörlerine genişletilir: "~/.lmstudio/models/*" her yayıncı klasörünü verir.
    public func urls(home: URL) -> [URL] {
        paths.flatMap { path -> [URL] in
            guard path.hasSuffix("/*") else { return [CleanupRule.expand(path, home: home)] }
            let parent = CleanupRule.expand(String(path.dropLast(2)), home: home)
            let children = (try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
            return children
                .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
                .sorted { $0.path < $1.path }
        }
    }

    public static func expand(_ path: String, home: URL) -> URL {
        if path == "~" { return home }
        if path.hasPrefix("~/") {
            return home.appendingPathComponent(String(path.dropFirst(2)), isDirectory: true)
        }
        return URL(fileURLWithPath: path)
    }
}

/// Taramada bulunan, silinmeye aday bir yol.
public struct CleanupEntry: Sendable, Hashable, Identifiable {
    public var url: URL
    public var bytes: Int64
    public var modified: Date?
    /// Projeye ait girdilerde proje adı gibi ek etiket.
    public var label: String?

    public var id: String { url.path }

    public init(url: URL, bytes: Int64, modified: Date? = nil, label: String? = nil) {
        self.url = url
        self.bytes = bytes
        self.modified = modified
        self.label = label
    }
}

/// Arayüzde bir satır: bir kural ve bulduğu yollar.
public struct CleanupItem: Sendable, Hashable, Identifiable {
    public var id: String
    public var title: String
    public var detail: String
    public var category: CleanupCategory
    public var safety: Safety
    public var entries: [CleanupEntry]
    public var bundlePrefixes: [String]
    public var restore: String?

    public init(id: String, title: String, detail: String, category: CleanupCategory, safety: Safety, entries: [CleanupEntry], bundlePrefixes: [String] = [], restore: String? = nil) {
        self.id = id
        self.title = title
        self.detail = detail
        self.category = category
        self.safety = safety
        self.entries = entries.sorted { $0.bytes > $1.bytes }
        self.bundlePrefixes = bundlePrefixes
        self.restore = restore
    }

    public var bytes: Int64 { entries.reduce(0) { $0 + $1.bytes } }

    public static func == (lhs: CleanupItem, rhs: CleanupItem) -> Bool {
        lhs.id == rhs.id && lhs.entries == rhs.entries
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
