# ============================================================
# mealleri_paketle.R
#
# "mealler" klasorundeki tum meal dosyalarini tek bir dosyada
# (data/mealler.rds) toplar. Bunun iki faydasi var:
#
#  1) Sunucuya yuklerken (shinyapps.io vb.) 10 ayri dosya yerine tek
#     dosya gider; yukleme listesinde gozden kacma ihtimali kalmaz.
#  2) Uygulama acilisi hizlanir (metin ayristirma yerine hazir veri okunur).
#
# KULLANIMI: uygulama klasorunun icinden, R konsolunda:
#
#     source("mealleri_paketle.R")
#
# Yeni bir meal ekledikten sonra bu betigi tekrar calistirin.
# ============================================================

local({
  base_dir <- getwd()

  # Turkce karakterler icin yerel ayar guvenligi
  mevcut <- tryCatch(Sys.getlocale("LC_CTYPE"), error = function(e) "")
  if (!grepl("utf-?8", tolower(mevcut))) {
    for (loc in c("en_US.UTF-8", "tr_TR.UTF-8", "C.UTF-8", "C.utf8", "UTF-8")) {
      ok <- tryCatch({
        suppressWarnings(Sys.setlocale("LC_CTYPE", loc))
        grepl("utf-?8", tolower(Sys.getlocale("LC_CTYPE")))
      }, error = function(e) FALSE)
      if (isTRUE(ok)) break
    }
  }

  source(file.path(base_dir, "R", "veri_yukle.R"), encoding = "UTF-8", local = TRUE)

  adaylar <- c(
    file.path(base_dir, "mealler"),
    normalizePath(file.path(base_dir, "..", "mealler"), mustWork = FALSE)
  )

  klasor <- NULL
  for (a in adaylar) {
    if (dir.exists(a)) {
      d <- list.files(a, full.names = TRUE)
      d <- d[!grepl("^\\.", basename(d))]
      if (length(d) > 0) { klasor <- a; break }
    }
  }

  if (is.null(klasor)) {
    stop("Meal klasoru bulunamadi. Bakilan yerler:\n  ",
         paste(adaylar, collapse = "\n  "))
  }

  cat("Meal klasoru:", klasor, "\n")
  mealler <- load_all_mealler(klasor)

  if (length(mealler) == 0) {
    stop("Klasorde okunabilir meal dosyasi bulunamadi: ", klasor)
  }

  hedef <- file.path(base_dir, "data", "mealler.rds")
  dir.create(dirname(hedef), showWarnings = FALSE, recursive = TRUE)
  saveRDS(mealler, hedef, compress = "xz")

  cat("\n", length(mealler), " meal paketlendi:\n", sep = "")
  for (ad in names(mealler)) {
    cat(sprintf("  - %-22s %5d ayet\n", ad, nrow(mealler[[ad]])))
  }
  cat("\nOlusturulan dosya: ", hedef, "\n", sep = "")
  cat("Boyut: ", round(file.size(hedef) / 1024 / 1024, 2), " MB\n", sep = "")
  cat("\nArtik sunucuya yuklerken 'mealler' klasorunu gondermeniz gerekmez;\n")
  cat("uygulama meal klasoru bos oldugunda bu dosyayi kullanir.\n")
})
