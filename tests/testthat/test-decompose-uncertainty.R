uncertainty_fixture <- function(...) {
  predictions <- lapply(list(...), function(testing) {
    if (is.null(testing)) {
      return(NULL)
    }
    dplyr::tibble(
      .data_type = c(rep("actual", 3), "training", rep("testing", 2)),
      .value = c(100, 10, 20, -100, testing)
    )
  })
  models <- dplyr::tibble(
    .model_id = seq_along(predictions) * 10L,
    pred_wflw = predictions
  )
  class(models) <- c("fst_reg_tbl", class(models))
  models
}

test_that("uncertainty is calculated from aligned testing rows", {
  result <- decompose_uncertainty(uncertainty_fixture(c(8, 20), NULL, c(12, 24)))

  expect_equal(result, dplyr::tibble(
    .row_id = 1:2,
    pred_mean = c(10, 22),
    sigma_epistemic = rep(sqrt(8), 2),
    sigma_aleatoric = rep(sqrt(6), 2),
    sigma_total = rep(sqrt(14), 2)
  ))
})

test_that("a single usable workflow only estimates residual uncertainty", {
  result <- decompose_uncertainty(uncertainty_fixture(NULL, c(8, 20)))

  expect_equal(result$pred_mean, c(8, 20))
  expect_equal(result$sigma_aleatoric, rep(sqrt(2), 2))
  expect_identical(result$sigma_epistemic, rep(NA_real_, 2))
  expect_identical(result$sigma_total, rep(NA_real_, 2))
})

test_that("the uncertainty proxies remain accurate across outcome scales", {
  for (magnitude in c(1e-200, 1e154, 1e200)) {
    models <- uncertainty_fixture(rep(-magnitude, 2), rep(magnitude, 2))
    for (i in seq_along(models$pred_wflw)) {
      models$pred_wflw[[i]]$.value[2:3] <- 0
    }
    result <- decompose_uncertainty(models)

    expect_equal(result$sigma_epistemic / magnitude, rep(sqrt(2), 2))
    expect_equal(result$sigma_aleatoric / magnitude, c(1, 1))
    expect_equal(result$sigma_total / magnitude, rep(sqrt(3), 2))
  }
})

test_that("nearby large predictions retain their disagreement", {
  magnitude <- 1e16
  models <- uncertainty_fixture(rep(magnitude, 2), rep(magnitude + 2, 2))

  expect_equal(decompose_uncertainty(models)$sigma_epistemic, rep(sqrt(2), 2))
})

test_that("residuals are scaled before subtracting when the difference overflows", {
  magnitude <- 1e308
  models <- uncertainty_fixture(c(-magnitude, 0))
  models$pred_wflw[[1L]]$.value[2:3] <- c(magnitude, 0)

  expect_equal(decompose_uncertainty(models)$sigma_aleatoric / magnitude, rep(sqrt(2), 2))
})

test_that("uncertainty requires usable predictions for the same testing outcomes", {
  expect_error(decompose_uncertainty(data.frame()), "fast_regression")
  expect_error(decompose_uncertainty(uncertainty_fixture(NULL)), "No usable")

  models <- uncertainty_fixture(c(8, 20), c(12, 24))
  models$pred_wflw[[2]]$.value[2:3] <- c(20, 10)
  expect_error(decompose_uncertainty(models), "same ordered testing outcomes")
})

test_that("uncertainty accepts the output of fast_regression", {
  models <- fast_regression(
    mtcars, recipes::recipe(mpg ~ wt, data = mtcars),
    .parsnip_eng = c("lm", "glm"), .parsnip_fns = "linear_reg"
  )
  result <- decompose_uncertainty(models)
  predictions <- models$pred_wflw[[1]]
  testing <- predictions$.value[predictions$.data_type == "testing"]

  expect_equal(result$pred_mean, testing)
  expect_equal(result$sigma_epistemic, rep(0, length(testing)), tolerance = 1e-10)
})
