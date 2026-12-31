# Runs after the 2024 decision. None of this changes which model ships.
source("R/run_models.R"); source("R/model_joint.R"); source("R/compare.R")
part <- commandArgs(TRUE)[1]; s <- load_split(); rw <- rpp_wide(load_rpp()); th <- as.integer(Sys.getenv("CE_CORES", "2")); f <- readRDS("data/derived/final_test.rds")
line <- function(n, a, b, te, fay = 1) { t <- paired_test(a[, "main"], b[, "main"], as.matrix(te[, ..RW]), fay); data.table(check = n, n = nrow(te), network = weighted.mean(a[, "main"], te$w), simple = weighted.mean(b[, "main"], te$w), pct = 100 * t$diff / weighted.mean(b[, "main"], te$w), z = t$diff / t$se, c80_total = weighted.mean(a[, "c80_total"], te$w)) }
if (part == "a") {
  y <- s$y2025; o <- line("2025-26 households (standard errors use the 2025 method)", run_chain(s$train, y, rw, th = th), run_base(s$train, y, rw), y, 4)
  i <- s$test$state != ""; o <- rbind(o, line("2024, disclosed states only", f$chain[i, ], f$base[i, ], s$test[i]))
  for (k in 2:3) o <- rbind(o, line(paste("2024, state draw", k), run_chain(s$train, s$test, rw, k, th), run_base(s$train, s$test, rw, k), s$test))
  fwrite(o, "docs/sensitivity.csv"); print(o, digits = 3)
} else {
  te <- s$test; z <- NB_W * 0; nat <- run_baseline(s$train, te, rw, "none", "zero", 1e9, z, function(X) { X$owned <- 0; X$renter <- 0; X })
  o <- line("2024, network against the whole-nation distribution", f$chain, nat, te); fwrite(o, "docs/vs_nation.csv"); print(o, digits = 3)
  g <- rbindlist(lapply(list(tenure = te$tenure, income = as.character(inc_group(te$income)), region = te$region), function(v) data.table(level = v, a = f$chain[, "c80_total"], n = nat[, "c80_total"], h = f$chain[, "c80_housing"], w = te$w)[, .(n_hh = .N, network_total = weighted.mean(a, w), nation_total = weighted.mean(n, w), network_housing = weighted.mean(h, w)), keyby = level]), idcol = "by")
  fwrite(g, "docs/coverage_by_group.csv"); print(g, digits = 3)
  # two or more interviews, annualized, against full-year households
  fm <- readRDS("data/derived/fmli.rds")[, cu := substr(NEWID, 1, nchar(NEWID) - 1)]; h <- fm[, .(n = .N, yr = max(QINTRVYR), w = FINLWT21[.N]), cu][n >= 2 & yr %in% 2022:2024]
  p <- fill_cpi(load_cpi()); ref <- p[year == 2024, .(v = mean(cpi)), cat][, setNames(v, cat)]; m <- ucc_map(); m[, factor := 1L]
  x <- annual_spending(readRDS("data/derived/exp.rds")[substr(NEWID, 1, nchar(NEWID) - 1) %in% h$cu], m, p, ref)[h, on = c(cu_id = "cu"), nomatch = NULL][, t := total * 4 / n]
  b <- rbind(s$train, s$test); q <- c(.1, .25, .5, .75, .9); r <- data.table(quantile = q, full_year = wquant(b$total, b$w, q), two_plus = wquant(x$t, x$w, q)); fwrite(r, "docs/two_interview_check.csv"); print(nrow(x)); print(r)
}
