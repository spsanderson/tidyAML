#' Probe a Recipe for Determinism, Leakage, and Index Dependence
#'
#' @family Validation
#' @author Steven P. Sanderson II, MPH
#' @description Check whether a `recipes::recipe()` produces repeatable features,
#'   features that are invariant to row order, and features that do not depend on
#'   perturbed outcomes or an explicit row-index column.
#' @details The recipe is prepped and baked twice on the same data to check
#'   determinism. It is then baked on the same rows in an arbitrary sampled
#'   permutation and restored to the original order before comparison. Up to 64
#'   non-missing outcome values are perturbed and the recipe is re-prepped to
#'   detect own-target leakage.
#'   When `.index_var` is supplied, that numeric column is shifted by 10,000 and
#'   the baked features are compared again. The comparison does not assign row
#'   names, so it is safe for tibbles and avoids the deprecated tibble row-name
#'   assignment warning. The caller's random-number state is preserved while
#'   recipes are prepped or baked.
#' @param .data A non-empty data frame used to prep and bake the recipe.
#' @param .rec_obj An untrained `recipes::recipe()` object.
#' @param .tol A non-negative numeric tolerance passed to [base::all.equal()]
#'   when comparing baked data. The default is `1e-8`.
#' @param .index_var An optional numeric column name that represents a row index.
#'   When supplied, the column is shifted by 10,000 for the index-dependence
#'   probe. The default, `NULL`, skips that separate probe.
#' @return A named list with logical elements `passed`, `deterministic`,
#'   `row_invariant`, `target_invariant`, and `index_invariant`. The index check
#'   is considered passed when `.index_var` is `NULL` because no explicit index
#'   was supplied for that probe.
#' @references Volkova, A., Kuznetsov, M., Oseledets, I., and Khrulkov, V.
#'   (2026). TabDAG: Structured Evolutionary Search for Tabular Feature
#'   Engineering. arXiv:2611.22828. <https://arxiv.org/html/2611.22828v1>.
#' @seealso \url{https://github.com/spsanderson/tidyAML/issues/286}
#' @examples
#' rec_obj <- recipes::recipe(mpg ~ ., data = mtcars) |>
#'   recipes::step_mutate(wt_hp_ratio = wt / (hp + 1e-6))
#'
#' probe_recipe_integrity(mtcars, rec_obj)
#' @name probe_recipe_integrity
NULL

