# One annual spending basket per household, in national-average 2024 dollars.
suppressPackageStartupMessages(library(data.table))

CAT_GROUPS <- list(
  food_away = "FOODAWAY", housing = c("OWNDWELL", "RNTDWELL"), utilities = "UTILS",
  vehicles = "VEHPURCH", transport_other = c("GASFUEL", "VEHOTHXP", "PUBTRANS"),
  health = "HEALTH", entertainment = c("ENTRTAIN", "READING"),
  clothing_care = c("APPAREL", "PERSCARE"), education_childcare = c("EDUCATN", "HHPERSRV"),
  contributions = "CASHCONT",
  other = c("HHOTHXPN", "HHFURNSH", "TOBACCO", "MISC", "ALCBEVG", "OTHLODGE", "LIFEINSR"),
  pensions = "PENSIONS")

# 790210 is the Interview's single supermarket question: food plus household supplies.
ucc_map <- function(raw = RAW, years = 2021:2024) {
  m <- rbindlist(lapply(years, function(y) {
    s <- load_stub(y, "Inter", raw)
    add <- which(s$section == "ADDENDA"); if (length(add)) s <- s[seq_len(add[1] - 1)]
    lv <- setNames(stub_leaves(s), s$code)
    fac <- setNames(s$factor, s$code)
    rbindlist(lapply(names(CAT_GROUPS), function(k) {
      u <- unique(unlist(lv[CAT_GROUPS[[k]]])); data.table(ucc = u, cat = k, factor = fac[u])
    }))
  }))
  m <- rbind(m, data.table(ucc = c("790210", "190904"), cat = "food_home", factor = 1L))
  m <- unique(m, by = c("ucc", "cat"))
  if (anyDuplicated(m$ucc)) stop("code in two categories: ", paste(m$ucc[duplicated(m$ucc)], collapse = ", "))
  m[is.na(factor), factor := 1L][]
}

# CPI with the one uncollected month (October 2025) set to the midpoint of its neighbors,
# for moving dollars between months only.
fill_cpi <- function(cpi) {
  p <- as.data.table(cpi)[order(cat, year, month)]
  p[, cpi := fifelse(is.na(cpi), (shift(cpi) + shift(cpi, -1)) / 2, cpi), by = cat][]
}

annual_spending <- function(e, map, cpi, ref) {
  x <- merge(as.data.table(e), map, by = "ucc")
  x[, pcat := fifelse(cat == "pensions", "all", cat)]
  x <- merge(x, as.data.table(cpi)[, .(pcat = cat, ref_year = year, ref_month = month, cpi)],
             by = c("pcat", "ref_year", "ref_month"))
  x[, real := cost * factor * ref[pcat] / cpi][, cu_id := substr(NEWID, 1, nchar(NEWID) - 1)]
  w <- dcast(x, cu_id ~ cat, value.var = "real", fun.aggregate = sum)
  for (k in setdiff(c(CATS, "pensions"), names(w))) w[, (k) := 0]
  neg <- vapply(CATS, function(k) sum(w[[k]] < 0), 1)
  for (k in c(CATS, "pensions")) set(w, which(w[[k]] < 0), k, 0)
  w[, total := rowSums(as.matrix(.SD)), .SDcols = CATS]
  setcolorder(w, c("cu_id", CATS, "total", "pensions"))
  setattr(w, "n_negative", neg); w[]
}

rake <- function(s, w, targets, iter = 60) {
  g <- lapply(names(targets), function(v) match(as.character(s[[v]]), names(targets[[v]])))
  for (i in seq_len(iter)) for (j in seq_along(g)) {
    t <- targets[[j]]; now <- rowsum(w, factor(g[[j]], seq_along(t)), reorder = TRUE)
    now <- now[match(seq_along(t), as.integer(rownames(now)))]; now[is.na(now)] <- 0
    f <- ifelse(now > 0, t * sum(w) / now, 0); w <- w * f[g[[j]]]
  }
  w
}

FIPS <- c(AL=1,AK=2,AZ=4,AR=5,CA=6,CO=8,CT=9,DE=10,DC=11,FL=12,GA=13,HI=15,ID=16,IL=17,IN=18,IA=19,KS=20,
  KY=21,LA=22,ME=23,MD=24,MA=25,MI=26,MN=27,MS=28,MO=29,MT=30,NE=31,NV=32,NH=33,NJ=34,NM=35,NY=36,NC=37,
  ND=38,OH=39,OK=40,OR=41,PA=42,RI=44,SC=45,SD=46,TN=47,TX=48,UT=49,VT=50,VA=51,WA=53,WV=54,WI=55,WY=56)
DIV_STATES <- list("1"=c("CT","ME","MA","NH","RI","VT"),"2"=c("NJ","NY","PA"),"3"=c("IL","IN","MI","OH","WI"),
  "4"=c("IA","KS","MN","MO","NE","ND","SD"),"5"=c("DE","DC","FL","GA","MD","NC","SC","VA","WV"),
  "6"=c("AL","KY","MS","TN"),"7"=c("AR","LA","OK","TX"),"8"=c("AZ","CO","ID","MT","NV","NM","UT","WY"),
  "9"=c("AK","CA","HI","OR","WA"))
