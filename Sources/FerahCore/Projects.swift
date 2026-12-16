import Foundation

public enum ProjectKind: String, Sendable, Codable, CaseIterable {
    case node, python, django, swift, web, rust, go, other

    public var title: String {
        switch self {
        case .node: "Node.js"
        case .python: "Python"
        case .django: "Django"
        case .swift: "Swift"
        case .web: "Web"
        case .rust: "Rust"
        case .go: "Go"
        case .other: "Klasör"
        }
    }

    public var symbol: String {
        switch self {
        case .node: "curlybraces"
        case .python, .django: "chevron.left.forwardslash.chevron.right"
        case .swift: "swift"
        case .web: "globe"
        case .rust: "gearshape"
        case .go: "hare"
        case .other: "folder"
        }
    }
}

public struct GitStatus: Sendable, Hashable {
    public var branch: String
    public var ahead: Int
    public var behind: Int
    public var hasUpstream: Bool
    public var changes: Int
    public var untracked: Int
    public var lastCommit: Date?
    public var remoteURL: URL?

    public init(branch: String = "", ahead: Int = 0, behind: Int = 0, hasUpstream: Bool = false, changes: Int = 0, untracked: Int = 0, lastCommit: Date? = nil, remoteURL: URL? = nil) {
        self.branch = branch
        self.ahead = ahead
        self.behind = behind
        self.hasUpstream = hasUpstream
        self.changes = changes
        self.untracked = untracked
        self.lastCommit = lastCommit
        self.remoteURL = remoteURL
    }

    public var isClean: Bool { changes == 0 && untracked == 0 && ahead == 0 }

    /// `git status --porcelain=v2 --branch` çıktısını çözer.
    public static func parse(porcelain: String) -> GitStatus {
        var status = GitStatus()
        for line in porcelain.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("# branch.head ") {
                status.branch = String(line.dropFirst("# branch.head ".count))
            } else if line.hasPrefix("# branch.upstream ") {
                status.hasUpstream = true
            } else if line.hasPrefix("# branch.ab ") {
                let parts = line.dropFirst("# branch.ab ".count).split(separator: " ")
                for part in parts {
                    if part.hasPrefix("+") { status.ahead = Int(part.dropFirst()) ?? 0 }
                    if part.hasPrefix("-") { status.behind = Int(part.dropFirst()) ?? 0 }
                }
            } else if line.hasPrefix("? ") {
                status.untracked += 1
            } else if line.hasPrefix("1 ") || line.hasPrefix("2 ") || line.hasPrefix("u ") {
                status.changes += 1
            }
        }
        if status.branch == "(detached)" { status.branch = "ayrık HEAD" }
        return status
    }

    /// git@github.com:kisi/depo.git ya da https://github.com/kisi/depo.git -> https://github.com/kisi/depo
    public static func webURL(fromRemote remote: String) -> URL? {
        var text = remote.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        if text.hasPrefix("git@") {
            text = text.dropFirst(4).replacingOccurrences(of: ":", with: "/")
            text = "https://" + text
        }
        if text.hasPrefix("ssh://git@") {
            text = "https://" + text.dropFirst("ssh://git@".count)
        }
        if text.hasSuffix(".git") { text = String(text.dropLast(4)) }
        // https://kullanici:token@github.com/... gibi gömülü kimlik bilgilerini at
        if var comps = URLComponents(string: text) {
            comps.user = nil
            comps.password = nil
            return comps.url
        }
        return URL(string: text)
    }
}

public struct ProjectArtifact: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable { case dependencies, build }
    public var url: URL
    public var kind: Kind
    public var bytes: Int64
    public var id: String { url.path }

    public init(url: URL, kind: Kind, bytes: Int64) {
        self.url = url
        self.kind = kind
        self.bytes = bytes
    }

    public var restoreHint: String {
        switch url.lastPathComponent {
        case "node_modules": "npm install"
        case ".venv", "venv", "env": "python3 -m venv .venv && pip install -r requirements.txt"
        case "Pods": "pod install"
        case "target": "cargo build"
        case ".next", ".nuxt", ".svelte-kit", ".turbo", ".parcel-cache", ".angular", ".expo": "npm run dev / build"
        default: "npm run build"
        }
    }
}

