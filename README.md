<p align="center">
  <img src="docs/assets/ferah-icon-256.png" width="112" alt="Ferah simgesi">
</p>

<h1 align="center">Ferah</h1>

<p align="center">
  <b>Mac'in nefes alsın.</b><br>
  Önbellekleri, unutulmuş <code>node_modules</code> klasörlerini ve büyük dosyaları bulan;<br>
  çalışan geliştirme sunucularını ve gönderilmemiş git değişikliklerini gösteren menü çubuğu uygulaması.
</p>

<p align="center">
  <a href="https://github.com/OzdmrYsn/ferah/releases/latest/download/Ferah.dmg"><b>Ferah.dmg'yi indir</b></a> ·
  <a href="https://ozdmrysn.github.io/ferah/">Web sitesi</a> ·
  <a href="#kurulum">Kurulum</a> ·
  <a href="CHANGELOG.md">Sürüm notları</a> ·
  <a href="#english">English</a>
</p>

<p align="center">
  <img alt="macOS 14 ve sonrası" src="https://img.shields.io/badge/macOS-14%2B-0b8c8c">
  <img alt="Apple Silicon ve Intel" src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-0b8c8c">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-0b8c8c">
  <a href="LICENSE"><img alt="MIT lisansı" src="https://img.shields.io/badge/lisans-MIT-0b8c8c"></a>
</p>

<p align="center">
  <img src="docs/assets/screens/overview.png" width="820" alt="Ferah'ın özet ekranı: disk doluluk halkası, güvenle açılabilecek alan ve kategorilere göre dağılım">
</p>

## Ne yapar?

Geliştirici ve içerik üreticisi Mac'leri hızla dolar: npm önbelleği, Xcode'un ara dosyaları, Premiere'in medya önbelleği, aylardır dokunulmamış projelerin `node_modules` klasörleri, İndirilenler'de unutulmuş `.dmg`'ler… Genel temizlik uygulamaları bunların çoğunu tanımaz. Ferah tanır, ne olduklarını Türkçe açıklar ve kararı sana bırakır.

| | |
|---|---|
| **Temizlik** | 40'tan fazla bilinen konum: npm, Yarn, pnpm, Bun, pip, uv, Homebrew, Xcode (DerivedData, cihaz destek dosyaları, arşivler), Simülatör, Electron, Playwright/Puppeteer/Selenium tarayıcıları, Prisma, VS Code, Adobe medya önbelleği ve ses dalga dosyaları, After Effects disk önbelleği, DaVinci Resolve CacheClip, CapCut, Spotify şarkı önbelleği, uygulama önbellekleri, günlükler, iPhone güncelleme dosyaları ve yedekleri. |
| **Yapay zekâ modelleri** | LM Studio modelleri tek tek, Ollama modelleri adlarıyla, Ollama ara belleği ve Hugging Face. Hepsi “Göz at” etiketli: hangisini kaldıracağına sen karar verirsin. |
| **Projeler** | Kod klasöründeki her proje için git dalı, kaydedilmemiş değişiklikler, gönderilmemiş commit'ler, geride kalan commit'ler, son çalışma zamanı ve yeniden oluşturulabilir klasörlerin boyutu. VS Code, Terminal, Finder ve GitHub'a tek tık. |
| **Çalışan sunucular** | Dinlemedeki portlar projelerle eşleşir: `:3000 portfolyo-sitesi · next`. Tarayıcıda aç ya da durdur. Ağa açık sunucular işaretlenir; yapay zekâ ajanları ve sistem servisleri asla durdurulmaz. |
| **Disk haritası** | Ev klasöründen başlayıp en büyük klasörlere inerek yerin nereye gittiğini gör. Gizli klasörler dahil; macOS korumalı klasörler (Mail, diğer uygulamaların verileri) okunmaz. Terminalden: `Ferah --map ~/Movies`. |
| **Ne büyüdü?** | Diskin, ev klasörünün ve tanınan önbelleklerin boyutunu her gün kaydeder; son 7 ya da 30 günde en çok büyüyenleri ve bu hızla diskin kaç günde dolacağını gösterir. Kayıt yalnızca Mac'inde tutulur, 35 günden eskisi silinir. |
| **Büyük dosyalar** | Spotlight ile ev klasöründeki büyük videoları, PSD'leri, arşivleri ve disk görüntülerini saniyeler içinde listeler. Hızlı Bakış, Finder'da göster, Çöp Kutusu'na taşı. |
| **Menü çubuğu** | Boş alan (ya da doluluk yüzdesi) her zaman görünür. Tıklayınca güvenle açılabilecek alan ve çalışan sunucular. Disk dolmak üzereyken bildirim gönderir. |

