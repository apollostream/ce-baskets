# Quantile loss, coverage and the paired test. Lower scores are better.
QS <- seq(.05, .95, .05)
wquant <- function(x, w, q) {
  o <- order(x); x <- x[o]; cw <- cumsum(w[o]); x[pmin(findInterval(q * cw[length(cw)], cw, left.open = TRUE) + 1, length(x))]
}
pinball <- function(q, y, tau = QS) mean(2 * (y - q) * (tau - (y < q)))
item_scale <- function(tr) {
  m <- cbind(as.matrix(tr[, ..CATS]), total = tr$total)
  apply(m, 2, function(x) weighted.mean(abs(x - wquant(x, tr$w, .5)), tr$w))
}
# basket: draws x 12 dollars, already at the household's local prices
score_one <- function(basket, w, y, scale) {
  Z <- cbind(basket, total = rowSums(basket)); yy <- c(y, total = sum(y)); w <- w / sum(w)
  q <- apply(Z, 2, wquant, w = w, q = QS)
  loss <- vapply(1:13, function(j) pinball(q[, j], yy[j]), 1) / scale
  pos <- Z[, 13] > 0
  c(main = mean(loss), setNames(loss, names(scale)),
    logtotal = if (yy[13] > 0 && all(q[, 13] > 0)) pinball(log(q[, 13]), log(yy[13])) else NA,
    brier = mean((colSums(w * (basket > 0)) - (y > 0))^2),
    setNames(as.numeric(yy >= q[5, ] & yy <= q[15, ]), paste0("c50_", names(scale))),
    setNames(as.numeric(yy >= q[2, ] & yy <= q[18, ]), paste0("c80_", names(scale))),
    energy = {
      s <- sample.int(nrow(Z), 200, TRUE, w); A <- sweep(basket[s, ], 2, scale[1:12], "/"); yv <- y / scale[1:12]
      mean(sqrt(rowSums(sweep(A, 2, yv)^2))) - .5 * mean(sqrt(rowSums((A[1:100, ] - A[101:200, ])^2))) })
}
paired_test <- function(a, b, rw, fay = 1) { # rw: n x 45, full-sample weight last
  d <- a - b; m <- colSums(rw * d) / colSums(rw); se <- sqrt(fay * mean((m[1:44] - m[45])^2))
  list(diff = unname(m[45]), se = se, wins = unname(m[45] < -2 * se))
}
RW <- c(sprintf("rw%02d", 1:44), "w")
