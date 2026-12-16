import Foundation
import Testing
@testable import FerahCore

@Suite("Biçimlendirme")
struct FormatTests {
    @Test func bytes() {
        #expect(Format.bytes(0) == "0 bayt")
        #expect(Format.bytes(512) == "512 bayt")
        #expect(Format.bytes(1_500) == "2 KB")
        #expect(Format.bytes(850_000_000) == "850 MB")
        #expect(Format.bytes(4_380_000_000) == "4,4 GB")
        #expect(Format.bytes(12_400_000_000) == "12 GB")
        #expect(Format.bytes(1_200_000_000_000) == "1,2 TB")
    }

    @Test func relative() {
        let now = Date()
        #expect(Format.relative(now.addingTimeInterval(-20), now: now) == "az önce")
        #expect(Format.relative(now.addingTimeInterval(-600), now: now) == "10 dk önce")
        #expect(Format.relative(now.addingTimeInterval(-3 * 3600), now: now) == "3 saat önce")
        #expect(Format.relative(now.addingTimeInterval(-30 * 3600), now: now) == "dün")
        #expect(Format.relative(now.addingTimeInterval(-5 * 86400), now: now) == "5 gün önce")
        #expect(Format.relative(now.addingTimeInterval(-70 * 86400), now: now) == "2 ay önce")
        #expect(Format.relative(now.addingTimeInterval(-800 * 86400), now: now) == "2 yıl önce")
        #expect(Format.relative(nil) == "bilinmiyor")
    }

    @Test func shortPath() {
        let home = URL(fileURLWithPath: "/Users/deneme")
        #expect(Format.shortPath(URL(fileURLWithPath: "/Users/deneme/Library/Caches"), home: home) == "~/Library/Caches")
        #expect(Format.shortPath(URL(fileURLWithPath: "/Users/deneme"), home: home) == "~")
        #expect(Format.shortPath(URL(fileURLWithPath: "/opt/homebrew"), home: home) == "/opt/homebrew")
    }

    @Test func percent() {
        #expect(Format.percent(0.904) == "%90")
        #expect(Format.percent(1.4) == "%100")
    }
}

@Suite("Git durumu")
struct GitTests {
    @Test func parsePorcelain() {
        let text = """
        # branch.oid 1a2b3c
        # branch.head main
        # branch.upstream origin/main
        # branch.ab +2 -1
        1 .M N... 100644 100644 100644 aaa bbb Sources/a.swift
        1 M. N... 100644 100644 100644 aaa bbb README.md
        ? yeni-dosya.txt
        ? baska.txt
        """
        let status = GitStatus.parse(porcelain: text)
        #expect(status.branch == "main")
        #expect(status.hasUpstream)
        #expect(status.ahead == 2)
        #expect(status.behind == 1)
        #expect(status.changes == 2)
        #expect(status.untracked == 2)
        #expect(!status.isClean)
    }

    @Test func cleanRepository() {
        let status = GitStatus.parse(porcelain: "# branch.oid abc\n# branch.head dev\n")
        #expect(status.branch == "dev")
        #expect(!status.hasUpstream)
        #expect(status.isClean)
    }

    @Test func remoteURLs() {
        #expect(GitStatus.webURL(fromRemote: "git@github.com:kisi/depo.git")?.absoluteString == "https://github.com/kisi/depo")
        #expect(GitStatus.webURL(fromRemote: "https://github.com/kisi/depo.git\n")?.absoluteString == "https://github.com/kisi/depo")
        #expect(GitStatus.webURL(fromRemote: "https://kisi:gizli@github.com/kisi/depo.git")?.absoluteString == "https://github.com/kisi/depo")
        #expect(GitStatus.webURL(fromRemote: "") == nil)
    }
}

