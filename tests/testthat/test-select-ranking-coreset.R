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
