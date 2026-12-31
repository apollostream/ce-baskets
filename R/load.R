# Read CE public-use microdata straight from the BLS zip files.
suppressPackageStartupMessages(library(data.table))

RAW <- "data/raw"
WT <- c(sprintf("WTREP%02d", 1:44), "FINLWT21")

zip_members <- function(zip) utils::unzip(zip, list = TRUE)$Name

# One CSV member. Codes stay character so leading zeros survive.
read_member <- function(zip, member, select = NULL, optional = character()) {
  cmd <- sprintf("unzip -p %s %s", shQuote(zip), shQuote(member))
  have <- names(fread(cmd = cmd, nrows = 0))
  missing <- setdiff(setdiff(select, optional), have)
  if (length(missing))
    stop(sprintf("%s lacks variable(s): %s", member, paste(missing, collapse = ", ")))
  d <- fread(cmd = cmd, select = if (is.null(select)) NULL else intersect(select, have),
             colClasses = "character")
  d[, member := basename(member)][]
}

# survey: "intrvw" or "diary"; prefix: fmli, mtbi, itbi, fmld, expd, dtbd.
read_ce <- function(survey, year, prefix, select, optional = character(), raw = RAW) {
  zip <- file.path(raw, sprintf("%s%02d.zip", survey, year %% 100))
  m <- grep(sprintf("/%s[0-9]{3}x?\\.csv$", prefix), zip_members(zip), value = TRUE)
  if (!length(m)) stop("no ", prefix, " files in ", zip)
  rbindlist(lapply(m, function(x) read_member(zip, x, select, optional)), fill = TRUE)
}

check_codes <- function(x, allowed, name, year) {
  bad <- setdiff(unique(x), allowed)
  if (length(bad)) stop(sprintf("%s has unexpected code(s) in %s: %s", name, year,
                                paste(bad, collapse = ", ")))
  invisible(TRUE)
}

FMLI_VARS <- c("NEWID", "CUID", "INTERI", "QINTRVYR", "QINTRVMO", "CUTENURE", "STATE",
               "DIVISION", "REGION", "URBAN", "FAM_SIZE", "PERSLT18", "AGE_REF",
               "NO_EARNR", paste0("FINCBTX", c("M", 1:5)), WT)

# One row per household-interview. A quarter found in two yearly packages is kept once,
# from the later package.
load_fmli <- function(years = 2021:2025, raw = RAW) {
  d <- rbindlist(lapply(years, function(y) {
    x <- read_ce("intrvw", y, "fmli", FMLI_VARS, raw = raw)
    check_codes(x$CUTENURE, as.character(1:6), "CUTENURE", y)
    check_codes(x$URBAN, c("1", "2"), "URBAN", y)
    check_codes(x$INTERI, as.character(1:4), "INTERI", y)
    x[, pkg := y]
  }))
  num <- c("INTERI", "QINTRVYR", "QINTRVMO", "FAM_SIZE", "PERSLT18", "AGE_REF", "NO_EARNR",
           paste0("FINCBTX", c("M", 1:5)), WT)
  d[, (num) := lapply(.SD, as.numeric), .SDcols = num]
  for (w in WT) set(d, which(is.na(d[[w]])), w, 0)
  setorder(d, NEWID, -pkg)
  d <- unique(d, by = "NEWID")
  d[, `:=`(cu_id = substr(NEWID, 1, nchar(NEWID) - 1), interview = INTERI)][]
}

load_mtbi <- function(years = 2021:2025, raw = RAW) {
  d <- rbindlist(lapply(years, function(y)
    read_ce("intrvw", y, "mtbi", c("NEWID", "UCC", "REF_YR", "REF_MO", "COST", "PUBFLAG"),
            raw = raw)[, pkg := y]))
  # drop the older copy of any interview quarter present in two packages
  d[, q := sub("x?\\.csv$", "", member)]
  d <- d[d[, .(pkg = max(pkg)), by = q], on = c("q", "pkg"), nomatch = NULL]
  d[, `:=`(cu_id = substr(NEWID, 1, nchar(NEWID) - 1),
           interview = as.integer(substr(NEWID, nchar(NEWID), nchar(NEWID))),
           ref_year = as.integer(REF_YR), ref_month = as.integer(REF_MO),
           cost = as.numeric(COST))]
  d[, .(NEWID, cu_id, interview, ucc = UCC, ref_year, ref_month, cost, pubflag = PUBFLAG)]
}

# Hierarchical grouping file: one row per line item with level and code.
load_stub <- function(year, type = "Integ", raw = RAW) {
  l <- readLines(unz(file.path(raw, "stubs.zip"), sprintf("stubs/CE-HG-%s-%d.txt", type, year)) -> con,
                 warn = FALSE); close(con)
  l <- l[substr(l, 1, 1) %in% c("1", "2")]
  s <- data.table(kind = substr(l, 1, 1), level = as.integer(substr(l, 4, 4)),
                  title = trimws(substr(l, 7, 69)), code = trimws(substr(l, 70, 77)),
                  survey = trimws(substr(l, 80, 81)),
                  factor = suppressWarnings(as.integer(substr(l, 83, 83))), section = trimws(substr(l, 86, 92)))
  # continuation lines (kind 2) extend the previous title
  for (i in which(s$kind == "2")) {
    j <- max(which(s$kind[seq_len(i - 1)] == "1"))
    s$title[j] <- paste(s$title[j], s$title[i])
  }
  s[kind == "1"][, kind := NULL][]
}

# For each line item, the leaf codes beneath it.
stub_leaves <- function(stub) {
  n <- nrow(stub)
  lapply(seq_len(n), function(i) {
    if (grepl("^[0-9]{6}$", stub$code[i])) return(stub$code[i])
    end <- i + 1L
    while (end <= n && stub$level[end] > stub$level[i]) end <- end + 1L
    k <- if (end > i + 1L) stub$code[(i + 1L):(end - 1L)] else character()
    unique(k[grepl("^[0-9]{6}$", k)])
  })
}
