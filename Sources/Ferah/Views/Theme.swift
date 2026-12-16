import AppKit
import FerahCore
import SwiftUI
import UniformTypeIdentifiers

enum Theme {
    /// Marka rengi: nane yeşilinden okyanus mavisine.
    static let mint = Color(red: 0.24, green: 0.86, blue: 0.70)
    static let teal = Color(red: 0.05, green: 0.58, blue: 0.58)
    static let deep = Color(red: 0.03, green: 0.29, blue: 0.36)
    static let accent = Color(red: 0.04, green: 0.62, blue: 0.56)

    static let gradient = LinearGradient(colors: [mint, teal], startPoint: .topLeading, endPoint: .bottomTrailing)

    static func color(for level: DiskInfo.Level) -> Color {
        switch level {
        case .comfortable: accent
        case .tight: .orange
        case .critical: .red
        }
    }

    static func color(for category: CleanupCategory) -> Color {
        switch category {
        case .developer: Color(red: 0.36, green: 0.42, blue: 0.95)
        case .creative: Color(red: 0.93, green: 0.36, blue: 0.53)
        case .ai: Color(red: 0.30, green: 0.70, blue: 0.36)
        case .projects: Color(red: 0.98, green: 0.62, blue: 0.20)
        case .apps: Color(red: 0.13, green: 0.66, blue: 0.85)
        case .downloads: Color(red: 0.55, green: 0.42, blue: 0.90)
        case .system: Color(red: 0.50, green: 0.55, blue: 0.60)
        }
    }
}

/// Disk doluluğunu gösteren halka.
struct DiskRing: View {
    var fraction: Double
    var color: Color
    var lineWidth: CGFloat = 16
    var reclaimFraction: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(color.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if reclaimFraction > 0.002 {
                // Temizlenebilir kısım: dolu kısmın sonunda kesikli bir parça
                Circle()
                    .trim(from: max(0, fraction - reclaimFraction), to: fraction)
                    .stroke(Theme.mint, style: StrokeStyle(lineWidth: lineWidth * 0.42, lineCap: .round, dash: [2, 5]))
                    .rotationEffect(.degrees(-90))
            }
        }
        .animation(.smooth(duration: 0.8), value: fraction)
        .animation(.smooth(duration: 0.8), value: reclaimFraction)
    }
}

struct SafetyBadge: View {
    var safety: Safety

    var body: some View {
        Text(safety.title)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(safety == .safe ? Theme.accent : .orange)
            .background((safety == .safe ? Theme.accent : Color.orange).opacity(0.13), in: Capsule())
            .help(safety == .safe ? "Kendiliğinden yeniden oluşur, silmek hiçbir şeyi bozmaz." : "Geri getirilebilir ama içine bir göz atmanda fayda var.")
    }
}

struct Pill: View {
    var text: String
    var color: Color = .secondary
    var symbol: String?

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).imageScale(.small) }
            Text(text)
        }
        .font(.caption2.weight(.medium))
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundStyle(color)
        .background(color.opacity(0.12), in: Capsule())
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    }
}

/// Büyük sayı + küçük birim.
struct BigSize: View {
    var bytes: Int64
    var size: CGFloat = 34
    var color: Color = .primary

    var body: some View {
        let parts = Format.bytesParts(bytes)
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(parts.number)
                .font(.system(size: size, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(parts.unit)
                .font(.system(size: size * 0.45, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(color)
        .animation(.smooth, value: bytes)
    }
}

/// Ferah'ın logosu, SwiftUI ile çizilmiş (simge dosyasıyla aynı geometri).
struct FerahLogo: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.36, green: 0.92, blue: 0.76), Color(red: 0.04, green: 0.55, blue: 0.58), Color(red: 0.03, green: 0.33, blue: 0.42)], startPoint: .topLeading, endPoint: .bottomTrailing))
            BreezeGlyph()
                .stroke(.white, style: StrokeStyle(lineWidth: size * 0.064, lineCap: .round, lineJoin: .round))
                .padding(size * 0.2)
                .shadow(color: .black.opacity(0.15), radius: size * 0.02, y: size * 0.01)
        }
        .frame(width: size, height: size)
    }
}

