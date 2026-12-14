sample_latent <- function(fit) {
  samples <- INLA::inla.posterior.sample(settings$draws, fit, seed = settings$seed,
                                        num.threads = "1:1")
  x <- do.call(cbind, lapply(samples, function(s) s$latent[, 1]))
  rownames(x) <- rownames(samples[[1]]$latent)
  x
}
latent_rows <- function(draws, labels) {
  j <- match(labels, rownames(draws))
  check(!anyNA(j), paste("Missing posterior rows:", paste(labels[is.na(j)], collapse = ", ")))
  draws[j, , drop = FALSE]
}
make_predictions <- function(eta, d, folder) {
  rr <- exp(eta)
  mu <- rr * d$E
  check(all(is.finite(mu) & mu > 0), "Non-finite predicted means.")
  set.seed(settings$seed + 1L)
  yrep <- matrix(rpois(length(mu), as.vector(mu)), nrow = nrow(mu))
  dir.create(folder, recursive = TRUE, showWarnings = FALSE)
  metrics <- list(RR = rr, rate_per_100000 = rr * d$reference_rate * 1e5,
                  mean_cases = mu, predictive_cases = yrep)
  rows <- list()
  for (metric in names(metrics)) {
    rows[[metric]] <- data.frame(d[c("Region", "Year", "Group")], metric = metric,
                                 summary_draws(metrics[[metric]]))
  }
  write_table(do.call(rbind, rows), file.path(folder, "predictions.csv"))
  # Sum within each draw; never sum marginal interval endpoints.
  totals <- list()
  for (year in sort(unique(d$Year))) {
    idx <- which(d$Year == year)
    for (metric in c("mean_cases", "predictive_cases")) {
      z <- matrix(colSums(metrics[[metric]][idx, , drop = FALSE]), nrow = 1)
      totals[[length(totals) + 1L]] <- data.frame(Year = year, metric = metric, summary_draws(z))
    }
  }
  write_table(do.call(rbind, totals), file.path(folder, "national_counts.csv"))
  if (settings$save_draws) saveRDS(list(mu = mu, yrep = yrep), file.path(folder, "draws.rds"))
  list(mu = mu, yrep = yrep)
}
project_series <- function(year, value, target, method) {
  o <- order(year); year <- year[o]; value <- value[o]
  check(all(diff(year) == 1), "Projection input has missing years.")
  h <- target - max(year)
  change <- diff(value)
  if (method == "fixed") return(rep(tail(value, 1), length(target)))
  if (method == "mean_change") return(tail(value, 1) + h * mean(change))
  if (method == "median_change") return(tail(value, 1) + h * median(change))
  growth <- change / head(value, -1)
  g <- if (method == "mean_growth") mean(growth) else median(growth)
  tail(value, 1) * (1 + g)^h
}
future_inputs <- function(history, environment, years, env_method, pop_method) {
  out <- list()
  for (region in sort(unique(history$Region))) {
    e <- environment[environment$Region == region, ]
    h <- history[history$Region == region, ]
    totals <- aggregate(pop ~ Year, h, sum)
    total_future <- project_series(totals$Year, totals$pop, years, pop_method)
    raw <- sapply(sort(unique(h$Group)), function(group) {
      x <- h[h$Group == group, ]
      project_series(x$Year, x$pop, years, pop_method)
    })
    check(all(is.finite(raw) & raw > 0) && all(total_future > 0), "Nonpositive population scenario.")
    # Reconcile independently projected groups to the regional total.
    raw <- raw / rowSums(raw) * total_future
    for (j in seq_along(years)) {
      year <- years[j]
      at <- match(year, e$Year)
      temp <- if (!is.na(at)) e$temperature[at] else project_series(e$Year, e$temperature, year, env_method)
      ndvi <- if (!is.na(at)) e$ndvi[at] else project_series(e$Year, e$ndvi, year, env_method)
      check(is.finite(ndvi) && abs(ndvi) <= 1, "NDVI projection outside [-1,1]; revise scenario.")
      out[[length(out) + 1L]] <- data.frame(Region = region, Year = year,
        Group = colnames(raw), pop = raw[j, ], temperature = temp, ndvi = ndvi)
    }
  }
  do.call(rbind, out)
}
forecast_eta <- function(draws, prepared, future) {
  d <- prepared$data
  baseline <- d[d$Year == max(d$Year), ]
  key <- function(x) paste(x$Region, x$Group, sep = "|")
  b <- match(key(future), key(baseline))
  check(!anyNA(b), "Future group not found in baseline.")
  row <- match(key(baseline[b, ]), key(d[d$Year == max(d$Year), ]))
  base_indices <- which(d$Year == max(d$Year))[row]
  eta <- latent_rows(draws, paste0("Predictor:", base_indices))
  slope <- latent_rows(draws, paste0("id_slope:", baseline$id_slope[b]))
  beta_time <- latent_rows(draws, "time:1")
  beta_temp <- latent_rows(draws, "z_temperature:1")
  beta_ndvi <- latent_rows(draws, "z_ndvi:1")
  dt <- future$Year - max(d$Year)
  xt <- (future$temperature - baseline$temperature[b]) / prepared$scale["temperature"]
  xn <- (future$ndvi - baseline$ndvi[b]) / prepared$scale["ndvi"]
  eta + dt * slope + outer(dt, beta_time[1, ]) +
    outer(xt, beta_temp[1, ]) + outer(xn, beta_ndvi[1, ])
}
