#' Decompose Regression Uncertainty
#'
#' @family Regression diagnostics
#' @author Steven P. Sanderson II, MPH
#'
#' @description Estimate uncertainty proxies from the held-out predictions of
#'   workflows fitted by [fast_regression()].
#'
#' @details The epistemic proxy is the sample standard deviation of workflow
#'   predictions for each testing row. The aleatoric proxy is the square root of
#'   the mean of the workflow-level testing mean squared errors. It is constant
#'   across testing rows and can include model bias and estimation error.
#'   Total uncertainty is the square root of the sum of the squared proxies.
#'   These are descriptive estimates of model disagreement and residual error.
#'
#'   Failed workflows with no prediction table are skipped. Usable workflows
#'   must have finite predictions and the same ordered testing outcomes. With
#'   only one usable workflow, the epistemic and total proxies are `NA`.
#'
#' @param .model_tbl A model table returned by [fast_regression()].
#'
#' @return A tibble with one row per testing observation and columns `.row_id`
#'   (position within the testing split), `pred_mean`, `sigma_epistemic`,
#'   `sigma_aleatoric`, and `sigma_total`.
#'
#' @examples
#' rec <- recipes::recipe(mpg ~ wt + hp, data = mtcars)
#' models <- fast_regression(mtcars, rec, .parsnip_eng = c("lm", "glm"),
#'   .parsnip_fns = "linear_reg"
#' )
#' decompose_uncertainty(models)
#'
#' @name decompose_uncertainty
NULL

#' @export
#' @rdname decompose_uncertainty
decompose_uncertainty <- function(.model_tbl) {
  if (!inherits(.model_tbl, "fst_reg_tbl") || !is.data.frame(.model_tbl)) {
    rlang::abort("`.model_tbl` must be from `fast_regression()`.")
  }
  if (!all(c(".model_id", "pred_wflw") %in% names(.model_tbl)) ||
    !is.list(.model_tbl$pred_wflw)) {
    rlang::abort("`.model_tbl` must contain model IDs and a `pred_wflw` list.")
  }

  keep <- !purrr::map_lgl(.model_tbl$pred_wflw, is.null)
  if (!any(keep)) {
    rlang::abort("No usable testing predictions were found in `.model_tbl`.")
  }
  assessment <- purrr::map2(
    .model_tbl$pred_wflw[keep], .model_tbl$.model_id[keep], blend_assessment
  )
  truth <- assessment[[1L]]$truth
  if (!all(purrr::map_lgl(assessment, function(x) identical(x$truth, truth)))) {
    rlang::abort("All models must have the same ordered testing outcomes.")
  }

  estimates <- do.call(cbind, purrr::map(assessment, "estimate"))
  pred_mean <- rowMeans(estimates)
  sigma_epistemic <- if (ncol(estimates) > 1L) {
    sqrt(rowSums((estimates - pred_mean)^2) / (ncol(estimates) - 1L))
  } else {
    rep(NA_real_, length(truth))
  }
  mse <- purrr::map_dbl(assessment, function(x) blend_mean_square(x$estimate - truth))
  if (any(!is.finite(mse))) {
    rlang::abort("Testing residual mean squared errors must be finite.")
  }
  sigma_aleatoric <- sqrt(mean(mse))

  dplyr::tibble(
    .row_id = seq_along(truth),
    pred_mean = pred_mean,
    sigma_epistemic = sigma_epistemic,
    sigma_aleatoric = sigma_aleatoric,
    sigma_total = sqrt(sigma_epistemic^2 + sigma_aleatoric^2)
  )
}
