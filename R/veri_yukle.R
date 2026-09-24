# ============================================================
# veri_yukle.R
# Ayet gruplarini (ruku taksimati) ve meal dosyalarini yukler.
# ============================================================

#' Ayet gruplari (ruku) ve sure listesini data/ klasorunden okur.
#'
#' @param data_dir data/ klasorunun yolu
#' @return list(gruplar = data.frame, sureler = data.frame)
#' UTF-8 dosyalarini, sistem yerel ayari (locale) ne olursa olsun
#' guvenli sekilde okuyan yardimci fonksiyon. read.csv'nin fileEncoding
#' parametresi, sistem "C"/"POSIX" yerel ayarindaysa Turkce karakterlerde
#' hataya dusebiliyor; acik baglanti (connection) kullanmak bunu onler.
read_utf8_csv <- function(path) {
  con <- file(path, open = "r", encoding = "UTF-8")
  on.exit(close(con))
  utils::read.csv(con, stringsAsFactors = FALSE)
}

read_ayet_gruplari <- function(data_dir) {
  gruplar <- read_utf8_csv(file.path(data_dir, "ruku_list.csv"))
  sureler <- read_utf8_csv(file.path(data_dir, "surah_list.csv"))
  # Sure secici icin "1. Fatiha" gibi etiketler hazirla
  sureler$etiket <- sprintf("%d. %s", sureler$no, sureler$name_tr)

  # Her grubun kac ayetten olustugunu ve baslangic/bitis global sirasini ekle
  gruplar$ayet_sayisi <- gruplar$end_ayah - gruplar$start_ayah + 1
  gruplar$grup_id <- gruplar$ruku

  list(gruplar = gruplar, sureler = sureler)
}

#' Tek bir Tenzil formatli meal dosyasini ayristirir.
#' Beklenen satir formati: "sure|ayet|metin" ; "#" ile baslayan satirlar yorum kabul edilir.
#'
#' @param path dosya yolu
#' @return data.frame(sure, ayet, metin) ya da basarisizsa NULL
parse_meal_file <- function(path) {
  lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
  # UTF-8 BOM temizligi (bazi Tenzil dosyalarinda bulunabilir)
  if (length(lines) > 0) {
    lines[1] <- sub("^﻿", "", lines[1])
  }

  veri_satirlari <- lines[!grepl("^\\s*#", lines) & trimws(lines) != ""]
  if (length(veri_satirlari) == 0) return(NULL)

  parcalar <- strsplit(veri_satirlari, "|", fixed = TRUE)
  gecerli <- vapply(parcalar, function(p) length(p) >= 3, logical(1))
  parcalar <- parcalar[gecerli]
  if (length(parcalar) == 0) return(NULL)

  sure <- suppressWarnings(as.integer(trimws(vapply(parcalar, `[`, character(1), 1))))
  ayet <- suppressWarnings(as.integer(trimws(vapply(parcalar, `[`, character(1), 2))))
  metin <- vapply(parcalar, function(p) trimws(paste(p[3:length(p)], collapse = "|")), character(1))

  df <- data.frame(sure = sure, ayet = ayet, metin = metin, stringsAsFactors = FALSE)
  df <- df[!is.na(df$sure) & !is.na(df$ayet), ]
  if (nrow(df) == 0) return(NULL)
  df
}

#' Dosya adindan / ilk yorum satirlarindan okunabilir bir meal adi turetir.
meal_goruntu_adi <- function(path) {
  ad <- tools::file_path_sans_ext(basename(path))
  # Bazi Tenzil dosya adlari "tr.diyanet" gibidir; noktalari bosluga cevirip
  # ilk harfleri buyultmek biraz daha okunabilir hale getirir.
  ad <- gsub("[._-]+", " ", ad)
  trimws(ad)
}

#' mealler klasorundeki tum meal dosyalarini okur.
#'
#' @param meal_dir mealler klasorunun yolu
#' @return isimlendirilmis list; her eleman bir data.frame(sure, ayet, metin)
load_all_mealler <- function(meal_dir) {
  sonuc <- list()
  if (!dir.exists(meal_dir)) return(sonuc)

  dosyalar <- list.files(meal_dir, full.names = TRUE, recursive = FALSE)
  dosyalar <- dosyalar[!grepl("^\\.", basename(dosyalar))]
  dosyalar <- dosyalar[!file.info(dosyalar)$isdir]

  for (f in dosyalar) {
    df <- tryCatch(parse_meal_file(f), error = function(e) NULL)
    if (!is.null(df) && nrow(df) > 0) {
      isim <- meal_goruntu_adi(f)
      # Ayni isimde meal varsa dosya adini ekleyerek ayirt et
      if (isim %in% names(sonuc)) {
        isim <- paste0(isim, " (", basename(f), ")")
      }
      sonuc[[isim]] <- df
    }
  }
  sonuc
}

#' Bir ayet grubuna ait ayet listesini dondurur (sure sabit kabul edilir).
grup_ayetleri <- function(grup_satiri) {
  seq.int(grup_satiri$start_ayah, grup_satiri$end_ayah)
}
