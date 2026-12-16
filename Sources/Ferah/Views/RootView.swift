import FerahCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 260)
        } detail: {
            Group {
                switch model.section {
                case .overview: OverviewView()
                case .cleanup: CleanupView()
                case .largeFiles: LargeFilesView()
                case .folders: FoldersView()
                case .projects: ProjectsView()
                case .ports: PortsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(isPresented: $model.showOnboarding) {
            OnboardingView()
                .environment(model)
                .interactiveDismissDisabled()
        }
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List(selection: Binding(get: { model.section }, set: { if let s = $0 { model.section = s } })) {
            ForEach(Section.allCases) { section in
                Label {
                    HStack {
                        Text(section.title)
                        Spacer()
                        badge(for: section)
                    }
                } icon: {
                    Image(systemName: section.symbol)
                }
                .tag(section)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            SidebarDisk()
                .padding(12)
        }
    }

    @ViewBuilder
    private func badge(for section: Section) -> some View {
        switch section {
        case .cleanup where model.totalReclaimable > 0:
            Text(Format.bytes(model.totalReclaimable))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        case .projects where !model.projectsNeedingAttention.isEmpty:
            Text("\(model.projectsNeedingAttention.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        case .ports where !model.devServers.isEmpty:
            Text("\(model.devServers.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        default:
            EmptyView()
        }
    }
}

/// Kenar çubuğunun altındaki küçük disk göstergesi.
struct SidebarDisk: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let disk = model.disk {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "internaldrive")
                        .foregroundStyle(.secondary)
                    Text(disk.name)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Spacer()
                }
                ProgressView(value: disk.usedFraction)
                    .tint(Theme.color(for: disk.level))
                Text("\(Format.bytes(disk.available)) boş · \(Format.bytes(disk.total))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}
