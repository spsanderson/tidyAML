shift_fixture <- function(formula = outcome ~ x + z) {
  data <- withr::with_seed(292L, {
    x <- stats::rnorm(120)
    z <- stats::rnorm(120)
    label <- x - z / 2 + stats::rnorm(120) > 0
    dplyr::tibble(outcome = factor(ifelse(label, "yes", "no")), x = x, z = z)
  })
  workflow <- workflows::workflow() |>
    workflows::add_formula(formula) |>
    workflows::add_model(parsnip::logistic_reg())
  list(
    fit = parsnip::fit(workflow, data = data[1:60, ]),
    train = data[1:60, ],
    anchor = data[61:90, ],
    batch = data[91:120, c("x", "z")]
  )
}

test_that("the shift probe reports anchor log losses from the deployed and flipped fits", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  fit <- fixture$fit
  anchor <- fixture$anchor
  batch <- fixture$batch

  actual <- probe_harmful_shift(fit, anchor, batch, "outcome")

  truth <- anchor$outcome == "yes"
  log_loss <- function(p) -mean(log(ifelse(truth, p, 1 - p)))
  baseline <- log_loss(stats::predict(fit, anchor, type = "prob")$.pred_yes)
  predicted <- stats::predict(fit, batch, type = "class")$.pred_class
  x_anchor <- as.matrix(anchor[c("x", "z")])
  reference_fit <- glmnet::glmnet(
    rbind(x_anchor, as.matrix(batch)),
    c(truth, predicted == "no"),
    family = "binomial"
  )
  post <- log_loss(stats::predict(reference_fit, x_anchor, s = 0.01, type = "response"))

  expect_s3_class(actual, "tbl_df")
  expect_equal(actual, dplyr::tibble(
    baseline_anchor_loss = baseline, post_probe_anchor_loss = post, delta = post - baseline
  ))
})

test_that("the probe ignores batch outcomes and columns outside the fitted workflow", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  score <- function(anchor, batch) probe_harmful_shift(fixture$fit, anchor, batch, "outcome")
  expected <- score(fixture$anchor, fixture$batch)
  anchor <- dplyr::mutate(fixture$anchor, leaked_label = as.integer(outcome))
  batch <- dplyr::mutate(fixture$batch, outcome = "unused", leaked_label = 100) |>
    dplyr::select(leaked_label, z, outcome, x)

  expect_identical(score(anchor, batch), expected)
})

test_that("anchor factor level order does not change the shift losses", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  score <- function(anchor) probe_harmful_shift(fixture$fit, anchor, fixture$batch, "outcome")
  reversed <- dplyr::mutate(fixture$anchor, outcome = forcats::fct_rev(outcome))

  expect_equal(score(reversed), score(fixture$anchor))
})

test_that("the probe uses the class levels created by the outcome recipe", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  train <- dplyr::mutate(fixture$train, outcome = as.character(outcome))
  rec <- recipes::recipe(outcome ~ x + z, data = train) |>
    recipes::step_mutate(outcome = factor(outcome), role = "outcome", skip = TRUE)
  fit <- workflows::workflow() |>
    workflows::add_recipe(rec) |>
    workflows::add_model(parsnip::logistic_reg()) |>
    parsnip::fit(data = train)

  expect_equal(
    probe_harmful_shift(fit, fixture$anchor, fixture$batch, "outcome"),
    probe_harmful_shift(fixture$fit, fixture$anchor, fixture$batch, "outcome")
  )
})

test_that("the combined probe data must contain at least two rows per class", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  classes <- fixture$anchor$outcome
  anchor <- fixture$anchor[c(which(classes == "no"), which(classes == "yes")[1L]), ]
  predicted <- stats::predict(fixture$fit, fixture$batch, type = "class")$.pred_class
  batch <- fixture$batch[predicted == "yes", ]

  expect_error(
    probe_harmful_shift(fixture$fit, anchor, batch, "outcome"),
    "at least two observations per fitted class"
  )
})

test_that("the probe supports a workflow with a single numeric predictor", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture(outcome ~ x)

  actual <- probe_harmful_shift(fixture$fit, fixture$anchor, fixture$batch, "outcome")

  expect_true(all(is.finite(unlist(actual, use.names = FALSE))))
})

