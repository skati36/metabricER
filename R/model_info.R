#' Describe the bundled prediction model
#'
#' Returns the metadata stored with the pre-trained model: the prediction
#' target, the required features and their types, the class labels and the
#' decision threshold. This is useful for documenting an analysis and for
#' checking that a new data frame contains the required columns.
#'
#' @return A named list with elements `target`, `features`, `feature_types`,
#'   `feature_levels`, `positive_class`, `negative_class`, `threshold`,
#'   `model_type`, `trained_on`, `created` and `versions`.
#'
#' @examples
#' info <- model_info()
#' info$target
#' head(info$features)
#'
#' @export
model_info <- function() {
  bundle <- .load_bundle()
  feature_types <- ifelse(
    bundle$features %in% names(bundle$xlev),
    "factor",
    "numeric"
  )
  names(feature_types) <- bundle$features

  list(
    target = bundle$target,
    features = bundle$features,
    feature_types = feature_types,
    feature_levels = bundle$xlev,
    positive_class = bundle$positive_class,
    negative_class = bundle$negative_class,
    threshold = bundle$threshold,
    model_type = bundle$model_type,
    trained_on = if (is.null(bundle$trained_on)) NA_character_ else bundle$trained_on,
    created = if (is.null(bundle$created)) NA_character_ else bundle$created,
    versions = if (is.null(bundle$versions)) list() else bundle$versions
  )
}
