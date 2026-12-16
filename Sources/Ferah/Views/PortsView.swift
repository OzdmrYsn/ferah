import FerahCore
import SwiftUI

struct PortsView: View {
    @Environment(AppModel.self) private var model
    @State private var showOthers = false
    @State private var pendingStop: ListeningPort?

    var body: some View {
        let dev = model.ports.filter(\.looksLikeDevServer)
        let others = model.ports.filter { !$0.looksLikeDevServer }

        List {
            SwiftUI.Section {
                if dev.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "moon.zzz")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading) {
                            Text("Şu an çalışan geliştirme sunucusu yok")
                                .font(.headline)
                            Text("npm run dev, python manage.py runserver gibi bir şey başlattığında burada görünür.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 12)
                } else {
                    ForEach(dev) { port in
                        PortRow(port: port, onStop: { pendingStop = port })
                    }
                }
            } header: {
                Text("Geliştirme sunucuları")
                    .font(.headline)
                    .textCase(nil)
            } footer: {
                Text("Her 8 saniyede bir yenilenir. Durdur'a basınca işleme kibarca kapanması söylenir (SIGTERM).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !others.isEmpty {
                SwiftUI.Section(isExpanded: $showOthers) {
                    ForEach(others) { port in
                        PortRow(port: port, onStop: nil)
                    }
                } header: {
                    Text("Diğer uygulamalar ve sistem (\(others.count))")
                        .font(.headline)
                        .textCase(nil)
                }
            }
        }
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
        .navigationTitle("Çalışan sunucular")
        .navigationSubtitle(dev.isEmpty ? "Sessiz" : "\(dev.count) sunucu dinlemede")
        .toolbar {
            ToolbarItem {
                Button {
                    model.refreshPorts()
                } label: {
                    Label("Yenile", systemImage: "arrow.clockwise")
                }
            }
        }
        .confirmationDialog(
            "Sunucu durdurulsun mu?",
            isPresented: Binding(get: { pendingStop != nil }, set: { if !$0 { pendingStop = nil } }),
            presenting: pendingStop
        ) { port in
            Button("Durdur") { model.stop(port) }
            Button("Zorla durdur", role: .destructive) { model.stop(port, force: true) }
        } message: { port in
            Text(verbatim: "\(port.projectName ?? port.process) (:\(port.port), işlem \(port.pid)) durdurulacak. Kaydedilmemiş bir iş varsa kaybolabilir.")
        }
    }
}

struct PortRow: View {
    var port: ListeningPort
    var onStop: (() -> Void)?
    var compact = false

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: ":\(port.port)")
                .font(.system(compact ? .callout : .title3, design: .monospaced).weight(.semibold))
                .foregroundStyle(port.looksLikeDevServer ? Theme.accent : .secondary)
                .frame(minWidth: compact ? 56 : 76, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(port.projectName ?? port.process)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if !compact {
                        if port.localOnly {
                            Pill(text: "yalnızca bu Mac", symbol: "lock")
                        } else if port.looksLikeDevServer {
                            Pill(text: "ağa açık", color: .orange, symbol: "wifi")
                                .help("Aynı ağdaki diğer cihazlar bu sunucuya bağlanabilir.")
                        }
                    }
                }
                Text(compact ? port.summary : "\(port.summary) · işlem \(port.pid)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(port.commandLine ?? port.process)
            }

            Spacer()

            if port.servesWeb {
                Button {
                    Actions.open(port.url)
                } label: {
                    Image(systemName: "safari")
                }
                .buttonStyle(.borderless)
                .help("Tarayıcıda aç: \(port.url.absoluteString)")
                .accessibilityLabel("Tarayıcıda aç")
            }
            if let onStop, port.isStoppable {
                Button(action: onStop) {
                    Image(systemName: "stop.circle")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
                .help("Durdur")
                .accessibilityLabel("Sunucuyu durdur")
            }
        }
        .padding(.vertical, compact ? 2 : 6)
        .contextMenu {
            Button("Tarayıcıda aç") { Actions.open(port.url) }
            Button("Adresi kopyala") { Actions.copy(port.url.absoluteString) }
            if let cwd = port.cwd {
                Button("Klasörü Finder'da göster") { Actions.open(cwd) }
            }
            if let line = port.commandLine {
                Button("Komutu kopyala") { Actions.copy(line) }
            }
        }
    }
}
