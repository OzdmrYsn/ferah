import FerahCore
import SwiftUI

struct ProjectsView: View {
    @Environment(AppModel.self) private var model
    @State private var filter: Filter = .all
    @State private var search = ""
    @State private var pendingTrash: Project?

    enum Filter: String, CaseIterable, Identifiable {
        case all, attention, sleeping
        var id: String { rawValue }
        var title: String {
            switch self {
            case .all: "Tümü"
            case .attention: "Bekleyen değişiklik"
            case .sleeping: "Uykuda"
            }
        }
    }

    private var visible: [Project] {
        model.projects.filter { project in
            switch filter {
            case .all: true
            case .attention: model.projectsNeedingAttention.contains(project)
            case .sleeping: project.isInactive(days: model.settings.inactiveDays)
            }
        }
        .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Group {
            if model.projectRoots.isEmpty {
                ContentUnavailableView {
                    Label("Proje klasörü yok", systemImage: "folder.badge.questionmark")
                } description: {
                    Text("Ayarlar'dan kodlarını tuttuğun klasörü ekle (ör. ~/Documents/GitHub).")
                } actions: {
                    SettingsLink { Text("Ayarları aç") }
                }
            } else if model.isLoadingProjects && model.projects.isEmpty {
                ProgressView("Projeler okunuyor…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if visible.isEmpty {
                ContentUnavailableView(filter == .attention ? "Bekleyen değişiklik yok" : "Proje bulunamadı",
                                       systemImage: filter == .attention ? "checkmark.seal" : "folder",
                                       description: Text(filter == .attention ? "Bütün projelerin kaydedilmiş ve GitHub'a gönderilmiş." : "Arama ya da filtreyle eşleşen proje yok."))
            } else {
                List(visible) { project in
                    ProjectRow(project: project, onTrashArtifacts: { pendingTrash = project })
                        .listRowSeparator(.visible)
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Projeler")
        .navigationSubtitle(subtitle)
        .searchable(text: $search, placement: .toolbar, prompt: "Proje adı")
        .toolbar {
            ToolbarItemGroup {
                Picker("Filtre", selection: $filter) {
                    ForEach(Filter.allCases) { f in Text(f.title).tag(f) }
                }
                .pickerStyle(.segmented)

                Button {
                    model.loadProjects()
                } label: {
                    Label("Yenile", systemImage: "arrow.clockwise")
                }
                .disabled(model.isLoadingProjects)
            }
        }
        .confirmationDialog(
            "Yeniden oluşturulabilir klasörler Çöp Kutusu'na taşınsın mı?",
            isPresented: Binding(get: { pendingTrash != nil }, set: { if !$0 { pendingTrash = nil } }),
            presenting: pendingTrash
        ) { project in
            Button("\(Format.bytes(project.artifactBytes)) Çöp Kutusu'na taşı") {
                var sizes: [URL: Int64] = [:]
                for a in project.artifacts { sizes[a.url] = a.bytes }
                model.trash(project.artifacts.map(\.url), sizes: sizes)
            }
        } message: { project in
            Text(project.artifacts.map { $0.url.lastPathComponent }.joined(separator: ", ") + " taşınacak. Projeye döndüğünde " + (project.artifacts.first?.restoreHint ?? "npm install") + " ile geri gelir.")
        }
    }

    private var subtitle: String {
        let total = model.projects.reduce(0) { $0 + $1.artifactBytes }
        return "\(model.projects.count) proje · \(Format.bytes(total)) yeniden oluşturulabilir"
    }
}

private struct ProjectRow: View {
    @Environment(AppModel.self) private var model
    var project: Project
    var onTrashArtifacts: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: project.kind.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(project.name)
                        .font(.body.weight(.semibold))
                    Text(project.kind.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let server = model.ports.first(where: { $0.projectName == project.name && $0.looksLikeDevServer }) {
                        Pill(text: ":\(server.port) çalışıyor", color: Theme.accent, symbol: "dot.radiowaves.left.and.right")
                    }
                }
                if let description = project.description {
                    Text(description)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: 6) {
                    if let git = project.git {
                        Pill(text: git.branch.isEmpty ? "git" : git.branch, symbol: "arrow.triangle.branch")
                        if git.changes + git.untracked > 0 {
                            Pill(text: "\(git.changes + git.untracked) değişiklik", color: .orange, symbol: "pencil")
                        }
                        if git.ahead > 0 {
                            Pill(text: "\(git.ahead) gönderilmedi", color: .blue, symbol: "arrow.up")
                        }
                        if git.behind > 0 {
                            Pill(text: "\(git.behind) geride", color: .purple, symbol: "arrow.down")
                        }
                        if !git.hasUpstream && git.remoteURL == nil {
                            Pill(text: "uzak depo yok", color: .secondary, symbol: "icloud.slash")
                        }
                        if git.isClean && (git.hasUpstream || git.remoteURL != nil) {
                            Pill(text: "temiz", color: Theme.accent, symbol: "checkmark")
                        }
                    } else {
                        Pill(text: "git yok", symbol: "questionmark.folder")
                    }
                    Text(Format.relative(project.lastActivity))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 4)
                }
            }

            Spacer(minLength: 10)

            VStack(alignment: .trailing, spacing: 6) {
                if project.artifactBytes > 0 {
                    Button(action: onTrashArtifacts) {
                        HStack(spacing: 4) {
                            Image(systemName: "shippingbox")
                            Text(Format.bytes(project.artifactBytes))
                                .monospacedDigit()
                        }
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Yeniden oluşturulabilir klasörler: " + project.artifacts.map { $0.url.lastPathComponent }.joined(separator: ", ") + ". Tıkla, Çöp Kutusu'na taşı.")
                }
                HStack(spacing: 2) {
                    if Actions.hasVSCode {
                        iconButton("chevron.left.forwardslash.chevron.right", help: "VS Code'da aç") { Actions.openInVSCode(project.url) }
                    }
                    iconButton("terminal", help: "Terminal'de aç") { Actions.openInTerminal(project.url) }
                    iconButton("folder", help: "Finder'da göster") { Actions.open(project.url) }
                    if let remote = project.git?.remoteURL {
                        iconButton("arrow.up.right.square", help: "GitHub'da aç") { Actions.open(remote) }
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .contextMenu {
            Button("Finder'da göster") { Actions.reveal(project.url) }
            Button("Terminal'de aç") { Actions.openInTerminal(project.url) }
            if Actions.hasVSCode { Button("VS Code'da aç") { Actions.openInVSCode(project.url) } }
            if let remote = project.git?.remoteURL { Button("GitHub'da aç") { Actions.open(remote) } }
            Divider()
            Button("Yolu kopyala") { Actions.copy(project.url.path) }
            if let dev = project.devCommand {
                Button("“cd … && \(dev)” komutunu kopyala") {
                    Actions.copy("cd \"\(project.url.path)\" && \(dev)")
                }
            }
            if project.artifactBytes > 0 {
                Divider()
                Button("Yeniden oluşturulabilir klasörleri Çöp Kutusu'na taşı…", action: onTrashArtifacts)
            }
        }
    }

    private var color: Color {
        switch project.kind {
        case .node: Color(red: 0.36, green: 0.66, blue: 0.27)
        case .python, .django: Color(red: 0.22, green: 0.46, blue: 0.78)
        case .swift: .orange
        case .web: Color(red: 0.89, green: 0.33, blue: 0.20)
        case .rust: .brown
        case .go: .cyan
        case .other: .secondary
        }
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 26, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(help)
        .accessibilityLabel(help)
    }
}
