#' Probe an Unlabeled Batch for Harmful Shift
#'
#' @family Validation
#' @author Steven P. Sanderson II, MPH
#' @description Measure how a binary classification probe trained on flipped
#'   deployment predictions changes log loss on a labeled reference set.
#' @details Score the deployed workflow on a labeled, in-distribution anchor
#'   set held out from deployment training. Flip its predicted classes on the
#'   deployment batch and fit a `glmnet` logistic probe with penalty `0.01` on
#'   the anchor labels and the flipped batch labels. The deployed workflow is
#'   not refitted. The probe uses the original predictor columns, not the
#'   workflow's preprocessing, and is scored on the same anchor rows it
#'   trains on. Supply complete, finite predictors suitable for logistic
#'   regression. Categorical predictors with only one observed value across
#'   the anchor and batch are omitted from the probe.
#'   The combined anchor labels and flipped batch labels must contain at least
#'   two observations per fitted class.
#'   The loss difference is descriptive: it is not a deployment accuracy
#'   estimate, a p-value, or the calibrated CALD test for PFNs.
#' @param .fitted_wflw A fitted binary classification workflow, such as one
#'   extracted with [extract_wflw_fit()].
#' @param .anchor_df A nonempty data frame with the workflow predictors, any
#'   columns required by its recipe, and a complete factor outcome containing
#'   observations from both fitted classes.
#' @param .new_batch_df A nonempty deployment data frame with the workflow
#'   predictors and any columns required by its recipe. No outcomes are needed;
#'   any supplied outcomes are ignored.
#' @param .outcome_var The name of the workflow's outcome column as a string.
#' @return A one-row tibble with `baseline_anchor_loss`,
#'   `post_probe_anchor_loss`, and `delta` (post-probe minus baseline log loss).
#' @references Nguyen et al., When to Trust a PFN: Detecting Harmful Shift in
#'   Tabular Foundation Models, <https://arxiv.org/abs/2611.34767>.
#' @examples
#' if (requireNamespace("glmnet", quietly = TRUE)) {
#'   data <- withr::with_seed(292L, {
#'     x <- stats::rnorm(120)
#'     z <- stats::rnorm(120)
#'     dplyr::tibble(outcome = factor(x + z + stats::rnorm(120) > 0), x = x, z = z)
#'   })
#'   fit <- workflows::workflow() |>
#'     workflows::add_formula(outcome ~ x + z) |>
#'     workflows::add_model(parsnip::logistic_reg()) |>
#'     parsnip::fit(data = data[1:60, ])
#'   probe_harmful_shift(fit, data[61:90, ], data[91:120, c("x", "z")], "outcome")
#' }
#' @name probe_harmful_shift
NULL

