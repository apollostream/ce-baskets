for (f in c("load","prices","scales","baskets","features","score","theta","model_baseline")) source(file.path(root, "R", paste0(f, ".R")))
test_that("true distribution beats a shifted one and covers correctly", {
  set.seed(1); y <- rlnorm(10000, 3, .6); q <- qlnorm(QS, 3, .6)
  a <- mean(vapply(y, function(v) pinball(q, v), 1)); s <- mean(vapply(y, function(v) pinball(q * 1.2, v), 1))
  expect_lt(a, s); expect_gt(mean(y >= q[2] & y <= q[18]), .78); expect_lt(mean(y >= q[2] & y <= q[18]), .82)
})
test_that("weighted quantiles respect weights", {
  expect_equal(wquant(c(1, 2, 3), c(1, 1, 8), .5), 3); expect_equal(wquant(1:100, rep(1, 100), .5), 50)
})
test_that("a model never beats itself", {
  rw <- matrix(runif(4500), 100); x <- runif(100); expect_false(paired_test(x, x, rw)$wins)
})
test_that("repricing inverts and only uses the household's own state", {
  rw <- rpp_wide(load_rpp(file.path(root, "data/prices"))); lp <- cat_logp(rw); th <- setNames(rep(.7, 12), CATS)
  d <- as.data.table(setNames(as.list(rep(100, 12)), CATS)); b <- base_amounts(d, "CA", lp, th)
  expect_equal(unname(reprice(b, "CA", lp, th)), matrix(100, 1, 12)); expect_gt(reprice(b, "CA", lp, th)[, "housing"], reprice(b, "AL", lp, th)[, "housing"])
})
test_that("price pass-through is recovered", {
  set.seed(2); rw <- rpp_wide(load_rpp(file.path(root, "data/prices"))); lp <- cat_logp(rw); n <- 30000
  d <- data.table(state = sample(rownames(rw), n, TRUE), income = exp(rnorm(n, 11, .7)), size = sample(1:5, n, TRUE), age = sample(25:85, n, TRUE),
    kids = 0:1, tenure = sample(c("renter", "owned"), n, TRUE), urban = TRUE, w = 1); d[, urban := runif(n) > .1]
  for (k in CATS) d[, (k) := exp(.4 * log(income) + .6 * lp[state, k] + rnorm(n, 0, .3))]
  expect_equal(estimate_theta(d, lp, rw)[["housing"]], .6, tolerance = .05)
})
