source(file.path(root, "R", "prices.R"))

test_that("price adjustment has the right direction and inverts", {
  expect_equal(to_base(110, 110, 1), 100)
  expect_equal(to_base(110, 110, 0), 110)
  expect_equal(from_base(to_base(87, 93.4, .4), 93.4, .4), 87)
})

test_that("household-type parity is a share-weighted geometric mean", {
  expect_equal(type_parity(c(100, 150, 100, 100), c(.5, 0, .2, .3)), 100)
  expect_equal(type_parity(c(100, 144, 100, 100), c(.5, .5, 0, 0)), 120)
  expect_error(type_parity(c(100, 150, 100, 100), c(.5, .5, .2, .3)))
})

test_that("RPP table is complete and matches BEA's file", {
  r <- load_rpp(file.path(root, "data", "prices"))
  expect_setequal(unique(r$item), c("all", "goods", "housing", "utilities", "services"))
  expect_equal(length(unique(r$state)), 51)
  expect_false(anyNA(r$rpp))
  expect_equal(r$rpp[r$state == "AL" & r$year == 2024 & r$item == "all"], 89.414)
})

test_that("CPI covers every category and keeps the uncollected month missing", {
  p <- load_cpi(file.path(root, "data", "prices"))
  expect_setequal(unique(p$cat), c(CATS, "all"))
  a <- p[p$cat == "all", ]
  expect_equal(round(mean(a$cpi[a$year == 2024]), 3), 313.689)
  expect_true(is.na(a$cpi[a$year == 2025 & a$month == 10]))
  expect_equal(sum(is.na(a$cpi)), 1)
})
