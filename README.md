# Kur'an Meali - Ayet Bazlı Not Uygulaması

Kişisel Kur'an-ı Kerim meali okuma ve not tutma uygulaması. R Shiny ile yazılmıştır.

## Ne yapar?

- Kur'an'daki ayetleri, klasik **rükû taksimatına** göre gruplar (556 grup, tüm 6236 ayeti kapsar). Konu bütünlüğü olan ardışık ayetler böylece aynı ekranda birlikte gösterilir.
- Ekran ikiye ayrılmıştır: **solda mealler (%65), sağda not alanı (%35)**. İki taraf birbirinden bağımsız kaydırılır; uzun ayet gruplarında bile not alanı hep göz önündedir.
- `mealler` klasöründeki tüm Tenzil formatlı meal dosyalarını otomatik algılar. Her meal, ayet ayet kutucuklara bölünmeden **akıcı bir paragraf** halinde gösterilir; ayetler **damalı** (bir açık, bir koyu ton) hafifçe vurgulanır ve her ayetin başında **daire içinde ayet numarası** bulunur.
- **Arapça metin**: Ayetlerin Osmanî (Uthmani) hatlı Arapça aslı, mealler gibi bir kaynak olarak açılıp kapatılabilir ve sıralanabilir. Sağdan sola dizilir, ayet numarası geleneğe uygun olarak ayetin sonunda durur.
- **Kullanıcı profilleri**: Üst bardaki **👤** düğmesinden profil eklenir, adı değiştirilir, silinir ve profiller arasında geçilir. Her profilin notları, kaldığı yer, teması, yazı boyutu ve kaynak seçimi/sırası tamamen ayrı tutulur. İsteğe bağlı **parola koruması** vardır.
- **Sıra numaraları**: Seçim panelindeki liste **her zaman sabit sırada** durur; değişen tek şey satırlardaki **sıra numarasıdır**. Bir kaynağın numarasını **− / +** ile değiştirirsiniz, komşusuyla takas olur. Aynı numara metin bloğunun başlığında da görünür, böylece çok meal açıkken hangisinin nerede olduğu karışmaz. Kapalı kaynaklar numara almaz (**–**). Sıra profile özel hatırlanır.
- **Katlanabilir bloklar**: Bir mealin başlığına tıklayınca o blok kapanır/açılır. Kapattığınız kaynaklar siz ayetler arasında gezinirken de kapalı kalır ve tercih hatırlanır.
- **Okuma modu**: Üst bardaki **⇥ Notu gizle** düğmesi not panelini kapatır; sol taraf tam genişliğe yayılır ama satır uzunluğu okumayı yormayacak şekilde sınırlı tutulur.
- **⇄ Rastgele**: Üst bardaki bu düğme (veya klavyeden **R**) sizi Kur'an'ın rastgele bir yerine götürür. Rükû görünümündeyken 556 rükûdan birine, ayet görünümündeyken 6236 ayetten birine. Aynı yeri üst üste getirmemek için bir kez daha çeker.
- **Sûre künyesi**: Sûre adının hemen altında **Mekkî / Medenî** rozeti, **nüzul sırası**, sûrenin **âyet ve rükû sayısı** ve adının anlamı yer alır. Rozetin üzerine gelince, bu ayrımın nazil olduğu *yere* değil hicretten önce/sonra oluşuna göre yapıldığını hatırlatan bir açıklama çıkar.
- **İki görünüm**: Üst bardaki **Rükû / Ayet** anahtarı. Rükû görünümü konu bütünlüğü olan ayet grubunu birlikte gösterir; ayet görünümü tek bir ayete odaklanır ve ileri/geri ayet ayet ilerler. Görünüm ve kaldığınız yer profile özel hatırlanır.
- Üst barın **en sağındaki** seçiciden **8 tema** seçilebilir. Beşi pastel arayüz teması (Zeytin, Deniz, Lavanta, Kum, Gece); üçü ise uzun okumalar için tasarlanmış, **serif yazı tipine geçen** okuma temalarıdır: **Sepya** (eskimiş kâğıt), **Sedef** (serin inci) ve **Kömür** (sıcak karanlık). Okuma temalarında meal metni ve not alanı Lora/Georgia serif yığınına döner; üst bar ve paneller okunaklı kalsın diye sans yazı tipini korur.
- **A− / A+** düğmeleriyle yazı boyutu %50 ile %170 arasında, %5'lik adımlarla ayarlanır.
- Her ayet grubu için not yazılabilir. **Notlar siz yazdıkça, tuşa bastığınız anda kaydedilir** — kaydet düğmesi yoktur, gerekmez. Not bulunan gruplarda başlıkta "✎ notunuz var" rozeti çıkar.
- **✎ Notlarım** penceresi bütün notlarınızı listeler; bir nota tıklayınca doğrudan o ayet grubuna gidilir.
- Üst bardaki ince **ilerleme çubuğu** Kur'an içindeki konumunuzu gösterir.
- Uygulamayı kapatıp açtığınızda notlarınız, kaldığınız yer, seçili mealler, yazı boyutu ve tema aynen korunur.

