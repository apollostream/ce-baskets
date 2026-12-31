# Traits, local parities and repricing shared by every model.
ITEM4 <- c("goods", "housing", "utilities", "services")
# How each category's local price is built from BEA's four components.
MIX <- rbind(food_home = c(1,0,0,0), food_away = c(0,0,0,1), housing = c(0,1,0,0), utilities = c(0,0,1,0),
  vehicles = c(1,0,0,0), transport_other = c(.5,0,0,.5), health = c(0,0,0,1), entertainment = c(.3,0,0,.7),
  clothing_care = c(.7,0,0,.3), education_childcare = c(0,0,0,1), contributions = c(.35,.2,.05,.4),
  other = c(.5,0,0,.5))
colnames(MIX) <- ITEM4

rpp_wide <- function(rpp, year = 2024) {
  r <- rpp[rpp$year == year, ]
  m <- tapply(r$rpp, list(r$state, factor(r$item, c("all", ITEM4))), mean)
  m[, c("all", ITEM4)]
}
# log local price of each category, by state (national average = 0)
cat_logp <- function(rw) { m <- log(rw[, ITEM4] / 100) %*% t(MIX); m }

inc_group <- function(income) findInterval(income, c(20000, 40000, 65000, 100000, 160000)) + 1
# Budget shares over BEA's four components by income group and tenure (training data only).
budget_shares <- function(tr) {
  g <- paste(tr$tenure, inc_group(tr$income))
  s <- rowsum(as.matrix(tr[, ..CATS]) * tr$w, g); s <- s %*% MIX; s / rowSums(s)
}
income_logp <- function(d, state, rw, mode, shares) {
  if (mode == "none") return(rep(0, nrow(d)))
  if (mode == "all") return(log(rw[state, "all"] / 100))
  s <- shares[match(paste(d$tenure, inc_group(d$income)), rownames(shares)), , drop = FALSE]
  rowSums(s * log(rw[state, ITEM4, drop = FALSE] / 100))
}
# Low incomes sit at the cut-off value and carry their own flag.
traits <- function(d, state, rw, mode, shares, income = d$income) {
  real <- income / exp(income_logp(d, state, rw, mode, shares)); li <- log_income(real)
  data.frame(log_inc = ifelse(li$low_income, log(LOW_INCOME), li$log_inc), low = as.numeric(li$low_income),
    real_inc = real, log_size = log(d$size), kids = d$kids, age = d$age, earners = d$earners,
    owned = as.numeric(d$tenure == "owned"), renter = as.numeric(d$tenure == "renter"),
    urban = as.numeric(d$urban), logp = log(rw[state, "all"] / 100))
}
base_amounts <- function(d, state, lp, theta) as.matrix(d[, ..CATS]) / exp(sweep(lp[state, CATS, drop = FALSE], 2, theta[CATS], "*"))
reprice <- function(base, state, lp, theta) sweep(base, 2, exp(lp[state, CATS] * theta[CATS]), "*")
usable <- function(b) b[b$tenure != "other", ]