@Suite("Portlar")
struct PortTests {
    @Test func onlyWebServersGetABrowserButton() {
        let vite = ListeningPort(pid: 1, process: "node", port: 5173, localOnly: true, projectName: "site")
        let postgres = ListeningPort(pid: 2, process: "postgres", port: 5432, localOnly: true, projectName: "api")
        let redis = ListeningPort(pid: 3, process: "redis-server", port: 6379, localOnly: true)
        let system = ListeningPort(pid: 4, process: "ControlCenter", port: 7000, localOnly: false)
        #expect(vite.servesWeb)
        #expect(!postgres.servesWeb)
        #expect(!redis.servesWeb)
        #expect(!system.servesWeb)
    }

    @Test func parseLsof() {
        let text = """
        p123
        cnode
        f23
        n*:5173
        f24
        n[::1]:5173
        p456
        cpostgres
        f5
        n127.0.0.1:5432
        p789
        cControlCenter
        f9
        n*:7000
        """
        let ports = PortScanner.parseLsof(text)
        #expect(ports.count == 3)
        #expect(ports[0].port == 5173)
        #expect(ports[0].process == "node")
        #expect(ports[0].localOnly == false)
        #expect(ports[1].localOnly == true)
        #expect(ports[2].looksLikeDevServer == false)
        #expect(ports[2].isStoppable == false)
    }

    @Test func parseCwd() {
        let map = PortScanner.parseCwd("p12\nfcwd\nn/Users/a/proje\np13\nfcwd\nn/\n")
        #expect(map[12]?.path == "/Users/a/proje")
        #expect(map[13]?.path == "/")
    }

    @Test func projectName() {
        let roots = [URL(fileURLWithPath: "/Users/a/Documents/GitHub")]
        #expect(PortScanner.projectName(for: URL(fileURLWithPath: "/Users/a/Documents/GitHub/site/web"), roots: roots) == "site")
        #expect(PortScanner.projectName(for: URL(fileURLWithPath: "/Users/a/Desktop"), roots: roots) == nil)
    }

    @Test func summaries() {
        let cwd = URL(fileURLWithPath: "/p/ai")
        let tsx = ListeningPort(pid: 1, process: "node", port: 8787, localOnly: true,
                                commandLine: "node --import file:///p/ai/node_modules/tsx/dist/loader.mjs /p/ai/server/index.ts", cwd: cwd)
        #expect(tsx.summary == "tsx · server/index.ts")
        let vite = ListeningPort(pid: 2, process: "node", port: 5173, localOnly: true,
                                 commandLine: "node /p/site/node_modules/.bin/vite --host")
        #expect(vite.summary == "vite")
        let django = ListeningPort(pid: 3, process: "Python", port: 8000, localOnly: true,
                                   commandLine: "/usr/bin/python3 manage.py runserver")
        #expect(django.summary == "manage.py runserver")
        let claude = ListeningPort(pid: 4, process: "claude", port: 55000, localOnly: true, projectName: "bir-proje")
        #expect(claude.isStoppable == false)
        #expect(claude.looksLikeDevServer == false)
    }
}

@Suite("Temizlik")
struct CleanupTests {
    /// Geçici bir ev klasörü kurar.
    private func makeHome() throws -> URL {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        return home
    }

