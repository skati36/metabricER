#' Predict oestrogen receptor (ER) status
#'
#' Applies the pre-trained XGBoost classifier bundled with this package to a
#' data frame of METABRIC features and returns predicted ER status.
#'
#' @param new_data A data frame with one row per patient and the columns
#'   listed by [model_info()]. Extra columns are ignored.
#' @param type Character string. `"class"` (the default) returns the predicted
#'   ER status as a factor with levels `"Negative"` and `"Positive"`.
#'   `"prob"` returns the predicted probability of the positive class
#'   (`"Positive"`, i.e. ER-positive).
#' @param threshold A single number between 0 and 1, or `NULL` (the default)
#'   to use the threshold stored in the bundled model. A patient is classified
#'   as `"Positive"` only when the predicted probability is strictly greater
#'   than `threshold`.
#'
#' @return
#' For `type = "class"`, a factor of length `nrow(new_data)` with levels
#' `"Negative"` and `"Positive"`. For `type = "prob"`, a numeric vector of
#' probabilities.
#'
#' @details
#' Categorical features are matched to the factor levels used during training.
#' Values that are missing or not in the training levels are mapped to the
#' first training level, with a warning that reports how many values were
#' changed. Numeric features are coerced to numeric; values that cannot be
#' coerced raise an error. Missing numeric values are passed to XGBoost, which
#' handles them as missing inputs.
#'
#' @examples
#' example_input <- read.csv(system.file("extdata", "example_input.csv",
#'                                       package = "metabricER"))
#' predict_er_status(example_input)
#' predict_er_status(example_input, type = "prob")
#'
#' @seealso [model_info()] for the feature schema used by the model.
#' @export
predict_er_status <- function(new_data,
                              type = c("class", "prob"),
                              threshold = NULL) {
  type <- match.arg(type)
  bundle <- .load_bundle()
  .validate_threshold(threshold)

  new_data <- .validate_new_data(new_data, bundle)
  prepared <- .prepare_features(new_data, bundle)
  prob <- .predict_prob(bundle, prepared)

  if (identical(type, "prob")) {
    return(prob)
  }

  cutoff <- if (is.null(threshold)) bundle$threshold else threshold
  factor(
    ifelse(prob > cutoff, bundle$positive_class, bundle$negative_class),
    levels = c(bundle$negative_class, bundle$positive_class)
  )
}
