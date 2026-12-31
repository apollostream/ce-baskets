# How far do local prices pass into spending? Elasticity of base dollars to the local price,
# holding traits fixed; households with a disclosed state only.
estimate_theta <- function(tr, lp, rw) {
  t <- vapply(CATS, function(k) {
    y <- tr[[k]]; i <- y > 0 & tr$state != "" & tr$income >= LOW_INCOME
    d <- data.frame(y = log(y[i]), p = lp[tr$state[i], k], li = log(tr$income[i]), ls = log(tr$size[i]),
      age = tr$age[i], kids = tr$kids[i], ten = tr$tenure[i], urban = tr$urban[i], w = tr$w[i])
    unname(coef(lm(y ~ p + poly(li, 2) + ls + poly(age, 2) + kids + ten + urban, d, weights = w))["p"])
  }, 1)
  t
}
