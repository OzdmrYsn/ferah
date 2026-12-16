import FerahCore
import Foundation

/// Ekran görüntüleri ve tanıtım için örnek veriler. Gerçek kişisel bilgi içermez.
@MainActor
enum DemoData {
    static func install(into model: AppModel) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        func url(_ path: String) -> URL { home.appendingPathComponent(path) }
        let now = Date()
        func daysAgo(_ d: Double) -> Date { now.addingTimeInterval(-d * 86_400) }
        let gb: Int64 = 1_000_000_000
        let mb: Int64 = 1_000_000

        model.demoMode = true
        model.showOnboarding = false
        model.disk = DiskInfo(total: 494 * gb, available: 41_300 * mb, name: "Macintosh HD")
        model.trashBytes = 1_240 * mb
        model.lastScan = now.addingTimeInterval(-40)

        let root = url("Documents/GitHub")
        func project(_ name: String) -> URL { root.appendingPathComponent(name) }

        let homeMap: [(String, Int64, Bool)] = [
            ("Library", 148_200, true), ("Movies", 96_400, true), ("Documents", 63_800, true),
            ("Downloads", 23_100, true), ("Pictures", 18_300, true), ("Applications", 1_200, true),
            (".npm", 10_030, true), (".cache", 6_840, true), (".lmstudio", 6_700, true),
            (".ollama", 5_210, true), ("Desktop", 4_120, true), (".vscode", 3_080, true),
            ("Music", 2_270, true), (".docker", 940, true), ("Proje sunumu.key", 610, false),
            (".zsh_history", 1, false),
        ]
        model.mapCache[home.path] = homeMap.map { name, size, folder in
            FolderEntry(url: url(name), bytes: size * mb, isFolder: folder)
        }

