# ============================================================
# Kuran-i Kerim Meali - Ayet Bazli Not Uygulamasi
# Kisisel kullanim icin R Shiny uygulamasi.
# ============================================================

library(shiny)

# ---- Turkce karakterlerin dogru okunmasi icin yerel ayar (locale) guvenligi ----
# Bazi sistemlerde varsayilan yerel ayar UTF-8 olmayabilir; bu da Turkce
# karakterlerin (ı, ş, ğ, ç, ö, ü, İ) hatali okunmasina yol acar.
.mevcut_locale <- tryCatch(Sys.getlocale("LC_CTYPE"), error = function(e) "")
if (!grepl("utf-?8", tolower(.mevcut_locale))) {
  for (.loc in c("en_US.UTF-8", "tr_TR.UTF-8", "C.UTF-8", "C.utf8", "UTF-8")) {
    .basarili <- tryCatch({
      suppressWarnings(Sys.setlocale("LC_CTYPE", .loc))
      grepl("utf-?8", tolower(Sys.getlocale("LC_CTYPE")))
    }, error = function(e) FALSE)
    if (isTRUE(.basarili)) break
  }
}

# ---- Ayarlar / yollar --------------------------------------------------
BASE_DIR   <- getwd()
DATA_DIR   <- file.path(BASE_DIR, "data")
NOTLAR_KOK <- file.path(BASE_DIR, "notlar")

# encoding = "UTF-8": sistem yerel ayari UTF-8 olmasa da Turkce karakterler bozulmasin
source(file.path(BASE_DIR, "R", "veri_yukle.R"), encoding = "UTF-8")
source(file.path(BASE_DIR, "R", "notlar.R"), encoding = "UTF-8")
source(file.path(BASE_DIR, "R", "profiller.R"), encoding = "UTF-8")

# ---- Meal klasorunu bul ------------------------------------------------
# Yerelde mealler klasoru uygulamanin YANINDA durabilir; ancak shinyapps.io
# gibi sunuculara yalnizca uygulama klasoru yuklendigi icin orada mealler
# klasorunun uygulamanin ICINDE olmasi gerekir. Ikisini de destekliyoruz.
MEAL_ADAYLARI <- c(
  file.path(BASE_DIR, "mealler"),
  normalizePath(file.path(BASE_DIR, "..", "mealler"), mustWork = FALSE)
)

meal_klasoru_bul <- function(adaylar) {
  for (a in adaylar) {
    if (dir.exists(a)) {
      dosyalar <- list.files(a, full.names = TRUE)
      dosyalar <- dosyalar[!grepl("^\\.", basename(dosyalar))]
      if (length(dosyalar) > 0) return(a)
    }
  }
  adaylar[1]
}

# Tum mealleri iceren tek dosya (mealleri_paketle.R ile uretilir).
# Sunucuya yuklerken 10 ayri dosya yerine bunu gondermek daha guvenlidir.
MEAL_RDS <- file.path(DATA_DIR, "mealler.rds")

MEAL_DIR <- meal_klasoru_bul(MEAL_ADAYLARI)
MEAL_KAYNAK <- ""

#' Mealleri yukler: once "mealler" klasoru, orada dosya yoksa
#' data/mealler.rds tek dosyasi kullanilir.
mealleri_getir <- function() {
  yol <- meal_klasoru_bul(MEAL_ADAYLARI)
  m <- load_all_mealler(yol)
  if (length(m) > 0) {
    MEAL_DIR <<- yol
    MEAL_KAYNAK <<- yol
    return(m)
  }
  if (file.exists(MEAL_RDS)) {
    m <- tryCatch(readRDS(MEAL_RDS), error = function(e) NULL)
    if (is.list(m) && length(m) > 0) {
      MEAL_KAYNAK <<- MEAL_RDS
      return(m)
    }
  }
  MEAL_DIR <<- yol
  MEAL_KAYNAK <<- ""
  list()
}

# ---- Arapca metin ------------------------------------------------------
# data/kuran_arapca.rds : data.frame(sure, ayet, metin) - Osmani (Uthmani) hat.
# Kaynak: The Noble Qur'an Encyclopedia (quranenc.com), CC BY-SA 4.0.
ARAPCA_RDS <- file.path(DATA_DIR, "kuran_arapca.rds")
KAYNAK_ARAPCA <- "Arapça"

ARAPCA <- if (file.exists(ARAPCA_RDS)) {
  tryCatch(readRDS(ARAPCA_RDS), error = function(e) NULL)
} else NULL

#' Gosterilebilecek tum kaynaklar: Arapca metin (varsa) + mealler.
tum_kaynaklar <- function(meal_listesi) {
  c(if (!is.null(ARAPCA)) KAYNAK_ARAPCA, names(meal_listesi))
}

#' Profilin kayitli sirasini/secimini mevcut kaynaklarla uyumlu hale getirir.
kaynak_durumu_hazirla <- function(d, mevcut) {
  if (length(mevcut) == 0) return(list(sira = character(0), secili = character(0)))

  sira <- if (!is.null(d$kaynak_sirasi)) as.character(d$kaynak_sirasi) else character(0)
  sira <- intersect(sira, mevcut)
  sira <- c(sira, setdiff(mevcut, sira))   # yeni eklenen kaynaklar sona

  secili <- if (!is.null(d$secili_kaynaklar)) {
    as.character(d$secili_kaynaklar)
  } else if (!is.null(d$secili_mealler)) {
    # eski surumden gecis: mealler korunur, Arapca yeni ozellik olarak acik gelir
    c(if (KAYNAK_ARAPCA %in% mevcut) KAYNAK_ARAPCA, as.character(d$secili_mealler))
  } else {
    mevcut
  }
  secili <- intersect(secili, mevcut)
  if (length(secili) == 0) secili <- mevcut

  list(sira = sira, secili = secili)
}

#' JS dizesi icinde guvenle kullanilabilecek hale getirir.
js_metin <- function(x) gsub("'", "\\\\'", gsub("\\\\", "\\\\\\\\", x))

# ---- Sabit veriler (uygulama acilisinda bir kez yuklenir) --------------
ayet_verisi <- read_ayet_gruplari(DATA_DIR)
GRUPLAR <- ayet_verisi$gruplar
SURELER <- ayet_verisi$sureler
TOPLAM_GRUP <- nrow(GRUPLAR)

sure_secenekleri <- setNames(SURELER$no, SURELER$etiket)

# ---- Ayet dizini -------------------------------------------------------
# Her ayet icin sirali bir kimlik (1..6236) ve ait oldugu ruku. Ayet
# gorunumunde gezinme, sure atlama ve ruku eslemesi bunun uzerinden yapilir.
AYETLER <- do.call(rbind, lapply(seq_len(nrow(SURELER)), function(k) {
  data.frame(sure = SURELER$no[k],
             ayet = seq_len(SURELER$ayah_count[k]),
             stringsAsFactors = FALSE)
}))
AYETLER$id <- seq_len(nrow(AYETLER))
AYETLER$ruku <- NA_integer_
for (r in seq_len(nrow(GRUPLAR))) {
  g <- GRUPLAR[r, ]
  AYETLER$ruku[AYETLER$sure == g$start_surah &
               AYETLER$ayet >= g$start_ayah &
               AYETLER$ayet <= g$end_ayah] <- as.integer(g$ruku)
}
TOPLAM_AYET <- nrow(AYETLER)

#' Bir surenin ilk ayetinin kimligi.
sure_ilk_ayet <- function(sure_no) {
  which(AYETLER$sure == sure_no)[1]
}

#' Bir rukunun ilk ayetinin kimligi.
ruku_ilk_ayet <- function(ruku_no) {
  g <- GRUPLAR[ruku_no, ]
  which(AYETLER$sure == g$start_surah & AYETLER$ayet == g$start_ayah)[1]
}

#' Sure hakkinda kunye bilgisi: inis yeri, nuzul sirasi, ayet ve ruku sayisi.
#' Eski surah_list.csv (bu sutunlar olmadan) ile de calisir; eksik alanlari atlar.
sure_kunyesi <- function(sure_no) {
  k <- which(SURELER$no == sure_no)
  if (length(k) == 0) return(NULL)
  s <- SURELER[k[1], ]
  al <- function(sutun) if (sutun %in% names(s) && !is.na(s[[sutun]])) s[[sutun]] else NULL
  list(
    anlam   = al("meaning_tr"),
    yer     = al("inis_yeri"),
    nuzul   = al("nuzul_sirasi"),
    ayet    = al("ayah_count"),
    ruku    = al("ruku_sayisi")
  )
}

# Mealler, uygulama ilk baslarken bir kez yuklenir (her tarayici sekmesinde
# tekrar tekrar okumamak icin). "Yenile" butonu bu onbellegi tazeler.
MEALLER_BASLANGIC <- mealleri_getir()

