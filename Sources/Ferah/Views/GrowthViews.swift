import FerahCore
import SwiftUI

/// "Ne büyüdü?" metinleri ve simgeleri.
enum Growth {
    static func headline(_ change: Int64, days: Int) -> String {
        if abs(change) < SizeHistory.minimumGrowth { return "Son \(days) günde disk neredeyse hiç değişmedi" }
        return change > 0
            ? "Son \(days) günde disk \(Format.bytes(change)) doldu"
            : "Son \(days) günde \(Format.bytes(-change)) yer açıldı"
    }

    static func name(_ change: SizeChange) -> String {
        switch change.kind {
        case .folder: "~/" + change.title
        case .cache: change.title
        }
    }

    static func symbol(_ kind: TrackedKind) -> String {
        switch kind {
        case .folder: "folder"
        case .cache(let category): category.symbol
        }
    }
}

/// Özet ekranındaki "Ne büyüdü?" kartı.
struct GrowthCard: View {
    @Environment(AppModel.self) private var model
    @AppStorage("growthDays") private var days = 7

    var body: some View {
        let now = Date()
        let change = model.history.diskChange(days: days, now: now)
        let growth = model.history.topGrowth(days: days, limit: 5, now: now)
        let forecast = model.disk.flatMap { model.history.daysUntilFull(available: $0.available, now: now) }
        let recordedDays = model.history.disk.first.map { Int(now.timeIntervalSince($0.date) / 86_400) }

        Card(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Ne büyüdü?")
                        .font(.headline)
                    Spacer()
                    Picker("Dönem", selection: $days) {
                        Text("7 gün").tag(7)
                        Text("30 gün").tag(30)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 150)
                }

                if let change {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Growth.headline(change, days: days))
                            .font(.title3.weight(.semibold))
                        if let forecast, forecast <= 90 {
                            Label("Bu hızla yaklaşık \(forecast) günde dolacak.", systemImage: "hourglass")
                                .foregroundStyle(forecast <= 14 ? Color.orange : Color.secondary)
                        }
                        if let recordedDays, recordedDays < days {
                            Text("Ferah \(max(1, recordedDays)) gündür kayıt tutuyor; karşılaştırma o günden bu yana.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if growth.isEmpty {
                        Text("Son \(days) günde 100 MB'tan fazla büyüyen bir şey yok.")
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 2) {
                            ForEach(growth) { GrowthRow(change: $0) }
                        }
                    }
                } else {
                    Text("Ferah diskin ve klasörlerin boyutunu her gün kaydediyor. Yarın burada neyin büyüdüğünü göreceksin.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Label("Kayıt yalnızca bu Mac'te tutulur.", systemImage: "lock")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

private struct GrowthRow: View {
    @Environment(AppModel.self) private var model
    var change: SizeChange

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Image(systemName: Growth.symbol(change.kind))
                    .frame(width: 18)
                    .foregroundStyle(color)
                Text(Growth.name(change))
                    .lineLimit(1)
                Spacer()
                Text("\(Format.bytes(change.from)) → \(Format.bytes(change.to))" + (change.explained > 0 ? " · önbellekler hariç" : ""))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text("+" + Format.bytes(change.delta))
                    .font(.callout.weight(.semibold).monospacedDigit())
                    .frame(minWidth: 64, alignment: .trailing)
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
        .help(help)
    }

    private var help: String {
        guard change.kind == .folder else { return "Temizlik'te göster" }
        guard change.explained > 0 else { return "Disk haritasında aç" }
        return "İçindeki önbelleklerin \(Format.bytes(change.explained)) büyümesi ayrıca listelendi, burada düşüldü. Disk haritasında aç"
    }

    private var color: Color {
        switch change.kind {
        case .folder: .secondary
        case .cache(let category): Theme.color(for: category)
        }
    }

    private func open() {
        switch change.kind {
        case .folder:
            let home = FileManager.default.homeDirectoryForCurrentUser
            if let path = change.path {
                let url = URL(fileURLWithPath: path, isDirectory: true)
                let inHome = url.deletingLastPathComponent().standardizedFileURL.path == home.standardizedFileURL.path
                model.mapPath = inHome ? [home, url] : [home]
            }
            model.section = .folders
            model.loadMap()
        case .cache(let category):
            model.cleanupFilter = category
            model.section = .cleanup
        }
    }
}

/// Menü çubuğu penceresindeki tek satırlık özet.
struct GrowthLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let now = Date()
        if let change = model.history.diskChange(days: 7, now: now), abs(change) >= SizeHistory.minimumGrowth {
            let top = model.history.topGrowth(days: 7, limit: 1, now: now).first
            HStack(spacing: 6) {
                Image(systemName: change > 0 ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis")
                Text(change > 0
                     ? "Bu hafta +\(Format.bytes(change))" + (top.map { " · en çok: \(Growth.name($0))" } ?? "")
                     : "Bu hafta \(Format.bytes(-change)) yer açıldı")
                    .lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
