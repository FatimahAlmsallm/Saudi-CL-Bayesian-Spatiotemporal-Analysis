# Open Leishmaniasis.Rproj before running scripts.
settings <- list(
  training_end = 2024L,
  models = c("BYM", "BYM2"),
  cv_origins = 2019:2021,
  horizons = 1:3,
  forecast_years = 2025:2027,
  environment_methods = c("fixed", "mean_change", "median_change"),
  population_methods = c("fixed", "mean_change", "median_change", "mean_growth", "median_growth"),
  save_draws = FALSE,
  analyses = c("Age", "Gender"),
  draws = 4000L, seed = 20261028L, threads = "2:1",
  use_2026_covariates = TRUE,
  repair_cpo = TRUE,
  prepared_file = "data/private/leishmaniasis_prepared.rds",
  # Optional: set this to your 13-region shapefile, GeoPackage or GeoJSON.
  # If unavailable, the map script searches for a suitable sf layer in prepared_file.
  map_file = "data/spatial/regions.geojson",
  map_region_column = "shapeName"
)
