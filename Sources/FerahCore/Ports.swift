import Foundation

/// Dinlemede olan bir TCP portu ve sahibi.
public struct ListeningPort: Sendable, Hashable, Identifiable {
    public var pid: Int32
    public var process: String
    public var port: Int
    /// Yalnızca bu bilgisayardan mı erişilebilir?
    public var localOnly: Bool
    public var commandLine: String?
    public var cwd: URL?
    public var projectName: String?

    public var id: String { "\(pid):\(port)" }

    public init(pid: Int32, process: String, port: Int, localOnly: Bool, commandLine: String? = nil, cwd: URL? = nil, projectName: String? = nil) {
        self.pid = pid
        self.process = process
        self.port = port
        self.localOnly = localOnly
        self.commandLine = commandLine
        self.cwd = cwd
        self.projectName = projectName
    }

    public var url: URL { URL(string: "http://localhost:\(port)")! }

    static let devProcesses: Set<String> = [
        "node", "python", "python3", "Python", "ruby", "php", "java", "deno", "bun", "go", "uvicorn",
        "gunicorn", "postgres", "mongod", "redis-server", "mysqld", "ollama", "hugo", "jekyll", "nginx",
        "httpd", "rails", "puma", "dotnet", "esbuild", "vite", "next-server", "docker", "com.docker.backend",
    ]

    /// Durdurulmaması gereken uygulamalar (yapay zekâ ajanları, sistem servisleri).
    static let protectedProcesses: Set<String> = [
        "claude", "Claude", "codex", "Codex", "ControlCenter", "rapportd", "launchd", "sharingd",
        "identityservicesd", "Finder", "WindowServer", "Ferah",
    ]

    /// Ferah bu süreci durdurmayı önerebilir mi?
    public var isStoppable: Bool {
        !Self.protectedProcesses.contains(process) && looksLikeDevServer
    }

    /// Geliştirme sunucusu gibi görünüyor mu? (Sistem servislerinden ayırmak için.)
    public var looksLikeDevServer: Bool {
        if Self.protectedProcesses.contains(process) { return false }
        if projectName != nil { return true }
        let base = process.lowercased()
        if Self.devProcesses.contains(process) || Self.devProcesses.contains(base) { return true }
        if base.hasPrefix("python") || base.hasPrefix("node") { return true }
        return false
    }

    /// Tarayıcıda açılabilecek bir web sunucusu mu? Veritabanları ve kuyruklar değil.
    public var servesWeb: Bool {
        guard looksLikeDevServer else { return false }
        let base = process.lowercased()
        if Self.nonWebProcesses.contains(where: { base.hasPrefix($0) }) { return false }
        return !Self.nonWebPorts.contains(port)
    }

    static let nonWebProcesses = ["postgres", "mysqld", "mariadbd", "mongod", "redis-server", "redis", "memcached", "rabbitmq", "beam.smp", "clickhouse"]
    static let nonWebPorts: Set<Int> = [5432, 3306, 27017, 6379, 11211, 5672, 9092]

    static let interpreters: Set<String> = ["node", "python", "python3", "ruby", "bun", "deno", "php", "java"]
    static let sourceExtensions: Set<String> = ["js", "mjs", "cjs", "ts", "mts", "tsx", "jsx", "py", "rb", "php"]

    /// Komut satırından kısa ve okunur bir açıklama: "vite", "tsx · server/index.ts", "manage.py runserver"
    public var summary: String {
        let base = process.lowercased()
        guard let commandLine, !commandLine.isEmpty,
              Self.interpreters.contains(base) || base.hasPrefix("python") else {
            return process
        }
        let parts = commandLine.split(separator: " ").map(String.init)
        // node_modules/<paket> içinden çalışan bir araç var mı? (vite, next, tsx, nodemon)
        var tool: String?
        for part in parts {
            guard let range = part.range(of: "node_modules/") else { continue }
            let rest = part[range.upperBound...]
            var segments = rest.split(separator: "/").map(String.init)
            if segments.first == ".bin", segments.count > 1 { segments.removeFirst() }
            if let first = segments.first {
                tool = first.hasPrefix("@") && segments.count > 1 ? first + "/" + segments[1] : first
                break
            }
        }
        // Projeye ait kaynak dosya (node_modules dışında)
        var script: String?
        for part in parts.dropFirst() where !part.hasPrefix("-") && !part.contains("node_modules/") {
            let cleaned = part.replacingOccurrences(of: "file://", with: "")
            let ext = (cleaned as NSString).pathExtension.lowercased()
            if Self.sourceExtensions.contains(ext) || cleaned.hasSuffix("manage.py") {
                if let cwd, cleaned.hasPrefix(cwd.path + "/") {
                    script = String(cleaned.dropFirst(cwd.path.count + 1))
                } else if cleaned.hasPrefix("/") {
                    script = (cleaned as NSString).lastPathComponent
                } else {
                    script = cleaned
                }
                if cleaned.hasSuffix("manage.py"), let i = parts.firstIndex(of: part), i + 1 < parts.count {
                    script = "manage.py " + parts[i + 1]
                }
                break
            }
        }
        switch (tool, script) {
        case let (t?, s?): return t + " · " + s
        case let (t?, nil): return t
        case let (nil, s?): return s
        default: return process
        }
    }
}

