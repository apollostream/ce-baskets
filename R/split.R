split_by_end <- function(b) {
  stopifnot(!anyDuplicated(b$cu_id))
  list(train = b[b$end_year < 2024, ], test = b[b$end_year == 2024, ], y2025 = b[b$end_year > 2024, ])
}