test_that("the probe requires a fitted binary classification workflow", {
  fixture <- shift_fixture()
  score <- function(fit) probe_harmful_shift(fit, fixture$anchor, fixture$batch, "outcome")
  expect_error(score(workflows::workflow()), "fitted binary classification workflow")
  expect_error(score(NULL), "fitted binary classification workflow")
  multiclass <- workflows::workflow() |>
    workflows::add_formula(Species ~ Sepal.Length + Petal.Length) |>
    workflows::add_model(parsnip::decision_tree(mode = "classification", engine = "rpart")) |>
    parsnip::fit(data = iris)
  expect_error(score(multiclass), "fitted binary classification workflow")
})

test_that("the probe rejects empty inputs and missing workflow predictors", {
  fixture <- shift_fixture()
  score <- function(anchor, batch) {
    probe_harmful_shift(fixture$fit, anchor, batch, "outcome")
  }
  expect_error(score(fixture$anchor[0, ], fixture$batch), "anchor_df.*nonempty")
  expect_error(score(fixture$anchor, fixture$batch[0, ]), "new_batch_df.*nonempty")
  expect_error(score(fixture$anchor, fixture$batch["x"]), "new_batch_df.*missing.*z")
})

test_that("the probe requires the correct anchor outcome and both fitted classes", {
  fixture <- shift_fixture()
  score <- function(anchor, outcome = "outcome") {
    probe_harmful_shift(fixture$fit, anchor, fixture$batch, outcome)
  }
  anchor <- fixture$anchor
  expect_error(score(anchor, "x"), "outcome_var.*workflow")
  expect_error(score(anchor[c("x", "z")]), "anchor_df.*missing.*outcome")
  expect_error(score(anchor[anchor$outcome == "yes", ]), "factor.*both fitted classes")
  anchor$outcome[1] <- NA
  expect_error(score(anchor), "factor.*both fitted classes")
})

test_that("required recipe roles are available to the deployed workflow but not the probe", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  train <- dplyr::mutate(fixture$anchor, id = seq_len(dplyr::n()))
  rec <- recipes::recipe(outcome ~ x + z + id, data = train) |>
    recipes::update_role(id, new_role = "identifier")
  fit <- workflows::workflow() |>
    workflows::add_recipe(rec) |>
    workflows::add_model(parsnip::logistic_reg()) |>
    parsnip::fit(data = train)
  batch <- dplyr::mutate(fixture$batch, id = 500L)
  score <- function(anchor, batch) probe_harmful_shift(fit, anchor, batch, "outcome")
  actual <- score(train, batch)
  train$id <- as.integer(train$outcome)
  batch$id <- -500L

  expect_identical(score(train, batch), actual)
})

test_that("the probe rejects incomplete anchor probability predictions", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  fixture$anchor$x[1] <- NA_real_

  expect_error(
    probe_harmful_shift(fixture$fit, fixture$anchor, fixture$batch, "outcome"),
    "finite.*probability.*anchor"
  )
})

test_that("the probe rejects nonfinite raw batch predictors even when the recipe can score them", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  rec <- recipes::recipe(outcome ~ x + z, data = fixture$anchor) |>
    recipes::step_impute_mean(x)
  fit <- workflows::workflow() |>
    workflows::add_recipe(rec) |>
    workflows::add_model(parsnip::logistic_reg()) |>
    parsnip::fit(data = fixture$anchor)
  for (value in c(NA_real_, Inf)) {
    batch <- fixture$batch
    batch$x[1L] <- value
    expect_error(
      probe_harmful_shift(fit, fixture$anchor, batch, "outcome"),
      "Probe predictor.*missing or non-finite.*x"
    )
  }
})

test_that("one observed factor level does not change the probe when unused levels are dropped", {
  skip_if_not_installed("glmnet")
  fixture <- shift_fixture()
  train <- dplyr::mutate(fixture$anchor, group = factor(ifelse(z > 0, "a", "b")))
  fit <- workflows::workflow() |>
    workflows::add_formula(outcome ~ x + z + group) |>
    workflows::add_model(parsnip::logistic_reg()) |>
    parsnip::fit(data = train)
  anchor <- dplyr::mutate(fixture$anchor, group = factor("a", levels = c("a", "b")))
  batch <- dplyr::mutate(fixture$batch, group = factor("a", levels = c("a", "b")))
  expected <- probe_harmful_shift(fit, anchor, batch, "outcome")

  expect_equal(probe_harmful_shift(fit, droplevels(anchor), droplevels(batch), "outcome"), expected)
})
