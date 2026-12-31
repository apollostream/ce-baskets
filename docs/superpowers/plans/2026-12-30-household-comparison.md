# Household Spending Comparison Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show where a household's income, total and category spending fall among similar American households, allowing for local prices.

**Architecture:** CE Interview files become one annual basket per household. Every model returns simulated or matched baskets in one shared format, so one set of functions reprices, scores and displays them all.

**Tech Stack:** R 4.6 in a micromamba environment; cepumd, drf, bnlearn, ranger, shiny, testthat.

**Spec:** `docs/superpowers/specs/2026-12-30-household-comparison-design.md`

## Global Constraints

- `data/raw/` is read-only input. `data/raw/`, `data/derived/` and `private/` are never committed.
- Task 3 must pass before Task 4 starts.
- Real income under $5,000 is an indicator group; no constant is added to force a log.
- Total is always the sum of category dollars, without pension and Social Security contributions.
- Tune only on households whose last interview is before 2024. The 2024 score runs once.
- Effective sample for any reported percentile: at least 100.
- The page listens on 127.0.0.1 only.
- `CATS`: food_home, food_away, housing, utilities, vehicles, transport_other, health, entertainment, clothing_care, education_childcare, contributions, other.

## Review Focus

- Blank entry on the page: treated as unknown, never as $0 (Task 10).
- Entry typed per month instead of per year: the page shows the annual figure back for confirmation (Task 10).
- Rare household, such as nine people: "weak comparison" message, no bare percentile (Task 6).
- Negative annual category from refunds: counted as zero and tallied (Task 5).
- Same household-quarter present in two yearly packages: kept once (Task 2).

---

### Task 1: Environment and price data

**Files:** Create `environment.yml`, `R/prices.R`, `data-raw/get_prices.R`, `tests/testthat/test-prices.R`

**Interfaces:** Produces `load_rpp() -> data.frame(state, year, item, rpp)` with item in all, goods, housing, utilities, services; `load_cpi() -> data.frame(cat, year, month, cpi)`; `to_base(dollars, rpp, theta)`; `from_base(base, rpp, theta)`; `type_parity(rpp4, shares) = exp(sum(shares * log(rpp4)))`, with shares summing to 1.

- [x] **Step 1:** Create the environment (r-base, r-bnlearn, r-ranger, r-shiny, r-testthat); install drf and cepumd from CRAN. Verify: `Rscript -e 'library(drf); library(cepumd)'` exits 0.
- [x] **Step 2:** Write the failing tests:

```r
expect_equal(to_base(110, 110, 1), 100)
expect_equal(to_base(110, 110, 0), 110)
expect_equal(type_parity(c(100, 150, 100, 100), c(.5, 0, .2, .3)), 100)
expect_error(type_parity(c(100, 150, 100, 100), c(.5, .5, .2, .3)))
expect_equal(from_base(to_base(87, 93.4, .4), 93.4, .4), 87)
expect_equal(subset(load_rpp(), state == "AL" & year == 2024 & item == "all")$rpp, 89.414)
```

- [x] **Step 3:** Implement. RPP comes from `https://apps.bea.gov/regional/zip/SARPP.zip`; CPI by category from a public source, recorded in `data-raw/SOURCES.md`. The missing October 2025 CPI stays missing.
- [ ] **Step 4 (tests pass; not committed):** Run `Rscript -e 'testthat::test_dir("tests/testthat")'`; expect all pass. Commit.

### Task 2: Load the microdata

**Blocked on:** Are the ten BLS zips, the dictionary and the stub files in `data/raw/`? BLS refuses scripted downloads. Having them unblocks Tasks 2 to 11.

Files, saved without unzipping or renaming: `intrvw21.zip` to `intrvw25.zip`, `diary21.zip` to `diary25.zip`, `ce-pumd-interview-diary-dictionary.xlsx`, `stubs.zip`, `CE-Integrated-Mean-and-SE-2025-Adjusted.zip`, `cu-region-1-year-average-2024.xlsx`, `cu-income-quintiles-before-taxes-2024.xlsx`. The 2021 package starts at quarter 2, so four-interview households start with last interviews in 2022 quarter 1.

