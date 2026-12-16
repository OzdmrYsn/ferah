import FerahCore
import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if model.lastCleanup != nil {
                    TrashBanner()
                }
                HeroCard()
                CategoryBreakdown()
                GrowthCard()
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    ProjectsTile()
                    ServersTile()
                    LargeFilesTile()
                    TrashTile()
                }
                PrivacyNote()
            }
            .padding(24)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Özet")
        .toolbar {
            ToolbarItem {
                Button {
                    model.scan()
                    model.loadProjects()
                } label: {
                    Label("Yeniden tara", systemImage: "arrow.clockwise")
                }
                .disabled(model.isScanning)
                .help("Diski yeniden tara (⌘R)")
            }
        }
    }
}

private struct HeroCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(padding: 24) {
            HStack(alignment: .center, spacing: 32) {
                ZStack {
                    if let disk = model.disk {
                        DiskRing(
                            fraction: disk.usedFraction,
                            color: Theme.color(for: disk.level),
                            lineWidth: 18,
                            reclaimFraction: disk.total > 0 ? Double(model.safeReclaimable) / Double(disk.total) : 0
                        )
                        VStack(spacing: 2) {
                            Text(Format.percent(disk.usedFraction))
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text("dolu")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        ProgressView()
                    }
                }
                .frame(width: 170, height: 170)

                VStack(alignment: .leading, spacing: 14) {
                    if let disk = model.disk {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(headline(for: disk))
                                .font(.title2.weight(.semibold))
                            Text("\(disk.name) · \(Format.bytes(disk.total)) diskin \(Format.bytes(disk.available)) kadarı boş.")
                                .foregroundStyle(.secondary)
                        }
                    }

                    Divider()

                    HStack(alignment: .firstTextBaseline, spacing: 28) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Güvenle açılabilir")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            BigSize(bytes: model.safeReclaimable, size: 34, color: Theme.accent)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Göz atılabilir")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            BigSize(bytes: model.totalReclaimable - model.safeReclaimable, size: 24, color: .secondary)
                        }
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 10) {
                        if model.isScanning {
                            ProgressView().controlSize(.small)
                            Text("Taranıyor…")
                                .foregroundStyle(.secondary)
                        } else {
                            Button {
                                model.section = .cleanup
                            } label: {
                                Label("Temizliğe geç", systemImage: "sparkles")
                                    .padding(.horizontal, 6)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .disabled(model.cleanupItems.isEmpty)

                            if let last = model.lastScan {
                                Text("Son tarama \(Format.relative(last).lowercased())")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func headline(for disk: DiskInfo) -> String {
        switch disk.level {
        case .critical: "Diskin nefes almakta zorlanıyor"
        case .tight: "Disk biraz sıkışık"
        case .comfortable: "Diskin ferah"
        }
    }
}

private struct CategoryBreakdown: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let categories = CleanupCategory.allCases
            .map { ($0, model.bytes(in: $0)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
        let total = max(1, categories.reduce(0) { $0 + $1.1 })

        Card(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Yer nereye gidiyor?")
                        .font(.headline)
                    Spacer()
                    if model.isScanning {
                        ProgressView().controlSize(.small)
                    }
                }

                if categories.isEmpty {
                    Text(model.isScanning ? "Önbellekler ve proje klasörleri ölçülüyor…" : "Temizlenecek bir şey bulunamadı. Diskin tertemiz.")
                        .foregroundStyle(.secondary)
                } else {
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            ForEach(categories, id: \.0) { category, bytes in
                                Rectangle()
                                    .fill(Theme.color(for: category).gradient)
                                    .frame(width: max(3, geo.size.width * CGFloat(Double(bytes) / Double(total)) - 2))
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .frame(height: 14)
                    .animation(.smooth, value: model.totalReclaimable)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], alignment: .leading, spacing: 4) {
                        ForEach(categories, id: \.0) { category, bytes in
                            Button {
                                model.cleanupFilter = category
                                model.section = .cleanup
                            } label: {
                                HStack(spacing: 10) {
                                    Circle()
                                        .fill(Theme.color(for: category))
                                        .frame(width: 9, height: 9)
                                    Image(systemName: category.symbol)
                                        .frame(width: 18)
                                        .foregroundStyle(.secondary)
                                    Text(category.title)
                                    Spacer()
                                    Text(Format.bytes(bytes))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .hoverHighlight()
                        }
                    }
                }
            }
        }
    }
}

private struct Tile<Content: View>: View {
    var title: String
    var symbol: String
    var color: Color
    var action: (() -> Void)?
    @ViewBuilder var content: Content

    var body: some View {
        Button {
            action?()
        } label: {
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: symbol)
                            .font(.title3)
                            .foregroundStyle(color)
                            .frame(width: 32, height: 32)
                            .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text(title)
                            .font(.headline)
                        Spacer()
                        if action != nil {
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                    }
                    content
                }
                .frame(maxWidth: .infinity, minHeight: 104, maxHeight: 104, alignment: .topLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ProjectsTile: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Tile(title: "Projeler", symbol: "folder.badge.gearshape", color: Theme.color(for: .projects), action: { model.section = .projects }) {
            if model.isLoadingProjects && model.projects.isEmpty {
                ProgressView().controlSize(.small)
            } else {
                let attention = model.projectsNeedingAttention.count
                Text("\(model.projects.count) proje")
                    .font(.title3.weight(.semibold))
                Text(attention == 0 ? "Hepsi kaydedilmiş ve gönderilmiş." : "\(attention) projede kaydedilmemiş ya da gönderilmemiş değişiklik var.")
                    .font(.callout)
                    .foregroundStyle(attention == 0 ? Color.secondary : Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ServersTile: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Tile(title: "Çalışan sunucular", symbol: "antenna.radiowaves.left.and.right", color: Theme.color(for: .apps), action: { model.section = .ports }) {
            let servers = model.devServers
            Text(servers.isEmpty ? "Hiçbiri" : "\(servers.count) sunucu")
                .font(.title3.weight(.semibold))
            Text(servers.isEmpty ? "Şu an dinlemede bir geliştirme sunucusu yok." : servers.prefix(3).map { ":\($0.port) \($0.projectName ?? $0.summary)" }.joined(separator: " · "))
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}

private struct LargeFilesTile: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Tile(title: "Büyük dosyalar", symbol: "doc.on.doc", color: Theme.color(for: .downloads), action: {
            model.section = .largeFiles
            if model.largeFilesLoadedAt == nil { model.findLargeFiles() }
        }) {
            if model.largeFilesLoadedAt == nil {
                Text("Bul")
                    .font(.title3.weight(.semibold))
                Text("\(model.settings.largeFileMB) MB'tan büyük dosyaları Spotlight ile saniyeler içinde bul.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text("\(model.largeFiles.count) dosya")
                    .font(.title3.weight(.semibold))
                Text("Toplam \(Format.bytes(model.largeFiles.reduce(0) { $0 + $1.bytes })).")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct TrashTile: View {
    @Environment(AppModel.self) private var model
    @State private var confirm = false

    var body: some View {
        Tile(title: "Çöp Kutusu", symbol: "trash", color: Theme.color(for: .system), action: nil) {
            if let bytes = model.trashBytes {
                Text(Format.bytes(bytes))
                    .font(.title3.weight(.semibold))
            } else {
                Text("Boyutu bilinmiyor")
                    .font(.title3.weight(.semibold))
            }
            HStack {
                Button("Aç") { Actions.openTrash() }
                Button("Boşalt…") { confirm = true }
                    .disabled(model.trashBytes == 0)
            }
            .controlSize(.small)
        }
        .confirmationDialog("Çöp Kutusu boşaltılsın mı?", isPresented: $confirm) {
            Button("Çöp Kutusunu Boşalt", role: .destructive) { model.emptyTrash() }
        } message: {
            Text("Çöp Kutusu'ndaki her şey kalıcı olarak silinir. Bu işlem geri alınamaz.")
        }
    }
}

struct TrashBanner: View {
    @Environment(AppModel.self) private var model
    @State private var confirm = false

    var body: some View {
        if let report = model.lastCleanup {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Format.bytes(report.bytes)) Çöp Kutusu'na taşındı")
                        .font(.headline)
                    Text(report.failures > 0
                         ? "\(report.failures) öğe taşınamadı (kullanımda ya da izin yok). Yer açmak için Çöp Kutusu'nu boşalt."
                         : "Yer açmak için Çöp Kutusu'nu boşalt. Vazgeçersen “Geri al” her şeyi yerine koyar.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !report.restorable.isEmpty {
                    Button {
                        model.undoLastCleanup()
                    } label: {
                        if model.isRestoring {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("Geri al", systemImage: "arrow.uturn.backward")
                        }
                    }
                    .disabled(model.isRestoring || model.isCleaning)
                    .help("Taşınanları eski yerlerine döndür")
                }
                Button("Çöp Kutusunu aç") { Actions.openTrash() }
                Button("Boşalt…") { confirm = true }
                    .buttonStyle(.borderedProminent)
                Button {
                    model.lastCleanup = nil
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .help("Kapat")
                .accessibilityLabel("Bildirimi kapat")
            }
            .padding(14)
            .background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.accent.opacity(0.25)))
            .confirmationDialog("Çöp Kutusu boşaltılsın mı?", isPresented: $confirm) {
                Button("Çöp Kutusunu Boşalt", role: .destructive) { model.emptyTrash() }
            } message: {
                Text("Çöp Kutusu'ndaki her şey (Ferah'ın taşıdıkları ve daha önce attıkların) kalıcı olarak silinir.")
            }
        } else if let note = model.restoreNote {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.circle")
                    .foregroundStyle(.orange)
                Text(note)
                    .font(.callout)
                Spacer()
                Button {
                    model.restoreNote = nil
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Bildirimi kapat")
            }
            .padding(12)
            .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

private struct PrivacyNote: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 6) {
            if model.totalFreed > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "leaf")
                    Text("Ferah ile bugüne kadar \(Format.bytes(model.totalFreed)) temizledin.")
                }
                .foregroundStyle(Theme.accent)
            }
            HStack(spacing: 8) {
                Image(systemName: "lock.shield")
                Text("Ferah internete bağlanmaz ve hiçbir şeyi kalıcı silmez: seçtiklerin Çöp Kutusu'na gider, istersen geri alırsın.")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}
