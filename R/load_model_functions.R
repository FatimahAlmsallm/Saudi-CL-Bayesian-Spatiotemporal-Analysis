source("config/settings.R")
source("R/utilities.R")
check(requireNamespace("INLA", quietly = TRUE), "Run 00_install_packages.R first.")
library(INLA)
source("R/metrics.R")
source("R/model.R")
source("R/spatial_exports.R")

source("R/prediction.R")
