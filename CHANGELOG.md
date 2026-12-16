# Sürüm notları

Ferah'taki önemli değişiklikler. İndirmeler: [Sürümler](https://github.com/OzdmrYsn/ferah/releases).

## 1.4.0 · 16 Aralık 2026

- **Ne büyüdü?** Ferah diskin, ev klasörünün üst düzeyindeki klasörlerin ve tanıdığı önbelleklerin boyutunu her gün kaydeder. Özet ekranındaki yeni kart son 7 ya da 30 günde diskin ne kadar dolduğunu, en çok büyüyen 5 konumu ve bu hızla diskin kaç günde dolacağını gösterir; satıra tıklayınca o klasör disk haritasında ya da o önbellek Temizlik'te açılır.
- Menü çubuğu penceresinde haftalık özet: "Bu hafta +16 GB · en çok: ~/Movies".
- Düşük alan bildirimi, disk 30 günden kısa sürede dolacaksa tahmini de söyler.
- Kayıt yalnızca bu Mac'te (`~/Library/Application Support/Ferah/history.json`) tutulur, 35 günden eskisi silinir; Ayarlar'dan tek tıkla silinebilir. Önbellekler ve ev klasörü, elle tarama yapılmasa da günde bir kez arka planda ölçülür; yanıt vermeyen ya da yarım okunan klasörler (ör. takılan iCloud Drive) kaydedilmez, ertesi gün sahte bir büyüme görünmesin.
- Son kayıttan sonra kurulan bir şey (ör. 20 GB'lık yeni bir model) de büyüme olarak listelenir. Bir klasörün içindeki önbellek ayrıca listelendiyse büyümesi iki kez sayılmaz: klasör satırı "önbellekler hariç" artışı gösterir.
- Proje taraması paket kontrolü için dosyaların genişletilmiş özniteliklerini okumaz (yalnızca uzantıya bakar); iCloud Drive yanıt vermediğinde tarama tek bir klasörü beklemez.

## 1.3.2 · 16 Aralık 2026

- **iCloud Drive yanıt vermediğinde donma düzeltildi:** dosya simgeleri artık arka planda yüklenir. Disk haritası, Belgeler gibi takılan bir klasör yüzünden boş kalmaz; diğer klasörler ölçülmeye devam eder.
- Disk haritasında 25 saniyedir ölçülemeyen klasörler "yanıt vermiyor" olarak işaretlenir ve nedeni açıklanır (iCloud'daki dosyalar indirilmeyi ya da eşitlenmeyi bekliyor olabilir).

## 1.3.1 · 16 Aralık 2026

- Menü çubuğundaki "Çöp Kutusu'nda bekliyor" satırında "Geri al" düğmesi.
- Tarama menüsünde "Son temizliği geri al" (⌥⌘Z) ve "Çöp Kutusu'nu aç".
- Disk haritasında boş öğeler (0 bayt) sade gösterilir.
- İndirilenler'deki "uzun süredir açılmamış" klasörler artık içlerindeki en yeni değişikliğe göre değerlendirilir; içinde çalıştığın bir klasör listeye girmez.

## 1.3.0 · 16 Aralık 2026

**Güvenlik**
- Mail, Mesajlar, diğer uygulamaların verileri, iCloud ve Google Drive klasörleri (CloudStorage), Tercihler ve Fotoğraflar arşivi hiçbir koşulda Çöp Kutusu'na taşınamaz.
- `package.json` olmayan `node_modules` ve bağımlılık listesi olmayan `.venv` önerilmez (yeniden kurulamazlar).
- `build/` ve `out/` yalnızca git onları yok sayıyorsa derleme çıktısı sayılır.
- Kategori filtresi açıkken yalnızca görünen seçimler taşınır.

**Geri alma**
- Art arda yapılan temizlikler tek "Geri al" altında birleşir.
- Çöp Kutusu boşaltılıp aynı adla başka bir şey atılmışsa ona dokunulmaz.
- Kısmen geri alınırsa bunu söyler.

**Disk haritası**
- Bütün öğeler anında "ölçülüyor" olarak görünür; arayüz büyük klasörlerde akıcı kalır.

**Düzeltmeler**
- Büyük/küçük harf duyarsız disklerde projeler iki kez sayılıyordu.
- Tarama sürerken taşınan öğeler sonuçlarla birlikte geri gelmez.

## 1.2.0 · 16 Aralık 2026

- **Disk haritası:** ev klasöründen başlayıp en büyük klasörlere inerek yerin nereye gittiğini gör. Klasörler paralel ölçülür; gizli klasörler dahil; macOS korumalı klasörler okunmaz.
- Terminalden: `Ferah --map ~/Movies`.

## 1.1.0 · 16 Aralık 2026

- **Geri al:** temizlikten sonra tek tıkla her şeyi eski yerine döndür.
- **Yapay zekâ modelleri** kategorisi: LM Studio, Ollama ve Hugging Face.
- Spotify şarkı önbelleği.
- Disk dolmak üzereyken bildirim.
- Ferah ile bugüne kadar temizlenen toplam boyut.

## 1.0.0 · 16 Aralık 2026

İlk sürüm: temizlik (50'yi aşkın bilinen konum), projeler ve git durumu, çalışan geliştirme sunucuları, büyük dosyalar, menü çubuğu, `Ferah --report`.
