import Foundation

/// Küçük, zaman aşımlı komut çalıştırıcı. Kabuk kullanmaz: argümanlar doğrudan geçer.
///
/// Çıktı, iş parçacığı bekletmeyen `readabilityHandler` ile toplanır; böylece aynı anda
/// çok sayıda komut çalışsa da GCD iş parçacığı havuzu tükenmez. Komutun başlattığı ve
/// çıktı borusunu açık tutan bir alt süreç (ör. git fsmonitor) olsa bile çağrı takılmaz.
public enum Shell {
    public struct Result: Sendable {
        public let status: Int32
        public let output: String
        public let error: String
        public var ok: Bool { status == 0 }
    }

    @discardableResult
    public static func run(_ executable: String, _ arguments: [String], cwd: URL? = nil, timeout: TimeInterval = 10) -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let cwd { process.currentDirectoryURL = cwd }
        var env = ProcessInfo.processInfo.environment
        env["LC_ALL"] = "en_US.UTF-8"
        env["GIT_TERMINAL_PROMPT"] = "0"
        env["GIT_OPTIONAL_LOCKS"] = "0"
        process.environment = env

        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice

        let outBox = LockedData()
        let errBox = LockedData()
        let outDone = DispatchSemaphore(value: 0)
        let errDone = DispatchSemaphore(value: 0)
        out.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                outDone.signal()
            } else {
                outBox.append(data)
            }
        }
        err.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                errDone.signal()
            } else {
                errBox.append(data)
            }
        }

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }

        do {
            try process.run()
        } catch {
            out.fileHandleForReading.readabilityHandler = nil
            err.fileHandleForReading.readabilityHandler = nil
            return Result(status: -1, output: "", error: error.localizedDescription)
        }
        // Kendi uçlarımızı kapat ki EOF gelebilsin
        try? out.fileHandleForWriting.close()
        try? err.fileHandleForWriting.close()

        var timedOut = false
        if exited.wait(timeout: .now() + timeout) == .timedOut {
            timedOut = true
            process.terminate()
            if exited.wait(timeout: .now() + 1) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = exited.wait(timeout: .now() + 1)
            }
        }
        // Kalan çıktıyı kısa süre bekle; boruyu açık tutan bir alt süreç varsa vazgeç
        _ = outDone.wait(timeout: .now() + 0.5)
        _ = errDone.wait(timeout: .now() + 0.5)
        out.fileHandleForReading.readabilityHandler = nil
        err.fileHandleForReading.readabilityHandler = nil

        return Result(
            status: timedOut ? -2 : (process.isRunning ? -2 : process.terminationStatus),
            output: String(decoding: outBox.data, as: UTF8.self),
            error: String(decoding: errBox.data, as: UTF8.self)
        )
    }
}

private final class LockedData: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = Data()
    func append(_ data: Data) { lock.lock(); storage.append(data); lock.unlock() }
    var data: Data { lock.lock(); defer { lock.unlock() }; return storage }
}