    private func write(_ bytes: Int, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 7, count: bytes).write(to: url)
    }

    @Test func findsKnownCachesAndProjects() async throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }

        try write(2_000_000, to: home.appendingPathComponent(".npm/_cacache/content/a.bin"))
        try write(60_000_000, to: home.appendingPathComponent("Library/Caches/com.example.editor/blob.bin"))
        try write(10_000, to: home.appendingPathComponent("Library/Caches/com.example.tiny/blob.bin"))
        try write(70_000_000, to: home.appendingPathComponent("Library/Caches/com.apple.Something/blob.bin"))

        let projects = home.appendingPathComponent("Code")
        try write(100, to: projects.appendingPathComponent("site/package.json"))
        try write(3_000_000, to: projects.appendingPathComponent("site/node_modules/react/index.js"))
        try write(2_000_000, to: projects.appendingPathComponent("site/dist/app.js"))
        try write(100, to: projects.appendingPathComponent("notes/README.md"))
        try write(10, to: projects.appendingPathComponent("api/.venv/pyvenv.cfg"))
        try write(10, to: projects.appendingPathComponent("api/requirements.txt"))
        try write(1_500_000, to: projects.appendingPathComponent("api/.venv/lib/x.so"))

        var scanner = CleanupScanner(home: home, projectRoots: [projects])
        scanner.minimumCacheBytes = 50_000_000
        let items = await scanner.scanAll()
        let ids = Set(items.map(\.id))

        #expect(ids.contains("npm"))
        #expect(ids.contains("cache:com.example.editor"))
        #expect(!ids.contains("cache:com.example.tiny"), "Küçük önbellekler gösterilmemeli")
        #expect(!ids.contains("cache:com.apple.Something"), "Apple önbellekleri önerilmemeli")
        #expect(ids.contains("projects:active"))
        #expect(ids.contains("projects:builds"))

        let deps = try #require(items.first { $0.id == "projects:active" })
        let labels = Set(deps.entries.compactMap(\.label))
        #expect(labels.contains("site › node_modules"))
        #expect(labels.contains("api › .venv"))
        #expect(deps.safety == .review)
    }

    @Test func distWithoutMarkerIsIgnored() throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        // package.json yoksa "dist" bir kaynak klasörü olabilir: dokunma
        try write(1_000, to: home.appendingPathComponent("proje/dist/belge.txt"))
        try write(1_000, to: home.appendingPathComponent("proje/build/notlar.txt"))
        let found = ProjectScanner.findArtifacts(in: home.appendingPathComponent("proje"), maxDepth: 3)
        #expect(found.isEmpty)
    }

    @Test func sleepingProjects() {
        let old = Date().addingTimeInterval(-90 * 86400)
        let project = Project(url: URL(fileURLWithPath: "/x/eski"), name: "eski", kind: .node, git: nil, lastActivity: old,
                              artifacts: [ProjectArtifact(url: URL(fileURLWithPath: "/x/eski/node_modules"), kind: .dependencies, bytes: 5_000_000)],
                              scripts: ["dev"])
        let items = CleanupScanner.items(from: [project], inactiveDays: 30)
        #expect(items.count == 1)
        #expect(items[0].id == "projects:sleeping")
        #expect(items[0].safety == .safe)
        #expect(project.devCommand == "npm run dev")
    }

    @Test func downloadsInstallers() throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try write(3_000_000, to: home.appendingPathComponent("Downloads/Uygulama.dmg"))
        try write(3_000_000, to: home.appendingPathComponent("Downloads/yeni-belge.pdf"))
        let items = CleanupScanner(home: home, projectRoots: []).scanDownloads()
        #expect(items.map(\.id) == ["downloads:installers"])
        #expect(items[0].entries.first?.url.lastPathComponent == "Uygulama.dmg")
    }

    @Test func cacheNames() {
        #expect(CacheNaming.displayName(forFolder: "com.spotify.client") == "Spotify")
        #expect(CacheNaming.displayName(forFolder: "com.adobe.PremierePro.27") == "Premiere Pro")
        #expect(CacheNaming.displayName(forFolder: "Google") == "Google")
        #expect(CacheNaming.bundlePrefixes(forFolder: "Google") == ["com.google.Chrome"])
    }
}

