#' Diagnose the Model-Selection Regime
#'
#' @author Steven P. Sanderson II, MPH
#' @family Validation
#' @description Compare training error with the generalization gap across
#'   fitted regression workflows.
#' @details The function computes training and testing RMSE for every usable
#'   workflow in a model table returned by [fast_regression()]. The generalization
#'   gap is testing RMSE minus training RMSE. If the variance of the gaps is
#'   larger than the variance of training RMSE, the selection regime is reported
#'   as `"gap_dominated"`; otherwise it is `"train_error_dominated"`. Models
#'   whose testing RMSE is within `.tie_tol` of the best testing RMSE trigger
#'   `escalate_to_cv = TRUE`, indicating that a single holdout may not resolve
#'   the selection decision. Failed workflows with `NULL` predictions are
#'   skipped, while malformed non-`NULL` prediction tables produce an error.
#'   The diagnostic is descriptive and does not refit a workflow.
#'
#' @param .model_tbl A fitted regression model table returned by
#'   [fast_regression()].
#' @param .tie_tol A non-negative finite numeric tolerance on testing RMSE for
#'   identifying near-tied models. The default is `0.02`.
#'
#' @return A named list with `regime`, either `"gap_dominated"` or
#'   `"train_error_dominated"`; `escalate_to_cv`, a logical flag that is `TRUE`
#'   when more than one model is within `.tie_tol` of the best testing RMSE; and
#'   `summary_tbl`, a tibble sorted by increasing testing RMSE with columns
#'   `.model_id`, `.model_type`, `training`, `testing`, and `gen_gap`.
#'
#' @references Nikolaos Nikolaou (2026). Can we skip validation? A cross-family,
#'   cost-aware study of generalization measures for model selection.
#'   arXiv:2612.00586. <https://arxiv.org/abs/2612.00586>.
#'
#' @examples
#' models <- fast_regression(
#'   mtcars,
#'   recipes::recipe(mpg ~ disp + hp + wt, data = mtcars),
#'   .parsnip_fns = "linear_reg",
#'   .parsnip_eng = c("lm", "glm")
#' )
#' diagnose_selection_regime(models)
#'
#' @name diagnose_selection_regime
NULL

#' @export
#' @rdname diagnose_selection_regime
diagnose_selection_regime <- function(.model_tbl, .tie_tol = 0.02) {
  if ((!inherits(.model_tbl, "fst_reg_tbl") &&
       !inherits(.model_tbl, "tidyaml_mod_spec_tbl")) ||
      !is.data.frame(.model_tbl)) {
    rlang::abort("`.model_tbl` must be from `fast_regression()`.")
  }
  required <- c(".model_id", ".parsnip_engine", ".parsnip_fns", "pred_wflw")
  if (!all(required %in% names(.model_tbl)) || !is.list(.model_tbl$pred_wflw)) {
    rlang::abort("`.model_tbl` must contain model IDs, model specifications, and a `pred_wflw` list.")
  }
  check_audit_number(.tie_tol, ".tie_tol", min = 0)

  ids <- .model_tbl$.model_id
  if (!is_numeric_audit_column(ids) || any(!is.finite(ids)) || anyDuplicated(ids)) {
    rlang::abort("`.model_tbl` must contain finite and unique `.model_id` values.")
  }
  keep <- !purrr::map_lgl(.model_tbl$pred_wflw, is.null)
  if (!any(keep)) {
    rlang::abort("No usable testing predictions were found in `.model_tbl`.")
  }

  model_tbl <- .model_tbl[keep, , drop = FALSE]
  ids <- ids[keep]
  assessments <- purrr::map2(
    model_tbl$pred_wflw,
    ids,
    selection_regime_assessment
  )
  summary_tbl <- purrr::map2_dfr(assessments, seq_along(assessments), function(x, i) {
    dplyr::tibble(
      .model_id = ids[[i]],
      .model_type = paste(
        model_tbl$.parsnip_engine[[i]],
        model_tbl$.parsnip_fns[[i]],
        sep = " - "
      ),
      training = x$training,
      testing = x$testing,
      gen_gap = x$testing - x$training
    )
  }) |>
    dplyr::arrange(.data$testing)

  log_var_train <- selection_regime_variance(summary_tbl$training)
  log_var_gap <- selection_regime_variance(summary_tbl$gen_gap)
  best_testing <- summary_tbl$testing[[1L]]
  near_ties <- sum(summary_tbl$testing - best_testing <= .tie_tol)

  list(
    regime = if (log_var_gap > log_var_train) "gap_dominated" else "train_error_dominated",
    escalate_to_cv = near_ties > 1L,
    summary_tbl = summary_tbl
  )
}

selection_regime_assessment <- function(predictions, id) {
  if (!is.data.frame(predictions) ||
    !all(c(".data_type", ".value") %in% names(predictions)) ||
    !is_numeric_audit_column(predictions$.value) ||
    anyNA(predictions$.data_type) ||
    !all(predictions$.data_type %in% c("actual", "training", "testing"))) {
    rlang::abort(paste("Invalid prediction table for model ID", id))
  }

  type <- predictions$.data_type
  if (is.unsorted(match(type, c("actual", "training", "testing")))) {
    rlang::abort(paste("Invalid prediction block order for model ID", id))
  }
  n_train <- sum(type == "training")
  n_test <- sum(type == "testing")
  actual <- as.double(predictions$.value[type == "actual"])
  if (n_train == 0L || n_test == 0L) {
    rlang::abort(paste("Prediction table needs training and testing rows for model ID", id))
  }
  if (length(actual) != n_train + n_test) {
    rlang::abort(paste("Prediction table has inconsistent row counts for model ID", id))
  }

  train_truth <- actual[seq_len(n_train)]
  test_truth <- actual[n_train + seq_len(n_test)]
  train_estimate <- as.double(predictions$.value[type == "training"])
  test_estimate <- as.double(predictions$.value[type == "testing"])
  if (any(!is.finite(c(train_truth, test_truth, train_estimate, test_estimate)))) {
    rlang::abort(paste("Training and testing outcomes and predictions must be finite for model ID", id))
  }

  train_errors <- train_estimate - train_truth
  test_errors <- test_estimate - test_truth
  if (any(!is.finite(c(train_errors, test_errors)))) {
    rlang::abort(paste("Residual subtraction produced non-finite values for model ID", id))
  }

  list(
    training = selection_regime_rmse(train_errors),
    testing = selection_regime_rmse(test_errors)
  )
}

selection_regime_rmse <- function(errors) {
  if (any(!is.finite(errors))) {
    rlang::abort("RMSE residuals must be finite.")
  }
  scale <- max(abs(errors))
  if (scale == 0) {
    return(0)
  }
  scale * sqrt(mean((errors / scale)^2))
}

selection_regime_variance <- function(x) {
  if (length(x) < 2L) {
    return(-Inf)
  }
  scale <- max(abs(x))
  if (scale == 0) {
    return(-Inf)
  }
  scaled_variance <- stats::var(x / scale)
  if (scaled_variance == 0) {
    -Inf
  } else {
    2 * log(scale) + log(scaled_variance)
  }
}