**Files:** Create `R/load.R`, `tests/testthat/test-load.R`

**Interfaces:** Produces `load_fmli(years)` with one row per household-interview (`cu_id`, `interview`, `int_year`, `int_month`, weights, traits, imputed incomes); `load_mtbi(years) -> data.frame(cu_id, interview, ucc, ref_year, ref_month, cost)`.

- [ ] **Step 1:** Write failing tests on a small fixture zip: no duplicated `cu_id` + `interview`; a code missing from that year's dictionary raises an error naming the variable and year.
- [ ] **Step 2:** Implement; take every name and code from the dictionary.
- [ ] **Step 3:** Run tests on the fixture and on the real files. Record in `docs/data-counts.md`: four-interview households by last-interview quarter, and the share with a usable state. If 2024 has under 1,000, stop and report. Commit.

### Task 3: Reproduce the published 2024 figures (gate)

**Files:** Create `R/reproduce.R`, `tests/testthat/test-reproduce.R`, `docs/reproduction-2024.md`

**Interfaces:** Produces `reproduce_2024(by = c("all", "region", "quintile")) -> data.frame(group, item, est, se, published, published_se, pct_gap)`.

- [ ] **Step 1:** Write the failing test. Published anchors from the October 2026 release: total 78527, income before taxes 104207.

```r
x <- reproduce_2024("all")
expect_lt(abs(x$pct_gap[x$item == "total"]), 1)
```

- [ ] **Step 2:** Implement with cepumd's integrated means and the 44 replicate weights.
- [ ] **Step 3:** Write the table for all three groupings. Every line over 1% gets a stated cause (topcoding, suppression, revision) or stays open. **Open lines stop the project here.** Commit.

### Task 4: Log scales and traits

**Files:** Create `R/scales.R`, `tests/testthat/test-scales.R`

**Interfaces:** Produces `log_income(real_income) -> data.frame(low_income, log_inc)`; `log_amount(x) -> data.frame(any, log_amt)`; `make_traits(fmli) -> data.frame`.

- [ ] **Step 1:** Write the failing tests:

```r
expect_equal(log_income(c(-10, 0, 4999, 5000))$low_income, c(TRUE, TRUE, TRUE, FALSE))
expect_true(all(is.na(log_income(c(-10, 0))$log_inc)))
expect_equal(log_amount(c(-5, 0, 100))$any, c(FALSE, FALSE, TRUE))
expect_equal(exp(log_amount(100)$log_amt), 100)
```

- [ ] **Step 2:** Implement, run, commit.

### Task 5: Annual baskets, weights and split

**Files:** Create `R/baskets.R`, `R/split.R`, `data-raw/ucc_map.csv`, `tests/testthat/test-baskets.R`, `tests/testthat/test-split.R`

**Interfaces:** Produces `make_baskets(fmli, mtbi, map) -> data.frame(cu_id, end_year, state, traits, CATS, total, w, rw01..rw44)` in 2024 dollars; `draw_states(b, m = 10)`; `split_by_end(b) -> list(train, test, y2025)`.

- [ ] **Step 1:** Write failing tests: `total` equals the row sum of `CATS`; every code in the map has exactly one category; negative annual categories become 0 and are counted in `attr(b, "n_negative")`; `intersect(train$cu_id, test$cu_id)` is empty; drawn states always lie in the household's division; the reweighted sample matches the full sample's tenure, region and income-group shares within 0.5 points.
- [ ] **Step 2:** Implement; redo the drop-out adjustment for each replicate. Build the map from the stub file. Run, commit.

### Task 6: Baseline and shared basket format

**Files:** Create `R/model_baseline.R`, `tests/testthat/test-baseline.R`

**Interfaces:** Every model provides `fit_<name>(train, target)` and `predict_draws(model, newdata, n = 1000)`, where `target` is "income" or "spending". The result is a list with one element per row: `list(draws = matrix[n x 12] or income vector, n_eff, weak)`. Also `reprice(draws, state, year, theta)`.

