import FerahCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            GeneralSettings()
                .tabItem { Label("Genel", systemImage: "gearshape") }
            FolderSettings()
                .tabItem { Label("Proje klasörleri", systemImage: "folder") }
            AboutSettings()
                .tabItem { Label("Hakkında", systemImage: "info.circle") }
        }
        .frame(width: 520, height: 440)
    }
}

private struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @State private var launchAtLogin = false
    @State private var confirmClear = false

    var body: some View {
        Form {
            Toggle("Oturum açıldığında Ferah'ı başlat", isOn: Binding(
                get: { launchAtLogin },
                set: { launchAtLogin = $0; model.settings.launchAtLogin = $0 }
            ))
            .onAppear { launchAtLogin = model.settings.launchAtLogin }

            Toggle(isOn: Binding(
                get: { model.settings.lowSpaceAlerts },
                set: {
                    model.settings.lowSpaceAlerts = $0
                    if $0 { LowSpaceNotifier.shared.requestPermission() }
                }
            )) {
                Text("Disk dolmak üzereyken bildir")
                Text("15 GB'tan az ya da %5'ten az boş alan kaldığında, en fazla 12 saatte bir.")
            }

            Picker("Menü çubuğunda göster", selection: Binding(
                get: { model.settings.menuBarStyle },
                set: { model.settings.menuBarStyle = $0 }
            )) {
                ForEach(MenuBarStyle.allCases) { Text($0.title).tag($0) }
            }

            Stepper(value: Binding(get: { model.settings.inactiveDays }, set: { model.settings.inactiveDays = $0 }), in: 7...365, step: 7) {
                LabeledContent("Proje “uykuda” sayılsın", value: "\(model.settings.inactiveDays) gün sonra")
            }

            Stepper(value: Binding(get: { model.settings.oldDownloadDays }, set: { model.settings.oldDownloadDays = $0 }), in: 30...720, step: 30) {
                LabeledContent("İndirilenler “eski” sayılsın", value: "\(model.settings.oldDownloadDays / 30) ay sonra")
            }

            Text("Değişiklikler bir sonraki taramada geçerli olur.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Boyut geçmişi")
                    Text("“Ne büyüdü?” için 35 gün saklanır, yalnızca bu Mac'te.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Geçmişi sil…") { confirmClear = true }
            }
            .confirmationDialog("Boyut geçmişi silinsin mi?", isPresented: $confirmClear) {
                Button("Geçmişi Sil", role: .destructive) { model.clearHistory() }
            } message: {
                Text("“Ne büyüdü?” kartı sıfırdan başlar.")
            }
        }
        .formStyle(.grouped)
    }
}

private struct FolderSettings: View {
    @Environment(AppModel.self) private var model
    @State private var selection: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ferah bu klasörlerin her alt klasörünü bir proje sayar; git durumunu, çalışan sunucularını ve node_modules gibi yeniden oluşturulabilir klasörlerini gösterir.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            List(model.settings.projectRoots, id: \.self, selection: $selection) { url in
                HStack {
                    Image(nsImage: Actions.icon(for: url))
                        .resizable()
                        .frame(width: 18, height: 18)
                    Text(Format.shortPath(url))
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))

            HStack {
                Button {
                    addFolder()
                } label: {
                    Image(systemName: "plus")
                }
                .help("Proje klasörü ekle")
                .accessibilityLabel("Proje klasörü ekle")
                Button {
                    if let selection {
                        model.settings.projectRoots.removeAll { $0 == selection }
                        self.selection = nil
                        model.loadProjects()
                    }
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(selection == nil)
                .help("Seçili klasörü kaldır")
                .accessibilityLabel("Seçili klasörü kaldır")
                Spacer()
                Button("Varsayılanlara dön") {
                    UserDefaults.standard.removeObject(forKey: "projectRoots")
                    model.settings = Preferences()
                    model.loadProjects()
                }
            }
        }
        .padding(20)
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Ekle"
        panel.message = "Projelerini tuttuğun klasörü seç"
        if panel.runModal() == .OK {
            var roots = model.settings.projectRoots
            for url in panel.urls where !roots.contains(url) { roots.append(url) }
            model.settings.projectRoots = roots
            model.loadProjects()
        }
    }
}

private struct AboutSettings: View {
    var body: some View {
        VStack(spacing: 12) {
            FerahLogo(size: 84)
            Text("Ferah")
                .font(.title.weight(.semibold))
            Text("Sürüm \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "geliştirme")")
                .foregroundStyle(.secondary)
            Text("Mac'in nefes alsın. Önbellekleri, unutulmuş proje klasörlerini ve büyük dosyaları bulur; çalışan geliştirme sunucularını gösterir.")
                .multilineTextAlignment(.center)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 380)
            HStack {
                Link("Web sitesi", destination: URL(string: "https://ozdmrysn.github.io/ferah/")!)
                Text("·").foregroundStyle(.tertiary)
                Link("GitHub", destination: URL(string: "https://github.com/OzdmrYsn/ferah")!)
                Text("·").foregroundStyle(.tertiary)
                Link("Yeni sürümler", destination: URL(string: "https://github.com/OzdmrYsn/ferah/releases")!)
            }
            .font(.callout)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
