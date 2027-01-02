# Trial: pack the shipped models for a browser. Leaf membership is left out; the browser rebuilds it.
source("R/run_models.R"); for (f in c("model_joint", "compare", "answer", "wealth")) source(paste0("R/", f, ".R"))
M <- readRDS("data/derived/model.rds"); W <- readRDS("data/derived/wealth.rds"); O <- "data/derived/web"; dir.create(O, FALSE, TRUE); n <- length(M$w); parts <- list()
put <- function(name, x, type) { f <- file(file.path(O, paste0(name, ".bin")), "wb"); on.exit(close(f))
  if (type == "f32") writeBin(as.numeric(x), f, size = 4) else if (type == "f64") writeBin(as.numeric(x), f) else writeBin(as.integer(x), f, size = c(u8 = 1, u16 = 2, i32 = 4)[[type]])
  parts[[name]] <<- list(type = type, n = length(x)) }
# Nodes in depth-first order: the left child is always the next node, so only the right one is stored. var 255 = leaf.
V <- S <- R <- list(); size <- integer()
for (k in ORDER) { fo <- M$chain$f[[k]]$r$forest; for (t in seq_along(fo$split.varIDs)) {
  L <- fo$child.nodeIDs[[t]][[1]]; G <- fo$child.nodeIDs[[t]][[2]]; v <- fo$split.varIDs[[t]]; s <- fo$split.values[[t]]; m <- length(v); new <- integer(m); ord <- integer(m); st <- 1L; i <- 0L
  while (length(st)) { a <- st[1]; st <- st[-1]; i <- i + 1L; new[a] <- i; ord[i] <- a; if (L[a] > 0) st <- c(L[a] + 1L, G[a] + 1L, st) }
  ord <- ord[seq_len(i)]; leaf <- L[ord] == 0; V <- c(V, list(ifelse(leaf, 255L, v[ord]))); S <- c(S, list(ifelse(leaf, 0, s[ord]))); R <- c(R, list(ifelse(leaf, 0L, new[G[ord] + 1L] - 1L))); size <- c(size, i) } }
put("t_size", size, "u16"); put("t_var", unlist(V), "u8"); put("t_split", unlist(S), "f64"); put("t_right", unlist(R), "u16")
put("h_x", as.matrix(M$X[, FEAT]), "f64"); put("h_y", M$chain$B[, ORDER], "f32"); put("h_u", M$chain$Y[, ORDER], "f64"); put("h_w", cbind(M$w, M$W[, 1:44]), "f32"); put("h_income", M$income, "f32")
fam <- match(W$fam, unique(W$fam)); put("s_y", W$Y, "f32"); put("s_x", cbind(as.integer(factor(W$X$tenure)), W$X$log_inc, W$X$low, W$X$age, W$X$log_size), "f32"); put("s_inc", W$income, "f32"); put("s_w", W$w, "f32"); put("s_fam", fam, "u16"); put("s_rep", W$R[!duplicated(fam), ], "f32")
cat("nodes", sum(size), "leaves", sum(unlist(V) == 255), "\n")
# Answers to compare with: exact leaves for every household, and percentiles for four households
C <- load_cpi(); ph <- load_phone(); D <- as.data.frame(M$X[, FEAT]); lf <- list(); for (k in ORDER) { lf[[k]] <- predict(M$chain$f[[k]]$r, D, type = "terminalNodes")$predictions; D[[paste0("y_", k)]] <- M$chain$Y[, k] }
put("check_leaf", do.call(cbind, lf), "u16")
H <- list(list(income=110000,size=3,kids=1,age=45,earners=2,tenure="renter",state="CA"), list(income=40000,size=1,kids=0,age=25,earners=1,tenure="renter",state="OH"), list(income=55000,size=2,kids=0,age=72,earners=0,tenure="owned",state="FL"), list(income=140000,size=4,kids=2,age=45,earners=2,tenure="mortgage",state="TX"))
sp <- c(food_home=9600,food_away=5200,housing=27600,utilities=5400,vehicles=0,transport_other=8800,health=3900,entertainment=3100,clothing_care=2400,education_childcare=1500,contributions=600,other=7000)
pf <- period_factor(C, 2026, 11, ph); T <- parallel::mclapply(H, function(h) { h <- c(h, urban = TRUE, end_year = 2026, end_month = 11); a <- answer(h, sp, M, C, phone = ph, cores = 1)$spending
  x <- traits(data.table(income = h$income * pf[["all"]], size = h$size, kids = h$kids, age = h$age, earners = h$earners, tenure = h$tenure, urban = TRUE), h$state, M$rw, "none", NULL)
  i <- match(c(ORDER, "total"), a$item); list(x = unname(unlist(x[, FEAT])), y = unname(sp[ORDER]), pct = a$percentile[i], se = a$se[i], mid = a$p50[i]) }, mc.cores = 4)
jsonlite::write_json(list(n = n, order = ORDER, trees = 60, parts = parts, factor = unname(pf[ORDER]), check = T), file.path(O, "meta.json"), auto_unbox = TRUE, digits = NA, na = "null")
