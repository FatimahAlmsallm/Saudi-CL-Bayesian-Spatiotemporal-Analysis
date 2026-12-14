export_metrics <- function(fit, prepared, folder) {
  i <- seq_len(prepared$n_train)
  d <- prepared$data[i, ]
  cpo <- fit$cpo$cpo[i]; failure <- fit$cpo$failure[i]
  valid <- is.finite(cpo) & cpo > 0 & cpo <= 1 & is.finite(failure) & failure == 0
  write_table(data.frame(d[c("Region", "Year", "Group", "Cases")],
    CPO = cpo, PIT = fit$cpo$pit[i], failure = failure, usable = valid),
    file.path(folder, "cpo_pit.csv"))
  fv <- fit$summary.fitted.values[i, ]
  mu <- d$E * fv$mean
  # Arithmetic Poisson DIC audit; keep INLA's original result unchanged.
  eta <- fit$summary.linear.predictor$mean[i]
  mean_deviance <- 2 * sum(mu - d$Cases * (log(d$E) + eta) + lgamma(d$Cases + 1))
  plugin_deviance <- -2 * sum(dpois(d$Cases, d$E * exp(eta), log = TRUE))
  audit_dic <- 2 * mean_deviance - plugin_deviance
  dic_difference <- fit$dic$dic - audit_dic
  out <- data.frame(n = length(i), DIC = fit$dic$dic, p_D = fit$dic$p.eff,
    WAIC = fit$waic$waic, p_WAIC = fit$waic$p.eff,
    mean_negative_log_CPO = if (all(valid)) -mean(log(cpo)) else NA_real_,
    CPO_problem_rows = sum(!valid), DIC_from_moments = audit_dic,
    DIC_audit_difference = dic_difference,
    DIC_review = !is.finite(dic_difference) || abs(dic_difference) > 1 + .001 * abs(audit_dic) || fit$dic$p.eff < 0,
    in_sample_MAE = mean(abs(d$Cases - mu)),
    in_sample_RMSE = sqrt(mean((d$Cases - mu)^2)),
    Pearson_statistic = sum((d$Cases - mu)^2 / mu))
  write_table(out, file.path(folder, "fit_metrics.csv"))
  saveRDS(list(dic = fit$dic, waic = fit$waic, cpo = fit$cpo, mlik = fit$mlik),
          file.path(folder, "INLA_criteria_full.rds"))
  # mlik is retained for completeness, not used for ranking: flat intercept prior.
  write_table(data.frame(d, RR_mean = fv$mean, RR_lower95 = fv$`0.025quant`,
    RR_upper95 = fv$`0.975quant`, mean_cases = mu,
    mean_cases_lower95 = d$E * fv$`0.025quant`, mean_cases_upper95 = d$E * fv$`0.975quant`),
    file.path(folder, "fitted_values.csv"))
}
score_predictions <- function(observed, mu, yrep) {
  # Rows = observations, columns = joint posterior draws.
  forecast <- rowMeans(mu)
  lo <- apply(yrep, 1, quantile, .025); hi <- apply(yrep, 1, quantile, .975)
  # CRPS computed from sorted predictive draws, without an M x M matrix.
  m <- ncol(yrep)
  crps <- apply(yrep, 1, function(z) sum((2 * seq_len(m) - m - 1) * sort(z)) / m^2)
  crps <- rowMeans(abs(yrep - observed)) - crps
  logscore <- vapply(seq_along(observed), function(i) {
    z <- dpois(observed[i], mu[i, ], log = TRUE)
    a <- max(z)
    if (!is.finite(a)) return(Inf)
    -(a + log(mean(exp(z - a))))
  }, numeric(1))
  interval_score <- hi - lo + 40 * (lo - observed) * (observed < lo) +
    40 * (observed - hi) * (observed > hi)
  data.frame(observed = observed, predicted = forecast, lower95 = lo, upper95 = hi,
    error = forecast - observed, absolute_error = abs(forecast - observed),
    squared_error = (forecast - observed)^2,
    absolute_percentage_error = ifelse(observed > 0, 100 * abs(forecast - observed) / observed, NA_real_),
    covered95 = observed >= lo & observed <= hi, width95 = hi - lo,
    interval_score95 = interval_score, CRPS = crps, negative_log_score = logscore)
}
