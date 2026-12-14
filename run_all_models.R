# Run 00_install_packages.R once and edit config/settings.R first.

source("01_SIR_Expected_Maps/01_prepare_data.R")
source("01_SIR_Expected_Maps/02_compute_expected_SIR.R")

if (!file.exists("data/spatial/adjacency.csv")) {
  source("config/import_original_graph.R")
}

source("02_BYM/fit_BYM.R")
source("03_BYM2/fit_BYM2.R")
source("04_Model_Comparison/compare_BYM_BYM2.R")