public struct Project: Sendable, Hashable, Identifiable {
    public var url: URL
    public var name: String
    public var kind: ProjectKind
    public var git: GitStatus?
    public var lastActivity: Date?
    public var artifacts: [ProjectArtifact]
    public var scripts: [String]
    public var description: String?

    public var id: String { url.path }

    public init(url: URL, name: String, kind: ProjectKind, git: GitStatus?, lastActivity: Date?, artifacts: [ProjectArtifact], scripts: [String], description: String? = nil) {
        self.url = url
        self.name = name
        self.kind = kind
        self.git = git
        self.lastActivity = lastActivity
        self.artifacts = artifacts
        self.scripts = scripts
        self.description = description
    }

    public var artifactBytes: Int64 { artifacts.reduce(0) { $0 + $1.bytes } }

    public func isInactive(days: Int, now: Date = Date()) -> Bool {
        guard let lastActivity else { return true }
        return now.timeIntervalSince(lastActivity) > Double(days) * 86_400
    }

    /// Çalıştırılabilecek ilk geliştirme komutu.
    public var devCommand: String? {
        for name in ["dev", "start", "serve", "preview"] where scripts.contains(name) {
            return name == "start" ? "npm start" : "npm run \(name)"
        }
        return nil
    }
}

public enum ProjectScanner {
    /// Varsayılan proje kökleri: var olanlar.
    public static func defaultRoots(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        uniqueFolders(
            ["Documents/GitHub", "Developer", "Projects", "Code", "code", "dev", "Sites", "Documents/Projects", "Desktop/Projects"]
                .map { home.appendingPathComponent($0, isDirectory: true) }
                .filter { isDirectory($0) }
        )
    }

    /// Aynı klasörü gösteren yolları (büyük/küçük harf duyarsız disklerde "Code" ve "code",
    /// sembolik bağlantılar) tekilleştirir; ilk görüleni tutar.
    public static func uniqueFolders(_ urls: [URL]) -> [URL] {
        var seen = Set<NSObject>()
        var seenPaths = Set<String>()
        return urls.filter { url in
            if let id = (try? url.resourceValues(forKeys: [.fileResourceIdentifierKey]))?.fileResourceIdentifier as? NSObject {
                return seen.insert(id).inserted
            }
            return seenPaths.insert(url.standardizedFileURL.resolvingSymlinksInPath().path.lowercased()).inserted
        }
    }

    static let dependencyNames: Set<String> = ["node_modules", ".venv", "venv", "Pods"]
    static let buildNames: Set<String> = ["dist", "out", "build", ".next", ".nuxt", ".svelte-kit", ".turbo", ".parcel-cache", ".angular", ".expo", "target", "DerivedData", ".pytest_cache", ".build"]
    static let skipNames: Set<String> = [".git", ".hg", ".svn", ".idea", ".vscode", ".DS_Store"]

    /// Kökler altındaki projeleri bulur. Her kökün doğrudan alt klasörü bir projedir.
    public static func scan(roots: [URL], includeGit: Bool = true, measure: Bool = true) async -> [Project] {
        var folders: [URL] = []
        for root in uniqueFolders(roots) {
            let children = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
            for child in children where isDirectory(child) && !isPackage(child) {
                folders.append(child)
            }
        }
        // Aynı anda en fazla `width` proje: disk ve git süreçleri boğulmasın
        let width = max(2, min(8, ProcessInfo.processInfo.activeProcessorCount))
        return await withTaskGroup(of: Project?.self) { group in
            var iterator = folders.makeIterator()
            for _ in 0..<width {
                guard let folder = iterator.next() else { break }
                group.addTask(priority: .utility) { inspect(folder, includeGit: includeGit, measure: measure) }
            }
            var projects: [Project] = []
            for await project in group {
                if let project { projects.append(project) }
                if let folder = iterator.next() {
                    group.addTask(priority: .utility) { inspect(folder, includeGit: includeGit, measure: measure) }
                }
            }
            return projects.sorted { ($0.lastActivity ?? .distantPast) > ($1.lastActivity ?? .distantPast) }
        }
    }

