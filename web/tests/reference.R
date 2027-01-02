# Answers from the R app for fictional households, for web/tests/check.js to compare with.
# The answers go to web/tests/reference/, which is in git; leaf.bin, 11 MB, goes to data/derived/web_check/, which is not.
source("R/run_models.R"); for (f in c("model_joint", "compare", "answer", "wealth")) source(paste0("R/", f, ".R"))
M <- readRDS("data/derived/model.rds"); W <- readRDS("data/derived/wealth.rds"); C <- load_cpi(); PH <- load_phone(); K <- c(W_ASSETS, W_DEBTS); O <- "web/tests/reference"
pick <- function(x, ...) x[sample.int(length(x), 1, ...)]
make <- function(i) { set.seed(1000 + i); size <- pick(1:6, prob = c(3, 4, 2, 2, 1, .5)); t <- pick(c("renter", "mortgage", "owned")); end <- sample(2020 * 12 + 12:83, 1)
  inc <- if (i %% 15 == 0) 3000 else round(exp(rnorm(1, 11.2, .7)), -2)
  h <- list(income = inc, size = size, kids = if (size > 1) sample(0:(size - 1), 1) else 0, age = sample(20:85, 1), earners = sample(0:min(size, 3), 1), tenure = t, state = pick(rownames(M$rw)), urban = runif(1) < .85, end_year = (end - 1) %/% 12, end_month = (end - 1) %% 12 + 1)
  if (i %% 2 == 0) { h$end_year <- 2026; h$end_month <- 11 }
  sp <- setNames(round(M$chain$B[sample.int(length(M$w), 1), ] * runif(12, .6, 1.5)), CATS); if (i %% 3 == 0) sp[sample(12, 3)] <- NA
  own <- setNames(round(W$Y[sample.int(nrow(W$Y), 1), K] * runif(11, .6, 1.5)), K); if (i %% 4 == 0) own[sample(11, 2)] <- NA
  list(h = h, spend = sp, own = own, gh = i %% 6 == 1 && !is.na(sp[["housing"]]) && sp[["housing"]] > 0,
    simI = if (i %% 2) I_TRAITS else I_TRAITS[runif(5) < .5], simW = if (i %% 2) W_TRAITS else W_TRAITS[runif(4) < .5]) }
cols <- function(d) as.list(d[setdiff(names(d), "row.names")])
run <- function(i) { q <- make(i); a <- answer(q$h, q$spend, M, C, cores = 1, given_housing = q$gh, phone = PH); w <- answer_wealth(q$h, q$own, W, C, spending = 48000, cores = 1, similar = q$simW)
  q$simI <- I(q$simI); q$simW <- I(q$simW); q$spend <- as.list(q$spend); q$own <- as.list(q$own)
  c(q, list(spending = cols(a$spending), shares = cols(a$shares), income_default = cols(a$income), income = cols(answer_income(q$h, M, C, PH, unclass(q$simI))), n_eff = a$n_eff, weak = a$weak, baskets = a$baskets, wealth = cols(w$table), ratio = cols(w$ratio), months = w$months, families = w$families, w_neff = w$n_eff, w_weak = w$weak)) }
if (!identical(commandArgs(TRUE), "housing")) {
r <- parallel::mclapply(1:60, run, mc.cores = 5, mc.preschedule = FALSE); bad <- vapply(r, inherits, TRUE, "try-error"); if (any(bad)) { print(which(bad)); print(r[bad][[1]]); q(status = 1) }
jsonlite::write_json(r, file.path(O, "reference.json"), auto_unbox = TRUE, digits = NA, na = "null") }
# The housing option needs common households: keep the first ten random ones with enough support.
hz <- list(); for (i in 1:4000) { set.seed(5000 + i); q <- make(i); if (is.na(q$spend[["housing"]]) || q$spend[["housing"]] < 1000) next; f <- period_factor(C, q$h$end_year, q$h$end_month, PH)
  x <- traits(data.table(income = q$h$income * f[["all"]], size = q$h$size, kids = q$h$kids, age = q$h$age, earners = q$h$earners, tenure = q$h$tenure, urban = q$h$urban), q$h$state, M$rw, "none", NULL)
  if (support(M, x, q$spend[["housing"]] * f[["housing"]]) > 105) { q$gh <- TRUE; hz <- c(hz, list(q)) }; if (length(hz) == 10) break }
r2 <- parallel::mclapply(hz, function(q) { a <- answer(q$h, q$spend, M, C, cores = 1, given_housing = TRUE, phone = PH); list(h = q$h, spend = as.list(q$spend), spending = cols(a$spending), shares = cols(a$shares), n_eff = a$n_eff, weak = a$weak) }, mc.cores = 5, mc.preschedule = FALSE)
jsonlite::write_json(r2, file.path(O, "reference_housing.json"), auto_unbox = TRUE, digits = NA, na = "null"); cat("housing option", length(r2), "weak", sum(vapply(r2, `[[`, TRUE, "weak")), "\n")
if (identical(commandArgs(TRUE), "housing")) quit()
D <- as.data.frame(M$X[, FEAT]); lf <- list(); for (k in ORDER) { lf[[k]] <- predict(M$chain$f[[k]]$r, D, type = "terminalNodes")$predictions; D[[paste0("y_", k)]] <- M$chain$Y[, k] }
writeBin(as.integer(do.call(cbind, lf)), "data/derived/web_check/leaf.bin", size = 2)
cat("reference households", length(r), "weak", sum(vapply(r, `[[`, TRUE, "weak")), "\n")