@Suite("Güvenlik")
struct SafetyTests {
    @Test func protectedLocations() {
        let home = URL(fileURLWithPath: "/Users/deneme")
        #expect(!Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme"), home: home))
        #expect(!Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/Documents"), home: home))
        #expect(!Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/Library/Caches"), home: home))
        #expect(!Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/.ssh/id_ed25519"), home: home))
        #expect(!Trash.isAllowed(URL(fileURLWithPath: "/System/Library"), home: home))
        #expect(!Trash.isAllowed(URL(fileURLWithPath: "/Users/baskasi/Library/Caches/x"), home: home))
        #expect(Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/Library/Caches/com.spotify.client"), home: home))
        #expect(Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/Code/site/node_modules"), home: home))
        // Kişisel veriler, diğer uygulamaların verileri ve bulut klasörleri
        for path in ["Library/Mail/V10", "Library/Containers/com.apple.Notes", "Library/Group Containers/x",
                     "Library/CloudStorage/GoogleDrive-a/Belge.pdf", "Library/Preferences/com.apple.finder.plist",
                     "Library/Messages", "Pictures/Photos Library.photoslibrary", "Pictures/Eski.photoslibrary/database",
                     ".Trash/eski.dmg", "library/mail/V10"] {
            #expect(!Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/" + path), home: home), "\(path) korunmalı")
        }
        // iPhone yedekleri tek tek taşınabilir
        #expect(Trash.isAllowed(URL(fileURLWithPath: "/Users/deneme/Library/Application Support/MobileSync/Backup/ABC123"), home: home))
    }

    @Test func trashMovesOnlyAllowed() throws {
        // Gerçek Çöp Kutusu'na dokunmamak için yalnızca reddedilen yolu dener
        let outcome = Trash.move([URL(fileURLWithPath: "/etc/hosts")])
        #expect(outcome.moved.isEmpty)
        #expect(outcome.failures.count == 1)
    }

    @Test func everyRulePathIsAllowed() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        for rule in CleanupCatalog.rules {
            for url in rule.urls(home: home) {
                // İçeriği ayrı ayrı önerilen kurallarda klasörün kendisi değil, çocukları taşınır
                let target = rule.itemizeChildren ? url.appendingPathComponent("ornek") : url
                #expect(Trash.isAllowed(target, home: home), "\(rule.id): \(target.path) korunan bir konum olmamalı")
            }
        }
    }
}

@Suite("Disk")
struct DiskTests {
    @Test func levels() {
        let gb: Int64 = 1_000_000_000
        #expect(DiskInfo(total: 500 * gb, available: 10 * gb, name: "").level == .critical)
        #expect(DiskInfo(total: 500 * gb, available: 40 * gb, name: "").level == .tight)
        #expect(DiskInfo(total: 500 * gb, available: 200 * gb, name: "").level == .comfortable)
        #expect(DiskInfo.current() != nil)
    }

    @Test func shellTimeout() {
        let started = Date()
        let result = Shell.run("/bin/sleep", ["5"], timeout: 0.5)
        #expect(!result.ok)
        #expect(Date().timeIntervalSince(started) < 3)
    }

    @Test func shellOutput() {
        let result = Shell.run("/bin/echo", ["merhaba"])
        #expect(result.ok)
        #expect(result.output == "merhaba\n")
    }
}

// MARK: Düşük alan uyarısı

@Test func lowSpaceAlertFiresOnceThenWaits() {
    let policy = LowSpaceAlertPolicy(cooldown: 3600)
    var state = LowSpaceAlertPolicy.State()
    let start = Date(timeIntervalSince1970: 1_000_000)
    #expect(policy.evaluate(.critical, state: &state, now: start))
    #expect(!policy.evaluate(.critical, state: &state, now: start.addingTimeInterval(60)))
    #expect(!policy.evaluate(.tight, state: &state, now: start.addingTimeInterval(120)))
    #expect(policy.evaluate(.critical, state: &state, now: start.addingTimeInterval(3700)))
}

@Test func lowSpaceAlertRearmsAfterRecovery() {
    let policy = LowSpaceAlertPolicy(cooldown: 3600)
    var state = LowSpaceAlertPolicy.State()
    let start = Date(timeIntervalSince1970: 1_000_000)
    #expect(policy.evaluate(.critical, state: &state, now: start))
    #expect(!policy.evaluate(.comfortable, state: &state, now: start.addingTimeInterval(60)))
    #expect(policy.evaluate(.critical, state: &state, now: start.addingTimeInterval(120)))
}

