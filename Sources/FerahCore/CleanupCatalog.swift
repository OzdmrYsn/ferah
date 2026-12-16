import Foundation

/// Ferah'ın tanıdığı, içeriği bilinen temizlik hedefleri.
public enum CleanupCatalog {
    public static let rules: [CleanupRule] = developer + creative + apps + system

    // MARK: Geliştirici

    static let developer: [CleanupRule] = [
        CleanupRule(
            id: "npm", title: "npm önbelleği",
            detail: "npm'in daha önce indirdiği paketlerin kopyaları. Projelerin etkilenmez.",
            category: .developer, safety: .safe,
            paths: ["~/.npm/_cacache", "~/.npm/_logs", "~/.npm/_npx"],
            restore: "npm gerektiğinde paketleri yeniden indirir."),
        CleanupRule(
            id: "yarn", title: "Yarn önbelleği",
            detail: "Yarn'ın indirdiği paket arşivleri.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Caches/Yarn", "~/.yarn/berry/cache"],
            restore: "yarn install sırasında yeniden indirilir."),
        CleanupRule(
            id: "pnpm", title: "pnpm deposu",
            detail: "pnpm'in paylaşılan paket deposu. Kurulu projeler çalışmaya devam eder.",
            category: .developer, safety: .review,
            paths: ["~/Library/pnpm/store"],
            restore: "pnpm install yeniden doldurur."),
        CleanupRule(
            id: "bun", title: "Bun önbelleği",
            detail: "Bun'ın indirdiği paketler.",
            category: .developer, safety: .safe,
            paths: ["~/.bun/install/cache"],
            restore: "bun install yeniden indirir."),
        CleanupRule(
            id: "pip", title: "pip ve uv önbelleği",
            detail: "Python paketlerinin indirilmiş kopyaları. Sanal ortamların etkilenmez.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Caches/pip", "~/.cache/pip", "~/.cache/uv", "~/Library/Caches/pypoetry"],
            restore: "pip install sırasında yeniden indirilir."),
        CleanupRule(
            id: "homebrew", title: "Homebrew indirmeleri",
            detail: "Kurulumu bitmiş paketlerin indirilmiş arşivleri.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Caches/Homebrew"],
            restore: "Gerekirse brew yeniden indirir."),
        CleanupRule(
            id: "derived-data", title: "Xcode DerivedData",
            detail: "Xcode'un ara derleme dosyaları ve indeksleri.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Developer/Xcode/DerivedData"],
            bundlePrefixes: ["com.apple.dt.Xcode"],
            restore: "Sonraki derlemede Xcode yeniden oluşturur (ilk derleme biraz uzun sürer)."),
        CleanupRule(
            id: "device-support", title: "Xcode cihaz destek dosyaları",
            detail: "Bağladığın iPhone ve Apple Watch sürümleri için Xcode'un indirdiği semboller.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Developer/Xcode/iOS DeviceSupport", "~/Library/Developer/Xcode/watchOS DeviceSupport", "~/Library/Developer/Xcode/tvOS DeviceSupport"],
            bundlePrefixes: ["com.apple.dt.Xcode"],
            restore: "Cihazı yeniden bağladığında Xcode indirir.",
            itemizeChildren: true),
        CleanupRule(
            id: "xcode-archives", title: "Xcode arşivleri",
            detail: "App Store'a gönderdiğin eski sürümlerin arşivleri. Çökme raporlarını çözmek için gerekebilir.",
            category: .developer, safety: .review,
            paths: ["~/Library/Developer/Xcode/Archives"],
            bundlePrefixes: ["com.apple.dt.Xcode"],
            itemizeChildren: true),
        CleanupRule(
            id: "simulator-caches", title: "Simülatör önbellekleri",
            detail: "iOS Simülatörü'nün geçici dosyaları.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Developer/CoreSimulator/Caches"],
            bundlePrefixes: ["com.apple.iphonesimulator"],
            restore: "Simülatör yeniden oluşturur."),
        CleanupRule(
            id: "electron", title: "Electron indirmeleri",
            detail: "electron ve electron-builder'ın indirdiği çalışma zamanı arşivleri.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Caches/electron", "~/Library/Caches/electron-builder"],
            restore: "Sonraki npm install ya da paketlemede yeniden indirilir."),
        CleanupRule(
            id: "browsers-for-tests", title: "Test tarayıcıları",
            detail: "Playwright, Puppeteer ve Selenium'un indirdiği Chromium, Firefox ve WebKit kopyaları.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Caches/ms-playwright", "~/.cache/puppeteer", "~/.cache/selenium"],
            restore: "npx playwright install ya da npm install ile geri gelir."),
        CleanupRule(
            id: "tool-binaries", title: "Araç ikili dosyaları",
            detail: "Prisma motorları, test için indirilen MongoDB sürümleri ve Node.js önbelleği.",
            category: .developer, safety: .safe,
            paths: ["~/.cache/prisma", "~/.cache/mongodb-binaries", "~/.cache/node", "~/Library/Caches/node-gyp", "~/Library/Caches/typescript", "~/Library/Caches/deno"],
            restore: "İlgili araç ilk çalıştığında yeniden indirir."),
        CleanupRule(
            id: "other-langs", title: "Go, Rust, Gradle ve CocoaPods önbellekleri",
            detail: "Diğer dillerin paket ve derleme önbellekleri.",
            category: .developer, safety: .safe,
            paths: ["~/Library/Caches/go-build", "~/.cargo/registry/cache", "~/.gradle/caches", "~/Library/Caches/CocoaPods", "~/.composer/cache"],
            restore: "Sonraki derlemede yeniden oluşur."),
        CleanupRule(
            id: "huggingface", title: "Hugging Face modelleri",
            detail: "Python kütüphanelerinin indirdiği yapay zekâ modelleri. Silinirse ilk kullanımda yeniden indirilir; büyük olabilir.",
            category: .ai, safety: .review,
            paths: ["~/.cache/huggingface"],
            restore: "Modeli kullanan kod ilk çalıştığında yeniden indirir."),
        CleanupRule(
            id: "lmstudio-models", title: "LM Studio modelleri",
            detail: "LM Studio'ya indirdiğin yerel dil modelleri. Kullanmadıklarını tek tek kaldırabilirsin.",
            category: .ai, safety: .review,
            paths: ["~/.lmstudio/models/*"],
            bundlePrefixes: ["ai.elementlabs.lmstudio"],
            restore: "LM Studio'nun Keşfet sekmesinden yeniden indirilebilir.",
            itemizeChildren: true),
        CleanupRule(
            id: "ollama-models", title: "Ollama modelleri",
            detail: "Ollama'nın indirdiği tüm yerel modeller. Ollama modelleri tek bir klasörde paylaşımlı tuttuğu için hepsi birlikte taşınır.",
            category: .ai, safety: .review,
            paths: ["~/.ollama/models"],
            bundlePrefixes: ["com.electron.ollama", "ai.ollama"],
            restore: "ollama pull <model> ile yeniden indirilir."),
        CleanupRule(
            id: "ollama-cache", title: "Ollama ara belleği",
            detail: "Ollama'nın modeller çalışırken tuttuğu ara bellek (KV önbelleği). Modellerin ~/.ollama içinde durur ve etkilenmez.",
            category: .ai, safety: .review,
            paths: ["~/Library/Caches/ollama"],
            bundlePrefixes: ["com.electron.ollama", "ai.ollama"],
            restore: "Ollama modelleri çalıştırdıkça yeniden oluşturur."),
        CleanupRule(
            id: "vscode", title: "VS Code önbellekleri",
            detail: "Visual Studio Code'un önbelleğe aldığı eklenti paketleri ve derlenmiş kodu.",
            category: .developer, safety: .safe,
            paths: [
                "~/Library/Application Support/Code/Cache",
                "~/Library/Application Support/Code/CachedData",
                "~/Library/Application Support/Code/CachedExtensionVSIXs",
                "~/Library/Application Support/Code/Code Cache",
                "~/Library/Application Support/Code/logs",
            ],
            bundlePrefixes: ["com.microsoft.VSCode"],
            restore: "VS Code açılınca yeniden oluşturur."),
    ]

    // MARK: Video ve tasarım

    static let adobeApps = ["com.adobe.PremierePro", "com.adobe.AfterEffects", "com.adobe.ame", "com.adobe.Audition", "com.adobe.PremiereRush"]

    static let creative: [CleanupRule] = [
        CleanupRule(
            id: "adobe-media-cache", title: "Adobe medya önbelleği",
            detail: "Premiere Pro ve After Effects'in videolarını hızlı oynatmak için ürettiği uyumlu ses ve önizleme dosyaları.",
            category: .creative, safety: .safe,
            paths: [
                "~/Library/Application Support/Adobe/Common/Media Cache Files",
                "~/Library/Application Support/Adobe/Common/Media Cache",
            ],
            bundlePrefixes: adobeApps,
            restore: "Projeyi açtığında Premiere yeniden oluşturur."),
        CleanupRule(
            id: "adobe-peak", title: "Adobe ses dalga dosyaları",
            detail: "Zaman çizelgesindeki ses dalgalarının (.pek) ve analiz sonuçlarının önbelleği.",
            category: .creative, safety: .safe,
            paths: [
                "~/Library/Application Support/Adobe/Common/Peak Files",
                "~/Library/Application Support/Adobe/Common/Analyzer Cache Files",
            ],
            bundlePrefixes: adobeApps,
            restore: "Premiere ihtiyaç duydukça yeniden hesaplar."),
        CleanupRule(
            id: "ae-disk-cache", title: "After Effects disk önbelleği",
            detail: "After Effects'in kare önizlemelerini sakladığı disk önbelleği.",
            category: .creative, safety: .safe,
            paths: ["~/Library/Caches/Adobe/After Effects"],
            bundlePrefixes: ["com.adobe.AfterEffects"],
            restore: "Önizleme yaptıkça yeniden dolar."),
        CleanupRule(
            id: "resolve-cache", title: "DaVinci Resolve önbelleği",
            detail: "Resolve'un işlenmiş önbellek klipleri (CacheClip).",
            category: .creative, safety: .safe,
            paths: ["~/Movies/CacheClip"],
            bundlePrefixes: ["com.blackmagic-design.DaVinciResolve"],
            restore: "Resolve oynatırken yeniden işler."),
        CleanupRule(
            id: "capcut-cache", title: "CapCut önbelleği",
            detail: "CapCut'ın efekt, şablon ve önizleme önbelleği. Projelerin etkilenmez.",
            category: .creative, safety: .review,
            paths: ["~/Movies/CapCut/User Data/Cache"],
            bundlePrefixes: ["com.lemon.lvoverseas", "com.lemon.lv"],
            restore: "CapCut gerektiğinde yeniden indirir."),
    ]

    // MARK: Uygulamalar

    static let apps: [CleanupRule] = [
        CleanupRule(
            id: "spotify-storage", title: "Spotify şarkı önbelleği",
            detail: "Spotify'ın çaldığın şarkılar için tuttuğu yerel kopyalar; çevrimdışı indirmeler de buradadır.",
            category: .apps, safety: .review,
            paths: ["~/Library/Application Support/Spotify/PersistentCache"],
            bundlePrefixes: ["com.spotify.client"],
            restore: "Spotify şarkıları çaldıkça yeniden indirir; çevrimdışı listeleri yeniden indirmen gerekir."),
    ]

    // MARK: Sistem

    static let system: [CleanupRule] = [
        CleanupRule(
            id: "logs", title: "Uygulama günlükleri",
            detail: "Uygulamaların yazdığı günlük (log) ve tanı dosyaları.",
            category: .system, safety: .safe,
            paths: ["~/Library/Logs"],
            restore: "Uygulamalar yeni günlükler yazmaya devam eder.",
            itemizeChildren: true),
        CleanupRule(
            id: "ios-updates", title: "iPhone yazılım güncellemeleri",
            detail: "Finder'ın iPhone ya da iPad'i güncellemek için indirdiği eski güncelleme dosyaları.",
            category: .system, safety: .safe,
            paths: ["~/Library/iTunes/iPhone Software Updates", "~/Library/iTunes/iPad Software Updates"],
            restore: "Gerekirse Finder yeniden indirir."),
        CleanupRule(
            id: "ios-backups", title: "iPhone ve iPad yedekleri",
            detail: "Finder ile alınmış cihaz yedekleri. Silmeden önce iCloud yedeğin olduğundan emin ol.",
            category: .system, safety: .review,
            paths: ["~/Library/Application Support/MobileSync/Backup"],
            itemizeChildren: true),
    ]

    /// ~/Library/Caches altında, kurallardan biri tarafından zaten kapsanan klasör adları.
    static var coveredCacheNames: Set<String> {
        var names = Set<String>()
        for rule in rules {
            for path in rule.paths where path.hasPrefix("~/Library/Caches/") {
                let rest = path.dropFirst("~/Library/Caches/".count)
                if let first = rest.split(separator: "/").first { names.insert(String(first)) }
            }
        }
        return names
    }

    /// Genel önbellek taramasında asla önerilmeyecek klasörler.
    static let protectedCacheNames: Set<String> = [
        "CloudKit", "FamilyCircle", "GameKit", "com.apple.akd", "com.apple.ap.adprivacyd",
        "com.apple.nsurlsessiond", "com.apple.bird", "com.apple.containermanagerd",
        "com.apple.Safari", "com.apple.WebKit.Networking", "Ferah", "com.ozdmrysn.ferah",
    ]

    /// Klasör adı uygulama önbelleği önerisi için uygun mu?
    static func isSuggestableCache(_ name: String) -> Bool {
        if name.hasPrefix(".") { return false }
        if protectedCacheNames.contains(name) { return false }
        if name.hasPrefix("com.apple.") { return false }
        if coveredCacheNames.contains(name) { return false }
        return true
    }

    /// Önbellek klasörü adından okunur bir başlık ve tanınıyorsa uyarı bilgisi.
    static let knownCacheNames: [String: (title: String, detail: String?, safety: Safety)] = [
        "Google": ("Google Chrome", "Chrome'un web sayfası önbelleği. Oturumların ve geçmişin etkilenmez.", .safe),
        "com.spotify.client": ("Spotify", "Spotify'ın şarkı önbelleği. Çevrimdışı indirdiğin şarkılar da burada olabilir; silinirse yeniden indirilir.", .review),
        "Adobe": ("Adobe", "Adobe uygulamalarının yazı tipi, renk ve karşılama ekranı önbellekleri.", .safe),
        "com.microsoft.VSCode.ShipIt": ("VS Code güncellemeleri", "VS Code'un kurulumu bitmiş güncelleme paketleri.", .safe),
        "com.openai.chat": ("ChatGPT", nil, .safe),
        "com.anthropic.claudefordesktop": ("Claude", nil, .safe),
        "com.google.GeminiMacOS": ("Gemini", nil, .safe),
        "Sparkle_generate_appcast": ("Sparkle appcast önbelleği", "Sparkle'ın güncelleme yayımlarken ürettiği geçici delta dosyaları.", .safe),
        "JetBrains": ("JetBrains IDE'leri", "IntelliJ, PyCharm, WebStorm indeksleri. Açılışta yeniden indekslenir.", .safe),
        "com.tinyspeck.slackmacgap": ("Slack", nil, .safe),
        "com.hnc.Discord": ("Discord", nil, .safe),
        "Firefox": ("Firefox", nil, .safe),
        "com.operasoftware.Opera": ("Opera", nil, .safe),
        "BraveSoftware": ("Brave", nil, .safe),
        "Microsoft Edge": ("Microsoft Edge", nil, .safe),
        "pip": ("pip", nil, .safe),
        "org.swift.swiftpm": ("Swift Package Manager", "Swift paketlerinin indirilmiş kopyaları.", .safe),
        "GeoServices": ("Harita", "Haritalar'ın indirdiği harita parçaları.", .safe),
        "camoufox": ("Camoufox", "Tarayıcı otomasyon aracının indirdiği tarayıcı kopyası.", .safe),
    ]
}
