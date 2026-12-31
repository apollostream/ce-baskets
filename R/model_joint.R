# Joint models. Each returns, per target household, either weighted real households or
suppressPackageStartupMessages(requireNamespace("ranger"))
# simulated baskets. Location enters as a trait (log local price level).
FEAT <- c("log_inc", "low", "log_size", "kids", "age", "earners", "owned", "renter", "urban", "logp")

# Zero amounts sit a little below the smallest usual amount. Used only to grow trees.
log_y <- function(B) apply(B, 2, function(x) { p <- log(x[x > 0]); z <- if (length(p)) quantile(p, .02) - 1 else 0
  ifelse(x > 0, pmax(log(pmax(x, 1e-9)), z), z) })

# --- Distributional random forest (drf) ---
fit_drf <- function(X, B, w, trees = 1000, node = 15, weighting = c("after", "resample", "none"), threads = 2, seed = 1) {
  weighting <- match.arg(weighting); set.seed(seed)
  idx <- if (weighting == "resample") sample.int(nrow(X), nrow(X), TRUE, w) else seq_len(nrow(X))
  Y <- log_y(B); Y <- cbind(Y, (B > 0) * 1); Y <- Y[, apply(Y[idx, ], 2, sd) > 0]
  f <- drf::drf(as.matrix(X[idx, FEAT]), Y[idx, ], num.trees = trees, min.node.size = node, num.threads = threads, seed = seed, compute.oob.predictions = FALSE)
  list(f = f, idx = idx, w = if (weighting == "after") w else rep(1, length(idx)), threads = threads)
}
match_drf <- function(m, X) {
  W <- Matrix::t(drf::get_sample_weights(m$f, newdata = as.matrix(X[, FEAT]), num.threads = m$threads))
  W <- methods::as(W, "CsparseMatrix")
  lapply(seq_len(ncol(W)), function(i) { r <- (W@p[i] + 1):W@p[i + 1]; j <- W@i[r] + 1; v <- W@x[r] * m$w[j]
    k <- v > 0; v <- v[k] / sum(v[k]); list(j = m$idx[j[k]], w = v, n_eff = 1 / sum(v^2), weak = 1 / sum(v^2) < 100) })
}

# --- Continuous Bayesian network: a chain of quantile forests (ranger) ---
ORDER <- c("housing","utilities","vehicles","transport_other","food_home","food_away","health","entertainment","clothing_care","education_childcare","contributions","other")
fit_chain <- function(X, B, w, trees = 60, node = 10, threads = 2, seed = 1) {
  Y <- log_y(B); D <- as.data.frame(X[, FEAT]); f <- list()
  for (k in ORDER) {
    r <- ranger::ranger(x = D, y = Y[, k], num.trees = trees, min.node.size = node, case.weights = w, num.threads = threads, seed = seed, mtry = max(2, floor(ncol(D) / 2)))
    n <- predict(r, D, type = "terminalNodes", num.threads = threads)$predictions
    f[[k]] <- list(r = r, leaf = lapply(seq_len(trees), function(t) split(seq_along(w), n[, t])))
    D[[paste0("y_", k)]] <- Y[, k]
  }
  list(f = f, B = B, Y = Y, w = w, threads = threads)
}
sim_chain <- function(m, X, n = 200, seed = 1) {
  set.seed(seed); i <- rep(seq_len(nrow(X)), each = n); D <- as.data.frame(X[i, FEAT]); out <- matrix(0, length(i), 12, dimnames = list(NULL, CATS))
  for (k in ORDER) {
    g <- m$f[[k]]; nd <- predict(g$r, D, type = "terminalNodes", num.threads = m$threads)$predictions
    t <- sample.int(ncol(nd), nrow(nd), TRUE); key <- nd[cbind(seq_along(t), t)]
    pick <- integer(length(t)); for (s in split(seq_along(t), list(t, key), drop = TRUE)) {
      a <- g$leaf[[t[s[1]]]][[as.character(key[s[1]])]]; pick[s] <- a[sample.int(length(a), length(s), TRUE, m$w[a])] }
    out[, k] <- m$B[pick, k]; D[[paste0("y_", k)]] <- m$Y[pick, k]
  }
  lapply(seq_len(nrow(X)), function(j) out[((j - 1) * n + 1):(j * n), , drop = FALSE])
}

