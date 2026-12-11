# Exercise the installed recipe integrity probe without attaching tidyAML.
stopifnot(!"package:tidyAML" %in% search())

rec <- recipes::recipe(mpg ~ ., data = mtcars) |>
  recipes::step_mutate(wt_hp_ratio = wt / (hp + 1e-6))
result <- tidyAML::probe_recipe_integrity(mtcars, rec)

stopifnot(
  identical(
    names(result),
    c("passed", "deterministic", "row_invariant", "target_invariant", "index_invariant")
  ),
  isTRUE(result$passed),
  isTRUE(result$deterministic),
  isTRUE(result$row_invariant),
  isTRUE(result$target_invariant),
  isTRUE(result$index_invariant),
  !"package:tidyAML" %in% search()
)
