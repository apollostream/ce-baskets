# Turn one household's entries into comparisons. Everything in, and back out, in the user's
# own dollars; all matching is in 2024 dollars.
ship_model <- function(b, rw, threads = 4) {
  s <- b$s1; X <- traits(b, s, rw, "none", NULL); B <- as.matrix(b[, ..CATS]); w <- b$w
  list(chain = fit_chain(X, B, w, CHAIN$trees, CHAIN$node, threads), X = X, w = w, W = as.matrix(b[, ..RW]), rw = rw, income = b$income)
}
PHONE_SHARE <- .31 # phone service as a share of the utilities category
SE_REFIT <- 2       # refitting the trees roughly doubled the fixed-tree standard error in review
period_factor <- function(cpi, end_year, end_month, phone = NULL) { # multiply period dollars by this to get 2024 dollars
  p <- fill_cpi(cpi); t1 <- end_year * 12 + end_month
  p[, t := year * 12 + month]
  if (t1 > max(p$t) || t1 - 11 < min(p$t)) stop("the 12 months must lie between January 2020 and November 2026")
  a <- p[t > t1 - 12 & t <= t1, .(a = mean(cpi)), cat]; r <- p[year == 2024, .(r = mean(cpi)), cat]
  z <- merge(a, r, by = "cat"); f <- setNames(z$r / z$a, z$cat)
  if (!is.null(phone)) f[["utilities"]] <- 1 / (PHONE_SHARE / period_factor(phone, end_year, end_month)[["all"]] + (1 - PHONE_SHARE) / f[["utilities"]])
  f
}
# Real surveyed households like this one; with `housing` (2024 dollars), also paying about that much.
support <- function(m, x, housing = NULL) {
  i <- m$X$owned == x$owned & m$X$renter == x$renter & abs(m$X$log_inc - x$log_inc) <= log(2) &
    abs(exp(m$X$log_size) - exp(x$log_size)) <= 1.001 & abs(m$X$age - x$age) <= 15
  w <- m$w[i]; if (!is.null(housing)) w <- w * near(m$chain$B[i, "housing"], housing)
  if (sum(w) > 0) sum(w)^2 / sum(w^2) else 0
}
near <- function(v, h) exp(-.5 * ((log(pmax(v, 1)) - log(h)) / .15)^2)
rank_of <- function(v, y, w = rep(1, length(v))) 100 * (sum(w[v < y]) + .5 * sum(w[v == y])) / sum(w)

