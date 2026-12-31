source("R/run_models.R"); tr <- load_split()$train; rw <- rpp_wide(load_rpp()); W <- as.matrix(tr[, ..RW])
z <- function(...) { d <- NB_W * 0; a <- c(...); d[names(a)] <- a; d }
allten <- function(X) { X$owned <- 0; X$renter <- 0; X }
N <- NB_W; big <- 1e9
run <- function(dw = NB_W, im = "none", tm = "zero", eff = 100, xf = identity) cv(tr, function(a, b) run_baseline(a, b, rw, im, tm, eff, dw, xf))
part <- commandArgs(TRUE)[1]
J <- list(
 ablate = list(nation = list(z(), eff = big, xf = allten), tenure = list(z(), eff = big), income = list(z(log_inc = 1.5, low = 2), xf = allten),
  region_price = list(z(logp = 4), eff = 100, xf = allten), income_tenure = list(z(log_inc = 1.5, low = 2)), income_tenure_size = list(z(log_inc = 1.5, low = 2, log_size = 1.2, kids = .35)),
  all_no_price = list(N), all_price = list(replace(N, "logp", 4)), all_house = list(N, tm = "house"), all_price_house = list(replace(N, "logp", 2), tm = "house")),
 scale = list(log = list(N), plain = list(N, xf = function(X) { X$log_inc <- X$real_inc / 90000; X }), asinh = list(N, xf = function(X) { X$log_inc <- asinh(X$real_inc / 1000); X$low <- 0; X }), size_plain = list(N, xf = function(X) { X$log_size <- exp(X$log_size) / 2.5; X })),
 tune = list(e60 = list(N, eff = 60), e150 = list(N, eff = 150), e250 = list(N, eff = 250), inc3 = list(replace(N, "log_inc", 3)), size2 = list(replace(N, "log_size", 2.4)), both = list(replace(replace(N, "log_inc", 3), "log_size", 2.4)),
  both_lp = list(replace(N, c("log_inc", "log_size", "logp"), c(3, 2, 2)), tm = "house"), both_lp150 = list(replace(N, c("log_inc", "log_size", "logp"), c(3, 2, 2)), tm = "house", eff = 150), age_lo = list(replace(N, "age", .012)), age_hi = list(replace(N, "age", .05))))[[part]]
S <- lapply(J, function(a) do.call(run, a)); ref <- S[[c(ablate = "all_no_price", scale = "log", tune = "e150")[[part]]]]
o <- rbindlist(lapply(names(S), function(n) { t <- paired_test(S[[n]][, "main"], ref[, "main"], W); m <- wmean(S[[n]], tr$w)
 data.table(setting = n, main = m[["main"]], pct = 100 * t$diff / wmean(ref, tr$w)[["main"]], t = t$diff / t$se, total = m[["total"]], housing = m[["housing"]], c80 = m[["c80_total"]], weak = m[["weak"]]) }))
print(o, digits = 4); fwrite(o, sprintf("docs/cv_%s.csv", part))
