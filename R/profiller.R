# ============================================================
# profiller.R
# Kullanici profilleri. Her profilin notlari ve tercihleri
# (son konum, tema, yazi boyutu, secili mealler) ayri saklanir:
#
#   notlar/profiller.json              -> profil listesi + aktif profil
#   notlar/profiller/<id>/notlar.json  -> o profilin notlari
#   notlar/profiller/<id>/durum.json   -> o profilin tercihleri
# ============================================================

# ---- Yollar ------------------------------------------------------------
profiller_dosyasi  <- function(kok) file.path(kok, "profiller.json")
profil_dizini      <- function(kok, id) file.path(kok, "profiller", id)
profil_notlar_yolu <- function(kok, id) file.path(profil_dizini(kok, id), "notlar.json")
profil_durum_yolu  <- function(kok, id) file.path(profil_dizini(kok, id), "durum.json")

# ---- Kucuk yardimcilar -------------------------------------------------

#' Turkce bir adi dosya sistemi icin guvenli bir kimlige cevirir.
profil_slug <- function(ad) {
  s <- as.character(ad)
  # DIKKAT: Turkce harfler ISIM olarak degil, ayri bir vektorde tutulur.
  # R, ayristirma aninda vektor isimlerini sistem yerel ayarina cevirir;
  # sunucu UTF-8 degilse (LC_CTYPE=C) isimler bozulur ve donusum calismaz.
  kaynak <- c("İ", "I", "ı", "Ş", "ş", "Ğ", "ğ",
              "Ü", "ü", "Ö", "ö", "Ç", "ç",
              "Â", "â", "Î", "î", "Û", "û")
  hedef  <- c("i", "i", "i", "s", "s", "g", "g",
              "u", "u", "o", "o", "c", "c",
              "a", "a", "i", "i", "u", "u")
  for (k in seq_along(kaynak)) s <- gsub(kaynak[k], hedef[k], s, fixed = TRUE)
  s <- tolower(s)
  s <- gsub("[^a-z0-9]+", "-", s)
  s <- gsub("^-+|-+$", "", s)
  if (!nzchar(s)) s <- "profil"
  s
}

#' Bir durum (tercihler) dosyasini okur; yoksa bos liste dondurur.
durum_oku <- function(yol) {
  if (!file.exists(yol)) return(list())
  icerik <- tryCatch(jsonlite::fromJSON(yol, simplifyVector = TRUE),
                     error = function(e) list())
  if (is.null(icerik)) list() else icerik
}