#' @export
#' @rdname probe_recipe_integrity
probe_recipe_integrity <- function(.data, .rec_obj, .tol = 1e-8, .index_var = NULL) {
  if (!is.data.frame(.data) || nrow(.data) == 0L) {
    rlang::abort("`.data` must be a non-empty data frame.")
  }
  if (!inherits(.rec_obj, "recipe")) {
    rlang::abort("`.rec_obj` must be an untrained `recipes::recipe()` object.")
  }
  if (recipes::fully_trained(.rec_obj)) {
    rlang::abort("`.rec_obj` must be an untrained `recipes::recipe()` object.")
  }
  if (!is.numeric(.tol) || length(.tol) != 1L || is.na(.tol) ||
      !is.finite(.tol) || .tol < 0) {
    rlang::abort("`.tol` must be one finite, non-negative number.")
  }

  data <- dplyr::as_tibble(.data)
  if (!is.null(.index_var) &&
      (!rlang::is_string(.index_var) || !.index_var %in% names(data))) {
    rlang::abort("`.index_var` must be the name of a column in `.data`.")
  }
  if (!is.null(.index_var) && !is.numeric(data[[.index_var]])) {
    rlang::abort("`.index_var` must identify a numeric column.")
  }

  prepare_and_bake <- function(training, new_data) {
    trained <- recipes::prep(.rec_obj, training = training)
    list(
      trained = trained,
      baked = recipes::bake(trained, new_data = new_data)
    )
  }
  same_baked_data <- function(x, y) {
    isTRUE(all.equal(
      dplyr::as_tibble(x),
      dplyr::as_tibble(y),
      tolerance = .tol
    ))
  }
  perturb_outcome <- function(x, rows) {
    valid <- rows[!is.na(x[rows])]
    if (is.numeric(x)) {
      valid <- valid[is.finite(x[valid])]
    }
    if (length(valid) == 0L) {
      return(list(values = x, changed = FALSE))
    }

    values <- x
    if (is.factor(x)) {
      outcome_levels <- levels(x)
      if (length(outcome_levels) < 2L) {
        return(list(values = x, changed = FALSE))
      }
      level_id <- match(as.character(x[valid]), outcome_levels)
      level_id <- ifelse(level_id == length(outcome_levels), 1L, level_id + 1L)
      values[valid] <- factor(
        outcome_levels[level_id],
        levels = outcome_levels,
        ordered = is.ordered(x)
      )
    } else if (is.logical(x)) {
      values[valid] <- !x[valid]
    } else if (is.numeric(x) || inherits(x, c("Date", "POSIXt"))) {
      values[valid] <- x[valid] + 1
    } else if (is.character(x)) {
      values[valid] <- paste0(x[valid], "__probe")
    } else {
      return(list(values = x, changed = FALSE))
    }

    list(values = values, changed = !isTRUE(all.equal(x[valid], values[valid])))
  }

  withr::with_preserve_seed({
    original <- prepare_and_bake(data, data)
  repeated <- prepare_and_bake(data, data)
  deterministic <- same_baked_data(original$baked, repeated$baked)

  permutation <- sample.int(nrow(data))
  if (length(permutation) > 1L) {
    identity <- seq_len(nrow(data))
    parity_preserving <- identical(permutation %% 2L, identity %% 2L)
    if (identical(permutation, identity) ||
        (nrow(data) > 2L && identical(permutation, rev(identity))) ||
        parity_preserving) {
      permutation[c(1L, 2L)] <- permutation[c(2L, 1L)]
    }
  }
  baked_permuted <- recipes::bake(
    original$trained,
    new_data = data[permutation, , drop = FALSE]
  )
  baked_unpermuted <- baked_permuted[order(permutation), , drop = FALSE]
  row_invariant <- same_baked_data(original$baked, baked_unpermuted)

  outcome_vars <- original$trained$term_info$variable[
    original$trained$term_info$role == "outcome"
  ]
  valid_target <- rep(TRUE, nrow(data))
  for (outcome_var in intersect(outcome_vars, names(data))) {
    values <- data[[outcome_var]]
    valid <- !is.na(values)
    if (is.numeric(values)) {
      valid <- valid & is.finite(values)
    }
    valid_target <- valid_target & valid
  }
  valid_rows <- which(valid_target)
  probe_rows <- valid_rows[seq_len(min(64L, length(valid_rows)))]
  target_data <- data
  target_changed <- FALSE
  for (outcome_var in intersect(outcome_vars, names(target_data))) {
    perturbed <- perturb_outcome(target_data[[outcome_var]], probe_rows)
    target_data[[outcome_var]] <- perturbed$values
    target_changed <- target_changed || perturbed$changed
  }
  if (!target_changed) {
    target_invariant <- TRUE
  } else {
    target_probe <- prepare_and_bake(target_data, target_data)
    target_features <- dplyr::select(
      original$baked[probe_rows, , drop = FALSE],
      -dplyr::any_of(outcome_vars)
    )
    target_probe_features <- dplyr::select(
      target_probe$baked[probe_rows, , drop = FALSE],
      -dplyr::any_of(outcome_vars)
    )
    target_invariant <- same_baked_data(target_features, target_probe_features)
  }

  index_invariant <- TRUE
  if (!is.null(.index_var)) {
    index_data <- data
    index_data[[.index_var]] <- index_data[[.index_var]] + 10000
    index_probe <- recipes::bake(original$trained, new_data = index_data)
    index_invariant <- same_baked_data(
      original$baked[probe_rows, , drop = FALSE],
      index_probe[probe_rows, , drop = FALSE]
    )
  }

  list(
    passed = isTRUE(
      deterministic && row_invariant && target_invariant && index_invariant
    ),
    deterministic = deterministic,
    row_invariant = row_invariant,
    target_invariant = target_invariant,
    index_invariant = index_invariant
  )
  })
}
