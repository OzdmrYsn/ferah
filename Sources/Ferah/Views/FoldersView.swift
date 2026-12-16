import FerahCore
import SwiftUI

/// Disk haritası: ev klasöründen başlayarak klasörlerin ne kadar yer kapladığını gösterir.
struct FoldersView: View {
    @Environment(AppModel.self) private var model
    @State private var pendingTrash: FolderEntry?
    @State private var showAll = false

    private var key: String { model.mapFolder.path }
    /// Ölçülmekte olanlar en üstte (genelde en büyükler onlardır), sonra boyuta göre.
    private var entries: [FolderEntry] {
        (model.mapCache[key] ?? []).sorted { a, b in
            if a.isPending != b.isPending { return a.isPending }
            if a.isPending { return a.name.localizedStandardCompare(b.name) == .orderedAscending }
            return a.bytes > b.bytes
        }
    }
    private var measuredCount: Int { (model.mapCache[key] ?? []).filter { !$0.isPending }.count }
    private var total: Int64 { entries.reduce(0) { $0 + $1.bytes } }
    private var isLoading: Bool { model.mapLoading.contains(key) }

    /// Çok kalabalık klasörlerde küçük öğeler tek satırda toplanır.
    private static let visibleLimit = 60

    var body: some View {
        VStack(spacing: 0) {
            Breadcrumbs()
            Divider()
            if entries.isEmpty && isLoading {
                ProgressView("Ölçülüyor…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if entries.isEmpty {
                ContentUnavailableView("Bu klasör boş", systemImage: "folder", description: Text("Ya da Ferah'ın okumasına izin verilmiyor."))
            } else {
                list
            }
        }
        .navigationTitle("Disk haritası")
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    model.mapUp()
                } label: {
                    Label("Üst klasör", systemImage: "chevron.up")
                }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(model.mapPath.count <= 1)
                .help("Üst klasöre çık (⌘↑)")

                Button {
                    Actions.reveal(model.mapFolder)
                } label: {
                    Label("Finder'da göster", systemImage: "folder")
                }
                .help("Bu klasörü Finder'da göster")

                Button {
                    model.loadMap(force: true)
                } label: {
                    Label("Yeniden ölç", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
                .help("Bu klasörü yeniden ölç")
            }
        }
        .onAppear { model.loadMap() }
        .onChange(of: key) { showAll = false }
        .confirmationDialog(
            "“\(pendingTrash?.name ?? "")” Çöp Kutusu'na taşınsın mı?",
            isPresented: Binding(get: { pendingTrash != nil }, set: { if !$0 { pendingTrash = nil } }),
            presenting: pendingTrash
        ) { entry in
            Button("Çöp Kutusu'na taşı") {
                model.trash([entry.url], sizes: [entry.url: entry.bytes])
            }
        } message: { entry in
            Text("\(Format.bytes(entry.bytes))\(entry.isFolder ? " (içindeki her şeyle birlikte)" : ""). Vazgeçersen “Geri al” ile eski yerine koyabilirsin.")
        }
    }

    private var subtitle: String {
        if isLoading {
            let done = measuredCount
            if let expected = model.mapExpected[key], expected > 0 {
                return "Ölçülüyor: \(done)/\(expected)"
            }
            return "Ölçülüyor…"
        }
        return "\(Format.bytes(total)) · \(entries.count) öğe"
    }

