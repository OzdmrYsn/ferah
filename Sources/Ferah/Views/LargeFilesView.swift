import FerahCore
import QuickLookUI
import SwiftUI

struct LargeFilesView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: Set<LargeFile.ID> = []
    @State private var kind: LargeFile.Kind?
    @State private var sortOrder = [KeyPathComparator(\LargeFile.bytes, order: .reverse)]
    @State private var search = ""
    @State private var confirm = false

    private var visible: [LargeFile] {
        model.largeFiles
            .filter { kind == nil || $0.kind == kind }
            .filter { search.isEmpty || $0.url.lastPathComponent.localizedCaseInsensitiveContains(search) }
            .sorted(using: sortOrder)
    }

    var body: some View {
        VStack(spacing: 0) {
            if model.largeFilesLoadedAt == nil && !model.isFindingLargeFiles {
                ContentUnavailableView {
                    Label("Büyük dosyaları bul", systemImage: "doc.viewfinder")
                } description: {
                    Text("Ferah, ev klasöründeki \(model.settings.largeFileMB) MB'tan büyük dosyaları Spotlight ile bulur. Videolar, PSD'ler, eski disk görüntüleri…")
                } actions: {
                    Button("Ara") { model.findLargeFiles() }
                        .buttonStyle(.borderedProminent)
                }
            } else if model.isFindingLargeFiles && model.largeFiles.isEmpty {
                ProgressView("Aranıyor…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                table
                Divider()
                bottomBar
            }
        }
        .navigationTitle("Büyük dosyalar")
        .navigationSubtitle(model.largeFilesLoadedAt == nil ? "" : "\(visible.count) dosya · \(Format.bytes(visible.reduce(0) { $0 + $1.bytes }))")
        .searchable(text: $search, placement: .toolbar, prompt: "Dosya adı")
        .toolbar {
            ToolbarItemGroup {
                Picker("Tür", selection: $kind) {
                    Text("Tüm türler").tag(LargeFile.Kind?.none)
                    Divider()
                    ForEach(LargeFile.Kind.allCases, id: \.self) { kind in
                        Text(kind.title).tag(LargeFile.Kind?.some(kind))
                    }
                }
                .frame(width: 160)

                Picker("En az", selection: Binding(
                    get: { model.settings.largeFileMB },
                    set: { model.settings.largeFileMB = $0; model.findLargeFiles() }
                )) {
                    Text("100 MB").tag(100)
                    Text("250 MB").tag(250)
                    Text("500 MB").tag(500)
                    Text("1 GB").tag(1000)
                    Text("5 GB").tag(5000)
                }
                .frame(width: 110)
                .help("Gösterilecek en küçük dosya boyutu")

                Button {
                    model.findLargeFiles()
                } label: {
                    Label("Yeniden ara", systemImage: "arrow.clockwise")
                }
                .disabled(model.isFindingLargeFiles)
            }
        }
        .confirmationDialog("Seçilen dosyalar Çöp Kutusu'na taşınsın mı?", isPresented: $confirm) {
            Button("Çöp Kutusu'na taşı") { trashSelection() }
        } message: {
            Text("\(selection.count) dosya (\(Format.bytes(selectedBytes))) Çöp Kutusu'na taşınacak. Geri alabilirsin.")
        }
    }

    private var table: some View {
        Table(visible, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Ad", value: \.url.lastPathComponent) { file in
                HStack(spacing: 8) {
                    Image(nsImage: Actions.icon(for: file.url))
                        .resizable()
                        .frame(width: 20, height: 20)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(file.url.lastPathComponent)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(Format.shortPath(file.url.deletingLastPathComponent()))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.head)
                    }
                }
            }
            .width(min: 260, ideal: 420)

            TableColumn("Tür", value: \.kind.title) { file in
                Text(file.kind.title)
                    .foregroundStyle(.secondary)
            }
            .width(min: 70, ideal: 110)

            TableColumn("Son kullanım", value: \.sortableLastUsed) { file in
                Text(Format.relative(file.lastUsed))
                    .foregroundStyle(.secondary)
            }
            .width(min: 90, ideal: 120)

            TableColumn("Boyut", value: \.bytes) { file in
                Text(Format.bytes(file.bytes))
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 70, ideal: 90)
        }
        .contextMenu(forSelectionType: LargeFile.ID.self) { ids in
            if let id = ids.first, let file = model.largeFiles.first(where: { $0.id == id }) {
                Button("Aç") { Actions.open(file.url) }
                Button("Finder'da göster") { Actions.reveal(file.url) }
                Button("Hızlı Bakış") { QuickLook.show(file.url) }
                Button("Yolu kopyala") { Actions.copy(file.url.path) }
                Divider()
                Button("Çöp Kutusu'na taşı") {
                    selection = ids
                    confirm = true
                }
            }
        } primaryAction: { ids in
            if let id = ids.first, let file = model.largeFiles.first(where: { $0.id == id }) {
                Actions.reveal(file.url)
            }
        }
        .onKeyPress(.space) {
            if let id = selection.first, let file = model.largeFiles.first(where: { $0.id == id }) {
                QuickLook.show(file.url)
                return .handled
            }
            return .ignored
        }
    }

    private var selectedBytes: Int64 {
        model.largeFiles.filter { selection.contains($0.id) }.reduce(0) { $0 + $1.bytes }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Text(selection.isEmpty ? "Bir dosya seç; boşluk tuşuyla önizle, çift tıklayınca Finder'da gösterir." : "\(selection.count) dosya seçildi · \(Format.bytes(selectedBytes))")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            if model.isFindingLargeFiles { ProgressView().controlSize(.small) }
            Button("Finder'da göster") {
                let urls = model.largeFiles.filter { selection.contains($0.id) }.map(\.url)
                NSWorkspace.shared.activateFileViewerSelecting(urls)
            }
            .disabled(selection.isEmpty)
            Button {
                confirm = true
            } label: {
                Label("Çöp Kutusu'na taşı", systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .disabled(selection.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func trashSelection() {
        let files = model.largeFiles.filter { selection.contains($0.id) }
        var sizes: [URL: Int64] = [:]
        for f in files { sizes[f.url] = f.bytes }
        model.trash(files.map(\.url), sizes: sizes)
        selection = []
    }
}

extension LargeFile {
    var sortableLastUsed: Date { lastUsed ?? .distantPast }
}

/// Basit Hızlı Bakış paneli.
@MainActor
enum QuickLook {
    private static let source = PreviewSource()

    static func show(_ url: URL) {
        source.url = url
        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = source
        panel.reloadData()
        panel.makeKeyAndOrderFront(nil)
    }

    final class PreviewSource: NSObject, QLPreviewPanelDataSource {
        var url: URL?
        func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { url == nil ? 0 : 1 }
        func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
            url as NSURL?
        }
    }
}
