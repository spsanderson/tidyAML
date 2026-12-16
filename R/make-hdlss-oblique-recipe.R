#' Build an HDLSS Oblique-Feature Recipe
#'
#' @family Recipe
#'
#' @author Steven P. Sanderson II, MPH
#'
#' @description Build a [recipes::recipe()] that removes zero-variance
#'   predictors, normalizes numeric predictors, and adds principal-component
#'   features as oblique linear combinations for high-dimensional, low-sample-size
#'   tabular data.
#'
#' @details This helper provides a lightweight `tidymodels` approximation of the
#'   oblique feature mechanism described in DNOF. It does not implement the DNOF
#'   neural forest architecture. The returned recipe estimates all transformations
#'   from the training data during [recipes::prep()] and applies them to new data
#'   during [recipes::bake()]. Original predictors are retained alongside the
#'   principal-component features. During [recipes::prep()], the requested
#'   number of components is capped at the number of available numeric
#'   predictors and the rank available after centering the training data.
#'
#' @param .data A data frame containing the outcome and predictor columns.
#' @param .outcome_var A single character string naming the outcome column.
#' @param .n_oblique A positive integer giving the maximum number of principal
#'   components to add as oblique features. The default is `10L`.
#'
#' @return An untrained [recipes::recipe()] with zero-variance filtering,
#'   numeric normalization, and PCA feature steps.
#'
#' @references Lin, Z., Huang, Z., Xu, Y., Chen, Y., & Liu, K. (2026). DNOF:
#'   Diverse Neural Oblique Forest for High Dimensional, Low Sample Size Tabular
#'   Learning. arXiv. <https://arxiv.org/abs/2612.14618>.
#'
#' @seealso [recipes::step_pca()], [fast_regression()],
#'   [fast_classification()], and
#'   <https://github.com/spsanderson/tidyAML/issues/302>.
#'
#' @examples
#' rec <- make_hdlss_oblique_recipe(mtcars, "mpg", .n_oblique = 3L)
#' trained <- recipes::prep(rec, training = mtcars[1:24, ])
#' recipes::bake(trained, new_data = mtcars[25:32, -1])
#'
#' @name make_hdlss_oblique_recipe
#' @rdname make_hdlss_oblique_recipe
#' @export
make_hdlss_oblique_recipe <- function(.data, .outcome_var, .n_oblique = 10L) {
  check_audit_outcome(.data, .outcome_var)
  check_audit_number(.n_oblique, ".n_oblique", min = 1, integer = TRUE)

  data <- dplyr::as_tibble(.data)
  predictor_names <- setdiff(names(data), .outcome_var)
  numeric_predictors <- predictor_names[
    vapply(data[predictor_names], is.numeric, logical(1))
  ]
  varying_numeric_predictors <- numeric_predictors[
    vapply(
      data[numeric_predictors],
      function(x) dplyr::n_distinct(x, na.rm = TRUE) > 1L,
      logical(1)
    )
  ]
  if (length(varying_numeric_predictors) == 0L) {
    rlang::abort("The data must contain at least one numeric predictor with non-zero variance.")
  }

  roles <- ifelse(names(data) == .outcome_var, "outcome", "predictor")
  rec <- recipes::recipe(data, vars = names(data), roles = roles) |>
    recipes::step_zv(recipes::all_predictors()) |>
    recipes::step_normalize(recipes::all_numeric_predictors())

  recipes::add_step(
    rec,
    step_hdlss_oblique(varying_numeric_predictors, max_comp = .n_oblique)
  )
}

step_hdlss_oblique <- function(columns, max_comp, id = recipes::rand_id("hdlss_oblique")) {
  recipes::step(
    subclass = "hdlss_oblique", role = "predictor", trained = FALSE,
    columns = columns, max_comp = max_comp, num_comp = NA_integer_,
    rotation = NULL, keep_original_cols = TRUE, skip = FALSE, id = id
  )
}

#' @export
#' @importFrom recipes prep
prep.step_hdlss_oblique <- function(x, training, info = NULL, ...) {
  columns <- intersect(x$columns, names(training))
  if (length(columns) == 0L || nrow(training) < 2L) {
    rlang::abort(
      "HDLSS oblique features need at least two training rows and one varying numeric predictor."
    )
  }

  pca <- stats::prcomp(
    training[, columns, drop = FALSE],
    retx = FALSE,
    center = FALSE,
    scale. = FALSE
  )
  tolerance <- pca$sdev[1L] * max(dim(training[, columns, drop = FALSE])) *
    .Machine$double.eps
  rank <- sum(pca$sdev > tolerance)
  num_comp <- min(x$max_comp, length(columns), nrow(training) - 1L, rank)
  if (num_comp < 1L) {
    rlang::abort("HDLSS oblique features need a positive-rank training matrix.")
  }

  x$columns <- columns
  x$num_comp <- num_comp
  x$rotation <- pca$rotation[, seq_len(num_comp), drop = FALSE]
  colnames(x$rotation) <- paste0("PC", seq_len(num_comp))
  x$trained <- TRUE
  x
}

#' @export
#' @importFrom recipes bake
bake.step_hdlss_oblique <- function(object, new_data, ...) {
  generated <- colnames(object$rotation)
  conflict <- intersect(generated, names(new_data))
  if (length(conflict) > 0L) {
    rlang::abort(
      paste("HDLSS oblique output names already exist:", paste(conflict, collapse = ", "))
    )
  }

  features <- as.data.frame(
    as.matrix(new_data[, object$columns, drop = FALSE]) %*% object$rotation
  )
  names(features) <- generated
  dplyr::bind_cols(new_data, dplyr::as_tibble(features))
}

#' @export
#' @importFrom recipes tidy
tidy.step_hdlss_oblique <- function(x, ...) {
  if (!x$trained) {
    return(dplyr::tibble(
      terms = x$columns, value = NA_real_, component = NA_character_, id = x$id
    ))
  }

  dplyr::tibble(
    terms = rep(x$columns, ncol(x$rotation)),
    value = as.vector(x$rotation),
    component = rep(colnames(x$rotation), each = length(x$columns)),
    id = x$id
  )
}

#' @export
print.step_hdlss_oblique <- function(x, ...) {
  cat(
    "HDLSS oblique projection of ", paste(x$columns, collapse = ", "),
    if (x$trained) " [trained]" else "", "\n", sep = ""
  )
  invisible(x)
}

#' @export
#' @importFrom recipes required_pkgs
required_pkgs.step_hdlss_oblique <- function(x, ...) {
  "tidyAML"
}
