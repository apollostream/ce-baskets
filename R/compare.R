# The single 2024 test. The candidate and the baseline were chosen on training years only.
BASE_DW <- c(log_inc = 2.2, low = 2, log_size = 1.6, kids = .35, age = .05, logp = 6)
CHAIN <- list(trees = 60, node = 30, draws = 200)
run_chain <- function(tr, te, rw, k = 1, th = 5) {
  p <- prep(tr, te, rw, "none", "zero", k)
  r <- sim_chain(fit_chain(p$Xr, p$B, p$w, CHAIN$trees, CHAIN$node, th), p$Xe, CHAIN$draws)
  score_matches(p, function(i) list(S = r[[i]], w = rep(1, nrow(r[[i]])), n_eff = NA, weak = NA), th)
}
run_base <- function(tr, te, rw, k = 1) run_baseline(tr, te, rw, "none", "zero", 100, BASE_DW, k = k)
final_test <- function(tr, te, rw, out = "data/derived/final_test.rds") {
  if (file.exists(out)) stop("the 2024 test has already been run; see ", out)
  a <- run_chain(tr, te, rw); b <- run_base(tr, te, rw); W <- as.matrix(te[, ..RW])
  t <- paired_test(a[, "main"], b[, "main"], W)
  r <- list(chain = a, base = b, diff = t$diff, se = t$se, ship = t$wins, pct = 100 * t$diff / weighted.mean(b[, "main"], te$w))
  saveRDS(r, out); r
}
