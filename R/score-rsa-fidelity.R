#' Score RSA Fidelity Against Testing Predictions
#'
#' @description Compute a representation-sensitivity alignment (RSA) score for
#'   the testing predictions stored in a `fast_regression()` model table.
#'
#' @details For each fitted model, the testing predictions are split at `.q`
#'   into high- and low-prediction groups. Each numeric test feature is scored
#'   with the two-sample Kolmogorov-Smirnov statistic between those groups. The
#'   resulting feature-level sensitivities are compared with the sensitivities
#'   induced by the observed testing outcomes. `rsa_l1_error` is the L1 distance
#'   between those sensitivity vectors, so smaller values indicate closer
#'   representation fidelity. `test_rmse` is calculated from the same testing
#'   predictions and observed outcomes. Models are returned in ascending
#'   `test_rmse`, then ascending `rsa_l1_error` order.
#'
#' @family Validation
#' @author Steven P. Sanderson II, MPH
#'
#' @param .model_tbl A fitted regression model table returned by
#'   [fast_regression()]. It must contain the `pred_wflw` prediction list.
#' @param .test_features A data frame containing the numeric test-set features
#'   in the same row order as the testing predictions in `.model_tbl`.
#' @param .q A single numeric quantile strictly between 0 and 1 used to define
#'   the high-prediction group. The default is `0.5`.
#'
#' @return A tibble with one row per usable model and columns `.model_id`,
#'   `.model_type`, `rsa_l1_error`, and `test_rmse`, sorted by test RMSE and
#'   RSA L1 error. Lower scores are better.
#'
#' @seealso [extract_wflw_pred()]
#'
#' @references Dmitriy Kolyukhin (2026). Model-Free Validation of Machine
#'   Learning Surrogate Models Using Regional Sensitivity Analysis.
#'   arXiv:2612.06612. <https://arxiv.org/abs/2612.06612>.
#'   The implementation was requested in tidyAML issue #301:
#'   <https://github.com/spsanderson/tidyAML/issues/301>.
#'
#' @examples
#' \dontrun{
#' split <- withr::with_seed(1L, rsample::initial_split(mtcars))
#' models <- withr::with_seed(1L, fast_regression(
#'   mtcars,
#'   recipes::recipe(mpg ~ wt + hp, data = mtcars),
#'   .parsnip_fns = "linear_reg",
#'   .parsnip_eng = "lm"
#' ))
#' test_features <- rsample::testing(split)[, c("wt", "hp")]
#' score_rsa_fidelity(models, test_features)
#' }
#'
#' @name score_rsa_fidelity
#' @rdname score_rsa_fidelity
#' @export
score_rsa_fidelity <- function(.model_tbl, .test_features, .q = 0.5) {
  if ((!inherits(.model_tbl, "fst_reg_tbl") &&
       !inherits(.model_tbl, "tidyaml_mod_spec_tbl")) ||
      !is.data.frame(.model_tbl)) {
    rlang::abort("`.model_tbl` must be a fitted regression model table.")
  }
  required <- c(".model_id", ".parsnip_engine", ".parsnip_fns", "pred_wflw")
  if (!all(required %in% names(.model_tbl)) || !is.list(.model_tbl$pred_wflw)) {
    rlang::abort("`.model_tbl` must contain model specifications and a `pred_wflw` list.")
  }
  if (anyDuplicated(.model_tbl$.model_id)) {
    rlang::abort("`.model_tbl` must contain unique `.model_id` values.")
  }
  if (!is.numeric(.q) || length(.q) != 1L || is.na(.q) ||
      !is.finite(.q) || .q <= 0 || .q >= 1) {
    rlang::abort("`.q` must be one finite number strictly between 0 and 1.")
  }
  if (!is.data.frame(.test_features) || nrow(.test_features) == 0L) {
    rlang::abort("`.test_features` must be a non-empty data frame.")
  }

  numeric_features <- names(.test_features)[
    purrr::map_lgl(.test_features, is.numeric)
  ]
  if (length(numeric_features) == 0L) {
    rlang::abort("`.test_features` must contain at least one numeric feature column.")
  }
  if (any(purrr::map_lgl(.test_features[numeric_features], ~ any(!is.finite(.x))))) {
    rlang::abort("Numeric `.test_features` columns must contain only finite values.")
  }

  usable <- !purrr::map_lgl(.model_tbl$pred_wflw, is.null)
  if (!any(usable)) {
    rlang::abort("No usable predictions were found in `.model_tbl`.")
  }
  model_tbl <- .model_tbl[usable, , drop = FALSE]
  predictions <- extract_wflw_pred(model_tbl)

  scored <- purrr::map_dfr(seq_len(nrow(model_tbl)), function(i) {
    model_id <- model_tbl$.model_id[[i]]
    model_predictions <- predictions[predictions$.model_id == model_id, , drop = FALSE]
    actual <- model_predictions$.value[
      model_predictions$.data_category == "actual" &
        model_predictions$.data_type == "actual"
    ]
    testing <- model_predictions$.value[
      model_predictions$.data_category == "predicted" &
        model_predictions$.data_type == "testing"
    ]

    if (!is.numeric(actual) || !is.numeric(testing) || length(testing) == 0L ||
        length(actual) < length(testing)) {
      rlang::abort(paste("Testing predictions are malformed for model ID", model_id))
    }
    if (length(testing) != nrow(.test_features)) {
      rlang::abort(paste(
        "`.test_features` rows must match testing predictions for model ID",
        model_id
      ))
    }

    y_true <- utils::tail(actual, length(testing))
    if (any(!is.finite(y_true)) || any(!is.finite(testing))) {
      rlang::abort(paste(
        "Testing outcomes and predictions must be finite for model ID",
        model_id
      ))
    }

    rsa_pred <- rsa_sensitivity_vector(testing, .test_features[numeric_features], .q)
    rsa_true <- rsa_sensitivity_vector(y_true, .test_features[numeric_features], .q)

    dplyr::tibble(
      .model_id = model_id,
      .model_type = paste0(
        model_tbl$.parsnip_engine[[i]],
        " - ",
        model_tbl$.parsnip_fns[[i]]
      ),
      rsa_l1_error = sum(abs(rsa_true - rsa_pred)),
      test_rmse = sqrt(mean((testing - y_true)^2))
    )
  })

  dplyr::arrange(scored, .data$test_rmse, .data$rsa_l1_error)
}

rsa_sensitivity_vector <- function(y, features, q) {
  high <- y >= stats::quantile(y, probs = q, names = FALSE)
  if (all(high) || all(!high)) {
    rlang::abort("RSA quantile must produce both high and low prediction groups.")
  }

  purrr::map_dbl(features, function(x) {
    as.numeric(suppressWarnings(stats::ks.test(x[high], x[!high])$statistic))
  })
}
