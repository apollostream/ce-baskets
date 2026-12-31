# Build data/derived/scf.rds and check it against the Fed's published 2025 tables.
source("R/scales.R"); source("R/score.R"); source("R/wealth.R")
x <- load_scf(); saveRDS(x, "data/derived/scf.rds"); d <- x$d; R <- x$R
stopifnot(max(abs(rowSums(d[, ..W_ASSETS]) - d$assets)) < 1, max(abs(rowSums(d[, ..W_DEBTS]) - d$debts)) < 1)
stopifnot(!any(vapply(d, inherits, TRUE, "integer64")))
cat("largest gap, assets:", max(abs(rowSums(d[, ..W_ASSETS]) - d$assets)), " debts:", max(abs(rowSums(d[, ..W_DEBTS]) - d$debts)), " households (m):", sum(d$w) / 1e6, "\n")
med <- function(v, w) wquant(v, w, .5)
one <- function(i) { e <- d[i]; m <- mean(vapply(1:5, function(k) med(e$networth[e$imp == k], e$w[e$imp == k]), 1)); im <- var(vapply(1:5, function(k) med(e$networth[e$imp == k], e$w[e$imp == k]), 1))
  e1 <- e[imp == 1]; j <- match(e1$fam, unique(d$fam)); s <- vapply(1:300, function(r) med(e1$networth, R[j, r]), 1); c(m, sqrt(1.2 * im + var(s))) / 1000 }
ag <- cut(d$age, c(0, 34, 44, 54, 64, 74, 200)); g <- c(list(all = rep(TRUE, nrow(d))), setNames(lapply(levels(ag), function(l) ag == l), c("under 35", "35-44", "45-54", "55-64", "65-74", "75+")), list(owner = d$owner, renter = !d$owner))
t2 <- suppressMessages(readxl::read_excel("data/raw/scf/2025_tables1_2_stderrs.xlsx", 2, col_names = FALSE)); lab <- trimws(t2[[1]]); pub <- cbind(as.numeric(t2[[4]]), as.numeric(t2[[5]]))[c(6, 17:22, 39, 40), ]
cat(lab[c(6, 17:22, 39, 40)], sep = " | "); cat("\n")
o <- as.data.frame(t(vapply(g, one, numeric(2)))); names(o) <- c("ours", "our_se"); o$fed <- pub[, 1]; o$fed_se <- pub[, 2]; o$gap_in_se <- (o$ours - o$fed) / o$fed_se; print(round(o, 2))
write.csv(o, "docs/wealth_reproduction.csv")
print(d[, lapply(.SD, function(v) round(100 * weighted.mean(v != 0, w), 1)), .SDcols = c(W_ASSETS, W_DEBTS, "debts")])
saveRDS(ship_wealth(x), "data/derived/wealth.rds")
