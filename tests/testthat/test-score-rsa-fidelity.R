rsa_fidelity_fixture <- function() {
  test_features <- dplyr::tibble(
    x = c(0, 0, 0, 1, 1, 1),
    z = c(0, 0, 0, 1, 1, 1)
  )
  truth <- c(0, 0, 0, 1, 1, 1)
  predictions <- list(
    c(0, 0, 0, 1, 1, 1),
    c(0.1, 0.8, 0.2, 0.29, 0.9, 0.25)
  ) |>
    purrr::map(function(.value) {
      dplyr::tibble(
        .data_category = c(
          rep("actual", 8),
          rep("predicted", 2),
          rep("predicted", 6)
        ),
        .data_type = c(
          rep("actual", 8),
          rep("training", 2),
          rep("testing", 6)
        ),
        .value = c(rep(99, 2), truth, rep(99, 2), .value)
      )
    })

  model_tbl <- dplyr::tibble(
    .model_id = c(10L, 20L),
    .parsnip_engine = c("lm", "ranger"),
    .parsnip_fns = c("linear_reg", "linear_reg"),
    pred_wflw = predictions
  )
  class(model_tbl) <- c("fst_reg_tbl", class(model_tbl))
  list(model_tbl = model_tbl, test_features = test_features)
}

test_that("RSA fidelity scores testing predictions against observed sensitivity", {
  fixture <- rsa_fidelity_fixture()

  result <- score_rsa_fidelity(fixture$model_tbl, fixture$test_features)

  expect_s3_class(result, "tbl_df")
  expect_identical(
    names(result),
    c(".model_id", ".model_type", "rsa_l1_error", "test_rmse")
  )
  expect_identical(result$.model_id, c(10L, 20L))
  expect_equal(result$rsa_l1_error, c(0, 4 / 3), tolerance = 1e-12)
  expect_equal(result$test_rmse, c(0, sqrt(1.7666 / 6)), tolerance = 1e-12)
})

test_that("RSA fidelity validates inputs and prediction groups", {
  fixture <- rsa_fidelity_fixture()

  expect_error(
    score_rsa_fidelity(fixture$model_tbl, fixture$test_features, .q = 1),
    "`.q`"
  )
  expect_error(
    score_rsa_fidelity(fixture$model_tbl, data.frame(label = letters[1:6])),
    "numeric feature"
  )
  expect_error(
    score_rsa_fidelity(fixture$model_tbl, fixture$test_features[1:5, ]),
    "rows must match"
  )

  constant_predictions <- fixture$model_tbl
  constant_predictions$pred_wflw <- purrr::map(
    constant_predictions$pred_wflw,
    ~ dplyr::mutate(.x, .value = ifelse(.data_type == "testing", 1, .value))
  )
  expect_error(
    score_rsa_fidelity(constant_predictions, fixture$test_features),
    "both high and low"
  )
})

test_that("RSA fidelity uses RSA error as the tie breaker", {
  fixture <- rsa_fidelity_fixture()
  truth <- c(0, 0, 0, 1, 1, 1)
  make_predictions <- function(.value) {
    dplyr::tibble(
      .data_category = c(
        rep("actual", 8),
        rep("predicted", 2),
        rep("predicted", 6)
      ),
      .data_type = c(
        rep("actual", 8),
        rep("training", 2),
        rep("testing", 6)
      ),
      .value = c(rep(99, 2), truth, rep(99, 2), .value)
    )
  }

  tie_models <- fixture$model_tbl
  tie_models$.model_id <- c(1L, 2L)
  tie_models$pred_wflw <- purrr::map(
    list(
      c(-0.1, -0.2, -0.3, 2.1, 2.2, 2.3),
      c(1.3, 0.2, 1.1, 0.9, 0.7, -0.2)
    ),
    make_predictions
  )

  result <- score_rsa_fidelity(tie_models, fixture$test_features)

  expect_identical(result$.model_id, c(1L, 2L))
  expect_equal(result$test_rmse[[1L]], result$test_rmse[[2L]], tolerance = 1e-12)
  expect_lt(result$rsa_l1_error[[1L]], result$rsa_l1_error[[2L]])
})
