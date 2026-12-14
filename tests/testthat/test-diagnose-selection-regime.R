selection_regime_fixture <- function(training_errors, testing_errors, ids = seq_along(training_errors)) {
  truth_training <- c(10, 20)
  truth_testing <- c(30, 40)
  predictions <- purrr::map2(training_errors, testing_errors, function(train, test) {
    dplyr::tibble(
      .data_type = rep(c("actual", "training", "testing"),
        c(length(truth_training) + length(truth_testing),
          length(train), length(test))
      ),
      .data_category = ifelse(
        rep(c("actual", "training", "testing"),
          c(length(truth_training) + length(truth_testing),
            length(train), length(test))
        ) == "actual",
        "actual",
        "predicted"
      ),
      .value = c(
        truth_training,
        truth_testing,
        truth_training + train,
        truth_testing + test
      )
    )
  })
  models <- dplyr::tibble(
    .model_id = ids,
    .parsnip_engine = rep("fixture", length(ids)),
    .parsnip_fns = rep("linear_reg", length(ids)),
    pred_wflw = predictions
  )
  class(models) <- c("fst_reg_tbl", class(models))
  models
}

test_that("selection regime compares training error and generalization gap", {
  fit <- selection_regime_fixture(
    list(c(1, -1), c(3, -3), c(10, -10)),
    list(c(4, -4), c(2, -2), c(1, -1)),
    ids = c(10L, 20L, 30L)
  )
  fit$pred_wflw[3] <- list(NULL)

  result <- diagnose_selection_regime(fit)

  expect_identical(result$regime, "gap_dominated")
  expect_false(result$escalate_to_cv)
  expect_identical(result$summary_tbl$.model_id, c(20L, 10L))
  expect_equal(result$summary_tbl$training, c(3, 1))
  expect_equal(result$summary_tbl$testing, c(2, 4))
  expect_equal(result$summary_tbl$gen_gap, c(-1, 3))
})

test_that("near ties escalate and ties preserve input order", {
  fit <- selection_regime_fixture(
    list(c(1, -1), c(5, -5)),
    list(c(2, -2), c(2.01, -2.01)),
    ids = c(20L, 10L)
  )

  result <- diagnose_selection_regime(fit, .tie_tol = 0.02)

  expect_identical(result$regime, "train_error_dominated")
  expect_true(result$escalate_to_cv)
  expect_identical(result$summary_tbl$.model_id, c(20L, 10L))
})

test_that("selection regime validates input and tolerance", {
  fit <- selection_regime_fixture(list(c(1, -1)), list(c(2, -2)))

  expect_error(diagnose_selection_regime(data.frame()), "fast_regression")
  expect_error(diagnose_selection_regime(fit, .tie_tol = -1), "`.tie_tol`")

  fit$pred_wflw <- list(NULL)
  expect_error(diagnose_selection_regime(fit), "No usable")
})

test_that("extract_wflw_pred selects non-contiguous model IDs", {
  fit <- selection_regime_fixture(
    list(c(1, -1), c(2, -2), c(3, -3)),
    list(c(4, -4), c(5, -5), c(6, -6)),
    ids = c(5L, 9L, 12L)
  )
  fit$pred_wflw[2] <- list(NULL)

  result <- extract_wflw_pred(fit, .model_id = c(5L, 12L))

  expect_identical(sort(unique(result$.model_id)), c(5L, 12L))
  expect_equal(nrow(result), 2L * 8L)
})

test_that("selection regime keeps finite RMSE values near the numeric limit", {
  magnitude <- 1e200
  fit <- selection_regime_fixture(
    list(c(magnitude, -magnitude)),
    list(c(magnitude, -magnitude))
  )

  result <- diagnose_selection_regime(fit)

  expect_identical(result$regime, "train_error_dominated")
  expect_equal(result$summary_tbl$training, magnitude)
  expect_equal(result$summary_tbl$testing, magnitude)
  expect_equal(result$summary_tbl$gen_gap, 0)
})

test_that("selection regime compares variances without overflow", {
  magnitude <- 1e200
  fit <- selection_regime_fixture(
    list(c(0, magnitude), c(0, 0)),
    list(c(0, 0), c(0, magnitude))
  )

  result <- diagnose_selection_regime(fit)

  expect_identical(result$regime, "gap_dominated")
})

test_that("selection regime rejects unrepresentable residual subtraction", {
  magnitude <- .Machine$double.xmax
  fit <- selection_regime_fixture(list(c(0, 0)), list(c(0, 0)))
  predictions <- fit$pred_wflw[[1L]]
  predictions$.value[predictions$.data_type == "actual"] <- c(-magnitude, 0, 0, 0)
  predictions$.value[predictions$.data_type == "training"] <- c(magnitude, 0)
  fit$pred_wflw[[1L]] <- predictions

  expect_error(diagnose_selection_regime(fit), "Residual subtraction")
})