    private var list: some View {
        let shown = showAll ? entries : Array(entries.prefix(Self.visibleLimit))
        let hidden = entries.dropFirst(shown.count)
        let largest = max(entries.first?.bytes ?? 1, 1)
        return List {
            ForEach(shown) { entry in
                FolderRow(entry: entry, total: max(total, 1), largest: largest, showPercent: !isLoading, startedAt: model.mapStartedAt) {
                    if entry.isFolder { model.openMapFolder(entry.url) }
                } onTrash: {
                    pendingTrash = entry
                }
            }
            if !hidden.isEmpty {
                Button {
                    showAll = true
                } label: {
                    HStack {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(.secondary)
                            .frame(width: 26)
                        Text("\(hidden.count) küçük öğe daha")
                        Spacer()
                        Text(Format.bytes(hidden.reduce(0) { $0 + $1.bytes }))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, 6)
            }
            if isLoading {
                TimelineView(.periodic(from: .now, by: 5)) { context in
                    let slow = context.date.timeIntervalSince(model.mapStartedAt) > FolderRow.slowAfter
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if slow {
                            Image(systemName: "icloud.and.arrow.down")
                                .foregroundStyle(.orange)
                            Text("Bazı klasörler yanıt vermiyor. iCloud Drive'daki dosyalar indirilmeyi ya da eşitlenmeyi bekliyor olabilir; diğer sonuçlar hazır.")
                                .foregroundStyle(.secondary)
                        } else {
                            ProgressView().controlSize(.small)
                            Text("Diğer öğeler ölçülüyor…")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.callout)
                }
                .padding(.vertical, 6)
            } else if model.mapPath.count == 1, let disk = model.disk, disk.used > total {
                Label("Ev klasörün \(Format.bytes(total)) yer kaplıyor. Diskteki diğer \(Format.bytes(disk.used - total)); macOS, Uygulamalar klasörü ve sistem verilerine ait.", systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
        }
        .listStyle(.inset)
        .animation(.easeOut(duration: 0.2), value: entries.map(\.id))
    }
}

/// Ev › Library › Caches gibi yol göstergesi.
private struct Breadcrumbs: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Array(model.mapPath.enumerated()), id: \.offset) { index, url in
                    if index > 0 {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    let isLast = index == model.mapPath.count - 1
                    Button {
                        model.goToMapLevel(index)
                    } label: {
                        HStack(spacing: 5) {
                            if index == 0 {
                                Image(systemName: "house.fill")
                                    .foregroundStyle(Theme.accent)
                            }
                            Text(index == 0 ? "Ev klasörü" : url.lastPathComponent)
                                .fontWeight(isLast ? .semibold : .regular)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(isLast ? Theme.accent.opacity(0.12) : .clear, in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isLast)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }
}

private struct FolderRow: View {
    let entry: FolderEntry
    let total: Int64
    let largest: Int64
    var showPercent = true
    var startedAt = Date()
    let onOpen: () -> Void

    /// Bu kadar saniyedir ölçülen öğe "yanıt vermiyor" sayılır (çoğunlukla iCloud).
    static let slowAfter: TimeInterval = 25
    let onTrash: () -> Void

    private var percentText: String {
        if entry.bytes == 0 { return "" }
        let fraction = Double(entry.bytes) / Double(total)
        if fraction < 0.005 { return "<%1" }
        return Format.percent(fraction)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: Actions.icon(for: entry.url))
                .resizable()
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(entry.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if entry.name.hasPrefix(".") {
                        Text("gizli")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.quaternary, in: Capsule())
                    }
                }
                GeometryReader { proxy in
                    if entry.isProtected || entry.isPending {
                        Capsule().fill(.quaternary.opacity(0.4))
                    } else {
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary.opacity(0.6))
                        Capsule()
                            .fill(LinearGradient(colors: [Theme.mint, Theme.teal], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(3, proxy.size.width * CGFloat(Double(entry.bytes) / Double(largest))))
                    }
                    }
                }
                .frame(height: 5)
            }

            if entry.isPending {
                TimelineView(.periodic(from: .now, by: 5)) { context in
                    if context.date.timeIntervalSince(startedAt) > Self.slowAfter {
                        Label("yanıt vermiyor", systemImage: "hourglass")
                            .help("Bu klasör ölçülürken macOS yanıt vermiyor. iCloud Drive'daysa dosyalar indirilmeyi ya da eşitlenmeyi bekliyor olabilir.")
                    } else {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.mini)
                            Text("ölçülüyor")
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 128, alignment: .trailing)
            } else if entry.isProtected {
                Label("macOS korumalı", systemImage: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 128, alignment: .trailing)
                    .help("Diğer uygulamaların verileri ve kişisel veriler. macOS bu klasörlerin okunmasına izin vermediği için Ferah ölçmez.")
            } else {
                Text(showPercent ? percentText : "")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .frame(width: 46, alignment: .trailing)

                Text(entry.bytes == 0 ? "boş" : Format.bytes(entry.bytes))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(entry.bytes == 0 ? .secondary : .primary)
                    .monospacedDigit()
                    .frame(width: 76, alignment: .trailing)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .opacity(entry.isFolder ? 1 : 0)
                .frame(width: 10)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .hoverHighlight()
        .contextMenu {
            if entry.isFolder {
                Button("Aç") { onOpen() }
            }
            Button("Finder'da göster") { Actions.reveal(entry.url) }
            Button("Yolu kopyala") { Actions.copy(entry.url.path) }
            Divider()
            Button("Çöp Kutusu'na taşı…", role: .destructive) { onTrash() }
                .disabled(entry.isPending || entry.isProtected || !Trash.isAllowed(entry.url))
        }
        .help(entry.isFolder ? "İçine girmek için tıkla" : Format.shortPath(entry.url))
    }
}
