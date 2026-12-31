# Log scales. Zero, negative and very low values are flagged, never nudged.
LOW_INCOME <- 5000
log_income <- function(real_income) {
  low <- real_income < LOW_INCOME
  data.frame(low_income = low, log_inc = suppressWarnings(ifelse(low, NA_real_, log(real_income))))
}
log_amount <- function(x) {
  any <- x > 0
  data.frame(any = any, log_amt = suppressWarnings(ifelse(any, log(x), NA_real_)))
}
