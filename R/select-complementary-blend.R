#' Select a Complementary Regression Blend
#'
#' @family Validation
#' @author Steven P. Sanderson II, MPH
#' @description Rank partners for a 50/50 blend with the best standalone
#'   regression workflow using held-out mean squared error (MSE).
#' @details The workflow with the smallest testing MSE is the incumbent.
#'   For each partner, the disagreement term is one quarter of the mean
#'   squared difference between its predictions and the incumbent's. The
#'   partner penalty is half the difference between their MSEs. Net gain is
#'   the incumbent MSE minus the MSE of the averaged predictions. This equals
#'   disagreement minus penalty mathematically; computing it directly avoids
#'   rounding each term separately. Positive gain favors the blend; negative
#'   gain favors the incumbent alone. The function does not refit either workflow.
#'   Use workflows from the same run: rows must be in their original order
#'   because stored predictions have no row identifiers. Failed fits with
#'   `NULL` predictions are skipped. Non-`NULL` entries with invalid or
#'   non-finite testing data produce an error. Ties keep the input model order.
#'   These testing scores select the blend; use separate data to estimate its
#'   performance after selection.
#' @param .model_tbl A fitted regression model table from [fast_regression()].
#' @return A named list with `incumbent_id`, `incumbent_mse`, and
#'   `partner_ranking`, a tibble sorted by decreasing `net_gain`. The tibble
#'   includes `.model_id`, `.model_type` (engine and model function), `mse`,
#'   `disagreement_term`, `partner_penalty`, and `net_gain`. The tibble has
#'   zero rows if only one workflow is usable. If none are usable, the
#'   function errors.
#' @examples
#' reg_tbl <- withr::with_seed(287, fast_regression(
#'   mtcars, recipes::recipe(mpg ~ disp + hp + wt, data = mtcars),
#'   .parsnip_fns = c("linear_reg", "decision_tree"),
#'   .parsnip_eng = c("lm", "rpart")
#' ))
#' select_complementary_blend(reg_tbl)$partner_ranking
#' @name select_complementary_blend
NULL

#' @export
#' @rdname select_complementary_blend
select_complementary_blend <- function(.model_tbl) {
  if (!inherits(.model_tbl, "fst_reg_tbl") || !is.data.frame(.model_tbl)) {
    rlang::abort("`.model_tbl` must be from `fast_regression()`.")
  }
  required <- c(".model_id", ".parsnip_engine", ".parsnip_fns", "pred_wflw")
  if (!all(required %in% names(.model_tbl)) || !is.list(.model_tbl$pred_wflw)) {
    rlang::abort("`.model_tbl` must contain model IDs, engines, functions, and a `pred_wflw` list.")
  }
  ids <- .model_tbl$.model_id
  if (!is_numeric_audit_column(ids) || any(!is.finite(ids)) || anyDuplicated(ids)) {
    rlang::abort("`.model_tbl` must contain finite and unique `.model_id` values.")
  }
  keep <- !purrr::map_lgl(.model_tbl$pred_wflw, is.null)
  if (!any(keep)) {
    rlang::abort("No usable testing predictions were found in `.model_tbl`.")
  }
  .model_tbl <- .model_tbl[keep, , drop = FALSE]
  ids <- ids[keep]
  assessment <- purrr::map2(.model_tbl$pred_wflw, ids, blend_assessment)
  truth <- assessment[[1L]]$truth
  if (!all(purrr::map_lgl(assessment, function(x) identical(x$truth, truth)))) {
    rlang::abort("All models must have the same ordered testing outcomes.")
  }
  mse <- purrr::map_dbl(assessment, function(x) blend_mean_square(x$estimate - truth))
  overflow <- which(!is.finite(mse))
  if (length(overflow) > 0L) {
    rlang::abort(paste("Found non-finite testing MSE for model ID", ids[overflow[1L]]))
  }
  incumbent <- which.min(mse)
  partners <- setdiff(seq_along(mse), incumbent)
  incumbent_estimate <- assessment[[incumbent]]$estimate
  half_incumbent_error <- (incumbent_estimate - truth) / 2
  scores <- purrr::map(assessment[partners], function(x) {
    half_error <- (x$estimate - truth) / 2
    c(
      disagreement = blend_mean_square((x$estimate - incumbent_estimate) / 2),
      blend = blend_mean_square(half_error + half_incumbent_error)
    )
  })
  disagreement <- purrr::map_dbl(scores, "disagreement")
  blend_mse <- purrr::map_dbl(scores, "blend")
  penalty <- (mse[partners] - mse[incumbent]) / 2
  gain <- mse[incumbent] - blend_mse

  ranking <- dplyr::tibble(
    .model_id = ids[partners],
    .model_type = paste(.model_tbl$.parsnip_engine[partners],
      .model_tbl$.parsnip_fns[partners], sep = " - ", recycle0 = TRUE
    ),
    mse = mse[partners],
    disagreement_term = disagreement,
    partner_penalty = penalty,
    net_gain = gain
  ) |>
    dplyr::arrange(dplyr::desc(.data$net_gain))

  list(
    incumbent_id = ids[incumbent],
    incumbent_mse = mse[incumbent],
    partner_ranking = ranking
  )
}

blend_mean_square <- function(x) {
  result <- mean(x^2)
  if (is.finite(result)) {
    return(result)
  }
  # Scale by a power of two so finite doubles can be squared without
  # overflow. Scale the mean back without rounding through a square root.
  scale <- 2^(.Machine$double.max.exp / 2)
  (mean((x / scale)^2) * scale) * scale
}

blend_assessment <- function(predictions, id) {
  if (!is.data.frame(predictions) ||
    !all(c(".data_type", ".value") %in% names(predictions)) ||
    !is_numeric_audit_column(predictions$.value) ||
    !all(predictions$.data_type %in% c("actual", "training", "testing"))) {
    rlang::abort(paste("Invalid prediction table for model ID", id))
  }
  type <- predictions$.data_type
  if (is.unsorted(match(type, c("actual", "training", "testing")))) {
    rlang::abort(paste("Invalid prediction block order for model ID", id))
  }
  n_train <- sum(type == "training")
  estimate <- as.double(predictions$.value[type == "testing"])
  actual <- predictions$.value[type == "actual"]
  if (length(estimate) == 0L) {
    rlang::abort(paste("Found no testing predictions for model ID", id))
  }
  if (length(actual) != n_train + length(estimate)) {
    rlang::abort(paste("Prediction table has inconsistent row counts for model ID", id))
  }
  # The prediction producer stores training actuals before testing actuals.
  truth <- as.double(actual[n_train + seq_along(estimate)])
  if (!all(is.finite(truth)) || !all(is.finite(estimate))) {
    rlang::abort(paste("Testing outcomes and predictions must be finite for model ID", id))
  }
  list(truth = truth, estimate = estimate)
}
