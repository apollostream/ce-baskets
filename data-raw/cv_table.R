source("R/run_models.R"); tr <- load_split()$train; W <- as.matrix(tr[, ..RW]); S <- readRDS("data/derived/cv_prices.rds")["plain_match_price"]; names(S) <- "baseline"
for (f in list.files("data/derived", "^cv_(drf|chain|bn|base).*rds$", full.names = TRUE)) S[[sub("cv_(.*).rds", "\\1", basename(f))]] <- readRDS(f)
o <- rbindlist(lapply(names(S), function(n) { t <- paired_test(S[[n]][, "main"], S$baseline[, "main"], W); m <- wmean(S[[n]], tr$w)
 data.table(model = n, main = m[["main"]], pct = 100 * t$diff / wmean(S$baseline, tr$w)[["main"]], t = t$diff / t$se, total = m[["total"]], logtotal = m[["logtotal"]], housing = m[["housing"]], c50 = m[["c50_total"]], c80 = m[["c80_total"]], c80h = m[["c80_housing"]], brier = m[["brier"]], energy = m[["energy"]], weak = m[["weak"]]) }))
print(o[order(main)], digits = 3); fwrite(o[order(main)], "docs/cv_models.csv")
