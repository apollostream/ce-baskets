for (f in c("load","prices","model_joint")) source(file.path(root, "R", paste0(f, ".R")))
set.seed(7); n <- 4000
X <- data.frame(log_inc = rnorm(n, 11, .6), low = 0, log_size = log(sample(1:4, n, TRUE)), kids = 0, age = sample(25:80, n, TRUE), earners = 1, owned = 0, renter = rep(0:1, n / 2), urban = 1, logp = rnorm(n, 0, .1))
e <- matrix(rnorm(2 * n), n) %*% chol(matrix(c(1, -.5, -.5, 1), 2))
B <- sapply(setNames(CATS, CATS), function(k) exp(8 + rnorm(n, 0, .3))); B[, "housing"] <- exp(9 + .2 * (X$log_inc - 11) + .5 * e[, 1]); B[, "food_away"] <- exp(8 + .2 * (X$log_inc - 11) + .5 * e[, 2]); B[runif(n) < .8, "vehicles"] <- 0
g <- runif(n) < .5; B[, "other"] <- ifelse(g, 9000, 1000); w <- ifelse(g, 4, 1); x0 <- X[1:40, ]; x0$log_inc <- 11 # average many targets: one alone has ~100 matches
check <- function(S, wt, tol = .12) {
  q <- function(k) { o <- order(S[, k]); S[o, k][which(cumsum(wt[o]) >= .5 * sum(wt))[1]] }
  C <- cov.wt(log(S[, c("housing", "food_away")]), wt / sum(wt), cor = TRUE)$cor[1, 2]
  expect_equal(C, -.5, tolerance = .3); expect_equal(q("housing"), exp(9), tolerance = tol)
  expect_equal(sum(wt * (S[, "vehicles"] == 0)) / sum(wt), .8, tolerance = .08); expect_equal(sum(wt * (S[, "other"] == 9000)) / sum(wt), .8, tolerance = .1)
}
test_that("forest recovers the joint distribution and honors survey weights", { r <- match_drf(fit_drf(X, B, w, 500), x0)
  check(B[unlist(lapply(r, `[[`, "j")), ], unlist(lapply(r, `[[`, "w"))) })
test_that("chain recovers the joint distribution", check(do.call(rbind, sim_chain(fit_chain(X, B, w), x0, 100)), rep(1, 4000)))
test_that("discrete network recovers the joint distribution", check(do.call(rbind, sim_bn(fit_bn(X, B, w), x0, 100)), rep(1, 4000), .2))
