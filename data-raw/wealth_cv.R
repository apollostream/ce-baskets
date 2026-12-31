# Choose the wealth method by 5-fold cross-validation on 80% of families; the other 20% stay unread.
source("R/scales.R"); source("R/score.R"); source("R/wealth.R"); library(parallel)
x <- readRDS("data/derived/scf.rds"); d1 <- x$d[imp == 1]; set.seed(20261231); hold <- sample(nrow(d1), round(.2 * nrow(d1)))
saveRDS(d1$fam[hold], "data/derived/scf_holdout.rds")
d <- d1[-hold]; R <- x$R[-hold, 1:300]; X <- w_traits(d); Y <- w_scale(as.matrix(d[, ..W_ALL])); w <- d$w; fold <- sample(rep(1:5, length.out = nrow(d)))
sc <- lapply(1:5, function(f) apply(Y[fold != f, ], 2, function(v) { z <- w[fold != f]; weighted.mean(abs(v - wquant(v, z, .5)), z) }))
nn <- function(...) function(f) { tr <- which(fold != f); Xt <- X[tr]; Yt <- Y[tr, ]; wt <- w[tr]; t(vapply(which(fold == f), function(i) { m <- w_match(Xt, wt, X[i], ...); w_loss(Yt[m$j, ], m$w, Y[i, ], sc[[f]]) }, numeric(17))) }
rf <- function(node) function(f) { tr <- which(fold != f); te <- which(fold == f); wt <- w[tr]; V <- c("owner", "log_inc", "low", "age", "log_size"); Xa <- copy(X)[, mort := tenure == "mortgage"]; V <- c(V, "mort"); W <- matrix(0, length(tr), length(te))
  for (k in W_ALL) { m <- ranger::ranger(x = Xa[tr, ..V], y = Y[tr, k], num.trees = 60, min.node.size = node, case.weights = wt / mean(wt), seed = 1, num.threads = 1)
    A <- predict(m, Xa[tr, ..V], type = "terminalNodes", num.threads = 1)$predictions; B <- predict(m, Xa[te, ..V], type = "terminalNodes", num.threads = 1)$predictions
    for (t in 1:60) { G <- split(seq_along(tr), A[, t]); H <- split(seq_along(te), B[, t])
      for (n in names(H)) { j <- G[[n]]; if (!is.null(j)) W[j, H[[n]]] <- W[j, H[[n]]] + wt[j] / sum(wt[j]) } } }
  W <- W / 60 / length(W_ALL)
  t(vapply(seq_along(te), function(i) { j <- which(W[, i] > 0); w_loss(Y[tr[j], ], W[j, i], Y[te[i], ], sc[[f]]) }, numeric(17))) }
dw <- function(...) { z <- W_DW; a <- c(...); z[names(a)] <- a; z }
M <- list(nation = nn(dw = c(low = 0), by = "none", min_eff = 1e9), tenure_only = nn(dw = c(low = 0), min_eff = 1e9), age_only = nn(dw = c(age = 1), by = "none"), income_only = nn(dw = c(log_inc = 1), by = "none"),
  nn = nn(min_eff = 100), nn_owner = nn(by = "owner", min_eff = 100), nn_60 = nn(min_eff = 60), nn_200 = nn(min_eff = 200), nn_age.03 = nn(dw = dw(age = .03), min_eff = 100), nn_age.08 = nn(dw = dw(age = .08), min_eff = 100), nn_inc1 = nn(dw = dw(log_inc = 1), min_eff = 100), nn_inc2.5 = nn(dw = dw(log_inc = 2.5), min_eff = 100), nn_size0 = nn(dw = dw(log_size = 0), min_eff = 100), nn_size1 = nn(dw = dw(log_size = 1), min_eff = 100),
  forest10 = rf(10), forest30 = rf(30))
g <- expand.grid(f = 1:5, m = names(M), stringsAsFactors = FALSE); g <- g[order(!grepl("forest", g$m)), ]
z <- mclapply(seq_len(nrow(g)), function(i) M[[g$m[i]]](g$f[i]), mc.cores = 5, mc.preschedule = FALSE)
res <- lapply(setNames(nm = names(M)), function(k) { o <- matrix(NA_real_, nrow(d), 17); for (f in 1:5) o[fold == f, ] <- z[[which(g$m == k & g$f == f)]]; o })
b <- res$nn[, 1]; out <- rbindlist(lapply(names(res), function(k) { r <- rep_se(res[[k]][, 1] - b, w, R); data.table(method = k, score = weighted.mean(res[[k]][, 1], w), vs_nn_pct = 100 * r[[1]] / weighted.mean(b, w), z = r[[1]] / r[[2]], networth = weighted.mean(res[[k]][, 2], w), in80 = weighted.mean(res[[k]][, 16], w)) }))
print(out[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)]); fwrite(out, "docs/wealth_cv.csv")
