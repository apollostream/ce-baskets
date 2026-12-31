for (f in c("load", "prices", "baskets")) source(sprintf("R/%s.R", f))
b <- make_baskets(readRDS("data/derived/fmli.rds"), readRDS("data/derived/exp.rds"), ucc_map(), load_cpi())
saveRDS(b, "data/derived/baskets.rds")
