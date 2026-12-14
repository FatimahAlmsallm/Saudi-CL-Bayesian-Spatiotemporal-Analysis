# Export INLA's augmented spatial vector: first n rows = b, next n = u.
# BYM: u is the structured log-risk contribution.
# BYM2: u is standardized; its weighted contribution is sqrt(phi/tau) * u.
export_spatial_effects <- function(fit, prepared, model, folder) {
  n <- length(prepared$regions)
  s <- fit$summary.random$id_space
  check(nrow(s) == 2L * n && identical(as.integer(s$ID), seq_len(2L * n)),
        "Unexpected spatial indexing: expected IDs 1:(2*n). Inspect the fit before exporting.")
  make_table <- function(rows, component, scale) {
    data.frame(Region = prepared$regions, region_id = seq_len(n),
      Model = model, component = component, scale = scale,
      mean = s$mean[rows], sd = s$sd[rows],
      lower95 = s$`0.025quant`[rows], median = s$`0.5quant`[rows],
      upper95 = s$`0.975quant`[rows])
  }
  b <- make_table(seq_len(n), "b", "log_relative_risk")
  u <- make_table(n + seq_len(n), "u",
                  if (model == "BYM2") "standardized_spatial_effect" else "log_relative_risk")
  write_table(b, file.path(folder, "spatial_b.csv"))
  write_table(u, file.path(folder, "spatial_u.csv"))
  if (model == "BYM2") {
    # Preserve dependence between u, phi and tau within each joint draw.
    samples <- INLA::inla.posterior.sample(settings$draws, fit, intern = FALSE,
      seed = settings$seed, num.threads = "1:1")
    weighted <- vapply(samples, function(sample) {
      hp <- sample$hyperpar
      labels <- if (is.null(dim(hp))) names(hp) else rownames(hp)
      precision <- which(grepl("precision", labels, ignore.case = TRUE) &
                         grepl("id_space", labels, fixed = TRUE))
      phi <- which(grepl("phi", labels, ignore.case = TRUE) &
                   grepl("id_space", labels, fixed = TRUE))
      check(length(precision) == 1L && length(phi) == 1L,
            "Cannot uniquely identify BYM2 precision/phi in posterior samples.")
      tau <- as.numeric(hp[precision]); mixing <- as.numeric(hp[phi])
      check(is.finite(tau) && tau > 0 && is.finite(mixing) && mixing >= 0 && mixing <= 1,
            "Invalid native-scale BYM2 hyperparameters.")
      index <- match(paste0("id_space:", n + seq_len(n)), rownames(sample$latent))
      check(!anyNA(index), "Missing standardized spatial-effect draws.")
      as.numeric(sample$latent[index, 1]) * sqrt(mixing / tau)
    }, numeric(n))
    contribution <- data.frame(Region = prepared$regions, region_id = seq_len(n),
      Model = model, component = "weighted_u", scale = "log_relative_risk",
      summary_draws(weighted))
  } else {
    contribution <- u
    contribution$component <- "weighted_u"
  }
  write_table(contribution, file.path(folder, "spatial_u_contribution.csv"))
  writeLines(c(
    "spatial_b.csv: combined regional effect on log-relative-risk scale.",
    "spatial_u.csv: BYM structured contribution; BYM2 standardized spatial effect.",
    "spatial_u_contribution.csv: structured contribution on log-relative-risk scale.",
    "BYM2 contribution = sqrt(phi/tau) * standardized u, computed within joint draws.",
    "All intervals are 95% posterior credible intervals; no exponentiation is applied.",
    "These are regional intercept effects, shared across years and demographic groups.",
    "They do not include the regional time-slope term.",
    "Source: INLA latent-model documentation for bym and bym2."),
    file.path(folder, "spatial_effects_notes.txt"))
}
