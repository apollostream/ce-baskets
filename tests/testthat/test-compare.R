source(file.path(root, "R", "compare.R"))
test_that("the 2024 test cannot be run twice", { f <- tempfile(); saveRDS(1, f); expect_error(final_test(NULL, NULL, NULL, f), "already been run") })
