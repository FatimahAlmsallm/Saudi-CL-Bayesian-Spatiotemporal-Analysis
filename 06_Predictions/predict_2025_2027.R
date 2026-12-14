source("R/load_model_functions.R")
inputs <- read_inputs()
fit_runs <- list(BYM = readLines("results/latest_BYM.txt", warn = FALSE),
                 BYM2 = readLines("results/latest_BYM2.txt", warn = FALSE))
run <- file.path("results/06_Predictions", format(Sys.time(), "%Y%m%d_%H%M%S"))
dir.create(run, recursive = TRUE)
saveRDS(settings, file.path(run, "settings.rds"))
record_run(run)
# Re-run preparation after changing use_2026_covariates.
check((2026 %in% inputs$environment$Year) == settings$use_2026_covariates,
      "Run 01_prepare_data.R after changing the 2026 setting.")
for (analysis in settings$analyses) {
  for (model in settings$models) {
    fit_run <- fit_runs[[model]]
    folder <- file.path(fit_run, analysis)
    fit <- readRDS(file.path(folder, "fit.rds"))
    prepared <- readRDS(file.path(folder, "preprocessing.rds"))
    # Never combine a saved fit with edited historical inputs.
    old <- prepared$data[c("Region", "Year", "Group", "Cases", "pop", "temperature", "ndvi")]
    old$Group <- as.character(old$Group)
    check(isTRUE(all.equal(old, inputs[[analysis]][names(old)], check.attributes = FALSE)),
          "Historical inputs changed: refit before predicting.")
    draws <- sample_latent(fit)
    for (em in settings$environment_methods) for (pm in settings$population_methods) {
      future <- future_inputs(inputs[[analysis]], inputs$environment,
                              settings$forecast_years, em, pm)
      future$reference_rate <- unname(prepared$rates[future$Group])
      future$E <- future$pop * future$reference_rate
      eta <- forecast_eta(draws, prepared, future)
      dest <- file.path(run, analysis, model, paste(em, pm, sep = "__"))
      make_predictions(eta, future, dest)
      write_table(future, file.path(dest, "scenario_inputs.csv"))
      writeLines(c(paste("Fit:", fit_run), paste("Environment:", em), paste("Population:", pm),
        paste("Supplied environmental years through:", max(inputs$environment$Year)),
        "Available environmental years are used directly; method projects missing future years.",
        "Population is projected from the last training year.",
        "Intervals condition on deterministic future inputs and fixed reference rates."),
        file.path(dest, "scenario.txt"))
    }
  }
}
writeLines(run, "results/latest_prediction.txt")
