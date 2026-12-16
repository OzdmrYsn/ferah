import FerahCore
import Foundation

/// `Ferah --report`: arayüz açmadan terminalde özet verir.
enum Report {
    static func run() async {
        setvbuf(stdout, nil, _IONBF, 0)
        let started = Date()
        if let disk = DiskInfo.current() {
            print("Disk: \(disk.name) · \(Format.bytes(disk.available)) boş / \(Format.bytes(disk.total)) (\(Format.percent(disk.usedFraction)) dolu)")
        }
        let items = await CleanupScanner().scanAll()
        print("\nTemizlenebilir (\(String(format: "%.1f", Date().timeIntervalSince(started))) sn):")
        for item in items {
            let size = Format.bytes(item.bytes).padding(toLength: 9, withPad: " ", startingAt: 0)
            print("  \(size) \(item.safety == .safe ? "✓" : "?") \(item.title)")
        }
        print("  Toplam: \(Format.bytes(items.reduce(0) { $0 + $1.bytes })) · güvenli: \(Format.bytes(items.filter { $0.safety == .safe }.reduce(0) { $0 + $1.bytes }))")

        let t = Date()
        let projects = await ProjectScanner.scan(roots: ProjectScanner.defaultRoots())
        print("\nProjeler (\(projects.count), \(String(format: "%.1f", Date().timeIntervalSince(t))) sn):")
        for p in projects.prefix(12) {
            var flags: [String] = []
            if let g = p.git {
                flags.append(g.branch)
                if g.changes + g.untracked > 0 { flags.append("\(g.changes + g.untracked) değişiklik") }
                if g.ahead > 0 { flags.append("\(g.ahead) gönderilmedi") }
            } else { flags.append("git yok") }
            print("  \(p.name) · \(p.kind.title) · \(flags.joined(separator: ", ")) · \(Format.relative(p.lastActivity))")
        }

        let ports = PortScanner.scan(projectRoots: ProjectScanner.defaultRoots()).filter(\.looksLikeDevServer)
        print("\nÇalışan sunucular:")
        for port in ports { print("  :\(port.port) \(port.projectName ?? port.process) — \(port.summary)") }
    }

    /// `--map`: bir klasörün içindekileri boyuta göre sıralı yazar.
    static func map(_ folder: URL) async {
        setvbuf(stdout, nil, _IONBF, 0)
        let started = Date()
        print("\(Format.shortPath(folder)) ölçülüyor…")
        let measured = await FolderMap.measure(folder) { _ in }
        let entries = measured.filter { !$0.isProtected }
        let protected = measured.filter(\.isProtected).map(\.name).sorted()
        let total = entries.reduce(0) { $0 + $1.bytes }
        let largest = max(entries.first?.bytes ?? 1, 1)
        for entry in entries.prefix(30) {
            let bar = String(repeating: "█", count: max(1, Int(24 * Double(entry.bytes) / Double(largest))))
            let size = Format.bytes(entry.bytes).padding(toLength: 9, withPad: " ", startingAt: 0)
            print("  \(size) \(bar.padding(toLength: 24, withPad: " ", startingAt: 0)) \(entry.name)\(entry.isFolder ? "/" : "")")
        }
        if entries.count > 30 {
            let rest = entries.dropFirst(30).reduce(0) { $0 + $1.bytes }
            print("  \(Format.bytes(rest).padding(toLength: 9, withPad: " ", startingAt: 0)) \(String(repeating: " ", count: 24)) ve \(entries.count - 30) öğe daha")
        }
        if !protected.isEmpty {
            print("  macOS korumalı (ölçülmedi): \(protected.joined(separator: ", "))")
        }
        print("  Toplam: \(Format.bytes(total)) · \(entries.count) öğe · \(String(format: "%.1f", Date().timeIntervalSince(started))) sn")
    }
}
