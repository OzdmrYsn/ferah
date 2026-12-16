import FerahCore
import SwiftUI

/// İlk açılışta gösterilen tanıtım ekranı.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var appeared = false

    private let features: [(String, String, String, Color)] = [
        ("sparkles", "Güvenle yer aç", "npm, Xcode, Adobe önbelleklerini ve yerel yapay zekâ modellerini bulur; neyin kendiliğinden geri geleceğini söyler.", Theme.accent),
        ("shippingbox", "Unutulmuş proje klasörleri", "Aylardır dokunmadığın projelerin node_modules ve .venv klasörlerini tek tıkla Çöp Kutusu'na taşır.", Theme.color(for: .projects)),
        ("chart.bar.doc.horizontal", "Disk haritası ve büyük dosyalar", "Hangi klasörün ne kadar yer kapladığını gösterir; dev videoları ve PSD'leri saniyeler içinde bulur.", Theme.color(for: .downloads)),
        ("antenna.radiowaves.left.and.right", "Projeler ve sunucular", "Gönderilmemiş git değişikliklerini ve arka planda unutulan geliştirme sunucularını menü çubuğunda gösterir.", Theme.color(for: .apps)),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [Theme.mint.opacity(0.35), Theme.teal.opacity(0.10), .clear], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 14) {
                    FerahLogo(size: 92)
                        .scaleEffect(appeared ? 1 : 0.7)
                        .opacity(appeared ? 1 : 0)
                        .shadow(color: Theme.teal.opacity(0.35), radius: 18, y: 8)
                    Text("Ferah'a hoş geldin")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("Mac'in nefes alsın. Ferah diskini tarar, neyin güvenle silinebileceğini açıklar ve kararı sana bırakır.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 480)
                }
                .padding(.top, 34)
                .padding(.bottom, 20)
            }
            .frame(height: 250)

            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: feature.0)
                            .font(.title3)
                            .foregroundStyle(feature.3)
                            .frame(width: 38, height: 38)
                            .background(feature.3.opacity(0.13), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(feature.1)
                                .font(.headline)
                            Text(feature.2)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 10)
                    .animation(.smooth(duration: 0.5).delay(0.15 + Double(index) * 0.08), value: appeared)
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 8)

            Spacer(minLength: 16)

            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(Theme.accent)
                Text("İnternete bağlanmaz. Hiçbir şeyi kalıcı silmez: her şey Çöp Kutusu'na gider, tek tıkla geri alınır.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 14)

            Button {
                model.finishOnboarding()
            } label: {
                Text("Diskimi tara")
                    .font(.headline)
                    .frame(width: 220)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .padding(.bottom, 28)
        }
        .frame(width: 600, height: 640)
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.35)) { appeared = true }
        }
    }
}
