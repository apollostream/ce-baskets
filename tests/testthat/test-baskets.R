for (f in c("load", "prices", "baskets")) source(file.path(root, "R", paste0(f, ".R")))
m <- ucc_map(file.path(root, "data", "raw"))
test_that("each code has exactly one category", {
  expect_false(any(duplicated(m$ucc)))
  expect_setequal(setdiff(unique(m$cat), "pensions"), CATS)
  expect_equal(m$cat[m$ucc == "790210"], "food_home")
  expect_equal(m$factor[m$ucc == "005420"], 4)
})
test_that("annual sums, refunds and dropped households are handled", {
  e <- data.table(NEWID = rep(sprintf("0000001%d", 1:4), each = 2), ucc = rep(c("210110", "790210"), 4),
                  ref_year = 2024L, ref_month = 6L, cost = rep(c(100, 50), 4))
  e <- rbind(e, data.table(NEWID = "00000011", ucc = "560110", ref_year = 2024L, ref_month = 6L, cost = -30))
  one <- data.table(cat = c(CATS, "all"), year = 2024L, month = 6L, cpi = 1)
  b <- annual_spending(e, m, cpi = one, ref = setNames(rep(1, 13), c(CATS, "all")))
  expect_equal(b$housing, 400); expect_equal(b$food_home, 200)
  expect_equal(b$health, 0); expect_equal(attr(b, "n_negative")[["health"]], 1)
  expect_equal(b$total, sum(unlist(b[, ..CATS])))
})
test_that("raking hits every margin", {
  set.seed(1); s <- data.table(a = sample(1:2, 500, TRUE), b = sample(1:3, 500, TRUE)); w <- runif(500)
  t <- list(a = c("1" = .3, "2" = .7), b = c("1" = .2, "2" = .5, "3" = .3))
  r <- rake(s, w, t); p <- tapply(r, s$a, sum) / sum(r); q <- tapply(r, s$b, sum) / sum(r)
  expect_equal(unname(c(p)), c(.3, .7), tolerance = 1e-4); expect_equal(unname(c(q)), c(.2, .5, .3), tolerance = 1e-4)
})
skip_if_not(file.exists(file.path(root, "data/derived/baskets.rds")))
b <- readRDS(file.path(root, "data/derived/baskets.rds"))
test_that("real baskets are coherent", {
  expect_gt(sum(b$end_year == 2024), 1000); expect_gt(sum(b$end_year < 2024), 4000)
  expect_equal(b$total, rowSums(as.matrix(b[, ..CATS])), tolerance = 1e-8)
  expect_false(anyDuplicated(b$cu_id) > 0)
  expect_true(all(b$n_int == 4)); expect_true(all(as.matrix(b[, ..CATS]) >= 0))
})
test_that("drawn states stay inside the known area", {
  d <- draw_states(b, m = 2, seed = 3)
  k <- b$state == "" & b$division != ""
  expect_true(all(STATE_DIV[d[k, 1]] == b$division[k])); expect_false(any(d == ""))
  expect_equal(d[b$state != "", 1], b$state[b$state != ""])
})