    public static func inspect(_ folder: URL, includeGit: Bool = true, measure: Bool = true) -> Project? {
        let fm = FileManager.default
        let names = Set((try? fm.contentsOfDirectory(atPath: folder.path)) ?? [])
        if names.isEmpty { return nil }

        let kind = detectKind(names: names, folder: folder)
        var scripts: [String] = []
        var description: String?
        if names.contains("package.json"), let pkg = readPackageJSON(folder.appendingPathComponent("package.json")) {
            scripts = pkg.scripts
            description = pkg.description
        }

        var git: GitStatus?
        if includeGit, names.contains(".git") {
            git = gitStatus(at: folder)
        }

        let artifactURLs = findArtifacts(in: folder, maxDepth: 3)
        let artifacts: [ProjectArtifact] = artifactURLs.map { url, kind in
            ProjectArtifact(url: url, kind: kind, bytes: measure ? SizeCalculator.size(of: url) : 0)
        }.filter { !measure || $0.bytes > 0 }

        var last = newestModification(in: folder, excluding: Set(artifactURLs.map { $0.0.path }), depth: 2)
        if let commit = git?.lastCommit, last == nil || commit > last! { last = commit }

        return Project(
            url: folder,
            name: folder.lastPathComponent,
            kind: kind,
            git: git,
            lastActivity: last,
            artifacts: artifacts.sorted { $0.bytes > $1.bytes },
            scripts: scripts,
            description: description
        )
    }

