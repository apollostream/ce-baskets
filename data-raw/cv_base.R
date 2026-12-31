source("R/run_models.R"); tr <- load_split()$train; rw <- rpp_wide(load_rpp())
V <- list(base_age = c(1.5,2,1.2,.35,.05,4), base_age_lp8 = c(1.5,2,1.2,.35,.05,8), base_inc2 = c(2.2,2,1.2,.35,.05,4), base_all = c(2.2,2,1.6,.35,.05,6))
for (n in names(V)) saveRDS(cv(tr, function(a, b) run_baseline(a, b, rw, "none", "zero", dw = setNames(V[[n]], names(NB_W)))), sprintf("data/derived/cv_%s.rds", n))
