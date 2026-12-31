# Net worth and debts: Survey of Consumer Finances 2025, in 2025 dollars.
suppressPackageStartupMessages(library(data.table))
W_ASSETS <- c("a_home", "a_vehicles", "a_bank", "a_retirement", "a_investments", "a_other")
W_DEBTS <- c("d_home", "d_vehicles", "d_student", "d_cards", "d_other")
W_ALL <- c("networth", "assets", "debts", W_ASSETS, W_DEBTS)
W_REPS <- 999
load_scf <- function(dir = "data/raw/scf") {
  s <- fread(cmd = sprintf("unzip -p %s", file.path(dir, "scfp2025excel.zip")), integer64 = "double"); setnames(s, toupper(names(s)))
  t <- tempfile(); dir.create(t); on.exit(unlink(t, recursive = TRUE))
  unzip(file.path(dir, "scf2025s.zip"), exdir = t); unzip(file.path(dir, "scf2025rw1s.zip"), exdir = t)
  p <- as.data.table(haven::zap_labels(haven::read_dta(file.path(t, "p25i6.dta"), col_select = tidyselect::matches("^(y1|yy1|x7001)$", ignore.case = TRUE)))); setnames(p, toupper(names(p)))
  r <- as.data.table(haven::zap_labels(haven::read_dta(file.path(t, "p25_rw1.dta")))); setnames(r, toupper(names(r)))
  s <- merge(s, p[, .(Y1, SIZE = X7001)], by = "Y1"); stopifnot(nrow(s) == 21800, uniqueN(s$YY1) == 4360, !anyNA(s$SIZE))
  R <- as.matrix(r[, paste0("WT1B", 1:W_REPS), with = FALSE]) * as.matrix(r[, paste0("MM", 1:W_REPS), with = FALSE]); R[is.na(R)] <- 0
  stopifnot(setequal(r$YY1, s$YY1), !anyDuplicated(r$YY1)); setorder(s, YY1, Y1)
  d <- s[, .(fam = YY1, imp = Y1 - 10 * YY1, w = WGT, age = AGE, size = SIZE, income = INCOME, owner = HOUSECL == 1,
    networth = NETWORTH, assets = ASSET, debts = DEBT,
    a_home = HOUSES, a_vehicles = VEHIC, a_bank = LIQ + CDS, a_retirement = RETQLIQ, a_investments = NMMF + STOCKS + BOND + SAVBND + OTHMA + CASHLI,
    a_other = OTHFIN + ORESRE + NNRESRE + BUS + OTHNFIN, d_home = MRTHEL, d_vehicles = VEH_INST, d_student = EDN_INST, d_cards = CCBAL,
    d_other = RESDBT + OTHLOC + OTH_INST + ODEBT)] # OTH_INST already includes buy now, pay later
  d[, tenure := fifelse(!owner, "renter", fifelse(d_home > 0, "mortgage", "owned"))]
  list(d = d, R = R[match(d[imp == 1, fam], r$YY1), ]) # R: one row per family, in the order of unique(d$fam)
}
w_traits <- function(d) data.table(tenure = d$tenure, owner = d$tenure != "renter", log_inc = log(pmax(d$income, LOW_INCOME)), low = d$income < LOW_INCOME, age = d$age, log_size = log(d$size))
eff_fam <- function(w, fam) { s <- rowsum(w, fam)[, 1]; sum(s)^2 / sum(s^2) } # the five copies of a family count once
# Nearest households of the same tenure, widening until `min_eff` effective families are in.
W_DW <- c(log_inc = 1.5, low = 2, age = .05, log_size = .5)
W_EFF <- 60 # chosen by cross-validation, docs/wealth_cv.csv
w_match <- function(X, w, x, dw = W_DW, min_eff = W_EFF, by = "tenure", fam = seq_along(w), ties = FALSE) {
  i <- which(w > 0 & if (by == "none") TRUE else X[[by]] == x[[by]]); D <- numeric(length(i))
  for (k in names(dw)) D <- D + dw[[k]] * abs(X[[k]][i] - x[[k]])
  q <- order(D, fam[i]); o <- i[q]; copies <- length(w) / uniqueN(fam); ww <- w[o]; n <- cumsum(ww)^2 / cumsum(ww^2) / copies
  k <- which(n >= min_eff)[1]; if (is.na(k)) k <- length(o); if (ties) k <- sum(D <= D[q[k]] + 1e-9); j <- o[seq_len(k)]; list(j = j, w = w[j] / sum(w[j]))
}
w_scale <- function(v) asinh(v / 1000)
w_loss <- function(Y, w, y, s) { q <- apply(Y, 2, wquant, w = w, q = QS); l <- vapply(seq_along(y), function(j) pinball(q[, j], y[j]), 1) / s
  c(main = mean(l), setNames(l, W_ALL), in80 = as.numeric(y[1] >= q[2, 1] & y[1] <= q[18, 1]), pit = (sum(w[Y[, 1] < y[1]]) + .5 * sum(w[Y[, 1] == y[1]])) / sum(w)) }
