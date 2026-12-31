for (f in c("load", "prices", "baskets", "split")) source(file.path(root, "R", paste0(f, ".R")))
test_that("split is by last interview and shares no household", {
  b <- data.table(cu_id = as.character(1:6), end_year = c(2022, 2023, 2024, 2024, 2025, 2026))
  s <- split_by_end(b)
  expect_equal(s$train$cu_id, c("1", "2")); expect_equal(s$test$cu_id, c("3", "4"))
  expect_length(intersect(s$train$cu_id, s$test$cu_id), 0); expect_equal(nrow(s$y2025), 2)
  expect_error(split_by_end(rbind(b, b[1])))
})