STATE_DIV <- setNames(rep(names(DIV_STATES), lengths(DIV_STATES)), unlist(DIV_STATES))
DIV_REGION <- c("1"="1","2"="1","3"="2","4"="2","5"="3","6"="3","7"="3","8"="4","9"="4")
# Resident population, millions, 2020 Census.
POP <- c(AL=5.02,AK=.73,AZ=7.15,AR=3.01,CA=39.54,CO=5.77,CT=3.61,DE=.99,DC=.69,FL=21.54,GA=10.71,HI=1.46,ID=1.84,
  IL=12.81,IN=6.79,IA=3.19,KS=2.94,KY=4.51,LA=4.66,ME=1.36,MD=6.18,MA=7.03,MI=10.08,MN=5.71,MS=2.96,MO=6.15,
  MT=1.08,NE=1.96,NV=3.10,NH=1.38,NJ=9.29,NM=2.12,NY=20.20,NC=10.44,ND=.78,OH=11.80,OK=3.96,OR=4.24,PA=13.00,
  RI=1.10,SC=5.12,SD=.89,TN=6.91,TX=29.15,UT=3.27,VT=.64,VA=8.63,WA=7.71,WV=1.79,WI=5.89,WY=.58)

# Draw a state for records where BLS suppressed it: within the known division or region, in
# proportion to population not already accounted for by disclosed records.
draw_states <- function(b, m = 10, seed = 1) {
  set.seed(seed)
  seen <- tapply(b$w, factor(b$state, names(POP)), sum); seen[is.na(seen)] <- 0
  left <- pmax(POP - sum(POP) * seen / sum(b$w), 0.02 * POP)
  key <- ifelse(b$division != "", paste0("d", b$division), paste0("r", b$region))
  out <- matrix(b$state, nrow(b), m)
  for (k in unique(key[b$state == ""])) {
    i <- which(b$state == "" & key == k); v <- substring(k, 2)
    s <- if (startsWith(k, "d")) DIV_STATES[[v]] else if (v %in% DIV_REGION)
      unlist(DIV_STATES[DIV_REGION == v], use.names = FALSE) else names(POP)
    out[i, ] <- sample(s, length(i) * m, TRUE, left[s])
  }
  out
}

band <- function(x, cuts) as.character(findInterval(x, cuts))
margins <- function(d) d[, .(cu_id, tenure, region = fifelse(region %in% as.character(1:4), region, "x"),
  size = pmin(size, 5), age_b = band(age, c(35, 50, 65)),
  inc_b = band(income, c(20000, 40000, 65000, 100000, 160000)), yr = end_year)]

make_baskets <- function(fmli, e, map, cpi, n_int = 4) {
  p <- fill_cpi(cpi); ref <- p[year == 2024, .(v = mean(cpi)), cat][, setNames(v, cat)]
  f <- copy(fmli)[, cu_id := substr(NEWID, 1, nchar(NEWID) - 1)][order(cu_id, interview)]
  f[, n_int := .N, cu_id]
  all_cpi <- p[cat == "all"][, t := year * 12 + month][order(t)]
  avg12 <- all_cpi[, .(t, a = frollmean(cpi, 12))]
  f[, t := QINTRVYR * 12 + QINTRVMO - 1]
  f[, defl := ref[["all"]] / avg12$a[match(t, avg12$t)]]
  f[, defl := fifelse(is.na(defl), ref[["all"]] / all_cpi$cpi[match(t, all_cpi$t)], defl)]
  h <- f[, .(cu_id, NEWID, interview, n_int, end_year = QINTRVYR, end_month = QINTRVMO,
    state = fcoalesce(names(FIPS)[match(as.integer(STATE), FIPS)], ""),
    division = fcoalesce(DIVISION, ""), region = fcoalesce(REGION, ""), urban = URBAN == "1",
    tenure = c("mortgage", "owned", "mortgage", "renter", "other", "other")[as.integer(CUTENURE)],
    size = FAM_SIZE, kids = PERSLT18, age = AGE_REF, earners = fcoalesce(NO_EARNR, 0),
    income = FINCBTXM * defl, inc1 = FINCBTX1 * defl, inc2 = FINCBTX2 * defl, inc3 = FINCBTX3 * defl,
    inc4 = FINCBTX4 * defl, inc5 = FINCBTX5 * defl)]
  h[state != "", `:=`(division = STATE_DIV[state], region = DIV_REGION[STATE_DIV[state]])]
  h <- cbind(h, setnames(f[, ..WT], c(sprintf("rw%02d", 1:44), "w")))
  s <- annual_spending(e, map, p, ref)
  last <- h[, .SD[.N], cu_id][n_int == 4 & interview == 4]
  b <- merge(last, s, by = "cu_id")
  # Drop-out adjustment: full-year households are raked to everyone interviewed, by year.
  W <- c(sprintf("rw%02d", 1:44), "w"); mk <- c("tenure", "region", "size", "age_b", "inc_b")
  mb <- margins(b); mh <- margins(h)
  for (y in unique(b$end_year)) {
    i <- which(b$end_year == y); j <- which(h$end_year == y)
    for (k in W) {
      tg <- lapply(setNames(mk, mk), function(v) { z <- tapply(h[[k]][j], mh[[v]][j], sum); z <- z / sum(z)
        z <- z[names(z) %in% unique(as.character(mb[[v]][i]))]; z / sum(z) })
      set(b, i, k, rake(mb[i], b[[k]][i], tg))
    }
  }
  setattr(b, "n_negative", attr(s, "n_negative")); b[]
}