#' Profil kayit defterini diske yazar (once gecici dosyaya, sonra tasir).
#' Salt okunur ortamlarda hata firlatmaz, FALSE dondurur.
profiller_yaz <- function(kok, veri) {
  tryCatch({
    dir.create(kok, showWarnings = FALSE, recursive = TRUE)
    gecici <- paste0(profiller_dosyasi(kok), ".tmp")
    jsonlite::write_json(veri, gecici, auto_unbox = TRUE, pretty = TRUE)
    if (!file.rename(gecici, profiller_dosyasi(kok))) {
      file.copy(gecici, profiller_dosyasi(kok), overwrite = TRUE)
      unlink(gecici)
    }
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
}

#' Notlar klasorune yazip yazamadigimizi sinar (shinyapps.io gibi ortamlarda
#' dosya sistemi gecici olabilir; en azindan yazilabilirligi bilelim).
yazilabilir_mi <- function(kok) {
  tryCatch({
    dir.create(kok, showWarnings = FALSE, recursive = TRUE)
    dosya <- file.path(kok, ".yazma-testi")
    writeLines("ok", dosya)
    sonuc <- file.exists(dosya)
    unlink(dosya)
    isTRUE(sonuc)
  }, error = function(e) FALSE, warning = function(w) FALSE)
}

#' Bir profilin adini dondurur.
profil_adi <- function(veri, id) {
  for (p in veri$profiller) if (identical(p$id, id)) return(p$ad)
  id
}

#' Profil kimliklerinin listesi.
profil_kimlikleri <- function(veri) {
  vapply(veri$profiller, function(p) as.character(p$id), character(1))
}

#' Verilen tabandan benzersiz bir kimlik uretir (ali, ali-2, ali-3 ...).
benzersiz_id <- function(veri, taban) {
  mevcut <- profil_kimlikleri(veri)
  if (!(taban %in% mevcut)) return(taban)
  i <- 2L
  repeat {
    aday <- paste0(taban, "-", i)
    if (!(aday %in% mevcut)) return(aday)
    i <- i + 1L
  }
}

# ---- Kurulum / okuma ---------------------------------------------------

#' Profil altyapisini hazirlar. Ilk calistirmada "Varsayilan" adinda bir
#' profil olusturur ve varsa eski (profilsiz) notlari oraya tasir.
profilleri_hazirla <- function(kok) {
  dir.create(file.path(kok, "profiller"), showWarnings = FALSE, recursive = TRUE)

  yol <- profiller_dosyasi(kok)
  if (file.exists(yol)) {
    veri <- tryCatch(jsonlite::fromJSON(yol, simplifyVector = FALSE),
                     error = function(e) NULL)
    if (!is.null(veri) && length(veri$profiller) > 0) {
      # aktif profil silinmis olabilir; ilk profile geri don
      if (is.null(veri$aktif) || !(veri$aktif %in% profil_kimlikleri(veri))) {
        veri$aktif <- veri$profiller[[1]]$id
        profiller_yaz(kok, veri)
      }
      # dizinleri garantiye al
      for (p in veri$profiller) {
        dir.create(profil_dizini(kok, p$id), showWarnings = FALSE, recursive = TRUE)
      }
      return(veri)
    }
  }

  # --- ilk kurulum ---
  id <- "varsayilan"
  dir.create(profil_dizini(kok, id), showWarnings = FALSE, recursive = TRUE)

  # Profil oncesi surumden kalan notlari/tercihleri kopyala (orijinali silinmez)
  eski_not <- file.path(kok, "notlar.json")
  eski_durum <- file.path(kok, "durum.json")
  if (file.exists(eski_not) && !file.exists(profil_notlar_yolu(kok, id))) {
    file.copy(eski_not, profil_notlar_yolu(kok, id))
  }
  if (file.exists(eski_durum) && !file.exists(profil_durum_yolu(kok, id))) {
    file.copy(eski_durum, profil_durum_yolu(kok, id))
  }

  veri <- list(
    aktif = id,
    profiller = list(list(id = id, ad = "Varsayılan",
                          olusturma = format(Sys.time(), "%Y-%m-%d")))
  )
  profiller_yaz(kok, veri)
  veri
}

# ---- Degistirme islemleri ---------------------------------------------

#' Yeni profil ekler. Geriye guncellenmis veriyi ve yeni kimligi dondurur.
profil_ekle <- function(kok, veri, ad) {
  ad <- trimws(as.character(ad))
  if (!nzchar(ad)) return(list(veri = veri, id = NULL, hata = "Profil adı boş olamaz."))
  if (nchar(ad) > 40) ad <- substr(ad, 1, 40)

  mevcut_adlar <- vapply(veri$profiller, function(p) tolower(as.character(p$ad)), character(1))
  if (tolower(ad) %in% mevcut_adlar) {
    return(list(veri = veri, id = NULL, hata = "Bu adda bir profil zaten var."))
  }

  id <- benzersiz_id(veri, profil_slug(ad))
  dir.create(profil_dizini(kok, id), showWarnings = FALSE, recursive = TRUE)
  veri$profiller <- c(veri$profiller,
                      list(list(id = id, ad = ad,
                                olusturma = format(Sys.time(), "%Y-%m-%d"))))
  profiller_yaz(kok, veri)
  list(veri = veri, id = id, hata = NULL)
}

#' Bir profilin adini degistirir (kimlik ve klasor aynen kalir).
profil_ad_degistir <- function(kok, veri, id, yeni_ad) {
  yeni_ad <- trimws(as.character(yeni_ad))
  if (!nzchar(yeni_ad)) return(list(veri = veri, hata = "Profil adı boş olamaz."))
  if (nchar(yeni_ad) > 40) yeni_ad <- substr(yeni_ad, 1, 40)

  for (i in seq_along(veri$profiller)) {
    if (identical(veri$profiller[[i]]$id, id)) {
      veri$profiller[[i]]$ad <- yeni_ad
    }
  }
  profiller_yaz(kok, veri)
  list(veri = veri, hata = NULL)
}

#' Bir profili ve tum notlarini siler. Son profil silinemez.
profil_sil <- function(kok, veri, id) {
  if (length(veri$profiller) <= 1) {
    return(list(veri = veri, hata = "Son profil silinemez."))
  }
  veri$profiller <- Filter(function(p) !identical(p$id, id), veri$profiller)
  unlink(profil_dizini(kok, id), recursive = TRUE, force = TRUE)
  if (identical(veri$aktif, id)) veri$aktif <- veri$profiller[[1]]$id
  profiller_yaz(kok, veri)
  list(veri = veri, hata = NULL)
}

#' Aktif profili degistirir ve diske yazar.
aktif_profili_ayarla <- function(kok, veri, id) {
  veri$aktif <- id
  profiller_yaz(kok, veri)
  veri
}

# ============================================================
# Parola korumasi
#
# NOT: Bu bir NEZAKET KILIDIDIR, sifreleme degildir. Notlar diskte duz
# metin (JSON) olarak durur; bilgisayara erisen biri dosyayi acip
# okuyabilir. Amac, ayni bilgisayari paylasan kisilerin birbirinin
# notlarini yanlislikla acmasini/degistirmesini onlemektir.
# Parolanin kendisi degil, tuzlanmis SHA-256 ozeti saklanir.
# ============================================================

#' Rastgele bir tuz (salt) uretir.
tuz_uret <- function(n = 16) {
  harfler <- c(0:9, letters, LETTERS)
  paste(sample(harfler, n, replace = TRUE), collapse = "")
}

#' Tuz + parolanin SHA-256 ozetini dondurur.
parola_ozeti <- function(tuz, parola) {
  digest::digest(paste0(tuz, "::", parola), algo = "sha256", serialize = FALSE)
}

#' Profilin parolasi var mi?
parola_var_mi <- function(veri, id) {
  for (p in veri$profiller) {
    if (identical(p$id, id)) {
      return(!is.null(p$parola_ozeti) && nzchar(as.character(p$parola_ozeti)))
    }
  }
  FALSE
}

#' Verilen parola dogru mu? Parolasiz profillerde her zaman TRUE.
parola_dogru_mu <- function(veri, id, parola) {
  for (p in veri$profiller) {
    if (identical(p$id, id)) {
      if (is.null(p$parola_ozeti) || !nzchar(as.character(p$parola_ozeti))) return(TRUE)
      if (is.null(parola) || !nzchar(parola)) return(FALSE)
      return(identical(as.character(p$parola_ozeti),
                       parola_ozeti(as.character(p$tuz), parola)))
    }
  }
  FALSE
}

#' Profile parola koyar / degistirir.
parola_ayarla <- function(kok, veri, id, parola) {
  parola <- as.character(parola)
  if (!nzchar(parola)) return(list(veri = veri, hata = "Parola boş olamaz."))
  if (nchar(parola) < 4) return(list(veri = veri, hata = "Parola en az 4 karakter olmalı."))

  tuz <- tuz_uret()
  for (i in seq_along(veri$profiller)) {
    if (identical(veri$profiller[[i]]$id, id)) {
      veri$profiller[[i]]$tuz <- tuz
      veri$profiller[[i]]$parola_ozeti <- parola_ozeti(tuz, parola)
    }
  }
  profiller_yaz(kok, veri)
  list(veri = veri, hata = NULL)
}

#' Profilin parolasini kaldirir.
parola_kaldir <- function(kok, veri, id) {
  for (i in seq_along(veri$profiller)) {
    if (identical(veri$profiller[[i]]$id, id)) {
      veri$profiller[[i]]$tuz <- NULL
      veri$profiller[[i]]$parola_ozeti <- NULL
    }
  }
  profiller_yaz(kok, veri)
  list(veri = veri, hata = NULL)
}
