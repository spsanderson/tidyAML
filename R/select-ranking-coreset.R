#' Select a Ranking-Preserving Regression Coreset
#'
#' @family Model_Generator
#' @author Steven P. Sanderson II, MPH
#' @description Select a compact regression training set that preserves the
#'   ranking of anchor model configurations.
#' @details The function first fits the requested regression model
#'   configurations on the complete training data. It then samples candidate
#'   subsets without replacement and preserves their original row order, so
#'   order-sensitive splits such as `"initial_time_split"` respect the input
#'   order. It refits the same configurations on each subset and scores the
#'   Spearman correlation between the full-data and subset RMSE rankings. Each
#'   ranking uses only predictions and observed outcomes from that fit's
#'   testing split. The candidate with the highest finite correlation is
#'   returned. Model configurations and split controls are passed to
#'   [fast_regression()], so callers can choose the parsnip
#'   functions, engines, split type, and split arguments for both anchor and
#'   candidate fits.
#'   Supplying `.seed` makes the search reproducible without changing the
#'   caller's random-number state. At least two usable model configurations are
#'   required for a ranking, and candidates without a finite correlation are
#'   retained in the diagnostics but cannot be selected.
#' @param .train_data A data frame containing the regression outcome and
#'   predictors used by `.rec_obj`.
#' @param .rec_obj A [recipes::recipe()] describing the regression problem.
#' @param .parsnip_fns Character vector of parsnip model functions passed to
#'   [fast_regression()]. The default, `"all"`, requests all supported
#'   regression functions.
#' @param .parsnip_eng Character vector of parsnip engines passed to
#'   [fast_regression()]. The default uses `"lm"`, `"glmnet"`, and
#'   `"rpart"`.
#' @param .split_type A split function name supported by `rsample`, passed to
#'   [fast_regression()].
#' @param .split_args Optional list of arguments passed to the selected
#'   `rsample` split function.
#' @param .coreset_prop Proportion of rows to sample for each candidate. Must
#'   be greater than zero and no greater than one. Candidate size is at least
#'   30 rows when the training data contain that many rows.
#' @param .n_candidates Positive integer number of random candidate subsets to
#'   evaluate.
#' @param .seed Optional integer seed for fitting and candidate sampling. A
#'   supplied seed leaves the caller's R random-number state unchanged.
#' @return A named list with class `rpc_coreset`, containing `data`, the
#'   selected candidate data frame; `rho`, its Spearman rank correlation;
#'   `indices`, the selected row positions; `full_scores`, the anchor RMSE
#'   table; `candidate_scores`, diagnostics for every candidate; and the model
#'   and split controls used for the search.
#' @examples
#' library(recipes)
#'
#' rec <- recipe(mpg ~ disp + hp + wt, data = mtcars)
#' coreset <- select_ranking_coreset(
#'   mtcars, rec,
#'   .parsnip_fns = c("linear_reg", "decision_tree"),
#'   .parsnip_eng = c("lm", "rpart"),
#'   .split_type = "initial_split",
#'   .split_args = list(prop = 0.75),
#'   .coreset_prop = 0.5,
#'   .n_candidates = 3L,
#'   .seed = 288L
#' )
#' coreset$data
#' coreset$rho
#' @name select_ranking_coreset
NULL

