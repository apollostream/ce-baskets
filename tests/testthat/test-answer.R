skip_if_not(file.exists(file.path(root, "data/derived/model.rds")))
for (f in c("run_models","model_joint","compare","answer")) source(file.path(root, "R", paste0(f, ".R")))
m <- readRDS(file.path(root, "data/derived/model.rds")); cpi <- load_cpi(file.path(root, "data/prices"))
h <- list(income = 90000, size = 2, kids = 0, age = 50, earners = 2, tenure = "mortgage", state = "OH", urban = TRUE, end_year = 2024, end_month = 12)
a0 <- answer(h, list(), m, cpi, n = 1000, reps = 0)
test_that("blank entries stay unknown", { expect_true(all(is.na(a0$spending$yours))); expect_true(all(is.na(a0$spending$percentile))) })
test_that("a median entry ranks near the middle", {
  md <- setNames(as.list(a0$spending$p50[1:12]), CATS); a <- answer(h, md["housing"], m, cpi, n = 1000, reps = 4, cores = 2)
  p <- a$spending$percentile[a$spending$item == "housing"]; expect_gt(p, 45); expect_lt(p, 55); expect_gt(a$spending$se[a$spending$item == "housing"], 0)
  expect_true(is.na(a$spending$yours[a$spending$item == "total"]))
})
test_that("totals appear with and without vehicles", expect_true(all(c("total", "total_ex_vehicles") %in% a0$spending$item)))
test_that("rare households get no bare percentile", { a <- answer(modifyList(h, list(size = 9, kids = 5)), list(housing = 9000), m, cpi, n = 500, reps = 0); expect_true(a$weak); expect_true(is.na(a$spending$percentile[1:12][CATS == "housing"])) })
test_that("bad entries are refused", { expect_error(answer(h, list(housing = -5), m, cpi)); expect_error(answer(modifyList(h, list(end_year = 2030)), list(), m, cpi)); expect_error(answer(h, list(rent = 5), m, cpi)) })
test_that("later dollars are scaled by prices", { f <- period_factor(cpi, 2026, 11); expect_lt(f[["all"]], 1); expect_equal(unname(period_factor(cpi, 2024, 12)[["all"]]), 1) })
test_that("median income ranks near the middle", { a <- answer(modifyList(h, list(income = a0$income$p50)), list(), m, cpi, n = 200, reps = 0); expect_lt(abs(a$income$percentile - 50), 5) })
phone <- load_phone(file.path(root, "data/prices"))
test_that("the housing option needs a housing entry and counts real households", {
  expect_error(answer(h, list(), m, cpi, given_housing = TRUE), "housing payment")
  g <- modifyList(h, list(state = "CA", size = 4, kids = 2, income = 120000)); e <- list(housing = 60000)
  a <- answer(g, e, m, cpi, n = 1000, reps = 0, given_housing = TRUE); b <- answer(g, e, m, cpi, n = 1000, reps = 0)
  expect_true(a$given_housing); expect_false(b$given_housing); expect_lt(a$n_eff, 40); expect_true(a$weak); expect_true(all(is.na(a$spending$percentile))); expect_gt(b$n_eff, 100)
})
test_that("income is not ranked against households of another age", expect_true(answer(modifyList(h, list(tenure = "owned", age = 25, size = 1, earners = 1)), list(), m, cpi, n = 200, reps = 0)$income$weak))
test_that("phone prices temper the utilities index", { f <- period_factor(cpi, 2026, 11)[["utilities"]]; g <- period_factor(cpi, 2026, 11, phone)[["utilities"]]; expect_gt(g, f); expect_lt(g, 1.05) })
test_that("shares need a full budget and are ranked as shares", {
  full <- as.list(a0$spending$p50[1:12] + 1); names(full) <- CATS
  a <- answer(h, full, m, cpi, n = 1000, reps = 0); expect_equal(sum(a$shares$yours), 100); expect_false(anyNA(a$shares$percentile)); expect_true(all(a$shares$p90 <= 100))
  b <- answer(h, full[-1], m, cpi, n = 1000, reps = 0); expect_true(all(is.na(b$shares$yours))); expect_equal(b$spending$percentile[2:12], a$spending$percentile[2:12])
  expect_equal(unname(rowSums(a$baskets[, CATS])), unname(a$baskets[, "total"]))
})
test_that("a loaded budget is ranked the same as when it is typed in", {
  a <- answer(h, list(), m, cpi, n = 1000, reps = 2)
  for (per in c(1, 12)) { y <- as_entered(a$baskets[2, ], per); b <- answer(h, as.list(y), m, cpi, n = 1000, reps = 2); r <- a$example_ranks[[as.character(per)]][[2]]
    expect_equal(r$percentile, c(b$spending$percentile, b$shares$percentile)); expect_equal(r$se, c(b$spending$se, b$shares$se)) }
  tot <- vapply(a$example_ranks[["1"]], function(r) r$percentile[13], 1); expect_false(is.unsorted(tot)); expect_lt(abs(tot[2] - 50), 10)
})
test_that("income traits can be pooled over", {
  a <- answer_income(h, m, cpi, similar = character()); f <- period_factor(cpi, h$end_year, h$end_month)[["all"]]; expect_equal(a$n, sum(m$w > 0)); expect_equal(a$p50 * f, wquant(m$income, m$w, .5)); expect_false(a$weak)
  b <- answer_income(h, m, cpi, similar = "home"); expect_equal(b$n, sum(m$w > 0 & m$X$renter == (h$tenure == "renter") & m$X$owned == (h$tenure == "owned")))
  expect_equal(answer_income(h, m, cpi)$percentile, a0$income$percentile); u <- modifyList(h, list(tenure = "owned", age = 25, size = 1, kids = 0, earners = 1)); expect_true(answer_income(u, m, cpi)$weak); expect_false(answer_income(u, m, cpi, similar = "home")$weak)
})