        model.cleanupItems = [
            CleanupItem(id: "npm", title: "npm önbelleği", detail: "npm'in daha önce indirdiği paketlerin kopyaları. Projelerin etkilenmez.", category: .developer, safety: .safe,
                        entries: [CleanupEntry(url: url(".npm/_cacache"), bytes: 9_620 * mb), CleanupEntry(url: url(".npm/_npx"), bytes: 410 * mb)],
                        restore: "npm gerektiğinde paketleri yeniden indirir."),
            CleanupItem(id: "lmstudio-models", title: "LM Studio modelleri", detail: "LM Studio'ya indirdiğin yerel dil modelleri. Kullanmadıklarını tek tek kaldırabilirsin.", category: .ai, safety: .review,
                        entries: [CleanupEntry(url: url(".lmstudio/models/lmstudio-community/Qwen2.5-Coder-7B-Instruct-GGUF"), bytes: 4_680 * mb, modified: daysAgo(64)),
                                  CleanupEntry(url: url(".lmstudio/models/lmstudio-community/Llama-3.2-3B-Instruct-GGUF"), bytes: 2_020 * mb, modified: daysAgo(150))],
                        restore: "LM Studio'nun Keşfet sekmesinden yeniden indirilebilir."),
            CleanupItem(id: "ollama-models", title: "Ollama modelleri", detail: "Ollama'nın indirdiği tüm yerel modeller. Ollama modelleri tek bir klasörde paylaşımlı tuttuğu için hepsi birlikte taşınır.", category: .ai, safety: .review,
                        entries: [CleanupEntry(url: url(".ollama/models"), bytes: 5_210 * mb, label: "llama3.1:8b, nomic-embed-text")],
                        restore: "ollama pull <model> ile yeniden indirilir."),
            CleanupItem(id: "adobe-media-cache", title: "Adobe medya önbelleği", detail: "Premiere Pro ve After Effects'in videolarını hızlı oynatmak için ürettiği uyumlu ses ve önizleme dosyaları.", category: .creative, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Application Support/Adobe/Common/Media Cache Files"), bytes: 6_240 * mb)],
                        restore: "Projeyi açtığında Premiere yeniden oluşturur."),
            CleanupItem(id: "derived-data", title: "Xcode DerivedData", detail: "Xcode'un ara derleme dosyaları ve indeksleri.", category: .developer, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Developer/Xcode/DerivedData"), bytes: 4_380 * mb)],
                        restore: "Sonraki derlemede Xcode yeniden oluşturur."),
            CleanupItem(id: "projects:sleeping", title: "Uykudaki projelerin bağımlılıkları", detail: "30 günden uzun süredir dokunmadığın projelerdeki node_modules ve .venv klasörleri.", category: .projects, safety: .safe,
                        entries: [
                            CleanupEntry(url: project("eski-blog/node_modules"), bytes: 1_420 * mb, modified: daysAgo(212), label: "eski-blog › node_modules"),
                            CleanupEntry(url: project("kampanya-sitesi/node_modules"), bytes: 980 * mb, modified: daysAgo(96), label: "kampanya-sitesi › node_modules"),
                            CleanupEntry(url: project("veri-analizi/.venv"), bytes: 1_260 * mb, modified: daysAgo(58), label: "veri-analizi › .venv"),
                        ],
                        restore: "Projeye döndüğünde npm install ile geri gelir."),
            CleanupItem(id: "cache:Google", title: "Google Chrome önbelleği", detail: "Chrome'un web sayfası önbelleği. Oturumların ve geçmişin etkilenmez.", category: .apps, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Caches/Google"), bytes: 3_140 * mb)], bundlePrefixes: ["com.google.Chrome"]),
            CleanupItem(id: "cache:com.spotify.client", title: "Spotify önbelleği", detail: "Spotify'ın şarkı önbelleği. Çevrimdışı indirdiğin şarkılar da burada olabilir; silinirse yeniden indirilir.", category: .apps, safety: .review,
                        entries: [CleanupEntry(url: url("Library/Caches/com.spotify.client"), bytes: 2_910 * mb)]),
            CleanupItem(id: "downloads:installers", title: "Kurulum dosyaları", detail: "İndirdiğin .dmg ve .pkg dosyaları. Uygulama kurulduysa bunlara artık gerek yok.", category: .downloads, safety: .review,
                        entries: [
                            CleanupEntry(url: url("Downloads/Blender-4.3-arm64.dmg"), bytes: 412 * mb, modified: daysAgo(64)),
                            CleanupEntry(url: url("Downloads/Kurulum-Paketi-2.1.pkg"), bytes: 238 * mb, modified: daysAgo(12)),
                            CleanupEntry(url: url("Downloads/OBS-Studio-31.dmg"), bytes: 305 * mb, modified: daysAgo(140)),
                        ]),
            CleanupItem(id: "browsers-for-tests", title: "Test tarayıcıları", detail: "Playwright, Puppeteer ve Selenium'un indirdiği Chromium, Firefox ve WebKit kopyaları.", category: .developer, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Caches/ms-playwright"), bytes: 1_180 * mb)], restore: "npx playwright install ile geri gelir."),
            CleanupItem(id: "projects:builds", title: "Derleme çıktıları", detail: "dist, out, .next ve benzeri klasörler. İçlerinde paketlenmiş uygulama (.dmg) varsa saklamak isteyebilirsin.", category: .projects, safety: .review,
                        entries: [
                            CleanupEntry(url: project("portfolyo-sitesi/.next"), bytes: 320 * mb, modified: daysAgo(1), label: "portfolyo-sitesi › .next"),
                            CleanupEntry(url: project("masaustu-not/dist"), bytes: 488 * mb, modified: daysAgo(9), label: "masaustu-not › dist"),
                        ]),
            CleanupItem(id: "logs", title: "Uygulama günlükleri", detail: "Uygulamaların yazdığı günlük (log) ve tanı dosyaları.", category: .system, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Logs"), bytes: 870 * mb)]),
            CleanupItem(id: "pip", title: "pip ve uv önbelleği", detail: "Python paketlerinin indirilmiş kopyaları. Sanal ortamların etkilenmez.", category: .developer, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Caches/pip"), bytes: 640 * mb)]),
            CleanupItem(id: "homebrew", title: "Homebrew indirmeleri", detail: "Kurulumu bitmiş paketlerin indirilmiş arşivleri.", category: .developer, safety: .safe,
                        entries: [CleanupEntry(url: url("Library/Caches/Homebrew"), bytes: 420 * mb)]),
        ].sorted { $0.bytes > $1.bytes }

        model.selectedPaths = Set(model.cleanupItems.filter { $0.safety == .safe }.flatMap { $0.entries.map(\.id) })

        model.projects = [
            Project(url: project("portfolyo-sitesi"), name: "portfolyo-sitesi", kind: .node,
                    git: GitStatus(branch: "main", ahead: 2, hasUpstream: true, changes: 4, untracked: 1, remoteURL: URL(string: "https://github.com/ornek/portfolyo-sitesi")),
                    lastActivity: now.addingTimeInterval(-1_800), artifacts: [ProjectArtifact(url: project("portfolyo-sitesi/node_modules"), kind: .dependencies, bytes: 612 * mb)],
                    scripts: ["build", "dev"], description: "Kişisel portfolyo, Next.js ile"),
            Project(url: project("kahve-siparis-api"), name: "kahve-siparis-api", kind: .django,
                    git: GitStatus(branch: "siparis-durumu", hasUpstream: true, changes: 7, remoteURL: URL(string: "https://github.com/ornek/kahve-siparis-api")),
                    lastActivity: now.addingTimeInterval(-7_200), artifacts: [ProjectArtifact(url: project("kahve-siparis-api/.venv"), kind: .dependencies, bytes: 342 * mb)],
                    scripts: []),
            Project(url: project("notlar-ios"), name: "notlar-ios", kind: .swift,
                    git: GitStatus(branch: "main", hasUpstream: true, remoteURL: URL(string: "https://github.com/ornek/notlar-ios")),
                    lastActivity: daysAgo(2), artifacts: [], scripts: []),
            Project(url: project("hava-durumu-bot"), name: "hava-durumu-bot", kind: .python,
                    git: GitStatus(branch: "main", behind: 3, hasUpstream: true, remoteURL: URL(string: "https://github.com/ornek/hava-durumu-bot")),
                    lastActivity: daysAgo(6), artifacts: [ProjectArtifact(url: project("hava-durumu-bot/.venv"), kind: .dependencies, bytes: 188 * mb)], scripts: []),
            Project(url: project("masaustu-not"), name: "masaustu-not", kind: .node,
                    git: GitStatus(branch: "main", hasUpstream: true, remoteURL: URL(string: "https://github.com/ornek/masaustu-not")),
                    lastActivity: daysAgo(9), artifacts: [ProjectArtifact(url: project("masaustu-not/node_modules"), kind: .dependencies, bytes: 506 * mb), ProjectArtifact(url: project("masaustu-not/dist"), kind: .build, bytes: 488 * mb)],
                    scripts: ["dev", "dist"], description: "Electron ile menü çubuğu not uygulaması"),
            Project(url: project("veri-analizi"), name: "veri-analizi", kind: .python,
                    git: GitStatus(branch: "main", changes: 2), lastActivity: daysAgo(58),
                    artifacts: [ProjectArtifact(url: project("veri-analizi/.venv"), kind: .dependencies, bytes: 1_260 * mb)], scripts: []),
            Project(url: project("kampanya-sitesi"), name: "kampanya-sitesi", kind: .web,
                    git: GitStatus(branch: "main", hasUpstream: true, remoteURL: URL(string: "https://github.com/ornek/kampanya-sitesi")),
                    lastActivity: daysAgo(96), artifacts: [ProjectArtifact(url: project("kampanya-sitesi/node_modules"), kind: .dependencies, bytes: 980 * mb)], scripts: ["dev"]),
            Project(url: project("eski-blog"), name: "eski-blog", kind: .node, git: nil, lastActivity: daysAgo(212),
                    artifacts: [ProjectArtifact(url: project("eski-blog/node_modules"), kind: .dependencies, bytes: 1_420 * mb)], scripts: ["start"]),
        ]
        model.projectsLoadedAt = now

        model.ports = [
            ListeningPort(pid: 48211, process: "node", port: 3000, localOnly: true, commandLine: "node \(project("portfolyo-sitesi").path)/node_modules/.bin/next dev", cwd: project("portfolyo-sitesi"), projectName: "portfolyo-sitesi"),
            ListeningPort(pid: 48390, process: "Python", port: 8000, localOnly: true, commandLine: "/usr/bin/python3 manage.py runserver", cwd: project("kahve-siparis-api"), projectName: "kahve-siparis-api"),
            ListeningPort(pid: 50112, process: "node", port: 5173, localOnly: false, commandLine: "node \(project("masaustu-not").path)/node_modules/.bin/vite --host", cwd: project("masaustu-not"), projectName: "masaustu-not"),
            ListeningPort(pid: 702, process: "postgres", port: 5432, localOnly: true, commandLine: "postgres -D /opt/homebrew/var/postgresql@16"),
            ListeningPort(pid: 410, process: "ControlCenter", port: 5000, localOnly: false),
            ListeningPort(pid: 410, process: "ControlCenter", port: 7000, localOnly: false),
        ]
        model.portsLoadedAt = now

        model.largeFiles = [
            LargeFile(url: url("Movies/Düğün klibi - final.mov"), bytes: 18_400 * mb, lastOpened: daysAgo(140), modified: daysAgo(141)),
            LargeFile(url: url("Movies/Reklam filmi ham çekim.mxf"), bytes: 12_100 * mb, lastOpened: daysAgo(33), modified: daysAgo(40)),
            LargeFile(url: url("Documents/Yedek/Eski telefon yedeği.zip"), bytes: 6_600 * mb, lastOpened: daysAgo(420), modified: daysAgo(420)),
            LargeFile(url: url("Desktop/Afiş tasarımı.psd"), bytes: 3_200 * mb, lastOpened: daysAgo(3), modified: daysAgo(3)),
            LargeFile(url: url("Downloads/Sunum kaydı.mp4"), bytes: 2_300 * mb, lastOpened: daysAgo(75), modified: daysAgo(75)),
            LargeFile(url: url("Music/Röportaj ses kaydı.wav"), bytes: 1_150 * mb, lastOpened: daysAgo(20), modified: daysAgo(22)),
            LargeFile(url: url("Documents/Projeler/Tanıtım animasyonu.aep"), bytes: 860 * mb, lastOpened: daysAgo(8), modified: daysAgo(8)),
            LargeFile(url: url("Downloads/Ubuntu-24.04-arm64.iso"), bytes: 2_700 * mb, lastOpened: daysAgo(300), modified: daysAgo(300)),
        ]
        model.largeFilesLoadedAt = now
        model.history = history(now: now)
    }

    /// "Ne büyüdü?" için 30 günlük örnek geçmiş. Son değerler yukarıdaki disk haritası ve
    /// önbelleklerle uyumludur: Filmler hızla büyüyor, Ollama'ya 4 gün önce model inmiş,
    /// 12 gün önce bir temizlikle 14 GB açılmış.
    static func history(now: Date) -> SizeHistory {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let gb = 1_000_000_000.0
        func at(_ daysAgo: Double) -> Date { now.addingTimeInterval(-daysAgo * 86_400) }
        func bytes(_ value: Double) -> Int64 { Int64(value * gb) }
        var history = SizeHistory()

        // Disk: 6 saatte bir; günde 2,3 GB artış, 12 gün önce 14 GB temizlik
        for step in stride(from: 30.0, through: 0, by: -0.25) {
            let used = 452.7 - 2.3 * step + (step > 12 ? 14 : 0)
            history.recordDisk(used: bytes(used), at: at(step))
        }

        // Ev klasörü ve önbellekler: günde bir
        let folders: [(String, Double, Double)] = [
            ("Movies", 96.4, 1.0), ("Library", 148.2, 0.6), ("Downloads", 23.1, 0.2),
            ("Documents", 63.8, 0.05), ("Pictures", 18.3, 0.02),
        ]
        for day in stride(from: 30.0, through: 0, by: -1) {
            history.recordFolders(folders.map { name, final, perDay in
                FolderEntry(url: home.appendingPathComponent(name), bytes: bytes(final - perDay * day), isFolder: true)
            }, at: at(day))

            func cache(_ id: String, _ title: String, _ category: CleanupCategory, _ size: Double, at path: String) -> CleanupItem {
                CleanupItem(id: id, title: title, detail: "", category: category, safety: .safe,
                            entries: [CleanupEntry(url: home.appendingPathComponent(path), bytes: bytes(size))])
            }
            // Adobe önbelleği ~/Library içinde: büyümesi ~/Library satırından düşülür
            history.recordCaches([
                cache("ollama-models", "Ollama modelleri", .ai, day > 4 ? 0.91 : 5.21, at: ".ollama/models"),
                cache("adobe-media-cache", "Adobe medya önbelleği", .creative, 6.24 - 0.3 * day,
                      at: "Library/Application Support/Adobe/Common/Media Cache Files"),
                cache("npm", "npm önbelleği", .developer, 10.03 - 0.1 * day, at: ".npm/_cacache"),
                cache("cache:com.spotify.client", "Spotify önbelleği", .apps, 2.91 - 0.05 * day,
                      at: "Library/Caches/com.spotify.client"),
            ], at: at(day))
        }
        return history
    }
}
