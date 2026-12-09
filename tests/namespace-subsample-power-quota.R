# Exercise the installed subsampling helper without attaching tidyAML.
stopifnot(!"package:tidyAML" %in% search())

if (requireNamespace("tidyAML", quietly = TRUE)) {
  data <- dplyr::tibble(
    outcome = factor(c(rep("common", 8L), rep("rare", 2L))),
    value = seq_len(10L)
  )
  set.seed(290L)
  result <- tidyAML::subsample_power_quota(data, "outcome", 6L, 0.5)
  stopifnot(
    nrow(result) == 6L,
    identical(dplyr::count(result, outcome)$n, c(4L, 2L)),
    !"package:tidyAML" %in% search()
  )
}