# h: list(income, size, kids, age, earners, tenure, state, urban, end_year, end_month)
# spend: named numeric in the user's dollars; NA or absent = unknown.
share_of <- function(Z) 100 * Z[, CATS, drop = FALSE] / pmax(Z[, "total"], 1)
answer <- function(h, spend, m, cpi, n = 4000, reps = 44, cores = 4, given_housing = FALSE, phone = NULL) {
  need <- c("income", "size", "kids", "age", "earners", "tenure", "state", "urban", "end_year", "end_month")
  if (length(setdiff(need, names(h)))) stop("missing: ", paste(setdiff(need, names(h)), collapse = ", "))
  stopifnot(h$tenure %in% c("mortgage", "owned", "renter"), h$state %in% rownames(m$rw), h$size >= 1, h$kids < h$size)
  spend <- unlist(spend); spend <- spend[!is.na(spend)]
  if (length(setdiff(names(spend), CATS))) stop("unknown category")
  if (any(spend < 0)) stop("spending cannot be negative")
  y <- setNames(rep(NA_real_, 12), CATS); y[names(spend)] <- spend
  pf <- period_factor(cpi, h$end_year, h$end_month, phone); inc <- h$income * pf[["all"]]
  d <- data.table(income = inc, size = h$size, kids = h$kids, age = h$age, earners = h$earners, tenure = h$tenure, urban = h$urban)
  x <- traits(d, h$state, m$rw, "none", NULL); 
  if (given_housing && !isTRUE(y[["housing"]] > 0)) stop("enter a housing payment above $0 to compare on housing cost")
  n_eff <- support(m, x, if (given_housing) y[["housing"]] * pf[["housing"]]); weak <- n_eff < 100
  yy <- c(y, total = if (anyNA(y)) NA else sum(y), total_ex_vehicles = if (anyNA(y[CATS != "vehicles"])) NA else sum(y[CATS != "vehicles"]))
  dollars <- function(S) { S <- sweep(S, 2, pf[CATS], "/"); cbind(S, total = rowSums(S), total_ex_vehicles = rowSums(S[, CATS != "vehicles"])) }
  gw <- function(Z) if (given_housing) near(Z[, "housing"], y[["housing"]]) else rep(1, nrow(Z))
  Z <- dollars(sim_chain(m$chain, x, n, 1)[[1]]); w <- gw(Z)
  if (sum(w) <= 0) stop("no similar households pay about that much for housing")
  if (sum(w)^2 / sum(w^2) < 100) weak <- TRUE
  rk <- function(Z, w) vapply(names(yy), function(k) if (is.na(yy[[k]])) NA_real_ else rank_of(Z[, k], yy[[k]], w), 1)
  # shares of total are ranked household by household; yours need every category filled in
  ys <- if (anyNA(y) || sum(y) <= 0) setNames(rep(NA_real_, 12), CATS) else 100 * y / sum(y)
  rks <- function(Z, w) { P <- share_of(Z); vapply(CATS, function(k) if (is.na(ys[[k]])) NA_real_ else rank_of(P[, k], ys[[k]], w), 1) }
  main <- c(rk(Z, w), rks(Z, w)); se <- rep(NA_real_, length(main))
  if (reps > 1 && !all(is.na(main))) {
    R <- parallel::mclapply(seq_len(reps), function(r) { mm <- m$chain; v <- m$W[, r]; mm$w <- v + 1e-9 * mean(m$w); mm$threads <- 1
      z <- dollars(sim_chain(mm, x, n / 2, r + 1)[[1]]); c(rk(z, gw(z)), rks(z, gw(z))) }, mc.cores = cores)
    se <- SE_REFIT * sqrt(colMeans(sweep(do.call(rbind, R), 2, main)^2)) }
  q <- t(apply(Z, 2, wquant, w = w, q = c(.1, .25, .5, .75, .9)))
  sm <- main[15:26]; ss <- se[15:26]; main <- main[1:14]; se <- se[1:14]
  P <- share_of(Z); qs <- t(apply(P, 2, wquant, w = w, q = c(.1, .25, .5, .75, .9)))
  shares <- data.frame(item = CATS, yours = unname(ys), p10 = qs[, 1], p25 = qs[, 2], p50 = qs[, 3], p75 = qs[, 4], p90 = qs[, 5],
    any = 100 * colSums(w * (P > 0)) / sum(w), percentile = if (weak) NA_real_ else unname(sm), se = if (weak) NA_real_ else unname(ss), row.names = NULL)
  out <- data.frame(item = names(yy), yours = unname(yy), p10 = q[, 1], p25 = q[, 2], p50 = q[, 3], p75 = q[, 4], p90 = q[, 5],
    any = 100 * colSums(w * (Z > 0)) / sum(w), percentile = if (weak) NA_real_ else unname(main), se = if (weak) NA_real_ else unname(se), n_eff = n_eff, weak = weak, row.names = NULL)
  # income: compared on everything except income
  Xi <- m$X[, setdiff(names(m$X), c("log_inc", "low", "real_inc"))]
  b <- fit_baseline(Xi, m$w, 200, c(log_size = 1.6, kids = .35, age = .05, earners = .8, logp = 4), use_income = FALSE); r <- match_baseline(b, x)
  # "similar" must be true: most matches within 15 years of age and one earner
  r$weak <- r$weak || sum(r$w[abs(m$X$age[r$j] - x$age) <= 15]) < .7 || sum(r$w[abs(m$X$earners[r$j] - x$earners) <= 1]) < .7
  iv <- m$income[r$j] / pf[["all"]]; iq <- wquant(iv, r$w, c(.1, .25, .5, .75, .9)); ip <- rank_of(iv, h$income, r$w)
  ise <- sqrt(mean(vapply(1:44, function(k) { v <- m$W[r$j, k] ; if (sum(v) > 0) rank_of(iv, h$income, v) - ip else 0 }, 1)^2))
  income <- data.frame(item = "income", yours = h$income, p10 = iq[1], p25 = iq[2], p50 = iq[3], p75 = iq[4], p90 = iq[5], any = 100,
    percentile = if (r$weak) NA else ip, se = if (r$weak) NA else ise, n_eff = r$n_eff, weak = r$weak, row.names = NULL)
  list(spending = out, shares = shares, income = income, baskets = typical(Z, w), n_eff = n_eff, weak = weak, given_housing = given_housing)
}
# Three whole budgets: the simulated basket most like the others near each level of total spending.
typical <- function(Z, w) {
  t(vapply(c(lower = .25, middle = .5, higher = .75), function(q) {
    c0 <- wquant(Z[, "total"], w, q); i <- order(abs(Z[, "total"] - c0))[1:60]; S <- Z[i, CATS]
    md <- apply(S, 2, median); i <- i[which.min(rowSums(abs(sweep(S, 2, md))))]; Z[i, c(CATS, "total")] }, numeric(13)))
}
