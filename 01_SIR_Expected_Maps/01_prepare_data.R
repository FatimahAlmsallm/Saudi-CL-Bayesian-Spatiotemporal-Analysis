source("config/settings.R")
source("R/utilities.R")
n <- read.csv("data/raw/NDVI_DecMar_2014_2025.csv")
t <- read.csv("data/raw/Temperature_DecMar_Mean_2014_2025.csv")
n <- data.frame(Region = region_key(n$Region), Year = n$Year, ndvi = n$DecMar_Mean_NDVI)
t <- data.frame(Region = region_key(t$NAME_1), Year = t$Year,
                temperature = t$Dec_Mar_Mean_Temperature_C)
check_keys(n, c("Region", "Year")); check_keys(t, c("Region", "Year"))
env <- merge(n, t, by = c("Region", "Year"), all = TRUE)
check(nrow(env) == 13 * 12 && !anyNA(env), "Historical covariates must cover 13 regions, 2014-2025.")
check(setequal(env$Year, 2014:2025), "Unexpected historical covariate years.")
if (settings$use_2026_covariates) {
  x <- read.csv("data/raw/NDVI_Temperature_2026.csv")
  x <- data.frame(Region = region_key(x$Region), Year = x$Year,
                  ndvi = x$Mean_NDVI, temperature = x$Mean_Temperature_C)
  check(nrow(x) == 13 && all(x$Year == 2026) && setequal(x$Region, env$Region),
        "2026 covariates do not cover the expected regions.")
  env <- rbind(env, x)
}
check_keys(env, c("Region", "Year"))
check(all(is.finite(env$ndvi)) && all(abs(env$ndvi) <= 1) &&
      all(is.finite(env$temperature)), "Invalid environmental values.")
write_table(env, "data/processed/environment.csv")
all_data <- list()
for (analysis in settings$analyses) {
  d <- read.csv(paste0("data/raw/cases_population_", tolower(analysis), ".csv"))
  d$Region <- region_key(d$Region)
  check_keys(d, c("Region", "Year", "Group"))
  check(!anyNA(d) && all(is.finite(d$Cases)) && all(d$Cases >= 0) &&
        all(d$Cases == round(d$Cases)) && all(is.finite(d$pop) & d$pop > 0),
        "Counts must be nonnegative integers and populations must be positive.")
  groups <- if (analysis == "Age") c("0 < 5", "5 < 10", "10 < 15", "15 < 45", "45+") else c("Female", "Male")
  check(setequal(d$Group, groups), "Unexpected demographic groups.")
  check(setequal(d$Year, 2014:settings$training_end), "Case years do not match settings.")
  check(nrow(d) == 13 * length(unique(d$Year)) * length(groups), "Incomplete case/population panel.")
  d <- join_environment(d, env)
  write_table(d, paste0("data/processed/", tolower(analysis), ".csv"))
  all_data[[analysis]] <- aggregate(cbind(Cases, pop) ~ Region + Year, d, sum)
}
a <- all_data$Age; b <- all_data$Gender
check(identical(a[c("Region", "Year")], b[c("Region", "Year")]) &&
      all(a$Cases == b$Cases) && max(abs(a$pop - b$pop)) < 1e-5,
      "Age and gender totals disagree.")
message("Data prepared. 2026 covariates included: ", settings$use_2026_covariates)
