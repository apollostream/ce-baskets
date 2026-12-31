source("R/run_models.R"); source("R/model_joint.R"); source("R/compare.R"); source("R/answer.R")
s <- load_split(); saveRDS(ship_model(rbind(s$train, s$test), rpp_wide(load_rpp())), "data/derived/model.rds", compress = FALSE)