# DIKKAT: Etiketler setNames ile ATANIR, c("Kömür" = "komur") seklinde DEGIL.
# R, ayristirma (parse) aninda vektor ISIMLERINI sistem yerel ayarina cevirmeye
# calisir; sunucu UTF-8 degilse (LC_CTYPE=C) "Kömür" -> "K<U+00F6>m<U+00FC>r"
# olarak bozulur. Metin sabitleri bundan etkilenmez; bu yuzden Turkce etiketleri
# isim olarak degil, deger olarak veriyoruz.
TEMALAR <- setNames(
  c("zeytin", "deniz", "lavanta", "kum", "gece",
    # okuma odakli, serif yazi tipli temalar
    "sepya", "sedef", "komur"),
  c("Zeytin", "Deniz", "Lavanta", "Kum", "Gece",
    "Sepya (okuma)", "Sedef (okuma)", "Kömür (okuma)"))

YAZI_MIN <- 50L
YAZI_MAX <- 170L
YAZI_ADIM <- 5L

# Uygulama shinyapps.io / Posit Connect / Shiny Server gibi bir sunucuda mi
# calisiyor? Oralarda dosya sistemi GECICIDIR: uygulama yeniden baslatildiginda
# diske yazilan notlar kaybolabilir. Kullaniciyi uyarmak icin tespit ediyoruz.
SUNUCUDA <- grepl("^/srv/(connect|shiny-server)/", BASE_DIR) ||
            nzchar(Sys.getenv("SHINY_SERVER_VERSION"))

# ---- Profiller ------------------------------------------------------------
# Profil listesi ve aktif profilin tercihleri HER OTURUMDA yeniden okunur;
# boylece sayfa yenilendiginde ya da yeni sekme acildiginda en guncel
# profil / konum / tema bilgisi gelir.
profilleri_hazirla(NOTLAR_KOK)   # ilk kurulum + eski notlarin tasinmasi

oturum_baslangici <- function() {
  veri <- profilleri_hazirla(NOTLAR_KOK)
  aktif <- veri$aktif
  d <- durum_oku(profil_durum_yolu(NOTLAR_KOK, aktif))

  list(
    veri  = veri,
    aktif = aktif,
    durum = d,
    index = if (!is.null(d$son_grup) && d$son_grup >= 1 && d$son_grup <= TOPLAM_GRUP) {
              as.integer(d$son_grup)
            } else 1L,
    ayet  = if (!is.null(d$son_ayet) && d$son_ayet >= 1 && d$son_ayet <= TOPLAM_AYET) {
              as.integer(d$son_ayet)
            } else 1L,
    gorunum = if (!is.null(d$gorunum) && d$gorunum %in% GORUNUMLER) {
                as.character(d$gorunum)
              } else "ruku",
    not_acik = if (!is.null(d$not_paneli_acik)) isTRUE(d$not_paneli_acik) else TRUE,
    kapali   = if (!is.null(d$kapali_kaynaklar)) as.character(d$kapali_kaynaklar) else character(0),
    yazi  = if (!is.null(d$yazi_yuzde) && d$yazi_yuzde >= YAZI_MIN &&
                d$yazi_yuzde <= YAZI_MAX) {
              as.integer(d$yazi_yuzde)
            } else 100L,
    tema  = if (!is.null(d$tema) && d$tema %in% TEMALAR) as.character(d$tema) else "zeytin"
  )
}

# ---- Yardimci: okunabilir adlar ---------------------------------------
grup_etiketi <- function(i) {
  g <- GRUPLAR[i, ]
  sure_ad <- SURELER$name_tr[SURELER$no == g$start_surah]
  sprintf("%s %d-%d", sure_ad, g$start_ayah, g$end_ayah)
}

ayet_etiketi <- function(aid) {
  a <- AYETLER[aid, ]
  sure_ad <- SURELER$name_tr[SURELER$no == a$sure]
  sprintf("%s %d. ayet", sure_ad, a$ayet)
}

#' Bir not anahtarini okunabilir etikete cevirir.
#'  "35"    -> ruku notu  -> "Bakara 254-257 (Rükû 35)"
#'  "2:255" -> ayet notu  -> "Bakara 255. ayet"
not_etiketi <- function(anahtar) {
  anahtar <- as.character(anahtar)
  if (grepl(":", anahtar, fixed = TRUE)) {
    parca <- strsplit(anahtar, ":", fixed = TRUE)[[1]]
    s <- suppressWarnings(as.integer(parca[1]))
    a <- suppressWarnings(as.integer(parca[2]))
    if (is.na(s) || is.na(a)) return(anahtar)
    sure_ad <- SURELER$name_tr[SURELER$no == s]
    if (length(sure_ad) == 0) return(anahtar)
    return(sprintf("%s %d. ayet", sure_ad, a))
  }
  r <- suppressWarnings(as.integer(anahtar))
  if (is.na(r) || r < 1 || r > TOPLAM_GRUP) return(anahtar)
  sprintf("%s (Rükû %d)", grup_etiketi(r), r)
}

#' Not anahtarini siralamak icin sayisal bir deger (ayet kimligi).
not_sira_degeri <- function(anahtar) {
  anahtar <- as.character(anahtar)
  if (grepl(":", anahtar, fixed = TRUE)) {
    parca <- strsplit(anahtar, ":", fixed = TRUE)[[1]]
    s <- suppressWarnings(as.integer(parca[1]))
    a <- suppressWarnings(as.integer(parca[2]))
    hit <- which(AYETLER$sure == s & AYETLER$ayet == a)
    return(if (length(hit)) hit[1] else NA_integer_)
  }
  r <- suppressWarnings(as.integer(anahtar))
  if (is.na(r) || r < 1 || r > TOPLAM_GRUP) return(NA_integer_)
  ruku_ilk_ayet(r)
}

# Etiketler yine setNames ile (yukaridaki TEMALAR aciklamasina bakiniz).
GORUNUMLER <- setNames(c("ruku", "ayet"),
                       c("Rükû görünümü", "Ayet görünümü"))

