# Run once. INLA is installed from its official stable repository.
install.packages(c("spdep", "sf", "ggplot2", "renv"), repos = "https://cloud.r-project.org")
install.packages("INLA", repos = c(INLA = "https://inla.r-inla-download.org/R/stable",
                                   CRAN = "https://cloud.r-project.org"), dependencies = TRUE)
# After a successful run, use renv::init() to record your installed versions.
