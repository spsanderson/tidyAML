blend_fixture <- function(test_predictions, truth = c(10, 20, 30), train_truth = c(2, 4),
                          train_predictions = rep(list(train_truth), length(test_predictions)),
                          ids = seq_along(test_predictions)) {
  pred_wflw <- purrr::map2(test_predictions, train_predictions, function(test, train) {
    dplyr::tibble(
      .data_type = rep(c("actual", "training", "testing"),
        c(length(train_truth) + length(truth), length(train), length(test))
      ),
      .value = c(train_truth, truth, train, test)
    )
  })
  models <- dplyr::tibble(
    .model_id = ids,
    .parsnip_engine = "fixture",
    .parsnip_fns = "linear_reg",
    pred_wflw = pred_wflw
  )
  class(models) <- c("fst_reg_tbl", "tidyaml_mod_spec_tbl", class(models))
  models
}

test_that("a weaker standalone model can be the best 50/50 partner", {
  truth <- c(10, 20, 30)
  best <- truth + c(1, -1, 2)
  runner_up <- truth + c(2, -2, 2)
  complement <- truth + c(-2, 3, -2)
  fit <- blend_fixture(
    list(runner_up, complement, best), truth,
    train_predictions = list(c(2, 4), c(2, 4), c(100, 100)),
    ids = c(50L, 11L, 38L)
  )

  result <- select_complementary_blend(fit)
  partners <- result$partner_ranking
  expect_identical(result$incumbent_id, 38L)
  expect_equal(result$incumbent_mse, mean((best - truth)^2))
  expect_s3_class(partners, "tbl_df")
  expect_identical(partners$.model_id, c(11L, 50L))
  expect_identical(partners$.model_type, rep("fixture - linear_reg", 2))
  expect_equal(partners$mse, c(mean((complement - truth)^2), mean((runner_up - truth)^2)))
  expect_equal(partners$disagreement_term, c(41, 2) / 12)
  expect_equal(partners$partner_penalty, (partners$mse - result$incumbent_mse) / 2)
  expect_equal(partners$net_gain, c(
    result$incumbent_mse - mean(((best + complement) / 2 - truth)^2),
    result$incumbent_mse - mean(((best + runner_up) / 2 - truth)^2)
  ))
})

test_that("testing outcomes must agree in the same order for every workflow", {
  fit <- blend_fixture(list(c(10, 20, 30), c(30, 10, 20)))
  fit$pred_wflw[[2]]$.value[3:5] <- c(30, 10, 20)

  expect_error(select_complementary_blend(fit), "same ordered testing outcomes")
})

test_that("inconsistent or missing testing rows cannot be scored", {
  fit <- blend_fixture(list(c(10, 20, 30), c(11, 21, 31)))
  inconsistent <- fit
  inconsistent$pred_wflw[[2]] <- fit$pred_wflw[[2]][-1, ]
  expect_error(select_complementary_blend(inconsistent), "inconsistent row counts.*model ID 2")

  no_testing <- fit
  no_testing$pred_wflw[[2]] <- fit$pred_wflw[[2]][1:7, ]
  expect_error(select_complementary_blend(no_testing), "no testing predictions.*model ID 2")
})

test_that("interleaved prediction blocks cannot be scored", {
  fit <- blend_fixture(list(c(10, 20, 30), c(11, 22, 33)))
  predictions <- fit$pred_wflw[[2]]
  fit$pred_wflw[[2]] <- predictions[c(nrow(predictions), seq_len(nrow(predictions) - 1L)), ]

  expect_error(select_complementary_blend(fit), "prediction block order.*model ID 2")
})

test_that("failed workflows are skipped without renumbering model IDs", {
  fit <- blend_fixture(list(c(10, 20, 30), c(11, 21, 31), c(12, 22, 32)),
    ids = c(5L, 9L, 12L)
  )
  fit$pred_wflw[2] <- list(NULL)

  result <- select_complementary_blend(fit)
  expect_identical(result$incumbent_id, 5L)
  expect_identical(result$partner_ranking$.model_id, 12L)

  fit$pred_wflw[3] <- list(NULL)
  result <- select_complementary_blend(fit)
  expect_identical(result$incumbent_id, 5L)
  expect_equal(nrow(result$partner_ranking), 0L)
  expect_identical(result$partner_ranking$net_gain, double())

  fit$pred_wflw[1] <- list(NULL)
  expect_error(select_complementary_blend(fit), "No usable.*predictions")
  expect_error(select_complementary_blend(fit[0, ]), "No usable.*predictions")
})

