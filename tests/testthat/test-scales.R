source(file.path(root, "R", "scales.R"))
test_that("low, zero and negative incomes never reach a logarithm", {
  expect_equal(log_income(c(-10, 0, 4999, 5000))$low_income, c(TRUE, TRUE, TRUE, FALSE))
  expect_true(all(is.na(log_income(c(-10, 0, 4999))$log_inc)))
  expect_equal(log_income(80000)$log_inc, log(80000))
})
test_that("amounts split into any and log amount", {
  expect_equal(log_amount(c(-5, 0, 100))$any, c(FALSE, FALSE, TRUE))
  expect_equal(exp(log_amount(100)$log_amt), 100)
  expect_true(all(is.na(log_amount(c(-5, 0))$log_amt)))
})
test_that("equal income ratios are equal distances", {
  d <- function(a, b) diff(log_income(c(a, b))$log_inc)
  expect_equal(d(40000, 80000), d(100000, 200000))
})
