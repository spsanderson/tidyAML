# Exercise the installed shift probe without attaching tidyAML.
stopifnot(!"package:tidyAML" %in% search())

if (requireNamespace("glmnet", quietly = TRUE)) {
  data <- withr::with_seed(292L, {
    x <- stats::rnorm(120)
    z <- stats::rnorm(120)
    dplyr::tibble(outcome = factor(x + z + stats::rnorm(120) > 0), x = x, z = z)
  })
  fit <- workflows::workflow() |>
    workflows::add_formula(outcome ~ x + z) |>
    workflows::add_model(parsnip::logistic_reg()) |>
    parsnip::fit(data = data[1:60, ])
  anchor <- data[61:90, ]
  result <- tidyAML::probe_harmful_shift(fit, anchor, data[91:120, c("x", "z")], "outcome")
  stopifnot(
    nrow(result) == 1L,
    all(is.finite(unlist(result, use.names = FALSE))),
    identical(result$delta, result$post_probe_anchor_loss - result$baseline_anchor_loss),
    !"package:tidyAML" %in% search()
  )
}
