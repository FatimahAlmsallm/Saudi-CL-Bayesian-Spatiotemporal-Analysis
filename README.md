# Bayesian Spatio-Temporal Modeling of Cutaneous Leishmaniasis Risk in Saudi Arabia

This repository contains R code for Bayesian spatio-temporal modeling of cutaneous leishmaniasis (CL) risk across the 13 administrative regions of Saudi Arabia. The study covers 2014–2024 and provides model-based relative risk predictions for 2025–2026.

The analysis integrates epidemiological, population, and Earth observation data. Bayesian Poisson models are fitted using Integrated Nested Laplace Approximation (INLA), with classical Besag–York–Mollié (BYM) and BYM2 spatial specifications. Separate age- and sex-stratified analyses are performed, alongside historical rolling-origin cross-validation.

## Repository Structure

| Directory | Description |
|---|---|
| `01_SIR_Expected_Maps/` | Data preparation and calculation of expected cases and standardized incidence ratios (SIRs). |
| `02_BYM/` | Classical BYM model fitting. |
| `03_BYM2/` | BYM2 model fitting. |
| `04_Model_Comparison/` | Model diagnostics and comparison, including DIC, WAIC, and CPO. |
| `05_Cross_Validation/` | Rolling-origin cross-validation using MAE, RMSE, and CRPS. |
| `06_Predictions/` | Posterior prediction and future prediction scenarios. |
| `R/` | Shared functions for model specification, Bayesian inference, predictive evaluation, and data processing. |
| `config/` | Model settings and configuration. |
| `data/raw/` | Reported CL cases and environmental covariates. |
| `data/spatial/` | Spatial adjacency information for the 13 administrative regions. |

## Data Sources

### Cutaneous Leishmaniasis Cases

Reported CL case data were obtained from the publicly available statistical yearbooks of the Saudi Ministry of Health (MOH).

The repository includes two datasets covering 2014–2024:

- `CL_cases_MOH_by_age_2014_2024.csv`: Reported cases by region, year, and age group.
- `CL_cases_MOH_by_gender_2014_2024.csv`: Reported cases by region, year, and sex.

The original age categories are retained in the shared dataset. For the statistical analysis, the age categories were aggregated into five groups: 0–4, 5–9, 10–14, 15–44, and ≥45 years.

### Population Data

Population data were provided by the General Authority for Statistics (GASTAT) upon request.

These data are not included in this repository due to access restrictions. Population denominators are required to calculate expected case counts and fit the Bayesian relative risk models.

### Environmental Data

The analysis incorporates two environmental variables:

- **Temperature:** ERA5-Land reanalysis data from the Copernicus Climate Data Store.
- **Normalized Difference Vegetation Index (NDVI):** MODIS/Terra MOD13Q1 Version 6.1 data accessed through Google Earth Engine.

Environmental covariates were summarized at the administrative-region level using a four-month window extending from December of the preceding year to March of the corresponding year. The same data sources and processing approach were used for the environmental covariates for 2025 and 2026.

### Data Attribution

Reported cutaneous leishmaniasis case data were compiled and reorganized from the Saudi Ministry of Health Statistical Yearbooks (2014–2024).

Temperature datasets contain modified Copernicus Climate Change Service information. Neither the European Commission nor ECMWF is responsible for any use of these data.

NDVI data were derived from the NASA MODIS/Terra MOD13Q1 Version 6.1 product, accessed through Google Earth Engine.

**Original data sources:**

- [Saudi Ministry of Health Statistical Yearbooks](https://www.moh.gov.sa/en/ministry/statistics/book/pages/default.aspx)
- [Copernicus ERA5-Land](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-land-monthly-means)
- [MODIS/Terra MOD13Q1 V6.1](https://doi.org/10.5067/MODIS/MOD13Q1.061)

## Statistical Analysis

The analysis includes:

1. Calculation of expected cases and standardized incidence ratios (SIRs).
2. Bayesian Poisson regression with spatial and temporal random effects.
3. Comparison of classical BYM and BYM2 spatial model specifications.
4. Historical rolling-origin cross-validation with prediction horizons of one to three years, evaluating 2022–2024 for the one-year horizon, 2023–2024 for the two-year horizon, and 2024 for the three-year horizon.
5. Posterior estimation of relative risk and spatial effects.
6. Model-based relative risk prediction for 2025–2026.

The selected prediction scenario for the manuscript is `mean_change__mean_growth`.

## Running the Analysis

The analysis is implemented in R using the R-INLA package.

To run the scripts locally:

1. Open `Leishmaniasis.Rproj` in RStudio.
2. Install the required packages using `00_install_packages.R`.
3. Prepare the required local case-population input files using authorized population data.
4. Review the paths and parameters in `config/settings.R`.
5. Run the analysis scripts in the order described in the repository structure, or use `run_all.R` where the required dependencies are available.

The published MOH case datasets are provided separately from the restricted population data. Full execution requires locally prepared case-population files and access to the necessary population denominators.

## Code and Data Availability

This repository provides R scripts for data preparation, Bayesian spatial and spatio-temporal modeling, model comparison, cross-validation, and prediction.

Reported CL case datasets and selected environmental covariates are included. Population data obtained from the General Authority for Statistics (GASTAT) are not publicly available through this repository due to access restrictions. Reproducing the analyses requires access to these data.

## Software

The analysis was conducted using R, primarily with the R-INLA package for Bayesian inference. Additional R packages are specified in `00_install_packages.R`.
