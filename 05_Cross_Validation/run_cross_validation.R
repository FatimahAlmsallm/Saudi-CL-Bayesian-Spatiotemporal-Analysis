source("R/load_model_functions.R")
inputs <- read_inputs()
run <- file.path("results/05_Cross_Validation", format(Sys.time(), "%Y%m%d_%H%M%S"))
dir.create(run, recursive = TRUE)
saveRDS(settings, file.path(run, "settings.rds"))
record_run(run)
rows <- list()
for (analysis in settings$analyses) {
  d <- inputs[[analysis]]
  for (origin in settings$cv_origins) {
    train <- d[d$Year <= origin, ]
    test <- d[d$Year %in% (origin + settings$horizons), ]
    check(nrow(test) == 13 * length(unique(d$Group)) * length(settings$horizons),
          "Requested validation years are unavailable.")
    # test retains observed covariates/population. prepare_fold hides only Cases.
    prepared <- prepare_fold(train, test)
    for (model in settings$models) {
      folder <- file.path(run, analysis, model, paste0("train_through_", origin))
      fit <- fit_model(prepared, model, folder)
      draws <- sample_latent(fit)
      idx <- prepared$n_train + seq_len(nrow(test))
      eta <- latent_rows(draws, paste0("Predictor:", idx))
      pred <- make_predictions(eta, prepared$data[idx, ], file.path(folder, "predictions"))
      scores <- data.frame(Analysis = analysis, Model = model, origin = origin,
        horizon = test$Year - origin, test[c("Region", "Year", "Group")],
        score_predictions(test$Cases, pred$mu, pred$yrep))
      write_table(scores, file.path(folder, "scores.csv"))
      rows[[length(rows) + 1L]] <- scores
    }
  }
}
scores <- do.call(rbind, rows)
write_table(scores, file.path(run, "all_scores.csv"))
for (by_group in c(FALSE, TRUE)) {
  keys <- c("Analysis", "Model", "horizon", if (by_group) "Group")
  split_scores <- split(scores, interaction(scores[keys], drop = TRUE))
  summary <- lapply(split_scores, function(x) data.frame(x[1, keys, drop = FALSE],
    n = nrow(x), MAE = mean(x$absolute_error), RMSE = sqrt(mean(x$squared_error)),
    MAPE = if (any(x$observed > 0)) mean(x$absolute_percentage_error, na.rm = TRUE) else NA_real_,
    MAPE_n_used = sum(x$observed > 0), MAPE_n_excluded_zero = sum(x$observed == 0),
    bias = mean(x$error), coverage95 = mean(x$covered95), width95 = mean(x$width95),
    interval_score95 = mean(x$interval_score95), CRPS = mean(x$CRPS),
    negative_log_score = mean(x$negative_log_score)))
  write_table(do.call(rbind, summary), file.path(run,
    if (by_group) "comparison_by_group.csv" else "comparison_by_horizon.csv"))
}
writeLines(run, "results/latest_cv.txt")