#' @export
#' @rdname select_ranking_coreset
select_ranking_coreset <- function(.train_data, .rec_obj,
                                   .parsnip_fns = "all",
                                   .parsnip_eng = c("lm", "glmnet", "rpart"),
                                   .split_type = "initial_split",
                                   .split_args = NULL,
                                   .coreset_prop = 0.25,
                                   .n_candidates = 10L,
                                   .seed = NULL) {
  if (!is.data.frame(.train_data) || nrow(.train_data) < 2L) {
    rlang::abort("`.train_data` must be a data frame with at least two rows.")
  }
  if (!inherits(.rec_obj, "recipe")) {
    rlang::abort("`.rec_obj` must be a recipes recipe.")
  }
  check_rpc_choices(.parsnip_fns, ".parsnip_fns")
  check_rpc_choices(.parsnip_eng, ".parsnip_eng")
  if (!is.character(.split_type) || length(.split_type) != 1L ||
    is.na(.split_type) || !nzchar(.split_type)) {
    rlang::abort("`.split_type` must be one non-empty character string.")
  }
  if (!is.null(.split_args) && !is.list(.split_args)) {
    rlang::abort("`.split_args` must be a list or NULL.")
  }
  check_audit_number(.coreset_prop, ".coreset_prop", min = 0, max = 1)
  if (.coreset_prop <= 0) {
    rlang::abort("`.coreset_prop` must be greater than zero.")
  }
  check_audit_number(.n_candidates, ".n_candidates", min = 1, integer = TRUE)

  data <- dplyr::as_tibble(.train_data)
  n_sub <- min(nrow(data), max(30L, floor(nrow(data) * .coreset_prop)))

  with_audit_seed(.seed, {
    full_fit <- fast_regression(
      .data = data,
      .rec_obj = .rec_obj,
      .parsnip_fns = .parsnip_fns,
      .parsnip_eng = .parsnip_eng,
      .split_type = .split_type,
      .split_args = .split_args
    )
    full_scores <- rpc_regression_scores(full_fit, "rmse_full")
    if (sum(is.finite(full_scores$rmse_full)) < 2L) {
      rlang::abort("The anchor fit needs at least two usable model configurations.")
    }

    candidates <- purrr::map(seq_len(.n_candidates), function(candidate) {
      indices <- sort(sample.int(nrow(data), size = n_sub))
      sub_data <- data[indices, , drop = FALSE]
      sub_fit <- fast_regression(
        .data = sub_data,
        .rec_obj = .rec_obj,
        .parsnip_fns = .parsnip_fns,
        .parsnip_eng = .parsnip_eng,
        .split_type = .split_type,
        .split_args = .split_args
      )
      sub_scores <- rpc_regression_scores(sub_fit, "rmse_sub")
      paired <- dplyr::inner_join(full_scores, sub_scores, by = ".model_id")
      rho <- rpc_rank_correlation(paired$rmse_full, paired$rmse_sub)

      list(
        candidate = as.integer(candidate),
        rho = rho,
        data = sub_data,
        indices = indices,
        n_rows = nrow(sub_data),
        n_models = sum(is.finite(paired$rmse_full) & is.finite(paired$rmse_sub))
      )
    })

    candidate_scores <- purrr::map_dfr(candidates, function(entry) {
      dplyr::tibble(
        candidate = entry$candidate,
        rho = entry$rho,
        n_rows = entry$n_rows,
        n_models = entry$n_models
      )
    })
    usable <- is.finite(candidate_scores$rho)
    if (!any(usable)) {
      rlang::abort("No candidate subset produced a finite ranking correlation.")
    }
    best_id <- which.max(ifelse(usable, candidate_scores$rho, -Inf))
    best <- candidates[[best_id]]
    result <- list(
      data = best$data,
      rho = best$rho,
      indices = best$indices,
      full_scores = full_scores,
      candidate_scores = candidate_scores,
      parsnip_fns = .parsnip_fns,
      parsnip_eng = .parsnip_eng,
      split_type = .split_type,
      split_args = .split_args
    )
    class(result) <- c("rpc_coreset", "list")
    result
  })
}

check_rpc_choices <- function(x, arg) {
  if (!is.character(x) || length(x) == 0L || anyNA(x) || any(!nzchar(x))) {
    rlang::abort(paste0("`", arg, "` must be a non-empty character vector."))
  }
  invisible(x)
}

rpc_regression_scores <- function(model_tbl, score_name) {
  if (!all(c(".model_id", "pred_wflw") %in% names(model_tbl))) {
    return(dplyr::tibble(.model_id = integer(), !!score_name := numeric()))
  }
  scores <- purrr::map_dbl(model_tbl$pred_wflw, rpc_prediction_rmse)
  dplyr::tibble(.model_id = model_tbl$.model_id, !!score_name := scores)
}

rpc_prediction_rmse <- function(predictions) {
  if (!is.data.frame(predictions) ||
    !all(c(".data_type", ".value") %in% names(predictions)) ||
    anyNA(predictions$.data_type) || !is_numeric_audit_column(predictions$.value)) {
    return(NA_real_)
  }
  type <- predictions$.data_type
  actual_rows <- which(type == "actual")
  n_train <- sum(type == "training")
  predicted <- predictions$.value[type == "testing"]
  n_test <- length(predicted)
  if (n_test == 0L || length(actual_rows) != n_train + n_test) {
    return(NA_real_)
  }

  # The prediction table stores training actuals before testing actuals.
  actual <- predictions$.value[actual_rows[n_train + seq_len(n_test)]]
  if (any(!is.finite(actual)) || any(!is.finite(predicted))) {
    return(NA_real_)
  }
  score <- yardstick::rmse_vec(actual, predicted, na_rm = FALSE)
  if (length(score) != 1L || !is.finite(score)) NA_real_ else score
}

rpc_rank_correlation <- function(full, subset) {
  valid <- is.finite(full) & is.finite(subset)
  if (sum(valid) < 2L) {
    return(NA_real_)
  }
  rho <- suppressWarnings(stats::cor(full[valid], subset[valid], method = "spearman"))
  if (length(rho) != 1L || !is.finite(rho)) NA_real_ else rho
}
