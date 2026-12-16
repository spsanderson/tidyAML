hdlss_fixture <- function() {
  withr::with_seed(302L, {
    dplyr::tibble(
      target = stats::rnorm(40),
      x1 = stats::rnorm(40),
      x2 = stats::rnorm(40),
      x3 = stats::rnorm(40),
      constant = 1,
      group = factor(rep(c("a", "b"), 20))
    )
  })
}

test_that("HDLSS oblique recipe adds PCA features and removes zero-variance predictors", {
  data <- hdlss_fixture()
  rec <- make_hdlss_oblique_recipe(data, "target", .n_oblique = 2L)

  expect_s3_class(rec, "recipe")
  fitted <- recipes::prep(rec, training = data[1:30, ])
  baked <- recipes::bake(fitted, new_data = dplyr::select(data[31:40, ], -target))

  expect_named(baked, c("x1", "x2", "x3", "group", "PC1", "PC2"))
  expect_equal(nrow(baked), 10L)
  expect_true(all(is.finite(as.matrix(dplyr::select(baked, PC1, PC2)))))
})

test_that("HDLSS oblique recipe requires a varying numeric predictor", {
  data <- dplyr::tibble(target = 1:4, constant = 1, group = factor(c("a", "b", "a", "b")))

  expect_error(
    make_hdlss_oblique_recipe(data, "target"),
    "non-zero variance"
  )
})

test_that("HDLSS oblique recipe caps components at the centered-data rank", {
  data <- withr::with_seed(302L, {
    predictors <- as.data.frame(matrix(stats::rnorm(6 * 20), nrow = 6L))
    names(predictors) <- paste0("x", seq_len(ncol(predictors)))
    dplyr::as_tibble(cbind(predictors, target = stats::rnorm(6L)))
  })
  rec <- make_hdlss_oblique_recipe(data, "target", .n_oblique = 10L)

  baked <- recipes::bake(recipes::prep(rec, training = data), new_data = data[, -21])

  expect_length(grep("^PC", names(baked)), 5L)
})

test_that("HDLSS oblique recipe uses the prep training rank", {
  data <- dplyr::tibble(
    target = 1:4,
    x1 = 1:4,
    x2 = 4:1,
    x3 = 2:5
  )
  rec <- make_hdlss_oblique_recipe(data, "target", .n_oblique = 3L)

  baked <- recipes::bake(
    recipes::prep(rec, training = data[1:2, ]),
    new_data = data[3:4, -1]
  )

  expect_length(grep("^PC", names(baked)), 1L)
})