public enum PortScanner {
    /// `lsof -F pcn` çıktısını çözer.
    public static func parseLsof(_ text: String) -> [ListeningPort] {
        var result: [ListeningPort] = []
        var seen = Set<String>()
        var pid: Int32 = 0
        var command = ""
        for raw in text.split(separator: "\n") {
            guard let tag = raw.first else { continue }
            let value = String(raw.dropFirst())
            switch tag {
            case "p":
                pid = Int32(value) ?? 0
            case "c":
                command = value
            case "n":
                // *:5173, 127.0.0.1:8787, [::1]:3000, localhost:5432
                guard let colon = value.lastIndex(of: ":"), let port = Int(value[value.index(after: colon)...]) else { continue }
                let host = String(value[..<colon])
                let local = host == "127.0.0.1" || host == "[::1]" || host == "localhost"
                let key = "\(pid):\(port)"
                if let index = result.firstIndex(where: { $0.id == key }) {
                    // Aynı port hem yerel hem genel adreste dinliyorsa "genel" say
                    if !local { result[index].localOnly = false }
                    continue
                }
                guard !seen.contains(key) else { continue }
                seen.insert(key)
                result.append(ListeningPort(pid: pid, process: command, port: port, localOnly: local))
            default:
                continue
            }
        }
        return result
    }

    /// `lsof -d cwd -F pn` çıktısı: pid -> çalışma klasörü
    public static func parseCwd(_ text: String) -> [Int32: URL] {
        var map: [Int32: URL] = [:]
        var pid: Int32 = 0
        for raw in text.split(separator: "\n") {
            guard let tag = raw.first else { continue }
            let value = String(raw.dropFirst())
            if tag == "p" { pid = Int32(value) ?? 0 }
            if tag == "n", value.hasPrefix("/") { map[pid] = URL(fileURLWithPath: value, isDirectory: true) }
        }
        return map
    }

    /// Dinlemedeki portlar; geliştirme sunucuları önce.
    public static func scan(projectRoots: [URL]) -> [ListeningPort] {
        let lsof = Shell.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "pcn"], timeout: 8)
        var ports = parseLsof(lsof.output)
        guard !ports.isEmpty else { return [] }

        let pids = Array(Set(ports.map(\.pid))).map(String.init).joined(separator: ",")
        let cwdOut = Shell.run("/usr/sbin/lsof", ["-a", "-d", "cwd", "-p", pids, "-F", "pn"], timeout: 8)
        let cwds = parseCwd(cwdOut.output)

        let psOut = Shell.run("/bin/ps", ["-o", "pid=,command=", "-p", pids], timeout: 5)
        var commands: [Int32: String] = [:]
        for line in psOut.output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let space = trimmed.firstIndex(of: " "), let pid = Int32(trimmed[..<space]) else { continue }
            commands[pid] = String(trimmed[trimmed.index(after: space)...]).trimmingCharacters(in: .whitespaces)
        }

        for i in ports.indices {
            let pid = ports[i].pid
            ports[i].commandLine = commands[pid]
            if let cwd = cwds[pid] {
                ports[i].cwd = cwd
                ports[i].projectName = projectName(for: cwd, roots: projectRoots)
            }
        }
        return ports.sorted {
            if $0.looksLikeDevServer != $1.looksLikeDevServer { return $0.looksLikeDevServer }
            return $0.port < $1.port
        }
    }

    /// cwd bir proje kökünün altındaysa projenin adını döndürür.
    public static func projectName(for cwd: URL, roots: [URL]) -> String? {
        let path = cwd.standardizedFileURL.path
        for root in roots {
            let rootPath = root.standardizedFileURL.path
            guard path.hasPrefix(rootPath + "/") else { continue }
            let rest = path.dropFirst(rootPath.count + 1)
            if let first = rest.split(separator: "/").first { return String(first) }
        }
        return nil
    }

    public enum StopResult: Sendable { case stopped, stillRunning, failed(String) }

    /// Önce kibarca (SIGTERM) durdurur; `force` ise SIGKILL gönderir.
    public static func stop(pid: Int32, force: Bool = false) async -> StopResult {
        guard pid > 1 else { return .failed("Geçersiz işlem") }
        if kill(pid, force ? SIGKILL : SIGTERM) != 0 {
            return .failed(String(cString: strerror(errno)))
        }
        for _ in 0..<15 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            if kill(pid, 0) != 0 { return .stopped }
        }
        return .stillRunning
    }
}
