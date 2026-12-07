# Exercise installed package entry points without attaching tidyAML.
stopifnot(!"package:tidyAML" %in% search())

fit <- tidyAML::gated_fast_regression(
  mtcars, "mpg", c("disp", "hp", "wt"), .gate_eng = "lm",
  .u_pca = 1, .s_pls = 1, .parsnip_eng = "lm", .seed = 280L
)
stopifnot(inherits(fit, "fst_reg_tbl"), nrow(fit) == 1L)

audit <- tidyAML::lodo_engine_audit(
  list(cars_1 = mtcars[1:16, ], cars_2 = mtcars[17:32, ]), "mpg",
  .parsnip_eng = "lm", .seed = 280L
)
stopifnot(nrow(audit) == 2L, all(is.finite(audit$held_out_loss)))

rpc <- tidyAML::select_ranking_coreset(
  mtcars,
  recipes::recipe(mpg ~ disp + hp + wt, data = mtcars),
  .parsnip_fns = c("linear_reg", "decision_tree"),
  .parsnip_eng = c("lm", "rpart"),
  .coreset_prop = 0.5,
  .n_candidates = 1L,
  .seed = 280L
)
stopifnot(inherits(rpc, "rpc_coreset"), nrow(rpc$data) == 30L)

# Check the blend against direct predictions on the same rsample testing rows.
withr::with_seed(287L, {
  data <- dplyr::as_tibble(mtcars)
  split <- withr::with_preserve_seed(rsample::initial_split(data, prop = 0.65))
  testing <- rsample::testing(split)
  models <- tidyAML::fast_regression(
    data, recipes::recipe(mpg ~ disp + hp + wt, data = data),
    .parsnip_fns = c("linear_reg", "decision_tree"),
    .parsnip_eng = c("lm", "rpart"), .split_args = list(prop = 0.65)
  )
  stopifnot(nrow(models) == 2L)
  estimate <- lapply(models$fitted_wflw, function(workflow) {
    stats::predict(workflow, new_data = testing)$.pred
  })
  mse <- vapply(estimate, function(x) mean((testing$mpg - x)^2), numeric(1))
  incumbent <- which.min(mse)
  partner <- 3L - incumbent
  blend_mse <- mean((testing$mpg - (estimate[[1L]] + estimate[[2L]]) / 2)^2)
  result <- tidyAML::select_complementary_blend(models)
  stopifnot(
    identical(result$incumbent_id, models$.model_id[incumbent]),
    identical(result$partner_ranking$.model_id, models$.model_id[partner]),
    isTRUE(all.equal(result$incumbent_mse, mse[incumbent])),
    isTRUE(all.equal(result$partner_ranking$mse, mse[partner])),
    isTRUE(all.equal(result$partner_ranking$net_gain, mse[incumbent] - blend_mse))
  )
})
stopifnot(!"package:tidyAML" %in% search())
