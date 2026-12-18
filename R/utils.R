# Internal helpers ---------------------------------------------------------
#
# These functions are not exported. They load and validate the bundled model
# once per session, validate user input with informative error messages, and
# apply the preprocessing stored alongside the model.

.bundle_cache <- new.env(parent = emptyenv())

.load_bundle <- function() {
  if (!is.null(.bundle_cache$bundle)) {
    return(.bundle_cache$bundle)
  }

  path <- system.file("extdata", "model_bundle.rds",
                      package = "metabricER", mustWork = TRUE)
  bundle <- readRDS(path)
  .validate_bundle(bundle)
  bundle$model <- xgboost::xgb.load.raw(bundle$model_raw)

  .bundle_cache$bundle <- bundle
  bundle
}

.validate_bundle <- function(bundle) {
  required <- c(
    "model_raw", "model_type", "genes", "clinical", "features", "xlev",
    "design_cols", "center", "scale", "threshold", "positive_class",
    "negative_class", "target"
  )
  missing_components <- setdiff(required, names(bundle))

  if (length(missing_components) > 0) {
    stop("The bundled model is malformed; missing components: ",
         paste(missing_components, collapse = ", "), ".", call. = FALSE)
  }

  if (!is.raw(bundle$model_raw) || length(bundle$model_raw) == 0L) {
    stop("The bundled model does not contain serialized XGBoost bytes.",
         call. = FALSE)
  }

  if (!identical(bundle$model_type, "xgboost")) {
    stop("Unsupported model type in the bundled model: ",
         bundle$model_type, ".", call. = FALSE)
  }

  if (length(bundle$design_cols) != length(bundle$center) ||
      length(bundle$center) != length(bundle$scale)) {
    stop("The bundled model has inconsistent design-matrix parameters.",
         call. = FALSE)
  }

  invisible(TRUE)
}

.validate_threshold <- function(threshold) {
  if (is.null(threshold)) {
    return(invisible(NULL))
  }

  valid <- is.numeric(threshold) &&
    length(threshold) == 1L &&
    !is.na(threshold) &&
    threshold >= 0 &&
    threshold <= 1

  if (!valid) {
    stop("`threshold` must be a single number between 0 and 1, or NULL.",
         call. = FALSE)
  }

  invisible(NULL)
}

.validate_new_data <- function(new_data, bundle) {
  if (!is.data.frame(new_data)) {
    stop("`new_data` must be a data frame, not an object of class ",
         paste(class(new_data), collapse = "/"), ".", call. = FALSE)
  }

  if (nrow(new_data) == 0L) {
    stop("`new_data` must contain at least one row.", call. = FALSE)
  }

  missing_columns <- setdiff(bundle$features, names(new_data))
  if (length(missing_columns) > 0) {
    stop("`new_data` is missing required column(s): ",
         paste(missing_columns, collapse = ", "),
         ".\nRequired columns: ", paste(bundle$features, collapse = ", "),
         call. = FALSE)
  }

  for (feature in bundle$features) {
    values <- new_data[[feature]]

    if (feature %in% names(bundle$xlev)) {
      allowed <- bundle$xlev[[feature]]
      text <- as.character(values)
      missing <- is.na(text) | text == ""

      if (any(missing)) {
        stop("Column `", feature, "` contains ", sum(missing),
             " missing value(s); complete records are required (no imputation ",
             "is performed at prediction time).", call. = FALSE)
      }

      unknown <- setdiff(unique(text), allowed)
      if (length(unknown) > 0) {
        stop("Column `", feature, "` contains value(s) not in the training ",
             "levels: ", paste(unknown, collapse = ", "),
             ".\nAllowed levels: ", paste(allowed, collapse = ", "),
             call. = FALSE)
      }
    } else {
      if (is.factor(values)) {
        values <- as.character(values)
      }
      converted <- suppressWarnings(as.numeric(values))
      invalid <- is.na(converted) & !is.na(values)

      if (any(invalid)) {
        stop("Column `", feature, "` must be numeric.", call. = FALSE)
      }

      missing <- is.na(converted)
      if (any(missing)) {
        stop("Column `", feature, "` contains ", sum(missing),
             " missing value(s); complete records are required (no imputation ",
             "is performed at prediction time).", call. = FALSE)
      }
    }
  }

  new_data
}

.prepare_features <- function(new_data, bundle) {
  prepared <- new_data[, bundle$features, drop = FALSE]

  for (feature in bundle$features) {
    if (feature %in% names(bundle$xlev)) {
      prepared[[feature]] <- factor(
        as.character(prepared[[feature]]),
        levels = bundle$xlev[[feature]]
      )
    } else {
      values <- prepared[[feature]]
      if (is.factor(values)) {
        values <- as.character(values)
      }
      prepared[[feature]] <- as.numeric(values)
    }
  }

  prepared
}

.predict_prob <- function(bundle, prepared) {
  frame <- stats::model.frame(~ ., data = prepared, na.action = stats::na.pass)
  design <- stats::model.matrix(~ . - 1, data = frame)

  missing_columns <- setdiff(bundle$design_cols, colnames(design))
  if (length(missing_columns) > 0) {
    padding <- matrix(
      0,
      nrow = nrow(design),
      ncol = length(missing_columns),
      dimnames = list(NULL, missing_columns)
    )
    design <- cbind(design, padding)
  }

  design <- design[, bundle$design_cols, drop = FALSE]
  design <- scale(design, center = bundle$center, scale = bundle$scale)

  dmatrix <- xgboost::xgb.DMatrix(as.matrix(design))
  as.numeric(stats::predict(bundle$model, dmatrix))
}