# --- Discretized Bayesian network (bnlearn), at most three parents ---
# drop breaks that would leave an empty bin beneath them
tidy_breaks <- function(br, x) { n <- tabulate(findInterval(x, br) + 1, length(br) + 1); br[n[seq_along(br)] > 0] }
cut_at <- function(x, br) factor(findInterval(x, br) + 1, levels = seq_len(length(br) + 1))
fit_bn <- function(X, B, w, bins = 6, iss = 5, seed = 1, crit = "bic") {
  set.seed(seed); idx <- sample.int(nrow(X), nrow(X), TRUE, w)
  q <- function(x, k) unique(unname(quantile(x[idx], seq_len(k - 1) / k)))
  br <- list(log_inc = q(X$log_inc, 8), age = c(35, 50, 65), logp = q(X$logp, 3), size = log(c(1.5, 2.5, 3.5)))
  tx <- function(X) data.frame(inc = cut_at(X$log_inc, br$log_inc), age = cut_at(X$age, br$age), price = cut_at(X$logp, br$logp),
    size = cut_at(X$log_size, br$size), ten = factor(1 + X$renter + 2 * X$owned, 1:3))
  cb <- lapply(setNames(CATS, CATS), function(k) { x <- B[idx, k]; p <- x[x > 0]; tidy_breaks(c(1e-9, if (mean(x > 0) > .5) unique(unname(quantile(p, seq_len(bins - 1) / bins))) else unique(unname(quantile(p, c(1, 2) / 3)))), x) })
  Bd <- as.data.frame(lapply(setNames(CATS, CATS), function(k) cut_at(B[, k], cb[[k]])))
  D <- cbind(tx(X), Bd)[idx, ]; tr <- c("inc", "age", "price", "size", "ten"); all <- c(tr, ORDER)
  bl <- do.call(rbind, lapply(seq_along(all), function(i) if (all[i] %in% tr) expand.grid(from = all, to = all[i], stringsAsFactors = FALSE) else data.frame(from = all[i:length(all)], to = all[i])))
  bl <- bl[bl$from != bl$to, ]
  g <- bnlearn::tabu(D, blacklist = bl, maxp = 3, score = crit)
  fit <- bnlearn::bn.fit(g, D, method = "bayes", iss = iss)
  pool <- lapply(setNames(CATS, CATS), function(k) split(seq_len(nrow(B)), Bd[[k]]))
  list(fit = fit, g = g, tx = tx, pool = pool, B = B, w = w)
}
sim_bn <- function(m, X, n = 400, seed = 1) {
  set.seed(seed); i <- rep(seq_len(nrow(X)), each = n); D <- lapply(m$tx(X), function(v) as.integer(v)[i]); out <- matrix(0, length(i), 12, dimnames = list(NULL, CATS))
  for (k in ORDER) {
    nd <- m$fit[[k]]; P <- nd$prob; K <- dim(P)[1]; pa <- nd$parents; M <- matrix(P, K)
    col <- rep(1L, length(i)); mult <- 1L; dn <- dim(P)[-1]; nm <- names(dimnames(P))[-1]
    if (length(pa)) for (z in seq_along(nm)) { col <- col + (D[[nm[z]]] - 1L) * mult; mult <- mult * dn[z] }
    C <- apply(M, 2, cumsum); u <- runif(length(i)); v <- 1L + colSums(sweep(C[-K, col, drop = FALSE], 2, u, "<"))
    D[[k]] <- v; for (b in unique(v)) { s <- which(v == b); a <- m$pool[[k]][[b]]; if (length(a)) out[s, k] <- m$B[a[sample.int(length(a), length(s), TRUE, m$w[a])], k] }
  }
  lapply(seq_len(nrow(X)), function(j) out[((j - 1) * n + 1):(j * n), , drop = FALSE])
}
