# ============================================================
# notlar.R
# Ayet gruplarina ait notlarin diskte (JSON) kalici saklanmasi.
# ============================================================

#' notlar.json dosyasini okur; yoksa bos bir liste dondurur.
notlari_oku <- function(notlar_yolu) {
  if (!file.exists(notlar_yolu)) {
    return(list())
  }
  icerik <- tryCatch(
    jsonlite::fromJSON(notlar_yolu, simplifyVector = FALSE),
    error = function(e) list()
  )
  if (is.null(icerik)) icerik <- list()
  icerik
}

#' Notlar listesini diske yazar (guvenli/atomik yazim icin once gecici dosyaya yazip tasir).
#' Diske yazilamayan ortamlarda (salt okunur dosya sistemi vb.) hata firlatmaz,
#' FALSE dondurur; uygulama calismaya devam eder.
notlari_yaz <- function(notlar_yolu, notlar) {
  tryCatch({
    dir.create(dirname(notlar_yolu), showWarnings = FALSE, recursive = TRUE)
    gecici <- paste0(notlar_yolu, ".tmp")
    jsonlite::write_json(notlar, gecici, auto_unbox = TRUE, pretty = TRUE)
    if (!file.rename(gecici, notlar_yolu)) {
      file.copy(gecici, notlar_yolu, overwrite = TRUE)
      unlink(gecici)
    }
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
}

#' Bir ayet grubu icin not kaydeder/gunceller.
#' @param notlar mevcut notlar listesi (R list)
#' @param grup_id karakter/sayisal grup kimligi (rukû no)
#' @param metin not metni
#' @return guncellenmis notlar listesi
not_kaydet <- function(notlar, grup_id, metin) {
  anahtar <- as.character(grup_id)
  if (trimws(metin) == "") {
    notlar[[anahtar]] <- NULL
  } else {
    notlar[[anahtar]] <- list(
      metin = metin,
      guncelleme = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    )
  }
  notlar
}

#' Bir ayet grubunun notunu siler.
not_sil <- function(notlar, grup_id) {
  anahtar <- as.character(grup_id)
  notlar[[anahtar]] <- NULL
  notlar
}

#' Bir grubun notunu getirir (yoksa NULL).
not_getir <- function(notlar, grup_id) {
  notlar[[as.character(grup_id)]]
}
