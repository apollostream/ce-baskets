# Net worth and debts: Survey of Consumer Finances 2025, in 2025 dollars.
suppressPackageStartupMessages(library(data.table))
W_ASSETS <- c("a_home", "a_vehicles", "a_bank", "a_retirement", "a_investments", "a_other")
W_DEBTS <- c("d_home", "d_vehicles", "d_student", "d_cards", "d_other")
W_ALL <- c("networth", "assets", "debts", W_ASSETS, W_DEBTS)
W_REPS <- 999
load_scf <- function(dir = "data/raw/scf") {
  s <- fread(cmd = sprintf("unzip -p %s", file.path(dir, "scfp2025excel.zip"))); setnames(s, toupper(names(s)))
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
w_match <- function(X, w, x, dw = W_DW, min_eff = W_EFF, by = "tenure", fam = seq_along(w)) {
  i <- which(w > 0 & if (by == "none") TRUE else X[[by]] == x[[by]]); D <- 0
  for (k in names(dw)) D <- D + dw[[k]] * abs(X[[k]][i] - x[[k]])
  o <- i[order(D, fam[i])]; copies <- length(w) / uniqueN(fam); ww <- w[o]; n <- cumsum(ww)^2 / cumsum(ww^2) / copies
  k <- which(n >= min_eff)[1]; if (is.na(k)) k <- length(o); j <- o[seq_len(k)]; list(j = j, w = w[j] / sum(w[j]))
}
w_scale <- function(v) asinh(v / 1000)
w_loss <- function(Y, w, y, s) { q <- apply(Y, 2, wquant, w = w, q = QS); l <- vapply(seq_along(y), function(j) pinball(q[, j], y[j]), 1) / s
  c(main = mean(l), setNames(l, W_ALL), in80 = as.numeric(y[1] >= q[2, 1] & y[1] <= q[18, 1]), pit = (sum(w[Y[, 1] < y[1]]) + .5 * sum(w[Y[, 1] == y[1]])) / sum(w)) }
rep_se <- function(v, w, R) { m <- sum(v * w) / sum(w); r <- colSums(R * v) / colSums(R); c(mean = m, se = sd(r)) }