## Klasör yapısı

```
islami ogrenme/
├── mealler/                     <- Tenzil'den indirdiğiniz meal dosyaları BURAYA
└── kuran-not-uygulamasi/
    ├── app.R                    <- Uygulamanın ana dosyası (bunu çalıştırın)
    ├── R/
    │   ├── veri_yukle.R
    │   ├── notlar.R
    │   └── profiller.R
    ├── data/
    │   ├── ruku_list.csv        <- 556 rükûnun sure/ayet sınırları
    │   └── surah_list.csv       <- 114 surenin Türkçe adları
    ├── www/
    │   ├── style.css            <- Temalar ve yerleşim
    │   └── favicon.svg
    └── notlar/
        ├── profiller.json       <- Profil listesi ve en son kullanılan profil
        └── profiller/
            ├── onur/
            │   ├── notlar.json  <- Onur'un notları
            │   └── durum.json   <- Onur'un konumu, teması, yazı boyutu, mealleri
            └── kemal/
                ├── notlar.json
                └── durum.json
```

Not: Profillerden önceki sürümde tutulan `notlar/notlar.json` ve `notlar/durum.json` dosyaları, uygulama ilk kez profillerle açıldığında **"Varsayılan"** adlı profile kopyalanır (orijinalleri silinmez). Profil penceresinden bu profilin adını kendi adınızla değiştirebilirsiniz.

## Gereksinimler

- R (4.x önerilir)
- Paketler: `shiny`, `jsonlite`

```r
install.packages(c("shiny", "jsonlite"))
```

## Meal dosyalarını ekleme

Tenzil'den indirdiğiniz meal dosyalarını (her satırı `sure|ayet|metin` formatında olan `.txt`/`.text` dosyaları) `mealler` klasörüne kopyalayın. Uygulama bu klasörü önce kendi içinde (`kuran-not-uygulamasi/mealler`), sonra yanında (`../mealler`) arar. Dosya adından okunabilir bir meal ismi türetir (örn. `tr.diyanet.txt` → "tr diyanet").

Uygulama açıkken yeni dosya eklerseniz, sol üstteki **"↻ Mealleri yenile"** düğmesine basmanız yeterli.

## Çalıştırma

RStudio'da `app.R` dosyasını açıp sağ üstteki **Run App** düğmesine basın. Terminalden:

```bash
Rscript -e "shiny::runApp('.', launch.browser = TRUE)"
```

## Sunucuya yükleme (shinyapps.io / Posit Connect)

Uygulama mealleri şu sırayla arar:

1. `kuran-not-uygulamasi/mealler/`  (uygulamanın **içinde**)
2. `../mealler/`  (uygulamanın **yanında** — yerel kullanım için)
3. `data/mealler.rds`  (tüm mealler **tek dosyada** — sunucu için önerilen)

### Önerilen yol: tek dosya

Sunucuya 10 ayrı meal dosyası göndermek yerine hepsini tek dosyada toplamak hem daha küçük hem daha güvenlidir (yükleme listesinde bir klasörün gözden kaçması diye bir sorun kalmaz). Uygulama klasörünün içinden, R konsolunda:

```r
source("mealleri_paketle.R")
```

Bu, `mealler` klasöründeki bütün mealleri okuyup `data/mealler.rds` dosyasını üretir (10 meal ≈ 9 MB metin → ≈ 1.9 MB). Uygulama açılışı da hızlanır (≈3.5 saniye yerine ≈0.2 saniye).

`.rscignore` dosyası `mealler` klasörünü yüklemeden hariç tutar; yani paketleme yaptıktan sonra sunucuya sadece `data/mealler.rds` gider. **Yeni bir meal eklerseniz `mealleri_paketle.R`'yi tekrar çalıştırıp yeniden yükleyin.**