#' @export
#' @rdname probe_harmful_shift
probe_harmful_shift <- function(.fitted_wflw, .anchor_df, .new_batch_df, .outcome_var) {
  workflow_error <- "`.fitted_wflw` must be a fitted binary classification workflow."
  if (!inherits(.fitted_wflw, "workflow") || !workflows::is_trained_workflow(.fitted_wflw)) {
    rlang::abort(workflow_error)
  }
  blueprint <- workflows::extract_mold(.fitted_wflw)$blueprint
  ptypes <- blueprint$ptypes
  outcome <- names(ptypes$outcomes)
  model <- workflows::extract_fit_parsnip(.fitted_wflw)
  classes <- model$lvl
  if (length(outcome) != 1L || length(classes) != 2L || model$spec$mode != "classification") {
    rlang::abort(workflow_error)
  }
  if (!rlang::is_string(.outcome_var) || .outcome_var != outcome) {
    rlang::abort("`.outcome_var` must name the fitted workflow's outcome column.")
  }

  predictors <- names(ptypes$predictors)
  if (length(predictors) == 0L) {
    rlang::abort("The fitted workflow must have at least one predictor.")
  }
  extras <- unlist(lapply(blueprint$extra_role_ptypes, names), use.names = FALSE)
  workflow_columns <- union(predictors, setdiff(extras, outcome))
  anchor <- shift_select_columns(.anchor_df, c(workflow_columns, outcome), ".anchor_df")
  batch <- shift_select_columns(.new_batch_df, workflow_columns, ".new_batch_df")
  truth <- anchor[[outcome]]
  if (!is.factor(truth) || anyNA(truth) || !setequal(unique(as.character(truth)), classes)) {
    rlang::abort("`.anchor_df` must have a complete factor outcome with both fitted classes.")
  }
  truth <- factor(truth, levels = classes)
  anchor[[outcome]] <- truth
  if (!requireNamespace("glmnet", quietly = TRUE)) {
    rlang::abort("Install the `glmnet` package to use `probe_harmful_shift()`.")
  }
  baseline <- shift_anchor_loss(.fitted_wflw, anchor, truth)
  predicted <- stats::predict(.fitted_wflw, new_data = batch, type = "class")
  class_id <- match(predicted$.pred_class, classes)
  if (length(class_id) != nrow(batch) || anyNA(class_id)) {
    rlang::abort("The workflow must predict one fitted class per batch row.")
  }
  probe_columns <- c(predictors, outcome)
  anchor <- anchor[probe_columns]
  batch[[outcome]] <- factor(classes[3L - class_id], levels = classes)
  probe_data <- dplyr::bind_rows(anchor, batch[probe_columns])
  if (any(table(probe_data[[outcome]]) < 2L)) {
    rlang::abort("The anchor and flipped batch labels must contain at least two observations per fitted class.")
  }
  invalid <- vapply(probe_data[predictors], function(x) {
    anyNA(x) || (is.numeric(x) && any(!is.finite(x)))
  }, logical(1))
  if (any(invalid)) {
    columns <- paste(predictors[invalid], collapse = ", ")
    rlang::abort(paste0(
      "Probe predictor columns contain missing or non-finite values: ", columns, "."
    ))
  }
  constant_category <- vapply(probe_data[predictors], function(x) {
    (is.factor(x) || is.character(x)) && all(x == x[1L])
  }, logical(1))
  if (any(constant_category)) {
    keep <- c(predictors[!constant_category], outcome)
    probe_data <- probe_data[keep]
    anchor <- anchor[keep]
  }
  if (ncol(probe_data) == 1L) {
    rlang::abort("The probe needs at least one predictor after removing constant categories.")
  }
  if (ncol(probe_data) == 2L) {
    # glmnet requires at least two design columns; a constant has no effect.
    padding <- make.unique(c(names(probe_data), ".probe_padding"))[[ncol(probe_data) + 1L]]
    probe_data[[padding]] <- 0
    anchor[[padding]] <- 0
  }
  probe <- parsnip::logistic_reg(engine = "glmnet", penalty = 0.01) |>
    parsnip::fit(stats::reformulate(".", response = as.name(outcome)), data = probe_data)
  post <- shift_anchor_loss(probe, anchor, truth)
  dplyr::tibble(
    baseline_anchor_loss = baseline, post_probe_anchor_loss = post, delta = post - baseline
  )
}

shift_select_columns <- function(data, required, arg) {
  if (!is.data.frame(data) || nrow(data) == 0L) {
    rlang::abort(paste0("`", arg, "` must be a nonempty data frame."))
  }
  missing <- setdiff(required, names(data))
  if (length(missing) > 0L) {
    columns <- paste(missing, collapse = ", ")
    rlang::abort(paste0("`", arg, "` is missing required columns: ", columns, "."))
  }
  dplyr::select(dplyr::ungroup(data), dplyr::all_of(required))
}

shift_anchor_loss <- function(fit, anchor, truth) {
  probs <- stats::predict(fit, new_data = anchor, type = "prob")
  event_prob <- probs[[paste0(".pred_", levels(truth)[1L])]]
  if (!is.numeric(event_prob) || length(event_prob) != length(truth) ||
    any(!is.finite(event_prob) | event_prob < 0 | event_prob > 1)) {
    rlang::abort("Expected one finite class probability between 0 and 1 per anchor row.")
  }
  yardstick::mn_log_loss_vec(truth, event_prob, event_level = "first", na_rm = FALSE)
}