@Test func lowSpaceAlertIgnoresTightDisks() {
    let policy = LowSpaceAlertPolicy()
    var state = LowSpaceAlertPolicy.State()
    #expect(!policy.evaluate(.tight, state: &state))
    #expect(!policy.evaluate(.comfortable, state: &state))
}

// MARK: Yapay zekâ modelleri

@Test func wildcardRulePathsExpandToSubfolders() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-wild-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: home) }
    let models = home.appendingPathComponent(".lmstudio/models")
    try FileManager.default.createDirectory(at: models.appendingPathComponent("yayinci-a/model-1"), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: models.appendingPathComponent("yayinci-b"), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: models.appendingPathComponent(".gizli"), withIntermediateDirectories: true)
    try Data("x".utf8).write(to: models.appendingPathComponent("not.txt"))
    let rule = CleanupRule(id: "t", title: "t", detail: "", category: .ai, safety: .review, paths: ["~/.lmstudio/models/*"], itemizeChildren: true)
    #expect(rule.urls(home: home).map(\.lastPathComponent) == ["yayinci-a", "yayinci-b"])
}

@Test func lmStudioModelsAreListedOneByOne() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-lms-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: home) }
    let publisher = home.appendingPathComponent(".lmstudio/models/topluluk")
    for name in ["kucuk-model", "buyuk-model"] {
        let folder = publisher.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(count: name == "buyuk-model" ? 3_000_000 : 1_500_000).write(to: folder.appendingPathComponent("model.gguf"))
    }
    let scanner = CleanupScanner(home: home, projectRoots: [])
    let rule = try #require(CleanupCatalog.rules.first { $0.id == "lmstudio-models" })
    let item = try #require(scanner.scanRule(rule))
    #expect(item.category == .ai)
    #expect(item.safety == .review)
    #expect(item.entries.map(\.url.lastPathComponent) == ["buyuk-model", "kucuk-model"])
}

@Test func ollamaModelNamesComeFromManifests() throws {
    let models = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-ollama-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: models) }
    let library = models.appendingPathComponent("manifests/registry.ollama.ai/library")
    for (name, tag) in [("qwen3.5", "9b"), ("nomic-embed-text", "latest")] {
        try FileManager.default.createDirectory(at: library.appendingPathComponent(name), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: library.appendingPathComponent(name).appendingPathComponent(tag))
    }
    let user = models.appendingPathComponent("manifests/registry.ollama.ai/ali/ozel-model")
    try FileManager.default.createDirectory(at: user, withIntermediateDirectories: true)
    try Data("{}".utf8).write(to: user.appendingPathComponent("latest"))
    #expect(OllamaLibrary.modelNames(in: models) == ["ali/ozel-model", "nomic-embed-text", "qwen3.5:9b"])
}

// MARK: Geri alma

@Test func restoreMovesItemsBackAndSkipsRecreatedOnes() throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-undo-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: base) }
    let trash = base.appendingPathComponent("cop")
    try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)

    // Eski yeri boş: geri döner (ara klasörler de oluşturulur)
    let movedA = trash.appendingPathComponent("node_modules")
    try FileManager.default.createDirectory(at: movedA, withIntermediateDirectories: true)
    try Data("a".utf8).write(to: movedA.appendingPathComponent("paket.json"))
    let originalA = base.appendingPathComponent("proje/node_modules")

    // Eski yerinde araç yeni bir klasör oluşturmuş: dokunulmaz
    let movedB = trash.appendingPathComponent("_cacache")
    try FileManager.default.createDirectory(at: movedB, withIntermediateDirectories: true)
    let originalB = base.appendingPathComponent(".npm/_cacache")
    try FileManager.default.createDirectory(at: originalB, withIntermediateDirectories: true)

    // Çöp Kutusu boşaltılmış ve aynı adla başka bir şey atılmış: dokunulmaz
    let movedC = trash.appendingPathComponent("rapor.pdf")
    try Data("eski".utf8).write(to: movedC)
    let staleNumber = Trash.fileNumber(of: movedC)
    try FileManager.default.removeItem(at: movedC)
    try Data("yeni".utf8).write(to: movedC)
    let originalC = base.appendingPathComponent("Belgeler/rapor.pdf")

    let result = Trash.restore([
        Trash.Restorable(original: originalA, inTrash: movedA, bytes: 1_000, fileNumber: Trash.fileNumber(of: movedA)),
        Trash.Restorable(original: originalB, inTrash: movedB, bytes: 2_000),
        Trash.Restorable(original: originalC, inTrash: movedC, bytes: 4_000, fileNumber: staleNumber.map { $0 + 1_000_000 }),
    ])
    #expect(result.restored == 1)
    #expect(result.skipped == 2)
    #expect(result.bytes == 1_000)
    #expect(!FileManager.default.fileExists(atPath: originalC.path))
    #expect(FileManager.default.fileExists(atPath: originalA.appendingPathComponent("paket.json").path))
    #expect(!FileManager.default.fileExists(atPath: movedA.path))
    #expect(FileManager.default.fileExists(atPath: movedB.path))
}