Yüklemeyi konsoldan yapmak en güvenlisidir (RStudio'nun Publish penceresi bir önceki dosya seçimini hatırlar, yeni eklenen dosyalar işaretsiz kalabilir):

```r
rsconnect::deployApp(appDir = ".", forceUpdate = TRUE)
```

Sunucuya giden yapı:

```
kuran-not-uygulamasi/
├── app.R
├── R/     (3 dosya)
├── data/  ruku_list.csv, surah_list.csv, mealler.rds
└── www/   style.css, favicon.svg
```

### Önemli: sunucuda notlar kalıcı değildir

shinyapps.io ve benzeri servislerde uygulamanın diski **geçicidir**. Uygulama uykuya girip yeniden başladığında (birkaç saatlik hareketsizlikte olur) diske yazılan notlar **silinir**. Ayrıca aynı uygulama birden fazla kopya halinde çalışabilir ve bu kopyalar birbirinin notlarını görmez.

Bu yüzden uygulama sunucuda çalıştığını anladığında sağ panelde bir uyarı gösterir. Sunucuda kullanacaksanız notlarınızı **👤 Profiller → ⬇ Notları indir** ile düzenli olarak yedekleyin; geri yüklemek için aynı pencereden **⬆ Not dosyası yükle** deyin.

Notları gerçekten kalıcı ve her cihazdan erişilebilir yapmak için harici bir veri deposu (ör. ücretsiz bir PostgreSQL veritabanı, Dropbox/Google Drive) gerekir — istenirse eklenebilir.

### Gizlilik

shinyapps.io'daki uygulamalar ücretsiz planda **herkese açıktır**; adresi bilen herkes girip notları görebilir ve yazabilir. Bu yüzden uygulama klasöründeki `.rscignore` dosyası, `notlar` klasörünü yüklemeden hariç tutar — kendi notlarınız sunucuya kopyalanmaz.

## Klavye ve fare kontrolleri

| Tuş / Eylem                       | İşlev                          |
|-----------------------------------|--------------------------------|
| → (sağ ok) veya Page Down         | Sonraki ayet grubu             |
| ← (sol ok) veya Page Up           | Önceki ayet grubu              |
| Shift + → / Shift + ←             | Sonraki / önceki sure          |
| R                                 | Rastgele rükû / ayet           |
| ⇄ Rastgele düğmesi                | Fare ile rastgele              |
| Rükû / Ayet düğmeleri             | Görünümü değiştir              |
| ⇥ Notu gizle / ⇤ Notu göster      | Not panelini kapat / aç (okuma modu) |
| Meal başlığına tıklama            | O bloğu katla / aç             |
| Esc                               | Açık pencereyi kapat           |
| "İleri →" / "← Geri" düğmeleri    | Fare ile ileri/geri            |
| Üst bar sure seçici               | Doğrudan bir sureye atlama     |
| "A−" / "A+"                       | Yazı boyutunu küçült / büyüt    |
| 👤 düğmesi                        | Profil değiştir / ekle / düzenle |

Not alanına yazarken ok tuşları sayfa değiştirmez, sadece imleci hareket ettirir.

## Arapça metin

Arapça metin `data/kuran_arapca.rds` dosyasında durur: 114 sure, 6236 ayet, Osmanî (Uthmani) hat. Meal dosyalarındaki ayet numaralandırmasıyla birebir uyumludur (besmele, Fâtiha dışında ayrı ayet sayılmaz), böylece rükû grupları ve mealler tam hizalanır.

**Kaynak:** The Noble Qur'an Encyclopedia (quranenc.com), `quran-json` paketi aracılığıyla — CC BY-SA 4.0 lisanslı.

Yazı tipi olarak, Kur'an dizgisi için tasarlanmış **Amiri** naskh hattı Google Fonts'tan yüklenir. İnternet yoksa sistemdeki Arapça yazı tiplerine (macOS'ta Geeza Pro, Al Bayan) düşer.

## Profiller

Üst bardaki **👤 <profil adı>** düğmesi profil penceresini açar. Burada:

- Bir profile tıklayarak ona geçersiniz (notlar, konum, tema, yazı boyutu ve meal seçimi anında o profilinkiyle değişir).
- **＋ Ekle** ile yeni profil açarsınız; yeni profil boş notlarla ve varsayılan görünümle başlar.
- **Adı değiştir** ile profilin adını değiştirirsiniz (notları etkilenmez).
- **Sil** ile profili kaldırırsınız; onay istenir ve o profilin **tüm notları kalıcı olarak silinir**. Son kalan profil silinemez.

### Parola koruması (isteğe bağlı)

Aktif profilin satırındaki **"Parola koy"** düğmesiyle profile parola verebilirsiniz. Sonrasında:

- Uygulama açıldığında ya da o profile geçilmek istendiğinde parola sorulur.
- Parola girilene kadar **notlar görünmez**; ancak Kur'an okumak parolasız serbesttir.
- Parolayı **"Parolayı değiştir"** ile değiştirebilir, aynı ekrandaki **"Parolayı kaldır"** ile tamamen kaldırabilirsiniz.

Parolanın kendisi hiçbir yere yazılmaz; yalnızca tuzlanmış SHA-256 özeti saklanır.

> **Açıkça söylemek gerekir:** bu bir *nezaket kilidi*dir, şifreleme değildir. Notlar diskte düz metin (JSON) olarak durur; bilgisayardaki dosyalara erişebilen biri parolayı hiç bilmeden notları açıp okuyabilir. Amaç, aynı bilgisayarı paylaşan kişilerin birbirinin notlarını yanlışlıkla açmasını/değiştirmesini önlemektir. Parolayı unutursanız notlarınız kaybolmaz — `notlar/profiller.json` dosyasındaki `parola_ozeti` ve `tuz` satırlarını silmeniz yeterlidir.

## Notlar hakkında

### Rükû notu / ayet notu

İki görünümün notları **ayrı** tutulur:

| Görünüm | Not neye ait | `notlar.json` anahtarı |
|---------|--------------|------------------------|
| Rükû    | Ayet grubuna | `"35"` (rükû numarası)  |
| Ayet    | Tek ayete    | `"2:255"` (sure:ayet)   |

Not alanının başlığı her zaman notun neye ait olduğunu yazar ("Bakara 254-257 (Rükû 35)" ya da "Bakara 255. ayet"), böylece karışmaz. **✎ Notlarım** penceresi ikisini birlikte, Kur'an sırasına göre listeler ve her satırda `RÜKÛ` / `AYET` rozeti gösterir; bir nota tıklayınca uygun görünüme geçilip oraya gidilir.

Profillerden önceki sürümde tutulan rükû notlarınız aynen çalışmaya devam eder — anahtar biçimi değişmedi.

Notlarınız aktif profilin `notlar.json` dosyasında saklanır. Yazdığınız her tuşun ardından (art arda gelen tuşlar için çeyrek saniyelik kısa bir toparlanmayla) diske yazılır; ayrıca gruplar arasında gezinirken ve sayfayı kapatırken de kaydedilir. Kaydet düğmesi yoktur; not alanının altındaki "✓ Kaydedildi · saat" satırı son kaydı gösterir. Bir notu boş bırakırsanız veya "Notu Sil" derseniz kayıt silinir. Yedek almak için `notlar.json` dosyasını kopyalamanız yeterlidir.

Alışkanlıktan `Ctrl + S`'e basarsanız tarayıcının "sayfayı kaydet" penceresi açılmaz; sadece kaydı teyit eden bir bildirim görürsünüz.

## Sûre künyesi verisi

`data/surah_list.csv` dosyasında, her sûre için sûre numarası ve âyet sayısının
yanı sıra şu sütunlar bulunur:

| Sütun          | Anlamı                                              |
|----------------|-----------------------------------------------------|
| `inis_yeri`    | `Mekkî` ya da `Medenî`                              |
| `nuzul_sirasi` | Sûrenin iniş sırasındaki yeri (1–114)               |
| `ruku_sayisi`  | Sûredeki rükû sayısı                                |

Sınıflandırma, standart Mushaf künyesindeki ölçüye dayanır: **86 Mekkî,
28 Medenî**; nüzul sırası da yaygın kabul gören tertiptir (1. Alak, 2. Kalem,
3. Müzzemmil, 4. Müddessir, 5. Fâtiha … 114. Nasr). Veri, uygulamadaki rükû
taksimatıyla çapraz doğrulanmıştır: sûre başına rükû sayılarının toplamı 556,
âyet sayılarının toplamı 6236'dır — ikisi de `ruku_list.csv` ile birebir uyuşur.

Bir noktayı hatırlatmakta fayda var: **Mekkî/Medenî ayrımı yer değil zaman
bildirir.** Ölçü, sûrenin hicretten önce mi sonra mı indiğidir; bu yüzden yolda
ya da Mekke dışında inmiş olup Medenî sayılan âyetler vardır. Ayrıca birçok
sûrede sonradan eklenen âyetler bulunduğu için bu etiket sûrenin *ağırlıklı*
niteliğini gösterir. Uygulamadaki rozetin üzerine gelince aynı uyarı görünür.

Eski bir `surah_list.csv` (bu sütunlar olmadan) ile de uygulama çalışır;
künye satırı sadece eldeki sütunları gösterir.

## Gelecekte eklenebilecekler

- Rükû gruplarını elle birleştirme / ayırma.
- Ayet ve not içinde kelime arama.
- Notların tek dosya halinde (Word/PDF) dışa aktarılması.
- Hızlı geçiş (RSVP) modu: bir rükûya girmeden önce kelimelerin sabit bir
  noktada akarak ön izlenmesi.

Bu fikirlerden istediğinizi ya da aklınıza gelen başkalarını söylemeniz yeterli, inşallah ekleriz.
