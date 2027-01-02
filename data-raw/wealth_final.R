# Blocked, because its households were set aside for a single use. Only for a new held-out sample, agreed before anyone sees its results: ONE_TIME_TEST=new-sample
if (Sys.getenv("ONE_TIME_TEST") != "new-sample") stop("The net worth test was already run, once, on purpose. Its results are in docs/wealth.md. See CLAUDE.md before running it on a new sample.", call. = FALSE)
# One-time test on the 20% of families set aside. Refuses to run twice.
# Rerun once on 2026-12-31: total assets had loaded in a wrong number format. The method was not changed.
source("R/scales.R"); source("R/score.R"); source("R/wealth.R"); library(parallel); OUT <- "data/derived/wealth_test.rds"; if (file.exists(OUT)) stop("the test has already been run")
x <- readRDS("data/derived/scf.rds"); H <- readRDS("data/derived/scf_holdout.rds"); d <- x$d; X <- w_traits(d); Y <- w_scale(as.matrix(d[, ..W_ALL])); fams <- unique(d$fam)
tr <- which(!d$fam %in% H); te <- which(d$fam %in% H); Xt <- X[tr]; Yt <- Y[tr, ]; wt <- d$w[tr]; ft <- d$fam[tr]; stopifnot(!any(ft %in% d$fam[te]))
sc <- apply(Yt, 2, function(v) weighted.mean(abs(v - wquant(v, wt, .5)), wt)); allq <- list(j = seq_along(tr), w = wt / sum(wt))
one <- function(i) { m <- w_match(Xt, wt, X[i], fam = ft); c(w_loss(Yt[m$j, ], m$w, Y[i, ], sc), nation = w_loss(Yt, allq$w, Y[i, ], sc)[["main"]]) }
z <- do.call(rbind, mclapply(te, one, mc.cores = 5)); a <- rowsum(z, d$fam[te]) / 5; f <- as.integer(rownames(a)); w <- d[imp == 1][match(f, fam), w]; R <- x$R[match(f, fams), 1:300]
g <- rep_se(a[, "main"] - a[, "nation"], w, R); cv <- rep_se(a[, "in80"], w, R); pit <- z[, "pit"]
r <- list(families = length(f), score = weighted.mean(a[, "main"], w), nation = weighted.mean(a[, "nation"], w), diff = g, coverage80 = cv, pit = round(100 * vapply(1:10, function(k) sum(d$w[te][ceiling(pmax(pit, 1e-9) * 10) == k]) / sum(d$w[te]), 1), 1))
grp <- list(under35 = d$age[te] < 35, age65 = d$age[te] >= 65, renter = d$tenure[te] == "renter", mortgage = d$tenure[te] == "mortgage", owned = d$tenure[te] == "owned", low_income = d$income[te] < 40000, high_income = d$income[te] > 200000)
r$group_cover <- vapply(grp, function(k) weighted.mean(z[k, "in80"], d$w[te][k]), 1); r$group_n <- vapply(grp, function(k) uniqueN(d$fam[te][k]), 1L)
r$ship <- g[["mean"]] < -2 * g[["se"]] && cv[["mean"]] >= .75 && cv[["mean"]] <= .85; saveRDS(r, OUT); print(r)
