# Refresh the copy of the IMF's list of data flows that imf_dataflows() falls
# back on. Run from the package root before each release:
# Rscript data-raw/dataflows.R
pkgload::load_all(quiet = TRUE)
flows <- imf_dataflows(refresh = TRUE)
stopifnot(nrow(flows) > 150L, !anyNA(flows))
saveRDS(flows[order(flows$id), ], "inst/extdata/dataflows.rds", version = 2)
