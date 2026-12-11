test_that("recipe integrity probe reports safe recipes", {
  data <- mtcars
  rec <- recipes::recipe(mpg ~ ., data = data) |>
    recipes::step_mutate(wt_hp_ratio = wt / (hp + 1e-6))

  result <- probe_recipe_integrity(data, rec)

  expect_identical(
    names(result),
    c("passed", "deterministic", "row_invariant", "target_invariant", "index_invariant")
  )
  expect_true(result$passed)
  expect_true(result$deterministic)
  expect_true(result$row_invariant)
  expect_true(result$target_invariant)
  expect_true(result$index_invariant)
})

test_that("recipe integrity probe detects row-order-dependent recipes without row names", {
  rec <- recipes::recipe(mpg ~ ., data = mtcars) |>
    recipes::step_mutate(row_position = seq_along(mpg))

  expect_no_warning(result <- probe_recipe_integrity(mtcars, rec))

  expect_false(result$passed)
  expect_true(result$deterministic)
  expect_false(result$row_invariant)
})

test_that("recipe integrity probe uses a non-reversing permutation", {
  data <- mtcars[1:5, ]
  rec <- recipes::recipe(mpg ~ ., data = data) |>
    recipes::step_mutate(row_parity = seq_along(mpg) %% 2L)

  result <- probe_recipe_integrity(data, rec)

  expect_false(result$row_invariant)
})

test_that("recipe integrity probe detects own-target leakage after the first 64 rows", {
  data <- mtcars[rep(seq_len(nrow(mtcars)), length.out = 80), ]
  data$mpg[1:64] <- NA_real_
  rec <- recipes::recipe(mpg ~ ., data = data) |>
    recipes::step_mutate(leaked_target = mpg)

  result <- probe_recipe_integrity(data, rec)

  expect_false(result$passed)
  expect_false(result$target_invariant)
})

test_that("recipe integrity probe detects stochastic recipes and preserves RNG state", {
  rec <- recipes::recipe(mpg ~ wt, data = mtcars) |>
    recipes::step_mutate(random = stats::runif(length(mpg)))

  result <- withr::with_seed(100L, {
    before <- .Random.seed
    result <- probe_recipe_integrity(mtcars, rec)
    expect_identical(.Random.seed, before)
    result
  })

  expect_false(result$deterministic)
})

test_that("recipe integrity probe rejects trained recipes", {
  rec <- recipes::recipe(mpg ~ wt, data = mtcars)
  trained <- recipes::prep(rec, training = mtcars)

  expect_error(
    probe_recipe_integrity(mtcars, trained),
    "untrained"
  )
})

test_that("recipe integrity probe checks raw explicit row-index output", {
  data <- dplyr::mutate(mtcars, row_index = dplyr::row_number())
  rec <- recipes::recipe(mpg ~ row_index + wt, data = data)

  result <- probe_recipe_integrity(data, rec, .index_var = "row_index")

  expect_false(result$passed)
  expect_false(result$index_invariant)
})

test_that("recipe integrity probe detects own-target leakage", {
  rec <- recipes::recipe(mpg ~ ., data = mtcars) |>
    recipes::step_mutate(leaked_target = mpg)

  result <- probe_recipe_integrity(mtcars, rec)

  expect_false(result$passed)
  expect_true(result$deterministic)
  expect_true(result$row_invariant)
  expect_false(result$target_invariant)
})

test_that("recipe integrity probe uses original outcomes after outcome removal", {
  rec <- recipes::recipe(mpg ~ ., data = mtcars) |>
    recipes::step_mutate(leaked_target = mpg) |>
    recipes::step_rm(mpg)

  result <- probe_recipe_integrity(mtcars, rec)

  expect_false(result$target_invariant)
})

test_that("recipe integrity probe detects translation-invariant target leakage", {
  rec <- recipes::recipe(mpg ~ ., data = mtcars) |>
    recipes::step_mutate(centered_target = mpg - mean(mpg))

  result <- probe_recipe_integrity(mtcars, rec)

  expect_false(result$target_invariant)
})

test_that("recipe integrity probe checks the index on all rows", {
  data <- dplyr::mutate(
    mtcars,
    mpg = NA_real_,
    row_index = dplyr::row_number()
  )
  rec <- recipes::recipe(mpg ~ row_index + wt, data = data)

  result <- probe_recipe_integrity(data, rec, .index_var = "row_index")

  expect_false(result$index_invariant)
})

test_that("recipe integrity probe handles disjoint missing multi-outcomes", {
  data <- data.frame(
    y1 = seq_len(80),
    y2 = seq_len(80) + 100,
    x = seq_len(80) + 200
  )
  data$y1[1:40] <- NA_real_
  data$y2[41:80] <- NA_real_
  rec <- recipes::recipe(y1 + y2 ~ x, data = data) |>
    recipes::step_mutate(leaked_target = y1)

  result <- probe_recipe_integrity(data, rec)

  expect_false(result$target_invariant)
})

test_that("recipe integrity probe checks an explicit row-index offset", {
  data <- dplyr::mutate(mtcars, row_index = dplyr::row_number())
  rec <- recipes::recipe(mpg ~ row_index + wt, data = data) |>
    recipes::step_mutate(indexed = row_index)

  result <- probe_recipe_integrity(data, rec, .index_var = "row_index")

  expect_false(result$passed)
  expect_false(result$index_invariant)
})
