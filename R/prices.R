# Price adjustment over place (BEA regional price parities) and time (CPI-U).

CATS <- c("food_home", "food_away", "housing", "utilities", "vehicles",
          "transport_other", "health", "entertainment", "clothing_care",
          "education_childcare", "contributions", "other")

# CPI-U, U.S. city average, not seasonally adjusted. Contributions and "other"
# have no single matching index, so they use all items.
CPI_SERIES <- c(all = "SA0", food_home = "SAF11", food_away = "SEFV",
                housing = "SAH1", utilities = "SAH2", vehicles = "SETA",
                transport_other = "SAT", health = "SAM", entertainment = "SAR",
                clothing_care = "SAA", education_childcare = "SEEB",
                contributions = "SA0", other = "SA0")

RPP_ITEMS <- c("all", "goods", "housing", "utilities", "services")

# theta = 1: same quantities everywhere. theta = 0: same dollars everywhere.
to_base <- function(dollars, rpp, theta) dollars / (rpp / 100)^theta
from_base <- function(base, rpp, theta) base * (rpp / 100)^theta

# rpp4 and shares are in the order goods, housing, utilities, services.
type_parity <- function(rpp4, shares) {
  stopifnot(length(rpp4) == 4, length(shares) == 4, all(shares >= 0),
            abs(sum(shares) - 1) < 1e-8)
  exp(sum(shares * log(rpp4)))
}

load_rpp <- function(dir = "data/prices") {
  x <- utils::read.csv(file.path(dir, "SARPP_STATE_2008_2025.csv"),
                       check.names = FALSE, strip.white = TRUE)
  x <- x[!is.na(x$LineCode) & x$TableName == "SARPP", ]
  code <- stats::setNames(c(datasets::state.abb, "DC"),
                          c(datasets::state.name, "District of Columbia"))
  # BEA marks some names with a trailing footnote asterisk.
  x$state <- unname(code[trimws(sub("\\*+$", "", trimws(x$GeoName)))])
  x <- x[!is.na(x$state), ]
  years <- grep("^[0-9]{4}$", names(x), value = TRUE)
  do.call(rbind, lapply(years, function(y) data.frame(
    state = x$state, year = as.integer(y),
    item = RPP_ITEMS[as.integer(x$LineCode)], rpp = as.numeric(x[[y]]))))
}

load_cpi <- function(dir = "data/prices") {
  raw <- jsonlite::fromJSON(file.path(dir, "cpi_raw.json"), simplifyVector = FALSE)
  series <- raw$Results$series
  names(series) <- sub("^CUUR0000", "", vapply(series, `[[`, "", "seriesID"))
  num <- function(v) if (v == "-") NA_real_ else as.numeric(v)
  do.call(rbind, lapply(names(CPI_SERIES), function(cat) {
    d <- series[[CPI_SERIES[[cat]]]]$data
    out <- data.frame(
      cat = cat,
      year = vapply(d, function(r) as.integer(r$year), 1L),
      month = vapply(d, function(r) as.integer(sub("M", "", r$period)), 1L),
      cpi = vapply(d, function(r) num(r$value), 1))
    out <- out[out$month <= 12, ]
    out[order(out$year, out$month), ]
  }))
}

# Telephone services alone (CPI series SEED); utilities otherwise follow fuel and water prices.
load_phone <- function(dir = "data/prices") {
  d <- jsonlite::fromJSON(file.path(dir, "cpi_phone_raw.json"), simplifyVector = FALSE)$Results$series[[1]]$data
  p <- data.frame(cat = "all", year = vapply(d, function(r) as.integer(r$year), 1L), month = vapply(d, function(r) as.integer(sub("M", "", r$period)), 1L),
    cpi = vapply(d, function(r) if (r$value == "-") NA_real_ else as.numeric(r$value), 1))
  p[p$month <= 12, ]
}
