import AppKit
import FerahCore
import SwiftUI

struct FerahApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel.shared

    var body: some Scene {
        Window("Ferah", id: "main") {
            RootView()
                .environment(model)
                .frame(minWidth: 880, minHeight: 580)
                .tint(Theme.accent)
        }
        .defaultSize(width: 1080, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Tarama") {
                Button("Yeniden tara") { model.scan(); model.loadProjects(); model.refreshPorts() }
                    .keyboardShortcut("r")
                Button("Son temizliği geri al") { model.undoLastCleanup() }
                    .keyboardShortcut("z", modifiers: [.command, .option])
                    .disabled(model.lastCleanup?.restorable.isEmpty ?? true || model.isRestoring || model.isCleaning)
                Button("Çöp Kutusu'nu aç") { Actions.openTrash() }
                Divider()
                ForEach(Section.allCases) { section in
                    Button(section.title) { model.section = section }
                        .keyboardShortcut(KeyEquivalent(Character("\(Section.allCases.firstIndex(of: section)! + 1)")))
                }
            }
            CommandGroup(replacing: .help) {
                Button("Ferah'ı tanıt") { model.showOnboarding = true }
                Button("Ferah web sitesi") { Actions.open(URL(string: "https://ozdmrysn.github.io/ferah/")!) }
                Button("Yeni sürümleri gör") { Actions.open(URL(string: "https://github.com/OzdmrYsn/ferah/releases")!) }
                Button("Hata bildir") { Actions.open(URL(string: "https://github.com/OzdmrYsn/ferah/issues/new")!) }
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environment(model)
                .tint(Theme.accent)
        } label: {
            MenuBarLabel()
                .environment(model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
                .tint(Theme.accent)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { @MainActor in
            LowSpaceNotifier.shared.setUp()
            AppModel.shared.start()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows where window.identifier?.rawValue == "main" || window.title == "Ferah" {
                window.makeKeyAndOrderFront(nil)
                return false
            }
        }
        return true
    }
}

/// Menü çubuğundaki yazı: boş alan ya da doluluk.
struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let style = model.settings.menuBarStyle
        HStack(spacing: 4) {
            Image(systemName: model.disk?.level == .critical ? "wind.circle.fill" : "wind")
            if let disk = model.disk, style != .icon {
                Text(style == .free ? Format.bytes(disk.available) : Format.percent(disk.usedFraction))
                    .monospacedDigit()
            }
        }
        .onAppear {
            model.openMainWindow = { openWindow(id: "main") }
        }
    }
}