rep_se <- function(v, w, R) { m <- sum(v * w) / sum(w); r <- colSums(R * v) / colSums(R); c(mean = m, se = sd(r)) }
ship_wealth <- function(x, reps = 100) { set.seed(7); d <- x$d; Y <- as.matrix(d[, ..W_ALL])
  list(X = w_traits(d), Y = Y, income = d$income, w = d$w, fam = d$fam, imp = d$imp, R = x$R[match(d$fam, unique(d$fam)), sample(W_REPS, reps)]) }
# Multiply today's dollars by this to get 2025 dollars.
wealth_factor <- function(cpi, yr, mo) { p <- fill_cpi(cpi)[cat == "all"]; now <- p[p$year == yr & p$month == mo]$cpi
  if (!length(now) || is.na(now)) stop("no price data for that month"); mean(p[p$year == 2025]$cpi) / now }
# h as in answer(); own: named amounts in the user's dollars, NA or absent = unknown.
# similar: the traits to match on; the rest are pooled over.
W_TRAITS <- c("age", "income", "home", "size")
answer_wealth <- function(h, own, m, cpi, spending = NA_real_, cores = 4, similar = W_TRAITS) {
  on <- setNames(W_TRAITS %in% similar, W_TRAITS); dw <- W_DW * c(on[["income"]], on[["income"]], on[["age"]], on[["size"]]); by <- if (on[["home"]]) "tenure" else "none"; ties <- !all(on)
  own <- unlist(own); own <- own[!is.na(own)]; K <- c(W_ASSETS, W_DEBTS)
  if (length(setdiff(names(own), K))) stop("unknown asset or debt"); if (any(own < 0)) stop("enter assets and debts as positive amounts")
  y <- setNames(rep(NA_real_, length(K)), K); y[names(own)] <- own; A <- sum(y[W_ASSETS]); D <- sum(y[W_DEBTS]); yy <- c(networth = A - D, assets = A, debts = D, y)[W_ALL]
  f <- wealth_factor(cpi, h$end_year, h$end_month); p25 <- fill_cpi(cpi)[cat == "all"]; inc <- h$income * period_factor(cpi, h$end_year, h$end_month)[["all"]] * mean(p25[p25$year == 2025]$cpi) / mean(p25[p25$year == 2024]$cpi)
  x <- w_traits(data.table(tenure = h$tenure, income = inc, age = h$age, size = h$size)); g <- w_match(m$X, m$w, x, dw, by = by, fam = m$fam, ties = ties)
  z <- abs(m$X$log_inc[g$j] - x$log_inc) <= log(2) & m$X$low[g$j] == x$low; n_eff <- eff_fam(g$w, m$fam[g$j])
  weak <- n_eff < W_EFF - 1 || (on[["income"]] && sum(g$w[z]) < .7) || (on[["age"]] && sum(g$w[abs(m$X$age[g$j] - x$age) <= 15]) < .7)
  Y <- m$Y / f; rat <- function(j) ifelse(m$income[j] > 0, m$Y[j, "debts"] / m$income[j], Inf) * 100; yr <- if (h$income > 0) 100 * yy[["debts"]] / h$income else NA_real_
  ranks <- function(j, w) c(vapply(W_ALL, function(k) if (is.na(yy[[k]])) NA_real_ else rank_of(Y[j, k], yy[[k]], w), 1), ratio = if (is.na(yr)) NA_real_ else rank_of(rat(j), yr, w))
  main <- ranks(g$j, g$w); se <- main * NA
  if (!weak && !all(is.na(main))) {
    im <- vapply(1:5, function(i) { q <- m$imp[g$j] == i; ranks(g$j[q], g$w[q]) }, main)
    rp <- do.call(cbind, parallel::mclapply(seq_len(ncol(m$R)), function(r) { a <- w_match(m$X, m$R[, r], x, dw, by = by, fam = m$fam, ties = ties); ranks(a$j, a$w) }, mc.cores = cores)) # matches are chosen again each time
    se <- sqrt(1.2 * apply(im, 1, var) + rowMeans((rp - main)^2)) }
  if (weak) main[] <- NA_real_
  q <- t(apply(Y[g$j, W_ALL], 2, wquant, w = g$w, q = c(.1, .25, .5, .75, .9))); rq <- wquant(rat(g$j), g$w, c(.25, .5, .75))
  list(table = data.frame(item = W_ALL, yours = unname(yy), p10 = q[, 1], p25 = q[, 2], p50 = q[, 3], p75 = q[, 4], p90 = q[, 5], any = 100 * colSums(g$w * (Y[g$j, W_ALL] != 0)), percentile = unname(main[W_ALL]), se = unname(se[W_ALL]), row.names = NULL),
    ratio = data.frame(yours = yr, p25 = rq[1], p50 = rq[2], p75 = rq[3], percentile = main[["ratio"]], se = se[["ratio"]]), months = if (isTRUE(spending > 0)) y[["a_bank"]] / (spending / 12) else NA_real_, families = uniqueN(m$fam[g$j]), n_eff = n_eff, weak = weak)
}