// MARK: Disk haritası

@Test func folderMapMeasuresChildrenAndSkipsLinks() async throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-map-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: base) }
    let fm = FileManager.default
    try fm.createDirectory(at: base.appendingPathComponent("buyuk/ic"), withIntermediateDirectories: true)
    try Data(count: 2_000_000).write(to: base.appendingPathComponent("buyuk/ic/video.mov"))
    try fm.createDirectory(at: base.appendingPathComponent("Uygulama.app/Contents"), withIntermediateDirectories: true)
    try Data(count: 300_000).write(to: base.appendingPathComponent("Uygulama.app/Contents/ikili"))
    try Data(count: 500_000).write(to: base.appendingPathComponent(".gizli-dosya"))
    try fm.createSymbolicLink(at: base.appendingPathComponent("baglanti"), withDestinationURL: base.appendingPathComponent("buyuk"))

    let seen = Counter()
    let entries = await FolderMap.measure(base, width: 2) { _ in await seen.increment() }
    #expect(entries.map(\.name) == ["buyuk", ".gizli-dosya", "Uygulama.app"])
    #expect(entries[0].isFolder)
    #expect(!entries[2].isFolder, "uygulama paketleri içine girilen klasör sayılmaz")
    #expect(entries[0].bytes >= 2_000_000)
    #expect(await seen.value == 3)
}

@Test func folderMapRemovalUpdatesAncestors() {
    let home = URL(fileURLWithPath: "/Users/deneme")
    let movies = home.appendingPathComponent("Movies")
    let project = movies.appendingPathComponent("Proje")
    var cache: [String: [FolderEntry]] = [
        home.path: [FolderEntry(url: movies, bytes: 100, isFolder: true), FolderEntry(url: home.appendingPathComponent("Music"), bytes: 10, isFolder: true)],
        movies.path: [FolderEntry(url: project, bytes: 60, isFolder: true), FolderEntry(url: movies.appendingPathComponent("a.mov"), bytes: 40, isFolder: false)],
        project.path: [FolderEntry(url: project.appendingPathComponent("x"), bytes: 60, isFolder: false)],
    ]
    FolderMap.applyRemoval(of: project, bytes: 60, to: &cache)
    #expect(cache[home.path]?.first?.bytes == 40)
    #expect(cache[movies.path]?.map(\.name) == ["a.mov"])
    #expect(cache[project.path] == nil)
}

actor Counter {
    private(set) var value = 0
    func increment() { value += 1 }
}

