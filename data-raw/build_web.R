# Pack the shipped models for the browser page into one compressed file: web/data/model.pack
# Layout after decompression: 4-byte header length, JSON header padded with spaces to a multiple of 8, then each array on an 8-byte boundary.
source("R/run_models.R"); for (f in c("model_joint", "compare", "answer", "wealth")) source(paste0("R/", f, ".R"))
M <- readRDS("data/derived/model.rds"); W <- readRDS("data/derived/wealth.rds"); C <- load_cpi(); PH <- load_phone(); n <- length(M$w)
SIZE <- c(u8 = 1, u16 = 2, f32 = 4, f64 = 8); parts <- list(); raws <- list(); at <- 0
put <- function(name, x, type) { x <- as.vector(x); stopifnot(!anyNA(x)); if (type %in% c("u8", "u16")) stopifnot(x >= 0, x < 256^SIZE[[type]], x == round(x))
  r <- if (type %in% c("f32", "f64")) writeBin(as.numeric(x), raw(), size = SIZE[[type]], endian = "little") else writeBin(as.integer(x), raw(), size = SIZE[[type]], endian = "little")
  r <- c(r, raw(-length(r) %% 8)); parts[[name]] <<- list(type = type, at = at, n = length(x)); raws[[name]] <<- r; at <<- at + length(r) }
# Trees: nodes in depth-first order, so the left child is always the next node and only the right one is stored. Variable 255 = leaf.
V <- S <- R <- list(); size <- integer()
for (k in ORDER) { fo <- M$chain$f[[k]]$r$forest; for (t in seq_along(fo$split.varIDs)) {
  L <- fo$child.nodeIDs[[t]][[1]]; G <- fo$child.nodeIDs[[t]][[2]]; v <- fo$split.varIDs[[t]]; s <- fo$split.values[[t]]; m <- length(v); new <- integer(m); ord <- integer(m); st <- 1L; i <- 0L
  while (length(st)) { a <- st[1]; st <- st[-1]; i <- i + 1L; new[a] <- i; ord[i] <- a; if (L[a] > 0) st <- c(L[a] + 1L, G[a] + 1L, st) }
  ord <- ord[seq_len(i)]; leaf <- L[ord] == 0; V <- c(V, list(ifelse(leaf, 255L, v[ord]))); S <- c(S, list(ifelse(leaf, 0, s[ord]))); R <- c(R, list(ifelse(leaf, 0L, new[G[ord] + 1L] - 1L))); size <- c(size, i) } }
put("t_size", size, "u16"); put("t_var", unlist(V), "u8"); put("t_split", unlist(S), "f64"); put("t_right", unlist(R), "u16")
# Spending survey households
put("h_x", as.matrix(M$X[, FEAT]), "f64"); put("h_y", M$chain$B[, ORDER], "f32"); put("h_u", M$chain$Y[, ORDER], "f64")
put("h_w", M$w, "f64"); put("h_rep", M$W[, 1:44], "f32"); put("h_income", M$income, "f64")
# Wealth survey: five copies of each family, sorted by family
fam <- match(W$fam, unique(W$fam)); one <- !duplicated(fam); stopifnot(!is.unsorted(fam), max(abs(W$R - W$R[one, ][fam, ])) == 0)
put("s_y", W$Y[, W_ALL], "f64"); put("s_ten", match(W$X$tenure, c("mortgage", "owned", "renter")), "u8"); put("s_x", cbind(W$X$log_inc, W$X$low, W$X$age, W$X$log_size), "f64")
put("s_inc", W$income, "f64"); put("s_w", W$w, "f64"); put("s_fam", fam, "u16"); put("s_imp", W$imp, "u8"); put("s_rep", W$R[one, ], "f32")
# Price tables, one row for each month in which the 12 months can end
p <- fill_cpi(C); p <- p[p$cat == "all", ]; mo <- expand.grid(m = 1:12, y = 2020:2026); mo <- mo[mo$y * 12 + mo$m >= 2020 * 12 + 12 & mo$y * 12 + mo$m <= max(p$year * 12 + p$month), ]
months <- lapply(seq_len(nrow(mo)), function(i) { f <- period_factor(C, mo$y[i], mo$m[i], PH); list(y = mo$y[i], m = mo$m[i], all = f[["all"]], f = unname(f[ORDER]), wealth = wealth_factor(C, mo$y[i], mo$m[i])) })
st <- data.frame(id = rownames(M$rw), name = c(setNames(state.name, state.abb), DC = "District of Columbia")[rownames(M$rw)], logp = log(M$rw[, "all"] / 100)); st <- st[order(st$name), ]
head <- list(format = 1, n = n, families = sum(one), trees = 60, order = ORDER, items = W_ALL, parts = parts, months = months, states = st, to2025 = mean(p[p$year == 2025]$cpi) / mean(p[p$year == 2024]$cpi))
h <- charToRaw(jsonlite::toJSON(head, auto_unbox = TRUE, digits = NA)); h <- c(h, rep(charToRaw(" "), -(length(h) + 4) %% 8))
f <- gzfile("web/data/model.pack", "wb", compression = 9); writeBin(c(writeBin(length(h), raw(), endian = "little"), h, do.call(c, unname(raws))), f); close(f)
cat(sprintf("nodes %d, months %d, size %.2f MB\n", sum(size), nrow(mo), file.size("web/data/model.pack") / 1e6))
