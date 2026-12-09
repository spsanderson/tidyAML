#' Subsample Data with Power-Weighted Class Quotas
#'
#' @family Utility
#' @author Steven P. Sanderson II, MPH
#' @description Draw a class-balanced subsample using power-weighted class
#'   quotas.
#' @details Each observed class receives a quota based on its observed size
#'   raised to `.alpha`. The initial allocation gives every class one row, then
#'   distributes the remaining sample budget by largest remainder. Sampling is
#'   without replacement within each class, and quotas are capped at the number
#'   of available rows in that class. Set `.alpha = 0` for equal class quotas,
#'   `.alpha = 1` for proportional quotas, and use values between them for a
#'   compromise between class balance and preserving the input distribution.
#'   The function requires enough sample rows for at least one observation per
#'   observed class. Rows with missing outcome values are excluded from the
#'   sampling frame.
#' @param .data A data frame to subsample.
#' @param .outcome_var A single string naming the class or outcome column.
#' @param .n_sample A positive whole-number sample budget. If it exceeds the
#'   number of rows in `.data`, all available rows are eligible for selection.
#' @param .alpha A finite nonnegative power used to weight class quotas.
#' @return A tibble containing the selected rows, with no more than `.n_sample`
#'   rows and at least one row from each observed class when the input permits.
#' @examples
#' data <- dplyr::tibble(
#'   outcome = factor(c(rep("common", 8), rep("rare", 2))),
#'   value = seq_len(10)
#' )
#'
#' withr::with_seed(290L, {
#'   subsample_power_quota(data, "outcome", .n_sample = 6L, .alpha = 0.5)
#' })
#'
#' @name subsample_power_quota
NULL

#' @export
#' @rdname subsample_power_quota
subsample_power_quota <- function(.data, .outcome_var, .n_sample = 2000L, .alpha = 0.5) {
  if (!is.data.frame(.data) || nrow(.data) == 0L || anyDuplicated(names(.data))) {
    rlang::abort("`.data` must be a nonempty data frame with unique column names.")
  }
  if (!is.character(.outcome_var) || length(.outcome_var) != 1L ||
    is.na(.outcome_var) || !nzchar(.outcome_var) || !.outcome_var %in% names(.data)) {
    rlang::abort("`.outcome_var` must name one existing outcome column.")
  }
  if (!is.numeric(.n_sample) || length(.n_sample) != 1L ||
    !is.finite(.n_sample) || .n_sample < 1 || .n_sample != trunc(.n_sample) ||
    .n_sample > .Machine$integer.max) {
    rlang::abort("`.n_sample` must be a positive whole number.")
  }
  if (!is.numeric(.alpha) || length(.alpha) != 1L ||
    !is.finite(.alpha) || .alpha < 0) {
    rlang::abort("`.alpha` must be one finite nonnegative number.")
  }

  outcome <- .data[[.outcome_var]]
  if (!is.atomic(outcome) || is.object(outcome) && !is.factor(outcome)) {
    rlang::abort("`.outcome_var` must be an atomic class column.")
  }
  complete_data <- .data[!is.na(outcome), , drop = FALSE]
  if (nrow(complete_data) == 0L) {
    rlang::abort("`.data` must contain at least one observed class.")
  }

  grouped <- complete_data |>
    dplyr::ungroup() |>
    dplyr::group_by(!!rlang::sym(.outcome_var), .drop = TRUE)
  class_sizes <- dplyr::group_size(grouped)
  n_class <- length(class_sizes)
  n_target <- min(as.integer(.n_sample), nrow(complete_data))
  if (n_target < n_class) {
    rlang::abort("`.n_sample` must allow at least one row per observed class.")
  }

  log_sizes <- log(class_sizes)
  if (any(!is.finite(log_sizes))) {
    rlang::abort("`.alpha` produces non-finite class weights.")
  }

  quota <- rep.int(1L, n_class)
  remaining <- n_target - n_class
  while (remaining > 0L) {
    available <- which(quota < class_sizes)
    if (length(available) == 0L) {
      break
    }
    initial_available <- available
    relative_log_weights <- .alpha * (
      log_sizes[initial_available] - max(log_sizes[initial_available])
    )
    if (any(is.nan(relative_log_weights))) {
      rlang::abort("`.alpha` produces non-finite class weights.")
    }
    available_weights <- exp(relative_log_weights)
    if (any(is.nan(available_weights)) || !any(available_weights > 0)) {
      rlang::abort("`.alpha` produces non-finite class weights.")
    }
    raw_quota <- remaining * available_weights / sum(available_weights)
    if (any(!is.finite(raw_quota))) {
      rlang::abort("`.alpha` produces non-finite class quotas.")
    }
    capacity <- class_sizes[available] - quota[available]
    whole_quota <- as.integer(pmin(floor(raw_quota), capacity))
    capped <- whole_quota == capacity
    used <- sum(whole_quota)
    if (used > 0L) {
      quota[available] <- quota[available] + whole_quota
      remaining <- remaining - used
    }
    if (remaining <= 0L) {
      next
    }
    if (any(capped)) {
      next
    }

    available <- which(quota < class_sizes)
    if (length(available) == 0L) {
      break
    }
    remainder_position <- match(available, initial_available)
    remainder <- raw_quota[remainder_position] - floor(raw_quota[remainder_position])
    take <- min(remaining, length(available))
    selected <- available[order(remainder, decreasing = TRUE)[seq_len(take)]]
    quota[selected] <- quota[selected] + 1L
    remaining <- remaining - take
  }

  groups <- dplyr::group_split(grouped, .keep = TRUE)
  purrr::map2_dfr(groups, quota, function(data, n) {
    dplyr::slice_sample(data, n = n, replace = FALSE)
  })
}
