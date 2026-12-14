# Complete implementation is in R/model.R; priors are explicit there.
source("R/load_model_functions.R")
inputs <- read_inputs()
run <- file.path("results/03_BYM2", format(Sys.time(), "%Y%m%d_%H%M%S"))
dir.create(run, recursive = TRUE)
saveRDS(settings, file.path(run, "settings.rds"))
# Save the actual inputs and the code used for this run.
for (name in c("R", "config", "03_BYM2")) file.copy(name, run, recursive = TRUE)
for (analysis in settings$analyses) {
  prepared <- prepare_fold(inputs[[analysis]])
  fit <- fit_model(prepared, "BYM2", file.path(run, analysis))
}
writeLines(run, "results/latest_BYM2.txt")
message("Saved BYM2 results: ", run)
