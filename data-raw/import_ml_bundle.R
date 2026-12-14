# Import the ML handoff bundle into the package
#
# Usage (from the package root):
#
#   Rscript data-raw/import_ml_bundle.R "path/to/BIO215_ML_handoff"
#
# The handoff directory must contain model_bundle.rds, example_input.csv and
# example_output.csv. The script converts the source bundle to the metadata
# format used by this package, writes the files shipped in inst/extdata/, and
# regenerates man/figures/importance.png from the booster.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) {
  stop("Usage: Rscript data-raw/import_ml_bundle.R <handoff-directory>")
}
handoff <- args[[1]]

required_files <- c(
  "model_bundle.rds",
  "example_input.csv",
  "example_output.csv"
)
missing_files <- required_files[!file.exists(file.path(handoff, required_files))]
if (length(missing_files) > 0) {
  stop("Missing handoff file(s): ", paste(missing_files, collapse = ", "))
}

source_bundle <- readRDS(file.path(handoff, "model_bundle.rds"))
required_fields <- c("model", "genes", "clinical", "mu", "sd", "cols", "xlev")
missing_fields <- setdiff(required_fields, names(source_bundle))
if (length(missing_fields) > 0) {
  stop("The source bundle is missing: ", paste(missing_fields, collapse = ", "))
}

bundle <- list(
  model_raw = xgboost::xgb.save.raw(source_bundle$model),
  model_type = "xgboost",
  genes = source_bundle$genes,
  clinical = source_bundle$clinical,
  features = c(source_bundle$genes, source_bundle$clinical),
  xlev = source_bundle$xlev,
  design_cols = source_bundle$cols,
  center = source_bundle$mu,
  scale = source_bundle$sd,
  threshold = 0.5,
  positive_class = "Positive",
  negative_class = "Negative",
  target = "Oestrogen receptor (ER) status",
  trained_on = "METABRIC (n = 1,904); stratified 80/20 split, seed 215",
  created = "2026-12-12",
  source = "BIO215_ML_handoff.zip",
  versions = list(R = "4.5.0", xgboost = "3.2.1.1")
)

stopifnot(
  is.raw(bundle$model_raw),
  length(bundle$model_raw) > 0,
  length(bundle$design_cols) == length(bundle$center),
  length(bundle$center) == length(bundle$scale),
  setequal(bundle$features, c(source_bundle$genes, source_bundle$clinical))
)

dir.create("inst/extdata", recursive = TRUE, showWarnings = FALSE)
saveRDS(bundle, file.path("inst", "extdata", "model_bundle.rds"),
        compress = "xz", version = 2)

file.copy(
  file.path(handoff, "example_input.csv"),
  file.path("inst", "extdata", "example_input.csv"),
  overwrite = TRUE
)
file.copy(
  file.path(handoff, "example_output.csv"),
  file.path("inst", "extdata", "example_output.csv"),
  overwrite = TRUE
)

if (requireNamespace("xgboost", quietly = TRUE)) {
  importance <- xgboost::xgb.importance(
    model = source_bundle$model,
    feature_names = bundle$design_cols
  )
  top <- utils::head(as.data.frame(importance), 15)

  dir.create("man/figures", recursive = TRUE, showWarnings = FALSE)
  grDevices::png("man/figures/importance.png",
                 width = 1800, height = 1150, res = 200)
  graphics::par(mar = c(5, 14, 4, 2))
  graphics::barplot(
    rev(top$Gain),
    names.arg = rev(top$Feature),
    horiz = TRUE,
    las = 1,
    col = "#2c7fb8",
    border = NA,
    xlab = "Gain",
    main = "XGBoost feature importance (top 15)"
  )
  grDevices::dev.off()
}

message("Imported model bundle and example data into inst/extdata/.")
