import FerahCore
import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                FerahLogo(size: 26)
                Text("Ferah")
                    .font(.headline)
                Spacer()
                Button {
                    model.scan()
                    model.refreshPorts()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .disabled(model.isScanning)
                .help("Yeniden tara")
                .accessibilityLabel("Yeniden tara")
            }

            if let disk = model.disk {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        BigSize(bytes: disk.available, size: 28, color: Theme.color(for: disk.level))
                        Text("boş")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(Format.percent(disk.usedFraction) + " dolu")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: disk.usedFraction)
                        .tint(Theme.color(for: disk.level))
                    GrowthLine()
                }
            }

            Button {
                model.section = .cleanup
                open()
            } label: {
                HStack {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Güvenle açılabilir")
                            .font(.callout.weight(.medium))
                        Text(model.isScanning ? "Taranıyor…" : "Önbellekler ve uykudaki projeler")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.isScanning {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(Format.bytes(model.safeReclaimable))
                            .font(.callout.weight(.semibold).monospacedDigit())
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(10)
                .background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if model.lastCleanup != nil, let report = model.lastCleanup {
                HStack {
                    Image(systemName: "trash")
                    Text("\(Format.bytes(report.bytes)) Çöp Kutusu'nda bekliyor")
                        .font(.caption)
                    Spacer()
                    if !report.restorable.isEmpty {
                        Button("Geri al") { model.undoLastCleanup() }
                            .controlSize(.small)
                            .disabled(model.isRestoring || model.isCleaning)
                            .help("Taşınanları eski yerlerine döndür")
                    }
                    Button("Göster") { Actions.openTrash() }
                        .controlSize(.small)
                }
                .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("ÇALIŞAN SUNUCULAR")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                let servers = model.devServers
                if servers.isEmpty {
                    Text("Şu an dinlemede sunucu yok.")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(servers.prefix(6)) { port in
                        PortRow(port: port, onStop: port.isStoppable ? { model.stop(port) } : nil, compact: true)
                    }
                }
            }

            let attention = model.projectsNeedingAttention
            if !attention.isEmpty {
                Button {
                    model.section = .projects
                    open()
                } label: {
                    HStack {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                        Text("\(attention.count) projede gönderilmemiş değişiklik")
                            .font(.callout)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Divider()

            HStack {
                Button("Ferah'ı aç") { open() }
                    .keyboardShortcut("o")
                Spacer()
                Button {
                    openSettings()
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Ayarlar")
                .accessibilityLabel("Ayarlar")
                Button("Çık") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 330)
    }

    private func open() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
