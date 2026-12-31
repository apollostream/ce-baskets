source("R/run_models.R"); source("R/model_joint.R"); source("R/compare.R")
s <- load_split(); rw <- rpp_wide(load_rpp()); r <- final_test(s$train, s$test, rw); te <- s$test
cat("n", nrow(te), "diff", r$diff, "se", r$se, "pct", r$pct, "ship", r$ship, "\n")
m <- rbind(chain = wmean(r$chain, te$w), base = wmean(r$base, te$w)); print(round(t(m), 3))