test_that("ties preserve the original model order", {
  fit <- blend_fixture(rep(list(c(10, 20, 30)), 3), ids = c(9L, 5L, 2L))
  result <- select_complementary_blend(fit)

  expect_identical(result$incumbent_id, 9L)
  expect_identical(result$partner_ranking$.model_id, c(5L, 2L))
  expect_equal(result$partner_ranking$net_gain, c(0, 0))
})

test_that("equal blend losses tie even when standalone partner losses differ", {
  fit <- blend_fixture(list(99995001, -299985003, 99995001), truth = 0)
  result <- select_complementary_blend(fit)

  expect_identical(result$partner_ranking$.model_id, c(2L, 3L))
  expect_identical(result$partner_ranking$net_gain, c(0, 0))
})

test_that("the selector requires regression results with unique model IDs", {
  fit <- blend_fixture(list(c(10, 20, 30), c(11, 21, 31)))
  expect_error(select_complementary_blend(as.data.frame(fit)), "fast_regression")
  expect_error(select_complementary_blend(fit[c(1, 1), ]), "unique.*model_id|model_id.*unique")
  fit$pred_wflw <- NULL
  expect_error(select_complementary_blend(fit), "pred_wflw")
})

test_that("non-finite assessment values cannot create a misleading gain", {
  fit <- blend_fixture(list(c(10, 20, 30), c(11, Inf, 31)))
  expect_error(select_complementary_blend(fit), "finite.*model ID 2")

  fit <- blend_fixture(list(c(10, 20, 30)), truth = c(10, NA, 30))
  expect_error(select_complementary_blend(fit), "finite.*model ID 1")

  fit <- blend_fixture(list(c(10, 20, 30)),
    train_truth = c(NA, 4), train_predictions = list(c(Inf, 4))
  )
  expect_equal(select_complementary_blend(fit)$incumbent_mse, 0)
})

test_that("malformed prediction tables report the affected model ID", {
  fit <- blend_fixture(list(c(10, 20, 30)))
  bad_value <- fit
  bad_value$pred_wflw[[1]]$.value <- as.character(fit$pred_wflw[[1]]$.value)
  expect_error(select_complementary_blend(bad_value), "Invalid prediction table.*model ID 1")

  bad_type <- fit
  bad_type$pred_wflw[[1]]$.data_type[1] <- "unknown"
  expect_error(select_complementary_blend(bad_type), "Invalid prediction table.*model ID 1")
})

test_that("large residuals retain representable mean squared scores", {
  truth <- numeric(256L)
  fit <- blend_fixture(
    list(c(0.8e155, truth[-1L]), c(-1.6e155, truth[-1L])), truth
  )
  result <- select_complementary_blend(fit)
  partner <- result$partner_ranking

  expect_equal(result$incumbent_mse, (0.8e155 / 16)^2)
  expect_equal(partner$mse, (1.6e155 / 16)^2)
  expect_equal(partner$disagreement_term, (1.2e155 / 16)^2)
  expect_equal(partner$net_gain, result$incumbent_mse - (0.4e155 / 16)^2)
})

test_that("MSE remains finite immediately below the overflow threshold", {
  truth <- numeric(2L)
  fit <- blend_fixture(list(c(0x1.6a09e667f3bccp512, 0)), truth)

  expect_identical(select_complementary_blend(fit)$incumbent_mse, 0x1.ffffffffffffep1023)
})

test_that("nonrepresentable MSE immediately above the overflow threshold errors", {
  truth <- numeric(15L)
  fit <- blend_fixture(list(c(0x1.efbdeb14f4edap513, truth[-1L])), truth)

  expect_error(select_complementary_blend(fit), "non-finite.*MSE.*model ID 1")
})

test_that("unrepresentable squared errors do not produce non-finite gains", {
  fit <- blend_fixture(list(c(10, 20, 30), c(1e200, 20, 30)))
  expect_error(select_complementary_blend(fit), "non-finite.*MSE.*model ID 2")
})
