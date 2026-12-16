import Foundation

public struct LargeFile: Sendable, Hashable, Identifiable {
    public var url: URL
    public var bytes: Int64
    public var lastOpened: Date?
    public var modified: Date?
    public var id: String { url.path }

    public init(url: URL, bytes: Int64, lastOpened: Date?, modified: Date?) {
        self.url = url
        self.bytes = bytes
        self.lastOpened = lastOpened
        self.modified = modified
    }

    public enum Kind: String, Sendable, CaseIterable {
        case video, image, archive, installer, project, audio, other

        public var title: String {
            switch self {
            case .video: "Video"
            case .image: "Görsel ve tasarım"
            case .archive: "Arşiv"
            case .installer: "Kurulum"
            case .project: "Proje dosyası"
            case .audio: "Ses"
            case .other: "Diğer"
            }
        }
    }

    public var kind: Kind {
        switch url.pathExtension.lowercased() {
        case "mp4", "mov", "m4v", "mkv", "avi", "mxf", "braw", "r3d", "webm", "prores", "mts": .video
        case "psd", "psb", "ai", "tif", "tiff", "png", "jpg", "jpeg", "heic", "raw", "cr3", "arw", "nef", "dng", "exr": .image
        case "zip", "rar", "7z", "tar", "gz", "tgz", "xz", "bz2": .archive
        case "dmg", "pkg", "iso", "xip", "mpkg": .installer
        case "prproj", "aep", "c4d", "drp", "fcpbundle", "blend", "sketch", "fig", "logicx": .project
        case "wav", "aif", "aiff", "mp3", "m4a", "flac": .audio
        default: .other
        }
    }

    /// Son açılış ya da değişiklik: hangisi daha yeniyse.
    public var lastUsed: Date? {
        [lastOpened, modified].compactMap { $0 }.max()
    }
}

public enum LargeFileFinder {
    static let excludedFragments = [
        "/Library/", "/.Trash/", "/node_modules/", "/.git/", ".app/", "/.npm/", "/.cache/",
        "/.ollama/", "/Applications/", ".photoslibrary/", "/.venv/", "/Pictures/Photos Library",
    ]

    public static func isExcluded(_ path: String, home: String) -> Bool {
        let relative = path.hasPrefix(home) ? String(path.dropFirst(home.count)) : path
        return excludedFragments.contains { relative.contains($0) }
    }

    /// Ev klasöründeki büyük dosyalar, büyükten küçüğe. Önce Spotlight, sonuç yoksa klasör taraması.
    public static func find(minimumBytes: Int64, home: URL = FileManager.default.homeDirectoryForCurrentUser, limit: Int = 300) -> [LargeFile] {
        let homePath = home.standardizedFileURL.path
        var paths: [String] = []
        let query = "kMDItemFSSize >= \(minimumBytes)"
        let result = Shell.run("/usr/bin/mdfind", ["-onlyin", homePath, query], timeout: 20)
        if result.ok {
            paths = result.output.split(separator: "\n").map(String.init)
        }
        if paths.isEmpty {
            paths = walk(home: home, minimumBytes: minimumBytes)
        }

        var files: [LargeFile] = []
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey, .contentAccessDateKey, .contentModificationDateKey, .isPackageKey]
        for path in paths where !isExcluded(path, home: homePath) {
            let url = URL(fileURLWithPath: path)
            guard let v = try? url.resourceValues(forKeys: keys) else { continue }
            let isPackage = v.isPackage == true
            guard v.isRegularFile == true || isPackage else { continue }
            let bytes = isPackage ? SizeCalculator.size(of: url) : Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
            guard bytes >= minimumBytes else { continue }
            files.append(LargeFile(url: url, bytes: bytes, lastOpened: v.contentAccessDate, modified: v.contentModificationDate))
        }
        return Array(files.sorted { $0.bytes > $1.bytes }.prefix(limit))
    }

    /// Spotlight kapalıysa: ev klasörünü (Library hariç) yürüyerek arar.
    static func walk(home: URL, minimumBytes: Int64) -> [String] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        var out: [String] = []
        let fm = FileManager.default
        let tops = (try? fm.contentsOfDirectory(at: home, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        for top in tops where top.lastPathComponent != "Library" {
            guard let e = fm.enumerator(at: top, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants], errorHandler: { _, _ in true }) else { continue }
            for case let url as URL in e {
                if url.lastPathComponent == "node_modules" { e.skipDescendants(); continue }
                guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
                if Int64(v.fileSize ?? 0) >= minimumBytes { out.append(url.path) }
            }
        }
        return out
    }
}
