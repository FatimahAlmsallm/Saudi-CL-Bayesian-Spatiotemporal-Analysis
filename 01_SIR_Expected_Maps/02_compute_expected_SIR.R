# Does not fit a model and does not require INLA.
source("config/settings.R")
source("R/utilities.R")
for (analysis in settings$analyses) {
  d <- read.csv(paste0("data/raw/cases_population_", tolower(analysis), ".csv"))
  d$Region <- region_key(d$Region)
  d <- d[d$Year >= 2014 & d$Year <= settings$training_end, ]
  check_keys(d, c("Region", "Year", "Group"))
  check(!anyNA(d) && all(is.finite(d$Cases) & d$Cases >= 0) &&
        all(d$Cases == round(d$Cases)) && all(is.finite(d$pop) & d$pop > 0),
        "Invalid counts/populations.")
  # Separate reference incidence for each age/gender group.
  totals <- aggregate(cbind(Cases, pop) ~ Group, d, sum)
  totals$reference_rate <- totals$Cases / totals$pop
  check(all(totals$reference_rate > 0), "A group has zero reference incidence.")
  d <- merge(d, totals[c("Group", "reference_rate")], by = "Group", all.x = TRUE)
  d$E <- d$pop * d$reference_rate
  d$SIR <- d$Cases / d$E
  d <- d[order(d$Region, d$Year, d$Group), ]
  folder <- file.path("results/01_SIR_Expected_Maps", analysis)
  write_table(totals, file.path(folder, "reference_rates.csv"))
  write_table(d, file.path(folder, "observed_expected_SIR.csv"))
  # Regional/year totals use sum(O)/sum(E), never average group SIRs.
  regional <- aggregate(cbind(Cases, E, pop) ~ Region + Year, d, sum)
  regional$SIR <- regional$Cases / regional$E
  write_table(regional, file.path(folder, "region_year_SIR.csv"))
  message("Saved Expected Cases and SIR for ", analysis)
}