    static func detectKind(names: Set<String>, folder: URL) -> ProjectKind {
        if names.contains("Package.swift") || names.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }) { return .swift }
        if names.contains("manage.py") { return .django }
        if names.contains("package.json") { return .node }
        if names.contains("Cargo.toml") { return .rust }
        if names.contains("go.mod") { return .go }
        if names.contains("requirements.txt") || names.contains("pyproject.toml") || names.contains("setup.py") || names.contains("main.py") { return .python }
        if names.contains("index.html") { return .web }
        return .other
    }

    struct PackageInfo { var scripts: [String]; var description: String? }

    static func readPackageJSON(_ url: URL) -> PackageInfo? {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let scripts = (json["scripts"] as? [String: Any]).map { Array($0.keys).sorted() } ?? []
        let description = (json["description"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return PackageInfo(scripts: scripts, description: description)
    }

    /// Yeniden oluşturulabilir klasörleri bulur; içlerine inmez.
    public static func findArtifacts(in root: URL, maxDepth: Int) -> [(URL, ProjectArtifact.Kind)] {
        var found: [(URL, ProjectArtifact.Kind)] = []
        func walk(_ dir: URL, depth: Int) {
            guard depth <= maxDepth else { return }
            let fm = FileManager.default
            guard let names = try? fm.contentsOfDirectory(atPath: dir.path) else { return }
            let siblings = Set(names)
            for name in names {
                if skipNames.contains(name) { continue }
                let url = dir.appendingPathComponent(name, isDirectory: true)
                guard isDirectory(url), !isSymlink(url) else { continue }
                if let kind = classify(name: name, url: url, siblings: siblings) {
                    found.append((url, kind))
                    continue
                }
                if name.hasPrefix(".") { continue }
                walk(url, depth: depth + 1)
            }
        }
        walk(root, depth: 1)
        return found
    }

    static func classify(name: String, url: URL, siblings: Set<String>) -> ProjectArtifact.Kind? {
        let fm = FileManager.default
        switch name {
        case "node_modules":
            // package.json yoksa "npm install" ile geri getirilemez
            return siblings.contains("package.json") ? .dependencies : nil
        case ".venv", "venv", "env":
            // Bağımlılık listesi yoksa sanal ortam yeniden kurulamaz
            guard fm.fileExists(atPath: url.appendingPathComponent("pyvenv.cfg").path) else { return nil }
            let specs = ["pyproject.toml", "setup.py", "setup.cfg", "Pipfile", "uv.lock", "poetry.lock", "environment.yml"]
            let hasSpec = specs.contains(where: siblings.contains) || siblings.contains { $0.hasPrefix("requirements") && $0.hasSuffix(".txt") }
            return hasSpec ? .dependencies : nil
        case "Pods":
            return siblings.contains("Podfile") ? .dependencies : nil
        case "target":
            return siblings.contains("Cargo.toml") ? .build : nil
        case ".build":
            return siblings.contains("Package.swift") ? .build : nil
        case "dist", "out", "build":
            let markers = ["package.json", "pyproject.toml", "setup.py", "electron-builder.yml", "vite.config.ts", "vite.config.js"]
            guard markers.contains(where: siblings.contains) else { return nil }
            // "build" ve "out" bazen kaynak içerir (electron-builder simgeleri, eski
            // webpack betikleri). Git deposunda yalnızca yok sayılan (.gitignore)
            // klasörler; git yoksa yalnızca "dist" çıktı sayılır.
            switch gitIgnoreState(of: url) {
            case .ignored: return .build
            case .tracked: return nil
            case .noRepository: return name == "dist" ? .build : nil
            }
        default:
            return buildNames.contains(name) && name.hasPrefix(".") ? .build : nil
        }
    }

    enum GitIgnoreState { case ignored, tracked, noRepository }

    /// Bir yol git tarafından yok sayılıyor mu? (`git check-ignore`)
    static func gitIgnoreState(of url: URL) -> GitIgnoreState {
        let parent = url.deletingLastPathComponent()
        let result = Shell.run("/usr/bin/git", ["-C", parent.path, "check-ignore", "-q", url.lastPathComponent], timeout: 5)
        switch result.status {
        case 0: return .ignored
        case 1: return .tracked
        default: return .noRepository
        }
    }

    /// Klasördeki (yeniden oluşturulabilir klasörler hariç) en yeni değişiklik tarihi.
    static func newestModification(in root: URL, excluding: Set<String>, depth: Int) -> Date? {
        // Klasörün kendi tarihi: içine bir şey eklenip silindiğinde değişir
        var newest: Date? = try? root.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        func walk(_ dir: URL, level: Int) {
            guard let items = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey], options: []) else { return }
            for item in items {
                let name = item.lastPathComponent
                if name == ".DS_Store" || name == ".git" { continue }
                if excluding.contains(item.path) { continue }
                let values = try? item.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey])
                if let date = values?.contentModificationDate, newest == nil || date > newest! { newest = date }
                if values?.isDirectory == true, level < depth, !name.hasPrefix(".") {
                    walk(item, level: level + 1)
                }
            }
        }
        walk(root, level: 1)
        return newest
    }

    public static func gitStatus(at folder: URL) -> GitStatus? {
        let git = "/usr/bin/git"
        let base = ["-C", folder.path, "-c", "core.fsmonitor=false", "-c", "core.untrackedCache=false"]
        let status = Shell.run(git, base + ["status", "--porcelain=v2", "--branch"], timeout: 8)
        guard status.ok else { return nil }
        var result = GitStatus.parse(porcelain: status.output)
        let log = Shell.run(git, base + ["log", "-1", "--format=%ct"], timeout: 5)
        if log.ok, let seconds = TimeInterval(log.output.trimmingCharacters(in: .whitespacesAndNewlines)) {
            result.lastCommit = Date(timeIntervalSince1970: seconds)
        }
        let remote = Shell.run(git, base + ["remote", "get-url", "origin"], timeout: 5)
        if remote.ok { result.remoteURL = GitStatus.webURL(fromRemote: remote.output) }
        return result
    }

    static func isDirectory(_ url: URL) -> Bool {
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
    }

    /// Paket mi (.app, .photoslibrary…)? Yalnızca uzantıya bakar: `isPackage` kaynak değeri
    /// genişletilmiş öznitelik okur ve iCloud Drive yanıt vermediğinde bütün taramayı
    /// bekletiyordu. Proje klasörlerinin uzantısı olmaz.
    static let packageExtensions: Set<String> = [
        "app", "bundle", "framework", "plugin", "kext", "appex", "xpc",
        "photoslibrary", "musiclibrary", "tvlibrary", "photolibrary", "fcpbundle", "lrlibrary",
        "xcarchive", "xcodeproj", "xcworkspace", "playground", "rtfd", "pages", "numbers", "key",
        "logicx", "band", "imovielibrary", "dvdmedia",
    ]

    static func isPackage(_ url: URL) -> Bool {
        packageExtensions.contains(url.pathExtension.lowercased())
    }

    static func isSymlink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }
}
