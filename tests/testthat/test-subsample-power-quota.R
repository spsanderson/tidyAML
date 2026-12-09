power_quota_fixture <- function() {
  dplyr::tibble(
    outcome = factor(c(rep("common", 8L), rep("rare", 2L)),
      levels = c("common", "rare")
    ),
    value = seq_len(10L)
  )
}

power_quota_distribution_fixture <- function() {
  dplyr::tibble(
    outcome = factor(c(rep("common", 8L), rep("rare", 4L)),
      levels = c("common", "rare")
    ),
    value = seq_len(12L)
  )
}

test_that("square-root quotas preserve rare classes within the sample budget", {
  result <- withr::with_seed(290L, {
    subsample_power_quota(
      power_quota_fixture(),
      .outcome_var = "outcome",
      .n_sample = 6L,
      .alpha = 0.5
    )
  })

  expect_s3_class(result, "tbl_df")
  expect_equal(nrow(result), 6L)
  expect_equal(dplyr::count(result, outcome)$n, c(4L, 2L))
  expect_length(unique(result$value), 6L)
})

test_that("partially capped classes keep the largest-remainder allocation", {
  data <- dplyr::tibble(
    outcome = factor(c("tiny", rep("small", 3L), rep("large", 4L)),
      levels = c("tiny", "small", "large")
    ),
    value = seq_len(8L)
  )

  result <- subsample_power_quota(data, "outcome", 7L, 0.5)

  expect_equal(dplyr::count(result, outcome)$n, c(1L, 3L, 3L))
})

test_that("alpha controls class allocation and quotas use available rows", {
  equal <- subsample_power_quota(power_quota_distribution_fixture(), "outcome", 8L, 0)
  proportional <- subsample_power_quota(power_quota_distribution_fixture(), "outcome", 8L, 1)
  capped <- subsample_power_quota(power_quota_fixture(), "outcome", 20L, 0.5)

  expect_equal(dplyr::count(equal, outcome)$n, c(4L, 4L))
  expect_equal(dplyr::count(proportional, outcome)$n, c(5L, 3L))
  expect_equal(nrow(capped), 10L)
  expect_equal(dplyr::count(capped, outcome)$n, c(8L, 2L))
  expect_setequal(capped$value, seq_len(10L))
})

test_that("extreme finite alpha remains numerically stable", {
  data <- dplyr::tibble(
    outcome = factor(c("a", "a", "b", "b", "c")),
    value = seq_len(5L)
  )

  result <- subsample_power_quota(data, "outcome", 5L, 1e308)

  expect_equal(nrow(result), 5L)
  expect_equal(dplyr::count(result, outcome)$n, c(2L, 2L, 1L))
})

test_that("very large alpha remains stable after dominant classes cap", {
  absolute_overflow <- dplyr::tibble(
    outcome = factor(c(rep("large", 7L), "small")),
    value = seq_len(8L)
  )
  relative_underflow <- dplyr::tibble(
    outcome = factor(
      c(rep("small_a", 3L), rep("small_b", 3L), rep("large", 20L)),
      levels = c("small_a", "small_b", "large")
    ),
    value = seq_len(26L)
  )

  full_result <- subsample_power_quota(absolute_overflow, "outcome", 8L, 1e308)
  capped_result <- subsample_power_quota(relative_underflow, "outcome", 25L, 1e100)

  expect_equal(nrow(full_result), 8L)
  expect_equal(dplyr::count(full_result, outcome)$n, c(7L, 1L))
  expect_equal(nrow(capped_result), 25L)
  expect_equal(dplyr::count(capped_result, outcome)$n, c(3L, 2L, 20L))
})

test_that("large alpha preserves relative weights among uncapped classes", {
  data <- dplyr::tibble(
    outcome = factor(
      c(rep("small_a", 2L), rep("small_b", 3L), rep("large", 100L)),
      levels = c("small_a", "small_b", "large")
    ),
    value = seq_len(105L)
  )

  result <- subsample_power_quota(data, "outcome", 104L, 1e308)

  expect_equal(dplyr::count(result, outcome)$n, c(1L, 3L, 100L))
})

test_that("defaults sample available rows and reject non-finite alpha", {
  data <- power_quota_fixture()

  result <- subsample_power_quota(data, "outcome")

  expect_equal(nrow(result), nrow(data))
  expect_error(subsample_power_quota(data, "outcome", .alpha = Inf), "finite")
  expect_error(subsample_power_quota(data, "outcome", .alpha = NaN), "finite")
})

test_that("invalid sampling inputs fail clearly", {
  data <- power_quota_fixture()

  expect_error(subsample_power_quota(data[0, ], "outcome"), "nonempty data frame")
  expect_error(subsample_power_quota(data, "missing"), "existing outcome column")
  expect_error(subsample_power_quota(data, "outcome", 1L), "at least one row per observed class")
  expect_error(subsample_power_quota(data, "outcome", 1.5), "positive whole number")
  expect_error(subsample_power_quota(data, "outcome", 2L, -0.1), "nonnegative")

  data$outcome[1L] <- NA
  result <- subsample_power_quota(data, "outcome", 6L)
  expect_false(anyNA(result$outcome))
  expect_equal(dplyr::count(result, outcome)$n, c(4L, 2L))
})
