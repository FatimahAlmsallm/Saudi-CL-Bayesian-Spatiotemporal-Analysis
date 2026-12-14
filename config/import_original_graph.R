# Import your original spatial graph. No adjacency is guessed from region names.
source("config/settings.R")
source("R/utilities.R")
check(file.exists(settings$prepared_file),
      "Set settings$prepared_file to your existing leishmaniasis_prepared.rds.")
p <- readRDS(settings$prepared_file)
W <- p$W
lookup <- p$region_lookup[order(p$region_lookup$region_id), ]
check(identical(rownames(W), as.character(lookup$Region)) &&
      identical(colnames(W), as.character(lookup$Region)), "Graph labels/order mismatch.")
if (!is.null(p$neighbours)) {
  W2 <- spdep::nb2mat(p$neighbours, style = "B", zero.policy = TRUE)
  check(isTRUE(all.equal(W, W2, check.attributes = FALSE, tolerance = 0)),
        "Saved neighbours and W disagree.")
}
rownames(W) <- colnames(W) <- region_key(lookup$Region)
write_table(data.frame(Region = rownames(W), W, check.names = FALSE), "data/spatial/adjacency.csv")
message("Original graph imported. Subsequent runs use adjacency.csv.")
