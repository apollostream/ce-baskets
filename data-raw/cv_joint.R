source("R/run_models.R"); source("R/model_joint.R"); suppressPackageStartupMessages(library(Matrix))
tr <- load_split()$train; rw <- rpp_wide(load_rpp()); a <- commandArgs(TRUE); th <- as.integer(Sys.getenv("CE_CORES", "2"))
J <- list(drf_after = function(p) match_drf(fit_drf(p$Xr, p$B, p$w, 1000, 15, "after", th), p$Xe), drf_resample = function(p) match_drf(fit_drf(p$Xr, p$B, p$w, 1000, 15, "resample", th), p$Xe),
 drf_none = function(p) match_drf(fit_drf(p$Xr, p$B, p$w, 1000, 15, "none", th), p$Xe), drf_n5 = function(p) match_drf(fit_drf(p$Xr, p$B, p$w, 1000, 5, "after", th), p$Xe), drf_n40 = function(p) match_drf(fit_drf(p$Xr, p$B, p$w, 1000, 40, "after", th), p$Xe),
 chain = function(p) sim_chain(fit_chain(p$Xr, p$B, p$w, 60, 10, th), p$Xe), chain_n30 = function(p) sim_chain(fit_chain(p$Xr, p$B, p$w, 60, 30, th), p$Xe),
 chain_n60 = function(p) sim_chain(fit_chain(p$Xr, p$B, p$w, 60, 60, th), p$Xe), bn6aic = function(p) sim_bn(fit_bn(p$Xr, p$B, p$w, 6, crit = "aic"), p$Xe), bn4aic = function(p) sim_bn(fit_bn(p$Xr, p$B, p$w, 4, crit = "aic"), p$Xe), chain_n5 = function(p) sim_chain(fit_chain(p$Xr, p$B, p$w, 60, 5, th), p$Xe),
 bn6 = function(p) sim_bn(fit_bn(p$Xr, p$B, p$w, 6), p$Xe), bn4 = function(p) sim_bn(fit_bn(p$Xr, p$B, p$w, 4), p$Xe))
for (n in a) { t0 <- Sys.time(); s <- cv(tr, function(x, y) { p <- prep(x, y, rw, "none", "zero"); r <- J[[n]](p)
  score_matches(p, function(i) if (is.matrix(r[[i]])) list(j = NULL, w = rep(1, nrow(r[[i]])), n_eff = NA, weak = NA, S = r[[i]]) else r[[i]], th) })
  saveRDS(s, sprintf("data/derived/cv_%s.rds", n)); cat(n, round(as.numeric(Sys.time() - t0, units = "secs")), "s\n") }