@Test func sizeCalculatorSkipsProtectedFolders() throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-skip-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: base) }
    let fm = FileManager.default
    try fm.createDirectory(at: base.appendingPathComponent("Library/Containers/baska.uygulama"), withIntermediateDirectories: true)
    try Data(count: 3_000_000).write(to: base.appendingPathComponent("Library/Containers/baska.uygulama/veri"))
    try fm.createDirectory(at: base.appendingPathComponent("Library/Caches"), withIntermediateDirectories: true)
    try Data(count: 1_000_000).write(to: base.appendingPathComponent("Library/Caches/onbellek"))
    let skipping = FolderMap.protectedPaths(home: base)
    #expect(skipping.contains(base.appendingPathComponent("Library/Containers").path))
    let summary = SizeCalculator.summary(of: base.appendingPathComponent("Library"), skipping: skipping)
    #expect(summary.bytes >= 1_000_000)
    #expect(summary.bytes < 3_000_000, "korumalı klasörün içi sayılmamalı")
}

// MARK: Yeniden oluşturulabilir klasör kuralları

@Test func unrebuildableFoldersAreNotOffered() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-rules-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let fm = FileManager.default
    func make(_ path: String, _ bytes: Int = 10) throws {
        let url = root.appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(count: bytes).write(to: url)
    }
    // Bağımlılık listesi olmayan sanal ortam: yeniden kurulamaz
    try make("betik/.venv/pyvenv.cfg")
    try make("betik/.venv/lib/x.so", 500_000)
    // package.json olmayan node_modules
    try make("yarim/node_modules/a/index.js", 500_000)
    // Git deposunda izlenen build klasörü (electron-builder simgeleri)
    try make("masaustu/package.json")
    try make("masaustu/build/icon.icns", 500_000)
    // Git deposunda yok sayılan dist: çıktı
    try make("masaustu/dist/main.js", 500_000)
    try make("masaustu/.gitignore")
    try Data("dist/\n".utf8).write(to: root.appendingPathComponent("masaustu/.gitignore"))
    let git = Shell.run("/usr/bin/git", ["-C", root.appendingPathComponent("masaustu").path, "init", "-q"])
    try #require(git.status == 0)
    _ = Shell.run("/usr/bin/git", ["-C", root.appendingPathComponent("masaustu").path, "add", "build/icon.icns"])

    let artifacts = { (name: String) in
        ProjectScanner.findArtifacts(in: root.appendingPathComponent(name), maxDepth: 3).map { $0.0.lastPathComponent }.sorted()
    }
    #expect(artifacts("betik").isEmpty)
    #expect(artifacts("yarim").isEmpty)
    #expect(artifacts("masaustu") == ["dist"])
}

@Test func caseInsensitiveDuplicateRootsAreMerged() throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-roots-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: base) }
    try FileManager.default.createDirectory(at: base.appendingPathComponent("Code"), withIntermediateDirectories: true)
    let roots = ProjectScanner.uniqueFolders([base.appendingPathComponent("Code"), base.appendingPathComponent("code"), base.appendingPathComponent("Code")])
    // APFS varsayılan olarak büyük/küçük harf duyarsızdır: üçü aynı klasör
    #expect(roots.count == 1)
}

// MARK: İndirilenler

@Test func oldDownloadFoldersLookInside() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("ferah-dl-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: home) }
    let fm = FileManager.default
    func make(_ path: String, bytes: Int) throws -> URL {
        let url = home.appendingPathComponent("Downloads/" + path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(count: bytes).write(to: url)
        return url
    }
    // İçinde yakın zamanda değişmiş bir dosya olan klasör: eski sayılmaz
    let recent = try make("aktif/alt/notlar.txt", bytes: 2_000_000)
    // Bütün içeriği eski olan klasör: eski sayılır
    _ = try make("eski/video.mov", bytes: 2_000_000)

    var scanner = CleanupScanner(home: home, projectRoots: [])
    scanner.now = Date().addingTimeInterval(200 * 86_400)
    try fm.setAttributes([.modificationDate: Date().addingTimeInterval(150 * 86_400)], ofItemAtPath: recent.path)

    let old = scanner.scanDownloads().first { $0.id == "downloads:old" }
    #expect(old?.entries.map(\.url.lastPathComponent) == ["eski"])
}
