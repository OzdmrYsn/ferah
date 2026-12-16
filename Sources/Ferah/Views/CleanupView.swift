import FerahCore
import SwiftUI

struct CleanupView: View {
    @Environment(AppModel.self) private var model
    @State private var expanded: Set<String> = []
    @State private var confirm = false

    var body: some View {
        @Bindable var model = model
        let visible = model.visibleCleanupItems
        let categories = CleanupCategory.allCases.filter { category in visible.contains { $0.category == category } }

        VStack(spacing: 0) {
            if model.lastCleanup != nil {
                TrashBanner()
                    .padding([.horizontal, .top], 16)
            }
            if model.cleanupItems.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(categories) { category in
                        SwiftUI.Section {
                            ForEach(visible.filter { $0.category == category }) { item in
                                CleanupRow(item: item, expanded: expanded.contains(item.id)) {
                                    withAnimation(.snappy) {
                                        if expanded.contains(item.id) { expanded.remove(item.id) } else { expanded.insert(item.id) }
                                    }
                                }
                            }
                        } header: {
                            CategoryHeader(category: category, bytes: visible.filter { $0.category == category }.reduce(0) { $0 + $1.bytes })
                        }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }
            Divider()
            bottomBar
        }
        .navigationTitle("Temizlik")
        .navigationSubtitle(model.isScanning ? "Taranıyor…" : "\(Format.bytes(model.totalReclaimable)) bulundu")
        .toolbar {
            ToolbarItemGroup {
                Picker("Kategori", selection: $model.cleanupFilter) {
                    Text("Tüm kategoriler").tag(CleanupCategory?.none)
                    Divider()
                    ForEach(CleanupCategory.allCases) { category in
                        Label(category.title, systemImage: category.symbol).tag(CleanupCategory?.some(category))
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 190)

                Menu {
                    Button("Güvenli olanları seç") { model.selectSafe() }
                    Button("Seçimi kaldır") { model.selectNone() }
                    Divider()
                    Button("Hepsini aç") { expanded = Set(model.cleanupItems.map(\.id)) }
                    Button("Hepsini kapat") { expanded = [] }
                } label: {
                    Label("Seçim", systemImage: "checklist")
                }

                Button {
                    model.scan()
                } label: {
                    Label("Yeniden tara", systemImage: "arrow.clockwise")
                }
                .disabled(model.isScanning)
            }
        }
        .confirmationDialog("Seçilenler Çöp Kutusu'na taşınsın mı?", isPresented: $confirm) {
            Button("\(Format.bytes(model.selectedBytes)) Çöp Kutusu'na taşı") { model.cleanSelected() }
        } message: {
            Text("\(model.selectedCount) öğe Çöp Kutusu'na taşınacak. Kalıcı silinmez; Çöp Kutusu'nu boşaltana kadar Finder'dan geri alabilirsin.")
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if model.isScanning {
            VStack(spacing: 14) {
                ProgressView()
                Text("Önbellekler, projeler ve İndirilenler ölçülüyor…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                Label("Temizlenecek bir şey yok", systemImage: "sparkles")
            } description: {
                Text(model.lastScan == nil ? "Tarama başlatınca Ferah yeniden oluşturulabilir dosyaları bulur." : "Ferah tanıdığı yerlerde gereksiz dosya bulamadı.")
            } actions: {
                Button("Tara") { model.scan() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(model.selectedCount == 0 ? "Hiçbir şey seçilmedi" : "\(model.selectedCount) öğe seçildi")
                    .font(.callout.weight(.medium))
                Text(model.cleanupFilter.map { "Yalnızca “\($0.title)” içindeki seçimler taşınır." } ?? "Seçilenler Çöp Kutusu'na gider, geri alınabilir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if model.isScanning {
                ProgressView().controlSize(.small)
            }
            BigSize(bytes: model.selectedBytes, size: 22, color: model.selectedBytes > 0 ? Theme.accent : .secondary)
            Button {
                confirm = true
            } label: {
                if model.isCleaning {
                    ProgressView().controlSize(.small).padding(.horizontal, 20)
                } else {
                    Label("Çöp Kutusu'na taşı", systemImage: "trash")
                        .padding(.horizontal, 4)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.selectedCount == 0 || model.isCleaning)
            .keyboardShortcut(.delete, modifiers: .command)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

private struct CategoryHeader: View {
    var category: CleanupCategory
    var bytes: Int64

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: category.symbol)
                .foregroundStyle(Theme.color(for: category))
            VStack(alignment: .leading, spacing: 1) {
                Text(category.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(category.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Format.bytes(bytes))
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
        .textCase(nil)
    }
}

private struct CleanupRow: View {
    @Environment(AppModel.self) private var model
    var item: CleanupItem
    var expanded: Bool
    var toggleExpanded: () -> Void

    var body: some View {
        let state = model.selectionState(of: item)
        let runningApp = model.runningAppName(for: item)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                SelectionBox(state: state) { model.toggle(item) }
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(item.title)
                            .font(.body.weight(.medium))
                        SafetyBadge(safety: item.safety)
                        if item.entries.count > 1 {
                            Pill(text: "\(item.entries.count) öğe")
                        }
                    }
                    Text(item.detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let runningApp {
                        Label("\(runningApp) açık. Temizlemeden önce kapatman iyi olur.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    if expanded, let restore = item.restore {
                        Label(restore, systemImage: "arrow.uturn.backward.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 12)

                Text(Format.bytes(item.bytes))
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(state == .none ? .secondary : .primary)

                Button(action: toggleExpanded) {
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(expanded ? "Gizle" : "Ayrıntıları göster")
                .accessibilityLabel(expanded ? "Ayrıntıları gizle" : "Ayrıntıları göster")
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .onTapGesture(count: 1) { toggleExpanded() }

            if expanded {
                VStack(spacing: 0) {
                    ForEach(item.entries) { entry in
                        EntryRow(entry: entry)
                    }
                }
                .padding(.leading, 30)
                .padding(.bottom, 6)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .contextMenu {
            if let first = item.entries.first {
                Button("Finder'da göster") { Actions.reveal(first.url) }
                Button("Yolu kopyala") { Actions.copy(item.entries.map(\.url.path).joined(separator: "\n")) }
            }
        }
    }
}

private struct EntryRow: View {
    @Environment(AppModel.self) private var model
    var entry: CleanupEntry

    var body: some View {
        HStack(spacing: 10) {
            SelectionBox(state: model.selectedPaths.contains(entry.id) ? .all : .none, small: true) {
                model.toggle(entry)
            }
            Image(nsImage: Actions.icon(for: entry.url))
                .resizable()
                .frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.label ?? entry.url.lastPathComponent)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(Format.shortPath(entry.url.deletingLastPathComponent()))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if let modified = entry.modified {
                Text(Format.relative(modified))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(Format.bytes(entry.bytes))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .trailing)
            Button {
                Actions.reveal(entry.url)
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Finder'da göster")
            .accessibilityLabel("Finder'da göster")
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .hoverHighlight()
    }
}

/// Üç durumlu onay kutusu.
struct SelectionBox: View {
    var state: AppModel.SelectionState
    var small = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(small ? .body : .title3)
                .foregroundStyle(state == .none ? Color.secondary : Theme.accent)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state == .none ? "Seçili değil" : "Seçili")
    }

    private var symbol: String {
        switch state {
        case .none: "circle"
        case .some: "minus.circle.fill"
        case .all: "checkmark.circle.fill"
        }
    }
}
