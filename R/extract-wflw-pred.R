#' Extract A Model Workflow Predictions
#'
#' @family Extractor
#'
#' @author Steven P. Sanderson II, MPH
#'
#' @description Extract a model workflow predictions from a tidyAML model tibble.
#'
#' @details This function allows you to get a model workflow predictions or more from
#' a tibble with a class of `fst_reg_tbl` or `tidyaml_mod_spec_tbl`. It allows you to select the
#' model by the `.model_id` column. You can call the model id's by an integer
#' or a sequence of integers. When `.model_id` is `NULL`, predictions for all
#' models are returned.
#'
#' @param .data The model table that must have class `fst_reg_tbl` or
#' `tidyaml_mod_spec_tbl`.
#' @param .model_id The model number that you want to select, Must be an integer
#' or sequence of integers, ie. `1` or `c(1,3,5)` or `1:2`. When `NULL`, all
#' models are selected.
#'
#' @examples
#' library(recipes)
#'
#' rec_obj <- recipe(mpg ~ ., data = mtcars)
#' frt_tbl <- fast_regression(mtcars, rec_obj, .parsnip_eng = c("lm","glm"),
#'                                            .parsnip_fns = "linear_reg")
#'
#' extract_wflw_pred(frt_tbl, 1)
#' extract_wflw_pred(frt_tbl, 1:2)
#' extract_wflw_pred(frt_tbl)
#'
#' @return
#' A tibble with the chosen model workflow predictions and model identifiers.
#'
#' @name extract_wflw_pred
NULL

#' @export
#' @rdname extract_wflw_pred

extract_wflw_pred <- function(.data, .model_id = NULL){

  mod_tbl <- .data

  # Checks ----
  if (!(inherits(mod_tbl, "tidyaml_mod_spec_tbl") || inherits(mod_tbl, "fst_reg_tbl")) ||
      !is.data.frame(mod_tbl)){
    rlang::abort(
      message = "'.data' must have class of 'fst_reg_tbl'.",
      use_cli_format = TRUE
    )
  }

  if (!all(c(".model_id", ".parsnip_engine", ".parsnip_fns") %in% names(mod_tbl))){
    rlang::abort(
      message = "'.data' must contain model IDs and model specifications.",
      use_cli_format = TRUE
    )
  }

  if (!"pred_wflw" %in% names(mod_tbl)){
    rlang::abort(
      message = "'.data' must contain a 'pred_wflw' column.",
      use_cli_format = TRUE
    )
  }

  if (is.null(.model_id)) {
    rows <- seq_len(nrow(mod_tbl))
  } else {
    if (!is.numeric(.model_id) || length(.model_id) == 0L || anyNA(.model_id) ||
        any(!is.finite(.model_id)) || any(.model_id != trunc(.model_id)) ||
        any(.model_id < 1L)) {
      rlang::abort(
        message = "'.model_id' must be an integer like 1",
        use_cli_format = TRUE
      )
    }
    rows <- match(.model_id, mod_tbl$.model_id)
    if (anyNA(rows)) {
      rlang::abort(
        message = "Requested '.model_id' values must exist in the '.model_id' column.",
        use_cli_format = TRUE
      )
    }
  }

  # Pull it out
  mod_tbl[rows, , drop = FALSE] |>
    dplyr::mutate(.model_type = paste0(.parsnip_engine, " - ", .parsnip_fns)) |>
    dplyr::select(.model_id, .model_type, pred_wflw) |>
    tidyr::unnest(cols = pred_wflw)
    #dplyr::pull(pred_wflw)

}