/// Üç rüzgâr çizgisi: Ferah'ın simgesi. 0-1 koordinatlarında çizilir.
struct BreezeGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.04, 0.34))
        path.addLine(to: p(0.60, 0.34))
        path.addCurve(to: p(0.78, 0.12), control1: p(0.78, 0.34), control2: p(0.85, 0.21))
        path.addCurve(to: p(0.61, 0.16), control1: p(0.73, 0.05), control2: p(0.62, 0.06))
        path.move(to: p(0.04, 0.55))
        path.addLine(to: p(0.82, 0.55))
        path.addCurve(to: p(0.95, 0.41), control1: p(0.92, 0.55), control2: p(0.97, 0.48))
        path.move(to: p(0.18, 0.76))
        path.addLine(to: p(0.58, 0.76))
        path.addCurve(to: p(0.76, 0.97), control1: p(0.76, 0.76), control2: p(0.83, 0.89))
        path.addCurve(to: p(0.60, 0.92), control1: p(0.71, 1.03), control2: p(0.60, 1.01))
        return path
    }
}

enum Celebration {
    static func notify(bytes: Int64) {
        NSSound(named: "Glass")?.play()
    }
}

extension View {
    /// Liste satırları için hafif bir hover vurgusu.
    func hoverHighlight() -> some View {
        modifier(HoverHighlight())
    }
}

private struct HoverHighlight: ViewModifier {
    @State private var hovering = false
    func body(content: Content) -> some View {
        content
            .background(hovering ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .onHover { hovering = $0 }
    }
}

enum Actions {
    static func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    static func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    static func openInTerminal(_ folder: URL) {
        let config = NSWorkspace.OpenConfiguration()
        if let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
            NSWorkspace.shared.open([folder], withApplicationAt: terminal, configuration: config)
        }
    }

    static var hasVSCode: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") != nil
    }

    static func openInVSCode(_ folder: URL) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") else { return }
        NSWorkspace.shared.open([folder], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Simgeler her çizimde yeniden istenmesin diye önbellekte tutulur.
    nonisolated(unsafe) private static let iconCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 2000
        return cache
    }()

    /// Dosyanın simgesi. Ana iş parçacığını asla bekletmez: gerçek simge önbellekte
    /// yoksa türüne göre genel bir simge döner ve gerçeği arka planda yüklenir.
    /// (Simge okumak genişletilmiş öznitelik okur; iCloud Drive yanıt vermediğinde
    /// bu takılabiliyor ve bütün uygulamayı dondurabiliyordu.)
    @MainActor
    static func icon(for url: URL) -> NSImage {
        let key = url.path as NSString
        _ = AppModel.shared.iconVersion // arka planda simge gelince yeniden çiz
        if let cached = iconCache.object(forKey: key) { return cached }
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        let generic: NSImage
        if url.pathExtension.isEmpty || (isDirectory.boolValue && UTType(filenameExtension: url.pathExtension)?.conforms(to: .package) != true) {
            generic = exists && !isDirectory.boolValue ? NSWorkspace.shared.icon(for: .data) : NSWorkspace.shared.icon(for: .folder)
        } else {
            generic = NSWorkspace.shared.icon(for: UTType(filenameExtension: url.pathExtension) ?? .data)
        }
        if exists {
            loadIconInBackground(url.path)
        } else {
            // Dosya yoksa (örnek veriler) genel simge yeterli
            iconCache.setObject(generic, forKey: key)
        }
        return generic
    }

    nonisolated(unsafe) private static var loadingIcons = Set<String>()
    nonisolated(unsafe) private static var iconRefreshScheduled = false

    @MainActor
    private static func loadIconInBackground(_ path: String) {
        guard loadingIcons.insert(path).inserted else { return }
        DispatchQueue.global(qos: .utility).async {
            let image = NSWorkspace.shared.icon(forFile: path)
            iconCache.setObject(image, forKey: path as NSString)
            Task { @MainActor in
                loadingIcons.remove(path)
                // Simgeler art arda gelir: yeniden çizimi topla
                guard !iconRefreshScheduled else { return }
                iconRefreshScheduled = true
                try? await Task.sleep(nanoseconds: 100_000_000)
                iconRefreshScheduled = false
                AppModel.shared.iconVersion &+= 1
            }
        }
    }

    static func openTrash() {
        NSWorkspace.shared.open(Trash.url)
    }
}
