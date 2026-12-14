read_graph <- function(regions) {
  check(file.exists("data/spatial/adjacency.csv"), "Run scripts/02_import_graph.R first.")
  W <- as.matrix(read.csv("data/spatial/adjacency.csv", row.names = 1, check.names = FALSE))
  check(setequal(rownames(W), regions) && setequal(colnames(W), regions), "Graph region mismatch.")
  W <- W[regions, regions, drop = FALSE]
  check(all(is.finite(W)) && all(W %in% 0:1) && all(diag(W) == 0) &&
        all(W == t(W)) && all(rowSums(W) > 0), "Invalid adjacency matrix.")
  reached <- 1L
  repeat {
    next_set <- sort(unique(c(reached, which(colSums(W[reached, , drop = FALSE]) > 0))))
    if (identical(next_set, reached)) break
    reached <- next_set
  }
  check(length(reached) == nrow(W), "Disconnected graph: review before fitting.")
  # INLA accepts an adjacency matrix in graph=.
  W
}
prepare_fold <- function(train, test = NULL) {
  # Reference rates and scaling use TRAINING observations only.
  totals <- aggregate(cbind(Cases, pop) ~ Group, train, sum)
  rates <- setNames(totals$Cases / totals$pop, totals$Group)
  check(all(rates > 0), "A group has zero training reference rate.")
  env <- unique(train[c("Region", "Year", "temperature", "ndvi")])
  center <- c(temperature = mean(env$temperature), ndvi = mean(env$ndvi))
  scale <- c(temperature = sd(env$temperature), ndvi = sd(env$ndvi))
  check(all(is.finite(scale) & scale > 0), "Zero covariate standard deviation.")
  levels <- if ("Female" %in% train$Group) c("Female", "Male") else
    c("0 < 5", "5 < 10", "10 < 15", "15 < 45", "45+")
  regions <- sort(unique(train$Region))
  transform_data <- function(d) {
    d$Group <- factor(d$Group, levels = levels)
    d$id_space <- match(d$Region, regions)
    d$id_slope <- d$id_space
    d$time <- d$Year - 2013
    d$z_temperature <- (d$temperature - center["temperature"]) / scale["temperature"]
    d$z_ndvi <- (d$ndvi - center["ndvi"]) / scale["ndvi"]
    d$reference_rate <- unname(rates[as.character(d$Group)])
    d$E <- d$pop * d$reference_rate
    d$SIR <- d$Cases / d$E
    check(!anyNA(d[c("Group", "id_space", "E")]), "New group or region in predictions.")
    d
  }
  d <- transform_data(train)
  n_train <- nrow(d)
  truth <- NULL
  if (!is.null(test)) {
    truth <- test$Cases
    test$Cases <- NA_real_
    d <- rbind(d, transform_data(test))
  }
  list(data = d, n_train = n_train, truth = truth, rates = rates,
       center = center, scale = scale, regions = regions)
}
fit_model <- function(prepared, model, folder) {
  dir.create(folder, recursive = TRUE, showWarnings = FALSE)
  d <- prepared$data
  graph <- read_graph(prepared$regions)
  slope_prior <- list(prec = list(prior = "loggamma", param = c(1, .00005)))
  if (model == "BYM") {
    spatial_prior <- list(prec.unstruct = list(prior = "loggamma", param = c(1, .0005)),
                          prec.spatial = list(prior = "loggamma", param = c(1, .0005)))
    formula <- Cases ~ Group + z_temperature + z_ndvi + time +
      f(id_space, model = "bym", graph = graph, scale.model = FALSE,
        constr = TRUE, hyper = spatial_prior) +
      f(id_slope, time, model = "iid", constr = FALSE, hyper = slope_prior)
  } else {
    spatial_prior <- list(prec = list(prior = "pc.prec", param = c(1, .01)),
                          phi = list(prior = "pc", param = c(.5, .5)))
    formula <- Cases ~ Group + z_temperature + z_ndvi + time +
      f(id_space, model = "bym2", graph = graph, scale.model = TRUE,
        constr = TRUE, hyper = spatial_prior) +
      f(id_slope, time, model = "iid", constr = FALSE, hyper = slope_prior)
  }
  # Retain the earlier scripts' priors, including the flat intercept prior.
  fixed_prior <- list(mean = 0, prec = .001, mean.intercept = 0, prec.intercept = 0)
  writeLines(deparse(formula), file.path(folder, "formula.txt"))
  dput(list(spatial = spatial_prior, slope = slope_prior, fixed = fixed_prior),
       file = file.path(folder, "priors.R"))
  warnings <- character()
  fit <- withCallingHandlers(
    INLA::inla(formula, family = "poisson", data = d, E = E,
      control.fixed = fixed_prior,
      control.predictor = list(compute = TRUE, link = 1),
      control.compute = list(dic = TRUE, waic = TRUE, cpo = TRUE, config = TRUE),
      control.inla = list(strategy = "laplace", npoints = 21, int.strategy = "ccd"),
      num.threads = settings$threads, verbose = FALSE),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      if (grepl("expanded to NULL|Move on with default values", conditionMessage(w)))
        stop("INLA argument evaluation failed: ", conditionMessage(w))
    })
  writeLines(if (length(warnings)) warnings else "No R warnings captured.", file.path(folder, "warnings.txt"))
  saveRDS(fit, file.path(folder, "fit_before_cpo.rds"))
  if (settings$repair_cpo && any(fit$cpo$failure > 0, na.rm = TRUE)) {
    fit <- INLA::inla.cpo(fit)
  }
  saveRDS(fit, file.path(folder, "fit.rds"))
  saveRDS(prepared, file.path(folder, "preprocessing.rds"))
  write_table(d, file.path(folder, "model_data.csv"))
  write_table(data.frame(term = rownames(fit$summary.fixed), fit$summary.fixed), file.path(folder, "fixed_effects.csv"))
  write_table(data.frame(parameter = rownames(fit$summary.hyperpar), fit$summary.hyperpar), file.path(folder, "hyperparameters.csv"))
  for (term in names(fit$summary.random))
    write_table(fit$summary.random[[term]], file.path(folder, paste0("random_", term, ".csv")))
  capture.output(sessionInfo(), file = file.path(folder, "session_info.txt"))
  capture.output(summary(fit), file = file.path(folder, "model_summary.txt"))
  export_metrics(fit, prepared, folder)
  export_spatial_effects(fit, prepared, model, folder)
  fit
}