# ============================================================
# UI
# ============================================================
ui <- function(request) {
  b <- oturum_baslangici()
  baslangic_index <- b$index
  baslangic_tema <- b$tema
  baslangic_yazi_yuzde <- b$yazi

  tagList(
  tags$head(
    # Arapca metin icin naskh hatli Amiri; yuklenemezse sistem yazi tiplerine duser
    tags$link(rel = "preconnect", href = "https://fonts.googleapis.com"),
    tags$link(rel = "preconnect", href = "https://fonts.gstatic.com", crossorigin = ""),
    tags$link(rel = "stylesheet",
              href = paste0("https://fonts.googleapis.com/css2?family=Amiri:wght@400;700",
                            "&family=Lora:ital,wght@0,400;0,600;1,400&display=swap")),
    tags$link(rel = "stylesheet", type = "text/css", href = "style.css"),
    tags$link(rel = "icon", type = "image/svg+xml", href = "favicon.svg"),
    tags$title("Kur'an Meali - Not Defteri")
  ),

  # ---------------- Ust bar ----------------
  div(id = "ust_bar",
    span(class = "baslik", "❖ Kur'an Meali"),
    actionButton("geri_btn", "← Geri", class = "nav-btn"),
    actionButton("ileri_btn", "İleri →", class = "nav-btn"),
    actionButton("rastgele_btn", "⇄ Rastgele", class = "nav-btn rastgele-btn"),
    selectizeInput("sure_secimi", label = NULL, choices = sure_secenekleri,
                    selected = GRUPLAR$start_surah[baslangic_index],
                    width = "230px"),
    div(class = "ayirici"),
    uiOutput("gorunum_secici", inline = TRUE),
    div(class = "ayirici"),
    div(class = "yazi-boyutu-kontrol",
      actionButton("yazi_kucult", "A−", class = "nav-btn font-btn"),
      span(class = "yazi-boyutu-gosterge", textOutput("yazi_yuzde_metin", inline = TRUE)),
      actionButton("yazi_buyut", "A+", class = "nav-btn font-btn")
    ),
    div(class = "ayirici"),
    uiOutput("not_paneli_dugmesi", inline = TRUE),
    actionButton("notlarim_btn", "✎ Notlarım", class = "ikincil-btn"),
    actionButton("profil_btn",
                 label = tagList("👤 ", textOutput("aktif_profil_adi", inline = TRUE)),
                 class = "ikincil-btn"),
    span(class = "konum-bilgisi", textOutput("konum_metni", inline = TRUE)),
    div(class = "ayirici"),
    selectizeInput("tema", label = NULL, choices = TEMALAR,
                    selected = baslangic_tema, width = "130px")
  ),

  # ---------------- Ilerleme cubugu ----------------
  div(id = "ilerleme_cubugu", div(id = "ilerleme_dolgu")),

  # ---------------- Govde: sol (mealler) / sag (not) ----------------
  div(id = "govde",
    div(id = "sol_panel",
      div(class = "meal-arac-cubugu",
        actionButton("meal_panel_ac", "☷ Meal seçimi", class = "ikincil-btn"),
        actionButton("yenile_btn", "↻ Mealleri yenile", class = "ikincil-btn"),
        span(class = "not-konum", textOutput("meal_sayisi_metni", inline = TRUE))
      ),
      conditionalPanel(
        condition = "input.meal_panel_ac % 2 == 0",
        uiOutput("meal_secim_paneli")
      ),
      uiOutput("grup_icerik")
    ),
    div(id = "sag_panel",
      uiOutput("notlarim_pencere"),
      uiOutput("profiller_pencere"),
      uiOutput("kilit_kutusu"),
      div(id = "not_paneli",
        div(class = "not-baslik-satiri",
          tags$h4("✎ Notum"),
          span(class = "not-konum", textOutput("not_konum_metni", inline = TRUE))
        ),
        textAreaInput("not_metni", label = NULL, value = "", width = "100%",
                       placeholder = "Bu ayet grubu için notunuzu buraya yazın..."),
        div(class = "not-butonlari",
          actionButton("not_sil_btn", "Notu Sil", class = "btn-sil")
        ),
        div(class = "not-zaman", textOutput("not_zaman_metni", inline = TRUE))
      ),
      if (SUNUCUDA) div(class = "uyari-kutusu",
        tags$b("⚠ Sunucuda çalışıyor"), tags$br(),
        "Bu ortamda notlar sunucunun geçici diskine yazılır ve uygulama yeniden başlatıldığında silinebilir. ",
        "Notlarınızı düzenli olarak ", tags$b("👤 Profiller"), " penceresinden indirip saklayın."
      ),
      div(class = "klavye-ipucu",
        tags$b("Kısayollar"), tags$br(),
        tags$kbd("←"), " / ", tags$kbd("→"), " — önceki / sonraki ayet grubu", tags$br(),
        tags$kbd("Shift"), " + ", tags$kbd("←"), " / ", tags$kbd("→"), " — önceki / sonraki sure", tags$br(),
        tags$kbd("R"), " — rastgele rükû / ayet", tags$br(),
        tags$kbd("A−"), " / ", tags$kbd("A+"), " — yazı boyutu", tags$br(),
        tags$span("Notlar yazdıkça kendiliğinden kaydedilir; kaydet düğmesine gerek yok.")
      )
    )
  ),

  # ---------------- Istemci tarafi mantik ----------------
  tags$script(HTML(paste0("
(function() {
  document.body.setAttribute('data-tema', '", baslangic_tema, "');
  document.documentElement.style.setProperty('--yazi-olcek', '", baslangic_yazi_yuzde, "%');

  var aktifGrupId = null;
  var sonGonderilen = null;
  var notZamanlayici = null;

  function notElemani() { return document.getElementById('not_metni'); }

  // Not metnini (ait oldugu grup kimligiyle birlikte) sunucuya gonderir.
  function notuGonder(zorla) {
    var el = notElemani();
    if (!el || aktifGrupId === null) return;
    var deger = el.value;
    if (!zorla && deger === sonGonderilen) return;
    sonGonderilen = deger;
    Shiny.setInputValue('bekleyen_not', {id: aktifGrupId, metin: deger, t: Date.now()});
  }

  if (window.Shiny) {
    Shiny.addCustomMessageHandler('temaDegistir', function(t) {
      document.body.setAttribute('data-tema', t);
    });
    Shiny.addCustomMessageHandler('yaziBoyutu', function(p) {
      document.documentElement.style.setProperty('--yazi-olcek', p + '%');
    });
    Shiny.addCustomMessageHandler('notPaneli', function(acik) {
      var govde = document.getElementById('govde');
      if (govde) govde.classList.toggle('not-gizli', !acik);
    });
    Shiny.addCustomMessageHandler('kilitDurumu', function(kilitli) {
      var sag = document.getElementById('sag_panel');
      if (sag) sag.classList.toggle('kilitli', !!kilitli);
    });
    Shiny.addCustomMessageHandler('grupDegisti', function(d) {
      aktifGrupId = d.id;
      sonGonderilen = null;
      var bar = document.getElementById('ilerleme_dolgu');
      if (bar) bar.style.width = d.yuzde + '%';
      var sol = document.getElementById('sol_panel');
      if (sol) sol.scrollTop = 0;
    });
  }

  document.addEventListener('keydown', function(e) {
    var el = document.activeElement;
    var tag = el ? el.tagName : '';
    var editable = el && el.isContentEditable;
    var yaziAlaninda = (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || editable);

    if ((e.ctrlKey || e.metaKey) && (e.key === 's' || e.key === 'S')) {
      e.preventDefault();
      notuGonder(true);
      Shiny.setInputValue('klavye_kaydet', Math.random(), {priority: 'event'});
      return;
    }
    if (e.key === 'Escape') {
      Shiny.setInputValue('klavye_kacis', Math.random(), {priority: 'event'});
      return;
    }
    if (yaziAlaninda) return;

    // 'R' -> rastgele ayet/ruku. Ctrl+R (sayfa yenileme) tarayiciya birakilir.
    if ((e.key === 'r' || e.key === 'R') && !e.ctrlKey && !e.metaKey && !e.altKey) {
      e.preventDefault();
      notuGonder(false);
      Shiny.setInputValue('klavye_rastgele', Math.random(), {priority: 'event'});
      return;
    }

    if (e.key === 'ArrowRight' || e.key === 'PageDown') {
      e.preventDefault();
      notuGonder(false);
      Shiny.setInputValue(e.shiftKey ? 'klavye_sure_ileri' : 'klavye_ileri',
                          Math.random(), {priority: 'event'});
    } else if (e.key === 'ArrowLeft' || e.key === 'PageUp') {
      e.preventDefault();
      notuGonder(false);
      Shiny.setInputValue(e.shiftKey ? 'klavye_sure_geri' : 'klavye_geri',
                          Math.random(), {priority: 'event'});
    }
  });

  // Herhangi bir tiklamadan once yazilan notu guvenceye al
  document.addEventListener('mousedown', function(e) {
    var el = notElemani();
    if (el && e.target === el) return;
    notuGonder(false);
  }, true);

  // Her tus vurusunda otomatik kayit (art arda gelen tuslar icin 250 ms toparlanir)
  document.addEventListener('input', function(e) {
    if (!e.target || e.target.id !== 'not_metni') return;
    clearTimeout(notZamanlayici);
    notZamanlayici = setTimeout(function() { notuGonder(false); }, 250);
  });

  window.addEventListener('beforeunload', function() { notuGonder(false); });
})();
  ")))
  )
}

# ============================================================
# SERVER
# ============================================================
server <- function(input, output, session) {

  # Bu oturumun baslangic bilgileri (profil listesi, aktif profil, tercihler)
  b <- oturum_baslangici()

  # -------- Durum (state) --------
  index <- reactiveVal(b$index)          # rükû görünümünde konum (1..556)
  ayet_id <- reactiveVal(b$ayet)         # ayet görünümünde konum (1..6236)
  gorunum <- reactiveVal(b$gorunum)      # "ruku" | "ayet"
  not_paneli_acik <- reactiveVal(b$not_acik)
  kapali_kaynaklar <- reactiveVal(b$kapali)   # katlanmis meal bloklari
  programatik_secim <- reactiveVal(FALSE)
  yazi_yuzde <- reactiveVal(b$yazi)
  mealler <- reactiveVal(MEALLER_BASLANGIC)
  kayit_bilgisi <- reactiveVal("")

  # -------- Profiller --------
  profil_verisi <- reactiveVal(b$veri)
  aktif_profil <- reactiveVal(b$aktif)

  notlar_yolu <- function() profil_notlar_yolu(NOTLAR_KOK, aktif_profil())
  durum_yolu  <- function() profil_durum_yolu(NOTLAR_KOK, aktif_profil())

  notlar <- reactiveVal(notlari_oku(profil_notlar_yolu(NOTLAR_KOK, b$aktif)))

  # Parola korumasi: profil kilitliyse notlar gorunmez (meal okuma serbest)
  kilit_acik <- reactiveVal(!parola_var_mi(b$veri, b$aktif))
  kilit_hatasi <- reactiveVal("")

  # -------- Kaynak sirasi ve secimi (Arapca + mealler) --------
  .kd <- kaynak_durumu_hazirla(b$durum, tum_kaynaklar(MEALLER_BASLANGIC))
  kaynak_sirasi   <- reactiveVal(.kd$sira)
  secili_kaynaklar <- reactiveVal(.kd$secili)

  output$aktif_profil_adi <- renderText(profil_adi(profil_verisi(), aktif_profil()))

  # -------- Durumu (tercihleri) aktif profile yaz --------
  durum_kaydet <- function() {
    durum <- list(
      son_grup = index(),
      son_ayet = ayet_id(),
      gorunum = gorunum(),
      not_paneli_acik = not_paneli_acik(),
      # I(): tek elemanli olsalar bile JSON'da dizi olarak kalsinlar
      kapali_kaynaklar = I(as.character(kapali_kaynaklar())),
      kaynak_sirasi = I(as.character(kaynak_sirasi())),
      secili_kaynaklar = I(as.character(secili_kaynaklar())),
      yazi_yuzde = yazi_yuzde(),
      tema = input$tema
    )
    yol <- durum_yolu()
    dir.create(dirname(yol), showWarnings = FALSE, recursive = TRUE)
    tryCatch(
      jsonlite::write_json(durum, yol, auto_unbox = TRUE, pretty = TRUE),
      error = function(e) NULL
    )
  }

  # ============================================================
  # Navigasyon (gorunume gore)
  # ============================================================
  ayet_modunda <- function() identical(gorunum(), "ayet")

  git_ileri <- function() {
    if (ayet_modunda()) {
      if (ayet_id() < TOPLAM_AYET) ayet_id(ayet_id() + 1)
    } else {
      if (index() < TOPLAM_GRUP) index(index() + 1)
    }
  }
  git_geri <- function() {
    if (ayet_modunda()) {
      if (ayet_id() > 1) ayet_id(ayet_id() - 1)
    } else {
      if (index() > 1) index(index() - 1)
    }
  }

  sureye_git <- function(yon) {
    mevcut_sure <- if (ayet_modunda()) AYETLER$sure[ayet_id()] else GRUPLAR$start_surah[index()]
    hedef_sure <- mevcut_sure + yon
    if (hedef_sure < 1 || hedef_sure > 114) return()
    if (ayet_modunda()) {
      ayet_id(sure_ilk_ayet(hedef_sure))
    } else {
      aday <- which(GRUPLAR$start_surah == hedef_sure)
      if (length(aday) > 0) index(min(aday))
    }
  }

  # Rastgele bir yere atlar. Bulundugu yeri tekrar cekmemek icin bir kez
  # daha dener; ustuste ayni yer gelirse (cok kucuk ihtimal) oldugu gibi kalir.
  rastgele_git <- function() {
    if (ayet_modunda()) {
      if (TOPLAM_AYET < 2) return()
      yeni <- sample.int(TOPLAM_AYET, 1)
      if (yeni == ayet_id()) yeni <- sample.int(TOPLAM_AYET, 1)
      ayet_id(yeni)
    } else {
      if (TOPLAM_GRUP < 2) return()
      yeni <- sample.int(TOPLAM_GRUP, 1)
      if (yeni == index()) yeni <- sample.int(TOPLAM_GRUP, 1)
      index(yeni)
    }
  }

  observeEvent(input$ileri_btn, git_ileri())
  observeEvent(input$geri_btn, git_geri())
  observeEvent(input$rastgele_btn, rastgele_git())
  observeEvent(input$klavye_rastgele, rastgele_git())
  observeEvent(input$klavye_ileri, git_ileri())
  observeEvent(input$klavye_geri, git_geri())
  observeEvent(input$klavye_sure_ileri, sureye_git(1))
  observeEvent(input$klavye_sure_geri, sureye_git(-1))

  # -------- Gorunum secici --------
  output$gorunum_secici <- renderUI({
    aktif <- gorunum()
    div(class = "gorunum-secici",
      lapply(seq_along(GORUNUMLER), function(k) {
        deger <- unname(GORUNUMLER[k])
        etiket <- if (deger == "ruku") "Rükû" else "Ayet"
        tags$button(type = "button",
          class = paste("gorunum-btn", if (identical(deger, aktif)) "aktif" else ""),
          onclick = sprintf("Shiny.setInputValue('gorunum_sec', '%s', {priority: 'event'})", deger),
          etiket)
      })
    )
  })

  # -------- Not paneli gizle / goster --------
  output$not_paneli_dugmesi <- renderUI({
    acik <- isTRUE(not_paneli_acik())
    tags$button(type = "button", class = "ikincil-btn panel-btn",
      title = if (acik) "Not panelini gizle (okuma modu)" else "Not panelini göster",
      onclick = "Shiny.setInputValue('not_paneli_degistir', Math.random(), {priority: 'event'})",
      if (acik) "⇥ Notu gizle" else "⇤ Notu göster")
  })

  observeEvent(input$not_paneli_degistir, {
    not_paneli_acik(!isTRUE(not_paneli_acik()))
    session$sendCustomMessage("notPaneli", isTRUE(not_paneli_acik()))
    durum_kaydet()
  })

  observeEvent(not_paneli_acik(), {
    session$sendCustomMessage("notPaneli", isTRUE(not_paneli_acik()))
  }, ignoreInit = FALSE)

  # -------- Meal bloklarini katlama --------
  observeEvent(input$blok_katla, {
    ad <- as.character(input$blok_katla$ad)
    k <- kapali_kaynaklar()
    kapali_kaynaklar(if (ad %in% k) setdiff(k, ad) else c(k, ad))
    durum_kaydet()
  })

  observeEvent(input$gorunum_sec, {
    yeni <- as.character(input$gorunum_sec)
    if (!(yeni %in% GORUNUMLER) || identical(yeni, gorunum())) return()

    # Iki mod arasinda konumu koru
    if (yeni == "ayet") {
      ayet_id(ruku_ilk_ayet(index()))
    } else {
      index(as.integer(AYETLER$ruku[ayet_id()]))
    }
    gorunum(yeni)
  })

  observeEvent(input$yenile_btn, {
    # klasor / tek dosya yeniden aranir (dosyalar sonradan eklenmis olabilir)
    mealler(mealleri_getir())
    showNotification(sprintf("%d meal yüklendi.", length(mealler())),
                     type = "message", duration = 3)
  })

  # Sure secimi degisince ilgili surenin ilk ayet grubuna git
  observeEvent(input$sure_secimi, {
    if (isTRUE(programatik_secim())) {
      programatik_secim(FALSE)
      return()
    }
    secilen_sure <- as.integer(input$sure_secimi)
    if (ayet_modunda()) {
      ayet_id(sure_ilk_ayet(secilen_sure))
    } else {
      aday <- which(GRUPLAR$start_surah == secilen_sure)
      if (length(aday) > 0) index(min(aday))
    }
  }, ignoreInit = TRUE)

  # -------- Aktif notun anahtari --------
  # Rükû görünümünde  : "35"     (rükû numarası)
  # Ayet görünümünde  : "2:255"  (sure:ayet)
  not_anahtari <- reactive({
    if (ayet_modunda()) {
      a <- AYETLER[ayet_id(), ]
      sprintf("%d:%d", a$sure, a$ayet)
    } else {
      as.character(index())
    }
  })

  # Konum ya da gorunum degisince: sure secici, not alani, ilerleme, kaydirma
  observeEvent(list(gorunum(), index(), ayet_id()), {
    yeni_sure <- if (ayet_modunda()) AYETLER$sure[ayet_id()] else GRUPLAR$start_surah[index()]
    if (!identical(as.integer(input$sure_secimi), as.integer(yeni_sure))) {
      programatik_secim(TRUE)
      updateSelectizeInput(session, "sure_secimi", selected = yeni_sure)
    }

    mevcut_not <- not_getir(notlar(), not_anahtari())
    updateTextAreaInput(session, "not_metni",
                        value = if (!is.null(mevcut_not)) mevcut_not$metin else "")
    kayit_bilgisi("")

    yuzde <- if (ayet_modunda()) 100 * ayet_id() / TOPLAM_AYET else 100 * index() / TOPLAM_GRUP
    session$sendCustomMessage("grupDegisti",
      list(id = not_anahtari(), yuzde = round(yuzde, 2)))

    durum_kaydet()
  }, ignoreInit = FALSE)

  # ============================================================
  # Tema ve yazi boyutu
  # ============================================================
  observeEvent(input$tema, {
    session$sendCustomMessage("temaDegistir", input$tema)
    durum_kaydet()
  })

  observeEvent(input$yazi_buyut, {
    if (yazi_yuzde() < YAZI_MAX) yazi_yuzde(yazi_yuzde() + YAZI_ADIM)
  })
  observeEvent(input$yazi_kucult, {
    if (yazi_yuzde() > YAZI_MIN) yazi_yuzde(yazi_yuzde() - YAZI_ADIM)
  })
  observeEvent(yazi_yuzde(), {
    session$sendCustomMessage("yaziBoyutu", yazi_yuzde())
    durum_kaydet()
  })
  output$yazi_yuzde_metin <- renderText(sprintf("%d%%", yazi_yuzde()))

  # ============================================================
  # Ust bar bilgi metinleri
  # ============================================================
  output$konum_metni <- renderText({
    if (ayet_modunda()) {
      a <- AYETLER[ayet_id(), ]
      sure_ad <- SURELER$name_tr[SURELER$no == a$sure]
      sprintf("%s %d  •  Ayet %d / %d  •  Rükû %d",
              sure_ad, a$ayet, ayet_id(), TOPLAM_AYET, a$ruku)
    } else {
      g <- GRUPLAR[index(), ]
      sure_ad <- SURELER$name_tr[SURELER$no == g$start_surah]
      sprintf("%s %d-%d  •  Rükû %d / %d",
              sure_ad, g$start_ayah, g$end_ayah, index(), TOPLAM_GRUP)
    }
  })

  output$meal_sayisi_metni <- renderText({
    sprintf("%d / %d gösteriliyor",
            length(secili_kaynaklar()), length(tum_kaynaklar(mealler())))
  })

  # ============================================================
  # Kaynak (Arapça + meal) secim ve siralama paneli
  # ============================================================
  output$meal_secim_paneli <- renderUI({
    mevcut <- tum_kaynaklar(mealler())
    if (length(mevcut) == 0) {
      return(div(id = "meal_secimi",
        tags$strong("Meal dosyası bulunamadı."),
        tags$div(class = "not-zaman",
          "Tenzil formatındaki meal dosyalarını (sure|ayet|metin) şu klasörlerden birine koyun, sonra \"Mealleri yenile\" düğmesine basın:",
          tags$ul(class = "yol-listesi", lapply(MEAL_ADAYLARI, function(a) tags$li(tags$code(a)))),
          "Ya da bütün mealleri tek dosyada toplayıp şuraya koyun: ",
          tags$code(MEAL_RDS),
          tags$br(),
          tags$b("Sunucuya yüklerken (shinyapps.io vb.): "),
          "tek dosya yöntemi daha güvenlidir — uygulama klasöründe ",
          tags$code("source(\"mealleri_paketle.R\")"),
          " çalıştırıp oluşan ", tags$code("data/mealler.rds"), " dosyasını yükleyin."
        )
      ))
    }
    # Liste HER ZAMAN sabit sirada (Arapça + mealler, dosya sirasi) durur;
    # degisen sey yalnizca satirlardaki SIRA NUMARASIDIR.
    secili <- secili_kaynaklar()
    slotlar <- intersect(kaynak_sirasi(), secili)   # gosterim sirasi
    n <- length(slotlar)

    div(id = "meal_secimi",
      div(class = "meal-panel-basligi",
          "Gösterilecekler — ",
          tags$span(class = "ipucu", "sıra numarasını − / + ile değiştirin")),
      div(class = "kaynak-listesi", lapply(mevcut, function(ad) {
        adj <- js_metin(ad)
        slot_no <- match(ad, slotlar)
        var <- !is.na(slot_no)

        div(class = if (identical(ad, KAYNAK_ARAPCA)) "kaynak-satiri arapca" else "kaynak-satiri",
          tags$label(class = "kaynak-onay",
            tags$input(type = "checkbox",
                       checked = if (ad %in% secili) "checked" else NULL,
                       onclick = sprintf(
                         "Shiny.setInputValue('kaynak_toggle', {ad: '%s', t: Date.now()})", adj)),
            tags$span(class = "kaynak-adi", ad)
          ),
          div(class = "sira-kontrol",
            tags$button(class = "sira-btn", type = "button", title = "Sırayı öne al",
              disabled = if (!var || slot_no == 1) "disabled" else NULL,
              onclick = sprintf("Shiny.setInputValue('slot_azalt', {ad: '%s', t: Date.now()})", adj),
              "−"),
            if (var) tags$span(class = "slot-no kucuk", slot_no)
            else tags$span(class = "slot-no bos", "–"),
            tags$button(class = "sira-btn", type = "button", title = "Sırayı geriye al",
              disabled = if (!var || slot_no == n) "disabled" else NULL,
              onclick = sprintf("Shiny.setInputValue('slot_artir', {ad: '%s', t: Date.now()})", adj),
              "+")
          )
        )
      }))
    )
  })

  observeEvent(input$kaynak_toggle, {
    ad <- as.character(input$kaynak_toggle$ad)
    s <- secili_kaynaklar()
    secili_kaynaklar(if (ad %in% s) setdiff(s, ad) else c(s, ad))
    durum_kaydet()
  })

  #' Bir kaynagin sira numarasini bir arttirir/azaltir: gosterim sirasinda
  #' komsu kaynakla yer degistirir. Listedeki satirlar yerinde kalir.
  slot_tasi <- function(ad, yon) {
    s <- kaynak_sirasi()
    slotlar <- intersect(s, secili_kaynaklar())
    i <- match(ad, slotlar)
    if (is.na(i)) return()
    j <- i + yon
    if (j < 1 || j > length(slotlar)) return()

    p <- match(slotlar[i], s)
    q <- match(slotlar[j], s)
    s[c(p, q)] <- s[c(q, p)]
    kaynak_sirasi(s)
    durum_kaydet()
  }

  observeEvent(input$slot_azalt, slot_tasi(as.character(input$slot_azalt$ad), -1))
  observeEvent(input$slot_artir, slot_tasi(as.character(input$slot_artir$ad),  1))

  # ============================================================
  # Ayet grubu icerigi (damali paragraf, daire icinde ayet numaralari)
  # ============================================================
  output$grup_icerik <- renderUI({
    if (ayet_modunda()) {
      a <- AYETLER[ayet_id(), ]
      sure_no <- a$sure
      ayetler <- a$ayet
      sure_ad <- SURELER$name_tr[SURELER$no == sure_no]
      baslik_metni <- sprintf("%s Suresi, %d. Ayet  (Rükû %d)", sure_ad, a$ayet, a$ruku)
    } else {
      g <- GRUPLAR[index(), ]
      sure_no <- g$start_surah
      ayetler <- grup_ayetleri(g)
      sure_ad <- SURELER$name_tr[SURELER$no == sure_no]
      baslik_metni <- sprintf("%s Suresi, %d-%d. Ayetler  (Rükû %d)",
                              sure_ad, g$start_ayah, g$end_ayah, index())
    }

    # kullanicinin belirledigi sirada, yalnizca secili olanlar
    gosterilecekler <- intersect(kaynak_sirasi(), secili_kaynaklar())

    notu_var <- !is.null(not_getir(notlar(), not_anahtari()))

    # Sure kunyesi: adin hemen altinda inis yeri / nuzul sirasi / hacim
    k <- sure_kunyesi(sure_no)
    kunye_parcalari <- list()
    if (!is.null(k)) {
      if (!is.null(k$yer)) {
        aciklama <- if (identical(k$yer, "Mekkî")) {
          "Hicretten önce inen sureler Mekkî sayılır (nazil olduğu yer değil, zaman esas alınır)."
        } else {
          "Hicretten sonra inen sureler Medenî sayılır (nazil olduğu yer değil, zaman esas alınır)."
        }
        kunye_parcalari <- c(kunye_parcalari, list(
          tags$span(class = paste0("kunye-etiket kunye-",
                                   if (identical(k$yer, "Mekkî")) "mekki" else "medeni"),
                    title = aciklama, k$yer)))
      }
      if (!is.null(k$nuzul)) kunye_parcalari <- c(kunye_parcalari, list(
        tags$span(class = "kunye-oge", title = "Sûrelerin iniş (nüzul) sırasındaki yeri",
                  sprintf("nüzul sırası %d", as.integer(k$nuzul)))))
      if (!is.null(k$ayet)) kunye_parcalari <- c(kunye_parcalari, list(
        tags$span(class = "kunye-oge", sprintf("%d âyet", as.integer(k$ayet)))))
      if (!is.null(k$ruku)) kunye_parcalari <- c(kunye_parcalari, list(
        tags$span(class = "kunye-oge", sprintf("%d rükû", as.integer(k$ruku)))))
      if (!is.null(k$anlam) && nzchar(k$anlam)) kunye_parcalari <- c(kunye_parcalari, list(
        tags$span(class = "kunye-oge kunye-anlam", sprintf("“%s”", k$anlam))))
    }

    baslik <- div(class = "grup-basligi",
      div(class = "baslik-satiri",
        span(class = "baslik-metni", baslik_metni),
        if (notu_var) span(class = "not-rozeti", "✎ notunuz var")
      ),
      if (length(kunye_parcalari) > 0) div(class = "sure-kunyesi", kunye_parcalari)
    )

    bloklar <- lapply(seq_along(gosterilecekler), function(slot) {
      m <- gosterilecekler[slot]
      arapca <- identical(m, KAYNAK_ARAPCA)
      df <- if (arapca) ARAPCA else mealler()[[m]]
      if (is.null(df)) return(NULL)

      parcalar <- lapply(seq_along(ayetler), function(k) {
        ay <- ayetler[k]
        satir <- df[df$sure == sure_no & df$ayet == ay, ]
        if (nrow(satir) == 0) return(NULL)
        sinif <- if (k %% 2 == 1) "ayet-tek" else "ayet-cift"
        rozet <- tags$span(class = "ayet-numarasi", as.character(ay))
        if (arapca) {
          # Arapçada ayet numarası, gelenekteki gibi ayetin sonunda durur
          tags$span(class = sinif, paste0(satir$metin[1], " "), rozet, " ")
        } else {
          tags$span(class = sinif, rozet, paste0(satir$metin[1], " "))
        }
      })
      parcalar <- parcalar[!vapply(parcalar, is.null, logical(1))]
      if (length(parcalar) == 0) return(NULL)

      kapali <- m %in% kapali_kaynaklar()
      sinif_blok <- paste("meal-blok",
                          if (arapca) "arapca-blok" else "",
                          if (kapali) "kapali" else "")

      div(class = trimws(sinif_blok),
        div(class = "meal-adi-buyuk", title = "Açmak/kapatmak için tıklayın",
            onclick = sprintf("Shiny.setInputValue('blok_katla', {ad: '%s', t: Date.now()})",
                              js_metin(m)),
            tags$span(class = "slot-no", slot),
            tags$span(class = "slot-ad", m),
            tags$span(class = "katla-oku", if (kapali) "▸" else "▾")),
        tags$p(class = if (arapca) "meal-paragraf arapca-metin" else "meal-paragraf",
               dir = if (arapca) "rtl" else NULL,
               lang = if (arapca) "ar" else NULL,
               parcalar)
      )
    })
    bloklar <- bloklar[!vapply(bloklar, is.null, logical(1))]
    if (length(bloklar) == 0) {
      bloklar <- list(div(class = "meal-blok",
                          tags$em("Gösterilecek bir kaynak seçili değil.")))
    }

    div(class = "icerik-govdesi", baslik, bloklar)
  })

  # ============================================================
  # Parola kilidi
  # ============================================================
  observeEvent(kilit_acik(), {
    session$sendCustomMessage("kilitDurumu", !kilit_acik())
  }, ignoreInit = FALSE)

  output$kilit_kutusu <- renderUI({
    if (isTRUE(kilit_acik())) return(NULL)
    div(class = "kilit-kutusu",
      div(class = "kilit-basligi", "🔒 ",
          sprintf("\"%s\" profili parola korumalı",
                  profil_adi(profil_verisi(), aktif_profil()))),
      div(class = "kilit-aciklama",
          "Notları görmek için parolayı girin. Meal okumaya parolasız devam edebilirsiniz."),
      passwordInput("kilit_parola", label = NULL, placeholder = "Parola", width = "100%"),
      actionButton("kilit_ac_btn", "Kilidi aç", class = "nav-btn"),
      if (nzchar(kilit_hatasi())) div(class = "profil-hata", kilit_hatasi())
    )
  })

  observeEvent(input$kilit_ac_btn, {
    if (parola_dogru_mu(profil_verisi(), aktif_profil(), input$kilit_parola)) {
      kilit_acik(TRUE)
      kilit_hatasi("")
      updateTextAreaInput(session, "not_metni", value = {
        m <- not_getir(notlar(), not_anahtari())
        if (!is.null(m)) m$metin else ""
      })
    } else {
      kilit_hatasi("Parola yanlış.")
    }
  })

  # ============================================================
  # Notlar
  # ============================================================
  output$not_konum_metni <- renderText(not_etiketi(not_anahtari()))

  output$not_zaman_metni <- renderText({
    mevcut <- not_getir(notlar(), not_anahtari())
    ek <- kayit_bilgisi()
    if (nzchar(ek)) return(ek)
    if (is.null(mevcut)) {
      "Yazmaya başlayın — notunuz kendiliğinden kaydedilir."
    } else {
      paste0("Son kayıt: ", mevcut$guncelleme)
    }
  })

  # Notu belirli bir anahtara kaydeden ortak fonksiyon.
  # Anahtar ya rükû numarasi ("35") ya da ayet ("2:255") olur.
  notu_yaz <- function(anahtar, metin, otomatik = TRUE) {
    if (!isTRUE(kilit_acik())) return(invisible(FALSE))   # kilitliyken yazma yok
    anahtar <- as.character(anahtar)
    if (is.na(not_sira_degeri(anahtar))) return(invisible(FALSE))
    mevcut <- not_getir(notlar(), anahtar)
    eski <- if (!is.null(mevcut)) mevcut$metin else ""
    if (identical(eski, metin)) return(invisible(FALSE))
    n <- not_kaydet(notlar(), anahtar, metin)
    notlar(n)
    notlari_yaz(notlar_yolu(), n)
    kayit_bilgisi(paste0("✓ Kaydedildi · ", format(Sys.time(), "%H:%M:%S")))
    invisible(TRUE)
  }

  # Istemciden gelen (grup kimligi + metin) ciftini kaydet.
  # Kimlik metinle birlikte geldigi icin, hizli gezinmede bile not
  # her zaman ait oldugu gruba yazilir.
  observeEvent(input$bekleyen_not, {
    d <- input$bekleyen_not
    if (is.null(d) || is.null(d$id)) return()
    notu_yaz(as.character(d$id),
             if (is.null(d$metin)) "" else as.character(d$metin), otomatik = TRUE)
  })

  # Ctrl+S: notlar zaten otomatik kaydediliyor; bu kisayol yalnizca
  # tarayicinin "sayfayi kaydet" penceresini engelleyip teyit gostermek icin.
  observeEvent(input$klavye_kaydet, {
    notu_yaz(not_anahtari(), input$not_metni, otomatik = FALSE)
    showNotification("Not kaydedildi.", type = "message", duration = 2)
  })

  observeEvent(input$not_sil_btn, {
    yeni <- not_sil(notlar(), not_anahtari())
    notlar(yeni)
    notlari_yaz(notlar_yolu(), yeni)
    updateTextAreaInput(session, "not_metni", value = "")
    kayit_bilgisi("")
    showNotification("Not silindi.", type = "warning", duration = 2)
  })

  # -------- Notlarim penceresi (kendi hafif pencere bilesenimiz) --------
  notlarim_acik <- reactiveVal(FALSE)

  observeEvent(input$notlarim_btn, {
    if (!isTRUE(kilit_acik())) {
      showNotification("Bu profil parola korumalı; önce kilidi açın.",
                       type = "warning", duration = 3)
      return()
    }
    notlarim_acik(TRUE)
  })
  observeEvent(input$notlarim_kapat, notlarim_acik(FALSE))
  observeEvent(input$notlarim_kapat_btn, notlarim_acik(FALSE))
  observeEvent(input$klavye_kacis, notlarim_acik(FALSE))

  output$notlarim_pencere <- renderUI({
    if (!isTRUE(notlarim_acik())) return(NULL)

    n <- notlar()
    anahtarlar <- names(n)
    # Rükû ve ayet notlari birlikte, Kur'an sirasina gore listelenir
    siralar <- vapply(anahtarlar, not_sira_degeri, numeric(1))
    gecerli <- !is.na(siralar)
    anahtarlar <- anahtarlar[gecerli]
    anahtarlar <- anahtarlar[order(siralar[gecerli])]

    icerik <- if (length(anahtarlar) == 0) {
      div(class = "not-listesi-bos", "Henüz kaydedilmiş not yok.")
    } else {
      div(class = "not-listesi", lapply(anahtarlar, function(k) {
        metin <- n[[k]]$metin
        ozet <- if (nchar(metin) > 130) paste0(substr(metin, 1, 130), "…") else metin
        ayet_notu <- grepl(":", k, fixed = TRUE)
        div(class = "not-listesi-oge",
          onclick = sprintf("Shiny.setInputValue('not_git', '%s', {priority: 'event'})", js_metin(k)),
          div(class = "not-listesi-baslik",
              not_etiketi(k),
              tags$span(class = if (ayet_notu) "not-turu ayet" else "not-turu ruku",
                        if (ayet_notu) "ayet" else "rükû")),
          div(class = "not-listesi-ozet", ozet)
        )
      }))
    }

    div(class = "ortu",
      onclick = "Shiny.setInputValue('notlarim_kapat', Math.random(), {priority: 'event'})",
      div(class = "pencere", onclick = "event.stopPropagation()",
        div(class = "pencere-basligi",
          span(sprintf("✎ Notlarım (%d)", length(anahtarlar))),
          actionButton("notlarim_kapat_btn", "Kapat", class = "ikincil-btn")
        ),
        icerik
      )
    )
  })

  # Nota tiklayinca, notun turune uygun gorunume gecilip oraya gidilir
  observeEvent(input$not_git, {
    k <- as.character(input$not_git)
    hedef <- not_sira_degeri(k)
    if (is.na(hedef)) { notlarim_acik(FALSE); return() }

    if (grepl(":", k, fixed = TRUE)) {
      ayet_id(as.integer(hedef))
      if (!ayet_modunda()) gorunum("ayet")
    } else {
      index(as.integer(k))
      if (ayet_modunda()) gorunum("ruku")
    }
    notlarim_acik(FALSE)
  })

  # ============================================================
  # Profiller
  # ============================================================
  profiller_acik <- reactiveVal(FALSE)
  duzenlenen_profil <- reactiveVal(NULL)
  silinecek_profil <- reactiveVal(NULL)
  parola_isteyen <- reactiveVal(NULL)      # gecis icin parola beklenen profil
  parola_duzenlenen <- reactiveVal(NULL)   # parolasi ayarlanan profil
  profil_hatasi <- reactiveVal("")

  pencere_sifirla <- function() {
    duzenlenen_profil(NULL)
    silinecek_profil(NULL)
    parola_isteyen(NULL)
    parola_duzenlenen(NULL)
    profil_hatasi("")
  }

  observeEvent(input$profil_btn, { pencere_sifirla(); profiller_acik(TRUE) })
  observeEvent(input$profiller_kapat, profiller_acik(FALSE))
  observeEvent(input$profiller_kapat_btn, profiller_acik(FALSE))
  observeEvent(input$klavye_kacis, profiller_acik(FALSE))

  #' Aktif profili degistirir: notlar ve tum tercihler yeni profilden yuklenir.
  profile_gec <- function(yeni_id) {
    if (identical(yeni_id, aktif_profil())) {
      profiller_acik(FALSE)
      return(invisible(NULL))
    }

    v <- aktif_profili_ayarla(NOTLAR_KOK, profil_verisi(), yeni_id)
    profil_verisi(v)
    aktif_profil(yeni_id)

    notlar(notlari_oku(profil_notlar_yolu(NOTLAR_KOK, yeni_id)))
    d <- durum_oku(profil_durum_yolu(NOTLAR_KOK, yeni_id))

    # tema
    t <- if (!is.null(d$tema) && d$tema %in% TEMALAR) as.character(d$tema) else "zeytin"
    updateSelectizeInput(session, "tema", selected = t)

    # yazi boyutu
    y <- if (!is.null(d$yazi_yuzde) && d$yazi_yuzde >= YAZI_MIN && d$yazi_yuzde <= YAZI_MAX) {
      as.integer(d$yazi_yuzde)
    } else 100L
    yazi_yuzde(y)
    session$sendCustomMessage("yaziBoyutu", y)

    # kaynak sirasi ve secimi
    kd <- kaynak_durumu_hazirla(d, tum_kaynaklar(mealler()))
    kaynak_sirasi(kd$sira)
    secili_kaynaklar(kd$secili)

    # kilit durumu
    kilit_acik(!parola_var_mi(v, yeni_id))
    kilit_hatasi("")

    # panel / katlama tercihleri
    not_paneli_acik(if (!is.null(d$not_paneli_acik)) isTRUE(d$not_paneli_acik) else TRUE)
    kapali_kaynaklar(if (!is.null(d$kapali_kaynaklar)) as.character(d$kapali_kaynaklar) else character(0))
    session$sendCustomMessage("notPaneli", isTRUE(not_paneli_acik()))

    # gorunum ve konum
    gorunum(if (!is.null(d$gorunum) && d$gorunum %in% GORUNUMLER) as.character(d$gorunum) else "ruku")
    i <- if (!is.null(d$son_grup) && d$son_grup >= 1 && d$son_grup <= TOPLAM_GRUP) {
      as.integer(d$son_grup)
    } else 1L
    index(i)
    aid <- if (!is.null(d$son_ayet) && d$son_ayet >= 1 && d$son_ayet <= TOPLAM_AYET) {
      as.integer(d$son_ayet)
    } else 1L
    ayet_id(aid)

    # degerler degismemis olabilir; not alanini her halukarda tazele
    anahtar <- if (identical(gorunum(), "ayet")) {
      sprintf("%d:%d", AYETLER$sure[aid], AYETLER$ayet[aid])
    } else as.character(i)
    mevcut <- not_getir(notlar(), anahtar)
    updateTextAreaInput(session, "not_metni",
                        value = if (!is.null(mevcut)) mevcut$metin else "")
    kayit_bilgisi("")
    yuzde <- if (identical(gorunum(), "ayet")) 100 * aid / TOPLAM_AYET else 100 * i / TOPLAM_GRUP
    session$sendCustomMessage("grupDegisti",
      list(id = anahtar, yuzde = round(yuzde, 2)))

    profiller_acik(FALSE)
    showNotification(sprintf("Profil: %s", profil_adi(v, yeni_id)),
                     type = "message", duration = 2)
  }

  observeEvent(input$profil_gec, {
    hedef <- as.character(input$profil_gec)
    # Parola korumali bir profile geciliyorsa once parola sorulur
    if (!identical(hedef, aktif_profil()) && parola_var_mi(profil_verisi(), hedef)) {
      duzenlenen_profil(NULL); silinecek_profil(NULL); parola_duzenlenen(NULL)
      profil_hatasi("")
      parola_isteyen(hedef)
      return()
    }
    profile_gec(hedef)
  })

  observeEvent(input$gecis_onayla, {
    hedef <- parola_isteyen()
    if (is.null(hedef)) return()
    if (parola_dogru_mu(profil_verisi(), hedef, input$gecis_parolasi)) {
      parola_isteyen(NULL)
      profil_hatasi("")
      profile_gec(hedef)
      kilit_acik(TRUE)   # parola dogrulandi, bu oturumda acik kalsin
    } else {
      profil_hatasi("Parola yanlış.")
    }
  })

  observeEvent(input$parola_duzenle_iste, {
    duzenlenen_profil(NULL); silinecek_profil(NULL); parola_isteyen(NULL)
    profil_hatasi("")
    parola_duzenlenen(as.character(input$parola_duzenle_iste))
  })

  observeEvent(input$parola_kaydet, {
    id <- parola_duzenlenen()
    if (is.null(id)) return()
    sonuc <- parola_ayarla(NOTLAR_KOK, profil_verisi(), id, input$yeni_parola)
    if (!is.null(sonuc$hata)) { profil_hatasi(sonuc$hata); return() }
    profil_verisi(sonuc$veri)
    pencere_sifirla()
    showNotification("Parola ayarlandı.", type = "message", duration = 3)
  })

  observeEvent(input$parola_kaldir_btn, {
    id <- parola_duzenlenen()
    if (is.null(id)) return()
    sonuc <- parola_kaldir(NOTLAR_KOK, profil_verisi(), id)
    profil_verisi(sonuc$veri)
    pencere_sifirla()
    showNotification("Parola kaldırıldı.", type = "warning", duration = 3)
  })

  observeEvent(input$profil_duzenle_iste, {
    silinecek_profil(NULL); profil_hatasi("")
    duzenlenen_profil(as.character(input$profil_duzenle_iste))
  })

  observeEvent(input$profil_sil_iste, {
    duzenlenen_profil(NULL); profil_hatasi("")
    silinecek_profil(as.character(input$profil_sil_iste))
  })

  observeEvent(input$profil_iptal, pencere_sifirla())

  observeEvent(input$profil_ad_kaydet, {
    id <- duzenlenen_profil()
    if (is.null(id)) return()
    sonuc <- profil_ad_degistir(NOTLAR_KOK, profil_verisi(), id, input$profil_yeni_ad)
    if (!is.null(sonuc$hata)) { profil_hatasi(sonuc$hata); return() }
    profil_verisi(sonuc$veri)
    pencere_sifirla()
  })

  observeEvent(input$profil_sil_onay, {
    id <- silinecek_profil()
    if (is.null(id)) return()
    aktifti <- identical(id, aktif_profil())
    sonuc <- profil_sil(NOTLAR_KOK, profil_verisi(), id)
    if (!is.null(sonuc$hata)) { profil_hatasi(sonuc$hata); return() }
    profil_verisi(sonuc$veri)
    pencere_sifirla()
    showNotification("Profil silindi.", type = "warning", duration = 2)
    # Aktif profil silindiyse kalan ilk profile gec (aktif_profil hala eski
    # kimligi tuttugu icin profile_gec farki gorur ve gecisi yapar).
    if (aktifti) profile_gec(as.character(sonuc$veri$profiller[[1]]$id))
  })

  observeEvent(input$profil_ekle, {
    sonuc <- profil_ekle(NOTLAR_KOK, profil_verisi(), input$yeni_profil_adi)
    if (!is.null(sonuc$hata)) { profil_hatasi(sonuc$hata); return() }
    profil_verisi(sonuc$veri)
    updateTextInput(session, "yeni_profil_adi", value = "")
    pencere_sifirla()
    profile_gec(sonuc$id)
  })

  output$profiller_pencere <- renderUI({
    if (!isTRUE(profiller_acik())) return(NULL)

    v <- profil_verisi()
    aktif <- aktif_profil()

    satirlar <- lapply(v$profiller, function(pr) {
      id <- as.character(pr$id)
      ad <- as.character(pr$ad)
      not_sayisi <- length(notlari_oku(profil_notlar_yolu(NOTLAR_KOK, id)))
      bu_aktif <- identical(id, aktif)

      if (identical(duzenlenen_profil(), id)) {
        return(div(class = "profil-satiri duzenleme",
          textInput("profil_yeni_ad", label = NULL, value = ad, width = "100%"),
          div(class = "profil-eylemler",
            actionButton("profil_ad_kaydet", "Adı kaydet", class = "ikincil-btn"),
            actionButton("profil_iptal", "Vazgeç", class = "ikincil-btn")
          )
        ))
      }

      if (identical(silinecek_profil(), id)) {
        return(div(class = "profil-satiri silme",
          div(class = "profil-uyari",
              sprintf("\"%s\" profili ve içindeki %d not kalıcı olarak silinecek.", ad, not_sayisi)),
          div(class = "profil-eylemler",
            actionButton("profil_sil_onay", "Evet, sil", class = "btn-sil"),
            actionButton("profil_iptal", "Vazgeç", class = "ikincil-btn")
          )
        ))
      }

      korumali <- parola_var_mi(v, id)

      # Parola korumali baska bir profile gecerken parola sorulur
      if (identical(parola_isteyen(), id)) {
        return(div(class = "profil-satiri parola",
          div(class = "profil-uyari", sprintf("\"%s\" parola korumalı. Geçmek için parolayı girin:", ad)),
          passwordInput("gecis_parolasi", label = NULL, placeholder = "Parola", width = "100%"),
          div(class = "profil-eylemler",
            actionButton("gecis_onayla", "Aç ve geç", class = "nav-btn"),
            actionButton("profil_iptal", "Vazgeç", class = "ikincil-btn")
          )
        ))
      }

      # Aktif ve kilidi acik profil icin parola koyma / degistirme / kaldirma
      if (identical(parola_duzenlenen(), id)) {
        return(div(class = "profil-satiri parola",
          div(class = "profil-uyari",
              if (korumali) sprintf("\"%s\" için yeni parola belirleyin:", ad)
              else sprintf("\"%s\" için parola belirleyin (en az 4 karakter):", ad)),
          passwordInput("yeni_parola", label = NULL, placeholder = "Yeni parola", width = "100%"),
          div(class = "profil-eylemler",
            actionButton("parola_kaydet", "Kaydet", class = "nav-btn"),
            if (korumali) actionButton("parola_kaldir_btn", "Parolayı kaldır", class = "btn-sil"),
            actionButton("profil_iptal", "Vazgeç", class = "ikincil-btn")
          )
        ))
      }

      div(class = if (bu_aktif) "profil-satiri aktif" else "profil-satiri",
        onclick = sprintf("Shiny.setInputValue('profil_gec', '%s', {priority: 'event'})", id),
        div(class = "profil-bilgi",
          div(class = "profil-adi",
              if (korumali) span(class = "kilit-rozeti", title = "Parola korumalı", "🔒 "),
              ad,
              if (bu_aktif) span(class = "profil-rozeti", "● aktif")),
          div(class = "profil-alt", sprintf("%d not", not_sayisi))
        ),
        div(class = "profil-eylemler",
          if (bu_aktif && isTRUE(kilit_acik())) tags$button(class = "mini-btn", type = "button",
            onclick = sprintf("event.stopPropagation(); Shiny.setInputValue('parola_duzenle_iste', '%s', {priority: 'event'})", id),
            if (korumali) "Parolayı değiştir" else "Parola koy"),
          tags$button(class = "mini-btn", type = "button",
            onclick = sprintf("event.stopPropagation(); Shiny.setInputValue('profil_duzenle_iste', '%s', {priority: 'event'})", id),
            "Adı değiştir"),
          tags$button(class = "mini-btn tehlike", type = "button",
            onclick = sprintf("event.stopPropagation(); Shiny.setInputValue('profil_sil_iste', '%s', {priority: 'event'})", id),
            "Sil")
        )
      )
    })

    div(class = "ortu",
      onclick = "Shiny.setInputValue('profiller_kapat', Math.random(), {priority: 'event'})",
      div(class = "pencere", onclick = "event.stopPropagation()",
        div(class = "pencere-basligi",
          span("👤 Profiller"),
          actionButton("profiller_kapat_btn", "Kapat", class = "ikincil-btn")
        ),
        div(class = "profil-aciklama",
            "Her profilin notları, kaldığı yer ve görünüm tercihleri ayrı tutulur. Geçmek için profile tıklayın."),
        div(class = "not-listesi", satirlar),
        if (nzchar(profil_hatasi())) div(class = "profil-hata", profil_hatasi()),
        div(class = "profil-ekleme",
          textInput("yeni_profil_adi", label = NULL, value = "",
                     placeholder = "Yeni profil adı", width = "100%"),
          actionButton("profil_ekle", "＋ Ekle", class = "nav-btn")
        ),
        div(class = "profil-yedek",
          tags$b(sprintf("\"%s\" profilinin notları", profil_adi(v, aktif))),
          div(class = "profil-yedek-aciklama",
              "Yedek almak için indirin; başka bir bilgisayarda ya da yeniden kurulumdan sonra aynı dosyayı yükleyerek geri alın."),
          div(class = "profil-yedek-satiri",
            downloadButton("notlari_indir", "⬇ Notları indir", class = "ikincil-btn"),
            div(class = "yukle-alani",
              fileInput("notlari_yukle", label = NULL, accept = c(".json", "application/json"),
                         buttonLabel = "⬆ Not dosyası yükle", placeholder = "dosya seçilmedi",
                         width = "100%")
            )
          )
        )
      )
    )
  })

  # -------- Notlari indir / yukle --------
  output$notlari_indir <- downloadHandler(
    filename = function() {
      sprintf("kuran-notlari-%s-%s.json",
              profil_slug(profil_adi(profil_verisi(), aktif_profil())),
              format(Sys.Date(), "%Y%m%d"))
    },
    content = function(file) {
      jsonlite::write_json(notlar(), file, auto_unbox = TRUE, pretty = TRUE)
    }
  )

  son_yuklenen <- reactiveVal("")

  observeEvent(input$notlari_yukle, {
    f <- input$notlari_yukle
    if (is.null(f) || is.null(f$datapath)) return()
    if (identical(f$datapath, son_yuklenen())) return()
    son_yuklenen(f$datapath)

    gelen <- tryCatch(jsonlite::fromJSON(f$datapath, simplifyVector = FALSE),
                      error = function(e) NULL)
    if (is.null(gelen) || !is.list(gelen) || length(gelen) == 0) {
      profil_hatasi("Dosya okunamadı ya da geçerli bir not dosyası değil.")
      return()
    }

    mevcut <- notlar()
    eklenen <- 0L
    for (k in names(gelen)) {
      oge <- gelen[[k]]
      kimlik <- suppressWarnings(as.integer(k))
      if (is.na(kimlik) || kimlik < 1 || kimlik > TOPLAM_GRUP) next
      if (!is.list(oge) || is.null(oge$metin)) next
      mevcut[[k]] <- list(
        metin = as.character(oge$metin),
        guncelleme = if (!is.null(oge$guncelleme)) as.character(oge$guncelleme)
                     else format(Sys.time(), "%Y-%m-%d %H:%M:%S")
      )
      eklenen <- eklenen + 1L
    }

    if (eklenen == 0L) {
      profil_hatasi("Dosyada geçerli not bulunamadı.")
      return()
    }

    notlar(mevcut)
    notlari_yaz(notlar_yolu(), mevcut)
    m <- not_getir(mevcut, index())
    updateTextAreaInput(session, "not_metni",
                        value = if (!is.null(m)) m$metin else "")
    profil_hatasi("")
    showNotification(sprintf("%d not yüklendi.", eklenen), type = "message", duration = 3)
  })

  # -------- Oturum kapanirken son durumu kaydet --------
  session$onSessionEnded(function() {
    try({
      durum <- list(son_grup = isolate(index()),
                    son_ayet = isolate(ayet_id()),
                    gorunum = isolate(gorunum()),
                    not_paneli_acik = isolate(not_paneli_acik()),
                    kapali_kaynaklar = I(as.character(isolate(kapali_kaynaklar()))),
                    kaynak_sirasi = I(as.character(isolate(kaynak_sirasi()))),
                    secili_kaynaklar = I(as.character(isolate(secili_kaynaklar()))),
                    yazi_yuzde = isolate(yazi_yuzde()),
                    tema = isolate(input$tema))
      yol <- profil_durum_yolu(NOTLAR_KOK, isolate(aktif_profil()))
      dir.create(dirname(yol), showWarnings = FALSE, recursive = TRUE)
      jsonlite::write_json(durum, yol, auto_unbox = TRUE, pretty = TRUE)
    }, silent = TRUE)
  })
}

shinyApp(ui, server)