- [ ] **Step 1:** Write failing tests: matches share the target's tenure; `n_eff >= 100` or `weak` is TRUE; a nine-person household gives `weak = TRUE`; fitting with target "income" raises an error if income is among the traits.
- [ ] **Step 2:** Implement, run, commit.

### Task 7: Scoring and price pass-through

**Files:** Create `R/score.R`, `R/theta.R`, `tests/testthat/test-score.R`

**Interfaces:** Produces `score(draws, actual, scale, w) -> data.frame(metric, item, value)`; `paired_test(a, b, rw) -> list(diff, se, wins)`; `estimate_theta(train) -> named numeric by CATS`.

- [ ] **Step 1:** Write failing tests: with simulated data, the true distribution beats one shifted by 20%; 80% intervals from the truth cover between 78% and 82% of 10,000 cases; `paired_test(a, a, rw)$wins` is FALSE; `estimate_theta` recovers a simulated 0.6 within 0.05.
- [ ] **Step 2:** Implement. On training folds, compare theta of 0, 1 and estimated, real income by household-type parity against the all-items parity, and income and amounts as log, inverse hyperbolic sine and plain dollars. Write `docs/scale-and-price-checks.md`. Commit.

### Task 8: Joint models

**Files:** Create `R/model_drf.R`, `R/model_chain.R`, `R/model_bn.R`, `tests/testthat/test-joint.R`

**Interfaces:** Three models with the Task 6 interface. drf turns forest weights into sampled real households. The chain uses ranger quantile forests in the spec's order. bnlearn uses weighted resampling and at most three parents.

- [ ] **Step 1:** Write failing tests for each model on simulated baskets with rent and dining correlated at -0.5: recovered correlation within 0.1; median total within 5% of truth; share of zeros within 3 points; doubling the weight of one group moves results toward that group.
- [ ] **Step 2:** Implement. drf 1.3.1 failed a first weight check on 2026-12-30: weighting one of two equal groups 4 to 1 left its share of the matching weights at 0.485 (expected about 0.8). Compare two fixes on training folds: multiply the matching weights by the survey weights, or grow the forest on a weighted resample. Run, commit.

### Task 9: Choose, then test once

**Files:** Create `R/compare.R`, `docs/results.md`, `tests/testthat/test-compare.R`

**Interfaces:** Produces `choose_candidate(train) -> list(model, settings)`; `final_test(candidate) -> list(diff, se, ship)`, which writes `data/derived/final_test.rds`.

- [ ] **Step 1:** Write the failing test: `final_test` refuses to run if its result file exists.
- [ ] **Step 2:** Choose on training folds and write the choice to `docs/results.md`. Commit before testing.
- [ ] **Step 3:** Run the 2024 test once; record the result and which model ships. Then run 2025 with the BLS missing-month factors, the disclosed-state check and the two-interview check, all labelled as sensitivity. Commit.

### Task 10: Comparison page

**Files:** Create `app/app.R`, `R/answer.R`, `tests/testthat/test-answer.R`

**Interfaces:** Produces `answer(entries, model) -> data.frame(item, yours, p10, p25, p50, p75, p90, percentile, se, n_eff, weak)`.

- [ ] **Step 1:** Write failing tests: a blank entry gives NA for `yours` and `percentile`, not 0; an entry equal to the median ranks between 45 and 55; `weak` rows have no percentile; the total appears with and without vehicles.
- [ ] **Step 2:** Implement. Show annual figures back for confirmation, the 12-month period, category contents, loan-principal guidance, three typical baskets, log axes with dollar labels, and the price-index caution.
- [ ] **Step 3:** Run it, take a screenshot and inspect it. Compare one example household with Personal Finance Data and BiggerPockets and explain differences. Commit.

### Task 11: Methods report

**Files:** Create `docs/methods.md`

- [ ] **Step 1:** Write it from the recorded outputs: reproduction, scale and price checks, the single test result, limits and sources. Every number traces to a file in the repo. Commit.
