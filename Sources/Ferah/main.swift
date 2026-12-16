import AppKit
import Foundation

// `--snapshot <klasör>`: arayüzün ekran görüntülerini üretir (README ve web sitesi için).
// `--demo`: kişisel veri yerine örnek verilerle açılır.
// `--report`: disk, temizlik, proje ve sunucu özetini terminale yazar.
// `--map [klasör]`: bir klasörün içindekileri boyuta göre sıralar (varsayılan: ev klasörü).
let arguments = CommandLine.arguments

if arguments.contains("--report") {
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        await Report.run()
        done.signal()
    }
    done.wait()
    exit(0)
} else if let index = arguments.firstIndex(of: "--map") {
    let path = index + 1 < arguments.count ? arguments[index + 1] : NSHomeDirectory()
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        await Report.map(URL(fileURLWithPath: (path as NSString).expandingTildeInPath))
        done.signal()
    }
    done.wait()
    exit(0)
} else if let index = arguments.firstIndex(of: "--snapshot") {
    let folder = index + 1 < arguments.count ? arguments[index + 1] : "snapshots"
    MainActor.assumeIsolated {
        SnapshotRunner.run(outputFolder: URL(fileURLWithPath: folder), demo: arguments.contains("--demo"))
    }
} else {
    if arguments.contains("--demo") {
        MainActor.assumeIsolated { DemoData.install(into: AppModel.shared) }
    }
    FerahApp.main()
}
