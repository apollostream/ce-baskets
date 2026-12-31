# Most similar survey households: same tenure, then nearest on log real income, log size,
# age, children (and optionally local price level).
NB_W <- c(log_inc = 1.5, low = 2, log_size = 1.2, kids = .35, age = .025, logp = 0)
fit_baseline <- function(X, w, min_eff = 100, dw = NB_W, use_income = TRUE) {
  stopifnot(use_income || !any(c("log_inc", "low", "real_inc") %in% names(X)))
  list(X = X, w = w, min_eff = min_eff, dw = dw, use_income = use_income)
}
# any_home: ignore tenure. ties: also take everyone exactly as close as the last match, so that
# ignoring a trait really pools over it. check_size: judge closeness on household size.
match_baseline <- function(m, x, any_home = FALSE, ties = FALSE, check_size = TRUE) {
  i <- which((any_home | (m$X$owned == x$owned & m$X$renter == x$renter)) & m$w > 0)
  v <- intersect(names(m$dw), names(m$X)); d <- numeric(length(i))
  for (k in v) d <- d + m$dw[[k]] * abs(m$X[[k]][i] - x[[k]])
  o <- order(d); w <- m$w[i[o]]; n <- cumsum(w)^2 / cumsum(w^2)
  k <- which(n >= m$min_eff)[1]; if (is.na(k)) k <- length(o)
  if (ties) k <- sum(d <= d[o[k]] + 1e-9)
  j <- i[o[seq_len(k)]]; wj <- m$w[j]; wj <- wj / sum(wj)
  far <- if (m$use_income) sum(wj[abs(m$X$log_inc[j] - x$log_inc) > log(2)]) else 0
  size <- sum(wj * abs(m$X$log_size[j] - x$log_size))
  list(j = j, w = wj, n_eff = 1 / sum(wj^2), weak = n[k] < m$min_eff - 1e-6 || far > .1 || (check_size && size > log(1.25)))
}
