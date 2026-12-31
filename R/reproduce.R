# Reproduce the published 2024 calendar-year tables, following the method in the BLS
# sample program (integrated Interview and Diary means; 44 replicate weights).
suppressPackageStartupMessages({library(data.table); library(Matrix)})

read_published <- function(path) {
  x <- suppressMessages(as.data.frame(readxl::read_excel(path, col_names = FALSE)))
  hdr <- which(x[[1]] == "Item")[1]
  cols <- gsub("\\s+", " ", unlist(x[hdr, -1]))
  item <- trimws(as.character(x[[1]])); out <- list(); cur <- NA; seen <- 0
  num <- function(v) suppressWarnings(as.numeric(gsub("[^0-9.-]", "", v)))
  for (i in (hdr + 1):nrow(x)) {
    if (is.na(item[i]) || item[i] == "") next
    if (item[i] %in% c("Mean", "Share", "SE", "RSE")) {
      if (item[i] %in% c("Mean", "SE"))
        out[[length(out) + 1]] <- data.table(order = seen, item = cur, stat = item[i],
          group = cols, value = num(as.character(unlist(x[i, -1]))))
    } else { cur <- item[i]; seen <- seen + 1 }
  }
  o <- rbindlist(out)
  dcast(o, order + item + group ~ stat, value.var = "value")[order(order)]
}

reproduce <- function(year = 2024, by = c("all", "region", "quintile"), raw = RAW) {
  by <- match.arg(by); y2 <- year %% 100
  gi <- c("REGION", "INC_RNKM")
  fi <- read_ce("intrvw", year, "fmli", c("NEWID", "QINTRVYR", "QINTRVMO", "FINCBTXM", gi, WT), raw = raw)
  fd <- read_ce("diary", year, "fmld", c("NEWID", "FINCBEFM", gi, WT), raw = raw)
  toN <- function(d, v) d[, (v) := lapply(.SD, as.numeric), .SDcols = v]
  toN(fi, c("QINTRVMO", "QINTRVYR", "INC_RNKM", "FINCBTXM", WT)); toN(fd, c("INC_RNKM", "FINCBEFM", WT))
  fi[, scope := fifelse(QINTRVYR == year & QINTRVMO <= 3, QINTRVMO - 1,
                 fifelse(QINTRVYR == year + 1, 4 - QINTRVMO, 3))]
  fd[, scope := 3]
  stub <- load_stub(year, raw = raw)
  stub <- stub[section %in% c("CUCHARS", "FOOD", "EXPEND")]
  leaves <- stub_leaves(stub)
  keep <- lengths(leaves) > 0; stub <- stub[keep]; leaves <- leaves[keep]
  ucc <- unique(unlist(leaves))
  # items asked of only a quarter of households carry a factor of 4
  codes <- load_stub(year, raw = raw)[grepl("^[0-9]{6}$", code)]
  fac <- setNames(fifelse(is.na(codes$factor), 1L, codes$factor), codes$code)

  mt <- read_ce("intrvw", year, "mtbi", c("NEWID", "UCC", "COST", "REF_YR", "PUBFLAG"), raw = raw)[REF_YR == year & PUBFLAG == "2"]
  it <- read_ce("intrvw", year, "itbi", c("NEWID", "UCC", "VALUE", "REFYR", "PUBFLAG"), raw = raw)[REFYR == year & PUBFLAG == "2"]
  ex <- read_ce("diary", year, "expd", c("NEWID", "UCC", "COST", "PUB_FLAG"), raw = raw)[PUB_FLAG == "2"]
  dt <- read_ce("diary", year, "dtbd", c("NEWID", "UCC", "AMOUNT", "PUB_FLAG"), raw = raw)[PUB_FLAG == "2"]
  I <- rbind(mt[, .(NEWID, UCC, v = as.numeric(COST))], it[, .(NEWID, UCC, v = as.numeric(VALUE))])
  D <- rbind(ex[, .(NEWID, UCC, v = 13 * as.numeric(COST))], dt[, .(NEWID, UCC, v = 13 * as.numeric(AMOUNT))])

  A <- sparseMatrix(i = match(unlist(leaves), ucc), j = rep(seq_along(leaves), lengths(leaves)),
                    x = fac[unlist(leaves)], dims = c(length(ucc), length(leaves)))
  part <- function(f, e) {
    e <- e[NEWID %in% f$NEWID & UCC %in% ucc & !is.na(v), .(v = sum(v)), by = .(NEWID, UCC)]
    M <- sparseMatrix(i = match(e$NEWID, f$NEWID), j = match(e$UCC, ucc), x = e$v,
                      dims = c(nrow(f), length(ucc)))
    W <- as.matrix(f[, ..WT]); W[is.na(W) | W < 0] <- 0
    g <- switch(by, all = rep("All", nrow(f)), region = f$REGION,
                quintile = as.character(pmin(5, floor(f$INC_RNKM * 5) + 1)))
    lapply(split(seq_len(nrow(f)), g), function(r) {
      pop <- colSums(W[r, ] * f$scope[r] / 12)
      as.matrix(crossprod(M[r, ] %*% A, W[r, ])) / rep(pop, each = ncol(A))
    })
  }
  mi <- part(fi, I); md <- part(fd, D)
  rbindlist(lapply(intersect(intersect(names(mi), names(md)), c("All", 1:5)), function(g) {
    m <- mi[[g]] + md[[g]]
    data.table(group = g, line = seq_len(nrow(stub)), item = stub$title, level = stub$level,
               survey = stub$survey, section = stub$section, est = m[, 45],
               se = sqrt(rowSums((m[, 1:44] - m[, 45])^2) * (if (year > 2024) 4 else 1) / 44))
  }))
}

compare_published <- function(est, pub, labels) {
  pub <- copy(pub)[group %in% names(labels)][, group := labels[group]]
  norm <- function(s) tolower(gsub("[^A-Za-z0-9]", "", sub("\\s+[a-z]/.*$", "", s)))
  e <- copy(est)[, `:=`(key = norm(item))][, k := seq_len(.N), by = .(group, key)]
  p <- pub[!is.na(Mean)][, key := norm(item)][, k := seq_len(.N), by = .(group, key)]
  m <- merge(e, p[, .(group, key, k, published = Mean, published_se = SE)], by = c("group", "key", "k"))
  m[, pct_gap := 100 * (est / published - 1)][order(group, line)]
}
