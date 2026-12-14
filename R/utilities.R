check <- function(ok, message) {
  if (!isTRUE(ok)) stop(message, call. = FALSE)
}
write_table <- function(x, file) {
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  write.csv(x, file, row.names = FALSE, na = "")
}
region_key <- function(x) {
  # Explicit aliases include every label in the supplied files.
  x <- gsub("Ḥaʼil", "Hail", x, fixed = TRUE)
  x <- gsub("Ash-Sharqīyah", "Eastern", x, fixed = TRUE)
  z <- tolower(iconv(x, to = "ASCII//TRANSLIT"))
  z <- gsub("[^a-z]", "", z)
  z <- sub("region$", "", z)
  aliases <- list(
    bahah = c("albahah", "albaha", "bahah"),
    jawf = c("aljawf", "aljouf", "jawf"),
    qassim = c("alqassim", "qassim"), asir = c("asir", "aseer"),
    eastern = c("eastern", "easternprovince", "ashsharqiyah"),
    hail = c("hail", "hayel"), jazan = c("jazan", "jizan"),
    madinah = c("almadinah", "madinah"), makkah = "makkah",
    najran = "najran", northern = c("northern", "northernborders", "alhududashshamaliyah"),
    riyadh = c("riyadh", "arriyad"), tabuk = "tabuk")
  out <- rep(NA_character_, length(z))
  for (key in names(aliases)) out[z %in% aliases[[key]]] <- key
  check(!anyNA(out), paste("Unknown region:", paste(unique(x[is.na(out)]), collapse = ", ")))
  out
}
check_keys <- function(d, keys) {
  check(!anyNA(d[keys]), "Missing join keys.")
  check(!anyDuplicated(d[keys]), paste("Duplicate keys:", paste(keys, collapse = ", ")))
}
join_environment <- function(d, env) {
  check_keys(env, c("Region", "Year"))
  out <- merge(d, env, by = c("Region", "Year"), all.x = TRUE, sort = FALSE)
  check(nrow(out) == nrow(d) && !anyNA(out[c("temperature", "ndvi")]),
        "Incomplete environment join. No missing rows may be dropped.")
  out[order(out$Region, out$Year, out$Group), ]
}
summary_draws <- function(x) {
  q <- t(apply(x, 1, quantile, probs = c(.025, .5, .975)))
  data.frame(mean = rowMeans(x), sd = apply(x, 1, sd),
             lower95 = q[, 1], median = q[, 2], upper95 = q[, 3])
}
read_inputs <- function() {
  list(environment = read.csv("data/processed/environment.csv"),
       Age = read.csv("data/processed/age.csv"),
       Gender = read.csv("data/processed/gender.csv"))
}

record_run <- function(run) {
  # Keep the exact code, settings and input checksums alongside each run.
  dir.create(file.path(run, "code"), recursive = TRUE, showWarnings = FALSE)
for (folder in c("R", "config", "01_SIR_Expected_Maps", "02_BYM", "03_BYM2",
                 "04_Model_Comparison", "05_Cross_Validation", "06_Predictions")) {
    file.copy(folder, file.path(run, "code"), recursive = TRUE)
  }
  files <- c(list.files("data/raw", full.names = TRUE),
             list.files("data/processed", full.names = TRUE),
             list.files("data/spatial", full.names = TRUE))
  write_table(data.frame(file = files, md5 = unname(tools::md5sum(files))),
              file.path(run, "input_checksums.csv"))
  capture.output(sessionInfo(), file = file.path(run, "session_info.txt"))
}