<table>
  <tr>
    <td width="50%"><img src="docs/assets/screens/cleanup.png" alt="Temizlik ekranı"><br><sub>Temizlik: her satır ne olduğunu ve nasıl geri geleceğini söyler</sub></td>
    <td width="50%"><img src="docs/assets/screens/projects.png" alt="Projeler ekranı"><br><sub>Projeler: git durumu, çalışan sunucu ve yeniden oluşturulabilir klasörler</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/assets/screens/ports.png" alt="Çalışan sunucular ekranı"><br><sub>Çalışan sunucular: hangi port hangi projeye ait</sub></td>
    <td width="50%" align="center"><img src="docs/assets/screens/menubar.png" width="300" alt="Menü çubuğu penceresi"><br><sub>Menü çubuğu</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/assets/screens/folders.png" alt="Disk haritası"><br><sub>Disk haritası: hangi klasör ne kadar yer kaplıyor</sub></td>
    <td width="50%"><img src="docs/assets/screens/large-files.png" alt="Büyük dosyalar"><br><sub>Büyük dosyalar: Spotlight ile saniyeler içinde</sub></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/assets/screens/growth.png" width="620" alt="Ne büyüdü kartı"><br><sub>Ne büyüdü?: son 7 günde neyin büyüdüğü ve diskin ne zaman dolacağı</sub></td>
  </tr>
</table>

> Ekran görüntüleri örnek verilerle üretildi (`Ferah --snapshot klasör --demo`).

## Güvenlik

- **Hiçbir şey kalıcı silinmez.** Seçtiklerin Çöp Kutusu'na gider. Vazgeçersen **Geri al** düğmesi her şeyi eski yerine koyar; Finder'dan da geri alabilirsin.
- **Güvenli / Göz at.** “Güvenli” etiketliler kendiliğinden yeniden oluşur ve varsayılan olarak seçili gelir. İndirilenler, modeller ve yedekler “Göz at” etiketlidir; sen seçersin.
- **Korunan konumlar.** Ev klasörü dışı, Belgeler, Masaüstü, Library'nin kendisi, anahtar zinciri, `.ssh` gibi yollar kodda kilitlidir (`Trash.isAllowed`) ve testlerle denetlenir.
- **Açık uygulama uyarısı.** Önbelleğini kullanan uygulama açıksa (ör. Premiere, Xcode) uyarır ve o satırı otomatik seçmez.
- **Ağ yok.** Ferah hiçbir ağ isteği yapmaz.

## Kurulum

1. [Ferah.dmg](https://github.com/OzdmrYsn/ferah/releases/latest/download/Ferah.dmg)'yi indir, aç ve Ferah'ı **Uygulamalar** klasörüne sürükle.
2. Ferah, Apple'ın geliştirici imzası ve onayı (notarization) olmadan dağıtılıyor. macOS ilk açılışta uyarırsa Ferah'a **sağ tıkla → Aç**, ya da **Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç**.
3. İlk taramada macOS, İndirilenler ve Belgeler klasörlerine erişim izni sorar. İzin verirsen o klasörlerdeki eski dosyaları ve projeleri de bulur.

### Kaynaktan derleme

Xcode 16 ya da sonrası (Swift 6) gerekir.

```bash
git clone https://github.com/OzdmrYsn/ferah.git
cd ferah
./scripts/build-app.sh --install   # ~/Applications/Ferah.app
./scripts/build-app.sh --dmg       # build/Ferah.dmg
swift test                         # 58 test
```

### Komut satırı

```bash
/Applications/Ferah.app/Contents/MacOS/Ferah --report
```

Arayüz açmadan disk durumunu, temizlenebilir alanı, projeleri ve çalışan sunucuları yazar.

```bash
/Applications/Ferah.app/Contents/MacOS/Ferah --map ~/Library
```

Bir klasörün içindekileri boyuta göre sıralar.

## Proje yapısı

```
Sources/FerahCore/     Tarama motoru (arayüzden bağımsız, test edilir)
  CleanupCatalog.swift   Tanınan konumlar ve açıklamaları
  CleanupScanner.swift   Önbellek, İndirilenler ve proje taraması
  Projects.swift         Proje türü, git durumu, node_modules/.venv tespiti
  Ports.swift            lsof ile dinlemedeki portlar
  LargeFiles.swift       Spotlight ile büyük dosyalar
  FolderMap.swift        Disk haritası: klasör boyutları
  Trash.swift            Çöp Kutusu'na taşıma ve korunan konumlar
Sources/Ferah/         SwiftUI uygulaması, menü çubuğu, tanıtım ekranı
Tests/FerahTests/      Swift Testing ile birim testleri
scripts/               Simge, .app paketi ve DMG üretimi
docs/                  Web sitesi (GitHub Pages)
```

---

## English

**Ferah** (Turkish for “airy, spacious”) is a free, open-source macOS menu bar app that finds what is filling your disk: developer caches (npm, pip, Homebrew, Xcode, Playwright…), creative-app caches (Premiere, After Effects, DaVinci Resolve), local AI models (LM Studio, Ollama, Hugging Face), `node_modules` and `.venv` folders of projects you haven't touched in a month, and large forgotten files. It also shows the git status of all your projects and which dev servers are listening on which ports, and keeps a local 35-day size history so it can tell you what grew this week and when your disk will be full at this rate.

Nothing is deleted permanently: everything goes to the Trash. Ferah makes no network requests. The interface is in Turkish. Requires macOS 14 or later; universal binary.

## Lisans

[MIT](LICENSE)
