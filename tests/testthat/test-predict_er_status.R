example_input <- function() {
  read.csv(system.file("extdata", "example_input.csv", package = "metabricER"))
}

example_expected <- function() {
  read.csv(system.file("extdata", "example_output.csv", package = "metabricER"))
}

test_that("reproduces the reference example exactly", {
  out <- predict_er_status(example_input())
  expected <- example_expected()

  expect_s3_class(out, "factor")
  expect_identical(as.character(out), expected$pred_class)
  expect_equal(
    predict_er_status(example_input(), type = "prob"),
    expected$pred_prob,
    tolerance = 1e-4
  )
})

test_that("returns a factor of the right length and levels", {
  input <- example_input()
  out <- predict_er_status(input)

  expect_length(out, nrow(input))
  expect_false(anyNA(out))
  expect_setequal(levels(out), c("Negative", "Positive"))
})

test_that("probabilities are numeric and inside [0, 1]", {
  prob <- predict_er_status(example_input(), type = "prob")

  expect_type(prob, "double")
  expect_length(prob, nrow(example_input()))
  expect_true(all(prob >= 0 & prob <= 1))
})

test_that("threshold is applied strictly", {
  input <- example_input()
  prob <- predict_er_status(input, type = "prob")

  boundary <- predict_er_status(input, threshold = prob[[1]])
  expect_identical(as.character(boundary[[1]]), "Negative")

  always_negative <- predict_er_status(input, threshold = 1)
  expect_true(all(as.character(always_negative) == "Negative"))
})

test_that("default threshold reproduces the stored cutoff", {
  input <- example_input()
  prob <- predict_er_status(input, type = "prob")
  classes <- predict_er_status(input)

  expected <- ifelse(prob > model_info()$threshold, "Positive", "Negative")
  expect_identical(as.character(classes), expected)
})

test_that("missing columns are reported by name", {
  input <- example_input()
  input$gata3 <- NULL

  expect_error(predict_er_status(input), "gata3")
})

test_that("unseen factor levels are rejected with an informative error", {
  input <- example_input()
  input$cellularity[1] <- "Not a training level"

  expect_error(predict_er_status(input), "not in the training levels")
  expect_error(predict_er_status(input), "Allowed levels")
})

test_that("non-data-frame input is rejected", {
  expect_error(predict_er_status(1:10), "data frame")
  expect_error(predict_er_status(example_input()[0, ]), "at least one row")
})

test_that("non-numeric values in numeric columns are rejected", {
  input <- example_input()
  input$tumor_size[1] <- "not a number"

  expect_error(predict_er_status(input), "must be numeric")
})

test_that("missing numeric values are rejected", {
  input <- example_input()
  input$tumor_size[1] <- NA

  expect_error(predict_er_status(input), "missing value")
})

test_that("missing categorical values are rejected", {
  input <- example_input()
  input$tumor_stage[1] <- NA
  expect_error(predict_er_status(input), "missing value")

  input <- example_input()
  input$cellularity[1] <- ""
  expect_error(predict_er_status(input), "missing value")
})

test_that("explicit Unknown is accepted only where it is a training level", {
  input <- example_input()
  input$tumor_stage[1] <- "Unknown"
  expect_length(predict_er_status(input), nrow(input))

  input <- example_input()
  input$inferred_menopausal_state[1] <- "Unknown"
  expect_error(predict_er_status(input), "not in the training levels")
})

test_that("factor columns are accepted", {
  input <- example_input()
  input$cellularity <- factor(input$cellularity)

  expect_length(predict_er_status(input), nrow(input))
})

test_that("extra columns are ignored", {
  input <- example_input()
  input$patient_id <- seq_len(nrow(input))

  expect_length(predict_er_status(input), nrow(input))
})

test_that("invalid threshold is rejected", {
  expect_error(predict_er_status(example_input(), threshold = 1.5),
               "between 0 and 1")
  expect_error(predict_er_status(example_input(), threshold = c(0.2, 0.8)),
               "between 0 and 1")
})

test_that("model_info exposes the feature schema", {
  info <- model_info()
  input <- example_input()

  expect_true(all(c("target", "features", "threshold") %in% names(info)))
  expect_length(info$features, 66)
  expect_true(all(info$features %in% names(input)))
  expect_identical(info$positive_class, "Positive")
  expect_equal(info$threshold, 0.5)
})
