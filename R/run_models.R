# Fit on `tr`, score every household in `te` against its actual dollars.
suppressPackageStartupMessages({library(data.table); library(parallel)})
for (f in c("load","prices","scales","baskets","features","score","theta","split","model_baseline"))
  source(file.path(if (exists("root")) root else ".", "R", paste0(f, ".R")))
theta_of <- function(mode, tr, lp, rw) switch(mode, zero = setNames(rep(0, 12), CATS), one = setNames(rep(1, 12), CATS),
  est = estimate_theta(tr, lp, rw), house = replace(setNames(rep(0, 12), CATS), "housing", min(max(estimate_theta(tr, lp, rw)[["housing"]], 0), 1)),
  clip = pmin(pmax(estimate_theta(tr, lp, rw), 0), 1))
prep <- function(tr, te, rw, imode = "type", tmode = "est", k = 1) {
  lp <- cat_logp(rw); sh <- budget_shares(tr); th <- theta_of(tmode, tr, lp, rw)
  list(lp = lp, sh = sh, th = th, scale = item_scale(tr), w = tr$w, sr = tr[[paste0("s", k)]], se = te[[paste0("s", k)]],
    Xr = traits(tr, tr[[paste0("s", k)]], rw, imode, sh), Xe = traits(te, te[[paste0("s", k)]], rw, imode, sh),
    B = base_amounts(tr, tr[[paste0("s", k)]], lp, th), Y = as.matrix(te[, ..CATS]))
}
score_matches <- function(p, matcher, cores = as.integer(Sys.getenv("CE_CORES", "5"))) {
  r <- mclapply(seq_len(nrow(p$Xe)), function(i) {
    set.seed(i); m <- matcher(i)
    S <- if (is.null(m$S)) p$B[m$j, , drop = FALSE] else m$S
    c(score_one(reprice(S, rep(p$se[i], nrow(S)), p$lp, p$th), m$w, p$Y[i, ], p$scale), n_eff = m$n_eff, weak = m$weak)
  }, mc.cores = cores)
  do.call(rbind, r)
}
run_baseline <- function(tr, te, rw, imode = "type", tmode = "est", min_eff = 100, dw = NB_W, xf = identity, k = 1) {
  p <- prep(tr, te, rw, imode, tmode, k); p$Xr <- xf(p$Xr); p$Xe <- xf(p$Xe); m <- fit_baseline(p$Xr, tr$w, min_eff, dw)
  score_matches(p, function(i) match_baseline(m, p$Xe[i, ]))
}
load_split <- function() { b <- usable(readRDS("data/derived/baskets.rds")); d <- draw_states(b, 5, 11)
  for (k in 1:5) b[, paste0("s", k) := d[, k]]; split_by_end(b) }
folds <- function(n, K = 3) { set.seed(99); sample(rep_len(seq_len(K), n)) }
cv <- function(tr, runner, K = 3) { f <- folds(nrow(tr), K); out <- NULL
  for (j in seq_len(K)) { s <- runner(tr[f != j], tr[f == j]); if (is.null(out)) out <- matrix(NA_real_, nrow(tr), ncol(s), dimnames = list(NULL, colnames(s))); out[f == j, ] <- s }
  out }
wmean <- function(s, w) apply(s, 2, function(x) weighted.mean(x, w, na.rm = TRUE))
