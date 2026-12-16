import FerahCore
import AppKit
import SwiftUI

/// Arayüzün PNG görüntülerini üretir: `Ferah --snapshot klasör [--demo] [--dark]`
@MainActor
enum SnapshotRunner {
    static var windows: [NSWindow] = []

    static func run(outputFolder: URL, demo: Bool) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let model = AppModel.shared
        let dark = CommandLine.arguments.contains("--dark")
        try? FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)

        if demo {
            DemoData.install(into: model)
        } else {
            model.showOnboarding = false
            model.start()
            model.findLargeFiles()
        }

        let wait: Double = demo ? 1.0 : 9.0
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            let suffix = dark ? "-dark" : ""
            let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let size = NSSize(width: 1120, height: 740)
            let shots: [(String, Section)] = [
                ("overview", .overview), ("cleanup", .cleanup), ("projects", .projects),
                ("ports", .ports), ("large-files", .largeFiles), ("folders", .folders),
            ]
            var delay = 0.0
            for (name, section) in shots {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    model.section = section
                    let view = RootView().environment(model).tint(Theme.accent)
                    capture(window: view, size: size, appearance: appearance, to: outputFolder.appendingPathComponent("\(name)\(suffix).png"))
                }
                delay += 2.4
            }
            if demo {
                // Temizlikten hemen sonraki durum: "Geri al" şeridi
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    model.section = .overview
                    model.lastCleanup = AppModel.CleanupReport(
                        bytes: 18_600_000_000, count: 12, failures: 0, date: Date(),
                        restorable: [Trash.Restorable(original: URL(fileURLWithPath: "/ornek"), inTrash: URL(fileURLWithPath: "/ornek"))]
                    )
                    let view = RootView().environment(model).tint(Theme.accent)
                    capture(window: view, size: NSSize(width: 900, height: 600), appearance: appearance, to: outputFolder.appendingPathComponent("after-cleanup\(suffix).png"))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { model.lastCleanup = nil }
                }
                delay += 2.4
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                let menu = MenuBarView().environment(model).tint(Theme.accent)
                    .background(.regularMaterial)
                capture(panel: menu, appearance: appearance, to: outputFolder.appendingPathComponent("menubar\(suffix).png"))
                let onboarding = OnboardingView().environment(model).tint(Theme.accent)
                    .background(Color(nsColor: .windowBackgroundColor))
                capture(panel: onboarding, appearance: appearance, to: outputFolder.appendingPathComponent("onboarding\(suffix).png"))
                let growth = GrowthCard().environment(model).tint(Theme.accent)
                    .frame(width: 640)
                    .padding(20)
                    .background(Color(nsColor: .windowBackgroundColor))
                capture(panel: growth, appearance: appearance, to: outputFolder.appendingPathComponent("growth\(suffix).png"))
                if demo && !dark {
                    capture(panel: OGCard(), appearance: NSAppearance(named: .aqua), to: outputFolder.appendingPathComponent("og.png"))
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + 2.0) {
                print("Ferah: görüntüler hazır -> \(outputFolder.path)")
                exit(0)
            }
        }
        app.run()
    }

    /// Başlık çubuğu ve araç çubuğuyla birlikte tam pencere görüntüsü.
    static func capture<V: View>(window content: V, size: NSSize, appearance: NSAppearance?, to url: URL) {
        let window = NSWindow(
            contentRect: NSRect(origin: NSPoint(x: 80, y: 80), size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.appearance = appearance
        window.title = "Ferah"
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content)
        window.contentView = host
        window.setContentSize(size)
        window.orderFrontRegardless()
        windows.append(window)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            guard let frameView = window.contentView?.superview else { return }
            write(view: frameView, to: url)
            window.orderOut(nil)
        }
    }

    /// Çerçevesiz panel görüntüsü (menü çubuğu penceresi, tanıtım ekranı).
    static func capture<V: View>(panel content: V, appearance: NSAppearance?, to url: URL) {
        let host = NSHostingView(rootView: content)
        host.appearance = appearance
        let fitting = host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: 120, y: 120), size: fitting), styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = appearance
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        windows.append(window)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            write(view: host, to: url)
            window.orderOut(nil)
        }
    }

    static func write(view: NSView, to url: URL) {
        view.layoutSubtreeIfNeeded()
        let bounds = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        view.cacheDisplay(in: bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: url)
        }
    }
}

/// Sosyal medya önizleme kartı (1200×630).
struct OGCard: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.85, green: 0.98, blue: 0.94), Color(red: 0.93, green: 0.97, blue: 0.97)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Theme.mint.opacity(0.45), Theme.mint.opacity(0)], center: UnitPoint(x: 0.82, y: 0.1), startRadius: 0, endRadius: 520)
            HStack(spacing: 56) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 18) {
                        FerahLogo(size: 92)
                        Text("Ferah")
                            .font(.system(size: 64, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.deep)
                    }
                    Text("Mac'in nefes alsın.")
                        .font(.system(size: 54, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.06, green: 0.12, blue: 0.14))
                    Text("Önbellekleri, unutulmuş node_modules klasörlerini ve büyük dosyaları bul. Hiçbir şeyi kalıcı silmez.")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(Color(red: 0.33, green: 0.40, blue: 0.42))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        ForEach(["macOS 14+", "Ücretsiz", "Açık kaynak"], id: \.self) { text in
                            Text(text)
                                .font(.system(size: 20, weight: .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .foregroundStyle(Theme.teal)
                                .background(Theme.teal.opacity(0.12), in: Capsule())
                        }
                    }
                    .padding(.top, 6)
                }
                ZStack {
                    DiskRing(fraction: 0.9, color: .orange, lineWidth: 26, reclaimFraction: 0.06)
                    VStack(spacing: 0) {
                        Text("31 GB")
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                        Text("güvenle açılabilir")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 300, height: 300)
            }
            .padding(70)
        }
        .frame(width: 1200, height: 630)
        .environment(\.colorScheme, .light)
    }
}
