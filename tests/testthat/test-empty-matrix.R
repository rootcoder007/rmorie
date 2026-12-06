# An empty design matrix must be refused, not indexed.
#
# &X[0] on a matrix with no values is R's "subscript out of bounds": a warning,
# and under options(warn = 2) an error. The same class as the ML-DSA verify fix
# and the empty-message decrypt fix; a stress run found this one by calling the
# tree builder with a zero-row matrix. The builder is internal, hence `:::`.

test_that("morie_tree_fit_cpp refuses a matrix with no rows or no columns", {
  fit <- rmorie:::morie_tree_fit_cpp
  withr::with_options(list(warn = 2), {
    expect_error(
      fit(matrix(numeric(0), nrow = 0, ncol = 2), numeric(0), numeric(0),
          3L, 5L, 1L, 0.01, 1, 1),
      "at least one row and one column"
    )
    expect_error(
      fit(matrix(numeric(0), nrow = 0, ncol = 0), numeric(0), numeric(0),
          3L, 5L, 1L, 0.01, 1, 1),
      "at least one row and one column"
    )
  })
})

test_that("a one-row matrix still fits, so the guard is not over-broad", {
  fit <- rmorie:::morie_tree_fit_cpp
  out <- fit(matrix(c(1, 2), nrow = 1), 0, 0, 1L, 1L, 1L, 0.01, 1, 1)
  expect_true(is.list(out))
})
