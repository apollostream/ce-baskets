# Model choice and results

## Choice, made on households whose last interview was before 2024

- **Joint candidate:** continuous Bayesian network, a chain of quantile forests (60 trees, minimum node 30, 200 draws). Cross-validated main score 1.35% better than the first baseline; the forest reached 1.00% and the discrete network was 2.7% worse at best. Table: `docs/cv_models.csv`.
- **Baseline:** most similar households, tuned on the same folds (`BASE_DW` in `R/compare.R`).
- **Prices:** match on the local price level; no deflation of income or spending. Table: `docs/cv_prices.csv`.
- **Rule:** the network ships only if it beats the baseline on 2024 households by more than twice the standard error.

## The 2024 test, run once (2,525 households)

- **Decision: the network ships.** Main score 0.674 against 0.679, 0.72% better; difference -0.0049, standard error 0.0017 (2.9 standard errors; the rule needed 2).
- **Size of the gain:** small. The simple comparison is nearly as good.
- **Calibration:** the 80% range for total spending held the true value 79.3% of the time; the 50% range, 48.1%.
- **Against the whole-nation distribution:** 18.2% better (`docs/vs_nation.csv`).
- **Weak spots** (`docs/coverage_by_group.csv`): the 80% range covers 71.9% in the lowest income group and 75.2% in the South.

## Side checks, after the decision

`docs/sensitivity.csv`: disclosed states only, 0.81% better; other state draws, 0.66% to 0.84% better; 2025-26 households, 0.49% better but only 1.9 standard errors. Four-interview households have complete 12-month records, so the BLS missing-month factors, which repair calendar-month totals, do not apply to them. Using households with two or more interviews moves the total's percentiles by under 1%; half of those are also full-year households, and the review found that households with only two or three interviews differ by up to about 1.9% (`docs/two_interview_check.csv`).
