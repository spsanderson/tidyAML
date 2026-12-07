rpc_fixture <- function() {
  withr::with_seed(288L, {
    x1 <- stats::rnorm(80)
    x2 <- stats::rnorm(80)
    y <- 2 * x1 - x2 + stats::rnorm(80, sd = 0.2)
    dplyr::tibble(y = y, x1 = x1, x2 = x2)
  })
}

test_that("RPC returns a reproducible coreset and ranking diagnostics", {
  data <- rpc_fixture()
  rec <- recipes::recipe(y ~ ., data = data)
  result <- withr::with_seed(10L, {
    rng_before <- .Random.seed
    output <- select_ranking_coreset(
      data, rec,
      .parsnip_fns = c("linear_reg", "decision_tree"),
      .parsnip_eng = c("lm", "rpart"),
      .split_type = "initial_split",
      .split_args = list(prop = 0.75),
      .coreset_prop = 0.5,
      .n_candidates = 3L,
      .seed = 99L
    )
    expect_identical(.Random.seed, rng_before)
    output
  })

  expect_s3_class(result, "rpc_coreset")
  expect_true(is.data.frame(result$data))
  expect_equal(nrow(result$data), 40L)
  expect_length(result$indices, 40L)
  expect_true(all(result$indices >= 1L & result$indices <= nrow(data)))
  expect_equal(nrow(result$full_scores), 2L)
  expect_equal(nrow(result$candidate_scores), 3L)
  expect_named(result$candidate_scores,
    c("candidate", "rho", "n_rows", "n_models"))
  expect_true(is.numeric(result$rho) && length(result$rho) == 1L)
  expect_identical(result$parsnip_fns, c("linear_reg", "decision_tree"))
  expect_identical(result$parsnip_eng, c("lm", "rpart"))
  expect_identical(result$split_type, "initial_split")
  expect_identical(result$split_args, list(prop = 0.75))

  repeated <- select_ranking_coreset(
    data, rec,
    .parsnip_fns = c("linear_reg", "decision_tree"),
    .parsnip_eng = c("lm", "rpart"),
    .split_type = "initial_split",
    .split_args = list(prop = 0.75),
    .coreset_prop = 0.5,
    .n_candidates = 3L,
    .seed = 99L
  )
  expect_identical(result$indices, repeated$indices)
  expect_identical(result$candidate_scores, repeated$candidate_scores)
})

test_that("RPC rankings use testing RMSE rather than pooled RMSE", {
  predictions <- dplyr::tibble(
    .data_category = rep(c("actual", "predicted"), each = 5L),
    .data_type = rep(c("actual", "training", "testing"), c(5L, 3L, 2L)),
    .value = c(8, 11, 14, 50, 60, 8, 11, 14, 45, 55)
  )
  better_holdout <- predictions
  better_holdout$.value[6:10] <- c(28, 31, 34, 49, 57)

  # The first model fits the training data perfectly but is worse on testing rows.
  expect_equal(tidyAML:::rpc_prediction_rmse(predictions), 5)
  expect_equal(tidyAML:::rpc_prediction_rmse(better_holdout), sqrt(5))

  better_holdout$.data_category[6:10] <- "predictions"
  better_holdout$.value[1:3] <- NA_real_
  better_holdout$.value[6:8] <- Inf
  expect_equal(rpc_prediction_rmse(better_holdout), sqrt(5))
})

test_that("RPC leaves unusable testing predictions unscored", {
  predictions <- dplyr::tibble(
    .data_category = c("actual", "actual", "predicted", "predicted"),
    .data_type = c("actual", "actual", "training", "testing"),
    .value = c(10, 20, 10, 19)
  )
  expect_identical(rpc_prediction_rmse(predictions[c(1, 3), ]), NA_real_)
  expect_identical(rpc_prediction_rmse(predictions[-2, ]), NA_real_)
  predictions$.value[4] <- Inf
  expect_identical(rpc_prediction_rmse(predictions), NA_real_)
})

test_that("RPC anchor scores and candidate correlation use rsample testing rows", {
  data <- withr::with_seed(288L, {
    x1 <- stats::rnorm(80)
    x2 <- stats::rnorm(80)
    y <- sign(x1) + 0.8 * x2 + 0.55 * stats::rnorm(80)
    dplyr::tibble(y = y, x1 = x1, x2 = x2)
  })
  rec <- recipes::recipe(y ~ ., data = data)
  seed <- 13L
  fit <- function(rows) {
    fast_regression(rows, rec, c("linear_reg", "decision_tree"), c("lm", "rpart"),
      .split_args = list(prop = 0.65)
    )
  }
  score <- function(rows) {
    split <- withr::with_preserve_seed(rsample::initial_split(rows, prop = 0.65))
    assessment <- rsample::testing(split)
    models <- fit(rows)
    purrr::map_dbl(models$fitted_wflw, function(workflow) {
      predicted <- stats::predict(workflow, new_data = assessment)$.pred
      sqrt(mean((assessment$y - predicted)^2))
    })
  }
  expected <- withr::with_seed(seed, {
    anchor <- score(data)
    indices <- sort(sample.int(nrow(data), 40L))
    candidate <- score(data[indices, ])
    list(anchor = anchor, rho = stats::cor(anchor, candidate, method = "spearman"))
  })
  result <- select_ranking_coreset(
    data, rec,
    .parsnip_fns = c("linear_reg", "decision_tree"),
    .parsnip_eng = c("lm", "rpart"), .split_args = list(prop = 0.65),
    .coreset_prop = 0.5, .n_candidates = 1L, .seed = seed
  )

  expect_equal(result$full_scores$rmse_full, expected$anchor)
  expect_equal(result$candidate_scores$rho, expected$rho)
})

test_that("RPC preserves chronology when fitting and returning time split candidates", {
  data <- dplyr::tibble(time = seq_len(120L), y = pmin(time, 78))
  rec <- recipes::recipe(y ~ time, data = data)
  result <- select_ranking_coreset(
    data, rec,
    .parsnip_fns = c("linear_reg", "decision_tree"),
    .parsnip_eng = c("lm", "rpart"),
    .split_type = "initial_time_split", .split_args = list(prop = 0.65),
    .coreset_prop = 0.5, .n_candidates = 1L, .seed = 99L
  )

  expect_false(is.unsorted(result$indices, strictly = TRUE))
  expect_identical(result$data, data[result$indices, ])
  # Both chronological splits favor the tree; shuffling the candidate favors lm.
  expect_equal(result$candidate_scores$rho, 1)
})

test_that("RPC validates controls before fitting models", {
  data <- rpc_fixture()
  rec <- recipes::recipe(y ~ ., data = data)

  expect_error(
    select_ranking_coreset(data, rec, .coreset_prop = 0),
    "coreset_prop"
  )
  expect_error(
    select_ranking_coreset(data, rec, .n_candidates = 1.5),
    "n_candidates"
  )
  expect_error(
    select_ranking_coreset(data, rec, .split_args = "bad"),
    "split_args"
  )
  expect_error(
    select_ranking_coreset(data, data, .parsnip_eng = "lm"),
    "recipe"
  )
})

test_that("RPC rejects an anchor ranking with too few usable models", {
  data <- rpc_fixture()
  rec <- recipes::recipe(y ~ ., data = data)

  expect_error(
    select_ranking_coreset(
      data, rec,
      .parsnip_fns = "linear_reg",
      .parsnip_eng = "lm",
      .n_candidates = 2L,
      .seed = 1L
    ),
    "at least two usable"
  )
})
