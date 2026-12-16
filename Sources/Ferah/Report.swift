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
}
