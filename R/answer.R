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
totals_of <- function(y) c(y, total = if (anyNA(y)) NA else sum(y), total_ex_vehicles = if (anyNA(y[CATS != "vehicles"])) NA else sum(y[CATS != "vehicles"]))
# A budget as the form holds it: whole dollars a year (per = 1) or a month (per = 12); vehicles are always yearly.
as_entered <- function(b, per) { d <- ifelse(CATS == "vehicles", 1, per); setNames(round(b[CATS] / d) * d, CATS) }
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
  yy <- totals_of(y)
  dollars <- function(S) { S <- sweep(S, 2, pf[CATS], "/"); cbind(S, total = rowSums(S), total_ex_vehicles = rowSums(S[, CATS != "vehicles"])) }
  gw <- function(Z) if (given_housing) near(Z[, "housing"], y[["housing"]]) else rep(1, nrow(Z))
  Z <- dollars(sim_chain(m$chain, x, n, 1)[[1]]); w <- gw(Z)
  if (sum(w) <= 0) stop("no similar households pay about that much for housing")
  if (sum(w)^2 / sum(w^2) < 100) weak <- TRUE
  # shares of total are ranked household by household; yours need every category filled in
  ys <- if (anyNA(y) || sum(y) <= 0) setNames(rep(NA_real_, 12), CATS) else 100 * y / sum(y)
  # 26 ranks for each budget: 14 in dollars, 12 as shares. Yours first, then the three examples as the form would hold them.
  bk <- typical(Z, w); sets <- c(list(y), unlist(lapply(c(1, 12), function(per) lapply(1:3, function(j) as_entered(bk[j, ], per))), recursive = FALSE))
  ranks <- function(Z, w) { P <- share_of(Z); unlist(lapply(sets, function(b) { t <- totals_of(b); s <- if (anyNA(b) || sum(b) <= 0) rep(NA_real_, 12) else 100 * b / sum(b)
    c(vapply(1:14, function(k) if (is.na(t[[k]])) NA_real_ else rank_of(Z[, k], t[[k]], w), 1), vapply(1:12, function(k) if (is.na(s[[k]])) NA_real_ else rank_of(P[, k], s[[k]], w), 1)) })) }
  main <- ranks(Z, w); se <- rep(NA_real_, length(main))
  if (reps > 1) {
    R <- parallel::mclapply(seq_len(reps), function(r) { mm <- m$chain; v <- m$W[, r]; mm$w <- v + 1e-9 * mean(m$w); mm$threads <- 1
      z <- dollars(sim_chain(mm, x, n / 2, r + 1)[[1]]); ranks(z, gw(z)) }, mc.cores = cores)
    se <- SE_REFIT * sqrt(colMeans(sweep(do.call(rbind, R), 2, main)^2)) }
  q <- t(apply(Z, 2, wquant, w = w, q = c(.1, .25, .5, .75, .9)))
  if (weak) { main[] <- NA_real_; se[] <- NA_real_ }
  example_ranks <- lapply(c(`1` = 0, `12` = 3), function(o) lapply(1:3, function(j) { i <- 26 * (o + j) + 1:26; list(percentile = main[i], se = se[i]) }))
  sm <- main[15:26]; ss <- se[15:26]; main <- main[1:14]; se <- se[1:14]
  P <- share_of(Z); qs <- t(apply(P, 2, wquant, w = w, q = c(.1, .25, .5, .75, .9)))
  shares <- data.frame(item = CATS, yours = unname(ys), p10 = qs[, 1], p25 = qs[, 2], p50 = qs[, 3], p75 = qs[, 4], p90 = qs[, 5],
    any = 100 * colSums(w * (P > 0)) / sum(w), percentile = if (weak) NA_real_ else unname(sm), se = if (weak) NA_real_ else unname(ss), row.names = NULL)
  out <- data.frame(item = names(yy), yours = unname(yy), p10 = q[, 1], p25 = q[, 2], p50 = q[, 3], p75 = q[, 4], p90 = q[, 5],
    any = 100 * colSums(w * (Z > 0)) / sum(w), percentile = if (weak) NA_real_ else unname(main), se = if (weak) NA_real_ else unname(se), n_eff = n_eff, weak = weak, row.names = NULL)
  income <- answer_income(h, m, cpi, phone)
  list(spending = out, shares = shares, income = income, baskets = bk, example_ranks = example_ranks, n_eff = n_eff, weak = weak, given_housing = given_housing)
}
# Three whole budgets: the simulated basket most like the others near each level of total spending.
typical <- function(Z, w) {
  t(vapply(c(lower = .25, middle = .5, higher = .75), function(q) {
    c0 <- wquant(Z[, "total"], w, q); i <- order(abs(Z[, "total"] - c0))[1:60]; S <- Z[i, CATS]
    md <- apply(S, 2, median); i <- i[which.min(rowSums(abs(sweep(S, 2, md))))]; Z[i, c(CATS, "total")] }, numeric(13)))
}
# Income: compared on everything except income. similar: the traits to match on; the rest are pooled over.
I_TRAITS <- c("size", "age", "home", "earners", "prices")
answer_income <- function(h, m, cpi, phone = NULL, similar = I_TRAITS) {
  on <- setNames(I_TRAITS %in% similar, I_TRAITS); f <- period_factor(cpi, h$end_year, h$end_month, phone)[["all"]]
  d <- data.table(income = h$income * f, size = h$size, kids = h$kids, age = h$age, earners = h$earners, tenure = h$tenure, urban = h$urban); x <- traits(d, h$state, m$rw, "none", NULL)
  dw <- c(log_size = 1.6, kids = .35, age = .05, earners = .8, logp = 4) * c(on[["size"]], on[["size"]], on[["age"]], on[["earners"]], on[["prices"]])
  b <- fit_baseline(m$X[, setdiff(names(m$X), c("log_inc", "low", "real_inc"))], m$w, 200, dw, use_income = FALSE); r <- match_baseline(b, x, any_home = !on[["home"]], ties = !all(on), check_size = on[["size"]])
  # "similar" must be true: most matches within 15 years of age and one earner
  r$weak <- r$weak || (on[["age"]] && sum(r$w[abs(m$X$age[r$j] - x$age) <= 15]) < .7) || (on[["earners"]] && sum(r$w[abs(m$X$earners[r$j] - x$earners) <= 1]) < .7)
  iv <- m$income[r$j] / f; iq <- wquant(iv, r$w, c(.1, .25, .5, .75, .9)); ip <- rank_of(iv, h$income, r$w)
  ise <- sqrt(mean(vapply(1:44, function(k) { v <- m$W[r$j, k] ; if (sum(v) > 0) rank_of(iv, h$income, v) - ip else 0 }, 1)^2))
  data.frame(item = "income", yours = h$income, p10 = iq[1], p25 = iq[2], p50 = iq[3], p75 = iq[4], p90 = iq[5], any = 100,
    percentile = if (r$weak) NA else ip, se = if (r$weak) NA else ise, n_eff = r$n_eff, n = length(r$j), weak = r$weak, row.names = NULL)
}
