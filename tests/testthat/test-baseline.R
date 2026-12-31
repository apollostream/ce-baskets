for (f in c("scales","model_baseline")) source(file.path(root, "R", paste0(f, ".R")))
set.seed(4); n <- 3000
X <- data.frame(log_inc = rnorm(n, 11, .8), low = 0, log_size = log(sample(1:5, n, TRUE)), kids = 0, age = sample(25:85, n, TRUE), owned = rep(0:1, n / 2), renter = rep(1:0, n / 2), logp = 0)
m <- fit_baseline(X, runif(n, .5, 1.5))
test_that("matches share tenure and reach the minimum sample", {
  r <- match_baseline(m, X[1, ]); expect_true(all(X$renter[r$j] == X$renter[1])); expect_gte(r$n_eff, 100 - 1e-6); expect_false(match_baseline(m, transform(X[1, ], log_inc = 11, log_size = log(2), age = 50))$weak)
})
test_that("rare households are called weak", {
  expect_true(match_baseline(m, transform(X[1, ], log_size = log(9)))$weak); expect_true(match_baseline(m, transform(X[1, ], log_inc = log(3e6)))$weak)
})
test_that("income cannot help rank itself", expect_error(fit_baseline(X, rep(1, n), use_income = FALSE)))
