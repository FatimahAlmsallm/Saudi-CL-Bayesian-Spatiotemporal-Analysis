# Read completed fits; no refitting is required.
source("config/settings.R")
source("R/utilities.R")
paths <- list(BYM = readLines("results/latest_BYM.txt", warn = FALSE),
              BYM2 = readLines("results/latest_BYM2.txt", warn = FALSE))
rows <- list()
for (analysis in settings$analyses) {
  inputs <- lapply(paths, function(path) read.csv(file.path(path, analysis, "model_data.csv")))
  # Do not compare fits using different cases, offsets, predictors or row ordering.
  columns <- c("Region", "Year", "Group", "Cases", "pop", "E", "z_temperature", "z_ndvi", "time")
  check(isTRUE(all.equal(inputs$BYM[columns], inputs$BYM2[columns], check.attributes = FALSE)),
        paste("Different fitted data for", analysis, "- compare matched runs only."))
  for (model in names(paths)) {
    row <- read.csv(file.path(paths[[model]], analysis, "fit_metrics.csv"))
    rows[[length(rows) + 1L]] <- data.frame(Analysis = analysis, Model = model, row)
  }
}
d <- do.call(rbind, rows)
d$Delta_DIC <- ave(d$DIC, d$Analysis, FUN = function(x) x - min(x))
d$Delta_WAIC <- ave(d$WAIC, d$Analysis, FUN = function(x) x - min(x))
folder <- file.path("results/04_Model_Comparison", format(Sys.time(), "%Y%m%d_%H%M%S"))
write_table(d, file.path(folder, "BYM_BYM2_comparison.csv"))
writeLines(unlist(paths), file.path(folder, "source_runs.txt"))
print(d)
# Keep scales separate for the information criteria and predictive score.
if (requireNamespace("ggplot2", quietly = TRUE)) {
  for (metric in c("DIC", "WAIC", "mean_negative_log_CPO")) {
    plot <- ggplot2::ggplot(d, ggplot2::aes(x = Model, y = .data[[metric]], fill = Model)) +
      ggplot2::geom_col() + ggplot2::facet_wrap(~Analysis, scales = "free_y") +
      ggplot2::theme_bw() + ggplot2::labs(y = metric, x = NULL)
    ggplot2::ggsave(file.path(folder, paste0(metric, ".png")), plot, width = 8, height = 5, dpi = 200)
  }
}
