source("R/load.R"); source("R/reproduce.R")
q <- read_published("data/raw/cu-income-quintiles-before-taxes-2024.xlsx")
r <- read_published("data/raw/cu-region-1-year-average-2024.xlsx")
sets <- list(
  all = list(q, c("All consumer units" = "All")),
  region = list(r, c(Northeast = "1", Midwest = "2", South = "3", West = "4")),
  quintile = list(q, setNames(as.character(1:5), paste(c("Lowest", "Second", "Third", "Fourth", "Highest"), "20 percent"))))
out <- rbindlist(lapply(names(sets), function(b)
  compare_published(reproduce(2024, b), sets[[b]][[1]], sets[[b]][[2]])[, by := b]))
saveRDS(out, "data/derived/reproduction_2024.rds")
o <- out[by == "all" & section == "EXPEND" & published > 0]; cat("published spending lines:", nrow(o), " more than 1% away:", sum(abs(o$pct_gap) > 1), "\n")
